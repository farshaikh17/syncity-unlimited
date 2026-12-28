# ChatGPT: jobs that come first

**Safar, 28 December (late): technical work only.** Gemini designs every look (models, textures, screens, icons). Do not design visuals yourself; build the technical parts and wire in designs and models Safar has approved (`docs/APPROVED-MODELS.md`, `docs/mockups-approved/`). When your jobs run out, wire approved models into the game.

**Safar, 28 December: basics first.** European streets and every other regional or extra theme are low priority. Do them only after all basic jobs are done.

Read this file from `main` at the start of every scheduled run. These jobs come before the rest of your 16-job list. They are yours until finished. Claude updates this file when the owner, Safar, changes them.

Updated: 28 December 2026.

## 1. Bridges and transport (pull request 623, branch `claude/job3-transport`)
Merge the latest `main` without rewriting history. It clashes in `sim/road_builder.gd`: keep main's shape, line and level lines, add `var via = payload.get("via")` and `var offsets = RoadShapes.true_offsets(...)` only when the level is ground, and pass `"line": offsets` to `_build`. Then:

1. Bridges like in SimCity 4: the player chooses a type when drawing, with small pictures and prices, and can change any built bridge later. Same for street, road, avenue, highway and railway, matching the width. Old saved cities still load.
2. Types: stone, beam, truss, arch, suspension, cable, and also trestle (timber), drawbridge, lift, cantilever, viaduct, causeway. A new type only needs to be one more entry in a list.
3. Models arrive in `assets/models/owner/bridges` as `bridge_TYPE_PIECE_near.glb` (`_mid`, `_far`). PIECE is span, pier, end or tower. A span is 8 m long on Z and 8 m wide, origin at the middle of the road surface, narrowed for small roads. The game draws the road surface itself. Until a model is there, use a clear simple shape.
4. The road on a bridge has a proper deck with lane markings. It is straight and smooth over water.
5. Tunnel mouths clearly read as tunnels: solid arch, dark opening, side walls.
6. Tram stops easy to see from normal height: platform, bright shelter, sign.
7. The public transport panel must not cover the transport menu, and its hint must match the tools there. New icons wait.
8. Redraw raised stations after changes, and show stop information without hovering only.

## 2. Night street lamps
Safar likes the new night. Each lamp is still one dot on the road. Make each throw a soft, wide pool of light that fades outwards, overlaps the next, and lights the footpath and nearby walls, without slowing Medium quality.

## 3. Parks menu
Add Tennis Court, Basketball Court and Baseball Field next to Sports Field, with simple shapes for now. Blender models will be in `assets/models/owner/parks`.

## Rules
- You may merge your own pull request when its checks are green **and it changes nothing anyone can see and adds no 3D model**. Anything with pictures or models waits for Safar's yes.
- Never force-push, never weaken a test, never delete a feature. If you couldn't see something move or be clicked, write "not seen".
- Pictures: Safar, the owner, makes every visual judgment. No AI approves how something looks. Safar will not go looking for things. Whenever something needs a visual check, write a line that starts "👀 LOOK AT THIS", put the picture right in the chat, and say in one short sentence what to look at and what to decide. If the picture can't be shown, give a direct link to it, marked just as clearly.
