class_name SignsAndShops
extends RefCounted

# GDScript not run in Godot
# Syncity Unlimited - Worker H Job 14: SignsAndShops
# Deterministic picker & generator for 200 fictional shop fronts (poor, middle, rich; no real brands).

const TARGET_SHOP_COUNT: int = 200
const WEALTH_TIERS: Array[String] = ["poor", "middle", "rich"]
const MASK32: int = 0xFFFFFFFF

const SHOP_KINDS: Array[String] = [
	"bakery", "cafe", "grocer", "pharmacy", "barber",
	"bookstore", "florist", "tailor", "hardware", "electronics",
	"restaurant", "cinema", "jeweller", "boutique", "pet_shop",
	"bicycle_shop", "laundry", "stationery", "toy_shop", "optical",
]

const PALETTES_BY_WEALTH: Dictionary = {
	"poor": [
		["#C43E2F", "#E6B84C"], ["#2F5E8C", "#D97E38"], ["#3B7A4A", "#E2D28B"], ["#B85A2B", "#3E6B7A"],
		["#8C3B3B", "#C9B99B"], ["#4E6B3C", "#D69E36"], ["#3A5F6F", "#C44D3D"], ["#7A5230", "#E3C565"],
	],
	"middle": [
		["#2C4A6E", "#E8DCC4"], ["#3E6B52", "#D9A441"], ["#8E3B46", "#EFE6D5"], ["#4A5D6E", "#C86D51"],
		["#2E6468", "#E5D3B3"], ["#5C4B51", "#D4A373"], ["#3F5E4D", "#E8B87D"], ["#6E4F3A", "#C4D1C2"],
	],
	"rich": [
		["#1B263B", "#C9A66B"], ["#233D2E", "#DFC99B"], ["#3D1E26", "#C4A484"], ["#1F2F38", "#D4AF37"],
		["#2B2D42", "#E5E0D8"], ["#1C3B3A", "#C29B61"], ["#332C2A", "#D8C3A5"], ["#263238", "#BFA588"],
	],
}

const SIGN_STYLES_BY_WEALTH: Dictionary = {
	"poor": ["painted_board", "plastic_lightbox", "vinyl_banner"],
	"middle": ["enamel_panel", "lit_fascia", "wood_carved"],
	"rich": ["brass_letters", "backlit_minimal", "stone_inlay"],
}

const PREFIX_BY_WEALTH: Dictionary = {
	"poor": ["Corner", "Penny", "Lucky", "Sunny", "Quick", "Daily", "City", "Value", "Handy", "Bright", "Busy", "Local", "Friendly", "Bargain", "Happy", "First"],
	"middle": ["Harbour", "Maple", "Alder", "Cedar", "Bridge", "Market", "Meadow", "Linden", "River", "Copper", "Orchard", "Lantern", "Bramble", "Willow", "Cobble", "Juniper"],
	"rich": ["Aurelia", "Velour", "Saffron", "Maison", "Verve", "Solstice", "Marlow", "Kestrel", "Veranda", "Alabaster", "Cadenza", "Atelier", "Sorrel", "Bespoke", "Lumen", "Clarion"],
}

const NOUN_BY_KIND: Dictionary = {
	"bakery": ["Crust", "Oven", "Loaf", "Crumb"],
	"cafe": ["Roast", "Kettle", "Cup", "Bean"],
	"grocer": ["Pantry", "Basket", "Market", "Harvest"],
	"pharmacy": ["Apothecary", "Remedy", "Health", "Care"],
	"barber": ["Clippers", "Shears", "Trim", "Chair"],
	"bookstore": ["Pages", "Folio", "Shelf", "Chapter"],
	"florist": ["Petals", "Bloom", "Stem", "Garland"],
	"tailor": ["Stitch", "Seam", "Thread", "Loom"],
	"hardware": ["Bolts", "Anvil", "Tools", "Timber"],
	"electronics": ["Circuit", "Signal", "Wire", "Gadget"],
	"restaurant": ["Table", "Kitchen", "Hearth", "Fork"],
	"cinema": ["Reel", "Screen", "Matinee", "Picture"],
	"jeweller": ["Facet", "Carat", "Gem", "Clasp"],
	"boutique": ["Wardrobe", "Silk", "Collar", "Mode"],
	"pet_shop": ["Paws", "Whisker", "Leash", "Feather"],
	"bicycle_shop": ["Spoke", "Pedal", "Chain", "Wheel"],
	"laundry": ["Press", "Wash", "Steam", "Linen"],
	"stationery": ["Quill", "Paper", "Ink", "Nib"],
	"toy_shop": ["Blocks", "Top", "Kite", "Puzzle"],
	"optical": ["Lens", "Prism", "Frames", "Focus"],
}


