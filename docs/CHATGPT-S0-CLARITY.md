# S0: model clarity investigation (28 December 2026)

Status: **in progress**, not visually approved. Owner: Safar. Queue: CHATGPT-LIST-3.md.
Base main: f409792c2a8a83a7a85c42d9918d9570f490331c.
Studio source inspected at Claude branch commit 81b4245fd5a2a1a2292c731cdc002f11b01b9a0b.
The studio is not in main at this base. No merge or change to Claude's branch was made.

## Findings (source inspection, not a visual verdict)
- Medium renders the 3D scene at 0.67 scale; Low at 0.60. The automatic governor
  can reduce it further. At 1280x720, Medium's pre-upscale scene is about 858x482.
  This is a candidate for lost sign and surface texture detail, not a demonstrated root cause.
- GraphicsApplier enables FXAA when MSAA is disabled. Compare independently from the scale.
- DayNightController deliberately applies distance-adjusted fog; isolate it rather than
  disabling it globally. Tone and lighting remain separate hypotheses.
- OwnerBuildingBake preserves only the two largest qualifying textured surfaces and mutes
  the rest. That may affect some owner buildings, but the studio landmark uses a different
  mesh path. Do not assume a general material-bake change fixes the studio.
- The studio near GLB has 19 materials; none declares an emissive factor or emissive
  texture. Whether this explains the night window issue depends on the runtime lighting
  path. Test at night before editing the asset or shader.

## Repeatable comparisons
The new probe is diagnostic only: it changes no gameplay defaults. It uses one fixed
city, plot, camera distance and time for each group. Compare baseline, fog off, native
scale, FXAA off and FSR (same base render scale) separately. It writes PNGs and JSON
containing actual settings, draw calls and triangles. These counts do **not** measure
GPU frame time; test on representative hardware before proposing a performance-sensitive fix.

From this branch, for smoke testing:
```sh
godot --headless --path . --import --quit
godot --headless --path . --check-only --script res://tools/model_clarity_probe.gd
godot --headless --path . --script res://tools/model_clarity_probe.gd -- /tmp/clarity college 1 --validate-only
```

On a graphical Forward+ machine, use the studio worktree (once it contains this probe;
copy only the diagnostic script into a temporary worktree if the branches are still separate):
```sh
godot --path . --script res://tools/model_clarity_probe.gd -- captures/clarity tv_studio 1
```

The probe rejects a dummy headless renderer instead of emitting unusable pictures.
The visual workstation here has no usable Forward+ display/Vulkan driver.
Do not mark S0 complete until a genuine before/after comparison, night sign and windows,
other buildings, and performance checks are available. Send actual PNGs to Safar
with the required LOOK AT THIS line. Signs, movement and interaction: not seen.
