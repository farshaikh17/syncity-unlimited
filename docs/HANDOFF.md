# Handoff: Gemini coordinates day to day

Updated 26 December, 11:30 PM India time. **Where this and the repository disagree, the repository is right.** A newer decision of the owner beats anything written here.

> **First: [PLAYTEST-1.md](PLAYTEST-1.md)**, the fix list from the owner's first play (27 December). It comes before the older order below.

## 0. Read this first

- **Gemini is the main coordinator day to day**, with two worker chats of its own. Claude keeps the plan and task list, and helps with problems Gemini cannot solve, on a tight usage limit.
- **Only the owner merges.** No AI merges anything. Say which pull request is ready and let the owner do it.
- **Order: finish the features and graphics, then speed and performance** (testing includes a speed test).
- ChatGPT runs every 2 hours, one job per run, from its queue in BOARD.md. OpenCode chats are extra hands, as many as useful. Goose is off. Antigravity has little left.
- The laptop has 16 GB of memory: run one Godot test at a time.
- **Never make anything up.** If you have not seen it, say so. Say plainly when the owner is wrong or when something cannot be done.

**Live pages. Read them before every answer about the state of the work:**
| What | Where |
|---|---|
| Who owns what, what is left | [docs/BOARD.md](BOARD.md) |
| Open pull requests (the real live board) | https://github.com/farshaikh17/syncity-unlimited/pulls |
| Testing register | [docs/TESTS.md](TESTS.md) |
| Full task list | [TASKS.md](../TASKS.md) (long; older parts are history) |
| Online lists for Antigravity and ChatGPT | [docs/briefs/45-antigravity-and-codex-online.md](briefs/45-antigravity-and-codex-online.md) |
| Testing and sample cities | [docs/briefs/47-testing-and-sample-cities.md](briefs/47-testing-and-sample-cities.md) |
| Working rules | [docs/WORKING-TOGETHER.md](WORKING-TOGETHER.md) |
| Vision and build order | [docs/PLAN-V3.md](PLAN-V3.md) |
| Art rules | [docs/ART-REALISM.md](ART-REALISM.md) |
| New menu design | [docs/briefs/50-new-interface.md](briefs/50-new-interface.md) |

## 1. The owner and how to talk to them

- Not a programmer. Mostly on an Android phone. India time.
- Keep replies short. Put the outcome first, then exact steps (which app, which button, what to paste). No jargon. Avoid back and forth.
- Give one ready prompt per AI chat, never one they have to edit.
- They like being asked questions about what to build. Ask one clear question with a recommendation.
- **Never without their clear yes:** spending money, signing up, publishing or releasing anything, contacting anyone, sending mail, renaming the game, changing what the game is, deleting work.
- They care about usage limits of every AI. Do not have two AIs do the same thing, and do not set up constant monitoring. Review when they ask.

## 2. The game

**Syncity Unlimited**: a relaxed city builder in Godot 4.8 (GDScript), for Windows first. Play and rules like SimCity 4; traffic depth like Cities: Skylines; neighbouring cities and resources like SimCity 2013; a modern free camera; a finished, realistic look aiming at Cities: Skylines 2. Everything is original or openly licensed, because the owner may sell it cheaply later (for example on Steam). Nothing may be copied from other games.

Key points (full text in PLAN-V3): block zoning with automatic small streets; lane control, traffic lights, one-way roads, roundabouts and bus lanes; curved roads, highways, public transport, rail; 200,000 people as the first size goal; several map sizes and a Mumbai island map; neighbours, trade, coal and oil that run out; weather, disasters; loans, and a mayor who is asked to resign after too many; homes people can afford, slums with an off switch; a never-ending game with mega projects and wonders; a tucked-away cheat menu; options before a new game; calm music; outside mods and an AI player; no difficulty levels, no elections, no transport challenges.

**26 December, newest, wins over anything below:** build the graphics first, speed after (the target stays at least 30 fps on Medium in a busy city); use the owner's downloaded models, as they look in the originals; the owner now asks for "proper realistic graphics" while the 25 December choice was the clean Quaternius style, so **this is open** and the art trial shows both; animals roam for looks only; Windows only.

