shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

uniform float night_factor = 0.0;
uniform float late_night = 0.0;
uniform float abandoned_mode = 0.0;
// V3-134 sample: enable only for the five-building material review.
uniform bool realistic_material_preview = false;
uniform sampler2D material_detail_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
global uniform float weather_wet;
global uniform float weather_snow;

// Vertex encoding:
// COLOR.rgb = base sRGB material tint
// COLOR.a   = material kind:
//   0.00 = wall stucco/render/siding
//   0.18 = brick masonry
//   0.35 = stone/concrete/plaza
//   0.50 = roof shingle/terracotta/slate/gravel
//   0.65 = curtain glass / storefront window glass
//   0.80 = lawn / hedge / foliage
//   0.92 = trim / awning / metal / door / wood
//   1.00 = bright sign / accent / headlight
// UV = real-world local coordinates in meters (x = along wall, y = height above ground)
// UV2.x = style class (0.0=home, 0.45=shop/apartment, 0.85=office, 1.0=industrial)
// UV2.y = per-building seed (0..1)

varying vec3 v_world_pos;
varying vec3 v_world_norm;
// Each building's own choice, so neighbours that share one model still look different (see BuildingView.own_look):
// x = wall colour, y = roof, z = windows and stonework, w = how strongly the wall colour may leave the model's own (0 = not at all).
varying flat vec4 v_own;

vec3 material_srgb(vec3 c) {
	return pow(c / 255.0, vec3(2.2));
}

vec3 pick5(vec3 a, vec3 b, vec3 c, vec3 d, vec3 e, float r) {
	return r < 0.2 ? a : (r < 0.4 ? b : (r < 0.6 ? c : (r < 0.8 ? d : e)));
}

// How much of a dot `w` metres wide lies between lo and hi: crisp from near, an even tone from far, and never flickering.
float band(float x, float lo, float hi, float w) {
	return clamp((min(x + w * 0.5, hi) - max(x - w * 0.5, lo)) / w, 0.0, 1.0);
}

float box2(vec2 p, vec2 lo, vec2 hi, vec2 w) {
	return band(p.x, lo.x, hi.x, w.x) * band(p.y, lo.y, hi.y, w.y);
}

// A periodic material joint, integrated across the pixel footprint. Return
// the average coverage once a complete repeat fits inside one pixel.
float material_joint(float metres, float period, float joint_width, float footprint) {
	if (footprint >= period) return joint_width / period;
	float p = fract(metres / period) * period;
	float half_joint = joint_width * 0.5;
	return clamp(band(p, -half_joint, half_joint, footprint) +
		band(p, period - half_joint, period + half_joint, footprint), 0.0, 1.0);
}

vec3 win_light_tint(float r) {
	if (r < 0.45) return vec3(1.0, 0.56, 0.20);   // warm tungsten
	if (r < 0.78) return vec3(1.0, 0.70, 0.36);   // soft warm white
	if (r < 0.92) return vec3(0.70, 0.80, 0.92);   // cool office/TV
	return vec3(1.0, 0.44, 0.14);                 // amber lamp
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_own = INSTANCE_CUSTOM;
}

