# Screens in the wheel look (2 January)

Done and merged into claude/final (PR 881, claude/screens-skin):
- Shared skin in `ui/ui_theme.gd`: wheel colours (dark and light), Barlow fonts, leaf-corner panels with no outline, quiet buttons, capital titles in Barlow Condensed for 20 to 26 px headings without digits. The blurred "frosted" backing is no longer drawn (the setting is gone from Settings).
- `WheelStyle.title_band` / `WheelStyle.band_header` / `WheelStyle.in_band` in `ui/wheel_style.gd`: the accent title band with a close button (or back arrow) tinted to match.
- Title band on: City Hall (Money, Services, Policies, Neighbours/Trade, Homes and land, Projects and goals), Graphs, Advisers, Guide, Demand, Cheats, World, Settings, New city, Save and load, Help, Controls and the other menu pages that use `MainMenu._head`.
- Map views list and legend take the new panel look from `UiTheme.dock_box`.
- Tests pinned to the old look now pin the wheel values: `test_premium_theme.gd`, `test_access_settings.gd`.
- Pictures: `tools/shot_screens.gd` (one run, many screens). Checked at 1366 (dark and light) and 1920 (light).

Not done / next steps:
- Region map panels (`ui/region_screen.gd`, `ui/region_world.gd`) only got the shared skin, no title band; check them at 1366.
- Transit, traffic, lane, vehicle and person panels only got the shared skin.
- Map views bar has no title band (it is a list, not a window).
- Policies cards (light mode) keep a soft shadow under each card.
- Hard-coded old colours remain in a few places: `UiTheme.AMBER` (notices, region map, toolbar lock), `WARN` orange.

## Spacing scan (tools/spacing_scan.gd), after the City Hall left margin fix
Clean (0 to 1 problems): City Hall Money, Neighbours (trade), Land, Homes, Projects, Goals, Areas; main menu, New city, Help; Load 1.
Still open, next step = fix these pages one at a time and add each to tests/test_ui_spacing.gd:
- City Hall Policies (about 65), Sights (about 500, one row style repeated), Specialities (14 to 21), Departments (14 at 1366), Loans (12 at 1366), Events (10 at 1366)
- Graphs (35 to 42), top bar (16), Settings pages (6)
tests/test_ui_spacing.gd has not been extended yet.

## Update (after switch/tick box fix)
- Switches and tick boxes keep 8 px side and 6 px top/bottom room (`UiTheme._roomy_empty`): City Hall Policies 65 -> 6 problems, Settings 6 -> 4.
- `tests/test_ui_spacing.gd` now opens City Hall Money, Neighbours, Land, Homes, Projects, Goals and Areas at both sizes.
- The rest of the flagged lines on Departments, Loans, Specialities, Events are rows scrolled below the visible part (false alarms of the scan); Sights (about 500) and Graphs (35 to 42), top bar (16) and Settings (4) are still to do. `tools/spacing_one.gd -- <tab>` lists one City Hall page.
- Not started: title band on map views, region panels, transit/traffic/lane/vehicle/person panels; Graphics page not in the spacing test.

## Last round
- Done: title bands on transit, traffic, lane, vehicle and person panels; Settings content has room at the edges; title band is now the class WheelBand (frees its listener when closed); spacing test covers Settings Interface/Audio/Controls/Gameplay and New city.
- Not done: region map title band (screen belongs to the region-map thread and has no close); rows of Settings Display and Graphics pages below the fold are not in the spacing test; old top bar is hidden (replaced by the wheel line), so left as is.
- Not photographed: the five new bands (tests only).
