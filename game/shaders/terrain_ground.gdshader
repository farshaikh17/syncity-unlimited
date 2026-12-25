shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

global uniform float sky_cloud_time;
// 1 = everything, 0 = fewer lookups, for slow graphics chips.
global uniform float detail_level;
global uniform float season_dry;
global uniform float weather_wet;
global uniform float weather_snow;
global uniform float season_autumn;
global uniform float season_bare;
uniform float cloud_shadow_strength = 0.24;
uniform float sea_level = 0.0;

// CC0 ground textures (ambientCG, credited in assets/CREDITS.md), bound by MapView.
uniform sampler2D grass_lush_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D grass_lush_norm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_lush_rough : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;

uniform sampler2D grass_dry_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D grass_dry_norm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_dry_rough : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;

uniform sampler2D soil_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D soil_norm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_rough : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;

uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D sand_norm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D gravel_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D gravel_norm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

// Keep legacy colour uniforms so MapView/tests can still override them; tint photo maps toward target linear albedo.
uniform vec3 col_grass_lush : source_color = vec3(0.18, 0.30, 0.11);
uniform vec3 col_grass_fresh : source_color = vec3(0.25, 0.36, 0.14);
uniform vec3 col_grass_dry : source_color = vec3(0.32, 0.33, 0.15);
uniform vec3 col_soil : source_color = vec3(0.29, 0.22, 0.15);
uniform vec3 col_sand : source_color = vec3(0.46, 0.40, 0.29);
uniform vec3 col_rock : source_color = vec3(0.34, 0.33, 0.31);

varying vec3 v_world_pos;
varying vec3 v_world_norm;

float fbm2(vec2 p) {
	if (detail_level < 0.5) {
		return noise2(p) * 0.87;
	}
	return noise2(p) * 0.58 + noise2(p * 2.07 + vec2(9.2, 4.7)) * 0.29;
}

// Rotated UV to hide repetition across large open fields.
vec2 rot_uv(vec2 uv) {
	const mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	return rot * uv;
}

// Dual-scale rotated blend to remove visible tiling squares at every zoom height.
vec3 sample_tiled_color(sampler2D tex, vec2 world_xz, float near_scale, float far_scale, float blend_w) {
	vec2 uv_near = world_xz * near_scale;
	vec2 uv_far = rot_uv(world_xz * far_scale) + vec2(0.37, 0.61);
	vec3 c_near = texture(tex, uv_near).rgb;
	vec3 c_far = texture(tex, uv_far).rgb;
	return mix(c_near, c_far, blend_w);
}

