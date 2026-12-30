# Architecture

    Godot (game/) ── bridge/ ── C++ core (core/)
         └── WebSocket, this computer only ── service/ ── Claude API

**One gate.** Every change goes through `Simulation::execute({"cmd": ...})`. Buttons, doors and AI replies all use it, so nothing happens unless a rule allows it. The AI proposes words and at most one action; the core accepts or refuses the action.

| Module | File | Does |
|---|---|---|
| Time, save, load | `core/src/simulation.cpp` | 24-hour clock, weather, hourly and daily events |
| Economy | `core/src/economy.cpp` | Cash, bank, shopping, auto fares, rent, history |
| Daily life | `core/src/life.cpp` | Needs, sleep, study, exercise, suggestions |
| Vehicles | `core/src/vehicles.cpp` | Rent, buy, petrol, wear, repairs, fines |
| Business | `core/src/business.cpp` | Your cafe: stock, prices, staff, customers, rent |
| Careers | `core/src/career.cpp` | Vacancies, interviews, offers, shifts, promotion |
| Population | `core/src/population.cpp` | 360 fictional adults with jobs, homes and schedules |
| Social | `core/src/social.cpp` | Trust, memory, invitations, built-in dialogue, AI gate |
| Language | `core/src/text.cpp` | Finds language, intent and tone in Hindi, Hinglish and English |

Game scripts (`game/scripts/`): `city` builds the map, `people` streams NPC bodies near the player, `traffic`, `sky`, `interiors`, `vehicle` (driving), `human` (procedural characters), `player`, `ui`, `main`.

**Saves** are in `~/.local/share/godot/app_userdata/KS-1/saves`. Each save is written to a temporary file first and the last good one is kept as `.bak`.

## Adding a district
Change the box in `data/osm/query.overpassql`, download it to `data/osm/raw.json`, set the origin and bounds in `data/import_osm.py`, and run it.

    curl --data-urlencode "data@data/osm/query.overpassql" https://overpass-api.de/api/interpreter -o data/osm/raw.json
    python3 data/import_osm.py

## Moving to Unreal Engine 5
Compile `core/src/*.cpp` as an Unreal module, wrap `Simulation` in a `UGameInstanceSubsystem`, and call the same JSON commands. `district.json` can feed PCG and World Partition. The world, characters and UI must be rebuilt in Unreal. None of this has been tried yet.
