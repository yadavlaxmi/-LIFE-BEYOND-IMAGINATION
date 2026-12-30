# KS-1
**Kanpur Life: Beyond Imagination.** A 3D life simulation set in a real 1.8 × 1.45 km part of Kanpur: Swaroop Nagar, Moti Jheel, JK Temple and Gumti.

    ./play.sh                      # play
    tools/check.sh                 # all automatic checks, about 30 seconds
    tools/check.sh /tmp/ks1-shots  # the same, plus a visible run that saves screenshots

On a new computer, run `./setup.sh` once first.

**Controls:** WASD walk or drive, Shift run, Space jump, mouse look, E talk, use, get in or out, X get out at the pump, H horn, Tab phone, M map and auto-rickshaw, V first person, Esc pause.

## First things to try
1. Drink water and take a bath in your room, then go outside.
2. Press M and take an auto to Chai Adda. Eat, then talk to someone. Type anything in English, Hindi or Hinglish.
3. Study at the reading room, then apply for work in the Jobs app on your phone.
4. Go to the interview at the business centre, on time, and give full answers.
5. Rent a scooter for ₹200 at Gumti Motors, on the map near Moti Jheel, and drive around.
6. Save up, find a green TO LET sign, and open your own cafe. Run it from Business on your phone.
7. Be kind to people over several days. They will share numbers, refer you for jobs and invite you out.

## Smarter conversations (optional)
The game works offline with built-in replies. For free-form AI conversations, the service in `service/` uses the Claude API, which is paid.

    ant auth login   # or set ANTHROPIC_API_KEY, ant CLI: https://platform.claude.com/docs/en/cli-sdks-libraries/cli/quickstart

Then run `./play.sh`. Set `KS1_MODEL` to use a different Claude model. What players type is sent to the API; without a login nothing leaves the computer. The default model needs 30-day data retention, and refused requests can fall back to another Claude model.

## Folders
| Folder | Contents |
|---|---|
| `core/` | C++17 rules: time, money, jobs, people, memory, saves. No engine code. |
| `bridge/` | Small binding from the core to Godot |
| `game/` | Godot 4.8 project: world, characters, UI |
| `service/` | Node.js AI conversation service |
| `data/` | Map importer, game content and sound generator |
| `docs/` | Architecture, roadmap and credits |
