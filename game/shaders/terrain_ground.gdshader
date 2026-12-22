shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float cloud_time = 0.0;
uniform float cloud_shadow_strength = 0.24;
uniform float sea_level = 0.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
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
	// Convert sRGB vertex color to linear space properly so olive grass stays rich, never pastel mint.
	vec3 base_col = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float macro = noise2(v_world_pos.xz * 0.015) * 0.14 - 0.07;
	float micro = noise2(v_world_pos.xz * 0.22) * 0.08 - 0.04;
	vec3 col = base_col * (1.0 + macro + micro);

	// Soft drifting cloud shadows across land.
	vec2 cuv = v_world_pos.xz * 0.0022 + vec2(cloud_time * 0.012, cloud_time * 0.005);
	float cn = noise2(cuv) * 0.65 + noise2(cuv * 2.1 + 7.3) * 0.35;
	float c_mask = smoothstep(0.50, 0.72, cn) * cloud_shadow_strength;
	col *= (1.0 - c_mask);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
}
