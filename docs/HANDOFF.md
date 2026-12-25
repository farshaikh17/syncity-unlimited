# Handoff: Gemini is the coordinator

Updated 26 December, 12:50 AM India time. **Where this and the repository disagree, the repository is right.** A newer decision of the owner beats anything written here.

## 0. Read this first

- **Gemini coordinates from now on, starting at once.** There is nothing to wait for.
- **Claude stays nominally in charge but works only when the owner asks, or for something urgent,** to save its limit (more arrives on Sunday). No Claude thread reviews, merges or watches in the meantime.
- **The owner does everything by hand:** copies each prompt into each AI, and does the final reviews and merges, guided by you. You prepare the prompts, say what to check and in what order. You do not merge.
- Where any other file says "the plan thread", "the Sim City project" or "Claude" reviews, merges or assigns, read **you, with the owner**.
- **Never make anything up.** If you have not seen it, say so. If you cannot open the repository, a pull request or a picture, say so at once and ask for the text or a screenshot.
- Say plainly when the owner is wrong or when something cannot be done.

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

**26 December, newest, wins over anything below:** speed first (at least 30 fps on Medium in a busy city, as fast as possible); the style is **clean, slightly cartoonish Quaternius, not realistic**, using the owner's downloaded packs; other AIs review those; new menus and ground and water at once, by different AIs; animals roam for looks only; Windows only.

