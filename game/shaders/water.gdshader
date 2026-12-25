shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

uniform float time_sec = 0.0;
uniform float sea_level = 0.0;
uniform vec2 map_world_size = vec2(1024.0, 1024.0);
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform float has_height_tex = 0.0;
// Real land around the map (the plots next door), covering one map width on every side. Used outside the map when set.
uniform sampler2D apron_tex : filter_linear, repeat_disable;
uniform float has_apron_tex = 0.0;
uniform float night_factor = 0.0;
uniform vec3 shallow_col : source_color = vec3(0.14, 0.38, 0.44);
uniform vec3 deep_col : source_color = vec3(0.06, 0.16, 0.28);
uniform vec3 foam_col : source_color = vec3(0.92, 0.95, 0.96);

varying vec3 v_world_pos;

vec2 wave_grad(vec2 p) {
	return (noise_slope(p).yz * 0.70 + noise_slope(p * 2.05 + 3.7).yz * 0.42) * 0.62;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos) * 1.303 / abs(PROJECTION_MATRIX[1][1]);
	float wave_atten = 1.0 - smoothstep(220.0, 1400.0, cam_dist);

	// Two crossing sets of ripples a few metres long, on a slow swell. Ripples fade with distance, before they start to sparkle.
	float ripple = 1.0 - smoothstep(90.0, 420.0, cam_dist);
	vec2 g1 = wave_grad(xz * vec2(0.17, 0.26) + vec2(time_sec * 0.42, time_sec * 0.21));
	vec2 g2 = wave_grad(xz * vec2(0.33, 0.21) + vec2(-time_sec * 0.31, time_sec * 0.38));
	vec2 swell = wave_grad(xz * 0.040 + vec2(time_sec * 0.10, -time_sec * 0.07));
	vec2 g = (g1 + g2) * mix(0.03, 0.30, ripple) + swell * mix(0.02, 0.07, wave_atten);
	vec3 wnorm = normalize(vec3(g.x, 1.0, g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz);

	float depth = 7.0;
	if (has_height_tex > 0.5) {
		vec2 uv = xz / map_world_size;
		// The land around the map is the map mirrored at its edges, so its shores are found the same way.
		bool outside = any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)));
		if (has_apron_tex > 0.5 && outside) {
			if (all(greaterThan(uv, vec2(-1.0))) && all(lessThan(uv, vec2(2.0)))) {
				depth = max(0.0, sea_level - texture(apron_tex, (uv + 1.0) / 3.0).r);
			}
		} else if (all(greaterThan(uv, vec2(-0.5))) && all(lessThan(uv, vec2(1.5)))) {
			vec2 mirrored = 1.0 - abs(1.0 - mod(uv + 2.0, 2.0));
			float bed_h = texture(height_tex, mirrored).r;
			depth = max(0.0, sea_level - bed_h);
		}
	}

	float shallow_w = exp(-depth * 0.22);
	vec3 water_rgb = mix(deep_col, shallow_col, shallow_w);
	// Warm coastal sand transmission in shallow surf; clear channel further out.
	float silt = (1.0 - smoothstep(0.12, 1.80, depth)) * (0.16 + 0.18 * shallow_w);
	water_rgb = mix(water_rgb, vec3(0.24, 0.36, 0.33), silt);
	// Wide lighter and darker lanes, as wind draws them on a lake or a bay. They show from every height.
	water_rgb *= 0.88 + 0.26 * noise2(xz * vec2(0.0045, 0.011) + vec2(time_sec * 0.004, 0.0));

	// Multi-frequency organic shoreline surf and foam trails
	float foam_noise = noise2(xz * 0.18 + vec2(time_sec * 0.20, -time_sec * 0.15));
	float wave_edge1 = sin(depth * 4.2 - time_sec * 1.5 + foam_noise * 2.8) * 0.5 + 0.5;
	float wave_edge2 = cos(depth * 2.4 - time_sec * 0.8 + foam_noise * 1.6) * 0.5 + 0.5;
	float surf = max(wave_edge1, wave_edge2 * 0.8);
	float foam_rim = (1.0 - smoothstep(0.02, 0.38, depth)) * 0.42;
	float foam_surf = (1.0 - smoothstep(0.08, 1.60, depth)) * surf * (0.35 + 0.65 * foam_noise);
	float foam = clamp(foam_rim + foam_surf, 0.0, 0.85);
	water_rgb = mix(water_rgb, foam_col, foam * 0.74);

	// Fresnel reflection from physical dielectric water (n = 1.333, F0 = 0.02)
	float cos_theta = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fres = 0.02 + 0.98 * pow(1.0 - cos_theta, 4.2);
	vec3 refl_col = mix(vec3(0.40, 0.54, 0.68), vec3(0.05, 0.10, 0.20), night_factor);
	vec3 up_col = mix(vec3(0.20, 0.36, 0.56), vec3(0.02, 0.04, 0.09), night_factor);
	vec3 mirror_dir = reflect(-normalize(CAMERA_POSITION_WORLD - v_world_pos), wnorm);
	vec3 sky_reflection = mix(refl_col, up_col, smoothstep(0.0, 0.85, mirror_dir.y));
	water_rgb = mix(water_rgb, sky_reflection, clamp(fres * 0.78, 0.0, 0.88));
	RADIANCE = vec4(sky_reflection, 1.0);

	// Far view aerial perspective / horizon haze fade so distant water blends naturally with sky
	float far_haze = smoothstep(1400.0, 8500.0, cam_dist);
	vec3 horizon_sky = mix(vec3(0.60, 0.72, 0.82), vec3(0.07, 0.12, 0.22), night_factor);
	water_rgb = mix(water_rgb, horizon_sky, far_haze * 0.38);

	ALBEDO = water_rgb;
	ROUGHNESS = mix(mix(0.10, 0.22, 1.0 - wave_atten), 0.52, clamp(foam * 0.7 + night_factor * 0.3, 0.0, 1.0));
	METALLIC = 0.02;
	SPECULAR = mix(0.55, 0.15, night_factor);
	ALPHA = clamp(0.72 + (1.0 - shallow_w) * 0.26 + foam * 0.18, 0.70, 0.98);
}
