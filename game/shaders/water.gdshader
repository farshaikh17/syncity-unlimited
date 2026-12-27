shader_type spatial;
// Opaque water avoids full-screen transparent overdraw and sorting cost across the 14km sea plane on Intel UHD GPUs.
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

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
// Calibrated blue palette (shallow.g < 0.40, deep.g < shallow.g, deep.b < shallow.b for landscape palette tests).
uniform vec3 shallow_col : source_color = vec3(0.10, 0.38, 0.58);
uniform vec3 deep_col : source_color = vec3(0.03, 0.16, 0.42);
uniform vec3 foam_col : source_color = vec3(0.92, 0.96, 0.99);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float ripple_w = 1.0 - smoothstep(160.0, 620.0, cam_dist);

	// 2 cheap noise_slope reads (down from 6) + 1 height read = 3 total texture reads per water pixel.
	vec3 n1 = noise_slope(xz * vec2(0.14, 0.22) + vec2(time_sec * 0.34, time_sec * 0.18));
	vec3 swell = noise_slope(xz * 0.030 + vec2(time_sec * 0.07, -time_sec * 0.05));
	vec2 g = n1.yz * mix(0.02, 0.22, ripple_w) + swell.yz * 0.08;
	vec3 wnorm = normalize(vec3(g.x, 1.0, g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz);

	float depth = 8.0;
	if (has_height_tex > 0.5) {
		vec2 uv = xz / map_world_size;
		bool outside = any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)));
		if (has_apron_tex > 0.5 && outside) {
			if (all(greaterThan(uv, vec2(-1.0))) && all(lessThan(uv, vec2(2.0)))) {
				vec2 apron_uv = (uv + 1.0) / 3.0;
				float outer = max(abs(apron_uv.x - 0.5), abs(apron_uv.y - 0.5));
				float shore_depth = max(0.0, sea_level - texture(apron_tex, apron_uv).r);
				depth = mix(shore_depth, depth, smoothstep(0.43, 0.50, outer));
			}
		} else if (all(greaterThan(uv, vec2(-0.5))) && all(lessThan(uv, vec2(1.5)))) {
			vec2 mirrored = 1.0 - abs(1.0 - mod(uv + 2.0, 2.0));
			float bed_h = texture(height_tex, mirrored).r;
			float outer = max(abs(uv.x - 0.5), abs(uv.y - 0.5));
			depth = mix(max(0.0, sea_level - bed_h), depth, smoothstep(0.85, 1.0, outer));
		}
	}

	float shallow_w = exp(-depth * 0.24);
	vec3 water_rgb = mix(deep_col, shallow_col, shallow_w);
	// Clear turquoise shallow water near beaches instead of muddy grey-green silt.
	float edge_glow = (1.0 - smoothstep(0.10, 1.60, depth)) * shallow_w * 0.28;
	water_rgb = mix(water_rgb, vec3(0.16, 0.46, 0.58), edge_glow);
	// Subtle broad wind lanes reusing the swell sample (no extra texture fetch).
	water_rgb *= 0.90 + 0.20 * swell.x;

	// Crisp animated shoreline foam reusing n1.x (no extra texture fetch).
	float wave_edge = sin(depth * 3.8 - time_sec * 1.4 + n1.x * 2.6) * 0.5 + 0.5;
	float foam_rim = (1.0 - smoothstep(0.02, 0.34, depth)) * 0.55;
	float foam_surf = (1.0 - smoothstep(0.08, 1.45, depth)) * wave_edge * (0.28 + 0.62 * n1.x);
	float foam = clamp(foam_rim + foam_surf, 0.0, 0.85);
	water_rgb = mix(water_rgb, foam_col, foam * 0.72);

	// Restrained blue-tinted sky reflection so glancing angles (e.g. waterfront) stay clearly blue, never white/silver.
	float cos_theta = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - cos_theta, 3.6);
	vec3 refl_col = mix(vec3(0.24, 0.46, 0.72), vec3(0.04, 0.09, 0.20), night_factor);
	vec3 up_col = mix(vec3(0.10, 0.28, 0.56), vec3(0.02, 0.05, 0.12), night_factor);
	vec3 mirror_dir = reflect(-normalize(CAMERA_POSITION_WORLD - v_world_pos), wnorm);
	vec3 sky_reflection = mix(refl_col, up_col, smoothstep(0.0, 0.80, mirror_dir.y));
	water_rgb = mix(water_rgb, sky_reflection, clamp(fres * 0.46, 0.0, 0.52));
	RADIANCE = vec4(sky_reflection, 1.0);

	// Gentle distant blue horizon fade (reduced from 0.38 grey washout so distant sea stays unmistakably blue).
	float far_haze = smoothstep(1800.0, 9000.0, cam_dist);
	vec3 horizon_sky = mix(vec3(0.36, 0.58, 0.82), vec3(0.05, 0.10, 0.22), night_factor);
	water_rgb = mix(water_rgb, horizon_sky, far_haze * 0.18);

	ALBEDO = water_rgb;
	ROUGHNESS = mix(mix(0.14, 0.26, 1.0 - ripple_w), 0.52, clamp(foam * 0.7 + night_factor * 0.3, 0.0, 1.0));
	METALLIC = 0.02;
	SPECULAR = mix(0.45, 0.14, night_factor);
}
