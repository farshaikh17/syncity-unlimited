class_name TestAg2Repairs
extends RefCounted
## Verifies that Gemini Worker 4's 103 model repairs, metadata, and mid-LODs load and meet catalogue rules.

const REPAIRED_JSON_PATHS: Array[String] = [
	"res://assets/models/owner/shops/bakery_and_cafe_v3.model.json",
	"res://assets/models/owner/homes/brick_cottage_v3.model.json",
	"res://assets/models/owner/industry/coal_mine_01.model.json",
	"res://assets/models/owner/industry/farm_field_veg.model.json",
	"res://assets/models/owner/industry/farm_field_wheat.model.json",
	"res://assets/models/owner/homes/mid_rise_apartments_v2.model.json",
	"res://assets/models/owner/industry/oil_site_01.model.json",
	"res://assets/models/owner/shops/r14_bakery_and_cafe_redo.model.json",
	"res://assets/models/owner/shops/shop_front_v3.model.json",
	"res://assets/models/owner/shops/small_office_v3.model.json",
	"res://assets/models/owner/homes/villa_with_garden_v2.model.json",
	"res://assets/models/owner/homes/w14_home_colonial.model.json",
	"res://assets/models/owner/homes/w14_home_contemporary.model.json",
	"res://assets/models/owner/homes/w14_home_craftsman.model.json",
	"res://assets/models/owner/homes/w14_home_mediterranean.model.json",
	"res://assets/models/owner/homes/w14_home_nordic_timber.model.json",
	"res://assets/models/owner/homes/w14_home_split_level.model.json",
	"res://assets/models/owner/industry/warehouse_v3.model.json",
	"res://assets/models/owner/industry/wheat_field_v3.model.json",
	"res://assets/models/owner/industry/winery_v3.model.json",
]

const REPAIRED_GLB_PATHS: Array[String] = [
	"res://assets/models/owner/towers/02_far.glb",
	"res://assets/models/owner/towers/02_mid.glb",
	"res://assets/models/owner/towers/02_near.glb",
	"res://assets/models/owner/towers/10_far.glb",
	"res://assets/models/owner/towers/10_mid.glb",
	"res://assets/models/owner/towers/10_near.glb",
	"res://assets/models/owner/services/Clinic_mid.glb",
	"res://assets/models/owner/services/Clinic_near.glb",
	"res://assets/models/owner/services/College_mid.glb",
	"res://assets/models/owner/services/College_near.glb",
	"res://assets/models/owner/services/Hospital_mid.glb",
	"res://assets/models/owner/services/Hospital_near.glb",
	"res://assets/models/owner/services/Library_mid.glb",
	"res://assets/models/owner/services/Library_near.glb",
	"res://assets/models/owner/services/Police_Large_mid.glb",
	"res://assets/models/owner/services/Police_Large_near.glb",
	"res://assets/models/owner/services/Police_Small_far.glb",
	"res://assets/models/owner/services/Power_Coal_mid.glb",
	"res://assets/models/owner/services/Power_Coal_near.glb",
	"res://assets/models/owner/services/School_High_far.glb",
	"res://assets/models/owner/services/School_High_mid.glb",
	"res://assets/models/owner/services/School_High_near.glb",
	"res://assets/models/owner/services/School_Primary_mid.glb",
	"res://assets/models/owner/services/School_Primary_near.glb",
	"res://assets/models/owner/services/Sewage_Plant_far.glb",
	"res://assets/models/owner/street_buildings/Street_Corner_01_far.glb",
	"res://assets/models/owner/street_buildings/Street_Corner_01_mid.glb",
	"res://assets/models/owner/street_buildings/Street_Corner_01_near.glb",
	"res://assets/models/owner/street_buildings/Street_Corner_02_far.glb",
	"res://assets/models/owner/street_buildings/Street_Corner_02_mid.glb",
	"res://assets/models/owner/street_buildings/Street_Corner_02_near.glb",
	"res://assets/models/owner/street_buildings/Street_Corner_03_far.glb",
	"res://assets/models/owner/street_buildings/Street_Corner_03_mid.glb",
	"res://assets/models/owner/street_buildings/Street_Corner_03_near.glb",
	"res://assets/models/owner/street_buildings/Street_Row_01_far.glb",
	"res://assets/models/owner/street_buildings/Street_Row_01_mid.glb",
	"res://assets/models/owner/street_buildings/Street_Row_01_near.glb",
	"res://assets/models/owner/street_buildings/Street_Row_02_far.glb",
	"res://assets/models/owner/street_buildings/Street_Row_02_mid.glb",
	"res://assets/models/owner/street_buildings/Street_Row_02_near.glb",
	"res://assets/models/owner/street_buildings/Street_Row_03_far.glb",
	"res://assets/models/owner/street_buildings/Street_Row_03_mid.glb",
	"res://assets/models/owner/street_buildings/Street_Row_03_near.glb",
	"res://assets/models/owner/street_buildings/Street_Row_04_far.glb",
	"res://assets/models/owner/street_buildings/Street_Row_04_mid.glb",
	"res://assets/models/owner/street_buildings/Street_Row_04_near.glb",
	"res://assets/models/owner/street_buildings/Street_Row_05_far.glb",
	"res://assets/models/owner/street_buildings/Street_Row_05_mid.glb",
	"res://assets/models/owner/street_buildings/Street_Row_05_near.glb",
	"res://assets/models/owner/services/Water_Pump_far.glb",
	"res://assets/models/owner/services/Water_Tower_far.glb",
	"res://assets/models/owner/trees/bush_round_2500.glb",
	"res://assets/models/owner/trees/bush_round_500.glb",
	"res://assets/models/owner/industry/factory_brick_01_far.glb",
	"res://assets/models/owner/industry/factory_brick_01_mid.glb",
	"res://assets/models/owner/industry/factory_brick_01_near.glb",
	"res://assets/models/owner/industry/factory_foundry_04_far.glb",
	"res://assets/models/owner/industry/factory_foundry_04_mid.glb",
	"res://assets/models/owner/industry/factory_foundry_04_near.glb",
	"res://assets/models/owner/industry/factory_modern_02_far.glb",
	"res://assets/models/owner/industry/farm_house_01_mid.glb",
	"res://assets/models/owner/industry/farm_house_01_near.glb",
	"res://assets/models/owner/decorations/flag_pole_01_far.glb",
	"res://assets/models/owner/trees/gleditsia_triacanthos_1k.glb",
	"res://assets/models/owner/trees/gleditsia_triacanthos_5k.glb",
	"res://assets/models/owner/street_items/street_lamp.glb",
	"res://assets/models/owner/decorations/street_lamp_01_far.glb",
	"res://assets/models/owner/trees/street_tree_round_2500.glb",
	"res://assets/models/owner/trees/street_tree_round_500.glb",
	"res://assets/models/owner/houses/suburban_house_01_mid.glb",
	"res://assets/models/owner/houses/suburban_house_02_mid.glb",
	"res://assets/models/owner/houses/suburban_house_03_mid.glb",
	"res://assets/models/owner/houses/suburban_house_04_mid.glb",
	"res://assets/models/owner/houses/suburban_house_05_mid.glb",
	"res://assets/models/owner/houses/suburban_house_06_mid.glb",
	"res://assets/models/owner/houses/suburban_house_07_mid.glb",
	"res://assets/models/owner/houses/suburban_house_08_mid.glb",
	"res://assets/models/owner/trees/tree_pine_2500.glb",
	"res://assets/models/owner/trees/tree_pine_500.glb",
	"res://assets/models/owner/trees/tree_small_flowering_2500.glb",
	"res://assets/models/owner/trees/tree_small_flowering_500.glb",
	"res://assets/models/owner/trees/tree_tall_narrow_2500.glb",
	"res://assets/models/owner/trees/tree_tall_narrow_500.glb",
]


