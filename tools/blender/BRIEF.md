# Brief for GPT and Antigravity: buildings from Blender scripts

The owner decided on 2026-12-24: buildings are made with Blender scripts from now on.
Stop extending the hand-coded building in `tools/showcase_building.gd`.
GPT and Antigravity build; Claude reviews and merges. Read `README.md` here first.

Work from the branch `claude/project-thread-91b2xh` (it sits on GPT's `gpt/V3-721-first-street`).
Look rules: `docs/ART-REALISM.md`. One task = one branch and one pull request, with a
picture taken in the game beside the one before it.

In this order:
1. Use these apartments in the normal game for medium and high density homes: close mesh
   near the camera, `_mid` mesh farther out, a plain shape far away. Stay inside the draw
   budget in ART-REALISM (700,000 triangles on Medium; a close mesh is up to 98,000).
   Decide how the `.glb` files reach the game (they are not committed now: about 50 MB).
2. Make the close mesh lighter and give windows some depth and variety.
3. More generators on the same pattern: houses, then shops, offices, industry.
4. Trees and cars the same way, one done well before many.

Owner: GPT and Antigravity must not both take the same item. Claim it with a draft pull request first.
