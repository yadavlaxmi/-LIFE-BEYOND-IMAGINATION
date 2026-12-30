#include <algorithm>
#include <cmath>
#include <cstdio>
#include "ks1/simulation.hpp"
namespace ks1 {
std::string Simulation::stamp(int64_t m) const {
    static const char* d[] = {"Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"};
    char b[48];
    int day = int(m / kDayMin), t = int(m % kDayMin);
    std::snprintf(b, sizeof b, "Day %d %s %02d:%02d", day + 1, d[day % 7], t / 60, t % 60);
    return b;
}
void Simulation::emit(const std::string& type, const std::string& text, json extra) {
    extra["type"] = type;
    extra["text"] = text;
    extra["at"] = stamp(minute());
    events_.push_back(extra);
    auto& log = s_["log"];
    log.push_back({{"type", type}, {"text", text}, {"at", extra["at"]}});
    if (log.size() > 60) log.erase(log.begin());
}
double Simulation::needv(const char* k) const { return s_["player"]["needs"][k].get<double>(); }
void Simulation::need(const char* k, double d) {
    s_["player"]["needs"][k] = std::clamp(needv(k) + d, 0.0, 100.0);
}
double Simulation::skill(const std::string& n) const { return s_["player"]["skills"].value(n, 0.0); }
void Simulation::add_skill(const std::string& n, double a) {
    s_["player"]["skills"][n] = std::clamp(skill(n) + a, 0.0, 100.0);
}
const json* Simulation::place(const std::string& id) const {
    for (auto& p : content_["places"]) if (p["id"] == id) return &p;
    return nullptr;
}
const json* Simulation::career(const std::string& id) const {
    for (auto& p : content_["careers"]) if (p["id"] == id) return &p;
    return nullptr;
}
json* Simulation::npc(int id) {
    auto& n = s_["npcs"];
    return id >= 0 && id < int(n.size()) ? &n[id] : nullptr;
}
const json* Simulation::npc(int id) const {
    auto& n = s_["npcs"];
    return id >= 0 && id < int(n.size()) ? &n[id] : nullptr;
}
json& Simulation::rel(int id) {
    auto& r = s_["relationships"][std::to_string(id)];
    if (r.is_null())
        r = {{"trust", 10.0}, {"friendship", 0.0}, {"respect", 20.0}, {"affection", 0.0},
             {"met", stamp(minute())}, {"talks", 0}, {"last_day", -1}, {"gain_today", 0.0},
             {"contact", false}, {"memories", json::array()}, {"history", json::array()}};
    return r;
}
bool Simulation::place_open(const json& p) const {
    int o = p.value("open", 0), c = p.value("close", 24);
    if (weekend() && p.value("closed_sunday", false)) return false;
    return tod() >= o * 60 && tod() < c * 60;
}
double Simulation::roll() { return std::uniform_real_distribution<double>(0, 1)(rng_); }
}  // namespace ks1