static func run(assert_fn: Callable) -> void:
	print("--- TestAg2Repairs ---")
	_test_model_json_metadata(assert_fn)
	_test_repaired_glb_integrity(assert_fn)
	_test_suburban_house_mids(assert_fn)


static func _test_model_json_metadata(assert_fn: Callable) -> void:
	assert_fn.call(REPAIRED_JSON_PATHS.size() == 20, "Exactly 20 .model.json files registered (%d)" % REPAIRED_JSON_PATHS.size())
	for p: String in REPAIRED_JSON_PATHS:
		assert_fn.call(FileAccess.file_exists(p), "Metadata file exists: %s" % p)
		var f: FileAccess = FileAccess.open(p, FileAccess.READ)
		if f == null:
			assert_fn.call(false, "Could not open metadata: %s" % p)
			continue
		var text: String = f.get_as_text()
		var json: Variant = JSON.parse_string(text)
		assert_fn.call(json is Dictionary, "Valid JSON dictionary: %s" % p)
		if json is Dictionary:
			var d: Dictionary = json as Dictionary
			assert_fn.call(d.has("type") and d.has("density") and d.has("wealth"), "Has type, density, wealth: %s" % p)
			assert_fn.call(d["type"] in ["homes", "shops", "industry"], "Valid zone type %s in %s" % [str(d.get("type")), p])


static func _test_repaired_glb_integrity(assert_fn: Callable) -> void:
	assert_fn.call(REPAIRED_GLB_PATHS.size() == 83, "Exactly 83 repaired GLB files registered (%d)" % REPAIRED_GLB_PATHS.size())
	for p: String in REPAIRED_GLB_PATHS:
		assert_fn.call(FileAccess.file_exists(p), "Repaired GLB exists: %s" % p)
		var f: FileAccess = FileAccess.open(p, FileAccess.READ)
		if f == null:
			assert_fn.call(false, "Could not open GLB: %s" % p)
			continue
		assert_fn.call(f.get_length() > 0, "GLB has non-zero size: %s" % p)
		var magic: int = f.get_32()
		assert_fn.call(magic == 0x46546C67, "Valid glTF magic (0x46546C67): %s" % p)


static func _test_suburban_house_mids(assert_fn: Callable) -> void:
	for i: int in range(1, 9):
		var mid_path: String = "res://assets/models/owner/houses/suburban_house_%02d_mid.glb" % i
		assert_fn.call(FileAccess.file_exists(mid_path), "Suburban house %02d has mid-LOD file" % i)
