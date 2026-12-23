shader_type spatial;
render_mode diffuse_burley;

// A flat tile that looks like a road with a deep hole in it. The eye ray is followed down into the hole, so its walls and
// floor shift with the camera like real depth, without cutting the land under the road.
uniform float tile_m = 8.0;
uniform float depth_m = 1.9;

varying vec3 v_at;
varying vec3 v_eye;
varying flat float v_seed;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1)) + v_seed) * 43758.5453);
}

float bumps(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How deep the ground is here, in metres. 0 outside the hole.
float dug(vec2 p) {
	float r = length(p * vec2(1.0, 1.12)) + (bumps(p * 1.1) - 0.5) * 1.3 + (bumps(p * 3.7) - 0.5) * 0.35;
	float edge = tile_m * 0.35;
	return depth_m * (1.0 - smoothstep(edge * 0.45, edge, r)) + (r < edge ? 0.16 : 0.0);
}

void vertex() {
	v_seed = fract(dot(MODEL_MATRIX[3].xz, vec2(0.071, 0.113))) * 50.0;
	v_at = VERTEX;
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	v_eye = VERTEX - cam;
}

void fragment() {
	vec3 ray = normalize(v_eye);
	vec2 p = v_at.xz;
	vec2 slide = ray.xz / max(-ray.y, 0.2);
	float low = 0.0;
	for (int i = 0; i < 14; i++) {
		if (low >= dug(p + slide * low)) {
			break;
		}
		low += depth_m / 13.0;
	}
	p += slide * low;
	float grain = bumps(p * 9.0);
	vec3 col;
	vec3 n = vec3(0.0, 1.0, 0.0);
	if (low <= 0.0) {
		float kerb = step(tile_m * 0.36, abs(p.y));
		col = mix(vec3(0.056, 0.052, 0.049), vec3(0.40, 0.37, 0.34), kerb) * (0.85 + 0.3 * grain);
		// Cracks run out from the hole.
		float a = atan(p.y, p.x) * 3.5 + bumps(p * 1.7) * 2.2;
		float crack = 1.0 - smoothstep(0.0, 0.10, abs(fract(a) - 0.5));
		col *= 1.0 - 0.75 * crack * (1.0 - smoothstep(tile_m * 0.34, tile_m * 0.47, length(p)));
	} else {
		float down = low / depth_m;
		col = mix(vec3(0.20, 0.17, 0.13), vec3(0.155, 0.095, 0.05), smoothstep(0.12, 0.35, down)) * (0.7 + 0.6 * grain);
		col = mix(col, vec3(0.045, 0.045, 0.05), 1.0 - smoothstep(0.06, 0.12, down)); // the broken edge of the road surface
		col *= mix(1.0, 0.42, down);
		float e = 0.25;
		n = normalize(vec3(dug(p + vec2(e, 0.0)) - dug(p - vec2(e, 0.0)), 2.0 * e, dug(p + vec2(0.0, e)) - dug(p - vec2(0.0, e))));
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
