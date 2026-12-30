# Architecture

    Godot (game/) ── bridge/ ── C++ core (core/)
         ├── in a browser: web_core.gd ── web/ks1_glue.js ── core/ as WebAssembly
         └── WebSocket, this computer only ── service/ ── Claude API

**One gate.** Every change goes through `Simulation::execute({"cmd": ...})`. Buttons, doors and AI replies all use it, so nothing happens unless a rule allows it. The AI proposes words and at most one action; the core accepts or refuses the action.

| Module | File | Does |
|---|---|---|
| Time, save, load | `core/src/simulation.cpp` | 24-hour clock, weather, hourly and daily events |
| Economy | `core/src/economy.cpp` | Cash, bank, shopping, auto and metro fares, rent, history |
| Daily life | `core/src/life.cpp` | Needs, sleep, study, exercise, suggestions |
| Vehicles | `core/src/vehicles.cpp` | Rent, buy, petrol, wear, repairs, fines |
| Business | `core/src/business.cpp` | Your cafe: stock, prices, staff, customers, rent |
| Careers | `core/src/career.cpp` | Vacancies, interviews, offers, shifts, promotion |
| Population | `core/src/population.cpp` | 360 fictional adults in the first district and 140 in Kalyanpur, with jobs, homes and schedules |
| Social | `core/src/social.cpp` | Trust, memory, invitations, built-in dialogue, AI gate |
| Street | `core/src/street.cpp` | Old friends, phone calls, fights, stolen two-wheelers, police interest, arrest, hospital |
| Language | `core/src/text.cpp` | Finds language, intent and tone in Hindi, Hinglish and English |

Game scripts (`game/scripts/`): `city` builds one district at a time, `bodywork` shapes vehicles, `people` streams NPC bodies near the player, `traffic`, `sky`, `interiors`, `vehicle` (driving), `human` (procedural characters), `player`, `ui`, `main`.


Street scripts: `brawl` moves fighters, owners and police; `nav` finds the way by road and draws the arrows; `tapri` builds the stalls. They ask the core what a blow or a theft leads to and only show it.

**Saves** are in `~/.local/share/godot/app_userdata/KS-1/saves`. Each save is written to a temporary file first and the last good one is kept as `.bak`.

**Browser version.** Browsers can't load the native library `libks1.so`, so `bridge/ks1_web.cpp` compiles the same `core/` to `ks1_core.wasm` and `sim.gd` picks the right one. Rules exist once. The export uses the no-threads template, so any plain web server works.

## Adding a district
All districts share one coordinate system, and only one is built at a time.
1. Write a query like `data/osm/query_kalyanpur.overpassql` and download it to `data/osm/raw_<name>.json`.
2. Add the district to `DISTRICTS` in `data/import_osm.py` and to `FILES` in `game/scripts/city.gd`.
3. Add its places, people and transport links in `data/make_content.py`. Run both Python scripts.

    curl --data-urlencode "data@data/osm/query.overpassql" https://overpass-api.de/api/interpreter -o data/osm/raw.json
    curl --data-urlencode "data@data/osm/query_kalyanpur.overpassql" https://overpass-api.de/api/interpreter -o data/osm/raw_kalyanpur.json
    python3 data/import_osm.py

## Moving to Unreal Engine 5
Compile `core/src/*.cpp` as an Unreal module, wrap `Simulation` in a `UGameInstanceSubsystem`, and call the same JSON commands. `district.json` can feed PCG and World Partition. The world, characters and UI must be rebuilt in Unreal. None of this has been tried yet.

## Realism effects
Everything here also runs in the browser, whose renderer (`gl_compatibility`) has no volumetric fog and no compositor effects.

| Effect | Where | How |
|---|---|---|
| Procedural noise, normal, roughness and occlusion maps | `tools/make_textures.py`, `game/textures/*.png` | Seamless noise baked into one image per material: R, G normal, B roughness, A occlusion |
| Screen-space occlusion, soft shadows | `sky.gd`, `effects.gd` | Occlusion on High and Ultra; shadow softness and size follow the quality setting |
| HDRI sky | `sky.gdshader`, `sky.gd` | Two photographed skies (day, dusk), turned so their sun matches the clock; they also light the scene |
| Terrain deformation | `tracks.gd`, `ground.gdshader` | A 5 cm height map follows the player; a fine mesh sinks by it. Collision stays flat |
| Suspension | `suspension.gd`, `vehicle.gd` | A spring and damper per wheel move the body you see. Steering and speed do not depend on it |
| Particles | `effects.gd`, `vehicle.gd` | Wheel dust and spray, footfall dust, leaves, rain splashes, exhaust |
| Light shafts, light beams | `post.gdshader`, `beam.gdshader` | Shafts are traced on screen towards the sun; lamps and headlights have glowing cones |
| Motion blur | `post.gdshader` | Camera movement only; the player and vehicle stay sharp. Can be turned off in Settings |
| Colour grading | `Effects.film()` | A colour table built at start |
| People | `human.gd` | A sculpted head with a light version beyond 9 m; hair and beard grow out of the same surface |

Speed: `Effects.pace()` lowers the 3D resolution when frames take longer than 1/31 s. The sky is updated only every 4 s in play, because each change redraws its reflections. `node tools/check_web.mjs speed` measures every quality level in Chrome.

To bake the maps again: `python3 tools/make_textures.py` (needs numpy and Pillow). Give it a folder with the two `.hdr` files to bake the skies too.
