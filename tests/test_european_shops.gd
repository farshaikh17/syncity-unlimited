class_name TestEuropeanShops
extends RefCounted
## Verifies that the 12 European regional shop models and the 5 repaired catalogue JSON files load cleanly and pass catalogue rules.

const EUROPEAN_SHOPS: Array[String] = [
	"eu_shop_01",
	"eu_shop_02",
	"eu_shop_03",
	"eu_shop_04",
	"eu_shop_05",
	"eu_shop_06",
	"eu_shop_07",
	"eu_shop_08",
	"eu_shop_09",
	"eu_shop_10",
	"eu_shop_11",
	"eu_shop_12",
]

const REPAIRED_CATALOGUE_FILES: Array[String] = [
	"res://assets/models/owner/homes/brick_cottage_v2.model.json",
	"res://assets/models/owner/shops/bakery_and_cafe_v2.model.json",
	"res://assets/models/owner/shops/small_office_v2.model.json",
	"res://assets/models/owner/industry/warehouse_v2.model.json",
	"res://assets/models/owner/industry/night_warehouse_sample.model.json",
]


static func run(assert_fn: Callable) -> void:
	print("--- TestEuropeanShops ---")
	_test_european_shops_metadata(assert_fn)
	_test_european_shops_glbs(assert_fn)
	_test_repaired_catalogue_boms(assert_fn)
	_test_model_catalogue_read(assert_fn)


static func _test_european_shops_metadata(assert_fn: Callable) -> void:
	assert_fn.call(EUROPEAN_SHOPS.size() == 12, "Exactly 12 European regional shops configured (%d)" % EUROPEAN_SHOPS.size())
	for id: String in EUROPEAN_SHOPS:
		var p: String = "res://assets/models/owner/shops/%s.model.json" % id
		assert_fn.call(FileAccess.file_exists(p), "European shop metadata exists: %s" % p)
		var f: FileAccess = FileAccess.open(p, FileAccess.READ)
		if f == null:
			assert_fn.call(false, "Could not open metadata: %s" % p)
			continue
		var text: String = f.get_as_text()
		var parsed: Variant = JSON.parse_string(text)
		assert_fn.call(parsed is Dictionary, "Valid JSON dictionary: %s" % p)
		if parsed is Dictionary:
			var d: Dictionary = parsed as Dictionary
			assert_fn.call(d.get("type") == "shops", "Type is shops: %s" % id)
			assert_fn.call(int(d.get("density", 0)) == 1, "Density is 1: %s" % id)
			assert_fn.call(int(d.get("wealth", 0)) == 2, "Wealth is 2: %s" % id)


static func _test_european_shops_glbs(assert_fn: Callable) -> void:
	for id: String in EUROPEAN_SHOPS:
		for level: String in ["near", "mid", "far"]:
			var p: String = "res://assets/models/owner/shops/%s_%s.glb" % [id, level]
			assert_fn.call(FileAccess.file_exists(p), "GLB level exists: %s" % p)
			var f: FileAccess = FileAccess.open(p, FileAccess.READ)
			if f == null:
				assert_fn.call(false, "Could not open GLB: %s" % p)
				continue
			assert_fn.call(f.get_length() > 0, "GLB non-empty: %s" % p)
			var magic: int = f.get_32()
			assert_fn.call(magic == 0x46546C67, "Valid glTF magic (0x46546C67): %s" % p)


static func _test_repaired_catalogue_boms(assert_fn: Callable) -> void:
	assert_fn.call(REPAIRED_CATALOGUE_FILES.size() == 5, "Exactly 5 repaired catalogue files checked (%d)" % REPAIRED_CATALOGUE_FILES.size())
	for p: String in REPAIRED_CATALOGUE_FILES:
		assert_fn.call(FileAccess.file_exists(p), "Repaired catalogue file exists: %s" % p)
		var f: FileAccess = FileAccess.open(p, FileAccess.READ)
		if f == null:
			assert_fn.call(false, "Could not open catalogue file: %s" % p)
			continue
		var raw_bytes: PackedByteArray = f.get_buffer(3)
		var has_bom: bool = raw_bytes.size() >= 3 and raw_bytes[0] == 0xEF and raw_bytes[1] == 0xBB and raw_bytes[2] == 0xBF
		assert_fn.call(not has_bom, "UTF-8 BOM is stripped from %s" % p)
		f.seek(0)
		var text: String = f.get_as_text()
		var parsed: Variant = JSON.parse_string(text)
		assert_fn.call(parsed is Dictionary, "Valid JSON dictionary in %s" % p)
		if parsed is Dictionary:
			var d: Dictionary = parsed as Dictionary
			assert_fn.call(d.has("rows") and (d["rows"] is Array) and not (d["rows"] as Array).is_empty(), "Has non-empty rows in %s" % p)


static func _test_model_catalogue_read(assert_fn: Callable) -> void:
	for id: String in EUROPEAN_SHOPS:
		var p: String = "res://assets/models/owner/shops/%s.model.json" % id
		var desc: Dictionary = ModelCatalogue.read_description(p)
		assert_fn.call(not desc.has("problem"), "ModelCatalogue accepts %s (problem: %s)" % [id, str(desc.get("problem"))])
		assert_fn.call(desc.has("rows") and (desc["rows"] as Array).size() >= 1, "ModelCatalogue extracted valid rows for %s" % id)

	for p: String in REPAIRED_CATALOGUE_FILES:
		var desc: Dictionary = ModelCatalogue.read_description(p)
		assert_fn.call(not desc.has("problem"), "ModelCatalogue accepts repaired %s (problem: %s)" % [p.get_file(), str(desc.get("problem"))])
		assert_fn.call(desc.has("rows") and (desc["rows"] as Array).size() >= 1, "ModelCatalogue extracted valid rows for %s" % p.get_file())
