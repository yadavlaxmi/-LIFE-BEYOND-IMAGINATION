#include <algorithm>
#include <cmath>
#include "ks1/simulation.hpp"
namespace ks1 {
static json fail(const std::string& m) { return {{"ok", false}, {"msg", m}}; }
static json good(const std::string& m) { return {{"ok", true}, {"msg", m}}; }
// The built map is small, so each real metre counts as twelve for fuel and wear.
constexpr double kDistanceScale = 12.0;
constexpr int kTow = 300;

json* Simulation::vehicle(int id) {
    for (auto& v : s_["vehicles"]) if (v["id"] == id) return &v;
    return nullptr;
}
json Simulation::cmd_vehicle(const json& c) {
    std::string a = c["cmd"], err;
    bool at_garage = c.value("place", "") == "motors";
    if (a == "vehicle_buy" || a == "vehicle_rent") {
        if (!at_garage) return fail("Go to Gumti Motors first.");
        if (!place_open(*place("motors"))) return fail("Gumti Motors is closed.");
        const json* t = nullptr;
        for (auto& x : content_["vehicles"]) if (x["id"] == c.value("type", "")) t = &x;
        if (!t) return fail("They don't have that vehicle.");
        if (s_["vehicles"].size() >= 4) return fail("You have room for four vehicles.");
        bool rent = a == "vehicle_rent";
        int64_t cost = (*t)[rent ? "rent" : "price"];
        if (rent && cost == 0) return fail("That one isn't for rent.");
        std::string nm = (*t)["name"];
        if (!pay(cost, "auto", (rent ? "One day's rent: " : "Bought: ") + nm, err)) return fail(err);
        int id = s_["next_vehicle"];
        s_["next_vehicle"] = id + 1;
        s_["vehicles"].push_back({{"id", id}, {"type", (*t)["id"]}, {"name", nm}, {"kind", (*t)["kind"]}, {"top", (*t)["top"]}, {"fuel", (*t)["tank"].get<double>() * 0.5},
            {"tank", (*t)["tank"]}, {"condition", nm.rfind("Used", 0) == 0 ? 70.0 : 100.0}, {"rented_until", rent ? json(minute() + kDayMin) : json(nullptr)},
            {"km", 0.0}, {"x", c.value("x", 0.0)}, {"z", c.value("z", 0.0)}, {"yaw", c.value("yaw", 0.0)}, {"on_road", false}});
        auto r = good(rent ? nm + " is yours until this time tomorrow." : "You own a " + nm + "!");
        r["vehicle"] = id;
        if (!rent) need("happiness", 15);
        return r;
    }
    json* v = vehicle(c.value("vehicle", 0));
    if (!v) return fail("You don't have that vehicle.");
    const json* t = nullptr;
    for (auto& x : content_["vehicles"]) if (x["id"] == (*v)["type"]) t = &x;
    if (!t) return fail("Unknown vehicle type.");
    bool rented = !(*v)["rented_until"].is_null();
    double fuel = (*v)["fuel"], cond = (*v)["condition"];
    if (a == "vehicle_drive") {
        double km = std::clamp(c.value("metres", 0.0), 0.0, 2000.0) / 1000 * kDistanceScale;
        (*v)["fuel"] = std::max(0.0, fuel - km / (*t)["kmpl"].get<double>());
        (*v)["km"] = (*v)["km"].get<double>() + km;
        cond -= km * (*t)["wear"].get<double>() * 0.03;
        double hit = std::clamp(c.value("hit", 0.0), 0.0, 40.0);
        if (hit > 0) { cond -= hit * 0.8; need("health", -hit * 0.4); }
        (*v)["condition"] = std::clamp(cond, 0.0, 100.0);
        json r = good("");
        if (c.value("person", false)) {
            s_["player"]["reputation"] = std::max(0.0, s_["player"]["reputation"].get<double>() - 5);
            need("happiness", -6);
            int64_t due = std::min<int64_t>(500, s_["player"]["bank"].get<int64_t>() + s_["player"]["cash"].get<int64_t>());
            if (pay(due, "auto", "Fine: careless driving", err) || pay(s_["player"]["cash"], "cash", "Fine: careless driving", err))
                emit("bank", "You bumped into someone. They are shaken but fine. Careless driving fine.");
        }
        r["stopped"] = (*v)["fuel"] == 0.0 || (*v)["condition"] == 0.0;
        return r;
    }
    if (a == "vehicle_park") {
        for (auto k : {"x", "z", "yaw"}) (*v)[k] = c.value(k, (*v)[k].get<double>());
        (*v)["on_road"] = c.value("on_road", false);
        return good((*v)["on_road"].get<bool>() ? "This is a main road. You may get a parking fine." : "");
    }
    if (a == "vehicle_refuel") {
        if (!at_garage) return fail("There is no petrol here.");
        if (!place_open(*place("motors"))) return fail("The pump is closed.");
        double want = (*v)["tank"].get<double>() - fuel, rate = content_["petrol"].get<double>();
        if (want < 0.1) return fail("The tank is full.");
        int64_t money = std::max(s_["player"]["bank"].get<int64_t>(), s_["player"]["cash"].get<int64_t>());
        want = std::min(want, money / rate);
        int64_t cost = int64_t(std::ceil(want * rate));
        if (want < 0.1 || !pay(std::min(cost, money), "auto", "Petrol", err)) return fail("You can't afford petrol.");
        (*v)["fuel"] = fuel + want;
        pass(4);
        return good("Filled " + std::to_string(want).substr(0, want >= 10 ? 4 : 3) + " litres for Rs " + std::to_string(std::min(cost, money)) + ".");
    }
    if (a == "vehicle_repair") {
        if (!at_garage) return fail("Repairs are done at Gumti Motors.");
        if (rented) return fail("The garage looks after rented vehicles.");
        if (cond > 95) return fail("It doesn't need repairs.");
        int64_t cost = 100 + int64_t((100 - cond) * (*t)["price"].get<double>() / 2500);
        if (!pay(cost, "auto", "Repairs: " + (*v)["name"].get<std::string>(), err)) return fail(err);
        (*v)["condition"] = 100.0;
        pass(45);
        return good("Repaired for Rs " + std::to_string(cost) + ".");
    }
    if (a == "vehicle_rescue") {  // Works anywhere, so nobody gets stuck.
        if (!pay(kTow, "auto", "Roadside help", err)) return fail(err);
        (*v)["fuel"] = std::max(fuel, 1.0);
        (*v)["condition"] = std::max(cond, 15.0);
        for (auto k : {"x", "z", "yaw"}) (*v)[k] = c.value(k, (*v)[k].get<double>());
        (*v)["on_road"] = false;
        pass(20);
        return good("A mechanic brought it to you with a litre of petrol.");
    }
    if (a == "vehicle_sell") {
        if (!at_garage) return fail("Sell it at Gumti Motors.");
        if (rented) return fail("You can't sell a rented vehicle.");
        int64_t value = int64_t((*t)["price"].get<double>() * (0.35 + 0.35 * cond / 100));
        std::string nm = (*v)["name"];
        int id = (*v)["id"];
        auto& all = s_["vehicles"];
        for (auto it = all.begin(); it != all.end(); ++it) if ((*it)["id"] == id) { all.erase(it); break; }
        credit(value, "bank", "Sold: " + nm);
        return good("Sold for Rs " + std::to_string(value) + ".");
    }
    return fail("Unknown command: " + a);
}
void Simulation::vehicles_hour() {
    auto& all = s_["vehicles"];
    for (auto it = all.begin(); it != all.end();) {
        if (!(*it)["rented_until"].is_null() && minute() >= (*it)["rented_until"].get<int64_t>()) {
            emit("life", "Your rental is over. Gumti Motors collected the " + (*it)["name"].get<std::string>() + ".");
            it = all.erase(it);
            continue;
        }
        int h = tod() / 60;
        if ((*it)["on_road"].get<bool>() && h >= 8 && h <= 20 && roll() < 0.3) {
            std::string err;
            if (pay(300, "auto", "Parking fine", err)) emit("bank", "Parking fine: Rs 300. Don't leave it on a main road.");
            (*it)["on_road"] = false;  // One fine for each time it is parked.
        }
        ++it;
    }
}
}  // namespace ks1
