#include <algorithm>
#include "ks1/simulation.hpp"
namespace ks1 {
// Fictional people only. The same seed always gives the same city.
void Simulation::generate_population() {
    auto& G = content_["population"];
    std::mt19937 g(s_.value("seed", 1u));
    auto pick = [&](const json& a) -> const json& { return a[g() % a.size()]; };
    json out = json::array();
    int total = G["count"];
    for (int i = 0; i < total; ++i) {
        bool named = i < int(G["named"].size());
        json n = named ? G["named"][i] : json::object();
        bool f = named ? n["g"] == "f" : g() % 2 == 0;
        if (!named) n["name"] = pick(G[f ? "first_f" : "first_m"]).get<std::string>() + " " + pick(G["last"]).get<std::string>();
        const json* job = nullptr;
        if (named) for (auto& j : G["jobs"]) if (j["id"] == n["job_id"]) job = &j;
        if (!job) job = &pick(G["jobs"]);
        int start = (*job)["start"], hours = (*job)["hours"];
        json interests = json::array();
        while (interests.size() < 3) { auto& x = pick(content_["interests"]); bool dup = false; for (auto& y : interests) dup |= y == x; if (!dup) interests.push_back(x); }
        std::string style = pick(G["styles"]);
        out.push_back({{"id", i}, {"name", n["name"]}, {"female", f}, {"age", (*job)["age"][0].get<int>() + int(g() % ((*job)["age"][1].get<int>() - (*job)["age"][0].get<int>() + 1))},
            {"job_id", (*job)["id"]}, {"job", (*job)["name"]}, {"field", job->value("field", "")}, {"work", (*job)["place"]}, {"start", start}, {"hours", hours},
            {"home", "home_zone_" + std::to_string(g() % G["zones"].get<unsigned>())}, {"style", style}, {"friendly", 0.3 + (g() % 70) / 100.0},
            {"interests", interests}, {"goal", pick(G["goals"])}, {"evening", pick(G["evening"])}, {"offset", int(g() % 40) - 20},
            {"money", pick(json::array({"tight", "comfortable", "well off"}))}, {"look", g() % 100000}, {"friends", json::array()}});
    }
    for (int i = 0; i < total; ++i)
        for (int k = 0; k < 3; ++k) { int o = g() % total; if (o != i) out[i]["friends"].push_back(o); }
    s_["npcs"] = out;
    add_district_people();
}
// Added after the first 360, with their own generator, so ids and people in older saves never change.
void Simulation::add_district_people() {
    if (!content_.contains("districts")) return;
    auto& G = content_["population"];
    auto& all = s_["npcs"];
    for (auto& [area, D] : content_["districts"].items()) {
        if (D.value("count", 0) == 0) continue;
        bool have = false;
        for (auto& n : all) have |= n.value("area", "swaroop") == area;
        if (have) continue;
        std::mt19937 g(s_.value("seed", 1u) + 7919u);
        auto pick = [&](const json& a) -> const json& { return a[g() % a.size()]; };
        int first = int(all.size()), count = D["count"];
        for (int i = 0; i < count; ++i) {
            const json& job = pick(D["jobs"]);
            bool f = g() % 2 == 0;
            int lo = job["age"][0], hi = job["age"][1];
            json interests = json::array();
            while (interests.size() < 3) { const json& x = pick(content_["interests"]); if (std::find(interests.begin(), interests.end(), x) == interests.end()) interests.push_back(x); }
            json n = {{"id", first + i}, {"area", area}, {"female", f}, {"job_id", job["id"]}, {"job", job["name"]}, {"field", job["field"]},
                      {"work", job["place"]}, {"start", job["start"]}, {"hours", job["hours"]}, {"interests", interests}, {"friends", json::array()}};
            std::string given = pick(G[f ? "first_f" : "first_m"]);
            n["name"] = given + " " + pick(G["last"]).get<std::string>();
            n["age"] = lo + int(g() % unsigned(hi - lo + 1));
            n["home"] = D["zone"].get<std::string>() + std::to_string(g() % D["zones"].get<unsigned>());
            n["style"] = pick(G["styles"]);
            n["friendly"] = 0.3 + (g() % 70) / 100.0;
            n["goal"] = pick(G["goals"]);
            n["evening"] = pick(D["evening"]);
            n["offset"] = int(g() % 40) - 20;
            n["money"] = pick(json::array({"tight", "comfortable", "well off"}));
            n["look"] = g() % 100000;
            for (int k = 0; k < 3; ++k) { int o = first + int(g() % unsigned(count)); if (o != first + i) n["friends"].push_back(o); }
            all.push_back(n);
        }
    }
}
std::string Simulation::local(const json& n, const std::string& id) const {
    std::string area = n.value("area", "swaroop");
    if (area == "swaroop") return id;
    return content_["districts"][area]["local"].value(id, id);
}
json Simulation::where_is(const json& n) const {
    for (auto& i : s_["invites"])
        if (i["npc"] == n["id"] && i["status"] == "accepted" && minute() >= i["minute"].get<int64_t>() - 10 && minute() <= i["minute"].get<int64_t>() + 60)
            return {{"place", i["place"]}, {"doing", "waiting for you"}};
    int t = tod() - n["offset"].get<int>();
    int st = n["start"].get<int>() * 60, en = st + n["hours"].get<int>() * 60;
    auto at = [](const json& p, const char* d) { return json{{"place", p}, {"doing", d}}; };
    bool works = !weekend() || n["work"] == "cafe" || n["work"] == "shop" || n["work"] == "hospital" || n["work"] == "mycafe" || n["work"] == "dhaba" || n["work"] == "mart";
    if (t < 6 * 60 || t >= 22 * 60 + 30) return at(n["home"], "sleeping");
    if (works && t >= st && t < en) return at(n["work"], "working");
    if (t < 7 * 60 + 30 && n["id"].get<int>() % 4 == 0) return at(local(n, "park"), "on a morning walk");
    if (!works && t >= 10 * 60 && t < 13 * 60) return at(local(n, n["id"].get<int>() % 2 ? "temple" : "shop"), "enjoying the holiday");
    auto& biz = s_["business"];
    if (!biz.is_null() && biz["trading"].get<bool>() && n["id"].get<int>() % 11 == 3 && n.value("area", "swaroop") == business_area() && t >= std::max(en, 17 * 60) && t < 20 * 60) return at("mycafe", "having chai");
    if (t >= std::max(en, 16 * 60 + 30) && t < 20 * 60 + 30) return at(n["evening"], "relaxing");
    // A few step out for chai at the nearest stall, all day long.
    if (t >= 7 * 60 && t < 21 * 60 && (n["id"].get<int>() + tod() / 40) % 26 == 4) return at(local(n, "tapri"), "having chai");
    // People at home still step out: a different third of them each hour.
    if ((n["id"].get<int>() + tod() / 60) % 3 == 0) return at(n["home"], "walking in the lane");
    return at(n["home"], "at home");
}
json Simulation::npc_states() const {
    json out = json::array();
    for (auto& n : s_["npcs"]) {
        json w = where_is(n);
        out.push_back({{"id", n["id"]}, {"name", n["name"]}, {"female", n["female"]}, {"look", n["look"]}, {"job", n["job"]}, {"job_id", n["job_id"]}, {"area", n.value("area", "swaroop")},
                       {"place", w["place"]}, {"doing", w["doing"]}});
    }
    return out;
}
}  // namespace ks1
