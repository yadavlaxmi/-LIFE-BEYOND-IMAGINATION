// KS-1 simulation core. No engine dependency: Godot uses it today through
// bridge/, and an Unreal module can link the same library later.
#pragma once
#include <cstdint>
#include <random>
#include <string>
#include <vector>
#include "json.hpp"

namespace ks1 {
using json = nlohmann::json;

constexpr int kSaveVersion = 1;
constexpr int kDayMin = 1440;

// Every state change goes through execute(). The UI, the world and the AI
// service all use the same gate, so nothing can "happen" unless a rule here
// allowed it.
class Simulation {
public:
    // content: parsed content.json (places, careers, npcs, items, courses).
    explicit Simulation(json content, uint32_t seed = 1);

    json new_game(const json& character);
    // {"cmd": "...", ...} -> {"ok": bool, "msg": "...", ...}
    json execute(const json& command);
    // Advance game time. Returns events raised (notifications, messages...).
    json advance(double minutes);

    json snapshot() const;          // Everything the HUD needs.
    json npc_states() const;        // Where every NPC is supposed to be now.
    json npc_context(int id) const; // Prompt context for the AI service.

    json save() const;
    bool load(const json& data, std::string& error);

    int64_t minute() const { return static_cast<int64_t>(clock_); }
    const json& state() const { return s_; }

private:
    json content_;
    json s_;            // Whole persistent state.
    double clock_ = 0;  // Minutes since day 0, 00:00 (a Monday).
    json events_ = json::array();
    std::mt19937 rng_;

    // time
    int day() const { return static_cast<int>(minute() / kDayMin); }
    int tod() const { return static_cast<int>(minute() % kDayMin); }
    bool weekend() const { return day() % 7 == 6; }
    std::string stamp(int64_t m) const;

    // helpers (support.cpp)
    void emit(const std::string& type, const std::string& text, json extra = json::object());
    void need(const char* key, double delta);
    double needv(const char* key) const;
    double skill(const std::string& name) const;
    void add_skill(const std::string& name, double amount);
    const json* place(const std::string& id) const;
    const json* career(const std::string& id) const;
    json* npc(int id);
    const json* npc(int id) const;
    json& rel(int id);
    bool place_open(const json& place) const;
    double roll();
    void pass(double minutes);  // All time passes through here.
    void new_hour();
    void new_day();

    // population.cpp
    void generate_population();
    void add_district_people();  // Everyone who lives outside the first district.
    std::string local(const json& npc, const std::string& id) const;  // "cafe" -> the cafe in their district.
    json where_is(const json& npc) const;

    // economy.cpp
    bool pay(int64_t amount, const std::string& method, const std::string& why, std::string& err);
    void credit(int64_t amount, const std::string& account, const std::string& why);
    json cmd_bank(const json& c);
    json cmd_buy(const json& c);
    json cmd_travel(const json& c);
    json cmd_metro(const json& c);
    void bill_rent();

    // vehicles.cpp
    json* vehicle(int id);
    json cmd_vehicle(const json& c);
    void vehicles_hour();

    // business.cpp
    json cmd_business(const json& c);
    json business_candidates() const;
    std::string business_area() const;
    void business_hour();
    void business_day();
    void close_business(const std::string& why);

    // life.cpp
    json cmd_sleep(const json& c);
    json cmd_study(const json& c);
    json cmd_simple(const json& c);
    void tick_needs(double minutes);
    json suggestions() const;

    // career.cpp
    json job_list() const;
    json cmd_apply(const json& c);
    json cmd_interview(const json& c);
    json cmd_offer(const json& c);
    json cmd_work(const json& c);
    json cmd_resign();
    double score_answer(const json& career, const std::string& topic, const std::string& text) const;

    // street.cpp
    void street_defaults();
    void add_friends();
    int stars() const;
    void add_heat(double h);
    void street_tick(double step, bool live);
    void ring();
    json cmd_call(const json& c);
    json cmd_street(const json& c);
    json steal(const json& c);

    // social.cpp
    json cmd_talk_start(const json& c);
    json cmd_say(const json& c);
    json cmd_apply_ai(const json& c);
    json cmd_invite(const json& c);
    void hourly_social();
    void check_invites();
    void remember(int id, const std::string& kind, const std::string& text, int weight);
    json shift(int id, double trust, double friendship, double respect, double affection);
    json local_reply(int id, const std::string& text);
    json run_action(int id, const json& action);
};

// text.cpp: small multilingual (Hindi / Hinglish / English) text tools.
struct Reading {
    std::string lang;                 // "hi", "hinglish" or "en"
    std::vector<std::string> intents; // greeting, job, help, thanks, ...
    double tone = 0;                  // -1 hostile .. +1 warm
    std::string topic;                // career id, if one was mentioned
};
Reading read_text(const std::string& text, const json& careers);
std::string lower_ascii(const std::string& s);
bool has_word(const std::string& hay, const std::string& needle);
}  // namespace ks1
