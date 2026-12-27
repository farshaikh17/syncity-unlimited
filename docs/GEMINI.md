# Gemini's queue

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

## Code queue, in this order
| Id | Job | Now |
|---|---|---|
| G-01 | Finding tools (3.1 to 3.4) | Chat 3, running or next |
| G-02 | Approved models into `assets/models/owner`, listed in `assets/CREDITS.md` | Chat 4, running |
| G-03 | The look of the maps (5.3) | Chat 5, running |
| G-04 | Use the approved models in the game with near, middle and far versions; homes and shops first (5.1) | |
| G-05 | Road bends and diagonals (2.5) | |
| G-06 | Automatic bridges and tunnels (2.6): **not Gemini**, the second Claude does it | taken |
| G-07 | Small roundabout: it exists, the size is wrong (2.7) | |
| G-08 | Traffic lights and stop signs (2.9; undo is OpenCode's clean undo pull request) | |
| G-09 | Automatic buses and one shared rail network (4.3): **not Gemini**, the second Claude does it | taken |
| G-10 | Service buildings and advisers into the game, once they are made (5.2, 5.5) | |

## Blender queue
At most 3 chats use Blender at once. **The scheduled run never takes these.** Work outside the repository; the owner approves pictures first.

| Id | Job |
|---|---|
| B-01 | The rest of the numbered and named buildings |
| B-02 | 16 service buildings |
| B-03 | 7 animated advisers |
| B-04 | Industry and farms |
| B-05 | Landmarks and rewards |
| B-06 | Parks and playgrounds |
