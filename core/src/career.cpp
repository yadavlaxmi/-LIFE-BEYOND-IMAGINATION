#include <algorithm>
#include <cmath>
#include <set>
#include <sstream>
#include "ks1/simulation.hpp"
namespace ks1 {
static json fail(const std::string& m) { return {{"ok", false}, {"msg", m}}; }
static json good(const std::string& m) { return {{"ok", true}, {"msg", m}}; }
static double skill_ratio(const json& p, const json& c) {
    double sum = 0; int n = 0;
    for (auto& [k, v] : c["skills"].items()) { sum += std::min(1.25, p["skills"].value(k, 0.0) / v.get<double>()); ++n; }
    return n ? sum / n : 1;
}
json Simulation::job_list() const {
    json out = json::array();
    auto& p = s_["player"];
    for (auto& c : content_["careers"]) {
        json j = c;
        j.erase("questions"); j.erase("keywords");
        j["fit"] = int(std::min(1.0, skill_ratio(p, c)) * 100);
        j["edu_ok"] = content_["education"][p["education"].get<std::string>()]["rank"] >= content_["education"][c["education"].get<std::string>()]["rank"];
        out.push_back(j);
    }
    return out;
}
json Simulation::cmd_apply(const json& cmd) {
    const json* c = career(cmd.value("career", ""));
    if (!c) return fail("That vacancy does not exist.");
    auto& p = s_["player"];
    for (auto& a : p["applications"])
        if (a["career"] == (*c)["id"] && (a["status"] == "interview" || a["status"] == "offer")) return fail("You already have an open application there.");
    if (!p["job"].is_null() && p["job"]["career"] == (*c)["id"]) return fail("You already work there.");
    auto& ed = content_["education"];
    json app = {{"career", (*c)["id"]}, {"title", (*c)["levels"][0]}, {"company", (*c)["company"]}, {"minute", 0}, {"when", ""}};
    auto finish = [&](json r) { p["applications"].push_back(app); if (p["applications"].size() > 30) p["applications"].erase(p["applications"].begin()); return r; };
    if (ed[p["education"].get<std::string>()]["rank"] < ed[(*c)["education"].get<std::string>()]["rank"]) {
        app["status"] = "rejected";
        return finish(fail("Rejected: this job needs " + ed[(*c)["education"].get<std::string>()]["name"].get<std::string>() + "."));
    }
    auto& refs = p["referrals"];
    bool referred = std::find(refs.begin(), refs.end(), (*c)["id"]) != refs.end();
    double need_fit = referred ? 0.4 : 0.55;
    if (skill_ratio(p, *c) < need_fit) {
        app["status"] = "rejected";
        return finish(fail("Not shortlisted: your skills are too low. Study first, or get a referral from someone in the field."));
    }
    // Next working day, 11:00, or today at 15:00 if there is time.
    int d = day(), t = 15 * 60;
    if (weekend() || tod() > 12 * 60) { do ++d; while (d % 7 == 6); t = 11 * 60; }
    int64_t at = int64_t(d) * kDayMin + t;
    app["status"] = "interview"; app["minute"] = at; app["when"] = stamp(at); app["referred"] = referred;
    emit("job", (*c)["company"].get<std::string>() + ": interview on " + stamp(at) + " at the Swaroop Nagar office.");
    return finish(good("Shortlisted. Interview: " + stamp(at)));
}
double Simulation::score_answer(const json& c, const std::string&, const std::string& text) const {
    std::string low = lower_ascii(text);
    std::set<std::string> uniq; std::string w; std::istringstream is(low); int total = 0;
    while (is >> w) { uniq.insert(w); ++total; }
    if (total == 0) return 0;
    double variety = double(uniq.size()) / total;           // Punishes repeated filler.
    double length = std::min(1.0, uniq.size() / 14.0);
    int hits = 0;
    for (auto& k : c["keywords"]) if (has_word(low, k)) ++hits;
    for (auto& k : content_["interview"]["good_words"]) if (has_word(low, k)) ++hits;
    Reading r = read_text(text, content_["careers"]);
    double s = 0.45 * length + 0.45 * std::min(1.0, hits / 3.0) + 0.1;
    if (r.tone < 0) s -= 0.4;
    return std::clamp(s * std::min(1.0, variety * 1.3), 0.0, 1.0);
}
json Simulation::cmd_interview(const json& cmd) {
    auto& p = s_["player"];
    std::string act = cmd.value("action", "start");
    if (act == "start") {
        if (cmd.value("place", "") != "office") return fail("Interviews happen at the office.");
        if (!s_["interview"].is_null()) return fail("An interview is already running.");
        json* app = nullptr;
        for (auto& a : p["applications"]) if (a["status"] == "interview" && (!app || a["minute"] < (*app)["minute"])) app = &a;
        if (!app) return fail("You have no interview scheduled. Apply in the Jobs app.");
        int64_t at = (*app)["minute"];
        if (minute() < at - 45) return fail("You're early. Your interview is on " + stamp(at) + ".");
        const json* c = career((*app)["career"]);
        auto& rec = content_["interview"]["recruiters"][std::hash<std::string>{}((*c)["id"].get<std::string>()) % content_["interview"]["recruiters"].size()];
        json q = json::array({content_["interview"]["opening"]});
        for (auto& x : (*c)["questions"]) q.push_back(x);
        s_["interview"] = {{"career", (*c)["id"]}, {"questions", q}, {"i", 0}, {"scores", json::array()}, {"recruiter", rec}, {"late", minute() > at + 15}};
        std::string hello = rec["hello"];
        if (minute() > at + 15) hello += " " + rec["late"].get<std::string>();
        json r = good(hello);
        r["recruiter"] = rec["name"]; r["style"] = rec["style"]; r["question"] = q[0];
        return r;
    }
    auto& iv = s_["interview"];
    if (iv.is_null()) return fail("No interview is running.");
    const json* c = career(iv["career"]);
    json* app = nullptr;
    for (auto& a : p["applications"]) if (a["career"] == iv["career"] && a["status"] == "interview") app = &a;
    if (act == "leave") { if (app) (*app)["status"] = "left"; s_["interview"] = nullptr; return good("You left the interview."); }
    int i = iv["i"];
    double sc = score_answer(*c, "", cmd.value("text", ""));
    iv["scores"].push_back(sc);
    iv["i"] = ++i;
    pass(8);
    if (s_["interview"].is_null() || !app) return fail("The interview is over.");
    auto& rec = iv["recruiter"];
    json r = good(sc > 0.6 ? rec["good"] : sc > 0.3 ? rec["ok"] : rec["weak"]);
    r["recruiter"] = rec["name"];
    if (i < int(iv["questions"].size())) { r["question"] = iv["questions"][i]; return r; }
    double avg = 0; for (auto& x : iv["scores"]) avg += x.get<double>(); avg /= iv["scores"].size();
    double total = 0.5 * std::min(1.0, skill_ratio(p, *c)) + 0.5 * avg + (p["confidence"].get<double>() - 50) / 500
                 + ((*app).value("referred", false) ? 0.08 : 0) - (iv["late"].get<bool>() ? 0.1 : 0) - (needv("hygiene") < 25 ? 0.08 : 0)
                 - rec["strict"].get<double>();
    r["done"] = true; r["score"] = int(std::clamp(total, 0.0, 1.0) * 100);
    if (total >= 0.55) {
        int64_t sal = int64_t((*c)["salary"].get<int64_t>() * (0.95 + 0.15 * avg)) / 100 * 100;
        (*app)["status"] = "offer"; (*app)["salary"] = sal; (*app)["negotiated"] = false; (*app)["score"] = total;
        (*app)["expires"] = minute() + 3 * kDayMin;
        p["confidence"] = std::min(100.0, p["confidence"].get<double>() + 8);
        r["offer"] = {{"career", (*c)["id"]}, {"salary", sal}, {"title", (*app)["title"]}, {"company", (*c)["company"]}};
        emit("job", "Job offer: " + (*app)["title"].get<std::string>() + ", Rs " + std::to_string(sal) + " a month.");
    } else {
        (*app)["status"] = "rejected";
        p["confidence"] = std::max(0.0, p["confidence"].get<double>() - 5);
        emit("job", (*c)["company"].get<std::string>() + " chose another candidate. Improve your skills and give fuller answers.");
    }
    s_["interview"] = nullptr;
    return r;
}
json Simulation::cmd_offer(const json& cmd) {
    auto& p = s_["player"];
    json* app = nullptr;
    for (auto& a : p["applications"]) if (a["career"] == cmd.value("career", "") && a["status"] == "offer") app = &a;
    if (!app) return fail("There is no such offer.");
    if (minute() > (*app)["expires"].get<int64_t>()) { (*app)["status"] = "expired"; return fail("That offer has expired."); }
    std::string act = cmd.value("action", "");
    const json* c = career((*app)["career"]);
    if (act == "decline") { (*app)["status"] = "declined"; return good("Offer declined."); }
    if (act == "negotiate") {
        if ((*app)["negotiated"].get<bool>()) return fail("They already gave their final number.");
        int64_t ask = cmd.value("amount", int64_t(0)), cur = (*app)["salary"];
        if (ask <= cur) return fail("Ask for more than the current offer.");
        (*app)["negotiated"] = true;
        double room = 1.0 + std::clamp((*app)["score"].get<double>() - 0.5, 0.0, 0.5) * 0.4;
        if (ask <= int64_t(cur * room)) { (*app)["salary"] = ask; return good("Agreed: Rs " + std::to_string(ask) + " a month."); }
        int64_t mid = int64_t(cur * (1 + (room - 1) / 2)) / 100 * 100;
        (*app)["salary"] = std::max(cur, mid);
        return good("They can't go that high. Final offer: Rs " + std::to_string((*app)["salary"].get<int64_t>()) + ".");
    }
    if (act == "accept") {
        if (!p["job"].is_null()) cmd_resign();
        p["job"] = {{"career", (*c)["id"]}, {"title", (*c)["levels"][0]}, {"company", (*c)["company"]}, {"place", (*c)["place"]},
                    {"salary", (*app)["salary"]}, {"level", 0}, {"performance", 55.0}, {"days", 0}, {"level_days", 0}, {"missed", 0},
                    {"last_day", -1}, {"start_day", day() + 1}, {"start", (*c)["start"]}, {"hours", (*c)["hours"]}};
        (*app)["status"] = "accepted";
        emit("job", "You joined " + (*c)["company"].get<std::string>() + ". Work starts tomorrow at " + std::to_string((*c)["start"].get<int>()) + ":00.");
        return good("Offer accepted.");
    }
    return fail("Choose accept, decline or negotiate.");
}
json Simulation::cmd_work(const json& cmd) {
    auto& p = s_["player"];
    if (p["job"].is_null()) return fail("You don't have a job yet.");
    json j = p["job"];
    if (cmd.value("place", "") != j["place"]) return fail("Go to your workplace: " + (*place(j["place"]))["name"].get<std::string>() + ".");
    if (day() < j["start_day"].get<int>()) return fail("Your first day is tomorrow.");
    if (weekend()) return fail("It's Sunday. Your workplace is closed.");
    if (j["last_day"] == day()) return fail("You already worked today.");
    int st = j["start"].get<int>() * 60;
    if (tod() < st - 45) return fail("Too early. Work starts at " + std::to_string(st / 60) + ":00.");
    if (tod() > st + 180) return fail("Too late for today's shift.");
    if (needv("energy") < 20) return fail("You are too tired to work.");
    bool late = tod() > st + 15;
    double fed = needv("hunger") > 25 ? 1 : 0.6;
    int today = day();
    pass(j["hours"].get<int>() * 60.0);
    need("hunger", 22); need("thirst", 35);  // Lunch and water at work.
    auto& job = p["job"];
    if (job.is_null()) return fail("You lost this job.");
    const json* c = career(job["career"]);
    double fit = std::min(1.2, skill_ratio(p, *c));
    double target = std::clamp(100 * fit * fed * (late ? 0.7 : 1.0), 0.0, 100.0);
    job["performance"] = job["performance"].get<double>() * 0.8 + target * 0.2;
    job["last_day"] = today; job["days"] = job["days"].get<int>() + 1; job["level_days"] = job["level_days"].get<int>() + 1;
    int64_t gross = job["salary"].get<int64_t>() / 26, tax = gross / 20;
    credit(gross - tax, "bank", "Wages from " + job["company"].get<std::string>() + " (after 5% deduction)");
    for (auto& [k, v] : (*c)["skills"].items()) add_skill(k, 0.7);
    auto r = good(std::string(late ? "You came late. " : "") + "Shift done. Rs " + std::to_string(gross - tax) + " paid to your bank.");
    int lv = job["level"];
    if (lv + 1 < int((*c)["levels"].size()) && job["level_days"].get<int>() >= 5 * (lv + 1) && job["performance"].get<double>() > 65 && fit >= 0.9 + 0.1 * lv) {
        job["level"] = lv + 1; job["level_days"] = 0; job["title"] = (*c)["levels"][lv + 1];
        job["salary"] = int64_t(job["salary"].get<int64_t>() * 1.35) / 100 * 100;
        p["reputation"] = std::min(100.0, p["reputation"].get<double>() + 6);
        emit("job", "Promoted to " + job["title"].get<std::string>() + ". New salary: Rs " + std::to_string(job["salary"].get<int64_t>()));
        r["promoted"] = true;
    }
    return r;
}
json Simulation::cmd_resign() {
    auto& p = s_["player"];
    if (p["job"].is_null()) return fail("You don't have a job.");
    p["career_log"].push_back({{"title", p["job"]["title"]}, {"company", p["job"]["company"]}, {"end", stamp(minute())}, {"why", "resigned"}});
    p["job"] = nullptr;
    return good("You resigned.");
}
}  // namespace ks1
