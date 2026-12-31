# Sakshi's Claude list: combine, speed, then how the city looks and moves

Read this file from `main` at the start of every run. Runs are every 2 hours. Take big bites: finish as many jobs as you can in each run and test them. Owner: Safar.

## Current order (31 December)
1. **Combine all finished work into `claude/final`.** Every `ag/` branch is yours alone, with its conflicts and its failing tests; no other AI will fix them. Also merge `gpt/style-b` (pull request 618, the one ChatGPT chat) now and again whenever it has new commits: ChatGPT is waiting for that merge. `gpt/land-maps` gets no more work. Bring the new approval lines in `docs/APPROVED-MODELS.md` from `gemini/verdicts` into `claude/final`, keeping the lines of both sides, so the automatic importer connects those models. Merge pull request 731 (region map) only after Safar approves its pictures. In `tools/model_import/import_models.py`, remove the unlock copied onto imported buildings: there is no unlocking.
2. **Speed** (below).
3. **The older jobs still open** (below).

## Rules
- Technical work only: Gemini designs all looks. ChatGPT owns menus and screens (`docs/CHATGPT-LIST-2.md`); approved models are connected automatically. Do not take those jobs.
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