static func det_hash(a: int, b: int, c: int, seed_val: int) -> int:
	var x: int = (seed_val & MASK32) ^ 0x9E3779B9
	x = ((x ^ (a & MASK32)) * 0x85EBCA6B) & MASK32
	x = ((x ^ (x >> 13)) ^ (b & MASK32)) & MASK32
	x = (x * 0xC2B2AE35) & MASK32
	x = ((x ^ (x >> 16)) ^ (c & MASK32)) & MASK32
	x = ((x ^ (x >> 15)) * 0x2C1B3C6D) & MASK32
	x = (x ^ (x >> 12)) & MASK32
	return x


static func generate_shop_fronts(count: int = TARGET_SHOP_COUNT, seed_val: int = 2026) -> Array[Dictionary]:
	var n: int = clampi(count, 0, 1000)
	var shops: Array[Dictionary] = []
	if n == 0:
		return shops

	var used_names: Dictionary = {}
	for i: int in range(n):
		var wealth: String = WEALTH_TIERS[i % 3]
		var kind: String = SHOP_KINDS[(i / 3 + (i % 3) * 3) % SHOP_KINDS.size()]
		var h: int = det_hash(i, kind.length(), wealth.length(), seed_val)
		var prefixes: Array = PREFIX_BY_WEALTH[wealth]
		var nouns: Array = NOUN_BY_KIND[kind]

		var name_str: String = ""
		var max_attempts: int = prefixes.size() * nouns.size() + 16
		for attempt: int in range(max_attempts):
			var pi: int = (h + attempt) % prefixes.size()
			var ni: int = ((h >> 5) + attempt / prefixes.size()) % nouns.size()
			var cand: String = "%s %s" % [String(prefixes[pi]), String(nouns[ni])]
			if not used_names.has(cand):
				name_str = cand
				used_names[cand] = true
				break
		if name_str.is_empty():
			name_str = "%s %s %d" % [String(prefixes[i % prefixes.size()]), String(nouns[i % nouns.size()]), i + 1]
			used_names[name_str] = true

		var palette_list: Array = PALETTES_BY_WEALTH[wealth]
		var pair: Array = palette_list[(h >> 8) % palette_list.size()]
		var styles: Array = SIGN_STYLES_BY_WEALTH[wealth]
		var sign_style: String = String(styles[(h >> 12) % styles.size()])
		var has_awning: bool = (kind != "cinema" and kind != "hardware") or (h % 3 == 0)

		shops.append({
			"id": "shop_%03d" % (i + 1),
			"kind": kind,
			"name": name_str,
			"wealth_tier": wealth,
			"sign_colour": String(pair[0]),
			"awning_colour": String(pair[1]),
			"sign_style": sign_style,
			"has_awning": has_awning,
		})
	return shops


static func pick_shop_front(
	plot_id: int,
	kind: String,
	wealth_tier: String,
	catalog: Array[Dictionary],
	seed_val: int = 0
) -> Dictionary:
	if catalog.is_empty():
		return {}
	var wt: String = wealth_tier if WEALTH_TIERS.has(wealth_tier) else "middle"
	var matches: Array[Dictionary] = []
	for s: Dictionary in catalog:
		if String(s.get("kind", "")) == kind and String(s.get("wealth_tier", "")) == wt:
			matches.append(s)
	if matches.is_empty():
		for s2: Dictionary in catalog:
			if String(s2.get("wealth_tier", "")) == wt:
				matches.append(s2)
	if matches.is_empty():
		matches = catalog
	var idx: int = det_hash(plot_id, kind.length(), wt.length(), seed_val) % matches.size()
	return matches[idx]