vec2 unpack_norm_xy(vec3 n_sample) {
	return n_sample.rg * 2.0 - 1.0;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float rel_h = v_world_pos.y - sea_level;
	vec3 wn = normalize(v_world_norm);
	float slope = clamp(1.0 - max(wn.y, 0.0), 0.0, 1.0);
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);

	// Multi-scale organic masks (fields -> meadows -> patches -> micro variation)
	float n_field = noise2(xz * 0.0016 + vec2(11.7, -6.3));
	float n_big = noise2(xz * 0.0042 + vec2(5.3, 2.9));
	float n_macro = fbm2(xz * 0.0155);
	float n_med = fbm2(xz * 0.072 + vec2(31.0, -17.0));
	vec3 s_fine = noise_slope(xz * 0.68);
	vec3 s_micro = vec3(0.5, 0.0, 0.0);
	if (detail_level > 0.5 && cam_dist < 180.0) {
		s_micro = noise_slope(xz * 2.8);
	}
	float n_fine = s_fine.x;
	float n_micro = s_micro.x;

	// Warp world coordinates gently for photo lookups so transitions and edges break up naturally.
	vec2 warp = (vec2(n_macro, n_med) - 0.5) * 3.0;
	vec2 tex_xz = xz + warp;
	float far_tile_w = clamp(0.32 + 0.36 * n_big + smoothstep(90.0, 480.0, cam_dist) * 0.28, 0.25, 0.85);
	float norm_fade = 1.0 - smoothstep(75.0, 340.0, cam_dist);

	// 1) Grass photo layers (grass_01 lush lawn + grass_02 coarser meadow)
	// Calibrated against linear averages of ambientCG Grass005 & Grass004 so ACES noon sun stays rich, never pale.
	vec3 g1_raw = sample_tiled_color(grass_lush_tex, tex_xz, 0.145, 0.036, far_tile_w);
	vec3 g2_raw = sample_tiled_color(grass_dry_tex, tex_xz, 0.118, 0.029, far_tile_w);

	// Normalise texture brightness toward col_grass_lush / col_grass_fresh while keeping full blade contrast.
	// Clamp denominators so very low blue averages in photo grass maps never amplify JPEG specks.
	vec3 g_lush = g1_raw * (col_grass_lush / vec3(0.132, 0.234, 0.055)) * vec3(0.92, 0.94, 1.04);
	g_lush = mix(g_lush, col_grass_lush * (0.55 + 0.90 * dot(g1_raw, vec3(0.299, 0.587, 0.114)) / 0.18), 0.20);
	vec3 g_fresh = g2_raw * (col_grass_fresh / vec3(0.118, 0.153, 0.055)) * vec3(0.92, 0.96, 1.04);
	g_fresh = mix(g_fresh, col_grass_fresh * (0.55 + 0.90 * dot(g2_raw, vec3(0.299, 0.587, 0.114)) / 0.14), 0.20);
	// Warm olive-meadow grass variation (restrained, never pale desert yellow).
	vec3 g_meadow = g2_raw * (col_grass_dry / vec3(0.118, 0.153, 0.055)) * vec3(0.86, 0.88, 0.82);

	float damp = 1.0 - smoothstep(1.0, 5.5, rel_h);
	float patch_mix = smoothstep(0.30, 0.66, n_big * 0.42 + n_macro * 0.38 + n_med * 0.25 - damp * 0.14);
	vec3 col = mix(g_lush, g_fresh, patch_mix);

	float meadow_w = smoothstep(0.49, 0.75, n_field * 0.35 + n_big * 0.35 + n_macro * 0.30) * 0.38 * (1.0 - damp * 0.7);
	meadow_w += smoothstep(20.0, 52.0, rel_h) * 0.14;
	meadow_w = clamp(meadow_w, 0.0, 0.40);
	col = mix(col, g_meadow, meadow_w);

	// Broad natural tonal variation so open countryside reads as fields, meadows, and shaded woodland hollows.
	float field_var = 0.68 + 0.48 * (n_field * 0.42 + n_big * 0.34 + n_macro * 0.24);
	float fine_var = 0.85 + (n_med - 0.5) * 0.28 + (n_fine - 0.5) * 0.22 + (n_micro - 0.5) * 0.14;
	col *= field_var * fine_var;

	float rough = mix(0.88, 0.96, patch_mix * 0.5 + meadow_w * 0.5);
	vec2 tex_nxy = vec2(0.0);
	if (norm_fade > 0.01) {
		float g1_r = texture(grass_lush_rough, tex_xz * 0.145).r;
		float g2_r = texture(grass_dry_rough, tex_xz * 0.118).r;
		rough = mix(rough, clamp(mix(g1_r, g2_r, patch_mix), 0.74, 0.98), norm_fade);
		vec2 g1_n = unpack_norm_xy(texture(grass_lush_norm, tex_xz * 0.145).rgb);
		vec2 g2_n = unpack_norm_xy(texture(grass_dry_norm, tex_xz * 0.118).rgb);
		tex_nxy = mix(g1_n, g2_n, patch_mix) * 1.05;
	}

	// 2) Earth / bare soil & forest floor patches (Ground037 tinted to rich dark loam, never bright chartreuse)
	float soil_w = smoothstep(0.05, 0.18, slope) * (1.0 - smoothstep(0.28, 0.45, slope)) * 0.90;
	float bare_patch = smoothstep(0.54, 0.73, n_med * 0.58 + n_macro * 0.42) * smoothstep(0.5, 2.2, rel_h) * 0.62;
	soil_w = clamp(max(soil_w, bare_patch), 0.0, 0.92);
	if (soil_w > 0.005) {
		vec3 s_raw = sample_tiled_color(soil_tex, tex_xz, 0.125, 0.032, far_tile_w);
		vec3 soil_c = s_raw * (col_soil / vec3(0.323, 0.297, 0.095)) * (0.82 + n_fine * 0.22);
		col = mix(col, soil_c, soil_w);
		float sr = 0.95;
		if (norm_fade > 0.01) {
			sr = clamp(texture(soil_rough, tex_xz * 0.125).r, 0.80, 0.99);
			vec2 sn = unpack_norm_xy(texture(soil_norm, tex_xz * 0.125).rgb) * 1.15;
			tex_nxy = mix(tex_nxy, sn, soil_w);
		}
		rough = mix(rough, sr, soil_w);
	}

	// 3) Rocky slopes, cliffs & scree using Gravel043 + horizontal strata (avoids masonry pattern of rock_01).
	float rock_w = smoothstep(0.30, 0.50, slope + (n_med - 0.5) * 0.09);
	rock_w = max(rock_w, smoothstep(60.0, 80.0, rel_h + n_macro * 8.0));
	rock_w = clamp(rock_w, 0.0, 1.0);
	if (rock_w > 0.005) {
		float strata = sin(v_world_pos.y * 1.15 + n_med * 2.5) * 0.10;
		vec3 r_raw = sample_tiled_color(gravel_tex, tex_xz, 0.11, 0.025, far_tile_w);
		vec3 rock_c = r_raw * (col_rock / vec3(0.148, 0.150, 0.138)) * (0.82 + strata + n_fine * 0.22);
		col = mix(col, rock_c, rock_w);
		if (norm_fade > 0.01) {
			vec2 rn = unpack_norm_xy(texture(gravel_norm, tex_xz * 0.11).rgb) * 1.15;
			tex_nxy = mix(tex_nxy, rn, rock_w);
		}
		rough = mix(rough, 0.84, rock_w);
	}

	// 4) Shoreline sand + crisp darker wet sand band right at sea level
	float sand_w = (1.0 - smoothstep(0.45, 1.35 + n_macro * 0.50, rel_h)) * (1.0 - rock_w * 0.78);
	sand_w = clamp(sand_w, 0.0, 1.0);
	if (sand_w > 0.005) {
		vec3 sa_raw = sample_tiled_color(sand_tex, tex_xz, 0.125, 0.032, far_tile_w);
		vec3 sand_c = sa_raw * (col_sand / vec3(0.337, 0.262, 0.157)) * (0.88 + n_fine * 0.16);
		float wet_w = clamp(1.0 - smoothstep(-0.05, 0.80 + n_med * 0.25, rel_h), 0.0, 1.0);
		vec3 wet_sand = sand_c * vec3(0.44, 0.41, 0.37);
		sand_c = mix(sand_c, wet_sand, wet_w);
		col = mix(col, sand_c, sand_w);
		if (norm_fade > 0.01) {
			vec2 san = unpack_norm_xy(texture(sand_norm, tex_xz * 0.125).rgb) * 0.55;
			tex_nxy = mix(tex_nxy, san, sand_w);
		}
		rough = mix(rough, mix(0.88, 0.24, wet_w * smoothstep(-0.25, 0.0, rel_h)), sand_w);
	}

	// 5) Distant countryside richness: deeper, slightly cooler-balanced green with macro patch variation (no pale wash-out).
	float dist_f = smoothstep(280.0, 1700.0, cam_dist);
	if (dist_f > 0.001) {
		float far_patch = 0.66 + 0.46 * (n_field * 0.55 + n_big * 0.45);
		vec3 far_green = mix(col_grass_lush * 0.80, col_grass_fresh * 0.88, smoothstep(0.28, 0.72, n_field * 0.50 + n_big * 0.50));
		far_green = mix(far_green, vec3(0.035, 0.056, 0.016), smoothstep(0.54, 0.84, n_big) * 0.38);
		far_green *= far_patch;
		float keep_shore = 1.0 - sand_w;
		col = mix(col, col * 0.78 + far_green * 0.26, dist_f * 0.56 * keep_shore);
	}

	// Seasons and weather: autumn ochre, dry straw patches, wet rain darkening, patchy snow.
	float non_mineral = (1.0 - rock_w) * (1.0 - sand_w);
	col = mix(col, vec3(0.11, 0.10, 0.04), season_bare * 0.34 * non_mineral);
	col = mix(col, vec3(0.20, 0.13, 0.04), season_autumn * 0.34 * non_mineral);
	col = mix(col, vec3(0.24, 0.18, 0.06), season_dry * (0.25 + 0.45 * n_med) * non_mineral);
	col *= 1.0 - 0.28 * weather_wet;
	rough = mix(rough, 0.35, weather_wet * 0.6);
	float snow_w = weather_snow * (1.0 - smoothstep(0.12, 0.42, slope)) * smoothstep(-0.1, 0.35, rel_h) * (0.42 + 0.4 * smoothstep(0.3, 0.7, n_med));
	col = mix(col, vec3(0.76, 0.80, 0.85), clamp(snow_w, 0.0, 1.0));
	rough = mix(rough, 0.72, clamp(snow_w, 0.0, 1.0));

	// Soft drifting cloud shadows across land
	vec2 cuv = xz * 0.0020 + vec2(sky_cloud_time * 0.012, sky_cloud_time * 0.005);
	float cn = noise2(cuv);
	if (detail_level > 0.5) {
		cn = cn * 0.65 + noise2(cuv * 2.1 + 7.3) * 0.35;
	}
	float c_mask = smoothstep(0.50, 0.72, cn) * cloud_shadow_strength;
	col *= (1.0 - c_mask);

	// World-space tangent normal combining CC0 photo normals (close/mid) and subtle macro slope bump.
	float macro_bump = mix(0.12, 0.24, max(rock_w, soil_w * 0.6));
	vec2 bump = (s_fine.yz + s_micro.yz * 0.5) * macro_bump + tex_nxy * norm_fade;
	vec3 tangent = normalize(vec3(1.0, 0.0, 0.0) - wn * wn.x);
	vec3 bitangent = normalize(cross(wn, tangent));
	vec3 final_wn = normalize(wn + tangent * bump.x + bitangent * bump.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(final_wn, 0.0)).xyz);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(rough, 0.18, 1.0);
	METALLIC = 0.0;
}
