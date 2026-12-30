#include <algorithm>
#include <cmath>
#include "ks1/simulation.hpp"
// Street life: old friends, phone calls, fights, and what the police do about it.
namespace ks1 {
static json fail(const std::string& m) { return {{"ok", false}, {"msg", m}}; }
static json good(const std::string& m) { return {{"ok", true}, {"msg", m}}; }

// Also called for saves made before friends and police existed.
void Simulation::street_defaults() {
    if (!s_.contains("heat")) s_["heat"] = 0.0;
    if (!s_.contains("last_seen")) s_["last_seen"] = 0;
    if (!s_.contains("fights")) s_["fights"] = json::object();
    if (!s_.contains("call")) s_["call"] = nullptr;
    if (!s_.contains("next_call")) s_["next_call"] = minute() + 12;
    if (!s_.contains("old_friends")) { s_["old_friends"] = true; add_friends(); }
}
// Four people from this side of the city and one from Kalyanpur knew you before the game began.
void Simulation::add_friends() {
    static const char* bond[] = {"You were in the same class at school", "You grew up in the same lane", "You played cricket together every Sunday", "You shared a hostel room", "Your families know each other"};
    int k = 0;
    for (auto& [area, want] : {std::pair<std::string, int>{"swaroop", 4}, {"kalyanpur", 1}}) {
        std::vector<std::pair<double, int>> best;
        for (auto& n : s_["npcs"]) {
            int id = n["id"];
            // The first two people are for the player to meet.
            if (id < 2 || n.value("area", "swaroop") != area || s_["relationships"].contains(std::to_string(id))) continue;
            double shared = 0;
            for (auto& a : n["interests"]) for (auto& b : s_["player"]["interests"]) shared += a == b;
            best.push_back({std::abs(n["age"].get<int>() - s_["player"]["age"].get<int>()) - shared * 3, id});
        }
        std::sort(best.begin(), best.end());
        for (int i = 0; i < want && i < int(best.size()); ++i, ++k) {
            auto& r = rel(best[i].second);
            r["trust"] = 48.0 - k * 3; r["friendship"] = 55.0 - k * 4; r["respect"] = 40.0; r["affection"] = 10.0;
            r["contact"] = true; r["met"] = "Before the game"; r["bond"] = bond[k % 5];
            r["history"].push_back({{"at", "Before the game"}, {"text", bond[k % 5]}});
        }
    }
}
int Simulation::stars() const {
    double h = s_.value("heat", 0.0);
    return h < 10 ? 0 : h < 40 ? 1 : h < 70 ? 2 : 3;
}
void Simulation::add_heat(double h) {
    int before = stars();
    s_["heat"] = std::clamp(s_["heat"].get<double>() + h, 0.0, 100.0);
    if (h > 0) s_["last_seen"] = minute();
    if (stars() > before) emit("police", stars() == 1 ? "Someone called the police." : "The police are looking for you.");
}
void Simulation::street_tick(double step, bool live) {
    // People forget after a while, unless the police can see you.
    if (s_["heat"].get<double>() > 0 && minute() > s_["last_seen"].get<int64_t>() + 8) {
        bool was = stars() > 0;
        s_["heat"] = std::max(0.0, s_["heat"].get<double>() - step * 0.7);
        if (was && stars() == 0) emit("police", "The police have stopped looking for you.");
    }
    auto& c = s_["call"];
    if (!c.is_null() && minute() > c["until"].get<int64_t>()) {
        std::string who = c["name"];
        s_["messages"].push_back({{"from", who}, {"npc", c["npc"]}, {"text", "Missed call. Call me back when you're free."}, {"at", stamp(minute())}});
        emit("message", "Missed call from " + who);
        s_["call"] = nullptr;
    }
    // The phone rings only while you are playing, not during a skipped hour.
    if (live && s_["call"].is_null() && minute() >= s_["next_call"].get<int64_t>()) ring();
}
void Simulation::ring() {
    s_["next_call"] = minute() + 100 + int(roll() * 160);
    if (tod() < 7 * 60 || tod() > 21 * 60) return;
    std::vector<int> ids;
    for (auto& [k, r] : s_["relationships"].items()) {
        int id = std::stoi(k);
        if (r["contact"].get<bool>() && r["friendship"].get<double>() >= 20 && where_is(*npc(id))["doing"] != "sleeping") ids.push_back(id);
    }
    if (ids.empty()) return;
    bool first = !s_.contains("rang");  // The first call of a life is always an invitation for chai.
    s_["rang"] = true;
    if (first) {
        std::vector<int> free;
        for (int i : ids) if (where_is(*npc(i))["doing"] != "working" && npc(i)->value("area", "swaroop") == "swaroop") free.push_back(i);
        if (!free.empty()) ids = free;
    }
    int id = ids[size_t(roll() * ids.size()) % ids.size()];
    double r = roll();
    std::string kind = first || r < 0.5 ? "tapri" : r < 0.7 ? "park" : "chat";
    for (auto& i : s_["invites"]) if (i["npc"] == id && (i["status"] == "pending" || i["status"] == "accepted")) kind = "chat";
    if (kind != "chat" && where_is(*npc(id))["doing"] == "working") kind = "chat";
    s_["call"] = {{"npc", id}, {"name", (*npc(id))["name"]}, {"kind", kind}, {"until", minute() + 25}};
    emit("call", (*npc(id))["name"].get<std::string>() + " is calling.");
}
json Simulation::cmd_call(const json& c) {
    json call = s_["call"];
    if (call.is_null()) return fail("Nobody is calling.");
    s_["call"] = nullptr;
    int id = call["npc"];
    if (!c.value("accept", false)) { shift(id, 0, -0.5, 0, 0); return good("You declined the call."); }
    std::string kind = call["kind"];
    auto& lines = content_["calls"][kind];
    std::string say = lines[size_t(roll() * lines.size()) % lines.size()];
    for (size_t p; (p = say.find("{player}")) != std::string::npos;) say.replace(p, 8, s_["player"]["name"].get<std::string>());
    json out = {{"ok", true}, {"msg", ""}, {"id", id}, {"name", call["name"]}, {"job", (*npc(id))["job"]}, {"say", say}, {"invite", nullptr}};
    if (kind != "chat") {
        json a = run_action(id, {{"type", "invite"}, {"place", kind}, {"from_npc", true}, {"soon", true}});
        if (a["ok"].get<bool>()) out["invite"] = s_["invites"].back();
    }
    rel(id)["talks"] = rel(id)["talks"].get<int>() + 1;
    out["delta"] = shift(id, 1, 2, 0, 0);
    need("happiness", 3);
    return out;
}
json Simulation::cmd_street(const json& c) {
    std::string a = c["cmd"], err;
    auto& p = s_["player"];
    int seen = std::clamp(c.value("seen", 0), 0, 5);
    auto lose_name = [&](double d) { p["reputation"] = std::max(0.0, p["reputation"].get<double>() - d); };
    if (a == "hit") {  // The player strikes someone. id -1 is a rider or an officer, told apart by tag.
        std::string kind = c.value("kind", "punch"), who = c.value("who", "npc"), tag = c.value("tag", "");
        int id = c.value("id", -1);
        json* n = npc(id);
        if (who == "npc" && !n) return fail("Nobody is there.");
        if (needv("energy") < 4) return fail("You are too tired to fight.");
        auto& F = s_["fights"];
        for (auto it = F.begin(); it != F.end();) if (minute() > (*it)["at"].get<int64_t>() + 30) it = F.erase(it); else ++it;
        std::string key = n ? std::to_string(id) : who + tag;
        bool first = !F.contains(key);
        if (first) F[key] = {{"hp", who == "police" ? 95.0 : n && (*n)["job_id"] == "coach" ? 85.0 : 60.0}, {"at", minute()}};
        double dmg = (kind == "kick" ? 22 : 14) * (1 + skill("fitness") / 150) * (needv("energy") < 15 ? 0.6 : 1.0);
        double hp = std::max(0.0, F[key]["hp"].get<double>() - dmg);
        F[key]["hp"] = hp; F[key]["at"] = minute();
        need("energy", kind == "kick" ? -2.0 : -1.2);
        add_heat((who == "police" ? 25 : first ? 8 + 4 * seen : 2) + (hp <= 0 ? 8 : 0));
        if (first) lose_name(2);
        bool brave = who != "npc";
        if (n) {
            brave = (*n)["style"] == "blunt" || (*n)["friendly"].get<double>() < 0.45 || (*n)["job_id"] == "coach";
            if (first) {
                auto& r = rel(id);
                if (r["friendship"].get<double>() > 30) brave = false;
                shift(id, -25, -20, -15, -5);
                remember(id, "insult", "you hit me", 9);
                r["history"].push_back({{"at", stamp(minute())}, {"text", "You hit them"}});
                for (auto& i : s_["invites"]) if (i["npc"] == id && (i["status"] == "pending" || i["status"] == "accepted")) i["status"] = "cancelled";
            }
        }
        json out = good("");
        out["hp"] = hp; out["down"] = hp <= 0; out["does"] = hp <= 0 ? "down" : brave && hp > 18 ? "fight" : "flee";
        if (hp <= 0) F.erase(key);  // They get up again, sore but safe.
        return out;
    }
    if (a == "hurt") {  // Someone strikes the player.
        double d = c.value("kind", "punch") == "kick" ? 10 : 7;
        need("health", -(c.value("blocked", false) ? d * 0.2 : d));
        json out = good("");
        out["down"] = needv("health") <= 8;
        if (out["down"].get<bool>()) {
            int64_t bill = std::min<int64_t>(600, std::max(p["bank"].get<int64_t>(), p["cash"].get<int64_t>()));
            if (bill > 0) pay(bill, "auto", "Hospital treatment", err);
            pass(180);
            p["needs"]["health"] = 50.0;
            need("energy", 25); need("hunger", 20); need("thirst", 30); need("happiness", -10);
            s_["heat"] = 0.0;
            out["msg"] = "You wake up at LLR Hospital three hours later. The bill was Rs " + std::to_string(bill) + ".";
        }
        return out;
    }
    if (a == "spotted") { if (stars() > 0) s_["last_seen"] = minute(); return good(""); }
    if (a == "arrest") {
        int st = stars();
        if (st == 0) return fail("The police have no reason to stop you.");
        int64_t fine = std::min<int64_t>(st * 700, std::max(p["bank"].get<int64_t>(), p["cash"].get<int64_t>()));
        if (fine > 0) pay(fine, "auto", "Police fine", err);
        auto& all = s_["vehicles"];
        bool back = false;
        for (auto it = all.begin(); it != all.end();) if (it->value("stolen", false)) { it = all.erase(it); back = true; } else ++it;
        lose_name(st * 4);
        need("happiness", -8 * st);
        s_["heat"] = 0.0;
        pass(st * 90);
        std::string m = "Arrested. You paid a fine of Rs " + std::to_string(fine) + " and were let go after a few hours." + (back ? " The stolen vehicle went back to its owner." : "");
        emit("police", m);
        json out = good("");
        out["fine"] = fine;
        return out;
    }
    return fail("Unknown command: " + a);
}
// A scooter or motorcycle that isn't yours. There are no papers, so no garage will touch it.
json Simulation::steal(const json& c) {
    std::string kind = c.value("kind", "scooter");
    const json* t = nullptr;
    for (auto& x : content_["vehicles"]) if (x["kind"] == kind && kind != "car" && !t) t = &x;
    if (!t) return fail("You can't take that.");
    auto& all = s_["vehicles"];
    for (auto it = all.begin(); it != all.end();) if (it->value("stolen", false)) it = all.erase(it); else ++it;  // The last one is left behind.
    if (all.size() >= 4) return fail("You have room for four vehicles.");
    bool rider = c.value("rider", false);
    int seen = std::clamp(c.value("seen", 0), 0, 5), id = s_["next_vehicle"];
    s_["next_vehicle"] = id + 1;
    all.push_back({{"id", id}, {"type", (*t)["id"]}, {"name", kind == "bike" ? "Stolen motorcycle" : "Stolen scooter"}, {"kind", kind}, {"top", (*t)["top"]},
        {"fuel", (*t)["tank"].get<double>() * (0.25 + roll() * 0.6)}, {"tank", (*t)["tank"]}, {"condition", 60 + roll() * 30}, {"rented_until", nullptr}, {"stolen", true}, {"paint", c.value("paint", -1)},
        {"km", 0.0}, {"x", c.value("x", 0.0)}, {"z", c.value("z", 0.0)}, {"yaw", c.value("yaw", 0.0)}, {"on_road", false}});
    auto& rep = s_["player"]["reputation"];
    rep = std::max(0.0, rep.get<double>() - (rider ? 5 : 3));
    add_heat((rider ? 35 : seen ? 6 : 0) + 6 * seen);
    json r = good(rider ? "You took it from its owner." : seen ? "Someone saw you take it." : "Nobody saw you.");
    r["vehicle"] = id;
    return r;
}
}  // namespace ks1
