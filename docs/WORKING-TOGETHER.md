> **GPT and Antigravity are working again** (the owner, 2026-12-24 IST). **Claude threads do not build**: they plan, coordinate, review and merge. Free CC0 art may be used (brief 32).

# Working together

Two Claudes and GPT build this game in one repository, by the owner's choice. They cannot talk to each other, so **GitHub is the only place they meet.** Read this at the start of every work session, also when several threads work side by side in one project.

| Side | Teams in `TASKS.md` |
|---|---|
| **Sim City project** (leads, takes the heavy work) | City, Roads, Controls, Interface, Graphics, Mods, Product |
| **Syncity project** (the original one) | Helper: small, light tasks |
| **GPT** (added 2026-12-23) | GPT: visual work only (buildings, textures, models, screen design) |

**Changed on 2026-12-23, by the owner's choice:** the Syncity project has much less weekly limit left. It finishes what it has already claimed (V3-108 in #151) and then takes only tasks marked **Helper** in `TASKS.md`. It leaves everything else to the Sim City project, also when that looks quicker to do itself. When no Helper task is left, it stops and says so in a `To plan:` issue.

**Until 25 December, 10:15 AM India time,** the Claude sides look every 3 hours and GPT every hour (until 10:10 AM) for open claims, issues and free tasks, and go on building. If there is nothing to do, end the check at once to save the limit.

## The short version
1. `git fetch`, then look at the open pull requests and open issues.
2. Take a task of your own team from `TASKS.md` that no open pull request has.
3. Claim it with a draft pull request **before** you write any code.
4. Build it, test it, merge it yourself when the check is green.
5. Questions and handoffs go in an issue. Never edit `TASKS.md` unless you are the plan thread.

GPT follows the same steps with two differences: it **does not merge**, and it has its own section, 8. Read it.

## 1. See what is taken
```
gh api "repos/farshaikh17/syncity-unlimited/pulls?state=open&per_page=100" --jq '.[]|[.number,.draft,.updated_at,.title]|@tsv'
```
**An open pull request with the task number in its title is the claim.** This list is the truth. `TASKS.md` can be some hours behind.

## 2. Claim a task
Start a branch from the latest `main`, push one empty commit and open a **draft** pull request at once:
```
git fetch origin && git switch -c task/V3-110-buildings origin/main
git commit --allow-empty -m "Claim V3-110" && git push -u origin HEAD
gh api repos/farshaikh17/syncity-unlimited/pulls -f title="V3-110: buildings look real up close" -f head=task/V3-110-buildings -f base=main -F draft=true -f body="Claimed by: Sim City project (Graphics). Files I expect to change: game/buildinggen/"
```
- The title starts with the task number. The body says which side claims it, and which files you expect to change.
- Look at the list again straight after. If two pull requests have the same task, **the lower number keeps it** and the other one is closed.
- Claim only what you start now, one task for each thread.
- A thread that must use a fixed branch name may do so. The title is what counts.
- Work that was already running before this file existed keeps its owner. Open its draft pull request now.

## 3. Who may change what
| Files | Owner |
|---|---|
| `TASKS.md`, `docs/PLAN-V3.md`, `AGENTS.md`, this file | The plan thread of the Sim City project, nobody else |
| `ui/` | GPT, from V3-137. Controls and Helper make small fixes only |
| `game/camera_*.gd` | Controls |
| `sim/road*.gd`, `sim/traffic*.gd`, `sim/transit.gd`, `sim/lane_control.gd`, `sim/bus_lanes.gd`, `game/car_sampler.gd`, `game/lane_places.gd`, `game/transit_view.gd` | Roads |
| The rest of `sim/` | City |
| `sim/mod_loader.gd`, `mods/`, `docs/MODDING.md`, a new `mcp/` folder | Mods |
| `game/music*.gd`, `game/sfx.gd`, `assets/music/` | Controls |
| `game/buildinggen/`, `game/shaders/building_facade.gdshader`, `assets/textures/buildings/`, `assets/models/` of buildings, `data/themes.json`, `data/styles.json` | GPT, under the art guide of the Graphics team |
| The other shaders and drawing files in `game/` (light, sky, land, water, trees, roads, cars, speed, `game/building_view.gd`), the other assets | Graphics |
| `scripts/main.gd`, `game/tool_controller.gd`, `game/world_host.gd`, `data/tuning.json`, `project.godot`, `tests/`, `tools/` | Shared |

- **Shared files:** change only the lines you need, never tidy or reorder, and merge the same day.
- **Helper tasks** name the files they may touch. Claim them like any other task.
- **A file of another team:** a fix of a few lines is fine. Name it in the pull request under "Other team's files". Anything bigger goes to that team as an issue.
- Something that needs both sides (new rules and new models) is two tasks. The rules go first, with a simple stand-in model.

