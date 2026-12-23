shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

// The whole walk runs on the GPU. INSTANCE_CUSTOM: x = phase, y = speed m/s, z = walk length m, w = height change over the walk.
// UV2.x = part (0 clothes, 1 skin, 2 trousers, 3 hair). UV2.y = limb swing direction (-1, 0, 1). Walkers face -Z.
uniform float night_factor = 0.0;
// Seconds of walking so far. Set by the view, so that a click can work out exactly where somebody is.
uniform float walk_time = 0.0;

varying flat int v_part;

void vertex() {
	v_part = int(UV2.x + 0.5);
	float len = max(INSTANCE_CUSTOM.z, 0.5);
	float travelled = walk_time * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x * len * 2.0;
	float cycle = mod(travelled, len * 2.0);
	bool back = cycle > len;
	float along = back ? 2.0 * len - cycle : cycle;
	float step_phase = travelled * 4.4;
	float pivot = v_part == 2 ? 0.86 : 1.38;
	VERTEX.z += sin(step_phase) * UV2.y * (pivot - VERTEX.y) * 0.62;
	VERTEX.y += abs(cos(step_phase)) * 0.035;
	if (back) {
		VERTEX.xz = -VERTEX.xz;
		NORMAL.xz = -NORMAL.xz;
	}
	VERTEX.z -= along;
	VERTEX.y += INSTANCE_CUSTOM.w * along / len;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	if (v_part == 1) {
		c = mix(vec3(0.17, 0.08, 0.045), vec3(0.62, 0.36, 0.24), fract(c.r * 17.0 + c.b * 9.0));
	} else if (v_part == 2) {
		c = mix(vec3(0.03, 0.04, 0.07), vec3(0.16, 0.13, 0.09), fract(c.g * 23.0));
	} else if (v_part == 3) {
		c = mix(vec3(0.012, 0.010, 0.009), vec3(0.12, 0.06, 0.03), fract(c.b * 31.0));
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
}
