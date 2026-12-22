shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Material kind encoded in COLOR.a (rounded): 0.0=asphalt, 0.35=sidewalk concrete, 0.7=marking/paint, 1.0=median grass/bridge concrete
varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.3);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base_c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float kind = COLOR.a;
	vec2 xz = v_world_pos.xz;
	float rough = 0.88;

	if (kind < 0.2) {
		// PBR dark warm-grey asphalt with aggregate, tyre wear, tar patches, and rare manhole covers.
		float agg = noise2(xz * 4.5) * 0.14 - 0.07;
		float wear = sin(xz.x * 1.1) * sin(xz.y * 1.1) * 0.04;
		float patch_n = smoothstep(0.76, 0.82, noise2(xz * 0.18 + 11.4));
		base_c *= (1.0 + agg + wear - patch_n * 0.20);
		vec2 cell = floor(xz / 16.0);
		vec2 f = fract(xz / 16.0) - vec2(0.5);
		float mh_rnd = hash21(cell);
		float manhole = (1.0 - smoothstep(0.025, 0.032, length(f))) * step(0.84, mh_rnd);
		base_c = mix(base_c, vec3(0.08, 0.075, 0.07), manhole);
		rough = mix(0.86, 0.62, patch_n * 0.5 + manhole * 0.8);
	} else if (kind < 0.5) {
		// Jointed concrete sidewalk paving slabs.
		float slab_x = smoothstep(0.0, 0.05, abs(fract(xz.x * 0.5) - 0.5));
		float slab_z = smoothstep(0.0, 0.05, abs(fract(xz.y * 0.5) - 0.5));
		float joint = 1.0 - min(slab_x, slab_z);
		float grit = noise2(xz * 3.8) * 0.08 - 0.04;
		base_c *= (1.0 + grit - joint * 0.22);
		rough = 0.82;
	} else if (kind < 0.82) {
		// Painted traffic markings (weathered slightly).
		float w_m = noise2(xz * 2.2) * 0.12 - 0.06;
		base_c *= (1.0 + w_m);
		rough = 0.72;
	} else {
		// Median turf / kerb / bridge concrete.
		float g = noise2(xz * 1.4) * 0.12 - 0.06;
		base_c *= (1.0 + g);
		rough = 0.90;
	}

	ALBEDO = clamp(base_c, vec3(0.0), vec3(1.0));
	ROUGHNESS = rough;
	METALLIC = 0.0;
}
