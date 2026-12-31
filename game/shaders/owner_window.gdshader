shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// The lit panes of the owner buildings: the file's own pane colour by day, warm in some windows at night.
// Cheap on purpose: one hash, no textures.

global uniform float sky_sun_elevation;

// The pane colour comes from the model file (vertex colour); this only tints it.
uniform vec3 day_colour : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 glow_colour : source_color = vec3(1.0, 0.72, 0.38);
uniform float glow_energy = 0.55;

varying vec3 v_world;
varying vec2 v_id;

float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_id = MODEL_MATRIX[3].xz;
}

void fragment() {
	float night = smoothstep(0.10, -0.05, sky_sun_elevation);
	float r = h31(floor(v_world * vec3(0.8, 0.45, 0.8)));
	// Each building has its own share of lit windows; they come on one by one, each with its own strength and warm tone.
	float occ = mix(0.15, 0.50, h31(vec3(floor(v_id * 0.5), 3.7)));
	float lit = step(r, night * occ);
	float strength = mix(0.3, 1.0, h31(floor(v_world * 3.1)));
	vec3 tone = mix(vec3(1.0, 0.52, 0.18), vec3(1.0, 0.72, 0.36), h31(floor(v_world * 1.7)));
	ALBEDO = day_colour * COLOR.rgb;
	ROUGHNESS = 0.35;
	SPECULAR = 0.5;
	EMISSION = tone * glow_energy * lit * strength;
}
