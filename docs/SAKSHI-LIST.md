# Sakshi's Claude list: combine, speed, then how the city looks and moves

Read this file from `main` at the start of every run. Runs are every 2 hours. Take big bites: finish as many jobs as you can in each run and test them. Owner: Safar.

## Current order (31 December)
**Read this file again from `main` after every merge: it changes.**

1. **Finish the full test run** of `claude/final` and fix what fails.
2. **The automatic importer.** New approvals still do not reach the game: pull request 744 has 0 new models, because `tools/model_import/approved_ids.txt` is never rebuilt. About 440 of the 782 designs on `drive/models` are not in `claude/final`. Do all of this:
   - rebuild `approved_ids.txt` inside the workflow "Auto-connect new models" on every run (`tools/model_import/build_approved.py`), reading `docs/APPROVED-MODELS.md` from the `gemini/verdicts` branch so new approvals are never missed;
   - in `tools/model_import/import_models.py`, remove the unlock copied onto imported buildings (there is no unlocking);
   - run the workflow and check that the pull request really adds the models.
3. **Merge `gpt/style-b`** (pull request 618, the one ChatGPT chat) into `claude/final`. It has 27 conflicts. ChatGPT is waiting for this. Merge it again whenever it has new commits.
4. **Region map, pull request 731.** Safar has approved it, with one change: highways and railways must tunnel through mountains or go round them, never over. Merge it once that tunnel fix is ready. The fix is not yours.
5. **The rest of the finished work.**
   - Every remaining `ag/` branch is yours alone, with its conflicts and its failing tests. Antigravity's new branches are named `ag2/`; those are its own until their pull requests are ready.
   - Pull requests 687 and 639 (undo a whole bulldoze, coal mine message) and 686 and 628 (see-through building preview). Each pair overlaps. Check them first, finish what is missing (628 is marked unfinished), and bring in one version of each. Leave `oc/connect-models`, `oc/approved-buildings-b` and `oc/save-load-30dec` alone.
   - Bring the approval lines in `docs/APPROVED-MODELS.md` from `gemini/verdicts` into `claude/final`, keeping the lines of both sides.
6. **Full tests, then `claude/playtest` and the Windows build.**
7. **One 7x7 nuclear plant** (Safar agreed the size). The built-in plant is 7x7. The imported nuclear stations in `data/imported/utilities.json` are 4x3 and 5x5, cheaper and weaker, and on the same menu. Make their models looks for the one 7x7 plant, not separate smaller plants. Check the airport, the seaport and the other imported power and water buildings the same way.
8. **Speed** (below), then **the older jobs still open** (below).

## Rules
- Technical work only: Gemini designs all looks. ChatGPT owns menus and screens (`docs/CHATGPT-LIST-2.md`); do not take those jobs. The model importer is yours (job 2).
- Never merge into `main`, never force-push, never weaken or delete a test, keep old saved cities loading. Outside combining, one branch and draft pull request per job, started from `claude/final`.
- Check first: if the game already does it, test it, note that, and go on.
- Never end a run with nothing to do: when every job is done, test your own finished jobs again in a rendered game, fix what fails, and write what you checked.
- PICTURES: Safar makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide.

## Speed (after combining)
Do this once the finished branches are combined into `claude/final`. It is yours alone; ChatGPT does not do it.
Branch `gpt/speed`, from `origin/claude/final`, with its own draft pull request. Read `docs/TECHNICAL-FINISH.md` there first and do not redo the speed work already done on 30 December.
- Target: 30 frames a second with a large city on an Intel UHD laptop at 1920x1080.
- A one-click speed report in the game that Safar can run and send back. It shows the frame rate and what is slow: ground, water, sky, trees, buildings, cars and interface separately, on three sample cities.
- Do not lower how close-up views look. If anything looks different, show before and after with 👀 LOOK AT THIS.
- Known lead: about 2,000 draw calls at 37,000 people (budget 1,000), from 123 different models in one city.
- If you cannot measure the real frame rate, say so, and ask Safar to run the report.
This includes job 14 of `docs/ANTIGRAVITY-LIST-B.md`.

## Older jobs still open (after speed)
The first version of the older jobs is built and in `claude/final`; the looks wait for Safar, so redo one only when Safar asks. The numbers are the old job numbers.
1. Models must look in the game like their preview pictures on the LOWEST graphics setting. Safar saw the first fix (pull request 656) and wants much more. Check what else loses detail (textured surfaces, texture compression, mesh distance swaps, lighting and tone). Show before, after and preview.
12. Junctions without lights: cars still drive through each other there. Fix it and add a test.
14. Shadows and daylight: nothing was changed. Render the pictures (`tools/day_shots.gd`) and ask Safar.

When these are done, take items from the "Hidden or half-built" part of `docs/HIDDEN-AND-LATER.md`, following its claim rule.
