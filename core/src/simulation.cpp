#include <cmath>
#include "ks1/simulation.hpp"
namespace ks1 {
static json fail(const std::string& m) { return {{"ok", false}, {"msg", m}}; }

Simulation::Simulation(json content, uint32_t seed) : content_(std::move(content)), rng_(seed) {
    s_ = {{"player", nullptr}, {"npcs", json::array()}, {"seed", seed}};
}
json Simulation::new_game(const json& c) {
    std::string name = c.value("name", "");
    int age = c.value("age", 0);
    if (name.empty() || name.size() > 40) return fail("Enter a name (up to 40 characters).");
    if (age < 18 || age > 70) return fail("Age must be 18 to 70.");
    const json* bg = nullptr;
    for (auto& b : content_["backgrounds"]) if (b["id"] == c.value("background", "")) bg = &b;
    if (!bg) return fail("Choose a background.");
    std::string edu = c.value("education", "class12");
    if (!content_["education"].contains(edu)) return fail("Choose an education level.");
    json skills = json::object();
    for (auto& [k, v] : content_["skills"].items()) skills[k] = 5.0;
    for (auto& [k, v] : (*bg)["skills"].items()) skills[k] = double(v);
    s_["player"] = {
        {"name", name}, {"age", age}, {"look", c.value("look", json::object())},
        {"personality", c.value("personality", "calm")}, {"education", edu}, {"background", (*bg)["id"]},
        {"interests", c.value("interests", json::array())},
        {"cash", (*bg)["cash"]}, {"bank", (*bg)["bank"]}, {"rent", 900}, {"rent_due", 0},
        {"reputation", 50.0}, {"confidence", 50.0},
        {"needs", {{"health", 90.0}, {"energy", 85.0}, {"hunger", 65.0}, {"thirst", 65.0}, {"happiness", 60.0}, {"hygiene", 70.0}}},
        {"skills", skills}, {"job", nullptr}, {"applications", json::array()}, {"career_log", json::array()}, {"referrals", json::array()}};
    s_["relationships"] = json::object();
    s_["invites"] = json::array();
    s_["messages"] = json::array();
    s_["transactions"] = json::array();
    s_["log"] = json::array();
    s_["notes"] = json::array();
    s_["interview"] = nullptr;
    s_["weather"] = "clear";
    s_["next_invite"] = 1;
    s_["vehicles"] = json::array();
    s_["next_vehicle"] = 1;
    s_["business"] = nullptr;
    clock_ = 7 * 60;
    events_ = json::array();
    generate_population();
    for (auto k : {"heat", "last_seen", "fights", "call", "next_call", "old_friends", "rang"}) s_.erase(k);
    street_defaults();
    emit("life", "Good morning, " + name + ". It's your first day in Kanpur.");
    return {{"ok", true}, {"msg", "Welcome to Kanpur."}};
}
void Simulation::pass(double m) {
    bool live = m <= 5;
    while (m > 1e-9) {
        double to_hour = 60.0 - std::fmod(clock_, 60.0);
        double step = std::min(m, to_hour);
        tick_needs(step);
        bool hour = step >= to_hour - 1e-9;
        clock_ = hour ? std::round((clock_ + step) / 60.0) * 60.0 : clock_ + step;
        m -= step;
        street_tick(step, live);
        if (hour) {
            if (tod() == 0) new_day();
            new_hour();
        }
    }
}
void Simulation::new_hour() {
    int h = tod() / 60;
    if (h % 6 == 0) {
        double r = roll();
        s_["weather"] = r < 0.55 ? "clear" : r < 0.8 ? "haze" : r < 0.9 ? "rain" : "fog";
    }
    check_invites();
    vehicles_hour();
    business_hour();
    if (h >= 9 && h <= 20) hourly_social();
    for (auto& a : s_["player"]["applications"])
        if (a["status"] == "interview" && minute() > a["minute"].get<int64_t>() + 120) {
            a["status"] = "missed";
            s_["player"]["reputation"] = std::max(0.0, s_["player"]["reputation"].get<double>() - 4);
            emit("job", "You missed your interview at " + a["company"].get<std::string>() + ".");
        }
}
void Simulation::new_day() {
    if (day() % 7 == 0) bill_rent();
    business_day();
    auto& p = s_["player"];
    if (!p["job"].is_null() && (day() - 1) % 7 != 6 && p["job"]["last_day"].get<int>() < day() - 1 && p["job"]["start_day"].get<int>() < day()) {
        auto& j = p["job"];
        j["missed"] = j["missed"].get<int>() + 1;
        j["performance"] = std::max(0.0, j["performance"].get<double>() - 12);
        if (j["missed"].get<int>() >= 3) {
            emit("job", j["company"].get<std::string>() + " let you go after three missed days.");
            p["career_log"].push_back({{"title", j["title"]}, {"company", j["company"]}, {"end", stamp(minute())}, {"why", "dismissed"}});
            p["reputation"] = std::max(0.0, p["reputation"].get<double>() - 10);
            p["job"] = nullptr;
        } else emit("job", "You missed work yesterday. Your manager is not happy.");
    }
}
json Simulation::advance(double m) {
    if (!s_["player"].is_null() && m > 0) pass(std::min(m, 1440.0));
    json out = events_;
    events_ = json::array();
    return out;
}
json Simulation::execute(const json& c) {
    try {
        if (!c.is_object() || !c.contains("cmd") || !c["cmd"].is_string()) return fail("Malformed command.");
        std::string a = c["cmd"];
        if (a == "new_game") return new_game(c.value("character", json::object()));
        if (s_["player"].is_null()) return fail("Start or load a game first.");
        if (a == "deposit" || a == "withdraw") return cmd_bank(c);
        if (a == "buy") return cmd_buy(c);
        if (a == "travel") return cmd_travel(c);
        if (a == "metro") return cmd_metro(c);
        if (a == "sleep") return cmd_sleep(c);
        if (a == "study") return cmd_study(c);
        if (a == "jobs") return {{"ok", true}, {"jobs", job_list()}};
        if (a == "apply") return cmd_apply(c);
        if (a == "interview") return cmd_interview(c);
        if (a == "offer") return cmd_offer(c);
        if (a == "work") return cmd_work(c);
        if (a == "resign") return cmd_resign();
        if (a == "talk_start") return cmd_talk_start(c);
        if (a == "say") return cmd_say(c);
        if (a == "apply_ai") return cmd_apply_ai(c);
        if (a == "invite_reply") return cmd_invite(c);
        if (a == "call") return cmd_call(c);
        if (a == "hit" || a == "hurt" || a == "spotted" || a == "arrest") return cmd_street(c);
        if (a.rfind("vehicle_", 0) == 0) return cmd_vehicle(c);
        if (a.rfind("biz_", 0) == 0) return cmd_business(c);
        return cmd_simple(c);
    } catch (const json::exception& e) {
        return fail(std::string("Bad command data: ") + e.what());
    }
}
json Simulation::snapshot() const {
    if (s_["player"].is_null()) return {{"started", false}};
    json contacts = json::array();
    for (auto& [k, r] : s_["relationships"].items()) {
        const json* n = npc(std::stoi(k));
        contacts.push_back({{"id", std::stoi(k)}, {"name", (*n)["name"]}, {"job", (*n)["job"]}, {"trust", r["trust"]},
                            {"friendship", r["friendship"]}, {"respect", r["respect"]}, {"affection", r["affection"]},
                            {"contact", r["contact"]}, {"bond", r.value("bond", "")}, {"met", r["met"]}, {"memories", r["memories"]}, {"history", r["history"]}});
    }
    return {{"started", true}, {"player", s_["player"]}, {"minute", minute()}, {"tod", tod()}, {"day", day()},
            {"stamp", stamp(minute())}, {"weekend", weekend()}, {"weather", s_["weather"]}, {"contacts", contacts},
            {"invites", s_["invites"]}, {"messages", s_["messages"]}, {"transactions", s_["transactions"]},
            {"log", s_["log"]}, {"notes", s_["notes"]}, {"interview", s_["interview"]}, {"vehicles", s_["vehicles"]}, {"business", s_["business"]}, {"stars", stars()}, {"call", s_["call"]}, {"suggestions", suggestions()}};
}
json Simulation::save() const { return {{"game", "KS-1"}, {"version", kSaveVersion}, {"clock", clock_}, {"state", s_}}; }
bool Simulation::load(const json& d, std::string& err) {
    if (!d.is_object() || d.value("game", "") != "KS-1") { err = "This is not a KS-1 save."; return false; }
    if (d.value("version", 0) != kSaveVersion) { err = "This save is from a different version."; return false; }
    for (auto k : {"player", "npcs", "relationships", "invites", "messages", "transactions", "log", "notes", "interview", "weather"})
        if (!d.contains("state") || !d["state"].contains(k)) { err = std::string("The save is damaged (missing ") + k + ")."; return false; }
    if (!d["state"]["player"].is_object() || !d["clock"].is_number()) { err = "The save is damaged."; return false; }
    s_ = d["state"];
    // Saves from before vehicles and businesses existed.
    if (!s_.contains("vehicles")) { s_["vehicles"] = json::array(); s_["next_vehicle"] = 1; }
    if (!s_.contains("business")) s_["business"] = nullptr;
    add_district_people();  // Saves from before Kalyanpur existed.
    clock_ = d["clock"];
    street_defaults();
    events_ = json::array();
    rng_.seed(uint32_t(minute() * 31 + s_.value("seed", 1)));
    return true;
}
}  // namespace ks1
