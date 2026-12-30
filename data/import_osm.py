#!/usr/bin/env python3
"""Turn raw OpenStreetMap data into game/data/district.json.

Metres, x = east, z = south, origin at the district centre.
Real: roads, water, parks, landmarks, mapped buildings and named places.
Generated: every building with "gen": 1. OSM has few footprints here, so the
rest are placed along real roads to fill the blocks.
"""
import json, math, os, random
HERE = os.path.dirname(os.path.abspath(__file__))
LAT0, LON0 = 26.4745, 80.3105
KX = 111320 * math.cos(math.radians(LAT0)); KZ = 110574
# Play area in metres. The query box is larger so roads run past the edge.
X0, X1, Z0, Z1 = -900, 900, -800, 650
WIDTH = dict(trunk=16, trunk_link=8, secondary=12, secondary_link=7, tertiary=9, tertiary_link=6, unclassified=7, residential=6, living_street=5, service=4.5, footway=2, path=2)
xy = lambda p: (round((p["lon"] - LON0) * KX, 1), round((LAT0 - p["lat"]) * KZ, 1))
inside = lambda x, z, m=0: X0 - m <= x <= X1 + m and Z0 - m <= z <= Z1 + m
raw = json.load(open(os.path.join(HERE, "osm", "raw.json")))["elements"]
rnd = random.Random(1857)

def area(p): return sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(p, p[1:] + p[:1])) / 2
def centre(p): return (sum(a[0] for a in p) / len(p), sum(a[1] for a in p) / len(p))
def in_poly(x, z, p):
    c = False
    for (x1, z1), (x2, z2) in zip(p, p[1:] + p[:1]):
        if (z1 > z) != (z2 > z) and x < (x2 - x1) * (z - z1) / (z2 - z1) + x1: c = not c
    return c
def seg_dist(x, z, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]; L = dx * dx + dz * dz
    t = 0 if L == 0 else max(0, min(1, ((x - a[0]) * dx + (z - a[1]) * dz) / L))
    return math.hypot(x - a[0] - t * dx, z - a[1] - t * dz)

roads, builds, water, parks, spots, rail = [], [], [], [], [], []
for e in raw:
    t = e.get("tags", {}); name = t.get("name:en") or t.get("name") or ""
    if e["type"] == "node":
        x, z = xy(e)
        kind = t.get("amenity") or t.get("shop") or t.get("railway") or t.get("tourism")
        if name and kind and inside(x, z): spots.append(dict(name=name, kind=kind, x=x, z=z))
        continue
    g = [xy(p) for p in e.get("geometry", []) if p]
    if e["type"] == "relation":
        outer = [m for m in e.get("members", []) if m.get("role") == "outer" and m.get("geometry")]
        if len(outer) == 1: g = [xy(p) for p in outer[0]["geometry"]]
    if len(g) < 2 or not any(inside(*p, 40) for p in g): continue
    if t.get("highway") in WIDTH:
        run = []
        for p in g + [None]:   # Cut roads at the edge of the play area.
            if p and inside(*p, 60): run.append(p)
            else:
                if len(run) > 1: roads.append(dict(name=name, kind=t["highway"], w=WIDTH[t["highway"]], bridge=1 if t.get("bridge") else 0, pts=run))
                run = []
        continue
    if t.get("railway") == "subway":
        rail.append(dict(tunnel=1 if t.get("tunnel") else 0, pts=[p for p in g if inside(*p, 60)])); continue
    if g[0] == g[-1]: g = g[:-1]
    if len(g) < 3: continue
    if area(g) < 0: g.reverse()
    if t.get("building"):
        lv = t.get("building:levels", ""); h = float(lv) * 3.2 if lv.replace(".", "").isdigit() else rnd.choice([6.4, 9.6, 12.8])
        builds.append(dict(name=name, kind="temple" if t.get("amenity") == "place_of_worship" else t["building"], h=round(h, 1), pts=g))
    elif t.get("natural") == "water": water.append(dict(name=name, pts=g))
    elif t.get("leisure") in ("park", "garden", "pitch", "playground"): parks.append(dict(name=name, pts=g))
rail = [r for r in rail if len(r["pts"]) > 1]