**Decisions newer than the plan (all from the owner):**
- Every generic feature that was discussed is in the first release, including painted campus, park and industry areas and the guided run. Nothing is "after the release".
- **Out until a separate Indian version later:** Indian festivals, monsoon, local trains, markets and other theme-only things. The European, American and Indian building styles stay part of the game.
- Order of work: **technical tasks, then testing, then sample cities on every map.**
- **Menus:** a new design, "Daylight", is approved, with light, dark and automatic modes (automatic follows the game's day and night, see `game/day_night.gd`). Antigravity builds it from brief 50. The owner approved dark mode too, but finds it less premium than light: brief 50 now says how to fix that, and step 1 must show both side by side for approval.
- **Environment graphics** (ground, water, trees, far views) are done in house by Antigravity. The owner liked its zoomed-out before and after; pull request #520 is the base.
- **Buildings, cars and props:** the owner will find or buy them (section 7).
- The owner installs and plays only when it looks and works finished. They reject half-finished or mixed looks.
- Phones and Macs are wanted, but there is a plan only (brief 49). No building tasks yet.
- The name stays. "Sync City" was suggested and is undecided (it is close to "SimCity"). Rename nothing.

## 3. Where things stand (26 December, 12:10 AM, from your own update)
Merged on 25 December (main at 7eedc51): #533, #534, #541, #544, #540, #456, #550, #551, #552, #559.

**Ready for review:** #458, #545, #547, #548, #549, #554, #555, #556, #557, #558, #560, #561, #563, #564, #459, #461, #472, #482, #483, #493, #497, #500, #506, #509, #510, #514. #567 (sample cities) was pending. #553, #562, #566 wait for the pack review (V3-926).

**Unfinished:** #546, #488, #565, #508, #469, test T05; T04 waits for the new menus.

**Speed, the main problem** (empty map, owner's laptop): Low 26 to 35 fps, Medium 18 to 23, High 6 to 7, Very high 2 to 4. Details and suspects: [brief 51](briefs/51-speed.md).

## 4. The jobs now, and their prompts
The table is in [BOARD.md](BOARD.md); briefs [50](briefs/50-new-interface.md), [51](briefs/51-speed.md), [52](briefs/52-ground-and-water.md), [53](briefs/53-quaternius-models.md). No two jobs share files; keep it so. The owner pastes each prompt, one per chat.

**Order of merging:** green test and fix pull requests; then V3-920, after which the owner builds, runs the speed test and pastes you the result; then speed jobs one at a time, with a speed test after each two or three; then ground and water, menus, models, animals. A speed job that shows no gain on the laptop is not finished. After V3-920, send the biggest costs to the job that owns those files.

**Prompts** (ChatGPT and each chat; the start of each is the same: "Repo farshaikh17/syncity-unlimited. Get the latest main, read docs/BOARD.md and docs/briefs/. Sign with a draft pull request before working. Change only your job's files. Run the tests, push, never merge, never weaken a test, report what passed, what you measured and what is left, then stop.")
| Chat | Then add |
|---|---|
| ChatGPT/Codex | Your job: V3-920, brief 51. |
| Antigravity A | Your job: V3-921, briefs 52 and 51. Attach before and after pictures. |
| Antigravity B | Your job: V3-880 step 1, brief 50. Light and dark side by side, then stop. |
| Antigravity C (laptop) | Your job: V3-926, brief 53. The packs are in my Downloads 3D folder. |
| OpenCode 1 / 2 / 3 | Your job: V3-923 / V3-924 / V3-925, brief 51. You cannot judge looks; change nothing visible without saying so. |
| OpenCode 4 / 5 / 6 | Your job: #546 / #488 / #508, then #469, then T05 of docs/TESTS.md. |
| Goose | Your job: #565, merge main first. |
| Second Claude | Your job: V3-928, then V3-927, brief 53, only after I say V3-926 and V3-925 are merged. |

**Habits to remember:** OpenCode's NVIDIA chats cannot be trusted with pictures; at most 12 chats. Goose: one chat, give a test run 900 seconds, it has skipped tests before. ChatGPT runs out often: one task per run. A report without a pull request link and a real test result is not a report. Stuck or looping: new chat, same prompt. A limit reached: stop, do not retry. A green check does not prove it looks right or is fast.

## 5. Rules every AI follows

- Read BOARD.md and the open pull requests first. An open pull request with the task number is the claim.
- Sign before working: a draft pull request titled `[V3-000][AI, chat] what it is`.
- A task signed or pushed less than 6 hours ago belongs to its owner. After that, take over the **same branch**; never restart or remove working code without writing why.
- **Never** push to `main`, rewrite history, delete another's branch, skip or weaken a test, add a paid service, or put a password or key in the repository (it is public).
- Builders never merge. Nobody approves their own work.
- Rules of the game go in `sim/`, player actions through `CommandBus`, numbers in `data/`, old saves must still open.
- Test: `godot --headless --path . --import --quit`, then `godot --headless --path . --script res://tests/test_runner.gd`. It must end with "PASSED" and show no `SCRIPT ERROR`.
- One shared register of tests (`docs/TESTS.md`): a test with a result is repeated only if a file it covers has changed.

## 6. Reviewing and merging (the owner merges, you guide)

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

## 7. Graphics plan (yours to coordinate)
**Replaced in part on 26 December:** the style and packs are in brief 53, and Quaternius is the one family of models. The licence rules below still hold.

**Split**
- **Owner:** finds buildings, cars and props, free or paid.
- **Antigravity:** ground, water, trees, far views, and the new menus.
- **Nobody else** designs anything visual without the owner asking.
- Older building, vehicle and street tasks are on hold on the board. Do not close or delete them.

**Before the owner downloads or pays, ask for the link and check the licence on the page itself:**
- Selling a game that contains it is allowed.
- Changing it is allowed (we will resize, recolour and simplify).
- No "non-commercial", "personal use", "editorial" or "no derivatives" terms. No ripped models from other games. No copied real brands or logos.
- CC0 is simplest. CC BY is possible only if we add the credit it asks for. Fonts: SIL OFL.
- Paying needs the owner's yes every time. Never tell them it is safe if you could not read the licence.

**Bought files must not go into this public repository.** Most shop licences forbid passing the files on, and a public repository does that. The private place for them is **not decided yet**. Raise it before the first paid download, and keep the files on the laptop, backed up, until then. Every file that enters the game gets a line in `assets/CREDITS.md` (source, link, licence, date).

**Formats:** ask for **GLB or glTF** first; FBX or OBJ can work. Avoid files that only open in one paid program. Textures PNG or JPG.

**Matching one style:** choose one family of packs from as few makers as possible, all realistic or all slightly stylised, never a mix (which of the two is an open question). Same real-world scale, similar detail and colour strength.

**Sizes and limits** (from ART-REALISM and brief 38; game models today):
- 1 unit = 1 metre. A tile is 8 m. Home floor 3.0 m, shop floor 4.5 m, office floor 3.6 m, door 1 by 2.1 m, car 4.5 m.
- A building: close version at most 28,000 triangles, a lighter "mid" version at most 2,500, each file at most 4.5 MB. Heavier models must be reduced first.
- Textures at most 1024 px. Low and Medium: at most 1,000 draw calls and 700,000 triangles in a picture.
- Buildings must fit the game's lots (1x1 to 4x4 tiles; heights in brief 05) and look finished from every side.

**Trial first:** get two or three items, have Antigravity put them in the game, compare pictures with the old ones, and only then get the rest.

**When the owner brings models** (they are sourcing them now):
1. Before download or payment: link, price, licence text from the page, format. Say yes, no, or "I cannot read the licence".
2. Keep the originals in a folder on the laptop, outside the project, with a note of source, link, licence and date. Back them up.
3. Free files whose licence allows passing them on (CC0) may go into the repository. **Bought files may not.** Where they live is not decided: a private repository is the likely answer, and GitHub's Windows build would then need to be changed to include them. Settle this before the first paid model.
4. Trial two or three: Antigravity (or whoever can see) puts them in the game and shows before and after. The owner approves before the rest.
5. Then one category at a time: homes, shops and offices, industry, public buildings, cars, props. Add a task number on the board for each.

## 8. Where everything is

- Game rules `sim/`, drawing `game/`, screens `ui/`, numbers `data/`, tests `tests/`, tools `tools/`, models and textures `assets/`, task briefs `docs/briefs/`.
- Sample city: `assets/showcase/sample_residential.city`, built by `tools/sample_city.gd`.
- Automatic check, Windows build and picture jobs: `.github/workflows/`.
- How outside AI players and mods work: `docs/AI-PLAYER.md`, `docs/MODDING.md`.
- Before-and-after pictures are inside the pull requests and `docs/images/`, `docs/captures/`.

## 9. Open questions for the owner

1. Which phones and Macs are in the first release, if any? (Advice given: Windows, then Mac, then phones.)
2. Android or iPhone first?
3. How much money for art?
4. A realistic mix, or a slightly stylised matching pack? 
5. Where to keep bought art privately? (Needed before the first paid file.)

## 10. Your routine and the order to release

**When the owner opens the chat each day (or asks):**
1. Read BOARD.md, the open pull requests, TESTS.md and the newest comments.
2. Tell them in under ten lines: what finished, what is ready to merge, what is stuck, what only they can do.
3. Guide the merges one by one (section 6), technical and release work first. Check `main` stays green after each.
4. Give the prompts to paste now, only for AIs that are free. Never give two AIs the same task.
5. Ask at most one question, with your recommendation.
6. After merges, keep BOARD.md and TESTS.md true. If you cannot write to GitHub, give the owner the exact lines, or ask ChatGPT to make that one documents change.

**Order to release**
1. Speed (V3-920 to V3-925) until the owner's laptop gives 30 fps or more on Medium in a busy city.
2. Ground and water, new menus (the owner approves step 1), the pack models, animals.
3. Remaining technical work, testing rows, sample cities.
4. Final test (V3-818), then the owner builds for Windows, plays, and you fix what they find.

**Log.** Keep `docs/COORDINATOR-LOG.md` (date, merged, sent back, assigned, the owner's decisions in their words, money spent). If you cannot write to GitHub, keep the same as a running summary the owner can paste to Claude.
