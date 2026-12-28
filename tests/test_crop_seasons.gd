extends RefCounted

static func run(assert_fn: Callable) -> void:
	var st_jan: Dictionary = CropSeasons.get_state("wheat", 0, "mild")
	assert_fn.call(str(st_jan["stage"]) == "bare" and bool(st_jan["used_fallback"]) == false, "valid wheat mild Jan is bare with no fallback")
	assert_fn.call(str(CropSeasons.get_state("wheat", 2, "mild")["stage"]) == "sown", "wheat mild Mar is sown")
	assert_fn.call(str(CropSeasons.get_state("wheat", 6, "mild")["stage"]) == "ripe", "wheat mild Jul is ripe")
	assert_fn.call(str(CropSeasons.get_state("wheat", 7, "mild")["stage"]) == "harvested", "wheat mild Aug is harvested")
	var fb: Dictionary = CropSeasons.get_state("corn", 7, "arctic")
	assert_fn.call(bool(fb["used_fallback"]) == true and str(fb["crop"]) == "wheat" and str(fb["climate"]) == "mild", "invalid inputs set used_fallback=true")

	var aug: Dictionary = CropSeasons.get_state("wheat", 7, "mild")
	assert_fn.call(is_equal_approx(float(aug["harvest_amount"]), 100.0) and bool(aug["tractors_out"]) == true, "wheat mild Aug harvests 100 with tractors")
	assert_fn.call(bool(CropSeasons.get_state("wheat", 2, "mild")["tractors_out"]) == true, "tractors out during sowing")
	assert_fn.call(bool(CropSeasons.get_state("wheat", 4, "mild")["tractors_out"]) == false, "no tractors while growing")
	assert_fn.call(CropSeasons.harvest_for_tiles("wheat", 7, "mild", 12) == 1200, "12 tiles of wheat yield 1200 whole units")

	var w_rice_hot: float = CropSeasons.get_water_need("rice", 2, "hot")
	var w_wheat_cold: float = CropSeasons.get_water_need("wheat", 0, "cold")
	assert_fn.call(w_rice_hot > w_wheat_cold * 5.0, "growing hot rice needs much more water than bare cold wheat")
	assert_fn.call(CropSeasons.get_water_need("rice", 5, "mild") > CropSeasons.get_water_need("rice", 0, "mild"), "growing rice uses more water than bare rice")
	assert_fn.call(CropSeasons.get_water_need("wheat", 5, "hot") < CropSeasons.get_water_need("wheat", 1, "hot"), "fallow summer hot wheat uses less water than growing winter wheat")
	assert_fn.call(is_equal_approx(float(CropSeasons.get_state("rice", 2, "hot")["water_need"]), w_rice_hot), "get_state includes water_need")

	var mid: Dictionary = CropSeasons.get_state_interpolated("wheat", 3.5, "mild")
	assert_fn.call(absf(float(mid["height"]) - 0.50) < 0.01, "mid-April wheat interpolates smoothly between 0.35 and 0.65")
	var wrap_m: Dictionary = CropSeasons.get_state_interpolated("wheat", 11.5, "hot")
	assert_fn.call(float(wrap_m["height"]) >= 0.35 and float(wrap_m["height"]) <= 0.60, "Dec->Jan wrap interpolates smoothly")
	assert_fn.call(is_equal_approx(float(CropSeasons.get_state_interpolated("wheat", -0.5, "hot")["height"]), float(wrap_m["height"])), "negative float month wraps cleanly")
	var huge_f: Dictionary = CropSeasons.get_state_interpolated("rice", 1000000.25, "hot")
	assert_fn.call(float(huge_f["height"]) >= 0.0 and float(huge_f["height"]) <= 1.0, "huge float month stays in [0, 1]")

	assert_fn.call(CropSeasons.year_schedule("orchards", "mild").size() == 12, "year_schedule returns 12 months")
	assert_fn.call(CropSeasons.harvest_months("vegetables", "mild") == [5, 9], "mild vegetables harvest in June and Oct")
	assert_fn.call(CropSeasons.harvest_months("rice", "hot") == [4, 10], "hot rice double-harvests in May and Nov")
	assert_fn.call(CropSeasons.harvest_months("orchards", "hot") == [1, 2], "hot orchards harvest in Feb and Mar")

	assert_fn.call(int(CropSeasons.get_state("wheat", 0, "mild")["month"]) == 0, "month 0 ok")
	assert_fn.call(int(CropSeasons.get_state("wheat", -1, "mild")["month"]) == 11, "month -1 wraps to 11")
	assert_fn.call(int(CropSeasons.get_state("rice", 1000000000, "hot")["month"]) == posmod(1000000000, 12), "huge positive month wraps")
	assert_fn.call(int(CropSeasons.get_state("rice", -1000000000, "hot")["month"]) == posmod(-1000000000, 12), "huge negative month wraps")
	assert_fn.call(CropSeasons.harvest_for_tiles("wheat", 7, "mild", 0) == 0, "0 tiles yields 0")
	assert_fn.call(CropSeasons.harvest_for_tiles("wheat", 7, "mild", -50) == 0, "negative tiles yields 0")
	assert_fn.call(CropSeasons.harvest_for_tiles("wheat", 7, "mild", 999999999) == 100 * CropSeasons.MAX_TILES_CLAMP, "huge tile count clamps safely")

	var min_orchard: float = 1.0
	for st: Dictionary in CropSeasons.year_schedule("orchards", "cold"):
		min_orchard = minf(min_orchard, float(st["height"]))
	assert_fn.call(min_orchard >= 0.70, "orchards never drop below 0.70")
	assert_fn.call(CropSeasons.is_valid_crop("RICE") and not CropSeasons.is_valid_crop("barley"), "crop validator works")
	assert_fn.call(CropSeasons.is_valid_climate("HOT") and not CropSeasons.is_valid_climate("tundra"), "climate validator works")
	assert_fn.call(CropSeasons.annual_harvest("rice", "hot") > CropSeasons.annual_harvest("rice", "cold"), "rice yields more in hot than cold")
