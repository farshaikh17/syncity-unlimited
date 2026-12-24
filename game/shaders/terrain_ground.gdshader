shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

global uniform float sky_cloud_time;
global uniform float detail_level;
global uniform float season_dry;
global uniform float weather_wet;
global uniform float weather_snow;
global uniform float season_autumn;
global uniform float season_bare;
uniform float cloud_shadow_strength = 0.24;
uniform float sea_level = 0.0;

// CC0 ground textures (ambientCG, V3-720), tiled over the terrain by world position so the
// ground reads as grass, soil and bare patches instead of one flat plastic colour.
// grass_01 / grass_02 = Grass 005 / Grass 004, soil_01 = Ground 037, sand_01 = Ground 054, rock_01 = Rock 064.
uniform sampler2D tex_grass_lush : hint_albedo, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_grass_fresh : hint_albedo, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_grass_dry : hint_albedo, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_soil : hint_albedo, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_sand : hint_albedo, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rock : hint_albedo, filter_linear_mipmap, repeat_enable;

// Old colour uniforms kept as season/fallback tints.
uniform vec3 col_grass_lush : source_color = vec3(0.31, 0.39, 0.20);
uniform vec3 col_grass_fresh : source_color = vec3(0.45, 0.53, 0.29);
uniform vec3 col_grass_dry : source_color = vec3(0.56, 0.53, 0.34);
uniform vec3 col_soil : source_color = vec3(0.47, 0.38, 0.26);
uniform vec3 col_sand : source_color = vec3(0.76, 0.69, 0.52);
uniform vec3 col_rock : source_color = vec3(0.50, 0.48, 0.45);

// Metres covered by one texture tile. Larger = less obvious repetition, more stretch.
uniform float tex_scale = 3.0;

varying vec3 v_world_pos;
varying vec3 v_world_norm;

