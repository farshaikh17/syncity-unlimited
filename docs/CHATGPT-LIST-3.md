# ChatGPT list 3: disasters, city start, farms (branch gpt/disasters-world)

**Safar, 28 December: basics first.** European streets and every other regional or extra theme are low priority. Do them only after all basic jobs are done.

Read this file from `main` at the start of every run. Do one or two jobs per run, in order, on one branch and one draft pull request. Mark nothing done that you have not tested. Claude adds jobs at the bottom; the owner is Safar.

## Rules
- Merge `main` into your branch each run without rewriting history. Never force-push, never weaken or delete a test, never remove a feature, keep old saved cities loading.
- Do not merge your pull request: anything visible waits for Safar. Keep edits to shared files small, other chats work beside you.
- If you could not see something move or be clicked, write "not seen".
- Pictures: Safar, the owner, makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line that starts "👀 LOOK AT THIS", put the picture right in the chat, and say in one short sentence what to look at and what to decide. If the picture cannot be shown, give a direct link to it, marked just as clearly.
- End each run with 4 short lines: Status, PR link, What changed, What is left.

## Jobs
S0. TOP PRIORITY: models look hazy, flat and blurry in the game compared with their own render. Test with the TV and film studio on branch `claude/project-thread-mr2nqw` (`tools/shot_landmark.gd`). Find the cause (haze and fog, light and shadows, tone, texture import and mipmaps, anti-aliasing, render scale), fix it for all models without slowing the game, and show Safar before and after pictures. The studio's dark night windows and hard-to-read sign are part of this.
S2. Sample cities: ready-to-play finished cities that load from the New City screen, one small, one medium, one large, built by the game's own rules.
S3. Music: there are 10 tracks in `assets/music`, but Safar heard no soundtrack when playing. Find why, fix it, and check the volume setting.
S4. From `docs/PLAYTEST-2.md`, technical faults 1 to 6, 23, 31 and 32 are yours. The speed item there waits. Do S0, S2, S3 and S4 before the disasters; speed waits.
1. Volcano. Read `sim/disasters.gd` first. Every disaster needs a warning, a chosen place and strength, effects, damage, service response, recovery, an off switch and tests. No robots or monsters.
2. Lightning storm.
3. Hurricane.
4. Tsunami.
5. Blizzard.
6. Drought.
7. Landslide.
8. Sinkhole.
9. City start repair (pull request 626, branch `gemini/city-start`, now yours): a new city left alone for 24 months keeps its money; the starting highway looks like a highway and, with the railway, avoids lakes and beaches; the guide does not count the starting road; fix `tests/test_border_isolation.gd` line 68.
10. Kinds of farm: wheat, vegetable, rice paddy, orchard, vineyard, dairy, chosen when placing and changeable later. Models come in `assets/models/owner/farms` as `farm_TYPE_PIECE_near.glb`.
11. Make the model textures lighter: turn on compression for model textures, measure graphics memory before and after, show three views.
12. Forest fire, flood and earthquake: improve the ones that exist.
Last, when Safar asks: speed. An empty new map runs at about 19 frames a second on Safar's laptop (Intel UHD graphics). Find what changed since the faster versions, fix it, and give numbers before and after. Say what you could not measure.
