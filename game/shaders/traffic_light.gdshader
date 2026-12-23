shader_type spatial;

// Traffic lights whose lamps follow the light the cars obey. `lamps` holds one pixel per map tile, written by SignalLamps:
// red for traffic heading east or west, green for north or south. 0 shows red, 0.5 amber, 1 green.
uniform sampler2D lamps : filter_nearest, repeat_disable, hint_default_black;
uniform float tile_m = 8.0;

varying flat vec3 v_glow;

void vertex() {
	// UV.x is 0 for the pole, and 1, 2 or 3 for the red, amber or green lamp.
	int lamp = int(UV.x + 0.5);
	v_glow = vec3(0.0);
	if (lamp > 0) {
		vec2 state = texelFetch(lamps, ivec2(floor(MODEL_MATRIX[3].xz / tile_m)), 0).rg;
		float mine = abs(MODEL_MATRIX[2].z) > abs(MODEL_MATRIX[2].x) ? state.r : state.g;
		int lit = mine < 0.25 ? 1 : (mine < 0.75 ? 2 : 3);
		v_glow = lit == lamp ? vec3(1.0) : vec3(0.0);
	}
}

void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(col * (UV.x > 0.5 ? 0.12 : 1.0), col, v_glow.x);
	EMISSION = col * v_glow * 2.6;
	ROUGHNESS = 0.6;
}
