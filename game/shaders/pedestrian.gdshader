shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

// The whole walk runs on the GPU. INSTANCE_CUSTOM: x = phase, y = speed m/s, z = walk length m, w = height change over the walk.
// UV2.x = part (0 clothes, 1 head, 2 trousers, 4 sleeves/hands). UV2.y = limb swing direction (-1, 0, 1). Walkers face -Z.
uniform float night_factor = 0.0;
// Seconds of walking so far. Set by the view, so that a click can work out exactly where somebody is.
uniform float walk_time = 0.0;
// Walkers keep this far to their left of the middle of the pavement, so two who meet pass side by side.
uniform float keep_left = 0.28;
uniform float turn_m = 0.5;

varying flat int v_part;
varying flat float v_seed;
varying vec3 v_local;

void vertex() {
	v_part = int(UV2.x + 0.5);
	v_seed = INSTANCE_CUSTOM.x;
	v_local = VERTEX;
	float len = max(INSTANCE_CUSTOM.z, 0.5);
	float travelled = walk_time * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x * len * 2.0;
	float cycle = mod(travelled, len * 2.0);
	bool back = cycle > len;
	float along = back ? 2.0 * len - cycle : cycle;
	float step_phase = travelled * 4.4;
	float pivot = v_part == 2 ? 0.86 : 1.38;
	float swing = sin(step_phase) * UV2.y * (v_part == 2 ? 0.45 : 0.30);
	float c = cos(swing);
	float s = sin(swing);
	// Rotate around the hip or shoulder rather than shearing the limbs.
	vec2 limb = vec2(VERTEX.y - pivot, VERTEX.z);
	VERTEX.yz = vec2(c * limb.x - s * limb.y + pivot, s * limb.x + c * limb.y);
	NORMAL.yz = vec2(c * NORMAL.y - s * NORMAL.z, s * NORMAL.y + c * NORMAL.z);
	VERTEX.y = max(VERTEX.y, 0.0);
	VERTEX.y += abs(cos(step_phase)) * 0.023 * smoothstep(0.10, 0.86, v_local.y);
	if (back) {
		VERTEX.xz = -VERTEX.xz;
		NORMAL.xz = -NORMAL.xz;
	}
	VERTEX.z -= along;
	VERTEX.x += (back ? keep_left : -keep_left) * smoothstep(0.0, turn_m, along) * smoothstep(0.0, turn_m, len - along);
	VERTEX.y += INSTANCE_CUSTOM.w * along / len;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float tone = fract(v_seed * 37.7 + 0.13);
	// Colour is varied independently of the jacket: people in the same outfit need not look alike.
	vec3 skin = mix(vec3(0.12, 0.055, 0.028), vec3(0.65, 0.40, 0.29), tone);
	vec3 hair = mix(vec3(0.014, 0.012, 0.010), vec3(0.28, 0.19, 0.10), fract(v_seed * 71.3));
	if (v_part == 1) {
		float hairline = 1.675 - 0.055 * smoothstep(-0.02, 0.07, v_local.z);
		c = mix(skin, hair, smoothstep(hairline - 0.012, hairline + 0.012, v_local.y));
	} else if (v_part == 2) {
		c = mix(vec3(0.035, 0.049, 0.073), vec3(0.19, 0.16, 0.12), fract(v_seed * 53.1));
		c = mix(vec3(0.028, 0.025, 0.022), c, smoothstep(0.08, 0.13, v_local.y));
	} else if (v_part == 4) {
		c = mix(skin, c, smoothstep(0.96, 1.03, v_local.y));
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
}
