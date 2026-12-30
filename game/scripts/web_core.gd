class_name WebCore
extends RefCounted
## The C++ core in a browser. Same methods as Ks1Sim, which is a native library and can't load there.
var js: JavaScriptObject = JavaScriptBridge.get_interface("ks1")
func setup(content: String, seed: int) -> String: return js.setup(content, seed)
func execute(c: String) -> String: return js.execute(c)
func advance(m: float) -> String: return js.advance(m)
func snapshot() -> String: return js.snapshot()
func npc_states() -> String: return js.npc_states()
func npc_context(id: int) -> String: return js.npc_context(id)
func save_text() -> String: return js.save_text()
func load_text(t: String) -> String: return js.load_text(t)
