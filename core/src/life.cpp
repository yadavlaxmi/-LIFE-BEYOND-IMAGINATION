#include <algorithm>
#include "ks1/simulation.hpp"
namespace ks1 {
static json fail(const std::string& m) { return {{"ok", false}, {"msg", m}}; }
static json good(const std::string& m) { return {{"ok", true}, {"msg", m}}; }

void Simulation::tick_needs(double m) {
    double h = m / 60.0;
    need("hunger", -4.5 * h);
    need("thirst", -6.0 * h);
    need("energy", -4.0 * h);
    need("hygiene", -3.0 * h);
    if (needv("hunger") < 10 || needv("thirst") < 10) { need("health", -3 * h); need("happiness", -3 * h); }
    else if (needv("hunger") > 50 && needv("thirst") > 50) need("health", 1.0 * h);
    if (needv("hygiene") < 20) need("happiness", -1.5 * h);
}
json Simulation::cmd_sleep(const json& c) {
    if (c.value("place", "") != "home") return fail("You can only sleep at home.");
    double hours = std::clamp(c.value("hours", 8.0), 1.0, 10.0);
    // Sleep in half-hour steps so rent, invites and social events still happen.
    for (int i = 0; i < int(hours * 2); ++i) {
        json saved = s_["player"]["needs"];
        pass(30);
        for (auto k : {"hunger", "thirst"})
            s_["player"]["needs"][k] = (saved[k].get<double>() + needv(k)) / 2;  // Half rate asleep.
        s_["player"]["needs"]["energy"] = std::min(100.0, saved["energy"].get<double>() + 6.5);
    }
    need("happiness", 3);
    return good("You slept " + std::to_string(int(hours)) + " hours.");
}
json Simulation::cmd_study(const json& c) {
    std::string where = c.value("place", "");
    if (where != "home" && where != "library" && where != "klib") return fail("Study at home or in the library.");
    if (where != "home" && !place_open(*place(where))) return fail("The library is closed.");
    std::string sk = c.value("skill", "");
    auto& all = content_["skills"];
    if (!all.contains(sk)) return fail("Unknown subject.");
    if (needv("energy") < 15) return fail("You are too tired to study.");
    pass(120);
    double gain = (where != "home" ? 4.0 : 2.5) * (1.0 - skill(sk) / 130.0) * (needv("hunger") < 25 ? 0.6 : 1.0);
    add_skill(sk, gain);
    need("energy", -6);
    auto r = good("Two hours on " + all[sk].get<std::string>() + ".");
    r["gain"] = gain;
    r["skill"] = skill(sk);
    return r;
}
json Simulation::cmd_simple(const json& c) {
    std::string a = c["cmd"];
    if (a == "bathe") {
        if (c.value("place", "") != "home") return fail("Bathe at home.");
        s_["player"]["needs"]["hygiene"] = 100.0;
        need("happiness", 4);
        pass(20);
        return good("Fresh and clean.");
    }
    if (a == "water") {
        if (c.value("place", "") != "home") return fail("There is a water bottle at home.");
        need("thirst", 45);
        pass(2);
        return good("You drank water.");
    }
    if (a == "exercise") {
        if (c.value("place", "") != "park" && c.value("place", "") != "iit_ground") return fail("Exercise in the park.");
        if (needv("energy") < 20) return fail("You are too tired to exercise.");
        pass(45);
        need("energy", -10); need("health", 5); need("happiness", 7); need("hygiene", -15);
        add_skill("fitness", 1.8 * (1 - skill("fitness") / 130.0));
        return good("45 minutes of running and stretching.");
    }
    if (a == "note") {
        auto t = c.value("text", "");
        if (t.empty()) return fail("The note is empty.");
        s_["notes"].push_back({{"text", t.substr(0, 400)}, {"at", stamp(minute())}});
        return good("Note saved.");
    }
    if (a == "pay_rent") {
        int64_t due = s_["player"]["rent_due"];
        if (due <= 0) return fail("You owe no rent.");
        std::string err;
        if (!pay(due, "auto", "Overdue rent", err)) return fail(err);
        s_["player"]["rent_due"] = 0;
        return good("Overdue rent cleared.");
    }
    return fail("Unknown command: " + a);
}
json Simulation::suggestions() const {
    json out = json::array();
    auto& p = s_["player"];
    auto add = [&](const std::string& t, const std::string& pl) { out.push_back({{"text", t}, {"place", pl}}); };
    for (auto& i : s_["invites"])
        if (i["status"] == "accepted") add("You said yes to " + i["who"].get<std::string>() + ": " + i["when"].get<std::string>(), i["place"]);
    if (stars() > 0) add("The police want you. Get away and stay out of sight", "");
    for (auto& a : p["applications"])
        if (a["status"] == "interview") add("Interview for " + a["title"].get<std::string>() + ", " + a["when"].get<std::string>(), "office");
    if (needv("hunger") < 35 || needv("thirst") < 35) add("Eat and drink something", "cafe");
    if (needv("energy") < 25) add("Go home and sleep", "home");
    if (needv("hygiene") < 25) add("Take a bath", "home");
    if (p["job"].is_null() && p["applications"].empty()) add("Look at the Jobs app on your phone (Tab)", "");
    if (!p["job"].is_null() && p["job"]["last_day"].get<int>() != day() && !weekend()) add("Go to work today", p["job"]["place"]);
    auto& biz = s_["business"];
    if (!biz.is_null() && biz["stock"].get<int>() < 30) add("Your cafe is almost out of stock (phone, Business)", "mycafe");
    for (auto& v : s_["vehicles"]) if (v["fuel"].get<double>() < 0.6) add("Your " + v["name"].get<std::string>() + " needs petrol", "motors");
    if (needv("happiness") < 40) add("Take a walk in Moti Jheel park", "park");
    if (s_["relationships"].size() < 7) add("Say hello to someone new", "");
    return out;
}
}  // namespace ks1
