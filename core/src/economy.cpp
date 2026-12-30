#include <algorithm>
#include <cmath>
#include "ks1/simulation.hpp"
namespace ks1 {
static json fail(const std::string& m) { return {{"ok", false}, {"msg", m}}; }
static json good(const std::string& m) { return {{"ok", true}, {"msg", m}}; }
static void record(json& s, int64_t amt, const std::string& acct, const std::string& why, const std::string& at) {
    auto& t = s["transactions"];
    t.push_back({{"amount", amt}, {"account", acct}, {"why", why}, {"at", at}});
    if (t.size() > 400) t.erase(t.begin());
}
bool Simulation::pay(int64_t amt, const std::string& method, const std::string& why, std::string& err) {
    if (amt < 0) { err = "Invalid amount."; return false; }
    auto& p = s_["player"];
    std::string acct = method;
    if (acct != "cash" && acct != "bank") acct = p["bank"].get<int64_t>() >= amt ? "bank" : "cash";
    if (p[acct].get<int64_t>() < amt) {
        err = "Not enough money: this costs Rs " + std::to_string(amt) + ".";
        return false;
    }
    p[acct] = p[acct].get<int64_t>() - amt;
    record(s_, -amt, acct, why, stamp(minute()));
    return true;
}
void Simulation::credit(int64_t amt, const std::string& acct, const std::string& why) {
    s_["player"][acct] = s_["player"][acct].get<int64_t>() + amt;
    record(s_, amt, acct, why, stamp(minute()));
}
json Simulation::cmd_bank(const json& c) {
    int64_t amt = c.value("amount", int64_t(0));
    if (amt <= 0) return fail("Enter an amount above zero.");
    auto& p = s_["player"];
    bool dep = c["cmd"] == "deposit";
    const char *from = dep ? "cash" : "bank", *to = dep ? "bank" : "cash";
    if (p[from].get<int64_t>() < amt) return fail(dep ? "You don't have that much cash." : "Your balance is too low.");
    p[from] = p[from].get<int64_t>() - amt;
    p[to] = p[to].get<int64_t>() + amt;
    record(s_, dep ? amt : -amt, "bank", dep ? "Cash deposit" : "Cash withdrawal", stamp(minute()));
    return good(dep ? "Deposited." : "Withdrawn.");
}
json Simulation::cmd_buy(const json& c) {
    const json* pl = place(c.value("place", ""));
    if (!pl) return fail("There is no such shop.");
    if (!place_open(*pl)) return fail(pl->value("name", "It") + " is closed now.");
    for (auto& it : content_["items"]) {
        if (it["id"] != c.value("item", "")) continue;
        auto& sold = (*pl)["sells"];
        if (std::find(sold.begin(), sold.end(), it["id"]) == sold.end()) return fail("They don't sell that here.");
        std::string err;
        if (!pay(it["price"], c.value("method", "auto"), it["name"], err)) return fail(err);
        for (auto& [k, v] : it["effects"].items()) need(k.c_str(), v);
        if (it.contains("outfit")) s_["player"]["look"]["outfit"] = it["outfit"];
        pass(it.value("minutes", 5));
        return good("You had: " + it["name"].get<std::string>() + ".");
    }
    return fail("Unknown item.");
}
json Simulation::cmd_travel(const json& c) {
    const json* pl = place(c.value("place", ""));
    if (!pl) return fail("Unknown destination.");
    double m = std::max(0.0, c.value("metres", 0.0));
    int64_t fare = std::max<int64_t>(20, int64_t(20 + m / 1000.0 * 14));
    std::string err;
    if (!pay(fare, "auto", "Auto-rickshaw to " + (*pl)["name"].get<std::string>(), err)) return fail(err);
    double mins = 3 + m / 1000.0 * 4;
    pass(mins);
    auto r = good("Auto fare Rs " + std::to_string(fare) + ".");
    r["fare"] = fare;
    return r;
}
// {"from": station} lists trains; adding "to" rides one.
json Simulation::cmd_metro(const json& c) {
    const json *from = nullptr, *to = nullptr;
    for (auto& s : content_["metro"]) {
        if (s["id"] == c.value("from", "")) from = &s;
        if (s["id"] == c.value("to", "")) to = &s;
    }
    if (!from) return fail("Go to a metro station first.");
    if (!place_open(*place((*from)["id"]))) return fail("The metro runs from 6:00 to 22:00.");
    auto trip = [&](const json& s) {
        double km = std::abs(s["km"].get<double>() - (*from)["km"].get<double>());
        return json{{"id", s["id"]}, {"name", (*place(s["id"]))["name"]}, {"fare", 10 + 5 * int(km / 2)}, {"minutes", 4 + int(std::lround(km * 2))}};
    };
    if (!c.contains("to")) {
        auto r = good("");
        r["trains"] = json::array();
        for (auto& s : content_["metro"]) if (&s != from) r["trains"].push_back(trip(s));
        return r;
    }
    if (!to || to == from) return fail("Choose another station.");
    json t = trip(*to);
    std::string err;
    if (!pay(t["fare"], "auto", "Metro to " + t["name"].get<std::string>(), err)) return fail(err);
    pass(t["minutes"].get<double>());
    auto r = good("Metro fare Rs " + std::to_string(t["fare"].get<int>()) + ".");
    r["fare"] = t["fare"];
    return r;
}
void Simulation::bill_rent() {
    int64_t rent = s_["player"]["rent"];
    std::string err;
    if (pay(rent, "auto", "Weekly rent, electricity and internet", err)) {
        s_["player"]["rent_due"] = 0;
        emit("bank", "Weekly rent and bills paid: Rs " + std::to_string(rent));
    } else {
        s_["player"]["rent_due"] = s_["player"]["rent_due"].get<int64_t>() + rent;
        need("happiness", -15);
        s_["player"]["reputation"] = std::max(0.0, s_["player"]["reputation"].get<double>() - 5);
        emit("bank", "You could not pay rent. You now owe Rs " + std::to_string(s_["player"]["rent_due"].get<int64_t>()));
    }
}
}  // namespace ks1
