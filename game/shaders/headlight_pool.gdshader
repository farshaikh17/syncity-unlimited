shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float night_factor = 0.0;

void fragment() {
	// UV.y runs from the bumper (0) outward (1); the beam widens as it goes.
	float x = abs(UV.x - 0.5) * 2.0;
	float spread = mix(0.35, 1.0, UV.y);
	float beam = 1.0 - smoothstep(spread * 0.45, spread, x);
	// Mixed in, not added up: in a queue the pools of many cars overlap, and added light would turn the whole road white.
	ALBEDO = vec3(0.33, 0.265, 0.17);
	ALPHA = beam * smoothstep(0.0, 0.10, UV.y) * pow(1.0 - UV.y, 1.5) * 0.65 * night_factor;
}
