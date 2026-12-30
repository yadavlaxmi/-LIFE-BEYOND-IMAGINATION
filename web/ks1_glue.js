// Loads the rules (ks1_core.wasm) and offers them to Godot as window.ks1.
window.ks1Ready = createKs1Core().then((m) => {
  const S = "string", N = "number";
  window.ks1 = {
    setup: m.cwrap("ks1_setup", S, [S, N]), execute: m.cwrap("ks1_execute", S, [S]), advance: m.cwrap("ks1_advance", S, [N]),
    snapshot: m.cwrap("ks1_snapshot", S, []), npc_states: m.cwrap("ks1_npc_states", S, []), npc_context: m.cwrap("ks1_npc_context", S, [N]),
    save_text: m.cwrap("ks1_save_text", S, []), load_text: m.cwrap("ks1_load_text", S, [S]),
  };
});
