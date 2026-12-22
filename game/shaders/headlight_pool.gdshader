shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float night_factor = 0.0;

void fragment() {
	// UV.y runs from the bumper (0) outward (1); the beam widens as it goes.
	float x = abs(UV.x - 0.5) * 2.0;
	float spread = mix(0.35, 1.0, UV.y);
	float beam = 1.0 - smoothstep(spread * 0.45, spread, x);
	ALBEDO = vec3(1.0, 0.88, 0.66) * beam * smoothstep(0.0, 0.10, UV.y) * pow(1.0 - UV.y, 1.5) * 0.34 * night_factor;
}