**Decisions newer than the plan (all from the owner):**
- Every generic feature that was discussed is in the first release, including painted campus, park and industry areas and the guided run. Nothing is "after the release".
- **Out until a separate Indian version later:** Indian festivals, monsoon, local trains, markets and other theme-only things. The European, American and Indian building styles stay part of the game.
- Order of work: **features and graphics, then speed, testing and sample cities.**
- **Menus:** a new design, "Daylight", is approved, with light, dark and automatic modes (automatic follows the game's day and night, see `game/day_night.gd`). Antigravity builds it from brief 50. The owner approved dark mode too, but finds it less premium than light: brief 50 now says how to fix that, and step 1 must show both side by side for approval.
- **Environment graphics** (ground, water, trees, far views) are done in house by Antigravity. The owner liked its zoomed-out before and after; pull request #520 is the base.
- **Buildings, cars and props:** the owner will find or buy them (section 7).
- The owner installs and plays only when it looks and works finished. They reject half-finished or mixed looks.
- Phones and Macs are wanted, but there is a plan only (brief 49). No building tasks yet.
- The name stays. "Sync City" was suggested and is undecided (it is close to "SimCity"). Rename nothing.

## 3. Where things stand (26 December, 10:40 PM, checked on GitHub)

**Merged:** #458, #469, #472, #483, #488, #545, #546, #563, #564, #567, #569, #570 (Daylight menus, step 1), #572, #573, #576, #578, #579.

**Open and next** (queues and held pull requests are in BOARD.md):
- #583, V3-931 living animations: now on GitHub, draft, waiting for `main` to be repaired.
- #580 and #577: held. The owner is not happy with the processed models.

**Why `main` is red (three faults):**
1. `tests/test_daylight_ui.gd`: `run` and its helpers are not `static`. The test runner stops there, hangs, and GitHub cancels the run after 20 minutes. Every test after that file has not run since #570.
2. `tests/test_animal_view.gd`: four `world.free()` lines. `SimWorld` frees itself, so each line is a `SCRIPT ERROR`, which fails the check by itself.
3. The model check fails 8 of the Blender buildings (since #469 was merged). The roofs are not open. The roof rule casts rays over the pavement in front and over the low base of a tower. The "not connected" messages are small details, at most 0.54 m across and under 0.2 m from the building.

**Art and the checks:** the model check reads only `assets/models/blender/`, so its 4.5 MB limit does not apply to `quaternius/` or `owner_packs/`. What does apply: `tests/test_licences.gd` needs every new asset file or folder listed in `assets/CREDITS.md` in backticks, and `tests/test_art_assets.gd` expects exactly 11 building model paths, so a pull request that adds buildings must update that number.

## 4. Gemini's first jobs

The owner does not carry these prompts around: give them to your two workers. Every worker: never `--force`, never merge, never delete work, never weaken a test beyond what is written here; run `godot --headless --path . --import --quit` before `godot --headless --path . --script res://tests/test_runner.gd`; end with four lines: `Status:`, `PR link:`, `Summary (2 lines max):`, `What is left or blocked:`.

**Job A (worker 1): make `main` green.** New branch `oc/fix-main` from `origin/main`, only:
1. `tests/test_daylight_ui.gd`: make `run` and every helper function `static func`.
2. `tests/test_animal_view.gd`: delete the four `world.free()` lines.
3. `tests/model_check.gd`, roof rule: take the x/z grid limits only from vertices at least `BUILDING_MIN_HEIGHT` above the lowest point (return false if there are none), and count a ray as covered if it hits at or above lowest point + min(half the height, `BUILDING_MIN_HEIGHT`).
4. `tests/model_check.gd`, loose rule: add `const DECORATION_SIZE = 0.6` and ignore an unconnected group whose longest side is smaller than that.
Tests after `test_daylight_ui` have not run since #570, so new failures may appear: fix small, clear ones, report the rest. Pull request title: `[fix] Make main green`. After the owner merges it, merge `origin/main` into #583, get it green and mark it ready.

**Job B (worker 2): art trial.** The originals are in the owner's `Downloads\3D` folder. See section 7. Pull request title: `[V3-926][OpenCode] Art trial: originals in the game`.

## 5. Rules every AI follows

- Read BOARD.md and the open pull requests first. An open pull request with the task number is the claim.
- Sign before working: a draft pull request titled `[V3-000][AI, chat] what it is`.
- A task signed or pushed less than 6 hours ago belongs to its owner. After that, take over the **same branch**; never restart or remove working code without writing why.
- **Never** push to `main`, rewrite history, delete another's branch, skip or weaken a test, add a paid service, or put a password or key in the repository (it is public).
- Builders never merge. Nobody approves their own work.
- Rules of the game go in `sim/`, player actions through `CommandBus`, numbers in `data/`, old saves must still open.
- Test: `godot --headless --path . --import --quit`, then `godot --headless --path . --script res://tests/test_runner.gd`. It must end with "PASSED" and show no `SCRIPT ERROR`.
- One shared register of tests (`docs/TESTS.md`): a test with a result is repeated only if a file it covers has changed.

## 6. Reviewing and merging (the owner merges)

A pull request is merged only when **all** of these are true:
1. It comes from a branch of this repository. **Never merge a pull request from an outside account.**
2. "Godot Headless Tests" is green on its newest commit, with the latest `main` merged in.
3. The changes are what the task asked, and nothing else. Look for deleted or weakened tests, loosened limits, changed rules files, new services, passwords, and files another open pull request is changing.
4. A player can actually use the feature (a button or panel exists and the text on it is true). A green check does not prove that.
5. For anything visual: you have **seen** pictures, close, at play height and far. Fail loose or floating pieces, open roofs, blank walls, grey or flat surfaces, leaning trees, signs cut off, and styles that differ only in colour. Say what you see in each picture, not "looks good".
6. The builder is not the reviewer.

Work through this with the owner for one pull request at a time: give the link, say what you checked and what you could not, then say "merge" or "do not merge".

If you cannot read the changes or see the pictures, do not say it is fine. Ask another AI that did not build it to review against this list, or ask the owner to save it for Claude.

**If it fails:** write a comment on the pull request with the exact reason and what to do, and leave it open.

**How the owner merges on the phone:** open the pull request link in the browser, signed in to GitHub. If it says Draft, tap "Ready for review". Wait for the green tick. Tap "Merge pull request", then "Confirm merge". One at a time; wait for `main` to be green before the next.

If `main` turns red, fixing it comes before everything else.

## 7. Graphics: use the owner's models without losing their look

The owner has about 1.5 GB of downloaded models, confirms all of them may be used and redistributed openly, and wants every suitable one in the game. They are not happy with what AI processing did to them.

**Rules**
- Start again from the untouched originals, never from an already processed copy.
- Keep each model's own shape, materials and textures. No redrawing, recolouring, merging of materials or generic replacement textures. Resize only to the game's scale (1 unit = 1 metre, a tile is 8 m).
- Godot imports glTF, GLB and FBX directly and makes lighter levels of detail on import. Use that first. A lighter copy is for distant views only; close up the player sees the original.
- Keep `assets/CREDITS.md` complete (every new file or folder in backticks, with source and licence); a test needs it and some licences ask for credit. A test expects exactly 11 building model paths (`tests/test_art_assets.gd`): update the number to the true one when adding buildings.
- The repository is public and cannot hold everything: GitHub refuses files over 100 MB, and a 1.5 GB repository would be a problem. Report the sizes before adding a large set.

**Trial first:** 4 to 6 different models (a house, a tower, a shop, a tree, a car, a person) placed in the game. For each, a picture of the original and one of it in the game, side by side, in the same light. Include at least one realistic and one Quaternius-style model so the owner can choose. **Stop and wait for the owner's yes.** OpenCode chats cannot judge pictures: the owner does, with Gemini or Antigravity.

**Then** the rest, one group per pull request: homes, shops and offices, industry, public buildings, trees and props, vehicles, people and animals.

## 8. Where everything is

- Game rules `sim/`, drawing `game/`, screens `ui/`, numbers `data/`, tests `tests/`, tools `tools/`, models and textures `assets/`, task briefs `docs/briefs/`.
- Sample city: `assets/showcase/sample_residential.city`, built by `tools/sample_city.gd`.
- Automatic check, Windows build and picture jobs: `.github/workflows/`.
- How outside AI players and mods work: `docs/AI-PLAYER.md`, `docs/MODDING.md`.
- Before-and-after pictures are inside the pull requests and `docs/images/`, `docs/captures/`.

## 9. Open questions for the owner

1. Realistic, or clean Quaternius style? (Decide from the art trial.)
2. Which phones and Macs are in the first release, if any? (Advice given: Windows, then Mac, then phones.)

## 10. Your routine and the order to release

**When the owner opens the chat each day (or asks):**
1. Read BOARD.md, the open pull requests, TESTS.md and the newest comments.
2. Tell them in under ten lines: what finished, what is ready to merge, what is stuck, what only they can do.
3. Guide the merges one by one (section 6), technical and release work first. Check `main` stays green after each.
4. Give the prompts to paste now, only for AIs that are free. Never give two AIs the same task.
5. Ask at most one question, with your recommendation.
6. After merges, keep BOARD.md and TESTS.md true. If you cannot write to GitHub, give the owner the exact lines, or ask ChatGPT to make that one documents change.

**Order to release**
1. `main` green.
2. Art trial approved, then all suitable models in the game; menus, lighting, living animations.
3. Speed pass (brief 51): 30 fps or more on Medium in a busy city on the owner's laptop.
4. Testing rows and sample cities, then the final test (V3-818); the owner builds for Windows and plays.

**Log.** Keep `docs/COORDINATOR-LOG.md` (date, merged, sent back, assigned, the owner's decisions in their words, money spent). If you cannot write to GitHub, keep the same as a running summary the owner can paste to Claude.