float fbm2(vec2 p) {
	if (detail_level < 0.5) {
		return noise2(p) * 0.87;
	}
	return noise2(p) * 0.58 + noise2(p * 2.07 + vec2(9.2, 4.7)) * 0.29;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float rel_h = v_world_pos.y - sea_level;
	float slope = clamp(1.0 - max(v_world_norm.y, 0.0), 0.0, 1.0);

	// Four sizes of patches, from whole meadows down to tufts, so the ground is never one flat colour at any zoom step.
	float n_big = noise2(xz * 0.0031 + vec2(5.3, 2.9));
	float n_macro = fbm2(xz * 0.0125);
	float n_med = fbm2(xz * 0.071 + vec2(31.0, -17.0));
	vec3 s_fine = noise_slope(xz * 0.85);
	vec3 s_micro = vec3(0.5, 0.0, 0.0);
	if (detail_level > 0.5) {
		s_micro = noise_slope(xz * 3.1);
	}
	float n_fine = s_fine.x;
	float n_micro = s_micro.x;

	// Texture UVs from world position, jittered by fine noise so tiled textures never form obvious squares.
	vec2 uv = xz / tex_scale + (s_fine.yz - 0.5) * 0.04;

	// 1) Grass: lush in hollows and near water, fresh on open land.
	float damp = 1.0 - smoothstep(1.2, 5.0, rel_h);
	float fresh_w = smoothstep(0.30, 0.66, n_big * 0.45 + n_macro * 0.40 + n_med * 0.25 - damp * 0.10);
	vec3 col = mix(texture(tex_grass_lush, uv), texture(tex_grass_fresh, uv), fresh_w);
	// 2) Dry grass on high land and in patches that follow the larger shapes.
	float dry_w = smoothstep(0.39, 0.62, n_big * 0.30 + n_macro * 0.45 + n_med * 0.25) * 0.68 * (1.0 - damp) + smoothstep(10.0, 24.0, rel_h) * 0.40;
	dry_w = clamp(dry_w, 0.0, 0.72);
	col = mix(col, texture(tex_grass_dry, uv), dry_w);
	col *= 0.80 + n_med * 0.24 + (n_fine - 0.5) * 0.26 + (n_micro - 0.5) * 0.22;
	float rough = mix(0.92, 0.96, dry_w);

	// 3) Soil along moderate banks and disturbed noise pockets
	vec3 soil_c = texture(tex_soil, uv) * (0.84 + n_fine * 0.26 + (n_micro - 0.5) * 0.10);
	float soil_w = smoothstep(0.06, 0.20, slope) * (1.0 - smoothstep(0.28, 0.44, slope));
	soil_w = max(soil_w, smoothstep(0.62, 0.79, n_med) * smoothstep(0.3, 2.2, rel_h) * 0.52);
	col = mix(col, soil_c, soil_w);
	rough = mix(rough, 0.95, soil_w);

	// 4) Stratified rock on steep slopes and high peaks
	vec3 rock_c = texture(tex_rock, uv) * (0.82 + n_fine * 0.22 + (n_micro - 0.5) * 0.10);
	float rock_w = smoothstep(0.34, 0.54, slope + (n_med - 0.5) * 0.08);
	rock_w = max(rock_w, smoothstep(64.0, 82.0, rel_h + n_macro * 8.0));
	col = mix(col, rock_c, rock_w);
	rough = mix(rough, 0.82, rock_w);

	// 5) Shoreline sand + darker wet sand band near water edge
	vec3 sand_c = texture(tex_sand, uv) * (0.88 + n_fine * 0.16 + (n_micro - 0.5) * 0.08);
	float sand_w = 1.0 - smoothstep(0.55, 1.55 + n_macro * 0.65, rel_h);
	sand_w *= (1.0 - rock_w * 0.75);
	vec3 wet_sand = sand_c * vec3(0.58, 0.55, 0.50);
	float wet_w = 1.0 - smoothstep(0.0, 0.95 + n_med * 0.28, rel_h);
	sand_c = mix(sand_c, wet_sand, clamp(wet_w, 0.0, 1.0));
	col = mix(col, sand_c, clamp(sand_w, 0.0, 1.0));
	rough = mix(rough, mix(0.88, 0.24, wet_w * smoothstep(-0.25, 0.0, rel_h)), clamp(sand_w, 0.0, 1.0));

	// Distant colour: deeper, warmer green with variation, not pale yellow; no wash-out.
	float dist_f = smoothstep(450.0, 1800.0, length(CAMERA_POSITION_WORLD - v_world_pos));
	vec3 far_col = vec3(0.20, 0.29, 0.12) * (0.85 + 0.15 * n_med);
	col = mix(col, far_col, dist_f * 0.25 * (1.0 - clamp(sand_w, 0.0, 1.0)));

	// Seasons: yellowing grass in autumn, dark wet ground in rain, snow that settles on flat land first.
	col = mix(col, vec3(0.27, 0.25, 0.13), season_bare * 0.30 * (1.0 - rock_w) * (1.0 - clamp(sand_w, 0.0, 1.0)));
	col = mix(col, vec3(0.46, 0.34, 0.14), season_autumn * 0.30 * (1.0 - rock_w) * (1.0 - clamp(sand_w, 0.0, 1.0)));
	// A dry summer: the grass turns to straw in patches.
	col = mix(col, vec3(0.50, 0.40, 0.17), season_dry * (0.25 + 0.45 * n_med) * (1.0 - rock_w) * (1.0 - clamp(sand_w, 0.0, 1.0)));
	col *= 1.0 - 0.28 * weather_wet;
	rough = mix(rough, 0.35, weather_wet * 0.6);
	float snow_w = weather_snow * (1.0 - smoothstep(0.12, 0.42, slope)) * smoothstep(-0.1, 0.35, rel_h) * (0.42 + 0.4 * smoothstep(0.3, 0.7, n_med)); // patchy: the land still shows through (V3-141)
	col = mix(col, vec3(0.86, 0.89, 0.93), clamp(snow_w, 0.0, 1.0));
	rough = mix(rough, 0.7, clamp(snow_w, 0.0, 1.0));

	// Soft drifting cloud shadows across land
	vec2 cuv = xz * 0.0020 + vec2(sky_cloud_time * 0.012, sky_cloud_time * 0.005);
	float cn = noise2(cuv);
	if (detail_level > 0.5) {
		cn = cn * 0.65 + noise2(cuv * 2.1 + 7.3) * 0.35;
	}
	float c_mask = smoothstep(0.50, 0.72, cn) * cloud_shadow_strength;
	col *= (1.0 - c_mask);

	// Tactile bump, reusing the slopes of the two detail noises already fetched above.
	float bump_str = mix(0.10, 0.24, max(rock_w, soil_w * 0.6));
	vec2 bump = (s_fine.yz + s_micro.yz * 0.55) * bump_str;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(v_world_norm) + vec3(bump.x, 0.0, bump.y), 0.0)).xyz);

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(rough, 0.18, 1.0);
	METALLIC = 0.0;
}
