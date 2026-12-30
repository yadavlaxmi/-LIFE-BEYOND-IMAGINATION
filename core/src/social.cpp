#include <algorithm>
#include "ks1/simulation.hpp"
namespace ks1 {
static json fail(const std::string& m) { return {{"ok", false}, {"msg", m}}; }
static void sub(std::string& s, const std::string& k, const std::string& v) {
    for (size_t p; (p = s.find(k)) != std::string::npos;) s.replace(p, k.size(), v);
}
void Simulation::remember(int id, const std::string& kind, const std::string& text, int weight) {
    auto& m = rel(id)["memories"];
    for (auto& x : m) if (x["kind"] == kind && x["text"] == text) { x["day"] = day(); return; }
    m.push_back({{"kind", kind}, {"text", text.substr(0, 200)}, {"weight", weight}, {"day", day()}});
    if (m.size() > 14) {  // Forget the least important, oldest first.
        auto it = std::min_element(m.begin(), m.end(), [](const json& a, const json& b) {
            return a["weight"] != b["weight"] ? a["weight"] < b["weight"] : a["day"] < b["day"]; });
        m.erase(it);
    }
}
// Gains shrink within a day and depend on personality and shared interests.
json Simulation::shift(int id, double tr, double fr, double re, double af) {
    auto& r = rel(id);
    const json& n = *npc(id);
    if (r["last_day"] != day()) { r["last_day"] = day(); r["gain_today"] = 0.0; }
    double shared = 0;
    for (auto& a : n["interests"]) for (auto& b : s_["player"]["interests"]) if (a == b) shared += 0.2;
    double k = (0.5 + n["friendly"].get<double>() * 0.7 + shared) / (1 + r["gain_today"].get<double>() / 5);
    json d;
    auto add = [&](const char* key, double v) {
        double x = v > 0 ? v * k : v;
        double before = r[key];
        r[key] = std::clamp(before + x, 0.0, 100.0);
        d[key] = r[key].get<double>() - before;
        if (v > 0) r["gain_today"] = r["gain_today"].get<double>() + x;
    };
    add("trust", tr); add("friendship", fr); add("respect", re); add("affection", af);
    return d;
}
json Simulation::cmd_talk_start(const json& c) {
    int id = c.value("id", -1);
    json* n = npc(id);
    if (!n) return fail("Nobody is there.");
    json w = where_is(*n);
    if (w["doing"] == "sleeping") return fail((*n)["name"].get<std::string>() + " is asleep.");
    bool phone = c.value("phone", false);
    if (phone && !(s_["relationships"].contains(std::to_string(id)) && rel(id)["contact"].get<bool>())) return fail("You don't have this number.");
    if (phone && rel(id)["trust"].get<double>() < 8) return fail((*n)["name"].get<std::string>() + " isn't picking up.");
    bool known = s_["relationships"].contains(std::to_string(id));
    auto& r = rel(id);
    std::string first = (*n)["name"].get<std::string>(); first = first.substr(0, first.find(' '));
    std::string say;
    json out = {{"ok", true}, {"msg", ""}};
    if (phone) say = "Hello " + s_["player"]["name"].get<std::string>() + "! " + (w["doing"] == "working" ? "I'm at work, but tell me." : "Haan, bolo!");
    for (auto& i : s_["invites"])
        if (!phone && i["npc"] == id && i["status"] == "accepted" && w["doing"] == "waiting for you") {
            i["status"] = "attended";
            out["delta"] = shift(id, 5, 7, 2, 0);
            need("happiness", 10);
            remember(id, "event", "We met at " + (*place(i["place"]))["name"].get<std::string>() + " as planned", 4);
            r["history"].push_back({{"at", stamp(minute())}, {"text", "Met as planned"}});
            say = "Arre " + s_["player"]["name"].get<std::string>() + "! You came. I'm really happy to see you.";
        }
    if (say.empty()) {
        if (!known) say = "Namaste! I don't think we've met. I'm " + first + ".";
        else {
            say = r["friendship"].get<double>() > 25 ? "Hey " + s_["player"]["name"].get<std::string>() + "! Good to see you." : "Oh, hello again.";
            const json* best = nullptr;
            for (auto& m : r["memories"]) if (m["day"].get<int>() < day() && m["kind"] != "event" && (!best || m["weight"] > (*best)["weight"])) best = &m;
            if (best) say += " Last time you told me: " + (*best)["text"].get<std::string>() + ". How is that going?";
            if (r["trust"].get<double>() < 4) say = "Haan, kya hai? I'm a bit busy.";
        }
    }
    r["talks"] = r["talks"].get<int>() + 1;
    out["say"] = say; out["name"] = (*n)["name"]; out["job"] = (*n)["job"]; out["doing"] = w["doing"]; out["known"] = known;
    return out;
}
json Simulation::run_action(int id, const json& a) {
    auto& r = rel(id);
    const json& n = *npc(id);
    std::string t = a.value("type", "none");
    std::string name = n["name"];
    double tr = r["trust"], fr = r["friendship"];
    if (t == "share_contact") {
        if (r["contact"].get<bool>()) return fail("You already have this number.");
        if (tr < 14) return fail(name + " doesn't trust you enough to share a number yet.");
        r["contact"] = true;
        emit("social", name + " is now in your contacts.");
        return {{"ok", true}, {"msg", name + " shared a phone number."}};
    }
    if (t == "referral") {
        std::string f = n["field"];
        if (f.empty() || !career(f)) return fail(name + " can't refer you for a job.");
        if (tr < 18) return fail(name + " wants to know you better before referring you.");
        auto& refs = s_["player"]["referrals"];
        if (std::find(refs.begin(), refs.end(), f) != refs.end()) return fail("You already have this referral.");
        refs.push_back(f);
        emit("job", name + " referred you to " + (*career(f))["company"].get<std::string>() + ".");
        return {{"ok", true}, {"msg", "Referral received: " + (*career(f))["company"].get<std::string>()}};
    }
    if (t == "introduce") {
        if (tr < 15) return fail(name + " isn't ready to introduce you to friends.");
        std::string want = a.value("field", "");
        for (auto& o : s_["npcs"]) {
            int oid = o["id"];
            if (oid == id || o["field"] != want || want.empty() || s_["relationships"].contains(std::to_string(oid))) continue;
            auto& nr = rel(oid);
            nr["contact"] = true; nr["trust"] = 14.0;
            nr["history"].push_back({{"at", stamp(minute())}, {"text", "Introduced by " + name}});
            emit("social", name + " introduced you to " + o["name"].get<std::string>() + ", " + o["job"].get<std::string>() + ".");
            return {{"ok", true}, {"msg", "Introduced to " + o["name"].get<std::string>() + " (" + (*place(o["work"]))["name"].get<std::string>() + ")."}};
        }
        return fail(name + " doesn't know anyone new in that field.");
    }
    if (t == "invite") {
        if (fr < 6) return fail(name + " would rather get to know you first.");
        for (auto& i : s_["invites"]) if (i["npc"] == id && (i["status"] == "pending" || i["status"] == "accepted")) return fail("You already have a plan with " + name + ".");
        std::string pl = a.value("place", "cafe");
        if (pl != "cafe" && pl != "park" && pl != "temple" && pl != "tapri") pl = "cafe";
        pl = local(n, pl);
        int64_t at = int64_t(day()) * kDayMin + 18 * 60;
        if (minute() > at - 60) at += kDayMin;
        if (a.value("soon", false) && tod() >= 6 * 60 && tod() < 21 * 60) at = (minute() + 45) / 5 * 5;
        int k = s_["next_invite"]; s_["next_invite"] = k + 1;
        bool from_npc = a.value("from_npc", false);
        s_["invites"].push_back({{"id", k}, {"npc", id}, {"who", name}, {"place", pl}, {"minute", at}, {"when", stamp(at)}, {"status", from_npc ? "pending" : "accepted"}});
        emit("social", (from_npc ? name + " invites you: " : "Plan with " + name + ": ") + (*place(pl))["name"].get<std::string>() + ", " + stamp(at));
        return {{"ok", true}, {"msg", "Meet " + name + " at " + (*place(pl))["name"].get<std::string>() + ", " + stamp(at) + "."}};
    }
    return fail("That can't happen in the game: " + t);
}
json Simulation::local_reply(int id, const std::string& text) {
    const json& n = *npc(id);
    Reading rd = read_text(text, content_["careers"]);
    auto& r = rel(id);
    auto has = [&](const char* k) { return std::find(rd.intents.begin(), rd.intents.end(), k) != rd.intents.end(); };
    std::string key = "default", tail;
    json action = {{"type", "none"}};
    // Most specific wish first; a greeting only counts when it stands alone.
    static const char* order[] = {"insult", "sorry", "contact", "help", "invite", "remember", "occupation", "job", "name", "goal", "interests", "how", "city", "thanks", "praise", "bye", "greeting"};
    for (auto k : order) if (has(k)) { key = k; break; }
    if (key == "default" && !rd.topic.empty()) key = "topic";
    if (key == "job" && !rd.topic.empty()) key = "topic";
    if (key == "help") {
        std::string topic = rd.topic;
        for (auto& m : r["memories"]) if (topic.empty() && m["kind"] == "career") topic = m.value("topic", "");
        if (n["field"] != "" && (topic.empty() || topic == n["field"])) action = {{"type", "referral"}};
        else if (!topic.empty()) action = {{"type", "introduce"}, {"field", topic}};
        else key = "help_unknown";
    }
    if (key == "contact") action = {{"type", "share_contact"}};
    if (key == "invite") action = {{"type", "invite"}, {"place", has("city") && has_word(lower_ascii(text), "mandir") ? "temple" : has_word(lower_ascii(text), "tapri") ? "tapri" : "cafe"},
        {"soon", has_word(lower_ascii(text), "now") || has_word(lower_ascii(text), "abhi")}};
    json res;
    if (action["type"] != "none") {
        // Ask the rules first, then speak: the words always match what happened.
        res = run_action(id, action);
        key += res["ok"].get<bool>() ? "_yes" : "_no";
    }
    auto& R = content_["replies"];
    if (!R.contains(key)) key = "default";
    auto& opts = R[key][rd.lang];
    std::string s = opts[size_t(roll() * opts.size()) % opts.size()];
    auto& fl = content_["flavour"][n["style"].get<std::string>()][rd.lang];
    if (key != "insult" && roll() < 0.5) s = fl[size_t(roll() * fl.size()) % fl.size()].get<std::string>() + " " + s;
    std::string topic_name = rd.topic.empty() ? "" : (*career(rd.topic))["name"].get<std::string>();
    std::string mem = "...";
    for (auto& m : r["memories"]) if (m["kind"] != "event") mem = m["text"];
    if (key == "remember" && mem == "...") s = R["remember_empty"][rd.lang][0];
    json w = where_is(n);
    const json* pl = place(w["place"]);
    sub(s, "{name}", n["name"]); sub(s, "{job}", n["job"]); sub(s, "{goal}", n["goal"]);
    sub(s, "{interest}", n["interests"][0]); sub(s, "{topic}", topic_name); sub(s, "{memory}", mem);
    sub(s, "{place}", pl ? (*pl)["name"].get<std::string>() : "home");
    sub(s, "{player}", s_["player"]["name"]);
    bool f = n["female"];
    sub(s, "{a}", f ? "i" : "a"); sub(s, "{aa}", f ? "\u0940" : "\u093E");
    if (!s.empty() && s[0] >= 'a' && s[0] <= 'z') s[0] -= 32;
    json out = {{"say", s}, {"lang", rd.lang}};
    if (!res.is_null()) out["action"] = res;
    return out;
}
static void learn(const Reading& rd, const json* career, const std::string& text, json& facts) {
    auto has = [&](const char* k) { return std::find(rd.intents.begin(), rd.intents.end(), k) != rd.intents.end(); };
    if (career) facts.push_back({{"kind", "career"}, {"text", "you want to work as a " + (*career)["name"].get<std::string>()}, {"topic", (*career)["id"]}, {"weight", 5}});
    else if (has("job")) facts.push_back({{"kind", "job"}, {"text", "you are looking for a job"}, {"weight", 4}});
    if (has("insult")) facts.push_back({{"kind", "insult"}, {"text", "you were rude to me"}, {"weight", 6}});
    if (facts.empty() && rd.intents.empty() && text.size() > 25) facts.push_back({{"kind", "chat"}, {"text", "\"" + text.substr(0, 90) + "\""}, {"weight", 1}});
}
static json tone_effect(const Reading& rd) {
    if (rd.tone < 0) return {-8.0, -8.0, -5.0, -3.0};
    return {0.8 + rd.tone, 0.7 + rd.tone * 1.2, 0.4, 0.0};
}
json Simulation::cmd_say(const json& c) {
    int id = c.value("id", -1);
    std::string text = c.value("text", "");
    if (!npc(id)) return fail("Nobody is there.");
    if (text.empty() || text.size() > 600) return fail("Say something (up to 600 characters).");
    if (where_is(*npc(id))["doing"] == "sleeping") return fail("They are asleep.");
    Reading rd = read_text(text, content_["careers"]);
    json facts = json::array();
    learn(rd, rd.topic.empty() ? nullptr : career(rd.topic), text, facts);
    json e = tone_effect(rd);
    json delta = shift(id, e[0], e[1], e[2], e[3]);
    for (auto& f : facts) {
        remember(id, f["kind"], f["text"], f["weight"]);
        if (f.contains("topic"))
            for (auto& x : rel(id)["memories"]) if (x["text"] == f["text"]) x["topic"] = f["topic"];
    }
    need("happiness", rd.tone < 0 ? -2 : 0.6);
    json out = local_reply(id, text);
    pass(2);
    out["ok"] = true; out["msg"] = ""; out["delta"] = delta; out["source"] = "local";
    return out;
}
// The AI service proposes words and actions. The rules above decide effects.
json Simulation::cmd_apply_ai(const json& c) {
    int id = c.value("id", -1);
    std::string text = c.value("text", ""), say = c.value("say", "");
    if (!npc(id)) return fail("Nobody is there.");
    if (text.empty() || text.size() > 600 || say.empty() || say.size() > 1200) return fail("Unusable AI reply.");
    Reading rd = read_text(text, content_["careers"]);
    if (rd.tone >= 0) rd.tone = std::clamp((rd.tone + std::clamp(c.value("tone", 0.0), -1.0, 1.0)) / 2, -1.0, 1.0);
    json e = tone_effect(rd);
    json delta = shift(id, e[0], e[1], e[2], e[3]);
    json facts = json::array();
    learn(rd, rd.topic.empty() ? nullptr : career(rd.topic), text, facts);
    std::string m = c.value("memory", "");
    if (!m.empty()) facts.push_back({{"kind", "chat"}, {"text", m}, {"weight", 3}});
    for (auto& f : facts) {
        remember(id, f["kind"], f["text"], f["weight"]);
        if (f.contains("topic"))
            for (auto& x : rel(id)["memories"]) if (x["text"] == f["text"]) x["topic"] = f["topic"];
    }
    json out = {{"ok", true}, {"msg", ""}, {"say", say}, {"delta", delta}, {"source", "ai"}};
    json act = c.value("action", json::object());
    if (act.is_object() && act.value("type", "none") != "none") { act.erase("from_npc"); out["action"] = run_action(id, act); }
    pass(2);
    return out;
}
json Simulation::cmd_invite(const json& c) {
    for (auto& i : s_["invites"]) {
        if (i["id"] != c.value("invite", 0) || i["status"] != "pending") continue;
        if (i["minute"].get<int64_t>() < minute()) return fail("That time has passed.");
        bool yes = c.value("accept", false);
        i["status"] = yes ? "accepted" : "declined";
        if (yes) shift(i["npc"], 1, 1, 0, 0);
        return {{"ok", true}, {"msg", yes ? "See you there: " + i["when"].get<std::string>() : "You said no, politely."}};
    }
    return fail("That invitation is no longer open.");
}
void Simulation::check_invites() {
    for (auto& i : s_["invites"]) {
        if (minute() <= i["minute"].get<int64_t>() + 60) continue;
        if (i["status"] == "pending") i["status"] = "expired";
        if (i["status"] == "accepted") {
            i["status"] = "missed";
            int id = i["npc"];
            shift(id, -8, -5, -4, 0);
            remember(id, "event", "you didn't come when we had a plan", 5);
            emit("social", i["who"].get<std::string>() + " waited for you, but you didn't come.");
        }
    }
    auto& v = s_["invites"];
    while (v.size() > 40) v.erase(v.begin());
}
void Simulation::hourly_social() {
    std::vector<int> ids;
    for (auto& [k, r] : s_["relationships"].items()) if (r["contact"].get<bool>() && r["friendship"].get<double>() >= 6) ids.push_back(std::stoi(k));
    for (int id : ids) {
        if (roll() > 0.06) continue;
        const json& n = *npc(id);
        std::string text;
        if (roll() < 0.6) {
            json a = run_action(id, {{"type", "invite"}, {"place", roll() < 0.6 ? "cafe" : "park"}, {"from_npc", true}});
            if (!a["ok"].get<bool>()) continue;
            text = "Free ho? " + a["msg"].get<std::string>();
        } else {
            auto& t = content_["messages"];
            text = t[size_t(roll() * t.size()) % t.size()];
        }
        s_["messages"].push_back({{"from", n["name"]}, {"npc", id}, {"text", text}, {"at", stamp(minute())}});
        if (s_["messages"].size() > 80) s_["messages"].erase(s_["messages"].begin());
        emit("message", n["name"].get<std::string>() + ": " + text);
    }
}
json Simulation::npc_context(int id) const {
    const json* n = npc(id);
    if (!n) return nullptr;
    json w = where_is(*n);
    const json* pl = place(w["place"]);
    auto key = std::to_string(id);
    json r = s_["relationships"].contains(key) ? s_["relationships"][key] : json::object();
    double tr = r.value("trust", 10.0), fr = r.value("friendship", 0.0);
    json allowed = json::array({"none"});
    if (tr >= 14 && !r.value("contact", false)) allowed.push_back("share_contact");
    if (tr >= 18 && (*n)["field"] != "") allowed.push_back("referral");
    if (tr >= 15) allowed.push_back("introduce");
    if (fr >= 6) allowed.push_back("invite");
    json fields = json::array();
    for (auto& c : content_["careers"]) fields.push_back(c["id"]);
    auto& p = s_["player"];
    return {{"npc", {{"name", (*n)["name"]}, {"age", (*n)["age"]}, {"gender", (*n)["female"].get<bool>() ? "woman" : "man"}, {"job", (*n)["job"]}, {"style", (*n)["style"]},
                     {"interests", (*n)["interests"]}, {"goal", (*n)["goal"]}, {"money", (*n)["money"]}}},
            {"now", {{"time", stamp(minute())}, {"weather", s_["weather"]}, {"place", pl ? (*pl)["name"] : json("home")}, {"doing", w["doing"]}}},
            {"relationship", {{"trust", tr}, {"friendship", fr}, {"respect", r.value("respect", 20.0)}, {"talks", r.value("talks", 0)}}},
            {"memories", r.value("memories", json::array())}, {"allowed_actions", allowed}, {"fields", fields},
            {"player", {{"name", r.value("talks", 0) > 0 ? p["name"] : json("a stranger")}, {"reputation", p["reputation"]}, {"job", p["job"].is_null() ? json("none") : p["job"]["title"]}}}};
}
}  // namespace ks1
