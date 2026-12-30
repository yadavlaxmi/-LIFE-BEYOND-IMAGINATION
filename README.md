# KS-1
**Kanpur Life: Beyond Imagination.** A 3D life simulation set in two real parts of Kanpur: Swaroop Nagar with Moti Jheel, JK Temple and Gumti, and Kalyanpur with IIT Kanpur.

    ./play.sh                      # play
    tools/check.sh                 # all automatic checks, about 30 seconds
    tools/check.sh /tmp/ks1-shots  # the same, plus a visible run that saves screenshots

On a new computer, run `./setup.sh` once first.

## Play in Chrome

    ./start-web.sh                 # opens http://localhost:8060
    tools/export_web.sh            # rebuild after changing the game
    node tools/check_web.mjs       # play the exported game in real Chrome and report every error

Click once in the game so it can use the mouse; Esc gives it back. Saves stay in that browser, separate from the desktop version's saves. AI conversations are desktop only: the browser uses the built-in replies. The first export downloads a 300 MB compiler into `tools/emsdk`.

| Keys | What they do |
|---|---|
| WASD, Shift, Space, mouse, V | Walk or drive, run, jump or handbrake, look, first person |
| E, X | Talk, use, enter, get in or out |
| Left click or Q, F, right click or C | Punch, kick, block |
| G | Take someone's scooter or motorcycle |
| Z | Show the mouse arrow, then click on people, places and vehicles |
| M | Map: click where you want to go and follow the arrow |
| T, N | Take an auto to the chosen place, clear the route |
| Tab, P, O | Phone, answer a call, decline it |
| B, H, L | Namaste, horn, headlight |
| Esc | Pause |

## First things to try
1. Drink water and take a bath in your room, then go outside.
2. After a few minutes an old friend rings. Press P, say yes, and follow the arrow to the tapri for chai.
3. Press M, click Chai Adda and walk there, or press T for an auto. Eat, then talk to someone. Type anything in English, Hindi or Hinglish.
4. Study at the reading room, then apply for work in the Jobs app on your phone.
5. Go to the interview at the business centre, on time, and give full answers.
6. Rent a scooter for ₹200 at Gumti Motors, on the map near Moti Jheel, and drive around.
7. Save up, find a green TO LET sign, and open your own cafe. Run it from Business on your phone.
8. Take the metro from Moti Jheel to IIT Kanpur, or drive there along GT Road from the north-west corner of the map.
9. Be kind to people over several days. They will share numbers, refer you for jobs and invite you out.
10. Trouble is up to you: people hit back or run, someone calls the police, and being caught costs a fine. Stay out of sight and the stars fade.

## Smarter conversations (optional)
The game works offline with built-in replies. For free-form AI conversations, the service in `service/` uses the Claude API, which is paid.

    ant auth login   # or set ANTHROPIC_API_KEY, ant CLI: https://platform.claude.com/docs/en/cli-sdks-libraries/cli/quickstart

Then run `./play.sh`. Set `KS1_MODEL` to use a different Claude model. What players type is sent to the API; without a login nothing leaves the computer. The default model needs 30-day data retention, and refused requests can fall back to another Claude model.

## Folders
| Folder | Contents |
|---|---|
| `core/` | C++17 rules: time, money, jobs, people, memory, saves. No engine code. |
| `bridge/` | Small bindings from the core to Godot: native for desktop, WebAssembly for browsers |
| `web/` | Page and loader for the browser version |
| `game/` | Godot 4.8 project: world, characters, UI |
| `service/` | Node.js AI conversation service |
| `data/` | Map importer, game content and sound generator |
| `docs/` | Architecture, roadmap and credits |
