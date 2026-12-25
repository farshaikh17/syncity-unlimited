class_name PerfSwitches
extends RefCounted
## Switches the heavy parts of the picture off one at a time, for the speed test's "details" run. Nothing here is kept: `restore_all`
## puts every part back exactly as it was. Only the speed test and tools use this; it changes nothing about how the game looks.

## id, what the player reads, and what it switches off.
const SWITCHES: Array[Dictionary] = [
	{"id": "ground", "label": "ground paint (shader)"},
	{"id": "trees", "label": "trees, bushes, rocks"},
	{"id": "water", "label": "water"},
	{"id": "sky", "label": "sky and clouds"},
	{"id": "fog", "label": "fog"},
	{"id": "adjust", "label": "colour adjustment and glow"},
	{"id": "shadows", "label": "sun shadows"},
	{"id": "ssao", "label": "contact shade (SSAO)"},
	{"id": "ssil", "label": "bounce light (SSIL)"},
	{"id": "ssr", "label": "reflections (SSR)"},
	{"id": "sdfgi", "label": "global light (SDFGI)"},
	{"id": "aa", "label": "edge smoothing (MSAA, FXAA)"},
	{"id": "far_land", "label": "distant land and skyline"},
	{"id": "buildings", "label": "buildings"},
	{"id": "traffic", "label": "cars and people"},
]

const FLAT_SHADER: String = "shader_type spatial;\nvoid fragment() { ALBEDO = vec3(0.25, 0.34, 0.15); ROUGHNESS = 1.0; }\n"

var _main: Node3D
var _undo: Dictionary = {} ## id -> Callable that puts that part back


func _init(p_main: Node3D) -> void:
	_main = p_main


static func ids() -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in SWITCHES:
		out.append(str(s["id"]))
	return out


static func label_of(id: String) -> String:
	for s: Dictionary in SWITCHES:
		if str(s["id"]) == id:
			return str(s["label"])
	return id


func is_off(id: String) -> bool:
	return _undo.has(id)


## Switches one part off. Does nothing if it is already off or the part does not exist in this scene.
func turn_off(id: String) -> void:
	if _undo.has(id):
		return
	var undo: Callable = _make_off(id)
	if undo.is_valid():
		_undo[id] = undo


func restore(id: String) -> void:
	if _undo.has(id):
		(_undo[id] as Callable).call()
		_undo.erase(id)


func restore_all() -> void:
	for id: String in _undo.keys():
		(_undo[id] as Callable).call()
	_undo.clear()


func _env() -> Environment:
	var we: WorldEnvironment = _main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	return we.environment if we != null else null


func _hide(node: Node3D) -> Callable:
	if node == null:
		return Callable()
	var was: bool = node.visible
	node.visible = false
	return func() -> void: node.visible = was


func _make_off(id: String) -> Callable:
	var env: Environment = _env()
	var vp: Viewport = _main.get_viewport()
	match id:
		"ground":
			var map_view: MapView = _main.get("map_view") as MapView
			var mat: ShaderMaterial = map_view.get_terrain_material() if map_view != null else null
			if mat == null:
				return Callable()
			var old: Shader = mat.shader
			var flat: Shader = Shader.new()
			flat.code = FLAT_SHADER
			mat.shader = flat
			return func() -> void: mat.shader = old
		"trees":
			return _hide(_main.get("nature_view") as Node3D)
		"water":
			var mv: MapView = _main.get("map_view") as MapView
			return _hide(mv.get("_water_plane") as Node3D) if mv != null else Callable()
		"sky":
			if env == null:
				return Callable()
			var mode: Environment.BGMode = env.background_mode
			var col: Color = env.background_color
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color(0.55, 0.7, 0.9)
			return func() -> void:
				env.background_mode = mode
				env.background_color = col
		"fog":
			return _toggle_env(env, "fog_enabled")
		"adjust":
			if env == null:
				return Callable()
			var u1: Callable = _toggle_env(env, "adjustment_enabled")
			var u2: Callable = _toggle_env(env, "glow_enabled")
			return func() -> void:
				if u1.is_valid():
					u1.call()
				if u2.is_valid():
					u2.call()
		"shadows":
			var sun: DirectionalLight3D = _main.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
			if sun == null:
				return Callable()
			var on: bool = sun.shadow_enabled
			sun.shadow_enabled = false
			return func() -> void: sun.shadow_enabled = on
		"ssao":
			return _toggle_env(env, "ssao_enabled")
		"ssil":
			return _toggle_env(env, "ssil_enabled")
		"ssr":
			return _toggle_env(env, "ssr_enabled")
		"sdfgi":
			return _toggle_env(env, "sdfgi_enabled")
		"aa":
			if vp == null:
				return Callable()
			var msaa: Viewport.MSAA = vp.msaa_3d
			var fxaa: Viewport.ScreenSpaceAA = vp.screen_space_aa
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			return func() -> void:
				vp.msaa_3d = msaa
				vp.screen_space_aa = fxaa
		"far_land":
			var mv2: MapView = _main.get("map_view") as MapView
			if mv2 == null:
				return Callable()
			var hidden: Array[Callable] = []
			for part: Variant in [mv2.get("_horizon_skirt"), mv2.get("_neighbour_skyline")]:
				if part is Node3D:
					hidden.append(_hide(part as Node3D))
			if hidden.is_empty():
				return Callable()
			return func() -> void:
				for u: Callable in hidden:
					u.call()
		"buildings":
			return _hide(_main.get("building_view") as Node3D)
		"traffic":
			var parts: Array[Callable] = []
			for n: String in ["CarSampler", "PedestrianView", "AmbientView"]:
				var node: Node3D = _main.get_node_or_null(n) as Node3D
				if node != null:
					parts.append(_hide(node))
			if parts.is_empty():
				return Callable()
			return func() -> void:
				for u: Callable in parts:
					u.call()
	return Callable()


## Turns an Environment flag off and gives back the call that restores it. Empty if it was already off.
func _toggle_env(env: Environment, prop: String) -> Callable:
	if env == null:
		return Callable()
	var was: bool = bool(env.get(prop))
	if not was:
		return Callable()
	env.set(prop, false)
	return func() -> void: env.set(prop, was)
