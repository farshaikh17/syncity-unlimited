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

// Single CC0 grass albedo texture (ambientCG Grass005, credited in assets/CREDITS.md) for close-up blade detail.
// Drops 12 other texture bindings, 5 normal maps, 3 roughness maps and all anisotropic fetches for Intel UHD speed.
uniform sampler2D grass_lush_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;

// Palette uniforms (kept for MapView and tests; col_grass_lush.g stays < 0.45).
uniform vec3 col_grass_lush : source_color = vec3(0.14, 0.34, 0.08);
uniform vec3 col_grass_fresh : source_color = vec3(0.20, 0.43, 0.11);
uniform vec3 col_grass_dry : source_color = vec3(0.28, 0.40, 0.12);
uniform vec3 col_soil : source_color = vec3(0.28, 0.22, 0.14);
uniform vec3 col_sand : source_color = vec3(0.54, 0.46, 0.32);
uniform vec3 col_rock : source_color = vec3(0.35, 0.36, 0.37);

varying vec3 v_world_pos;
varying vec3 v_world_norm;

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

	// 3 cheap value-noise reads drive all broad fields, meadows, forest hollows, shoreline break-up and snow.
	// Down from ~24-28 texture fetches/pixel (with anisotropic filtering) to 3-5 bilinear fetches/pixel.
	float n_field = noise2(xz * 0.0020 + vec2(11.7, -6.3));
	float n_macro = noise2(xz * 0.0115 + vec2(5.3, 2.9));
	float n_patch = noise2(xz * 0.056 + vec2(31.0, -17.0));

	// 1) Grass palette: clearly green across meadows, fields, and shaded woodland hollows.
	float damp = 1.0 - smoothstep(1.0, 5.5, rel_h);
	float fresh_w = smoothstep(0.26, 0.70, n_field * 0.44 + n_macro * 0.38 + n_patch * 0.22 - damp * 0.14);
	vec3 col = mix(col_grass_lush, col_grass_fresh, fresh_w);

	// Distinct sunlit meadow bands & darker forest-floor hollows so open land never reads as one flat plain.
	float meadow_w = smoothstep(0.56, 0.80, n_field * 0.50 + n_macro * 0.35 + n_patch * 0.15) * 0.36;
	col = mix(col, col_grass_dry, meadow_w * (1.0 - damp * 0.65));
	float forest_hollow = smoothstep(0.55, 0.84, (1.0 - n_field) * 0.60 + (1.0 - n_macro) * 0.40);
	col *= mix(1.0, 0.78, forest_hollow * 0.75);

	// Macro tonal variation + subtle relief boost from slope so hills read clearly at every distance.
	float field_var = 0.80 + 0.36 * (n_field * 0.42 + n_macro * 0.38 + n_patch * 0.20);
	float relief_shade = mix(1.0, 0.80, smoothstep(0.04, 0.30, slope));
	col *= field_var * relief_shade;

	// Close/mid photo grain (faded out by 420m so distant terrain and horizon skirt skip the photo fetch completely).
	float tex_fade = 1.0 - smoothstep(140.0, 420.0, cam_dist);
	if (tex_fade > 0.01) {
		// Single non-anisotropic sample; macro noise breaks up tiling without a second rotated fetch.
		vec3 g_raw = texture(grass_lush_tex, xz * 0.125 + (n_macro - 0.5) * 0.08).rgb;
		float g_luma = dot(g_raw, vec3(0.299, 0.587, 0.114));
		float grain = mix(1.0, clamp(0.68 + (g_luma / 0.18) * 0.32, 0.72, 1.24), tex_fade);
		col *= grain;
	}

	float rough = 0.90;

	// 2) Subtle earth on steep banks & occasional small patches (kept modest so hills stay green, not dusty brown).
	float soil_w = smoothstep(0.14, 0.30, slope) * (1.0 - smoothstep(0.34, 0.48, slope)) * 0.65;
	soil_w = clamp(soil_w, 0.0, 0.65);
	col = mix(col, col_soil * (0.86 + n_patch * 0.24), soil_w);

	// 3) Clean rock faces on steep cliffs and high peaks.
	float rock_w = clamp(max(
		smoothstep(0.28, 0.46, slope + (n_patch - 0.5) * 0.08),
		smoothstep(58.0, 78.0, rel_h + n_macro * 8.0)
	), 0.0, 1.0);
	float strata = sin(v_world_pos.y * 0.85 + n_macro * 2.0) * 0.08;
	col = mix(col, col_rock * (0.88 + strata + n_patch * 0.18), rock_w);
	rough = mix(rough, 0.82, rock_w);

	// 4) Clear sandy shoreline with a crisp darker wet rim at sea level.
	float sand_w = clamp((1.0 - smoothstep(0.45, 1.35 + n_macro * 0.50, rel_h)) * (1.0 - rock_w * 0.78), 0.0, 1.0);
	float wet_w = clamp(1.0 - smoothstep(-0.05, 0.65 + n_patch * 0.20, rel_h), 0.0, 1.0);
	vec3 sand_c = mix(col_sand, col_sand * vec3(0.50, 0.47, 0.42), wet_w) * (0.90 + n_patch * 0.16);
	col = mix(col, sand_c, sand_w);
	rough = mix(rough, mix(0.86, 0.28, wet_w * smoothstep(-0.25, 0.0, rel_h)), sand_w);

	// 5) Seasons stay clearly green except snow (autumn is gently warmer olive-gold, never brown mud or pale straw).
	float non_mineral = (1.0 - rock_w) * (1.0 - sand_w);
	// Bare (late winter / early spring): soft cool sage tint, still green.
	col = mix(col, vec3(0.14, 0.25, 0.10), season_bare * 0.18 * non_mineral);
	// Autumn: gentle warm golden-olive on meadow patches, keeping the base green.
	col = mix(col, vec3(0.28, 0.30, 0.09), season_autumn * (0.12 + 0.16 * meadow_w + 0.08 * n_macro) * non_mineral);
	// Summer dry: sunlit warm lime-olive on dry patches, never bleached beige.
	col = mix(col, vec3(0.27, 0.35, 0.10), season_dry * (0.10 + 0.24 * n_macro) * non_mineral);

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

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(rough, 0.22, 1.0);
	METALLIC = 0.0;
}