void fragment() {
	// v_own.w also carries what the building is used for: twice the zone category is added to it.
	float use_kind = floor(v_own.w * 0.5);
	float own_free = v_own.w - 2.0 * use_kind;
	vec3 base_c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float kind = COLOR.a;
	float style_c = UV2.x;
	// Snap the interpolated seed: tiny per-pixel differences would turn every hashed window into static.
	float b_seed = floor(UV2.y * 512.0 + 0.5) / 512.0;
	vec2 uv_m = UV;
	float rough = 0.86;
	float metal = 0.0;
	vec3 em = vec3(0.0);

	float n_fine = noise2(uv_m * 3.2 + b_seed * 17.0);
	float n_stain = abandoned_mode > 0.5 ? noise2(vec2(uv_m.x * 0.7, uv_m.y * 0.25) + b_seed * 29.0) : 0.5;
	float is_wall = 1.0 - smoothstep(0.28, 0.48, abs(v_world_norm.y));
	// Metres covered by one dot of the screen. Small patterns fade out before they turn into noise.
	vec2 dot_m = max(fwidth(uv_m), vec2(0.0005));
	float dot_max = max(dot_m.x, dot_m.y);
	float n_wide = noise2(uv_m * 0.42 + b_seed * 41.0 + v_own.x * 91.0);
	// Original packed detail at a four-metre repeat. Mipmaps average away fine
	// grain; the larger areas of weathered material still read at playing zoom.
	vec4 detail = vec4(0.5);
	float material_near = 1.0 - smoothstep(0.20, 1.20, dot_max);
	float streak = 0.0;
	if (realistic_material_preview) {
		vec2 detail_uv = uv_m * 0.25 + vec2(b_seed * 11.0, v_own.x * 7.0);
		detail = mix(vec4(0.5), textureGrad(material_detail_tex, detail_uv, dFdx(detail_uv), dFdy(detail_uv)), material_near);
		if (is_wall > 0.5 && kind < 0.42) {
			// Rain runs down the surface rather than creating round random blobs.
			streak = smoothstep(0.40, 0.76, noise2(vec2(uv_m.x * 1.4, uv_m.y * 0.19) + b_seed * 23.0));
		}
	}

	if (kind < 0.10) {
		vec3 paint = pick5(vec3(0.72, 0.66, 0.54), vec3(0.78, 0.75, 0.69), vec3(0.58, 0.40, 0.24), vec3(0.50, 0.53, 0.50), vec3(0.66, 0.50, 0.40), v_own.x);
		if (realistic_material_preview) {
			paint = material_srgb(pick5(vec3(184, 176, 160), vec3(221, 216, 204), vec3(194, 178, 160), vec3(183, 186, 178), vec3(201, 183, 170), v_own.x));
		}
		base_c = mix(base_c, paint, own_free);
		if (style_c < 0.25) {
			float plank = smoothstep(0.0, 0.14, fract(uv_m.y * 4.2));
			base_c *= mix(0.99, 0.89 + plank * 0.14, 1.0 - smoothstep(0.05, 0.12, dot_m.y));
		}
		base_c *= 0.90 + n_wide * 0.14 + (n_fine - 0.5) * 0.07;
		if (realistic_material_preview) {
			float splash = (1.0 - smoothstep(0.15, 1.5, uv_m.y)) * is_wall;
			base_c *= (0.94 + (n_wide - 0.5) * 0.25 + (detail.r - 0.5) * 0.70)
				* (1.0 - streak * 0.22) * (1.0 - splash * 0.17);
			rough = clamp(0.85 + (detail.r - 0.5) * 0.14, 0.76, 0.94);
		}
		if (!realistic_material_preview) rough = 0.88;
	} else if (kind < 0.26) {
		vec3 clay = pick5(vec3(0.33, 0.12, 0.075), vec3(0.44, 0.20, 0.11), vec3(0.21, 0.095, 0.070), vec3(0.52, 0.37, 0.22), vec3(0.37, 0.17, 0.12), v_own.x);
		if (realistic_material_preview) {
			clay = material_srgb(pick5(vec3(122, 63, 49), vec3(160, 96, 74), vec3(135, 74, 60), vec3(182, 154, 113), vec3(145, 83, 66), v_own.x));
		}
		base_c = mix(base_c, clay, own_free);
		float near = 1.0 - smoothstep(0.035, 0.085, dot_max);
		float tone = 0.86 + n_wide * 0.26 + (n_fine - 0.5) * 0.10;
		if (realistic_material_preview) {
			// A 230 × 75 mm brick plus a 10 mm joint in running bond.
			float row_m = floor(uv_m.y / 0.085);
			float shifted = uv_m.x + mod(row_m, 2.0) * 0.12;
			float horizontal = material_joint(uv_m.y, 0.085, 0.010, dot_m.y);
			float vertical = material_joint(shifted, 0.24, 0.010, dot_m.x);
			float mortar = max(horizontal, vertical * (1.0 - horizontal));
			float brick_random = (hash21(vec2(floor(shifted / 0.24), row_m) + b_seed * 19.0) - 0.5) * 0.20;
			float brick_visibility = 1.0 - smoothstep(0.045, 0.12, dot_max);
			vec3 brick = base_c * (1.0 + brick_random * brick_visibility);
			vec3 grout = material_srgb(vec3(150, 143, 130));
			base_c = mix(brick, grout * (0.85 + n_wide * 0.22), mortar);
			// Darker runs of damp brick remain legible after individual courses average away.
			base_c *= (0.95 + (n_wide - 0.5) * 0.28 + (detail.g - 0.5) * 0.82) * (1.0 - streak * 0.19);
			rough = mix(0.90 + (detail.g - 0.5) * 0.12, 0.95, mortar);
		} else {
			if (near > 0.0) {
				float row = floor(uv_m.y * 6.5);
				float col_u = uv_m.x * 3.2 + mod(row, 2.0) * 0.5;
				float mortar = step(0.08, fract(uv_m.y * 6.5)) * step(0.05, fract(col_u));
				float bvar = hash21(vec2(floor(col_u), row) + b_seed * 19.0) * 0.22 - 0.11;
				vec3 laid = mix(base_c * 0.52 + vec3(0.12, 0.11, 0.10), base_c * (1.0 + bvar), mortar);
				base_c = mix(base_c, laid, near);
			}
			base_c *= tone;
			rough = 0.88;
		}
	} else if (kind < 0.42) {
		vec3 ashlar = pick5(vec3(0.44, 0.40, 0.33), vec3(0.56, 0.51, 0.42), vec3(0.34, 0.33, 0.32), vec3(0.50, 0.42, 0.32), vec3(0.62, 0.60, 0.55), v_own.x);
		if (realistic_material_preview) {
			ashlar = material_srgb(pick5(vec3(143, 135, 122), vec3(185, 177, 162), vec3(153, 151, 145), vec3(170, 156, 137), vec3(178, 173, 162), v_own.x));
		}
		base_c = mix(base_c, ashlar, own_free * is_wall * step(style_c, 0.97));
		float seam = step(0.03, fract(uv_m.x * 0.45)) * step(0.03, fract(uv_m.y * 0.45));
		base_c *= (0.88 + n_wide * 0.10 + (n_fine - 0.5) * 0.08) * mix(1.0, mix(0.84, 1.0, seam), 1.0 - smoothstep(0.06, 0.16, dot_max));
		if (realistic_material_preview) {
			float joints = max(material_joint(uv_m.x, 1.5, 0.025, dot_m.x), material_joint(uv_m.y, 2.0, 0.025, dot_m.y));
			float panel_tone = (hash21(floor(uv_m / vec2(1.5, 2.0)) + b_seed * 23.0) - 0.5) * 0.16;
			base_c *= (0.94 + panel_tone + (detail.g - 0.5) * 0.56)
				* (1.0 - 0.50 * joints) * (1.0 - 0.20 * streak);
		}
		rough = realistic_material_preview ? 0.80 + (detail.g - 0.5) * 0.12 : 0.82;
	} else if (kind < 0.57) {
		if (v_world_norm.y > 0.97) {
			// Flat roofs: felt, gravel, white coating or old concrete, laid in strips, with stains where the rain stands.
			vec3 felt = pick5(vec3(0.085, 0.085, 0.088), vec3(0.30, 0.275, 0.235), vec3(0.17, 0.165, 0.16), vec3(0.50, 0.49, 0.46), vec3(0.235, 0.165, 0.125), v_own.y);
			if (realistic_material_preview) {
				felt = material_srgb(pick5(vec3(74, 73, 71), vec3(118, 113, 104), vec3(88, 85, 80), vec3(152, 148, 139), vec3(108, 98, 88), v_own.y));
			}
			base_c = mix(base_c, felt, clamp(own_free * 1.3, 0.0, 1.0));
			float strip = floor(uv_m.x / 2.4);
			float joint = band(fract(uv_m.x / 2.4) * 2.4, 0.0, 0.09, dot_max);
			float pond = smoothstep(0.52, 0.74, noise2(uv_m * 0.23 + b_seed * 7.0 + v_own.z * 31.0));
			base_c *= (0.90 + hash21(vec2(strip, b_seed * 90.0)) * 0.12 + (n_fine - 0.5) * 0.14) * (1.0 - joint * 0.22) * (1.0 - pond * 0.26);
			if (realistic_material_preview) {
				float roof_strips = max(material_joint(uv_m.x, 1.20, 0.045, dot_m.x), material_joint(uv_m.y, 3.0, 0.045, dot_m.y));
				base_c *= (0.93 + (detail.b - 0.5) * 0.68) * (1.0 - 0.38 * roof_strips);
				rough = mix(0.90, 0.72, pond);
			}
			if (!realistic_material_preview) rough = mix(0.90, 0.62, pond);
		} else {
			vec3 tile = pick5(vec3(0.34, 0.12, 0.065), vec3(0.17, 0.105, 0.075), vec3(0.090, 0.105, 0.125), vec3(0.25, 0.10, 0.065), vec3(0.17, 0.165, 0.155), v_own.y);
			if (realistic_material_preview) {
				tile = material_srgb(pick5(vec3(138, 70, 50), vec3(169, 103, 74), vec3(62, 66, 72), vec3(145, 77, 57), vec3(98, 101, 106), v_own.y));
			}
			base_c = mix(base_c, tile, own_free);
			float near = 1.0 - smoothstep(0.07, 0.20, dot_max);
			float row = floor(uv_m.y * 2.25);
			float shingle = step(0.06, fract(uv_m.x * 1.45 + mod(row, 2.0) * 0.5)) * smoothstep(0.0, 0.22, fract(uv_m.y * 2.25));
			float own_tile = hash21(vec2(floor(uv_m.x * 1.45 + mod(row, 2.0) * 0.5), row) + b_seed * 5.0) * 0.20 - 0.10;
			base_c *= (0.86 + n_wide * 0.20 + (n_fine - 0.5) * 0.08) * mix(0.96, mix(0.74, 1.0, shingle) + own_tile, near);
			if (realistic_material_preview) {
				// Staggered lap lines on tile or slate, filtered by the footprint.
				float tile_row = floor(uv_m.y / 0.28);
				float tile_x = uv_m.x + mod(tile_row, 2.0) * 0.16;
				float overlap = material_joint(uv_m.y, 0.28, 0.027, dot_m.y);
				float sides = material_joint(tile_x, 0.32, 0.013, dot_m.x);
				float tile_tone = (hash21(vec2(floor(tile_x / 0.32), tile_row) + b_seed * 13.0) - 0.5) * 0.18;
				float tile_visibility = 1.0 - smoothstep(0.13, 0.30, dot_max);
				base_c *= (0.94 + (detail.b - 0.5) * 0.78 + tile_tone * tile_visibility)
					* (1.0 - 0.42 * overlap) * (1.0 - 0.28 * sides);
			}
			rough = realistic_material_preview ? 0.75 : 0.80;
		}
	} else if (kind < 0.72) {
		float bay = v_own.z < 0.34 ? 1.1 : 2.2;
		float mullion = 1.0 - band(fract(uv_m.x / bay) * bay, 0.0, 0.11, dot_m.x);
		float spandrel = band(fract(uv_m.y / 3.6) * 3.6, 0.0, v_own.z > 0.67 ? 1.05 : 0.60, dot_m.y);
		vec2 cell = vec2(floor(uv_m.x / 2.2), floor(uv_m.y / 3.6));
		float rnd = hash21(cell + floor(v_world_pos.xz * 0.05) + b_seed * 31.0);
		float sky_band = clamp(0.35 + (uv_m.y / 60.0) * 0.45, 0.2, 0.9);
		vec3 glass_day = mix(vec3(0.10, 0.17, 0.25), vec3(0.26, 0.39, 0.50), rnd * 0.4 + sky_band * 0.6);
		if (realistic_material_preview) {
			glass_day = mix(material_srgb(vec3(78, 93, 104)), material_srgb(vec3(135, 153, 168)), rnd * 0.45 + sky_band * 0.55);
			glass_day *= 0.93 + detail.a * 0.14;
		}
		vec3 glass_night = mix(vec3(0.03, 0.05, 0.09), vec3(0.06, 0.09, 0.14), sky_band * 0.6);
		if (kind > 0.67) { // tinted glass (single-colour cities): a shade of the building's own colour
			glass_day = base_c * mix(0.50, 1.0, rnd * 0.4 + sky_band * 0.6);
			glass_night = base_c * 0.12;
		}
		vec3 frame_col = mix(vec3(0.20, 0.225, 0.25), vec3(0.06, 0.07, 0.09), night_factor);
		if (own_free > 0.0) {
			vec3 tone = pick5(vec3(0.75, 1.0, 1.12), vec3(0.85, 1.18, 1.05), vec3(1.0, 1.0, 1.0), vec3(1.25, 1.06, 0.80), vec3(0.62, 0.70, 0.84), v_own.x);
			glass_day *= tone;
			frame_col = mix(frame_col, vec3(0.52, 0.52, 0.50), step(0.5, fract(v_own.x * 7.0)) * (1.0 - night_factor));
		}
		// The sky lies on the glass: brighter towards the top of a tower and along slanting looks.
		float slant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		glass_day = mix(glass_day, vec3(0.42, 0.58, 0.72), clamp(slant * 0.45 + sky_band * 0.14, 0.0, 0.5) * step(kind, 0.67));
		if (realistic_material_preview && kind < 0.67) {
			// Neutralise the blue slightly without crushing the daytime sky reflection.
			glass_day = mix(glass_day, vec3(dot(glass_day, vec3(0.2126, 0.7152, 0.0722))), 0.16);
		}
		base_c = mix(glass_day, glass_night, night_factor);
		base_c = mix(base_c, mix(base_c * 0.45, frame_col, 0.45), spandrel);
		base_c = mix(frame_col, base_c, mullion);
		mullion *= 1.0 - spandrel;
		float active_win = 1.0 - abandoned_mode;
		float lit_prob = mix(0.50, 0.14, late_night) * step(style_c, 0.95) * active_win;
		float lit = step(1.0 - lit_prob, hash21(cell * 1.7 + b_seed * 53.0)) * mullion;
		float shade_grad = 0.72 + 0.28 * hash21(cell * 3.1 + b_seed * 19.0);
		em = win_light_tint(hash21(cell + 7.1 + b_seed * 13.0)) * lit * night_factor * 1.25 * shade_grad;
		rough = mix(0.42, 0.08, mullion);
		metal = mix(0.50, 0.28, mullion);
	} else if (kind < 0.86) {
		if (v_world_norm.y > 0.95) {
			// Lawns: the same grass as the open land, a little more cared for.
			float patches = noise2(v_world_pos.xz * 0.16) * 0.6 + noise2(v_world_pos.xz * 2.4) * 0.4;
			base_c = mix(base_c * 1.7, vec3(0.165, 0.235, 0.062), 0.5) * (0.74 + patches * 0.52);
		} else {
			// Hedges and garden trees: light clumps of leaves with dark gaps between them, like the trees outside the plots.
			vec2 leaf_uv = abs(v_world_norm.y) > 0.62 ? v_world_pos.xz : (abs(v_world_norm.x) > abs(v_world_norm.z) ? v_world_pos.zy : v_world_pos.xy);
			float leaf = noise2(leaf_uv * 1.9) * 0.6 + noise2(leaf_uv * 5.1 + 11.3) * 0.4;
			base_c = mix(base_c * 1.5, vec3(0.105, 0.175, 0.036), 0.35) * mix(0.40, 1.45, smoothstep(0.22, 0.78, leaf)) * mix(0.60, 1.12, v_world_norm.y * 0.5 + 0.5);
			NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.30));
		}
		if (abandoned_mode > 0.5) {
			base_c = mix(base_c, vec3(0.14, 0.13, 0.05), 0.52);
		}
		rough = 0.94;
	} else if (kind < 0.96) {
		base_c *= (0.95 + (n_fine - 0.5) * 0.06);
		rough = 0.58;
		metal = 0.12;
		if (realistic_material_preview && style_c > 0.95 && is_wall > 0.5) {
			float sheet_joint = material_joint(uv_m.x, 0.80, 0.022, dot_m.x);
			float foot = 1.0 - smoothstep(0.0, 1.6, uv_m.y);
			vec3 metal_tint = material_srgb(vec3(138, 144, 150));
			base_c = mix(base_c, metal_tint, 0.65) * (0.93 + (detail.g - 0.5) * 0.48);
			base_c *= 1.0 - sheet_joint * 0.32;
			base_c = mix(base_c, material_srgb(vec3(126, 87, 64)), foot * 0.20 * detail.g);
			rough = 0.45;
			metal = 0.60;
		}
	} else {
		em = base_c * mix(0.12, 0.95, night_factor) * (1.0 - abandoned_mode);
		rough = 0.32;
	}

	if (is_wall > 0.5 && kind < 0.42 && uv_m.y > 0.35 && style_c < 0.98) {
		bool office = style_c > 0.65;
		bool mixed = style_c > 0.35 && !office;
		bool shop = mixed && uv_m.y < 4.5;
		float floor_h = office ? 3.6 : (shop ? 4.5 : 3.0);
		float cell_w = office ? 2.6 : 3.2;
		float above = uv_m.y - (mixed && !shop ? 4.5 : 0.0);
		// c_idx and f_idx name one window; p is the place inside its piece of wall, in metres.
		float f_idx = floor(above / floor_h) + (mixed && !shop ? 1.0 : 0.0);
		float c_idx = floor(uv_m.x / cell_w);
		vec2 p = vec2(fract(uv_m.x / cell_w) * cell_w, fract(above / floor_h) * floor_h);

		// The shape of the windows is the building's own: sash, wide, pairs or tall.
		float shape = own_free > 0.0 ? v_own.z : b_seed;
		vec2 lo = vec2(1.05, 0.85);
		vec2 hi = vec2(2.15, 2.45);
		float pane = 0.55;
		float pair = 0.0;
		if (shop) {
			lo = vec2(0.22, 0.45); hi = vec2(2.98, 3.35); pane = 1.38;
		} else if (office) {
			lo = vec2(0.65, 0.85); hi = vec2(1.95, 2.95); pane = 0.65;
			if (shape > 0.62) { lo = vec2(0.10, 1.05); hi = vec2(2.50, 2.75); pane = 1.20; }
		} else if (shape < 0.30) {
			lo = vec2(0.62, 0.95); hi = vec2(2.58, 2.35); pane = 0.98;
		} else if (shape < 0.55) {
			lo = vec2(0.40, 0.80); hi = vec2(1.34, 2.45); pane = 0.47; pair = 1.0;
		} else if (shape < 0.75) {
			lo = vec2(1.00, 0.30); hi = vec2(2.20, 2.50); pane = 0.60;
		}
		// Pairs are one window drawn twice.
		if (pair > 0.5 && p.x > cell_w * 0.5) {
			p.x = cell_w - p.x;
		}
		float frame_w = shop ? 0.10 : 0.085;
		float whole = box2(p, lo, hi, dot_m);
		float glass = box2(p, lo + frame_w, hi - frame_w, dot_m);
		glass *= 1.0 - band(p.x, lo.x + pane - 0.03, lo.x + pane + 0.03, dot_m.x);
		if (!office && !shop) {
			glass *= 1.0 - band(p.y, mix(lo.y, hi.y, 0.52) - 0.03, mix(lo.y, hi.y, 0.52) + 0.03, dot_m.y);
		}

		// Stonework: a sill under each window, a lintel over it, and on some buildings a line at every floor.
		vec3 dressed = mix(base_c * 1.25 + 0.05, vec3(0.62, 0.59, 0.52), kind > 0.10 && kind < 0.26 ? 0.65 : 0.25);
		if (!shop) {
			float sill = box2(p, vec2(lo.x - 0.12, lo.y - 0.16), vec2(hi.x + 0.12, lo.y), dot_m);
			float lintel = box2(p, vec2(lo.x - 0.10, hi.y), vec2(hi.x + 0.10, hi.y + 0.20), dot_m) * step(0.35, fract(shape * 3.0));
			float course = band(p.y, 0.0, 0.22, dot_m.y) * step(0.5, fract(shape * 5.0));
			float under_sill = box2(p, vec2(lo.x - 0.12, lo.y - 0.36), vec2(hi.x + 0.12, lo.y - 0.16), dot_m);
			base_c *= 1.0 - 0.28 * under_sill;
			if (realistic_material_preview) {
				float run = box2(p, vec2(lo.x + 0.04, lo.y - 0.68), vec2(hi.x - 0.04, lo.y - 0.16), dot_m);
				base_c *= 1.0 - run * (0.10 + streak * 0.16);
			}
			base_c = mix(base_c, dressed, max(max(sill, lintel), course));
		}

		vec3 pane_c;
		float lit = 0.0;
		if (abandoned_mode > 0.5) {
			// Boarded-up plywood planks across abandoned windows
			float plank = step(0.10, fract(p.y * 2.2));
			pane_c = mix(vec3(0.08, 0.07, 0.06), vec3(0.28, 0.21, 0.13) * (0.85 + n_fine * 0.3), plank);
		} else {
			float p_rnd = hash21(vec2(c_idx, f_idx) + b_seed * 41.0 + v_own.x * 17.0);
			float up_pane = clamp((p.y - lo.y) / (hi.y - lo.y), 0.0, 1.0);
			pane_c = mix(vec3(0.045, 0.060, 0.080), vec3(0.20, 0.27, 0.34), up_pane * 0.55 + p_rnd * 0.35);
			if (realistic_material_preview) {
				pane_c = mix(material_srgb(vec3(56, 68, 82)), material_srgb(vec3(135, 152, 164)), up_pane * 0.55 + p_rnd * 0.35);
				pane_c *= 0.93 + detail.a * 0.14;
			}
			if (!shop) {
				// Curtains at the sides, or a blind pulled down part of the way.
				float side = min(p.x - lo.x, hi.x - p.x);
				float curtain = step(0.55, p_rnd) * (1.0 - smoothstep(0.24, 0.32, side));
				float blind = step(p_rnd, 0.28) * step(1.0 - p_rnd * 2.4, up_pane);
				pane_c = mix(pane_c, vec3(0.50, 0.47, 0.41), max(curtain, blind) * 0.75);
			}
			// The wall is thicker than the window: its upper edge and one side throw a shadow on the glass.
			float recess = max(band(p.y, hi.y - 0.34, hi.y, dot_m.y), band(p.x, lo.x, lo.x + 0.20, dot_m.x));
			pane_c *= 1.0 - 0.55 * recess;
			float lit_chance = (style_c < 0.25) ? 0.62 : (mixed ? mix(0.72, 0.35, late_night) : mix(0.55, 0.14, late_night));
			lit = step(1.0 - lit_chance, hash21(vec2(c_idx * 1.3, f_idx * 2.1) + b_seed * 73.0 + v_own.y * 13.0));
			em = win_light_tint(hash21(vec2(c_idx, f_idx) + b_seed * 97.0)) * lit * glass * night_factor * (shop ? 1.65 : 1.30);
			pane_c = mix(pane_c, pane_c * 0.35, night_factor);
		}
		vec3 frame_c = own_free > 0.0 && fract(shape * 11.0) < 0.35 ? vec3(0.10, 0.10, 0.11) : vec3(0.66, 0.64, 0.60);
		frame_c = mix(frame_c, vec3(0.32, 0.30, 0.27), abandoned_mode);
		base_c = mix(base_c, frame_c, whole);
		base_c = mix(base_c, pane_c, glass);
		rough = mix(mix(rough, 0.55, whole), 0.14, glass * (1.0 - abandoned_mode));
		metal = 0.18 * glass * (1.0 - abandoned_mode);
		float base_dirt = smoothstep(0.0, 1.3, uv_m.y);
		base_c *= mix(0.70, 1.0, base_dirt);
		if (abandoned_mode > 0.5) {
			base_c *= mix(0.65, 0.96, n_stain);
		}
	}

	// Seen from far away, roofs take a colour by use, so homes, shops and industry can be told apart.
	float from_afar = smoothstep(0.32, 0.85, length(fwidth(v_world_pos)));
	if (use_kind > 0.5 && v_world_norm.y > 0.45 && (kind < 0.72 || kind > 0.86)) {
		vec3 use_c = use_kind < 1.5 ? vec3(0.40, 0.11, 0.055) : (use_kind < 2.5 ? vec3(0.045, 0.19, 0.50) : vec3(0.62, 0.36, 0.028));
		base_c = mix(base_c, use_c, from_afar * 0.68);
	}
	// Rain darkens walls and makes roofs shine; snow lies on everything that faces up, except glass and lit signs.
	float up_face = smoothstep(0.45, 0.70, v_world_norm.y);
	base_c *= 1.0 - 0.18 * weather_wet;
	rough = mix(rough, 0.25, weather_wet * up_face * 0.7);
	if (weather_snow > 0.01 && (kind < 0.57 || (kind > 0.72 && kind < 0.86) || kind > 0.96)) {
		float snow_r = clamp(weather_snow * up_face * (0.62 + 0.36 * noise2(v_world_pos.xz * 0.6)), 0.0, 1.0);
		base_c = mix(base_c, vec3(0.80, 0.83, 0.89), snow_r);
		rough = mix(rough, 0.7, snow_r);
	}
	ALBEDO = clamp(base_c, vec3(0.0), vec3(1.0));
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = em;
}
