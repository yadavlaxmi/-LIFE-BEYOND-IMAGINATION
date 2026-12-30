# Roadmap: what is real today

| Phase | State |
|---|---|
| 1 Foundation | Done in Godot: menu, character creator, movement, cameras, settings, source control |
| 2 Kanpur world | Two districts, joined by metro, auto and GT Road. Real roads, water, parks, metro line and about 590 mapped buildings. About 10,600 other buildings are generated. 13 interiors |
| 3 Living city | Done: 500 scheduled people, traffic, trains, weather, day and night |
| 4 AI people | Built-in dialogue and memory work. The Claude service passes tests with a stand-in model but has not been run against the live API. No voice |
| 5 Life simulation | Money, bank, phone, 11 careers, study, and one cafe you can own. No other business types, shopping app or social media |
| 6 Social life | Friendship, contacts, referrals, invitations. Five old friends from the start, and phone calls. No family or romance |
| 7 Advanced | Scooters, motorcycles and cars: rent, buy, drive, petrol, repairs, parking fines. Fist fights, stolen two-wheelers, police and arrest. Map waypoints with road distance. Not started: property, sports, weapons |
| 8 Polish | Started: shaped vehicles with drivers, recessed windows, brick, shop signs, power lines. Runs in Chrome |

## Known limits
- Graphics are simple and stylised, not photorealistic. That needs Unreal Engine, a dedicated GPU and professional art.
- JK Temple is an original simplified model on its real footprint, not a replica.
- The flyover is flat. Metro and GT Road trips fade to black; you don't see the ride. The railway in Kalyanpur has no trains.
- Nobody dies in fights: people get up again, and you wake up in hospital. Cars can't be stolen. Police come on motorcycles only, and drive through other traffic.
- You can enter only the marked places.
- Built-in dialogue understands common topics only. Interview answers are scored by keywords, length and variety.
- Saves are files. PostgreSQL is not connected.
- Driving handling is arcade style. Crashes lower the vehicle's condition number but don't dent it.
- Cafe customers are counted by the rules all day, but you only see them in the room in the evening.

- Shop signs are made up, and most facades are generated: the map data has building outlines, not photos.
- The browser version has no AI conversations and keeps its own saves.

## Next stage
1. More lifelike people: faces, hands, walking
2. Buying a home
3. PostgreSQL saves
