# 11. Screens (V3-138, V3-139, V3-149, V3-157)

Follow `../LOOK.md` (thin dark glass, slim, our own icons; amber `#F2B950` only for "locked" or "look here"). Style lives in `ui/ui_theme.gd` (`UiTheme.icon_button`); the main screen (#232) is the model to match.

## Every file to bring up to it (`ui/`)
`main_menu`, `region_screen`, `theme_panel`, `world_panel`, `budget_panel`, `graph_panel`, `traffic_panel`, `transit_panel`, `building_info_panel`, `person_panel`, `advisor_panel`, `guide_panel`, `demand_panel`, `info_view_bar`, `city_map`, `road_options`, `rail_options`, `zone_options`, `lane_panel`, `plan_bar`, `undo_bar`, `notices`, `news_ticker`, `resign_panel`, `speed_test_panel`, `mods_page`, `ai_page`, `music_page`, `sights_page`, `speciality_page`, `extension_list`, `cheat_panel`, `vehicle_panel`.

## Rules
- Check 1280x720, 1366x768, 1920x1080 and 2560x1440: nothing cut, overlapping or squeezed. Text at least 13 px at 1366 wide; contrast 4.5:1.
- Every control has hover, pressed, disabled, keyboard focus and a tooltip. Esc closes the top window.
- **V3-185** (after V3-184 is on main): the "change this road" panel. A beginner must see at once what can be changed: pictures of lanes with their turn arrows, footpath, median, flyover and what goes below; a preview before paying; plain words, no more than one level of menus.
- **V3-139:** loading screen with our own art and tips; 150 to 250 ms fades; soft sounds (our own or CC0).
- **V3-149:** milestone card: title, what unlocked with pictures, a short flourish, dismiss by key or click, never blocks building.
- **V3-157:** city events, following a resident, photo mode (clean frame, hide all panels).
- Change no behaviour. Words stay plain. Put before and after pictures in the pull request (`ui_build`, `ui_data`, and add cameras for the windows).
