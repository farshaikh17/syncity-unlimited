# 38: Buildings made with Blender scripts

**24 December, later: GPT does no graphics. Where this brief says GPT, read Antigravity.**

The owner chose this on 24 December, after seeing a trial: buildings are made with Blender scripts from now on. **Stop hand-building them in GDScript.** GPT and OpenCode build; Claude only reviews.

## Start from the trial
The trial is not in `main` yet, so branch from `origin/claude/project-thread-91b2xh` (it holds the trial and GPT's street work). Read `tools/blender/README.md` and `tools/blender/make_apartment.py` first.

Blender is free: `pip install bpy` (Python 3.13), or install Blender from blender.org and run `blender --background --python <script> -- <out folder>`.

This brief replaces `tools/blender/BRIEF.md` on the trial branch.

## V3-810 in detail
- Use the apartments for medium and high density homes: close mesh near the camera, `_mid` farther out, a plain shape far away.
- The close mesh is heavy (up to 98,000 triangles): make it lighter, and give the windows depth and variety.
- The `.glb` files are about 50 MB today. Lighten them before committing; if they stay over 10 MB, say so in the pull request and propose how builds get them.
- Trees and cars the same way come later, one done well before many. Not yet.

## Who makes what (no file is shared)

| Task | Who | What | Files |
|---|---|---|---|
| V3-810 | GPT | The normal game uses the Blender apartments, swapping close and `_mid` versions by distance | the loader and shader in `game/` and `tools/blender/blender_building.*` |
| V3-811 | OpenCode (chat 2) | Homes: houses and walk-ups, in the European, American and Indian styles | new `tools/blender/make_home_*.py` only |
| V3-819 | GPT | The game uses the shops, offices, homes, industry and public buildings | the loader and shader in `game/` |
| V3-812 | OpenCode | Shops and offices | `tools/blender/make_commercial.py` |
| V3-813 | OpenCode | Industry | `tools/blender/make_industry.py` |
| V3-814 | OpenCode | Public buildings and services | `tools/blender/make_civic.py` |

Only GPT changes the loader and shaders. Until V3-810 is done, OpenCode shows its buildings with its own line-up script (copy of `tools/blender/lineup.gd`), and says in the pull request what the loader must do for them.

## Limits for each building (24 December)
- Close mesh: at most 28,000 triangles. `_mid`: at most 2,500. Each file: at most 4.5 MB.
- No gaps: no slit or hole you can see through, at doors, corners or where two parts meet.
- Signs read in full and nothing stands in front of the words.

## Hard rule: only an AI that can see designs models
**It is not proven that the model behind OpenCode chats 3 to 11 can see pictures**, so they design nothing visual (no models, textures or shaders). Their one exception is a repair that a measurement can prove (brief 42); the plan thread then looks at the result. Builders that can see (Antigravity, and OpenCode chat 12, brief 44) open every picture before pushing and write what they see in it.

## Do not open a pull request if
Render each building from the front-left, the back and above and check. If any line below is true, fix it first.
- Any piece is loose, floating or sticking out where nothing holds it.
- Any wall is blank: no windows or doors.
- A roof is open, missing, in pieces or does not sit on the walls.
- Something stands in empty space or passes through another part (a chimney without a roof under it).
- A sign covers a window or a door frame.
- The three styles differ only in colour.

## Rules
- One kind of building per pull request, with pictures: close, play height and far.
- Compare each with real photographs before showing it, and write what is still wrong. The owner rejects anything that looks like AI slop (`docs/ART-REALISM.md`).
- Own designs only. Textures and models: our own or CC0.
- Players and builds must not need Blender: finished `.glb` files (each with a `_mid` version) go in the game, listed in `assets/CREDITS.md`.
- Keep Low and Medium within 1,000 draw calls and 700,000 triangles a picture. Say the numbers.

## Running Godot on a shared laptop (Goose and OpenCode)

- **Give your own copy's full path after `--path`** in every Godot command, and check `project.godot` is there first. Never run Godot from a parent folder.
- **Never close Godot by name** (no `taskkill` by image name, no `Stop-Process -Name`). Stop only the process you started yourself, by its process id.