# Spatial grid of road segments, for spacing tests.
CELL = 40; grid = {}
for r in roads:
    for a, b in zip(r["pts"], r["pts"][1:]):
        for i in range(int(min(a[0], b[0]) // CELL) - 1, int(max(a[0], b[0]) // CELL) + 2):
            for j in range(int(min(a[1], b[1]) // CELL) - 1, int(max(a[1], b[1]) // CELL) + 2):
                grid.setdefault((i, j), []).append((a, b, r["w"]))
def clear_of_roads(cx, cz, rad):
    return all(seg_dist(cx, cz, a, b) > w / 2 + rad for a, b, w in grid.get((int(cx // CELL), int(cz // CELL)), []))
blocked = [w["pts"] for w in water] + [p["pts"] for p in parks]
temple_ground = [[xy(p) for p in e["geometry"]] for e in raw if e.get("tags", {}).get("name") == "JK Temple" and e.get("tags", {}).get("landuse")]
blocked += temple_ground
parks += [dict(name="JK Temple gardens", pts=g if area(g) > 0 else g[::-1]) for g in ([list(p) for p in q[:-1]] for q in temple_ground)]
circles = {}
def taken(x, z, r):
    i, j = int(x // CELL), int(z // CELL)
    return any(math.hypot(x - a, z - b) < r + c for u in (-1, 0, 1) for v in (-1, 0, 1) for a, b, c in circles.get((i + u, j + v), []))
def take(x, z, r): circles.setdefault((int(x // CELL), int(z // CELL)), []).append((x, z, r))
for b in builds:
    c = centre(b["pts"]); R = max(math.hypot(p[0] - c[0], p[1] - c[1]) for p in b["pts"])
    s = max(4, R / 3)
    for p in b["pts"] + [c]: take(p[0], p[1], s)

real = len(builds)
MAIN = ("trunk", "secondary", "tertiary")
for r, row in [(r, k) for k in (0, 1, 2) for r in roads]:   # Street front first, then two rows behind it.
    if r["kind"] in ("footway", "path", "trunk_link", "secondary_link") or r["bridge"]: continue
    main = r["kind"] in MAIN and row == 0
    for a, b in zip(r["pts"], r["pts"][1:]):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        if L < 9: continue
        ux, uz = (b[0] - a[0]) / L, (b[1] - a[1]) / L
        for side in (-1, 1):
            d = 5.0
            while d < L - 4:
                w = rnd.uniform(8, 13); dep = rnd.uniform(9, 14)
                off = r["w"] / 2 + 2.6 + dep / 2 + row * 15.5
                cx, cz = a[0] + ux * d - uz * side * off, a[1] + uz * d + ux * side * off
                R = math.hypot(w, dep) / 2
                if inside(cx, cz) and rnd.random() < 0.93 and clear_of_roads(cx, cz, min(w, dep) / 2 + 1.2) and not taken(cx, cz, R * 0.72) and not any(in_poly(cx, cz, p) for p in blocked):
                    take(cx, cz, R * 0.72)
                    lv = rnd.choices([1, 2, 3, 4, 5, 6], [8, 30, 32, 16, 8, 6] if main else [14, 40, 34, 10, 2, 0])[0]
                    P = [(cx + ux * i * w / 2 - uz * k * dep / 2, cz + uz * i * w / 2 + ux * k * dep / 2) for i, k in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
                    if area(P) < 0: P.reverse()
                    # Side that faces the road, for doors and shop fronts.
                    builds.append(dict(gen=1, row=row, kind="shop" if main and rnd.random() < 0.8 else "house", h=round(lv * 3.2, 1), pts=[[round(q, 1) for q in p] for p in P],
                                       face=[round(uz * side, 3), round(-ux * side, 3)]))
                d += w + rnd.uniform(0.3, 2.5)

def poi(tag): return next((dict(x=s["x"], z=s["z"]) for s in spots if s["name"] == tag), None)
temple = next(centre(b["pts"]) for b in builds if b.get("name") == "JK Temple" and not b.get("gen"))
llr = poi("Lala Lajpat Rai and Associate Hospital"); metro = next(centre(b["pts"]) for b in builds if b.get("name") == "Moti Jheel")
garden = centre(next(p["pts"] for p in parks if p["name"] == "Japani Garden"))
lake = max(water, key=lambda w: abs(area(w["pts"])) if 200 < centre(w["pts"])[0] < 500 else 0)
# Put enterable places in generated buildings that face a real street.
want = dict(home=(80, 120), cafe=(420, -120), shop=(520, 330), office=(120, -260), bank=(330, 60), library=(250, 160), school=(-150, 200), hospital=(llr["x"], llr["z"]))
places, used = {}, set()
for pid, (tx, tz) in want.items():
    best = min((b for b in builds if b.get("gen") and b["row"] == 0 and id(b) not in used and b["h"] >= 6), key=lambda b: math.dist(centre(b["pts"]), (tx, tz)))
    used.add(id(best)); best["place"] = pid
    if pid == "hospital": best["h"] = 16.0
    if pid == "office": best["h"] = 19.2
    c = centre(best["pts"]); f = best["face"]
    edge = max(((p[0] + q[0]) / 2 - c[0]) * f[0] + ((p[1] + q[1]) / 2 - c[1]) * f[1] for p, q in zip(best["pts"], best["pts"][1:] + best["pts"][:1]))
    places[pid] = dict(x=round(c[0] + f[0] * edge, 1), z=round(c[1] + f[1] * edge, 1), fx=f[0], fz=f[1])
# Three units to let for the player's own cafe, and an open plot for the garage.
for pid, t in dict(unit_lake=(425, 10), unit_gumti=(470, 370), unit_lane=(-90, 240), motors=(250, 90)).items():
    best = min((b for b in builds if b.get("gen") and b["row"] == 0 and "place" not in b), key=lambda b: math.dist(centre(b["pts"]), t))
    c = centre(best["pts"]); f = best["face"]; best["place"] = pid; best["kind"] = "shop"
    edge = max(((p[0] + q[0]) / 2 - c[0]) * f[0] + ((p[1] + q[1]) / 2 - c[1]) * f[1] for p, q in zip(best["pts"], best["pts"][1:] + best["pts"][:1]))
    places[pid] = dict(x=round(c[0] + f[0] * edge, 1), z=round(c[1] + f[1] * edge, 1), fx=f[0], fz=f[1])
    if pid == "motors":
        places[pid].update(cx=round(c[0], 1), cz=round(c[1], 1))
        builds[:] = [b for b in builds if not b.get("gen") or (b.get("place") or "") not in ("motors",) and (b.get("place") or math.dist(centre(b["pts"]), c) > 17)]
        trees_clear = c
def nearest_road(x, z, away=0):
    p = min((q for r in roads if r["kind"] not in ("trunk",) and not r["bridge"] for q in r["pts"] if inside(*q, -20)), key=lambda q: math.dist(q, (x, z))); return p
for pid, c in dict(temple=temple, metro=metro, park=garden).items():
    p = nearest_road(*c) if pid != "park" else c
    places[pid] = dict(x=round(p[0], 1), z=round(p[1], 1), fx=0, fz=1)
zones = [(x, z) for x in range(-600, 800, 280) for z in range(-560, 560, 210)][:30]
for i, (x, z) in enumerate(zones):
    p = nearest_road(x, z); places[f"home_zone_{i}"] = dict(x=p[0], z=p[1], fx=0, fz=1)
trees = []
for pk in parks:
    P = pk["pts"]; xs = [p[0] for p in P]; zs = [p[1] for p in P]
    for _ in range(min(90, int(abs(area(P)) / 90))):
        x, z = rnd.uniform(min(xs), max(xs)), rnd.uniform(min(zs), max(zs))
        if in_poly(x, z, P) and inside(x, z) and math.dist((x, z), temple) > 48 and clear_of_roads(x, z, 1) and not any(in_poly(x, z, w["pts"]) for w in water): trees.append([round(x, 1), round(z, 1), round(rnd.uniform(.8, 1.4), 2)])
for r in roads:
    if r["kind"] in ("secondary", "tertiary", "residential"):
        for a, b in zip(r["pts"], r["pts"][1:]):
            if math.dist(a, b) > 25 and rnd.random() < .35:
                m = rnd.uniform(.3, .7); L = math.dist(a, b); o = r["w"] / 2 + 1.4
                x, z = a[0] + (b[0] - a[0]) * m - (b[1] - a[1]) / L * o, a[1] + (b[1] - a[1]) * m + (b[0] - a[0]) / L * o
                if inside(x, z) and clear_of_roads(x, z, .5) and not taken(x, z, .8): trees.append([round(x, 1), round(z, 1), round(rnd.uniform(.7, 1.2), 2)])
trees = [t for t in trees if math.dist(t[:2], trees_clear) > 14]
out = dict(name="Swaroop Nagar, Moti Jheel and Gumti", origin=[LAT0, LON0], bounds=[X0, X1, Z0, Z1], attribution="Map data (c) OpenStreetMap contributors, ODbL 1.0",
           roads=roads, buildings=builds, water=water, parks=parks, rail=rail, trees=trees, places=places,
           spots=[s for s in spots if s["kind"] in ("hospital", "bank", "station", "college", "school", "place_of_worship", "restaurant", "cafe", "cinema", "clothes", "hotel", "police", "artwork")])
path = os.path.join(HERE, "..", "game", "data", "district.json"); json.dump(out, open(path, "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
print(f"roads {len(roads)}  real buildings {real}  generated {len(builds) - real}  water {len(water)}  parks {len(parks)}  rail {len(rail)}  trees {len(trees)}  places-of-interest {len(out['spots'])}  file {os.path.getsize(path) // 1024} KB")
print({k: (v['x'], v['z']) for k, v in places.items()})
