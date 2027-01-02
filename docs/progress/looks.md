# Looks repair (2 January, thread "Fix Syncity's repeated and blocky buildings")

Test here: Godot 4.8 at ~/.local/bin/godot; first `--import` about 75 minutes (texture sed of CI first); new `class_name` files need another `--import --quit` (15 s).
Run: `godot --headless --path . --script res://tools/run_tests_wait.gd -- test_a.gd test_b.gd`.

## Job 3: spacing (branch claude/looks-spacing)
- Rules once in `ui/wheel_style.gd`: `CIRCLE_CLEAR` (12 percent), `EDGE_PAD` (6 px), `circle_room`, `circle_stack`, `size_to_fit`. Written in `docs/UI-PREMIUM.md`, "Spacing".
- Wheel middle laid out by `circle_stack` (long names on two lines, smaller, optional lines dropped); slice names shrink instead of being cut.
- `ui/ui_spacing_audit.gd` + `tests/test_ui_spacing.gd`: wheel (every group, tab, slice) and notices at 1366x768 and 1920x1080.
- Not yet in the test: screens of the "Restyle the remaining screens" thread (City Hall, settings, graphs, new city...): add each to `tests/test_ui_spacing.gd` when restyled.

## Job 1: plain blocks (done, PR 877)
- Cause: homes, shops and factories far copies were one flat average colour (grey and lilac boxes), and because detail models load one file at a time most buildings stayed in that far form for a long time.
- Fix: far copies now have wall colour, window rows and a separate roof colour taken from the building's own model. Near and mid models are unchanged.

## Job 2: repeated buildings (done, PR 875)
- Same model within 4 plots: Eldermark 33.4% to 0.3%, sample_medium 25.3% to 0.0%, LookCity 16.9% to 0.0%, grown_ironworks 18.1% to 0.0%. The model is saved with each building.

## Job 4: player's own graphics (done, PR for claude/looks-graphics)
- Settings, Display now holds `ui/graphics_page.gd`: levels Low, Medium, High, Very high, Custom and 15 items, each with one sentence and a speed cost (`sim/graphics_items.gd`).
- The values the levels hold (GameSettings.apply_preset) are untouched; only the new items (frame limit, vsync, textures, weather, people and cars) have their own defaults, equal to how the game behaved before.
- Custom values are saved in settings.json ("graphics_custom"); old files load as before. "Put back what it was" returns to the state when the page opened.
- Not included: a separate Water item (the game has no water quality switch; Reflections covers water shine).
- Next: add the Graphics page to tests/test_ui_spacing.gd at both sizes.