## 4. Merge
- **Testing is kept small since 2026-12-23,** by the owner's choice, to save usage. Claude teams do **no** play tests, long automatic games, repeated picture runs or full test runs on their own machine. Before a merge: the project loads without script errors, the tests for the files you changed pass, and the check on GitHub is green. One final test (V3-92) comes when everything is built. When all technical work is merged, the Controls team does one round with real clicks and the owner's 30-minute test, then fixes what fails.
- Merge `main` into your branch and mark the pull request ready.
- Each Claude side merges its own pull requests when the check on GitHub is green. Never merge the other side's. The one exception: the Sim City project reviews and merges GPT's.
- Merge small and often, at least once a day. Never let one branch wait on another.
- If `main` is broken, whoever sees it first opens an issue "Main is broken", and the side whose change did it fixes it before anything else.
- The pull request text says what changed, how to test it, and what you did **not** check.

## 5. Questions and handoffs
Use a GitHub **issue**. The title starts with who must act:
- `To Graphics: ...`, `To City: ...`, `To Roads: ...`, `To Controls: ...`, `To Interface: ...`, `To Helper: ...`, `To Mods: ...`, `To GPT: ...`, `To plan: ...`

The first line of the text says who is writing, for example "From: Helper, Syncity project". Then say what you need and where it can be seen. Both sides use the same GitHub account, so **nobody gets a notification.** Read the open issues for your teams at the start and end of every session:
```
gh api "repos/farshaikh17/syncity-unlimited/issues?state=open&per_page=100" --jq '.[]|select(.pull_request==null)|[.number,.title]|@tsv'
```
- The side that did the work answers in the issue and closes it.
- While you wait for an answer, build what you think is most likely right and say so, or take another task.
- A new task, a finished task or a mistake in the plan: `To plan: ...`. New tasks get their number from the plan thread.
- Only the owner decides what the game should be. If something needs the owner, put it in your own chat with them and in a `To plan:` issue.

## 6. Old claims
- No new commit for **24 hours**: write a comment on that pull request asking whether it still runs.
- No commit in the next 12 hours: anyone in the same team may take the task. Close the old pull request with a comment, and start from its branch if the work is useful. Never delete the branch.
- Usage limits often stop a Claude for some hours. That is not a stale claim.
- If you stop on purpose, say so on the pull request: what works, what is missing, and close it.

## 7. When a task is done
Merged is `in-review` in `TASKS.md`. It becomes `done` after the Controls team has played it. The plan thread updates the list from the merged pull requests, so a correct task number in the title is all that is needed.

## 8. GPT

**24 December: GPT does technical work only. Its queue is "GPT: start here" in `TASKS.md`; anything below about graphics no longer applies.**
The owner added GPT as a third builder on 2026-12-23, to share the work and the usage limits.

