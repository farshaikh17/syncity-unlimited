# 01. Floating panels (V3-165): a fault, fix first

- **What is seen:** dark flat panels with one pale side hang in the air beside streets near mid-rise buildings, at close zoom. Picture: `../reviews/pictures-2026-12-23/6-floating-panels.jpg`.
- **What is known:** they vanish when building meshes are hidden. Models nearby: `walkup_2_2_10_1_2` and `office_1930s_2_2_13_2_3` (key: style, tiles wide, tiles deep, floors, tier, variant; built by `BuildingGenerator.get_or_build`).
- **Where to look:** the walk-up and 1930s office builders (`_gen_walkup`, `_gen_office_1930s` in `game/buildinggen/building_generator.gd`), `building_shapes.gd`, `ThemeKit.balcony` and the theme files. Likely causes to test, not yet confirmed: a balcony, awning or sign placed at the wrong depth or height; a part made for a wider footprint than the lot; missing side faces.
- **Do:** build those two models alone in a tool scene, list every part whose box lies outside the footprint or touches nothing, fix, and add a test that every part touches the body and stays within the footprint plus at most 1.2 m.
- **Also:** balconies now read as plain dark boxes. Give them a slab (0.15 m), a thin railing or glass with a hand rail, a door behind, and a little clutter.
- **Screenshots:** `street`, `downtown`, plus a new close camera on a mid-rise street.
