# Syncity rulebook: every AI reads this first

A copy is in Google Drive, folder "Syncity queue", document "SYNCITY RULEBOOK", for AIs that read Drive. The two must stay the same. Only the coordinator (Claude) changes them. Last change: 31 December.

## Rules
1. Safar, the owner, makes every visual judgment. No AI approves how something looks. Safar will not go looking for things: write a line starting 👀 LOOK AT THIS, put the picture in the chat (or a direct link), and say in one short sentence what to look at and decide. **ChatGPT only:** Safar never opens the ChatGPT chat. Its pictures go on the branch `gpt/for-safar`, folder `docs/for-safar/`, with one line each in `docs/for-safar/LOOK.md`; the answer comes back in its list.
2. Sample first. Before a batch of models, textures, icons or screens, show ONE sample and wait for Safar's yes. Meanwhile work on a second kind of job. Never stop.
3. One owner per job. Do not take another AI's job.
4. Never merge a pull request unless your own list says so. Never force-push, never weaken or delete a test, never remove a feature, keep old saved cities loading.
5. Never make things up. Say what you did not test or did not see.

## Who owns what
| Who | Owns | Job list |
|---|---|---|
| ChatGPT (one chat, Style B, every 1.5 hours) | menus, screens, unlock removal, testing and fixing, land | docs/CHATGPT-LIST-2.md |
| Antigravity online | when its limit resets: the approved designs the game leaves out, then Gemini's model repairs into the game, speed, living city jobs 15 to 24 and the older jobs, from claude/final, branches ag2/ (the old ag/ branches are not its own) | docs/ANTIGRAVITY-LIST-A.md |
| OpenCode | nothing: stopped; its finished work moved to Sakshi's Claude | none |
| Gemini, three building chats and one repair chat (Worker 4) | every look: models, textures, icons; Worker 4 repairs faulty model files; also the model checker (start from tools/check_models.gd: every model has near, mid and far files, sits on the ground, faces the road, has textures and a sensible size; write a report) | Drive "SYNCITY QUEUE 11" and "SYNCITY LIST" documents |
| Sakshi's Claude | only finishing the combined version in claude/final (every ag/ branch, the finished OpenCode work, the model importer), its tests and the Windows build | docs/SAKSHI-LIST.md |
| Claude, pull request 731 | region map and main menu | its thread |

## Look and quality
- What is approved and rejected: docs/APPROVED-MODELS.md on the `gemini/verdicts` branch (the newest copy; `main` is updated from it). Follow the approved work; do not invent a new style.
- The style guide (textures, colours, detail, sizes) is docs/STYLE-GUIDE.md on `main`; its reference pictures are in Drive, Results/STYLE_GUIDE. Read it before any visual work.
- Use the game's own trees (assets/models/owner/trees). Never make simple new ones.
- A preview must show exactly what is in the model file. Models must look the same in the game.
- The map is a generic land of coast and river. Mumbai is not the default.
- Screenshots for Safar: full size, 1920x1080 or larger, sharp.
