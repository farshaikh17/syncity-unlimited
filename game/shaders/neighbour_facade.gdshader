shader_type spatial;
render_mode cull_back, diffuse_lambert;

global uniform float sky_sun_elevation;

varying vec3 v_local;
varying flat vec4 v_dims;
varying flat float v_axis;
varying flat float v_roof;

void vertex() {
	v_local = VERTEX;
	v_dims = INSTANCE_CUSTOM;
	v_axis = step(abs(NORMAL.z), abs(NORMAL.x));
	v_roof = UV2.x;
}

void fragment() {
	vec3 wall = pow(COLOR.rgb, vec3(2.2));
	float seed = v_dims.w;
	float night = 1.0 - smoothstep(-0.08, 0.16, sky_sun_elevation);
	float lit = 0.0;
	if (v_roof > 0.5) {
		vec3 roof = mix(vec3(0.065, 0.072, 0.082), vec3(0.20, 0.088, 0.053), step(0.5, seed));
		if (v_dims.y > 15.0) {
			roof = mix(vec3(0.10, 0.11, 0.12), vec3(0.27, 0.25, 0.22), seed);
		}
		ALBEDO = roof;
	} else {
		float across = mix((v_local.x + 0.5) * v_dims.x, (v_local.z + 0.5) * v_dims.z, v_axis);
		vec2 metres = vec2(across, v_local.y * v_dims.y);
		vec2 cell = metres / vec2(2.8, 3.0);
		vec2 window = abs(fract(cell) - vec2(0.5, 0.58));
		vec2 px = min(fwidth(cell), vec2(0.15));
		float aperture = (1.0 - smoothstep(0.22 - px.x, 0.22 + px.x + 0.001, window.x)) *
			(1.0 - smoothstep(0.24 - px.y, 0.24 + px.y + 0.001, window.y));
		float detail = 1.0 - smoothstep(0.12, 0.50, max(fwidth(cell.x), fwidth(cell.y)));
		float covered = mix(0.21, aperture, detail);
		ALBEDO = mix(wall, vec3(0.025, 0.036, 0.049), covered * 0.85);
		float random = fract(sin(dot(floor(cell) + seed * 23.0, vec2(12.9898, 78.233))) * 43758.5453);
		lit = mix(0.21 * 0.23, aperture * step(0.77, random), detail) * night;
	}
	EMISSION = vec3(1.0, 0.58, 0.26) * lit * 0.65;
	ROUGHNESS = 0.82;
}