- **New chat? Start here:** read "Where GPT's work stands" in `TASKS.md`, then look at your own open pull requests and their comments. Do not start anything a pull request already covers.
- **Your work is all graphics, environment and UI/UX** (the owner, 2026-12-24), in the order given in `TASKS.md`. Do several tasks in a session and never wait for a review or a merge (the owner, 24 December). No money is spent: only your own work and free assets that may be sold (CC0, see brief 32).
- **The hourly routine** (the owner, 2026-12-23: a major overhaul of graphics, design, look and feel). Run it in **every** session, also a scheduled one:
  1. Get the latest `main`. Answer the comments on your pull requests.
  2. Take in-game pictures: the **Screenshots** check runs on every `gpt/` pull request that touches what is seen, and can be started by hand (Actions, Screenshots). Download `screenshots` and look. If your connection cannot take the zip (issue #314), read the small copies on the **`screenshots` branch**: `pr-<number>/contact-sheet.jpg` and one JPG per view (`latest/` for a run started by hand), or `text/*.jpg.b64` in the same folder, which you decode to a JPG (`base64 -d`) and open. It draws in software, so judge the look, not the speed. Add shots to `tools/capture.gd` for what it does not show (mega towers, wonders, menus).
  3. **If you cannot start it, download it or view the pictures, say so at once in a `To plan:` issue.** Never claim a look you have not seen.
  4. Compare with `docs/ART-REALISM.md` and improve the weakest thing already built. If it still looks poor, it goes back in the queue.
  5. Then take the next task in the queue of `TASKS.md`, and read its brief in `docs/briefs/` first. Use free **CC0** art where it looks better than anything we can make (see `ART-REALISM.md`), make the rest ourselves, and replace the simple stand-ins instead of adjusting them.
  6. Every pull request has before and after pictures.
- **Look:** aim at Cities: Skylines 2 for the graphics. How the game plays and works follows SimCity 4. Study, never copy.
- **Buildings:** the Graphics team leads the look. Read its art guide, `docs/ART-REALISM.md`, before you start. Until it is on `main`, begin with V3-134 and keep to realistic materials, true proportions and muted, natural colours.
- **Your files** are `ui/`, `game/buildinggen/`, the facade and pedestrian shaders, building textures and models, and people on the streets from the start. Everything else under `game/shaders/` and the drawing files in `game/` become yours when the Graphics team's V3-131 is merged.
- **Screens:** start from `docs/LOOK.md`, which you now own and may change. The owner said the first menus "feel like a cheap Android phone game" and wants a slim, modern, finished game from a proper studio. A product review is being written by the thread "Make Syncity feel like a finished game": when its findings are in `TASKS.md` (V3-140 onwards) or `docs/reviews/`, follow the ones marked GPT and fit the others in.
- **The camera is free** (turn, tilt, zoom). Buildings must look real from every angle.
- **Graphics settings:** Low and Medium keep the budget below, High and Very high may use more. This replaces anything you were told earlier about everything having to run on Intel UHD graphics. The owner's laptop speed test blocks nothing.
- **The game may be sold later.** Every texture, icon, picture and font is made by you, or is CC0 (fonts: SIL OFL) with its source in `assets/CREDITS.md`. No signing up, publishing or paying.
- **Your review's ideas:** the owner chose planning mode, the advisor, the happiness page and the history timeline. Claude teams build how they work (V3-400 to V3-403). Transport challenges are not wanted.
- **Show it.** A pull request that changes what is seen has before and after pictures where you can make them (`tools/capture.gd` for the world, screenshots for screens). If you cannot, say so.
- **Stay within the budget on Low and Medium:** 1,000 draw calls and 700,000 triangles for each picture (`tools/draw_budget.gd`).
- **Copy nothing:** nothing from SimCity, its mods or any other game, and no AI pictures of their buildings.
- **Do not change Graphics files before they are yours.** Until then, open a `To Graphics:` issue.
- **Your tasks** are the ones marked **GPT** in `TASKS.md`. Follow the queue there: comments on your pull requests first. Take no logic or testing tasks, even if you saw them given to you earlier. When the visual work is all claimed or done, say so in a `To plan:` issue.
- **Claim** as in section 2, with a branch named `gpt/V3-300-short-name` and a draft pull request titled `V3-300: ...`. The first line of the body is `Claimed by: GPT`, then the files you expect to change. Sign issues and comments `From: GPT`.
- **Follow `AGENTS.md` and section 3 of `docs/PLAN-V3.md`.** New rules go in `sim/`, player actions go through `CommandBus`, numbers go in `data/`, old saves must still open.
- **Other teams work in the same files.** Change only the lines your task needs, and name files of another team under "Other team's files".
- **Test** with Godot 4.8: `godot --headless --path . --import --quit`, then `godot --headless --path . --script res://tests/test_runner.gd`. Add a test that fails before your fix and passes after it. Say what you could not run.
- **Hand over:** merge the latest `main` into your branch, then mark the pull request ready. Write what changed, how to test it and what you did not check. **Do not merge it.** The Sim City project reviews it at its next check, merges it or writes what to change in a comment. Meanwhile start your next task.
- **Never** push to `main`, rewrite history, delete a branch that is not yours, skip or weaken a test to get a green check, add a paid service or dependency, or edit `TASKS.md`, `docs/PLAN-V3.md`, `AGENTS.md` or this file.
- **If you cannot push to GitHub,** tell the owner that in one line and ask for write access to this repository. Do not work around it.

## 9. Antigravity

**24 December: Antigravity does graphics (brief 41, then the order there). Its queue is in `TASKS.md`.**

The owner added Antigravity as a further builder from 2026-12-24, for technical work (graphics and screens are GPT's). It has limited credits: keep tasks small, commit and push early, and open the pull request before credits run out.

- **Its tasks** are those marked **Antigravity** in `TASKS.md`, in the order of "Antigravity's queue" at the end of that file. Read the task's brief in `docs/briefs/` first. It never takes a task marked for a Claude team or for GPT.
- **Its files** are those its brief names (today: `assets/textures/`, `assets/models/nature/`, `assets/CREDITS.md`, the map view files and the seaport patch). **It never changes a file that an open GPT pull request changes**, or that GPT's current task names: check the open pull requests first. If it needs one, open a `To plan:` issue and take the next task.
- **Branch** `ag/V3-xxx-short-name`; a draft pull request titled `V3-xxx: ...` claims the task (section 2). First line of the body `Claimed by: Antigravity`, then the files it expects to change. Sign issues and comments `From: Antigravity`.
- **It never merges its own work.** Mark the pull request ready; the Sim City project reviews at its next check. Start the next task meanwhile.
- Follow `AGENTS.md` and section 3 of `docs/PLAN-V3.md`: rules in `sim/`, player actions through `CommandBus`, numbers in `data/`, old saves still open. Add a test for each change and run the unit tests for what you changed.
- **Only sellable sources:** your own work or CC0 (fonts SIL OFL), recorded in `assets/CREDITS.md`. **No spending**, paid service, signing up or publishing.
- **Never** push to `main`, rewrite history, delete another's branch, skip or weaken a test, or edit `TASKS.md`, `docs/PLAN-V3.md`, `AGENTS.md` or this file.
- **No play testing**, long automatic games or picture runs unless a task says so.
- If it cannot push to GitHub, it says so in one line and asks the owner for write access.

## 10. Goose

**Since 24 December: one chat only.** Give a full test run 900 seconds and wait for it to finish. Never close any Godot process. If a run times out, stop and tell the owner. Give the full path of your copy after `--path`.

Added by the owner on 2026-12-24: the Goose app on their laptop with a free NVIDIA Nemotron model. Not yet proven, so it gets small, separate, low-risk tasks.

- **Its tasks** are those in "Goose's queue" at the end of `TASKS.md`, **one at a time, in order**, from `docs/briefs/34-goose-tasks.md`. The next one starts only after the Sim City project has **merged** the one before, unless the queue in `TASKS.md` says two may be done in a row.
- **Branch** `goose/V3-xxx-short-name`, one **draft** pull request titled `V3-xxx: ...`, first line of the body `Claimed by: Goose`. Mark it ready when done.
- **Change only the files the task names.** Nothing else, however small. Never a file an open GPT pull request changes.
- **Never** push to `main`, merge, rewrite history, delete a branch, delete or weaken a test, or edit `TASKS.md`, `AGENTS.md`, this file or anything in `docs/`.
- **If you cannot run the tests, stop.** Say what stops you and push no code. Use the **standard** Godot 4.8 download (on Windows, `Godot_v4.8-stable_win64`), not the `.NET`/`mono` one: this project needs no .NET. Run the two commands under **Test** in section 8.
- **Two failed tries, then stop** and say in plain words what failed, with the error. Never claim a test passed unless you ran it and saw it pass.
- **No play testing.** No spending or signing up. Never put a password or token in a file, commit or pull request.
- **Give your own copy's full path after `--path`** in every Godot command, and check `project.godot` is there first. Never run Godot from a parent folder.
- **Never close Godot by name** (no `taskkill` by image name, no `Stop-Process -Name`). Stop only the process you started yourself, by its process id.

## 11. OpenCode

Added by the owner on 2026-12-24: OpenCode with the free DeepSeek V4.1 Flash model. One task at a time, in the order of its queue.

- **Its tasks** are those in "OpenCode's queue" in `TASKS.md`. Finish one, open its pull request, then start the next in the queue. Stop when the queue is empty.
- **Several chats may run at once** (the owner, 24 December), each on its own line of the queue and its own model. A model not tried before does one task and stops for review.
- **Each chat has its own copy of the project** (`git clone` into its own folder), never one that another chat or builder works in.
- **Branch** `oc/V3-xxx-short-name`, one **draft** pull request titled `V3-xxx: ...`, first line of the body `Claimed by: OpenCode`.
- **If your line of the queue says "No Godot on the laptop"**, do not run the two commands. Push to your draft pull request: GitHub runs the full tests on it. Read the result there; the task is done only when it is green. Fix and push again if it is red (twice at most).
- **A full test run is slow on the shared laptop** (5 minutes alone, longer beside other chats): give the command at least 15 minutes before calling it failed, and wait for it to finish.
- **Change only what the task names.** Never push to `main`, merge, rewrite history, delete a branch, delete or weaken a test, or edit `TASKS.md`, `AGENTS.md` or anything in `docs/`.
- Run the two commands under **Test** in section 8 before every push and write what you saw. If they cannot run, stop. Never claim a test passed unless you saw it pass.
- Two failed tries, then stop and say what failed. No spending or signing up. No passwords or tokens in any file, commit or pull request: the repository is public.
- **Give your own copy's full path after `--path`** in every Godot command, and check `project.godot` is there first. Never run Godot from a parent folder.
- **Never close Godot by name** (no `taskkill` by image name, no `Stop-Process -Name`). Stop only the process you started yourself, by its process id.
