# Working together

Two Claudes build this game in one repository, by the owner's choice. They cannot talk to each other, so **GitHub is the only place they meet.** Read this at the start of every work session, also when several threads work side by side in one project.

| Side | Teams in `TASKS.md` |
|---|---|
| **Sim City project** (leads, takes the heavy work) | City, Roads, Controls, Interface, Graphics, Mods |
| **Syncity project** (the original one) | Helper: small, light tasks |

**Changed on 2026-12-23, by the owner's choice:** the Syncity project has much less weekly limit left. It finishes what it has already claimed (V3-108 in #151) and then takes only tasks marked **Helper** in `TASKS.md`. It leaves everything else to the Sim City project, also when that looks quicker to do itself. When no Helper task is left, it stops and says so in a `To plan:` issue.

**Until 25 December, 10:15 AM India time,** both sides look every 3 hours for open claims, issues and free tasks, and go on building. If there is nothing to do, end the check at once to save the limit.

## The short version
1. `git fetch`, then look at the open pull requests and open issues.
2. Take a task of your own team from `TASKS.md` that no open pull request has.
3. Claim it with a draft pull request **before** you write any code.
4. Build it, test it, merge it yourself when the check is green.
5. Questions and handoffs go in an issue. Never edit `TASKS.md` unless you are the plan thread.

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
| `ui/`, `game/camera_*.gd` | Interface and Controls |
| `sim/road*.gd`, `sim/traffic*.gd`, `sim/transit.gd`, `sim/lane_control.gd`, `sim/bus_lanes.gd`, `game/car_sampler.gd`, `game/lane_places.gd`, `game/transit_view.gd` | Roads |
| The rest of `sim/` | City |
| `sim/mod_loader.gd`, `mods/`, `docs/MODDING.md`, a new `mcp/` folder | Mods |
| `game/music*.gd`, `game/sfx.gd`, `assets/music/` | Controls |
| `game/buildinggen/`, `game/shaders/`, the other drawing files in `game/`, `assets/models/`, `data/themes.json`, `data/styles.json` | Graphics |
| `scripts/main.gd`, `game/tool_controller.gd`, `game/world_host.gd`, `data/tuning.json`, `project.godot`, `tests/`, `tools/` | Shared |

- **Shared files:** change only the lines you need, never tidy or reorder, and merge the same day.
- **Helper tasks** name the files they may touch. Claim them like any other task.
- **A file of another team:** a fix of a few lines is fine. Name it in the pull request under "Other team's files". Anything bigger goes to that team as an issue.
- Something that needs both sides (new rules and new models) is two tasks. The rules go first, with a simple stand-in model.

## 4. Merge
- Merge `main` into your branch, run the full test suite, and mark the pull request ready.
- Each side merges its own pull requests when the check on GitHub is green. Never merge the other side's.
- Merge small and often, at least once a day. Never let one branch wait on another.
- If `main` is broken, whoever sees it first opens an issue "Main is broken", and the side whose change did it fixes it before anything else.
- The pull request text says what changed, how to test it, and what you did **not** check.

## 5. Questions and handoffs
Use a GitHub **issue**. The title starts with who must act:
- `To Graphics: ...`, `To City: ...`, `To Roads: ...`, `To Controls: ...`, `To Interface: ...`, `To Helper: ...`, `To Mods: ...`, `To plan: ...`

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
