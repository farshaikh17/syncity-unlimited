shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

global uniform float sky_cloud_time;
// 1 = high detail, 0 = cheapest path for integrated GPUs (Low/Medium).
global uniform float detail_level;
global uniform float season_dry;
global uniform float weather_wet;
global uniform float weather_snow;
global uniform float season_autumn;
global uniform float season_bare;
uniform float cloud_shadow_strength = 0.24;
uniform float sea_level = 0.0;
uniform float snow_on_peaks = 1.0; // 0 for warm regions: their hills never hold snow
// The region map draws with this same shader at a smaller scale, so land looks alike there and inside a city.
uniform float map_metres = 1.0; // metres of ground per world unit across
uniform float map_height = 1.0; // world units of height per metre
uniform float map_mode = 0.0;

// Lightweight CC0 albedo maps (ambientCG, credited in assets/CREDITS.md) gated by distance and surface weight
// so integrated GPUs (Intel UHD) only fetch the texture actually visible on each pixel.
uniform sampler2D grass_lush_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D soil_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D rock_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;

// Natural sunlit meadow-olive grass, warm loamy soil, golden beach sand, and weathered rock
// (col_grass_lush.g stays < 0.45 for MapView and landscape palette tests).
uniform vec3 col_grass_lush : source_color = vec3(0.18, 0.31, 0.09);
uniform vec3 col_grass_fresh : source_color = vec3(0.27, 0.39, 0.13);
uniform vec3 col_grass_dry : source_color = vec3(0.36, 0.40, 0.17);
uniform vec3 col_soil : source_color = vec3(0.29, 0.21, 0.13);
uniform vec3 col_sand : source_color = vec3(0.62, 0.54, 0.39);
uniform vec3 col_rock : source_color = vec3(0.37, 0.36, 0.34);

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying float v_forest;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_forest = COLOR.a;
}

