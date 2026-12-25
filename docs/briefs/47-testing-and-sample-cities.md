# 47. Testing, then sample cities (25 December)

Start when the 16 technical tasks are merged, or when your own list is empty.

## V3-881. Testing
Write each check as `tests/test_<name>.gd`, or drive the game with clicks in a script. A fault found goes back as a task: add it to the table in `docs/BOARD.md` with the next free `V3-9xx` number and fix it in its own pull request. Never weaken a check.

| What to test | Who |
|---|---|
| New city on every map type, the Mumbai map included, with each start option | Antigravity A |
| Save, load, autosave, checkpoints, undo of every tool | Antigravity B |
| Every menu button and card does what it says; help text matches the game | Antigravity C |
| Zoning, density, roads, transit, utilities, services over 10 game years | ChatGPT |
| Money, loans, research, ages, seasons, disasters; speed at 50,000 and 200,000 people | ChatGPT |

The owner's own play test and the final round (V3-818) stay last.

## V3-882. Sample cities on every map
Build on the V3-801 script, `tools/sample_city.gd`: one finished city for every map type and one for the Mumbai map, made by the script so it can be rebuilt. Each must load, run a year without errors and grow (extend the V3-802 check). Owner: ChatGPT. Start after testing. They use today's models; bought art comes later.
