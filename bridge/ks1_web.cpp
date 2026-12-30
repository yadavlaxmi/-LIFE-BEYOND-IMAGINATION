// Browser binding: the same rules as bridge/ks1_bridge.cpp, compiled to WebAssembly.
// web/ks1_glue.js wraps it, and game/scripts/web_core.gd gives Godot the usual methods.
#include <emscripten/emscripten.h>
#include <memory>
#include "ks1/simulation.hpp"
using ks1::json;
static std::unique_ptr<ks1::Simulation> sim;
static std::string last;  // Stays valid until the next call; JavaScript copies it at once.
static const char* out(const json& j) { last = j.dump(-1, ' ', false, json::error_handler_t::replace); return last.c_str(); }
static const char* err(const char* m) { return out({{"ok", false}, {"msg", m}}); }
extern "C" {
EMSCRIPTEN_KEEPALIVE const char* ks1_setup(const char* content, double seed) {
    auto j = json::parse(content, nullptr, false);
    if (j.is_discarded()) return err("content.json is not valid JSON");
    sim = std::make_unique<ks1::Simulation>(j, uint32_t(seed));
    return out({{"ok", true}});
}
EMSCRIPTEN_KEEPALIVE const char* ks1_execute(const char* c) {
    if (!sim) return err("Not set up");
    auto j = json::parse(c, nullptr, false);
    return j.is_discarded() ? err("Command is not valid JSON") : out(sim->execute(j));
}
EMSCRIPTEN_KEEPALIVE const char* ks1_advance(double m) { return sim ? out(sim->advance(m)) : "[]"; }
EMSCRIPTEN_KEEPALIVE const char* ks1_snapshot() { return sim ? out(sim->snapshot()) : "{}"; }
EMSCRIPTEN_KEEPALIVE const char* ks1_npc_states() { return sim ? out(sim->npc_states()) : "[]"; }
EMSCRIPTEN_KEEPALIVE const char* ks1_npc_context(int id) { return sim ? out(sim->npc_context(id)) : "{}"; }
EMSCRIPTEN_KEEPALIVE const char* ks1_save_text() { return sim ? out(sim->save()) : ""; }
EMSCRIPTEN_KEEPALIVE const char* ks1_load_text(const char* t) {
    if (!sim) return err("Not set up");
    auto j = json::parse(t, nullptr, false);
    std::string e;
    if (j.is_discarded()) return err("The save file is damaged.");
    return sim->load(j, e) ? out({{"ok", true}, {"msg", "Loaded."}}) : err(e.c_str());
}
}
