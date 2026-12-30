import test from "node:test";
import assert from "node:assert/strict";
import WebSocket from "ws";
import { start } from "../src/server.js";
import { claudeProvider } from "../src/claude.js";
import { buildMessages, cleanReply } from "../src/dialogue.js";
const context = { npc: { name: "Rahul Verma" }, now: {}, relationship: { trust: 10 }, memories: [{ day: 0, text: "you want to work as a nurse" }], allowed_actions: ["none", "invite"], fields: ["nurse"], player: { name: "Asha" } };
const req = { type: "talk", id: 5, text: "Namaste", history: [{ who: "npc", text: "Hello" }], context };
const good = { say: "Namaste ji!", tone: 0.4, memory: "", action: { type: "invite", field: "", place: "cafe" } };
const quiet = () => {};
function ask(port, body, opts) {
  return new Promise((ok, no) => { const ws = new WebSocket(`ws://127.0.0.1:${port}`, opts); const got = []; ws.on("error", no);
    ws.on("message", (m) => { got.push(JSON.parse(m)); if (got.length === 1) ws.send(typeof body === "string" ? body : JSON.stringify(body)); else { ws.close(); ok(got); } }); });
}
test("talks over a socket", async () => {
  const s = await start({ port: 18791, log: quiet, provider: { name: "fake", check: async () => {}, reply: async (r) => cleanReply(good, r.context) } });
  try { const [st, r] = await ask(18791, req); assert.equal(st.ai, true); assert.equal(r.id, 5); assert.equal(r.ok, true); assert.equal(r.action.type, "invite");
    const [, b] = await ask(18791, "not json"); assert.equal(b.ok, false);
    await assert.rejects(ask(18791, req, { origin: "https://example.com" }));
  } finally { s.close(); }
});
test("reports AI off without credentials", async () => {
  const s = await start({ port: 18792, log: quiet, provider: { name: "x", check: async () => { throw new Error("no key"); } } });
  try { const [st, r] = await ask(18792, req); assert.equal(st.ai, false); assert.equal(r.ok, false); } finally { s.close(); }
});
test("drops actions that are not allowed", () => {
  assert.equal(cleanReply({ ...good, action: { type: "referral", field: "", place: "" } }, context).action.type, "none");
  assert.throws(() => cleanReply({ ...good, action: { type: "give_money", field: "", place: "" } }, context));
  assert.throws(() => cleanReply({ ...good, say: "  " }, context));
  assert.equal(cleanReply({ ...good, tone: 9 }, context).tone, 1);
});
test("prompt carries memory and the new line", () => { const m = buildMessages(req)[0].content; assert.match(m, /nurse/); assert.match(m, /Player: Namaste/); });
test("Claude request shape, and refusal handling", async () => {
  let sent; const fake = (r) => claudeProvider({ models: { retrieve: async () => ({}) }, beta: { messages: { parse: async (b) => { sent = b; return r; } } } });
  assert.equal((await fake({ stop_reason: "end_turn", parsed_output: good }).reply(req)).say, "Namaste ji!");
  assert.equal(sent.output_config.effort, "low"); assert.ok(sent.system[0].cache_control);
  await assert.rejects(fake({ stop_reason: "refusal", parsed_output: null }).reply(req));
});
