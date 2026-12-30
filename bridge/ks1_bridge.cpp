// Thin Godot binding. All rules live in core/.
#include <memory>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include "ks1/simulation.hpp"
using namespace godot;
class Ks1Sim : public RefCounted {
    GDCLASS(Ks1Sim, RefCounted)
    std::unique_ptr<ks1::Simulation> sim;
    static std::string in(const String& s) { return std::string(s.utf8().get_data()); }
    static String out(const ks1::json& j) { return String::utf8(j.dump(-1, ' ', false, ks1::json::error_handler_t::replace).c_str()); }
    static String err(const std::string& m) { return out({{"ok", false}, {"msg", m}}); }
protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("setup", "content", "seed"), &Ks1Sim::setup);
        ClassDB::bind_method(D_METHOD("execute", "command"), &Ks1Sim::execute);
        ClassDB::bind_method(D_METHOD("advance", "minutes"), &Ks1Sim::advance);
        ClassDB::bind_method(D_METHOD("snapshot"), &Ks1Sim::snapshot);
        ClassDB::bind_method(D_METHOD("npc_states"), &Ks1Sim::npc_states);
        ClassDB::bind_method(D_METHOD("npc_context", "id"), &Ks1Sim::npc_context);
        ClassDB::bind_method(D_METHOD("save_text"), &Ks1Sim::save_text);
        ClassDB::bind_method(D_METHOD("load_text", "text"), &Ks1Sim::load_text);
    }
public:
    String setup(const String& content, int64_t seed) {
        auto j = ks1::json::parse(in(content), nullptr, false);
        if (j.is_discarded()) return err("content.json is not valid JSON");
        sim = std::make_unique<ks1::Simulation>(j, uint32_t(seed));
        return out({{"ok", true}});
    }
    String execute(const String& c) {
        if (!sim) return err("Not set up");
        auto j = ks1::json::parse(in(c), nullptr, false);
        return j.is_discarded() ? err("Command is not valid JSON") : out(sim->execute(j));
    }
    String advance(double m) { return sim ? out(sim->advance(m)) : String("[]"); }
    String snapshot() { return sim ? out(sim->snapshot()) : String("{}"); }
    String npc_states() { return sim ? out(sim->npc_states()) : String("[]"); }
    String npc_context(int id) { return sim ? out(sim->npc_context(id)) : String("{}"); }
    String save_text() { return sim ? out(sim->save()) : String(""); }
    String load_text(const String& t) {
        if (!sim) return err("Not set up");
        auto j = ks1::json::parse(in(t), nullptr, false);
        std::string e;
        if (j.is_discarded()) return err("The save file is damaged.");
        return sim->load(j, e) ? out({{"ok", true}, {"msg", "Loaded."}}) : err(e);
    }
};
static void init_mod(ModuleInitializationLevel l) { if (l == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(Ks1Sim); }
static void done_mod(ModuleInitializationLevel) {}
extern "C" GDExtensionBool GDE_EXPORT ks1_init(GDExtensionInterfaceGetProcAddress g, GDExtensionClassLibraryPtr l, GDExtensionInitialization* i) {
    GDExtensionBinding::InitObject o(g, l, i);
    o.register_initializer(init_mod); o.register_terminator(done_mod);
    o.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return o.init();
}
