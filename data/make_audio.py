#!/usr/bin/env python3
"""Synthesise KS-1's original sound effects into game/audio (22 kHz mono)."""
import math, os, random, struct, wave
SR = 22050; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "audio"); R = random.Random(7)
def save(n, s):
    m = max(1e-6, max(abs(x) for x in s)); g = 0.8 / m
    with wave.open(os.path.join(OUT, n + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(b"".join(struct.pack("<h", int(x * g * 32767)) for x in s))
def noise(sec, k):
    y = 0; o = []
    for _ in range(int(sec * SR)): y += k * (R.uniform(-1, 1) - y); o.append(y)
    return o
def loop(s, f=0.5):  # Crossfade the end into the start.
    n = int(f * SR); b = s[:-n]
    for i in range(n): b[i] = b[i] * i / n + s[len(b) + i] * (1 - i / n)
    return b
def tone(fs, sec, dec, a=0.005): return [sum(math.sin(6.2832 * f * i / SR) * v for f, v in fs) * min(1, i / SR / a) * math.exp(-i / SR * dec) for i in range(int(sec * SR))]
def put(b, s, t, v=1):
    i = int(t * SR)
    for k, x in enumerate(s):
        if i + k < len(b): b[i + k] += x * v
t = noise(8.5, .03); t = [x * (1 + .4 * math.sin(6.2832 * i / SR / 4)) for i, x in enumerate(t)]
save("traffic", loop(t)); save("rain", loop(noise(4.5, .6))); save("room", loop(noise(4.5, .015)))
b = [x * .02 for x in noise(9, .2)]
for _ in range(22):
    f = R.uniform(2200, 4200); n = int(R.uniform(.05, .14) * SR); ph = 0; c = []
    for i in range(n): ph += 6.2832 * (f + 900 * math.sin(i / n * 6)) / SR; c.append(math.sin(ph) * math.sin(math.pi * i / n))
    s = R.uniform(0, 8)
    for k in range(R.randint(1, 4)): put(b, c, s + k * .17, .5)
save("birds", loop(b))
save("crickets", loop([math.sin(6.2832 * 4300 * i / SR) * max(0, math.sin(6.2832 * 22 * i / SR)) * (1 if (i / SR) % .9 < .45 else 0) for i in range(int(4.5 * SR))]))
save("engine", [math.tanh(1.5 * sum(math.sin(6.2832 * 40 * k * i / SR + k) / k for k in (1, 2, 3, 5))) for i in range(SR)])
save("horn", [math.tanh(2 * (math.sin(6.2832 * 420 * i / SR) + math.sin(6.2832 * 525 * i / SR))) * min(1, i / 300, (9000 - i) / 600) for i in range(9000)])
save("step", [x * math.exp(-i / SR * 45) for i, x in enumerate(noise(.13, .25))])
save("door", [x * math.exp(-i / SR * 14) for i, x in enumerate(noise(.35, .08))])
save("notify", tone([(880, 1), (1320, .5)], .16, 14) + tone([(1175, 1), (1760, .5)], .4, 9))
save("click", tone([(1500, 1)], .05, 90)); save("coin", tone([(1900, 1), (2850, .6)], .3, 14))
save("bell", tone([(520, 1), (1040, .6), (1390, .5), (2210, .3)], 2.6, 1.7, .002))
print("audio:", len(os.listdir(OUT)), "files")
