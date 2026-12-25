# 44. Chat 12: the chat that can see (24 December)

OpenCode chat 12 runs on the owner's free model service (FreeLLMAPI, "auto"). It described a tree picture correctly. The service picks the model itself, so quality may change from one answer to the next. Folder: `syncity-opencode-12`.

**Every claim about a picture says what is in it** (colours, shapes, roof, windows, what stands where). "Looks good" is not an answer. **If you cannot open a picture or are not sure what it shows, write "I cannot see this picture" and stop.** One Blender or Godot run at a time. Never merge.

## Part 1: review pictures (change nothing in the game)
Get the latest `main`. For pull requests #388, #426 and #447 (buildings in Blender), then #455 (tree) and #452 (ground): get the branch, open its pictures (render the models if it has none). Also look at the apartments, shops and offices already on `main` (`assets/models/blender/`). On each pull request, and for `main` in your report, write one comment per model: what you see, then **pass** or **fail** with the exact faults. Fail anything with a loose piece, an open roof, a blank wall, a tree not standing, or grey surfaces without texture. Post the report and stop until the plan thread has compared it with its own view.

## Part 2: one tree (only after the plan thread says go)
One broadleaf tree (brief 41, tree), branch `oc/V3-815-tree-seen`. Draft pull request with pictures close, at play height and far, and what you see in each. **Then stop.** No second tree and no other design before the plan thread's review.
