#!/usr/bin/env node
// Plays the exported game in real Chrome and reports every error.
// Usage: node tools/check_web.mjs [part ...] [--shots=DIR]   parts: life places drive cafe district street brawl input (default: all)
import { spawn } from "node:child_process";
import { mkdtempSync, rmSync, writeFileSync, mkdirSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
const root = path.join(path.dirname(fileURLToPath(import.meta.url)), "..");
const shots = process.argv.find((a) => a.startsWith("--shots="))?.slice(8);
let parts = process.argv.slice(2).filter((a) => !a.startsWith("--"));
if (!parts.length) parts = ["life", "places", "drive", "cafe", "district", "street", "brawl", "input"];
if (shots) mkdirSync(shots, { recursive: true });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const port = 8100 + (process.pid % 800), tmp = mkdtempSync(path.join(tmpdir(), "ks1-web-"));
const server = spawn("python3", [path.join(root, "tools/serve_web.py"), String(port)], { stdio: "ignore" });
const chrome = spawn(process.env.CHROME || "google-chrome", ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${tmp}`, "--no-first-run", "--mute-audio", "--window-size=1366,768",
  "--ignore-gpu-blocklist", "--use-angle=gl-egl", "--disable-background-timer-throttling", "--disable-renderer-backgrounding", "--disable-backgrounding-occluded-windows", "about:blank"], { stdio: ["ignore", "ignore", "pipe"] });
const ws = new WebSocket(await new Promise((ok, no) => { let s = ""; chrome.stderr.on("data", (d) => { s += d; const m = s.match(/ws:\S+/); if (m) ok(m[0]); }); setTimeout(() => no(new Error("Chrome did not start: " + s)), 15000).unref(); }));
await new Promise((ok) => (ws.onopen = ok));
let next = 1; const waiting = new Map(), pages = new Map();
ws.onmessage = (e) => {
  const m = JSON.parse(e.data);
  if (m.id) { const w = waiting.get(m.id); waiting.delete(m.id); m.error ? w.no(new Error(m.error.message)) : w.ok(m.result); }
  else pages.get(m.sessionId)?.(m.method, m.params);
};
const send = (method, params = {}, sessionId) => new Promise((ok, no) => { waiting.set(next, { ok, no }); ws.send(JSON.stringify({ id: next++, method, params, sessionId })); });

async function open(url, onLog) {
  const { browserContextId } = await send("Target.createBrowserContext");   // Its own storage, like a new profile.
  const { targetId } = await send("Target.createTarget", { url: "about:blank", browserContextId, newWindow: true });
  const { sessionId } = await send("Target.attachToTarget", { targetId, flatten: true });
  const p = { bad: [], log: [], cmd: (m, a) => send(m, a, sessionId), close: () => send("Target.disposeBrowserContext", { browserContextId }) };
  pages.set(sessionId, (m, a) => {
    if (m === "Runtime.consoleAPICalled") { const t = a.args.map((x) => x.value ?? x.description ?? "").join(" "); p.log.push(t); onLog?.(t); if (a.type === "error" || /SCRIPT ERROR|SHADER ERROR|^ERROR/.test(t)) p.bad.push("console: " + t.slice(0, 600)); }
    if (m === "Runtime.exceptionThrown") p.bad.push("exception: " + (a.exceptionDetails.exception?.description || a.exceptionDetails.text).slice(0, 600));
    if (m === "Network.responseReceived" && a.response.status >= 400 && !a.response.url.endsWith("/favicon.ico")) p.bad.push(`HTTP ${a.response.status} ${a.response.url}`);
    if (m === "Network.loadingFailed" && !a.canceled) p.bad.push("request failed: " + a.errorText);
  });
  for (const d of ["Runtime", "Network", "Page"]) await p.cmd(d + ".enable");
  p.eval = async (x) => (await p.cmd("Runtime.evaluate", { expression: x, awaitPromise: true, returnByValue: true, userGesture: true })).result.value;
  p.shot = async (n) => shots && writeFileSync(path.join(shots, n + ".png"), Buffer.from((await p.cmd("Page.captureScreenshot")).data, "base64"));
  p.until = async (x, s) => { for (const end = Date.now() + s * 1000; Date.now() < end; await sleep(200)) if (await p.eval(x)) return true; return false; };
  p.key = async (code, key, vk, ms = 60) => { const k = { code, key, windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk }; await p.cmd("Input.dispatchKeyEvent", { type: "keyDown", ...k, ...(key.length === 1 ? { text: key } : {}) }); await sleep(ms); await p.cmd("Input.dispatchKeyEvent", { type: "keyUp", ...k }); await sleep(150); };
  p.click = async (x, y) => { for (const type of ["mouseMoved", "mousePressed", "mouseReleased"]) { await p.cmd("Input.dispatchMouseEvent", { type, x, y, button: type === "mouseMoved" ? "none" : "left", clickCount: 1 }); await sleep(120); } };
  await p.cmd("Page.navigate", { url });
  return p;
}
let failed = false;
const report = (name, ok, lines) => { failed ||= !ok; console.log(`[web ${name}] ${ok ? "ok" : "FAILED"}\n` + lines.map((l) => "      " + l).join("\n")); };
async function autotest(part) {
  let result = ""; const fails = []; const t = Date.now();
  const p = await open(`http://localhost:${port}/?autotest=${part}`, (l) => { if (/AUTOTEST/.test(l)) result = l.trim(); if (/^FAIL/.test(l)) fails.push(l.trim()); if (/^STEPS/.test(l)) console.log(`${((Date.now() - t) / 1000).toFixed(0)} s  ${l.trim()}`); });
  for (let i = 1; !result && Date.now() - t < 240000; i++) { await sleep(200); if (shots && i % 40 === 0) await p.shot(`${part}_${i / 40}`); }
  const n = result.match(/(\d+)\/(\d+)/);
  report(part, !!n && n[1] === n[2] && !p.bad.length, [result || "did not finish; last lines: " + p.log.slice(-4).join(" | "), ...fails, ...new Set(p.bad.slice(0, 8)), `${((Date.now() - t) / 1000).toFixed(0)} s`]);
  await p.close();
}
// Real clicks and keys from a person's point of view: start a life, walk, use the phone, resize, save, reload, continue.
async function input() {
  const steps = [], t = Date.now(); let ok = true;
  const step = (good, what) => { ok &&= !!good; steps.push((good ? "pass  " : "FAIL  ") + what); };
  const p = await open(`http://localhost:${port}/`);
  const size = (w, h) => p.cmd("Emulation.setDeviceMetricsOverride", { width: w, height: h, deviceScaleFactor: 1, mobile: false });
  await size(1366, 768);
  step(await p.until("!document.getElementById('load')", 60), "the menu loads"); await sleep(2500); await p.shot("web_menu");
  // Screen places are for a 1280 x 720 layout, scaled to the window and centred.
  const at = async (x, y) => { const [w, h] = await p.eval("[innerWidth, innerHeight]"); const s = Math.min(w / 1280, h / 720); await p.click(w / 2 + (x - 640) * s, h / 2 + (y - 360) * s); await sleep(500); };
  const snap = () => p.eval("JSON.parse(ks1.snapshot())");
  await at(...MENU.new); await p.shot("web_creator");
  await p.cmd("Input.insertText", { text: "" }); for (const c of "Asha") await p.key("Key" + c.toUpperCase(), c, c.toUpperCase().charCodeAt(0));
  await at(...MENU.start); await sleep(3500); await p.shot("web_home");
  step((await snap()).player?.name === "Asha", "typing a name and clicking Start works");
  await p.click(500, 300); await sleep(400); step(await p.eval("!!document.pointerLockElement"), "a click captures the mouse");
  const before = (await p.cmd("Page.captureScreenshot")).data; await p.key("KeyW", "w", 87, 900); await sleep(300);
  step(before !== (await p.cmd("Page.captureScreenshot")).data, "W moves the player"); await p.shot("web_walked");
  await p.key("Tab", "Tab", 9); await sleep(600); step(await p.eval("!document.pointerLockElement"), "Tab opens the phone and frees the mouse"); await p.shot("web_phone");
  await p.key("Tab", "Tab", 9); await sleep(400); await p.click(500, 300); await sleep(500);
  await p.key("KeyZ", "z", 90); await sleep(500); const free = await p.eval("!document.pointerLockElement"), m0 = (await snap()).minute; await sleep(2500);
  step(free && (await snap()).minute > m0, "Z frees the mouse arrow and the game goes on"); await p.shot("web_pointer"); await p.key("KeyZ", "z", 90); await sleep(500); await p.click(500, 300); await sleep(500);
  await p.eval("document.exitPointerLock()"); await sleep(700); await p.shot("web_pause");   // What Chrome does on Esc.
  const m = (await snap()).minute; await sleep(1500); step((await snap()).minute === m, "Esc pauses the game");
  for (const [w, h] of [[1920, 1080], [1024, 768], [1600, 700]]) { await size(w, h); step(await p.until(`(() => { const c = document.getElementById("canvas"); return c.clientWidth === ${w} && c.clientHeight === ${h} && c.width === ${w}; })()`, 8), `fills a ${w} x ${h} window`); await p.shot(`web_${w}x${h}`); }
  await size(1366, 768); await sleep(500); await at(...MENU.mainMenu); await sleep(2500);   // Saves first.
  await p.cmd("Page.reload"); step(await p.until("!!window.ks1 && !document.getElementById('load')", 60), "the page reloads"); await sleep(2500);
  await at(...MENU.cont); await sleep(3000); step((await snap()).player?.name === "Asha", "the save survives a reload"); await p.shot("web_continued");
  report("input", ok && !p.bad.length, [...steps, ...new Set(p.bad.slice(0, 8)), `${((Date.now() - t) / 1000).toFixed(0)} s`]);
  await p.close();
}
const MENU = { new: [640, 312], start: [330, 640], mainMenu: [640, 510], cont: [640, 355] };
try {
  const todo = [...parts]; const worker = async () => { while (todo.length) { const x = todo.shift(); await (x === "input" ? input() : autotest(x)); } };
  await Promise.all([worker(), worker(), worker()]);   // Three at a time: more would slow each other down.
} catch (e) { failed = true; console.error(e); }
finally { ws.close(); chrome.kill(); server.kill(); await sleep(500); rmSync(tmp, { recursive: true, force: true, maxRetries: 5 }); }
process.exit(failed ? 1 : 0);
