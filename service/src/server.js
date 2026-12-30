// WebSocket service between the game and the language model.
// Listens on this computer only. The API key never leaves this process.
import { pathToFileURL } from "node:url";
import { WebSocketServer } from "ws";
import { Request } from "./dialogue.js";
import { claudeProvider } from "./claude.js";

export async function start({ port = 8791, provider, log = console.log } = {}) {
  let ai = false;
  try { await provider.check(); ai = true; log(`AI ready: ${provider.name}`); }
  catch (e) { log(`AI is off, the game will use built-in dialogue. Reason: ${e.message}`); }
  const wss = new WebSocketServer({ host: "127.0.0.1", port, maxPayload: 64 * 1024,
    // Browsers send an Origin header; the game does not. Refuse web pages.
    verifyClient: ({ origin }) => !origin });
  await new Promise((ok, no) => { wss.once("listening", ok); wss.once("error", no); });
  wss.on("connection", (ws) => {
    let open = 0;
    ws.on("error", (e) => log(`socket: ${e.message}`));
    ws.send(JSON.stringify({ type: "status", ai, provider: ai ? provider.name : "" }));
    ws.on("message", async (buf) => {
      let id = 0;
      try {
        const data = JSON.parse(buf.toString());
        id = Number.isInteger(data?.id) ? data.id : 0;
        const req = Request.parse(data);
        if (!ai) throw new Error("AI is off");
        if (open >= 2) throw new Error("too many requests at once");
        open++;
        try { ws.send(JSON.stringify({ id, ok: true, ...(await provider.reply(req)) })); } finally { open--; }
      } catch (e) {
        log(`request ${id} failed: ${e.message.slice(0, 200)}`);
        if (ws.readyState === ws.OPEN) ws.send(JSON.stringify({ id, ok: false }));
      }
    });
  });
  return wss;
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  let provider;
  try { provider = claudeProvider(); } catch (e) { provider = { name: "none", check: async () => { throw e; } }; }
  start({ port: Number(process.env.KS1_PORT) || 8791, provider }).catch((e) => { console.error(e.message); process.exit(1); });
}
