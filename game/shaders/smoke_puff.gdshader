shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;

// INSTANCE_CUSTOM: x = phase 0..1, y = darkness 0..1, z = size scale, w = rise in meters
uniform float cycle_seconds = 11.0;
uniform vec2 wind = vec2(1.0, 0.35);
// Seconds of smoking so far: stands still while the game is paused.
uniform float smoke_time = 0.0;

varying float v_life;
varying float v_dark;
varying float v_seed;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	float t = fract(smoke_time / cycle_seconds + INSTANCE_CUSTOM.x);
	v_life = t;
	v_dark = INSTANCE_CUSTOM.y;
	v_seed = INSTANCE_CUSTOM.x * 37.0;
	float size = mix(1.6, 9.0, sqrt(t)) * INSTANCE_CUSTOM.z;
	vec3 centre = MODEL_MATRIX[3].xyz;
	centre.y += INSTANCE_CUSTOM.w * pow(t, 0.75);
	centre.xz += wind * INSTANCE_CUSTOM.w * 0.9 * t * t;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = centre + (right * VERTEX.x + up * VERTEX.y) * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = noise2(p * 2.6 + v_seed) * 0.55 + noise2(p * 6.0 + v_seed) * 0.2;
	float mask = 1.0 - smoothstep(0.30, 0.95, length(p) + edge * 0.6);
	float fade = smoothstep(0.0, 0.06, v_life) * (1.0 - smoothstep(0.35, 1.0, v_life));
	ALBEDO = mix(vec3(0.66, 0.67, 0.68), vec3(0.20, 0.19, 0.18), v_dark) * (0.85 + edge * 0.3);
	ROUGHNESS = 1.0;
	ALPHA = mask * fade * 0.55;
}
