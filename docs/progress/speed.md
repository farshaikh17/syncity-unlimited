# Speed progress (thread "Make Syncity run smoothly")
- Done: Godot 4.8 imported here; tools/draw_budget.gd now waits for detailed models to load (settled counts); docs/SPEED.md has settled and unsettled numbers; tests/test_speed_guard.gd (PR 882 merged).
- Finding: settled 33k city on Medium: draw calls 1,075 at 180 m and 1,083 at 340 m (limit 1,000); triangles at most 577k. Draw calls are the problem, not triangles.
- Not started: merge the draws of detailed building models (game/owner_building_layer.gd, off limits until the freeze repair is in claude/final); job 3 game rules (from 2:30 PM IST); job 4 loading/memory; job 6 result screen; Low/High settled numbers.
- Next exact step: fix `parts` in tools/draw_budget.gd to settle, run it at 180 m on Medium to split the 1,075 draws by part; then reduce the biggest part.
- Running tools here: import takes about 1.5 hours first time on 4 cores; one settled 6-zoom run takes about 40 minutes at DRAW_W=640.
- Job 3 (2 Jan, afternoon): month-end day cut from about 133 to about 100 ms by moving waterfront count, achievement/season checks and tax sum to light days (branch claude/speed-month-end, PR open, NOT merged because the 90 ms whole-day test still fails). Next: land-value days 17-19, harvest settle, first-month road_wear 110 ms.
- tools/slow_days.gd lists the slowest day slices and the average ms per day of the month.
