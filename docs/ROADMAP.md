# Roadmap: what is real today

| Phase | State |
|---|---|
| 1 Foundation | Done in Godot: menu, character creator, movement, cameras, settings, source control |
| 2 Kanpur world | One district. Real roads, water, parks, metro line and 40 mapped buildings. About 6,000 other buildings are generated. 9 interiors |
| 3 Living city | Done: 360 scheduled people, traffic, trains, weather, day and night |
| 4 AI people | Built-in dialogue and memory work. The Claude service passes tests with a stand-in model but has not been run against the live API. No voice |
| 5 Life simulation | Money, bank, phone, 10 careers, study, and one cafe you can own. No other business types, shopping app or social media |
| 6 Social life | Friendship, contacts, referrals, invitations. No family, romance or calls |
| 7 Advanced | Scooters and cars: rent, buy, drive, petrol, repairs, parking fines. Not started: other vehicles, property, police, sports |
| 8 Polish | Not started |

## Known limits
- Graphics are simple and stylised, not photorealistic. That needs Unreal Engine, a dedicated GPU and professional art.
- JK Temple is an original simplified model on its real footprint, not a replica.
- The flyover is flat, and you can't ride the metro. It is scenery.
- You can enter only the marked places.
- Built-in dialogue understands common topics only. Interview answers are scored by keywords, length and variety.
- Saves are files. PostgreSQL is not connected.
- Driving handling is arcade style. Crashes lower the vehicle's condition number but don't dent it.
- Cafe customers are counted by the rules all day, but you only see them in the room in the evening.

## Next stage
1. A second district: Kalyanpur and IIT Kanpur
2. PostgreSQL saves
3. Buying a home
