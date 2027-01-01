# Syncity rulebook: every AI reads this first

**Continue where you stopped (every AI):** a run can be cut off at any moment. Keep a short progress file on your own branch (`docs/progress/<branch name>.md`): the current job, what is finished and pushed, what is half done and in which files, and the exact next step. Start every run by reading it and your last commits, and finish the half-done job before a new one. Do not redo or recheck what is already pushed. Work in small pieces and push each with the progress file in the same commit. One job at a time.


**Read `docs/NEXT-VERSION.md` first. Where this list differs from it, that page wins.**

**Testing:** read `docs/TESTED.md` before you test. Do not repeat a check that passed unless something it depends on has changed. Test the "Never tried" list next, only your own lines, and add a line to the page afterwards. GitHub's automatic tests still run on every change.

A copy is in Google Drive, folder "Syncity queue", document "SYNCITY RULEBOOK", for AIs that read Drive. The two must stay the same. Only the coordinator (Claude) changes them. Last change: 31 December.

## Rules
1. **Safar, 31 December 21:13 IST: work no longer waits for Safar to look at pictures.** All models made so far are approved, except those Safar rejected (REJECT lines in docs/APPROVED-MODELS.md). Still save a picture of anything new that can be seen, with a line starting 👀 LOOK AT THIS and one short sentence on what it shows. ChatGPT saves its pictures on the branch `gpt/for-safar`, folder `docs/for-safar/`, one line each in `LOOK.md`. If Safar later says something looks wrong, fix it.
2. No waiting for a sample to be approved. Claude is in charge of judging that the project is being completed.
3. One owner per job. Do not take another AI's job.
4. Never merge a pull request unless your own list says so. Never force-push, never weaken or delete a test, never remove a feature, keep old saved cities loading.
5. Never make things up. Say what you did not test or did not see.

## Who owns what
| Who | Owns | Job list |
|---|---|---|
| ChatGPT (one chat, Style B, every 1.5 hours) | menus, screens, unlock removal, testing and fixing, land | docs/CHATGPT-LIST-2.md |
| Antigravity online | when its limit resets: the approved designs the game leaves out, Gemini's model repairs into the game, living city jobs 16 to 24 and the older jobs, from claude/final, branches ag2/ (the old ag/ branches are not its own). Speed and pedestrian streets are NOT its jobs | docs/ANTIGRAVITY-LIST-A.md |
| OpenCode | nothing: stopped; its finished work moved to Sakshi's Claude | none |
| Gemini, four scheduled chats (no new buildings; repairs, lighter files, icons, checks) | every look: models, textures, icons; Worker 4 repairs faulty model files; also the model checker (start from tools/check_models.gd: every model has near, mid and far files, sits on the ground, faces the road, has textures and a sensible size; write a report) | Drive "SYNCITY QUEUE 11" and "SYNCITY LIST" documents |
| Sakshi's Claude | one big task from the board (31 December): finish combining into claude/final, speed, pedestrian streets, tests and the Windows game | the prompt on the board |
| Claude, pull request 731 | region map and main menu | its thread |

## Look and quality
- What is approved and rejected: docs/APPROVED-MODELS.md on the `gemini/verdicts` branch (the newest copy; `main` is updated from it). Follow the approved work; do not invent a new style.
- The style guide (textures, colours, detail, sizes) is docs/STYLE-GUIDE.md on `main`; its reference pictures are in Drive, Results/STYLE_GUIDE. Read it before any visual work.
- Use the game's own trees (assets/models/owner/trees). Never make simple new ones.
- A preview must show exactly what is in the model file. Models must look the same in the game.
- The map is a generic land of coast and river. Mumbai is not the default.
- Screenshots for Safar: full size, 1920x1080 or larger, sharp.
