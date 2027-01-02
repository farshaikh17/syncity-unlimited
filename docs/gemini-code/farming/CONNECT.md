JOB CROP SEASONS AND FARM INCOME CONNECT (Worker 5 — NOT RUN)

Status: NOT RUN — statically verified against branch claude/final (commit 7fb292a); not executed in Godot.

Drive Folder: Syncity queue / Results 2 / GAME_CODE / JOB CROP SEASONS AND FARM INCOME

# 1. Files Delivered and Project Paths
- crop_seasons.gd -> res://sim/crop_seasons.gd (replaces existing CropSeasons in place)
- living_farms.gd -> res://sim/living_farms.gd (replaces existing LivingFarms in place)
- crop_seasons.json -> res://data/crop_seasons.json (new data file with year grades, crop values, monthly spoilage rates, and silo storage settings)
- test_crop_seasons_income.gd -> res://tests/test_crop_seasons_income.gd (auto-discovered by res://tests/test_runner.gd)

# 2. Exact Lines in Existing Files That Call the New Code
- res://sim/sim_world.gd (near other state properties, e.g. below var deposits):
- Add property: var farm_storage: Dictionary = LivingFarms.default_storage_state()
- res://sim/budget.gd line 181 (existing monthly farm income line):
- Existing line: last_farm_income = LivingFarms.monthly_income(world)
- Replace or extend directly after line 181 with:

var harvest_report: Dictionary = LivingFarms.settle_harvest(world, world.farm_storage)

last_farm_income += int(harvest_report.get("sale_income", 0))


- Note: LivingFarms.monthly_income(world) keeps its exact existing behavior so tests/test_living_farms.gd continues to pass unchanged; settle_harvest() adds real good/bad year scaling, silo storage, monthly spoilage, and seasonal crop sales on top.
- res://sim/specialisations.gd line 103 (optional):
- Existing line: var harvest_dict: Dictionary = LivingFarms.monthly_harvest(world)
- Optional upgrade: pass true (LivingFarms.monthly_harvest(world, true)) so farming specialisation milestones also reflect good and bad harvest years.
- UI hooks (res://ui/building_info_panel.gd around line 232 and res://ui/world_panel.gd):
- Call LivingFarms.current_year_quality(world) to show the current year's harvest grade ("Bumper year", "Good year", "Normal year", "Poor year", "Bad year") and reason.
- Expose LivingFarms.set_storage_sell_mode(world.farm_storage, mode) ("sell_all", "keep_reserve", "hold_for_high_price", "store_only") and LivingFarms.sell_stored_now(world, world.farm_storage, crop, units) for manual off-season sales.

# 3. What Is Saved With the City
- SimWorld.farm_storage (automatically serialized by SaveLoad._dump_object because it is a script variable on SimWorld and not in RUNTIME_SKIP):
- stored: {"wheat": int, "vegetables": int, "orchards": int, "rice": int}
- sell_mode: String ("sell_all", "keep_reserve", "hold_for_high_price", or "store_only")
- last_year_quality: Dictionary (year, climate, grade, label, multiplier, water_ratio, reason)
- last_harvest, last_spoiled, last_sold: per-crop monthly counts
- last_sale_income: int
- last_overflow: int
- ResourceSystem.stock["farmland"] (already saved in sim/resources.gd line 631): receives harvested totals so regional trade deals and markets can trade the city's harvest.

# 4. How Old Saved Cities Keep Loading
- In res://sim/save_load.gd inside load_from_dict() (after _restore_object), call:
world.farm_storage = LivingFarms.restore_storage_state(world.farm_storage)
- Old saves that do not contain farm_storage keep the default LivingFarms.default_storage_state() (sell_mode = "keep_reserve", all silo stocks 0).
- Partial or invalid farm_storage dictionaries are sanitized safely by LivingFarms.restore_storage_state() with negative counts clamped to 0 and unknown sell modes reset to "keep_reserve".
- All existing tests (test_crop_seasons.gd, test_crop_seasons_live.gd, test_living_farms.gd, test_farm_types.gd) remain 100% compatible.
