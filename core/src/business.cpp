#include <algorithm>
#include <cmath>
#include "ks1/simulation.hpp"
namespace ks1 {
static json fail(const std::string& m) { return {{"ok", false}, {"msg", m}}; }
static json good(const std::string& m) { return {{"ok", true}, {"msg", m}}; }
static std::string rs(int64_t n) { return "Rs " + std::to_string(n); }
constexpr int kEquipment = 12000, kUnitCost = 14, kMaxStock = 600, kWage = 450, kPerStaff = 12, kPlayerServes = 16;

static void book(json& b, const char* key, int64_t amount) { b["today"][key] = b["today"][key].get<int64_t>() + amount; }
static json fresh_day() { return {{"sales", 0}, {"stock", 0}, {"wages", 0}, {"rent", 0}, {"ads", 0}, {"served", 0}, {"lost", 0}}; }

std::string Simulation::business_area() const {
    for (auto& u : content_["units"]) if (u["id"] == s_["business"]["unit"]) return u.value("area", "swaroop");
    return "swaroop";
}
json Simulation::business_candidates() const {
    json out = json::array();
    std::string area = business_area();
    for (auto& n : s_["npcs"]) {
        if (n.value("area", "swaroop") != area) continue;
        auto key = n["id"].dump();
        bool known = s_["relationships"].contains(key);
        double trust = known ? s_["relationships"][key]["trust"].get<double>() : 0;
        bool looking = n["job_id"] == "seeker" && n["id"].get<int>() % 4 == 0;
        if (n["work"] == "mycafe" || !(looking || (known && trust >= 14 && (n["job_id"] == "seeker" || n["job_id"] == "waiter" || n["job_id"] == "cook")))) continue;
        out.push_back({{"id", n["id"]}, {"name", n["name"]}, {"job", n["job"]}, {"style", n["style"]}, {"known", known}});
        if (out.size() >= 8) break;
    }
    return out;
}
void Simulation::close_business(const std::string& why) {
    auto& b = s_["business"];
    for (auto& w : b["staff"]) { json& n = *npc(w["id"]); n["work"] = w["old_work"]; n["start"] = w["old_start"]; n["hours"] = w["old_hours"]; }
    int64_t left = b["till"];
    if (left > 0) credit(left, "bank", "Money left in the business");
    s_["player"]["career_log"].push_back({{"title", "Owner"}, {"company", b["name"]}, {"end", stamp(minute())}, {"why", "closed"}});
    emit("job", b["name"].get<std::string>() + " has closed. " + why);
    s_["business"] = nullptr;
}
json Simulation::cmd_business(const json& c) {
    std::string a = c["cmd"], err;
    auto& b = s_["business"];
    if (a == "biz_start") {
        if (!b.is_null()) return fail("You already run a cafe.");
        const json* u = nullptr;
        for (auto& x : content_["units"]) if (x["id"] == c.value("unit", "")) u = &x;
        if (!u) return fail("Go to a unit that is to let.");
        std::string name = c.value("name", "");
        if (name.empty() || name.size() > 60) return fail("Give your cafe a name.");
        int64_t cost = kEquipment + 2 * (*u)["rent"].get<int64_t>();
        if (!pay(cost, "auto", "Opened " + name + ": equipment and deposit", err)) return fail(err);
        b = {{"name", name}, {"unit", (*u)["id"]}, {"rent", (*u)["rent"]}, {"footfall", (*u)["footfall"]}, {"till", 0}, {"stock", 0}, {"price", 30}, {"open", 8}, {"close", 21},
             {"trading", true}, {"satisfaction", 55.0}, {"staff", json::array()}, {"ad_until", 0}, {"serving", false}, {"debt", 0}, {"today", fresh_day()}, {"history", json::array()}};
        emit("job", "You opened " + name + ". Buy stock and hire someone, or serve customers yourself.");
        return good("The keys are yours.");
    }
    if (b.is_null()) return fail("You don't run a business yet.");
    if (a == "biz_candidates") return {{"ok", true}, {"msg", ""}, {"people", business_candidates()}};
    if (a == "biz_stock") {
        int n = c.value("units", 0);
        if (n <= 0) return fail("Choose how much to buy.");
        if (b["stock"].get<int>() + n > kMaxStock) return fail("The store room holds " + std::to_string(kMaxStock) + " servings.");
        int64_t cost = int64_t(n) * kUnitCost, till = b["till"];
        if (till >= cost) b["till"] = till - cost;
        else if (!pay(cost, "auto", "Cafe stock", err)) return fail(err);
        b["stock"] = b["stock"].get<int>() + n;
        book(b, "stock", cost);
        return good(std::to_string(n) + " servings bought for " + rs(cost) + ".");
    }
    if (a == "biz_set") {
        int p = c.value("price", b["price"].get<int>()), o = c.value("open", b["open"].get<int>()), k = c.value("close", b["close"].get<int>());
        if (p < 10 || p > 100) return fail("Price must be Rs 10 to 100.");
        if (o < 5 || k > 24 || k - o < 2 || k - o > 16) return fail("Open for 2 to 16 hours between 5:00 and 24:00.");
        b["price"] = p; b["open"] = o; b["close"] = k; b["trading"] = c.value("trading", b["trading"].get<bool>());
        for (auto& w : b["staff"]) { json& n = *npc(w["id"]); n["start"] = o; n["hours"] = k - o; }
        return good("Saved.");
    }
    if (a == "biz_hire") {
        int id = c.value("id", -1);
        if (b["staff"].size() >= 3) return fail("There is room for three workers.");
        bool found = false;
        for (auto& x : business_candidates()) found |= x["id"] == id;
        if (!found) return fail("That person isn't looking for this work.");
        json& n = *npc(id);
        b["staff"].push_back({{"id", id}, {"name", n["name"]}, {"wage", kWage}, {"old_work", n["work"]}, {"old_start", n["start"]}, {"old_hours", n["hours"]}});
        n["work"] = "mycafe"; n["start"] = b["open"]; n["hours"] = b["close"].get<int>() - b["open"].get<int>();
        remember(id, "work", "you gave me a job at " + b["name"].get<std::string>(), 6);
        shift(id, 6, 3, 5, 0);
        return good(n["name"].get<std::string>() + " joined for " + rs(kWage) + " a day.");
    }
    if (a == "biz_fire") {
        auto& st = b["staff"];
        for (auto it = st.begin(); it != st.end(); ++it) {
            if ((*it)["id"] != c.value("id", -1)) continue;
            int id = (*it)["id"]; json& n = *npc(id);
            n["work"] = (*it)["old_work"]; n["start"] = (*it)["old_start"]; n["hours"] = (*it)["old_hours"];
            shift(id, -12, -8, -4, 0);
            remember(id, "work", "you let me go from the cafe", 5);
            std::string nm = (*it)["name"];
            st.erase(it);
            return good(nm + " no longer works for you.");
        }
        return fail("They don't work for you.");
    }
    if (a == "biz_ad") {
        if (b["ad_until"].get<int64_t>() > minute()) return fail("Your posters are still up.");
        if (!pay(600, "auto", "Cafe posters", err)) return fail(err);
        b["ad_until"] = minute() + 3 * kDayMin;
        book(b, "ads", 600);
        return good("Posters are up around the area for three days.");
    }
    if (a == "biz_take" || a == "biz_add") {
        int64_t n = c.value("amount", int64_t(0)), till = b["till"];
        if (n <= 0) return fail("Enter an amount above zero.");
        if (a == "biz_take") {
            if (n > till) return fail("The till has only " + rs(till) + ".");
            b["till"] = till - n; credit(n, "bank", "Taken from " + b["name"].get<std::string>());
        } else { if (!pay(n, "auto", "Put into " + b["name"].get<std::string>(), err)) return fail(err); b["till"] = till + n; }
        return good("Done. The till has " + rs(b["till"]) + ".");
    }
    if (a == "biz_serve") {
        if (c.value("place", "") != "mycafe") return fail("Go to your cafe to serve customers.");
        int h = tod() / 60;
        if (!b["trading"].get<bool>() || h < b["open"].get<int>() || h >= b["close"].get<int>()) return fail("Your cafe is closed now.");
        if (b["stock"].get<int>() == 0) return fail("There is nothing to sell. Buy stock first.");
        if (needv("energy") < 15) return fail("You are too tired.");
        int before = b["today"]["served"];
        int64_t sales = b["today"]["sales"];
        b["serving"] = true;
        pass(120 - tod() % 60);  // Finish on the hour.
        if (s_["business"].is_null()) return fail("Your business has closed.");
        b["serving"] = false;
        need("energy", -5);
        add_skill("business", 0.8); add_skill("cooking", 0.6); add_skill("communication", 0.4);
        if (tod() < 120) return good("You served until closing.");
        return good("You served customers. Sold " + std::to_string(b["today"]["served"].get<int>() - before) + " servings for " + rs(b["today"]["sales"].get<int64_t>() - sales) + ".");
    }
    if (a == "biz_close") { close_business("The equipment went back to the landlord."); return good("Your cafe is closed for good."); }
    return fail("Unknown command: " + a);
}
// Called on the hour, for the hour that has just ended.
void Simulation::business_hour() {
    auto& b = s_["business"];
    if (b.is_null() || !b["trading"].get<bool>()) return;
    int h = (tod() / 60 + 23) % 24;
    if (h < b["open"].get<int>() || h >= b["close"].get<int>()) return;
    static const double crowd[24] = {1, 0, 0, 0, 0, 2, 5, 9, 13, 12, 9, 8, 10, 11, 8, 8, 13, 18, 20, 18, 14, 9, 5, 2};
    double price = b["price"], sat = b["satisfaction"];
    double want = crowd[h] * b["footfall"].get<double>() * std::clamp(1.9 - price / 33.0, 0.05, 1.6) * (0.5 + sat / 100)
                * (s_["weather"] == "rain" ? 0.7 : 1.0) * (b["ad_until"].get<int64_t>() > minute() ? 1.3 : 1.0) * (0.85 + s_["player"]["reputation"].get<double>() / 333)
                * (weekend() ? 1.2 : 1.0) * (0.85 + 0.3 * roll());
    int demand = int(std::lround(want));
    int can = int(b["staff"].size()) * kPerStaff + (b["serving"].get<bool>() ? kPlayerServes : 0);
    int sold = std::min({demand, can, b["stock"].get<int>()});
    b["stock"] = b["stock"].get<int>() - sold;
    int64_t money = sold * b["price"].get<int64_t>();
    b["till"] = b["till"].get<int64_t>() + money;
    book(b, "sales", money); book(b, "served", sold); book(b, "lost", demand - sold);
    if (demand > 0) {
        double target = 100.0 * sold / demand - std::max(0.0, price - 35) * 1.2 + (b["serving"].get<bool>() ? skill("cooking") * 0.1 : 0);
        b["satisfaction"] = std::clamp(sat + (std::clamp(target, 0.0, 100.0) - sat) * 0.05, 0.0, 100.0);
    }
}
void Simulation::business_day() {
    auto& b = s_["business"];
    if (b.is_null()) return;
    auto charge = [&](int64_t n, const char* key) {
        std::string err; int64_t till = b["till"];
        if (till >= n) b["till"] = till - n;
        else if (!pay(n, "auto", std::string("Cafe ") + key, err)) return false;
        book(b, key, n);
        return true;
    };
    if (b["trading"].get<bool>())
        for (size_t i = b["staff"].size(); i-- > 0;) {
            if (charge(b["staff"][i]["wage"], "wages")) continue;
            int id = b["staff"][i]["id"]; std::string nm = b["staff"][i]["name"];
            execute({{"cmd", "biz_fire"}, {"id", id}});
            emit("job", nm + " quit because you couldn't pay wages.");
        }
    if (day() % 7 == 0) {
        if (charge(b["rent"], "rent")) b["debt"] = 0;
        else b["debt"] = b["debt"].get<int>() + 1;
    }
    json t = b["today"];
    int64_t profit = t["sales"].get<int64_t>();
    for (auto k : {"stock", "wages", "rent", "ads"}) profit -= t[k].get<int64_t>();
    t["profit"] = profit; t["day"] = day();
    b["history"].push_back(t);
    if (b["history"].size() > 30) b["history"].erase(b["history"].begin());
    b["today"] = fresh_day();
    if (t["served"].get<int>() + t["lost"].get<int>() > 0) emit("bank", b["name"].get<std::string>() + " yesterday: " + rs(t["sales"]) + " sales, " + (profit < 0 ? "loss " : "profit ") + rs(std::abs(profit)) + ".");
    if (b["debt"].get<int>() == 1 && day() % 7 == 0) emit("job", "You missed the cafe rent. Miss it again and you lose the unit.");
    if (b["debt"].get<int>() >= 2) close_business("The rent was not paid for two weeks.");
}
}  // namespace ks1