void fragment() {
	vec2 xz = v_world_pos.xz * map_metres;
	float ground_y = v_world_pos.y / map_height;
	float rel_h = ground_y - sea_level;
	vec3 wn = normalize(v_world_norm);
	// Heights are drawn taller than they are on the region map; slopes are judged at their true steepness.
	wn = normalize(vec3(wn.x, wn.y * map_metres * map_height, wn.z));
	float slope = clamp(1.0 - max(wn.y, 0.0), 0.0, 1.0);
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos) * map_metres;

	// 4 cheap value-noise reads drive broad fields, meadow patches, organic soil/beach edges, and micro breakup
	// at every distance without tiling or heavy anisotropic fetches.
	float n_field = noise2(xz * 0.0022 + vec2(11.7, -6.3));
	float n_macro = noise2(xz * 0.0125 + vec2(5.3, 2.9));
	float n_patch = noise2(xz * 0.058 + vec2(31.0, -17.0));
	float n_fine = noise2(xz * 0.24 + vec2(-13.4, 22.8));

	// 1) Grass: natural warm sunlit olive-meadow green with shaded woodland hollows and dry golden-olive crests.
	float damp = 1.0 - smoothstep(1.2, 6.0, rel_h);
	float fresh_w = smoothstep(0.24, 0.72, n_field * 0.42 + n_macro * 0.36 + n_patch * 0.22 - damp * 0.16);
	vec3 col = mix(col_grass_lush, col_grass_fresh, fresh_w);

	// Warm sunlit meadow sweeps and subtle earthy grass variation so hills and flats never look airbrushed.
	float meadow_w = smoothstep(0.48, 0.80, n_field * 0.46 + n_macro * 0.36 + n_patch * 0.18) * 0.48;
	col = mix(col, col_grass_dry, meadow_w * (1.0 - damp * 0.55));
	float forest_hollow = smoothstep(0.50, 0.84, (1.0 - n_field) * 0.55 + (1.0 - n_macro) * 0.45);
	col *= mix(1.0, 0.76, forest_hollow * 0.78);

	// Big fields outside the city: woodland floor, dry ochre meadow and bare earth, 300 to 1,200 m across, so the land is never one even colour.
	float n_big = noise2(xz * 0.00085 + vec2(-3.1, 8.4));
	float n_mid = noise2(xz * 0.0031 + vec2(17.2, 4.6));
	col = mix(col, col_grass_dry * vec3(1.02, 0.96, 0.82), smoothstep(0.56, 0.80, n_big * 0.7 + n_mid * 0.3) * 0.62 * (1.0 - damp * 0.5));
	col *= mix(1.0, 0.70, smoothstep(0.52, 0.78, noise2(xz * 0.0019 + vec2(2.2, -9.1))) * 0.6);
	float field_soil = smoothstep(0.74, 0.86, n_big * 0.55 + n_mid * 0.45) * 0.5;

	// Multi-scale tonal breakup + subtle slope relief shading so contours read naturally up close and from far away.
	float field_var = 0.76 + 0.34 * (n_field * 0.34 + n_macro * 0.32 + n_patch * 0.20 + n_fine * 0.14);
	float relief_shade = mix(1.0, 0.80, smoothstep(0.03, 0.28, slope));
	col *= field_var * relief_shade;

	float rough = mix(0.86, 0.95, n_patch * 0.6 + n_fine * 0.4);

	// Distance fade for close/mid photo grain (skips photo fetches completely on distant hills and horizon skirt).
	float tex_fade = 1.0 - smoothstep(250.0, 700.0, cam_dist);

	// 2) Soil: warm loamy earth on banks, hillside shoulders, and scattered natural earth patches.
	float slope_soil = smoothstep(0.08, 0.24, slope + (n_patch - 0.5) * 0.09) * (1.0 - smoothstep(0.34, 0.50, slope));
	float earth_patch = smoothstep(0.74, 0.89, n_macro * 0.52 + n_patch * 0.48) * smoothstep(2.0, 9.0, rel_h) * 0.38;
	float soil_w = clamp(max(max(slope_soil * 0.82, earth_patch), field_soil), 0.0, 0.86);

	// 3) Rock faces on steep cliffs and high peaks.
	float rock_w = clamp(max(
		smoothstep(0.28, 0.46, slope + (n_patch - 0.5) * 0.08),
		smoothstep(34.0, 52.0, rel_h + n_macro * 14.0 + (n_patch - 0.5) * 6.0)
	), 0.0, 1.0);

	// 4) Sandy shoreline: organic beach width modulated by macro/patch/fine noise + crisp wet-sand rim at sea level.
	float beach_top = 1.05 + n_field * 0.50 + n_macro * 0.52 + (n_patch - 0.5) * 0.42 + (n_fine - 0.5) * 0.24;
	float sand_w = clamp((1.0 - smoothstep(0.45, beach_top, rel_h)) * (1.0 - rock_w * 0.82), 0.0, 1.0);
	float wet_w = clamp(1.0 - smoothstep(-0.08, 0.52 + n_patch * 0.22 + (n_fine - 0.5) * 0.12, rel_h), 0.0, 1.0);

	// The real grass photo gives the colour variation at every distance: two scales, mixed by a field noise so that no repeat shows.
	// Far away the mip levels average it out, so distant land keeps the photo's natural colour without any extra work.
	if (sand_w < 0.92 && rock_w < 0.92) {
		vec3 g_avg = max(textureLod(grass_lush_tex, vec2(0.5), 10.0).rgb, vec3(0.02));
		vec3 g_a = texture(grass_lush_tex, xz * 0.0105 + vec2(n_macro - 0.5, n_field - 0.5) * 0.10).rgb;
		vec3 g_norm = g_a / g_avg;
		if (detail_level > 0.5) {
			vec3 g_b = texture(grass_lush_tex, xz.yx * 0.0027 + vec2(0.37, 0.61)).rgb;
			g_norm = mix(g_norm, g_b / g_avg, smoothstep(0.30, 0.70, n_field));
		}
		float g_luma = dot(g_a, vec3(0.299, 0.587, 0.114));
		col *= mix(vec3(1.0), clamp(g_norm, vec3(0.55), vec3(1.55)), 0.62);
		float close_w = 1.0 - smoothstep(60.0, 260.0, cam_dist);
		rough = clamp(rough + (0.20 - g_luma) * 0.24 * close_w, 0.78, 0.96);
	}

	// Apply textured loamy soil with warm clay/humus variation.
	if (soil_w > 0.01) {
		vec3 soil_c = mix(col_soil * vec3(0.76, 0.72, 0.68), col_soil * vec3(1.22, 1.15, 1.06), n_patch * 0.58 + n_fine * 0.42);
		{
			vec3 s_raw = texture(soil_tex, xz * 0.16 + (n_macro - 0.5) * 0.08).rgb;
			float s_luma = dot(s_raw, vec3(0.299, 0.587, 0.114));
			soil_c *= clamp(0.64 + (s_luma / 0.24) * 0.46, 0.66, 1.32);
		}
		col = mix(col, soil_c, soil_w);
		rough = mix(rough, 0.93, soil_w);
	}

	// Bare rock: the cliff photo at two sizes, so it shows its layers up close and from far off.
	vec3 bent = vec3(0.0);
	if (rock_w > 0.01) {
		vec2 near_uv = xz * 0.045 + vec2(0.0, ground_y * 0.02);
		vec2 far_uv = xz * 0.0052 + vec2(n_macro, n_field) * 0.08;
		vec3 r_near = texture(rock_tex, near_uv).rgb;
		vec3 r_far = texture(rock_tex, far_uv).rgb;
		vec3 r_col = mix(r_near, r_far, smoothstep(120.0, 600.0, cam_dist)) * (1.15 + (n_patch - 0.5) * 0.35);
		col = mix(col, r_col, rock_w);
		rough = mix(rough, 0.84, rock_w);
		vec3 tilt = mix(texture(rock_normal_tex, near_uv).rgb, texture(rock_normal_tex, far_uv).rgb, smoothstep(120.0, 600.0, cam_dist)) * 2.0 - 1.0;
		bent = vec3(tilt.x, 0.0, -tilt.y) * rock_w * 0.9;
	}

	// Snow lies on the high ground, thinner where it is too steep to hold.
	float peak_w = smoothstep(50.0, 64.0, rel_h + (n_macro - 0.5) * 22.0 + (n_patch - 0.5) * 8.0) * (1.0 - 0.75 * smoothstep(0.34, 0.62, slope)) * snow_on_peaks;
	if (peak_w > 0.01) {
		col = mix(col, texture(snow_tex, xz * 0.008).rgb * 0.92, peak_w);
		rough = mix(rough, 0.72, peak_w);
		bent *= 1.0 - peak_w * 0.8;
	}

	// Apply textured natural beach sand (dry sunlit cream-gold -> damp warm tan -> glossy dark wet shore).
	if (sand_w > 0.01) {
		vec3 sand_dry = col_sand * (0.84 + n_patch * 0.22 + (n_fine - 0.5) * 0.14);
		vec3 sand_wet = col_sand * vec3(0.48, 0.44, 0.38) * (0.88 + n_fine * 0.18);
		vec3 sand_c = mix(sand_dry, sand_wet, wet_w);
		if (tex_fade > 0.01) {
			vec3 sd_raw = texture(sand_tex, xz * 0.16 + vec2(n_macro, n_patch) * 0.07).rgb;
			float sd_luma = dot(sd_raw, vec3(0.299, 0.587, 0.114));
			sand_c *= mix(1.0, clamp(0.68 + (sd_luma / 0.46) * 0.44, 0.70, 1.28), tex_fade);
		}
		// Subtle wind-ripple modulation across dry beach flats.
		float ripple = sin(xz.x * 1.6 + xz.y * 1.1 + n_patch * 4.5) * 0.032 * (1.0 - wet_w) * tex_fade;
		sand_c *= (1.0 + ripple);
		col = mix(col, sand_c, sand_w);
		rough = mix(rough, mix(0.88, 0.24, wet_w * smoothstep(-0.25, 0.02, rel_h)), sand_w);
	}

	// 5) Seasons stay natural and cohesive (autumn shifts toward warm olive-ochre, never muddy brown).
	float non_mineral = (1.0 - rock_w) * (1.0 - sand_w);
	col = mix(col, vec3(0.18, 0.26, 0.12), season_bare * 0.18 * non_mineral);
	col = mix(col, vec3(0.32, 0.31, 0.12), season_autumn * (0.14 + 0.18 * meadow_w + 0.08 * n_macro) * non_mineral);
	col = mix(col, vec3(0.32, 0.36, 0.14), season_dry * (0.12 + 0.22 * n_macro) * non_mineral);

	// Rain darkening & patchy snow on flat land.
	col *= 1.0 - 0.22 * weather_wet;
	rough = mix(rough, 0.42, weather_wet * 0.55);
	float snow_w = weather_snow * (1.0 - smoothstep(0.12, 0.42, slope)) * smoothstep(-0.1, 0.35, rel_h) * (0.45 + 0.38 * smoothstep(0.3, 0.7, n_patch));
	col = mix(col, vec3(0.82, 0.86, 0.90), clamp(snow_w, 0.0, 1.0));
	rough = mix(rough, 0.74, clamp(snow_w, 0.0, 1.0));

	// Soft drifting cloud shadows (1 noise fetch; skipped when disabled or overcast).
	if (cloud_shadow_strength > 0.01) {
		vec2 cuv = xz * 0.0020 + vec2(sky_cloud_time * 0.012, sky_cloud_time * 0.005);
		float cn = noise2(cuv);
		float c_mask = smoothstep(0.50, 0.74, cn) * cloud_shadow_strength;
		col *= (1.0 - c_mask);
	}

	if (map_mode > 0.5) {
		// Seen from the region map: woodland floor under the forests and deeper colour under the sea.
		col = mix(col, col * vec3(0.62, 0.76, 0.66), smoothstep(0.2, 0.8, v_forest));
		col = mix(col, vec3(0.04, 0.17, 0.31), clamp(-rel_h / 5.0, 0.0, 1.0));
	}

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(rough, 0.22, 1.0);
	METALLIC = 0.0;
	if (dot(bent, bent) > 0.0001) {
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(normalize(v_world_norm) + bent), 0.0)).xyz);
	}
}
