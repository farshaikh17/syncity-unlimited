# Gemini's queue

**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.**

One list for Gemini chats and a scheduled Gemini run. No pasted prompt is needed: read this and work.

## Rules
1. Read this file on `main`, plus the open pull requests and the branches, before doing anything.
2. Finish an unfinished job of your own first. Otherwise take the first job nobody has started.
3. Gemini cannot reach GitHub: commit on your own local branch and write the title `[G-01][Gemini, chat name] what it is` in your report. The laptop session pushes it and opens the draft pull request.
4. One job per run. Only one scheduled run at a time.
5. Tests always run with `--headless`: `godot --headless --path . --import --quit`, then `godot --headless --path . --script res://tests/test_runner.gd`. One Godot at a time on the laptop.
6. Never open the game on the laptop; Godot runs only with `--headless` there. Pictures come from GitHub's picture run after the branch is pushed (the laptop session starts it with `gh workflow run screenshots.yml --ref <branch>`), and Claude looks at them.
7. Never weaken a test, force-push, merge, delete anyone's work or spend money. Only the owner merges.
8. End with: `Status:`, `PR link:`, `Summary:`, `What is left:`.

Item numbers in brackets are in [PLAYTEST-1.md](PLAYTEST-1.md).

## Code jobs, one owner each
A job keeps its owner until it is finished or the owner of the project moves it.

| Id | Job | Owner |
|---|---|---|
| G-01 | Finding tools (3.1 to 3.4), branch `gemini/finding-tools` | Code 1 Tools |
| G-11 | How a city starts: historic highway and railway, buying connections, buying land up to the next city, branch `gemini/city-start` | Code 2 |
| G-12 | Planting trees, living farms, camera tilt and zoom limit, branch `gemini/trees-farms-camera` | Code 3 |
| G-02, G-03, G-04 | Models in the game, look of the maps | **not Gemini**: the second Claude |
| G-05, G-07, G-08 | Road bends (2.5), small roundabout (2.7), lights and signs (2.9) | hourly F writes the logic, saved in Drive; Claude in this project puts it in the game |
| G-06, G-09 | Bridges and tunnels (2.6), transport (4.3) | **not Gemini**: the second Claude |
| G-10 | Gemini's finished buildings into the game | Claude in this project |
| E | Textures | hourly E, saved in Drive |
| G | Sample cities and the main test city (6.1) | hourly G, saved in Drive |

Hourly tasks save their work in Drive; rules 3 and 6 above apply only to work committed on the laptop.

## Blender jobs
At most 3 chats use Blender at once. The hourly tasks never take these. Work outside the repository; the owner approves pictures first.

| Chat | Job |
|---|---|
| Blender 1 | Towers and houses, then industry and farms |
| Blender 2 | Street buildings, services, parks, landmarks |
| Blender 3 | Advisers' 3D pictures |
