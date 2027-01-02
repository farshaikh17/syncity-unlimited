class_name GraphicsItems
extends RefCounted
## The graphics items a player can set one by one (Settings, Graphics), with a plain sentence and a speed cost for each.
## A choice is an index into its options. Nothing here holds the values of the ready-made levels (Low to Very high):
## those stay in GameSettings.apply_preset. The few items that are new (frame limit, vsync, textures, weather,
## people and cars) get their level defaults from LEVEL_DEFAULTS below.

const COST_LITTLE: int = 0
const COST_SOME: int = 1
const COST_MUCH: int = 2
const COST_WORDS: Array[String] = ["Costs little speed", "Costs some speed", "Costs a lot of speed"]

const FRAME_LIMITS: Array[int] = [0, 30, 60, 120]
const CROWD_SCALES: Array[float] = [0.25, 0.6, 1.0]
const TEXTURE_BIAS: Array[float] = [1.0, 0.5, 0.0]
const RENDER_SCALES: Array[float] = [0.6, 0.67, 0.8, 1.0]
const SHADOW_SETS: Array[Dictionary] = [
	{"on": false, "size": 1024, "filter": 0, "dist": 0.5, "splits": 2},
	{"on": true, "size": 1024, "filter": 0, "dist": 0.5, "splits": 2},
	{"on": true, "size": 2048, "filter": 1, "dist": 0.6, "splits": 2},
	{"on": true, "size": 4096, "filter": 2, "dist": 1.0, "splits": 4},
	{"on": true, "size": 8192, "filter": 3, "dist": 1.4, "splits": 4},
]
const DETAIL_FULL: Array[float] = [180.0, 260.0, 340.0, 520.0]
const VIEW_CULL: Array[float] = [1000.0, 1300.0, 1600.0, 2200.0]
const TREE_SCALES: Array[float] = [0.5, 0.75, 1.0, 1.35]
## Simple, glow, rich (glow and soft ambient shadow), very rich (full size ambient shadow).
const LIGHTING_SETS: Array[Dictionary] = [
	{"ssao": false, "half": true, "glow": false},
	{"ssao": false, "half": true, "glow": true},
	{"ssao": true, "half": true, "glow": true},
	{"ssao": true, "half": false, "glow": true},
]

## The new items' value at each level (Low, Medium, High, Very high). They keep what the game did before levels held them.
const LEVEL_DEFAULTS: Dictionary = {
	"frame_limit": [0, 0, 0, 0],
	"vsync": [1, 1, 1, 1],
	"textures": [2, 2, 2, 2],
	"weather": [2, 2, 2, 2],
	"crowd": [2, 2, 2, 2],
}

## Items shown on the page, in order. "level" false: a screen setup choice, which does not turn the level into Custom.
const ITEMS: Array[Dictionary] = [
	{"id": "window", "name": "Window size", "note": "How big the game window is when it is not full screen.", "cost": COST_LITTLE, "level": false, "options": ["Maximized", "1280 × 720", "1366 × 768", "1920 × 1080", "2560 × 1440"]},
	{"id": "fullscreen", "name": "Full screen", "note": "Fills the whole screen with the game.", "cost": COST_LITTLE, "level": false, "options": ["Off", "On"]},
	{"id": "render_scale", "name": "Inner resolution", "note": "How sharp the picture is drawn before it is stretched to the window.", "cost": COST_MUCH, "options": ["60%", "67%", "80%", "100%"]},
	{"id": "frame_limit", "name": "Frame limit", "note": "The most pictures per second. A limit keeps a laptop cooler.", "cost": COST_LITTLE, "options": ["No limit", "30", "60", "120"]},
	{"id": "vsync", "name": "Vsync", "note": "Waits for the screen so the picture never tears.", "cost": COST_LITTLE, "options": ["Off", "On"]},
	{"id": "shadows", "name": "Shadows", "note": "Shadows of buildings and trees on the ground.", "cost": COST_MUCH, "options": ["Off", "Low", "Medium", "High", "Very high"]},
	{"id": "building_detail", "name": "Building detail", "note": "How close you must be to see windows, doors and roof parts.", "cost": COST_MUCH, "options": ["Low", "Medium", "High", "Very high"]},
	{"id": "view_distance", "name": "View distance", "note": "How far away buildings are still drawn.", "cost": COST_SOME, "options": ["Short", "Medium", "Long", "Very long"]},
	{"id": "textures", "name": "Textures", "note": "How sharp the surfaces of walls and ground look.", "cost": COST_LITTLE, "options": ["Low", "Medium", "High"]},
	{"id": "trees", "name": "Trees and grass", "note": "How many trees and plants you see, and how far.", "cost": COST_SOME, "options": ["Few", "Some", "Many", "Lush"]},
	{"id": "lighting", "name": "Lighting", "note": "Soft glow and dark corners where things meet.", "cost": COST_SOME, "options": ["Simple", "Glow", "Rich", "Very rich"]},
	{"id": "reflections", "name": "Reflections", "note": "Sky and lights shining back from glass and water.", "cost": COST_SOME, "options": ["Off", "On"]},
	{"id": "weather", "name": "Weather effects", "note": "Rain and snow falling in front of the camera.", "cost": COST_SOME, "options": ["Off", "Light", "Full"]},
	{"id": "crowd", "name": "People and cars", "note": "How many people walk and cars drive.", "cost": COST_SOME, "options": ["Few", "Some", "Many"]},
	{"id": "smoothing", "name": "Edge smoothing", "note": "Makes jagged edges of roofs and roads smooth.", "cost": COST_MUCH, "options": ["Light", "2×", "4×"]},
]


static func item(id: String) -> Dictionary:
	for it: Dictionary in ITEMS:
		if it["id"] == id:
			return it
	return {}


static func level_items() -> Array[String]:
	var out: Array[String] = []
	for it: Dictionary in ITEMS:
		if it.get("level", true):
			out.append(str(it["id"]))
	return out


static func frame_limit_of(index: int) -> int:
	return FRAME_LIMITS[clampi(index, 0, FRAME_LIMITS.size() - 1)]


static func crowd_scale(index: int) -> float:
	return CROWD_SCALES[clampi(index, 0, CROWD_SCALES.size() - 1)]


static func texture_bias(index: int) -> float:
	return TEXTURE_BIAS[clampi(index, 0, TEXTURE_BIAS.size() - 1)]


## Which option of a lookup table holds this value (the nearest when none matches).
static func nearest(table: Array[float], value: float) -> int:
	var best: int = 0
	for i: int in table.size():
		if absf(table[i] - value) < absf(table[best] - value):
			best = i
	return best
