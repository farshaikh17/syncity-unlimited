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
// Natural coastal harbour slate-teal palette (shallow.g < 0.40, deep.g < shallow.g, deep.b < shallow.b for landscape palette tests).
uniform vec3 shallow_col : source_color = vec3(0.10, 0.42, 0.41);
uniform vec3 deep_col : source_color = vec3(0.03, 0.21, 0.29);
uniform vec3 foam_col : source_color = vec3(0.86, 0.90, 0.92);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float ripple_w = 1.0 - smoothstep(140.0, 580.0, cam_dist);

	// 2 cheap noise_slope reads + 1 height read = 3 total texture reads per water pixel (Intel UHD friendly).
	// Tighter cross-ripples give crisp natural water texture up close while broad swell lanes read cleanly from afar.
	vec3 n1 = noise_slope(xz * vec2(0.46, 0.66) + vec2(time_sec * 0.38, time_sec * 0.22));
	vec3 swell = noise_slope(xz * vec2(0.068, 0.052) + vec2(time_sec * 0.09, -time_sec * 0.06));
	vec2 g = n1.yz * mix(0.04, 0.24, ripple_w) + swell.yz * 0.10;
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

	// Smooth coastal depth gradient: warm sandy-teal shallows right off the beach transitioning into deep harbour slate-blue.
	float shallow_w = exp(-depth * 0.28);
	vec3 water_rgb = mix(deep_col, shallow_col, shallow_w);
	float sandy_shallow = (1.0 - smoothstep(0.05, 1.35, depth)) * 0.34;
	water_rgb = mix(water_rgb, vec3(0.22, 0.39, 0.38), sandy_shallow);
	// Subtle broad wind lanes and wave troughs reusing the swell sample (no extra texture fetch).
	water_rgb *= 0.88 + 0.22 * swell.x;

	// Delicate, crisp shoreline foam edge (tight to the water's edge, never wide blurry white bands).
	float wave_edge = sin(depth * 8.5 - time_sec * 1.6 + n1.x * 3.6 + swell.x * 2.0) * 0.5 + 0.5;
	float foam_rim = (1.0 - smoothstep(0.01, 0.14, depth)) * (0.42 + 0.32 * n1.x);
	float foam_lace = (1.0 - smoothstep(0.05, 0.42, depth)) * smoothstep(0.62, 0.92, wave_edge * (0.45 + 0.55 * n1.x)) * 0.34;
	float foam = clamp(foam_rim + foam_lace, 0.0, 0.65);
	water_rgb = mix(water_rgb, foam_col, foam * 0.60);

	// Natural muted sky Fresnel reflection (soft coastal blue-grey at glancing angles, deeper slate straight down).
	float cos_theta = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - cos_theta, 3.8);
	vec3 refl_col = mix(vec3(0.32, 0.48, 0.62), vec3(0.06, 0.07, 0.09), night_factor);
	vec3 up_col = mix(vec3(0.11, 0.24, 0.36), vec3(0.025, 0.030, 0.040), night_factor);
	vec3 mirror_dir = reflect(-normalize(CAMERA_POSITION_WORLD - v_world_pos), wnorm);
	vec3 sky_reflection = mix(refl_col, up_col, smoothstep(0.0, 0.80, mirror_dir.y));
	water_rgb = mix(water_rgb, sky_reflection, clamp(fres * 0.44, 0.0, 0.48));
	RADIANCE = vec4(sky_reflection, 1.0);

	// Gentle distant atmospheric horizon blend so far ocean stays natural slate-blue.
	float far_haze = smoothstep(1800.0, 9000.0, cam_dist);
	vec3 horizon_sky = mix(vec3(0.38, 0.54, 0.68), vec3(0.07, 0.075, 0.09), night_factor);
	water_rgb = mix(water_rgb, horizon_sky, far_haze * 0.20);

	// At night the sea turns a calm dark grey-green instead of strong blue.
	water_rgb = mix(water_rgb, vec3(dot(water_rgb, vec3(0.33))) * vec3(0.80, 0.95, 1.0), night_factor * 0.55);
	ALBEDO = water_rgb;
	// Subtle roughness variation across wave ripples for crisp morning sun sparkle.
	float base_rough = mix(0.13, 0.24, 1.0 - ripple_w) + (0.5 - n1.x) * 0.05 * ripple_w;
	ROUGHNESS = clamp(mix(base_rough, 0.56, clamp(foam * 0.75 + night_factor * 0.25, 0.0, 1.0)), 0.08, 0.80);
	METALLIC = 0.02;
	SPECULAR = mix(0.48, 0.14, night_factor);
}
