# Speed progress (thread "Make Syncity run smoothly")
- Done: Godot 4.8 imported here; measured union harbor (33k people) Low and Medium (docs/SPEED.md); tests/test_speed_guard.gd.
- In progress: High measured next; the triangle overshoot at 95 to 340 m (mid_tri_budget in data/owner_buildings.json) is the first thing to try.
- Not started: job 3 (game rules; waits for 2:30 PM IST or the other Claude's fix), job 4 (loading, memory), job 6 result screen.
- Next exact step: branch claude/speed-lod-budget: lower lod.mid_tri_budget, rerun draw_budget on union harbor at quality 1, compare.
- Do not touch game/owner_building_layer.gd until the freeze fix is in claude/final.
