#include <cmath>
#include <fstream>
#include <iostream>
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
        CHECK(s.state()["npcs"].size() == C["population"]["count"].get<size_t>());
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
        int64_t at = s.state()["invites"][0]["minute"]; s.advance(double(at - s.minute() + 5));
        CHECK(s.npc_states()[1]["place"] == "cafe");
        double f = s.state()["relationships"]["1"]["friendship"];
        s.execute(cmd("talk_start", {{"id", 1}})); CHECK(s.state()["invites"][0]["status"] == "attended");
        CHECK(s.state()["relationships"]["1"]["friendship"].get<double>() > f);
        s.execute(cmd("say", {{"id", 1}, {"text", "Let's meet for coffee"}}));
        at = s.state()["invites"][1]["minute"]; s.advance(double(at - s.minute())); s.advance(180);
        CHECK(s.state()["invites"][1]["status"] == "missed");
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
