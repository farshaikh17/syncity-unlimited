# Looks repair (2 January, thread "Fix Syncity's repeated and blocky buildings")

Test here: Godot 4.8 at ~/.local/bin/godot; first `--import` about 75 minutes (texture sed of CI first); new `class_name` files need another `--import --quit` (15 s).
Run: `godot --headless --path . --script res://tools/run_tests_wait.gd -- test_a.gd test_b.gd`.

## Job 3: spacing (branch claude/looks-spacing)
- Rules once in `ui/wheel_style.gd`: `CIRCLE_CLEAR` (12 percent), `EDGE_PAD` (6 px), `circle_room`, `circle_stack`, `size_to_fit`. Written in `docs/UI-PREMIUM.md`, "Spacing".
- Wheel middle laid out by `circle_stack` (long names on two lines, smaller, optional lines dropped); slice names shrink instead of being cut.
- `ui/ui_spacing_audit.gd` + `tests/test_ui_spacing.gd`: wheel (every group, tab, slice) and notices at 1366x768 and 1920x1080.
- Not yet in the test: screens of the "Restyle the remaining screens" thread (City Hall, settings, graphs, new city...): add each to `tests/test_ui_spacing.gd` when restyled.
