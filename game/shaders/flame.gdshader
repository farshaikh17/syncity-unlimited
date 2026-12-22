shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, shadows_disabled, unshaded;

// INSTANCE_CUSTOM: x = phase 0..1, y = unused, z = size in meters, w = rise in meters
varying float v_life;
varying float v_seed;

void vertex() {
	float t = fract(TIME / 1.15 + INSTANCE_CUSTOM.x);
	v_life = t;
	v_seed = INSTANCE_CUSTOM.x * 37.0;
	vec3 centre = MODEL_MATRIX[3].xyz;
	centre.y += INSTANCE_CUSTOM.w * t;
	centre.x += sin(TIME * 3.0 + v_seed) * 0.25 * t;
	float size = INSTANCE_CUSTOM.z * mix(1.0, 0.45, t);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 world = centre + (right * VERTEX.x + vec3(0.0, 1.0, 0.0) * VERTEX.y * 1.5) * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float wobble = sin(p.y * 7.0 + TIME * 9.0 + v_seed) * 0.16 + sin(p.y * 13.0 - TIME * 14.0 + v_seed * 2.0) * 0.08;
	float width = mix(0.18, 0.85, smoothstep(-1.0, 0.8, p.y));
	float mask = 1.0 - smoothstep(width * 0.35, width, abs(p.x + wobble * (1.0 - p.y) * 0.6));
	mask *= smoothstep(-1.0, -0.4, p.y) * (1.0 - smoothstep(0.6, 1.0, p.y));
	float heat = mask * (1.0 - v_life);
	ALBEDO = mix(vec3(0.95, 0.20, 0.03), vec3(1.0, 0.78, 0.30), smoothstep(0.25, 0.9, heat)) * 1.8;
	ALPHA = mask * smoothstep(0.0, 0.12, v_life) * (1.0 - v_life);
}
