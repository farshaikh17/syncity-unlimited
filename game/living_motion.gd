class_name LivingMotion
extends RefCounted
## Lightweight animation helper for citizens and roaming animals.
## Uses an AnimationPlayer's Walk/Idle/Run clips when present, or a smooth
## procedural stride/bob/tilt tied to movement speed for static meshes.

const STOP_SPEED: float = 0.12
const RUN_SPEED: float = 3.6
const BLEND_RATE: float = 6.0


static func make_state(base_y: float = 0.0, stride_freq: float = 3.2, bob_amp: float = 0.07, tilt_amp: float = 0.08, forward_axis_x: bool = false) -> Dictionary:
	return {
		"phase": 0.0,
		"blend": 0.0,
		"base_y": base_y,
		"stride_freq": stride_freq,
		"bob_amp": bob_amp,
		"tilt_amp": tilt_amp,
		"yaw": 0.0,
		"forward_axis_x": forward_axis_x,
		"anim_checked": false,
		"anim_player": null,
		"bob": 0.0,
		"roll": 0.0,
		"pitch": 0.0,
	}


static func find_animation_player(root: Node) -> AnimationPlayer:
	if root == null or not is_instance_valid(root):
		return null
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child: Node in root.get_children():
		var found: AnimationPlayer = find_animation_player(child)
		if found != null:
			return found
	return null


static func pick_clip(player: AnimationPlayer, speed: float) -> StringName:
	if player == null or not is_instance_valid(player):
		return &""
	var names: PackedStringArray = player.get_animation_list()
	if names.is_empty():
		return &""
	var wanted: Array[String]
	if speed <= STOP_SPEED:
		wanted = ["idle", "stand"]
	elif speed >= RUN_SPEED:
		wanted = ["run", "gallop", "sprint", "walk"]
	else:
		wanted = ["walk", "trot", "stride"]
	for token: String in wanted:
		for raw_name: String in names:
			if raw_name.to_lower() == token:
				return StringName(raw_name)
	for token: String in wanted:
		for raw_name: String in names:
			if raw_name.to_lower().find(token) >= 0:
				return StringName(raw_name)
	return &""


static func update_node(node: Node3D, state: Dictionary, speed: float, delta: float, move_dir: Vector3 = Vector3.ZERO) -> void:
	if node == null or not is_instance_valid(node):
		return
	var dt: float = maxf(delta, 0.0)
	var forward_x: bool = bool(state.get("forward_axis_x", false))
	var horiz_len_sq: float = move_dir.x * move_dir.x + move_dir.z * move_dir.z
	if horiz_len_sq > 0.0001:
		var target_yaw: float = atan2(-move_dir.z, move_dir.x) if forward_x else atan2(move_dir.x, move_dir.z)
		var yaw: float = float(state.get("yaw", node.rotation.y))
		yaw = lerp_angle(yaw, target_yaw, minf(1.0, dt * 8.0))
		state["yaw"] = yaw
		node.rotation.y = yaw

	if not bool(state.get("anim_checked", false)):
		state["anim_checked"] = true
		state["anim_player"] = find_animation_player(node)

	var player: AnimationPlayer = state.get("anim_player", null) as AnimationPlayer
	if player != null and is_instance_valid(player):
		var clip: StringName = pick_clip(player, speed)
		if clip != &"":
			var anim: Animation = player.get_animation(clip)
			if anim != null and anim.loop_mode == Animation.LOOP_NONE:
				anim.loop_mode = Animation.LOOP_LINEAR
			if player.current_animation != String(clip) or not player.is_playing():
				player.play(clip)
			player.speed_scale = 1.0 if speed <= STOP_SPEED else clampf(speed / 1.8, 0.6, 2.0)
			state["blend"] = move_toward(float(state.get("blend", 0.0)), 0.0, dt * BLEND_RATE)
			state["bob"] = 0.0
			state["roll"] = 0.0
			state["pitch"] = 0.0
			node.rotation.x = 0.0
			node.rotation.z = 0.0
			return

	var phase: float = float(state.get("phase", 0.0))
	var blend: float = float(state.get("blend", 0.0))
	var stride_freq: float = float(state.get("stride_freq", 3.2))
	var bob_amp: float = float(state.get("bob_amp", 0.07))
	var tilt_amp: float = float(state.get("tilt_amp", 0.08))
	if speed > STOP_SPEED:
		blend = move_toward(blend, 1.0, dt * BLEND_RATE)
		phase = fposmod(phase + dt * speed * stride_freq, TAU)
	else:
		blend = move_toward(blend, 0.0, dt * BLEND_RATE)

	var bob: float = absf(sin(phase)) * bob_amp * blend
	var roll: float = sin(phase) * tilt_amp * blend
	var pitch: float = cos(phase * 2.0) * tilt_amp * 0.45 * blend
	state["phase"] = phase
	state["blend"] = blend
	state["bob"] = bob
	state["roll"] = roll
	state["pitch"] = pitch

	node.position.y = float(state.get("base_y", node.position.y)) + bob
	if forward_x:
		node.rotation.x = roll
		node.rotation.z = pitch
	else:
		node.rotation.z = roll
		node.rotation.x = pitch
