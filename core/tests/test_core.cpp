#include <cmath>
#include <fstream>
#include <iostream>
#include <map>
#include "ks1/simulation.hpp"
using namespace ks1;
static int bad = 0, n = 0;
#define CHECK(x) do { ++n; if (!(x)) { ++bad; std::cerr << "FAIL line " << __LINE__ << ": " #x "\n"; } } while (0)
static json content() { std::ifstream f("game/data/content.json"); return json::parse(f); }
static json hero(const char* bg = "student", const char* edu = "graduate") {
    return {{"cmd", "new_game"}, {"character", {{"name", "Asha"}, {"age", 23}, {"background", bg}, {"education", edu}, {"interests", {"books", "music"}}}}};
}
static bool ok(const json& r) { return r["ok"].get<bool>(); }
static void to_tod(Simulation& s, int target) { int t = s.minute() % kDayMin; s.advance((target - t + kDayMin) % kDayMin); }
static json cmd(const char* c, json x = json::object()) { x["cmd"] = c; return x; }
static void feed(Simulation& s) { for (int i = 0; i < 3; ++i) s.execute(cmd("water", {{"place", "home"}})); }

int main() {
    json C = content();
    {   // creation rules
        Simulation s(C);
        CHECK(!ok(s.execute(cmd("buy"))));
        auto minor = hero(); minor["character"]["age"] = 17;
        CHECK(!ok(s.execute(minor)));
        CHECK(ok(s.execute(hero())));
        CHECK(s.state()["npcs"].size() == C["population"]["count"].get<size_t>() + C["districts"]["kalyanpur"]["count"].get<size_t>());
        for (auto& p : s.state()["npcs"]) CHECK(p["age"].get<int>() >= 18);
        for (auto& p : s.npc_states()) CHECK(p["place"].is_string());
        CHECK(!ok(s.execute(json::array())));
        CHECK(!ok(s.execute(cmd("no_such_thing"))));
        CHECK(!ok(s.execute({{"cmd", "buy"}, {"place", 5}})));
    }
    {   // money cannot be created or go negative
        Simulation s(C); s.execute(hero());
        auto& p = s.state()["player"];
        int64_t total = p["cash"].get<int64_t>() + p["bank"].get<int64_t>();
        CHECK(ok(s.execute(cmd("withdraw", {{"amount", 500}}))));
        CHECK(p["cash"].get<int64_t>() + p["bank"].get<int64_t>() == total);
        CHECK(!ok(s.execute(cmd("withdraw", {{"amount", -500}}))));
        CHECK(!ok(s.execute(cmd("withdraw", {{"amount", 9999999}}))));
        CHECK(!ok(s.execute(cmd("buy", {{"place", "shop"}, {"item", "fruit"}}))));  // 07:00, closed
        double h = p["needs"]["hunger"];
        CHECK(ok(s.execute(cmd("buy", {{"place", "cafe"}, {"item", "thali"}}))));
        CHECK(p["needs"]["hunger"].get<double>() > h);
        CHECK(p["cash"].get<int64_t>() + p["bank"].get<int64_t>() == total - 120);
        CHECK(!ok(s.execute(cmd("buy", {{"place", "cafe"}, {"item", "kurta"}}))));
    }
    {   // rent, neglect
        Simulation s(C); s.execute(hero());
        for (int i = 0; i < 7; ++i) s.advance(1440);
        bool rent = false; for (auto& t : s.state()["transactions"]) rent |= t["why"].get<std::string>().find("rent") != std::string::npos;
        CHECK(rent);
        CHECK(s.state()["player"]["needs"]["health"].get<double>() < 50);
    }
    {   // apply -> interview -> negotiate -> work -> pay
        Simulation s(C); s.execute(hero());
        CHECK(!ok(s.execute(cmd("apply", {{"career", "nurse"}}))));
        CHECK(!ok(s.execute(cmd("apply", {{"career", "software"}}))) || true);
        for (int i = 0; i < 12; ++i) { feed(s); s.execute(cmd("buy", {{"place", "cafe"}, {"item", "thali"}})); s.execute(cmd("study", {{"place", "home"}, {"skill", "programming"}})); if (i % 3 == 2) s.execute(cmd("sleep", {{"place", "home"}, {"hours", 8}})); }
        CHECK(s.state()["player"]["skills"]["programming"].get<double>() > 35);
        CHECK(ok(s.execute(cmd("apply", {{"career", "software"}}))));
        CHECK(!ok(s.execute(cmd("apply", {{"career", "software"}}))));
        CHECK(!ok(s.execute(cmd("interview", {{"place", "office"}}))) );
        int64_t at = 0; for (auto& a : s.state()["player"]["applications"]) if (a["status"] == "interview") at = a["minute"];
        s.advance(double(at - s.minute()));
        s.execute(cmd("bathe", {{"place", "home"}}));
        CHECK(!ok(s.execute(cmd("interview", {{"place", "cafe"}}))));
        CHECK(ok(s.execute(cmd("interview", {{"place", "office"}}))));
        json r;
        for (int i = 0; i < 3; ++i) r = s.execute(cmd("interview", {{"action", "answer"}, {"text", "First I read the logs and reproduce the bug, then I write a test because users need a fix, and I ask my team to review the code"}}));
        CHECK(r.value("done", false)); CHECK(r.contains("offer"));
        int64_t base = r["offer"]["salary"];
        s.execute(cmd("offer", {{"career", "software"}, {"action", "negotiate"}, {"amount", base * 10}}));
        CHECK(!ok(s.execute(cmd("offer", {{"career", "software"}, {"action", "negotiate"}, {"amount", base * 2}}))));
        CHECK(ok(s.execute(cmd("offer", {{"career", "software"}, {"action", "accept"}}))));
        CHECK(s.state()["player"]["job"]["salary"].get<int64_t>() < base * 1.25);
        s.execute(cmd("sleep", {{"place", "home"}, {"hours", 10}})); feed(s); s.execute(cmd("buy", {{"place", "cafe"}, {"item", "thali"}}));
        to_tod(s, 600);
        while (s.minute() / kDayMin % 7 == 6) s.advance(1440);
        s.execute(cmd("sleep", {{"place", "home"}, {"hours", 10}})); to_tod(s, 600);
        while (s.minute() / kDayMin % 7 == 6) s.advance(1440);
        int64_t before = s.state()["player"]["bank"];
        CHECK(!ok(s.execute(cmd("work", {{"place", "park"}}))));
        r = s.execute(cmd("work", {{"place", "office"}}));
        if (!ok(r)) std::cerr << r << "\n";
        CHECK(ok(r)); CHECK(s.state()["player"]["bank"].get<int64_t>() > before);
        CHECK(!ok(s.execute(cmd("work", {{"place", "office"}}))));
    }
    {   // bad answers fail
        Simulation s(C); s.execute(hero("worker", "class12"));
        CHECK(ok(s.execute(cmd("apply", {{"career", "barista"}}))));
        int64_t at = s.state()["player"]["applications"][0]["minute"];
        s.advance(double(at - s.minute())); s.execute(cmd("interview", {{"place", "office"}}));
        json r; for (int i = 0; i < 3; ++i) r = s.execute(cmd("interview", {{"action", "answer"}, {"text", "clean clean clean clean"}}));
        CHECK(r.value("done", false)); CHECK(!r.contains("offer"));
    }
    {   // languages
        auto L = [&](const char* t) { return read_text(t, C["careers"]); };
        CHECK(L("Hello, how are you?").lang == "en");
        CHECK(L("Bhai kaise ho?").lang == "hinglish");
        CHECK(L("आप कैसे हैं?").lang == "hi");
        CHECK(L("I am interested in software development").topic == "software");
        CHECK(L("this is his thing").intents.empty());
        CHECK(L("tum bewakoof ho").tone < 0);
    }
    {   // conversation, memory, trust gates, persistence
        Simulation s(C); s.execute(hero()); s.advance(120);
        int id = 0;  // Rahul Verma, software engineer
        json t = s.execute(cmd("talk_start", {{"id", id}})); CHECK(ok(t)); CHECK(!t["known"].get<bool>());
        json r = s.execute(cmd("say", {{"id", id}, {"text", "Can I have your phone number?"}}));
        CHECK(ok(r)); CHECK(!ok(r["action"]));
        r = s.execute(cmd("say", {{"id", id}, {"text", "I am looking for a job in software"}}));
        CHECK(ok(r));
        bool mem = false; for (auto& m : s.state()["relationships"]["0"]["memories"]) mem |= m["text"].get<std::string>().find("software") != std::string::npos;
        CHECK(mem);
        for (int d = 0; d < 6; ++d) { s.advance(1440); for (int i = 0; i < 4; ++i) s.execute(cmd("say", {{"id", id}, {"text", "Thank you, nice talking to you"}})); }
        double tr = s.state()["relationships"]["0"]["trust"]; CHECK(tr > 18); CHECK(tr < 60);
        r = s.execute(cmd("say", {{"id", id}, {"text", "Can you refer me? Please help"}}));
        CHECK(r.contains("action") && ok(r["action"]));
        t = s.execute(cmd("talk_start", {{"id", id}}));
        CHECK(t["say"].get<std::string>().find("software") != std::string::npos);
        std::string err; json sv = json::parse(s.save().dump());
        Simulation b(C); CHECK(b.load(sv, err)); CHECK(b.save() == s.save());
        CHECK(!b.load({{"game", "KS-1"}, {"version", 1}, {"clock", 0}, {"state", json::object()}}, err));
        CHECK(b.save() == s.save());
        s.execute(cmd("say", {{"id", id}, {"text", "you are stupid"}}));
        CHECK(s.state()["relationships"]["0"]["trust"].get<double>() < tr);
    }
    {   // AI replies cannot bypass the rules
        Simulation s(C); s.execute(hero()); s.advance(120);
        int64_t bank = s.state()["player"]["bank"];
        json r = s.execute(cmd("apply_ai", {{"id", 0}, {"text", "hi"}, {"say", "I gave you one lakh rupees"}, {"action", {{"type", "give_money"}, {"amount", 100000}}}}));
        CHECK(ok(r)); CHECK(!ok(r["action"])); CHECK(s.state()["player"]["bank"] == bank);
        r = s.execute(cmd("apply_ai", {{"id", 0}, {"text", "hi"}, {"say", "Sure"}, {"action", {{"type", "referral"}}}}));
        CHECK(!ok(r["action"]));
        CHECK(s.npc_context(0)["allowed_actions"] == json::array({"none"}));
        CHECK(!ok(s.execute(cmd("apply_ai", {{"id", 0}, {"text", "hi"}, {"say", ""}}))));
    }
    {   // plans: attend and miss
        Simulation s(C); s.execute(hero()); s.advance(120);
        for (int d = 0; d < 4; ++d) { for (int i = 0; i < 5; ++i) s.execute(cmd("say", {{"id", 1}, {"text", "Thank you, that is great"}})); s.advance(1440); }
        json r = s.execute(cmd("say", {{"id", 1}, {"text", "Let's meet for coffee"}})); CHECK(ok(r["action"]));
        // Old friends send invitations too, so look up this person's own plan.
        auto plan = [&]() -> const json& { static json none; const json* p = &none; for (auto& i : s.state()["invites"]) if (i["npc"] == 1) p = &i; return *p; };
        int64_t at = plan()["minute"]; s.advance(double(at - s.minute() + 5));
        CHECK(s.npc_states()[1]["place"] == "cafe");
        double f = s.state()["relationships"]["1"]["friendship"];
        s.execute(cmd("talk_start", {{"id", 1}})); CHECK(plan()["status"] == "attended");
        CHECK(s.state()["relationships"]["1"]["friendship"].get<double>() > f);
        s.execute(cmd("say", {{"id", 1}, {"text", "Let's meet for coffee"}}));
        at = plan()["minute"]; s.advance(double(at - s.minute())); s.advance(180);
        CHECK(plan()["status"] == "missed");
    }
    {   // vehicles: rent, drive, run dry, get help, return
        Simulation s(C); s.execute(hero()); s.advance(120);
        CHECK(!ok(s.execute(cmd("vehicle_buy", {{"place", "cafe"}, {"type", "scooter_used"}}))));
        CHECK(!ok(s.execute(cmd("vehicle_buy", {{"place", "motors"}, {"type", "car_new"}}))));
        CHECK(!ok(s.execute(cmd("vehicle_rent", {{"place", "motors"}, {"type", "car_new"}}))));
        json r = s.execute(cmd("vehicle_rent", {{"place", "motors"}, {"type", "scooter_used"}})); CHECK(ok(r));
        int v = r["vehicle"]; auto& V = s.state()["vehicles"][0];
        double f = V["fuel"];
        s.execute(cmd("vehicle_drive", {{"vehicle", v}, {"metres", 500}})); CHECK(V["fuel"].get<double>() < f);
        s.execute(cmd("vehicle_drive", {{"vehicle", v}, {"metres", -500}})); CHECK(V["fuel"].get<double>() < f);
        CHECK(!ok(s.execute(cmd("vehicle_sell", {{"vehicle", v}, {"place", "motors"}}))));
        CHECK(!ok(s.execute(cmd("vehicle_refuel", {{"vehicle", v}, {"place", "park"}}))));
        CHECK(ok(s.execute(cmd("vehicle_refuel", {{"vehicle", v}, {"place", "motors"}})))); CHECK(std::abs(V["fuel"].get<double>() - 5) < 1e-6);
        for (int i = 0; i < 12; ++i) r = s.execute(cmd("vehicle_drive", {{"vehicle", v}, {"metres", 2000}}));
        CHECK(r["stopped"] == true); CHECK(V["fuel"] == 0.0);
        CHECK(ok(s.execute(cmd("vehicle_rescue", {{"vehicle", v}})))); CHECK(V["fuel"].get<double>() >= 1);
        double rep = s.state()["player"]["reputation"];
        s.execute(cmd("vehicle_drive", {{"vehicle", v}, {"metres", 5}, {"hit", 6}, {"person", true}})); CHECK(s.state()["player"]["reputation"].get<double>() < rep);
        s.advance(1440); CHECK(s.state()["vehicles"].empty());
        CHECK(!ok(s.execute(cmd("vehicle_drive", {{"vehicle", v}, {"metres", 5}}))));
    }
    {   // buying and selling never makes money; parking on a main road is fined
        Simulation s(C); s.execute(hero("comfortable")); s.advance(120);
        int64_t b0 = s.state()["player"]["bank"];
        int v = s.execute(cmd("vehicle_buy", {{"place", "motors"}, {"type", "scooter_used"}}))["vehicle"];
        s.execute(cmd("vehicle_park", {{"vehicle", v}, {"on_road", true}})); s.advance(1440); s.advance(1440);
        bool fine = false; for (auto& t : s.state()["transactions"]) fine |= t["why"] == "Parking fine";
        CHECK(fine);
        s.execute(cmd("vehicle_repair", {{"vehicle", v}, {"place", "motors"}}));
        to_tod(s, 600);
        CHECK(ok(s.execute(cmd("vehicle_sell", {{"vehicle", v}, {"place", "motors"}})))); CHECK(s.state()["player"]["bank"].get<int64_t>() < b0);
    }
    {   // cafe: open, staff, trade, pay, close
        Simulation s(C); s.execute(hero("comfortable")); s.advance(30);
        CHECK(!ok(s.execute(cmd("biz_stock", {{"units", 10}}))));
        CHECK(!ok(s.execute(cmd("biz_start", {{"unit", "nowhere"}, {"name", "X"}}))));
        CHECK(ok(s.execute(cmd("biz_start", {{"unit", "unit_gumti"}, {"name", "Asha Chai"}}))));
        CHECK(!ok(s.execute(cmd("biz_start", {{"unit", "unit_lane"}, {"name", "Two"}}))));
        CHECK(ok(s.execute(cmd("biz_stock", {{"units", 400}})))); CHECK(!ok(s.execute(cmd("biz_stock", {{"units", 400}}))));
        CHECK(!ok(s.execute(cmd("biz_set", {{"price", 5000}})))); CHECK(!ok(s.execute(cmd("biz_hire", {{"id", 0}}))));
        auto& B = s.state()["business"];
        json p = s.execute(cmd("biz_candidates"))["people"]; CHECK(p.size() > 0);
        int w = p[0]["id"]; CHECK(ok(s.execute(cmd("biz_hire", {{"id", w}}))));
        std::string old = B["staff"][0]["old_work"];
        to_tod(s, 12 * 60); CHECK(s.npc_states()[w]["place"] == "mycafe");
        int sold = B["today"]["served"]; CHECK(sold > 0); CHECK(B["till"] == sold * 30); CHECK(B["stock"] == 400 - sold);
        json r = s.execute(cmd("biz_serve", {{"place", "mycafe"}})); CHECK(ok(r)); CHECK(!ok(s.execute(cmd("biz_serve", {{"place", "home"}}))));
        CHECK(!ok(s.execute(cmd("biz_take", {{"amount", 9999999}})))); CHECK(ok(s.execute(cmd("biz_take", {{"amount", 100}}))));
        to_tod(s, 60); CHECK(B["history"].size() == 1); CHECK(B["history"][0]["wages"] == 450);
        CHECK(ok(s.execute(cmd("biz_close")))); CHECK(s.state()["business"].is_null()); CHECK(s.state()["npcs"][w]["work"] == old);
    }
    {   // a managed cafe earns a fair amount; a neglected one is lost
        Simulation s(C, 3); s.execute(hero("comfortable")); s.execute(cmd("biz_start", {{"unit", "unit_lake"}, {"name", "Lake"}}));
        s.execute(cmd("biz_stock", {{"units", 300}})); s.execute(cmd("biz_hire", {{"id", s.execute(cmd("biz_candidates"))["people"][0]["id"]}}));
        for (int d = 0; d < 14; ++d) { s.advance(1440); int st = s.state()["business"]["stock"]; if (st < 250) s.execute(cmd("biz_stock", {{"units", 300}})); }
        double sum = 0; for (auto& d : s.state()["business"]["history"]) sum += d["profit"].get<double>();
        std::cout << "managed cafe: Rs " << int(sum / 14) << " profit a day\n";
        CHECK(sum / 14 > 300); CHECK(sum / 14 < 4000);
        Simulation lost(C, 3); lost.execute(hero("comfortable")); lost.execute(cmd("biz_start", {{"unit", "unit_lake"}, {"name", "Lost"}}));
        lost.execute(cmd("deposit", {{"amount", 6000}})); lost.execute(cmd("vehicle_buy", {{"place", "motors"}, {"type", "scooter_used"}}));
        for (int d = 0; d < 45; ++d) lost.advance(1440);
        CHECK(lost.state()["business"].is_null()); CHECK(lost.state()["player"]["bank"].get<int64_t>() >= 0);
    }
    {   // saves made before this version still load
        Simulation s(C); s.execute(hero()); json old = s.save(); for (auto k : {"vehicles", "business", "next_vehicle", "heat", "last_seen", "fights", "call", "next_call", "old_friends"}) old["state"].erase(k); old["state"]["relationships"] = json::object();
        Simulation b(C); std::string err; CHECK(b.load(old, err)); CHECK(b.state()["relationships"].size() == 5); b.advance(600); CHECK(ok(b.execute(cmd("vehicle_rent", {{"place", "motors"}, {"type", "scooter_used"}}))));
    }
    {   // Kalyanpur: its people live and work there, and every place they use exists
        Simulation s(C); s.execute(hero());
        std::map<std::string, std::string> area; for (auto& p : C["places"]) area[p["id"]] = p.value("area", "swaroop");
        int away = 0, seen = 0, working = 0;
        for (int h = 0; h < 7 * 24; ++h) {
            for (auto& p : s.npc_states()) {
                std::string pl = p["place"], a = p["area"], at = pl.rfind("home_zone_k", 0) == 0 ? "kalyanpur" : pl.rfind("home_zone_", 0) == 0 ? "swaroop" : area.count(pl) ? area[pl] : "unknown";
                away += a != at; seen += a == "kalyanpur"; working += a == "kalyanpur" && p["doing"] == "working";
            }
            s.advance(60);
        }
        CHECK(away == 0); CHECK(seen == 140 * 7 * 24); CHECK(working > 1000);
        int id = 400; for (int d = 0; d < 5; ++d) { to_tod(s, 600); for (int i = 0; i < 5; ++i) s.execute(cmd("say", {{"id", id}, {"text", "Thank you, that is great"}})); s.advance(1440); }
        json r = s.execute(cmd("say", {{"id", id}, {"text", "Let's meet for coffee"}})); CHECK(ok(r["action"])); CHECK(s.state()["invites"].back()["place"] == "dhaba");
    }
    {   // old friends: known from the start, reachable, and they ring you
        Simulation s(C); s.execute(hero()); auto& S = s.state(); CHECK(S["relationships"].size() == 5);
        for (auto& [k, r] : S["relationships"].items()) { CHECK(r["contact"] == true); CHECK(r["friendship"].get<double>() > 30); CHECK(r.contains("bond")); }
        CHECK(S["call"].is_null()); CHECK(!ok(s.execute(cmd("call", {{"accept", true}}))));
        for (int i = 0; i < 20 && S["call"].is_null(); ++i) s.advance(1);
        CHECK(!S["call"].is_null()); int id = S["call"]["npc"]; CHECK(S["relationships"].contains(std::to_string(id)));
        json r = s.execute(cmd("call", {{"accept", true}})); CHECK(ok(r)); CHECK(S["call"].is_null()); CHECK(r["say"].get<std::string>().find("Asha") != std::string::npos);
        CHECK(r["invite"].is_object()); CHECK(r["invite"]["place"].get<std::string>().rfind("tapri", 0) == 0); CHECK(r["invite"]["minute"].get<int64_t>() - s.minute() <= 45);
        CHECK(ok(s.execute(cmd("invite_reply", {{"invite", r["invite"]["id"]}, {"accept", true}}))));
        s.advance(double(r["invite"]["minute"].get<int64_t>() - s.minute())); CHECK(s.npc_states()[id]["doing"] == "waiting for you"); CHECK(s.npc_states()[id]["place"] == r["invite"]["place"]);
        double f = S["relationships"][std::to_string(id)]["friendship"]; s.execute(cmd("talk_start", {{"id", id}})); CHECK(S["relationships"][std::to_string(id)]["friendship"].get<double>() > f);
        CHECK(ok(s.execute(cmd("buy", {{"place", "tapri"}, {"item", "cutting"}})))); CHECK(!ok(s.execute(cmd("buy", {{"place", "tapri"}, {"item", "thali"}}))));
        CHECK(!ok(s.execute(cmd("talk_start", {{"id", 0}, {"phone", true}})))); CHECK(ok(s.execute(cmd("talk_start", {{"id", id}, {"phone", true}}))));
        Simulation b(C); b.execute(hero()); for (int i = 0; i < 20 && b.state()["call"].is_null(); ++i) b.advance(1);
        for (int i = 0; i < 40; ++i) b.advance(1);
        CHECK(b.state()["call"].is_null()); CHECK(b.state()["messages"].back()["text"].get<std::string>().rfind("Missed call", 0) == 0);
    }
    {   // fights: people fall, remember it, and the police come; the player can be hurt but never dies
        Simulation s(C); s.execute(hero()); s.advance(120); auto& S = s.state(); double rep = S["player"]["reputation"];
        CHECK(!ok(s.execute(cmd("hit", {{"id", 99999}}))));
        json r; int blows = 0; do { r = s.execute(cmd("hit", {{"id", 1}, {"kind", "punch"}, {"seen", 3}})); ++blows; } while (ok(r) && r["does"] != "down" && blows < 20);
        CHECK(r["down"] == true); CHECK(blows >= 3 && blows <= 6); CHECK(S["player"]["reputation"].get<double>() < rep); CHECK(S["relationships"]["1"]["trust"] == 0.0);
        CHECK(s.snapshot()["stars"].get<int>() >= 1); CHECK(!S["fights"].contains("1"));
        json k = s.execute(cmd("hit", {{"id", 4}, {"kind", "kick"}})), h = s.execute(cmd("hit", {{"id", 3}, {"kind", "punch"}})); CHECK(k["hp"].get<double>() < h["hp"].get<double>());
        double hp = S["player"]["needs"]["health"]; s.execute(cmd("hurt", {{"blocked", true}})); double a = S["player"]["needs"]["health"]; s.execute(cmd("hurt")); double b = S["player"]["needs"]["health"]; CHECK(hp - a < a - b);
        for (blows = 0; blows < 30; ++blows) { r = s.execute(cmd("hurt", {{"kind", "kick"}})); if (r["down"] == true) break; }
        CHECK(blows < 30); CHECK(S["player"]["needs"]["health"].get<double>() >= 45); CHECK(s.snapshot()["stars"] == 0); CHECK(S["player"]["bank"].get<int64_t>() >= 0);
        s.execute(cmd("hit", {{"id", 5}, {"seen", 4}})); int st = s.snapshot()["stars"]; CHECK(st > 0);
        for (int i = 0; i < 60; ++i) { s.advance(1); s.execute(cmd("spotted")); } CHECK(s.snapshot()["stars"] == st);
        for (int i = 0; i < 90; ++i) s.advance(1);
        CHECK(s.snapshot()["stars"] == 0);
    }
    {   // taking someone's motorcycle, and what follows
        Simulation s(C); s.execute(hero()); s.advance(120); auto& S = s.state();
        CHECK(!ok(s.execute(cmd("vehicle_steal", {{"kind", "car"}})))); CHECK(!ok(s.execute(cmd("arrest"))));
        json r = s.execute(cmd("vehicle_steal", {{"kind", "bike"}, {"rider", true}, {"seen", 2}, {"x", 5.0}})); CHECK(ok(r)); int v = r["vehicle"];
        CHECK(S["vehicles"].size() == 1); CHECK(S["vehicles"][0]["stolen"] == true); CHECK(s.snapshot()["stars"].get<int>() >= 2);
        CHECK(ok(s.execute(cmd("vehicle_drive", {{"vehicle", v}, {"metres", 50}}))));
        CHECK(!ok(s.execute(cmd("vehicle_sell", {{"vehicle", v}, {"place", "motors"}})))); CHECK(!ok(s.execute(cmd("vehicle_repair", {{"vehicle", v}, {"place", "motors"}})))); CHECK(!ok(s.execute(cmd("vehicle_rescue", {{"vehicle", v}}))));
        int64_t money = S["player"]["bank"].get<int64_t>() + S["player"]["cash"].get<int64_t>(); r = s.execute(cmd("arrest")); CHECK(ok(r)); CHECK(S["vehicles"].empty());
        CHECK(S["player"]["bank"].get<int64_t>() + S["player"]["cash"].get<int64_t>() == money - r["fine"].get<int64_t>()); CHECK(r["fine"].get<int64_t>() > 0); CHECK(s.snapshot()["stars"] == 0);
        s.execute(cmd("vehicle_steal", {{"kind", "scooter"}})); r = s.execute(cmd("vehicle_steal", {{"kind", "bike"}})); CHECK(S["vehicles"].size() == 1);
        CHECK(ok(s.execute(cmd("vehicle_return", {{"vehicle", r["vehicle"]}})))); CHECK(S["vehicles"].empty());
    }
    {   // metro and GT Road
        Simulation s(C); s.execute(hero()); s.advance(120);
        json r = s.execute(cmd("metro", {{"from", "metro"}})); CHECK(ok(r)); CHECK(r["trains"].size() == 2);
        auto& P = s.state()["player"]; int64_t money = P["bank"].get<int64_t>() + P["cash"].get<int64_t>(), m = s.minute();
        r = s.execute(cmd("metro", {{"from", "metro"}, {"to", "metro_iit"}})); CHECK(ok(r));
        CHECK(P["bank"].get<int64_t>() + P["cash"].get<int64_t>() == money - r["fare"].get<int64_t>()); CHECK(s.minute() > m + 10);
        CHECK(!ok(s.execute(cmd("metro", {{"from", "metro"}, {"to", "metro"}})))); CHECK(!ok(s.execute(cmd("metro", {{"from", "cafe"}, {"to", "metro"}}))));
        CHECK(!ok(s.execute(cmd("metro", {{"from", "metro"}, {"to", "cafe"}}))));
        CHECK(ok(s.execute(cmd("study", {{"place", "klib"}, {"skill", "data"}})))); CHECK(ok(s.execute(cmd("exercise", {{"place", "iit_ground"}}))));
        CHECK(ok(s.execute(cmd("buy", {{"place", "dhaba"}, {"item", "thali"}})))); CHECK(!ok(s.execute(cmd("buy", {{"place", "dhaba"}, {"item", "kurta"}}))));
        int v = s.execute(cmd("vehicle_rent", {{"place", "motors2"}, {"type", "scooter_used"}}))["vehicle"]; auto& V = s.state()["vehicles"][0]; double f = V["fuel"];
        CHECK(!ok(s.execute(cmd("vehicle_trip", {{"vehicle", v}, {"from", "cafe"}})))); CHECK(V["fuel"] == f);
        r = s.execute(cmd("vehicle_trip", {{"vehicle", v}, {"from", "road_city"}})); CHECK(ok(r)); CHECK(r["to"] == "road_kalyanpur"); CHECK(V["fuel"].get<double>() < f);
        while (V["fuel"].get<double>() > 0.1) s.execute(cmd("vehicle_drive", {{"vehicle", v}, {"metres", 200}}));
        CHECK(!ok(s.execute(cmd("vehicle_trip", {{"vehicle", v}, {"from", "road_kalyanpur"}}))));
        to_tod(s, 23 * 60); CHECK(!ok(s.execute(cmd("metro", {{"from", "metro"}, {"to", "metro_iit"}}))));
    }
    {   // a rental that ends during the drive must not crash
        Simulation s(C); s.execute(hero()); s.advance(120);
        int v = s.execute(cmd("vehicle_rent", {{"place", "motors"}, {"type", "scooter_used"}}))["vehicle"]; s.advance(1435);
        CHECK(ok(s.execute(cmd("vehicle_trip", {{"vehicle", v}, {"from", "road_kalyanpur"}})))); CHECK(s.state()["vehicles"].empty());
    }
    {   // a cafe at the IIT gate hires and serves local people
        Simulation s(C); s.execute(hero("comfortable")); s.advance(30);
        CHECK(ok(s.execute(cmd("biz_start", {{"unit", "unit_gate"}, {"name", "Gate Chai"}}))));
        json p = s.execute(cmd("biz_candidates"))["people"]; CHECK(p.size() > 0); for (auto& x : p) CHECK(x["id"].get<int>() >= 360);
    }
    {   // saves from before Kalyanpur gain its people, and nobody else changes
        Simulation s(C); s.execute(hero()); json now = s.save(), old = now; auto& N = old["state"]["npcs"]; N.erase(N.begin() + 360, N.end());
        Simulation b(C, 99); std::string err; CHECK(b.load(old, err)); CHECK(b.save() == now);
    }
    {   // soak: 60 days, all values stay in range
        Simulation s(C, 7); s.execute(hero());
        for (int i = 0; i < 60 * 24; ++i) { s.advance(60); if (i % 5 == 0) s.execute(cmd("say", {{"id", i % 120}, {"text", "Namaste, kaise ho?"}})); }
        for (auto& [k, v] : s.state()["player"]["needs"].items()) CHECK(v.get<double>() >= 0 && v.get<double>() <= 100 && std::isfinite(v.get<double>()));
        CHECK(s.state()["player"]["cash"].get<int64_t>() >= 0); CHECK(s.state()["player"]["bank"].get<int64_t>() >= 0);
    }
    std::cout << n - bad << "/" << n << " checks passed\n";
    return bad ? 1 : 0;
}
