shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

uniform float night_factor = 0.0;
uniform float late_night = 0.0;
uniform float abandoned_mode = 0.0;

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

vec3 win_light_tint(float r) {
	if (r < 0.45) return vec3(1.0, 0.56, 0.20);   // warm tungsten
	if (r < 0.78) return vec3(1.0, 0.70, 0.36);   // soft warm white
	if (r < 0.92) return vec3(0.70, 0.80, 0.92);   // cool office/TV
	return vec3(1.0, 0.44, 0.14);                 // amber lamp
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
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

	if (kind < 0.10) {
		if (style_c < 0.25) {
			float plank = smoothstep(0.0, 0.14, fract(uv_m.y * 4.2));
			base_c *= (0.89 + plank * 0.14 + (n_fine - 0.5) * 0.06);
		} else {
			base_c *= (0.94 + (n_fine - 0.5) * 0.09);
		}
		rough = 0.88;
	} else if (kind < 0.26) {
		float row = floor(uv_m.y * 6.5);
		float col_u = uv_m.x * 3.2 + mod(row, 2.0) * 0.5;
		float mortar = step(0.08, fract(uv_m.y * 6.5)) * step(0.05, fract(col_u));
		float bvar = hash21(vec2(floor(col_u), row) + b_seed * 19.0) * 0.22 - 0.11;
		base_c = mix(base_c * 0.52 + vec3(0.18, 0.17, 0.15), base_c * (1.0 + bvar), mortar);
		rough = 0.88;
	} else if (kind < 0.42) {
		float seam = step(0.03, fract(uv_m.x * 0.45)) * step(0.03, fract(uv_m.y * 0.45));
		base_c *= (0.92 + (n_fine - 0.5) * 0.10) * mix(0.84, 1.0, seam);
		rough = 0.82;
	} else if (kind < 0.57) {
		float shingle = step(0.06, fract(uv_m.x * 1.45)) * step(0.08, fract(uv_m.y * 2.25));
		base_c *= (0.88 + (n_fine - 0.5) * 0.12) * mix(0.82, 1.0, shingle);
		rough = 0.78;
	} else if (kind < 0.72) {
		float gw = fract(uv_m.x / 2.2);
		float gh = fract(uv_m.y / 3.6);
		float spandrel = step(gh, 0.20) + step(0.95, gh);
		float mullion = step(0.05, gw) * step(gw, 0.95) * (1.0 - clamp(spandrel, 0.0, 1.0));
		vec2 cell = vec2(floor(uv_m.x / 2.2), floor(uv_m.y / 3.6));
		float rnd = hash21(cell + floor(v_world_pos.xz * 0.05) + b_seed * 31.0);
		float sky_band = clamp(0.35 + (uv_m.y / 60.0) * 0.45, 0.2, 0.9);
		vec3 glass_day = mix(vec3(0.10, 0.17, 0.25), vec3(0.26, 0.39, 0.50), rnd * 0.4 + sky_band * 0.6);
		vec3 glass_night = mix(vec3(0.03, 0.05, 0.09), vec3(0.06, 0.09, 0.14), sky_band * 0.6);
		if (kind > 0.67) { // tinted glass (single-colour cities): a shade of the building's own colour
			glass_day = base_c * mix(0.50, 1.0, rnd * 0.4 + sky_band * 0.6);
			glass_night = base_c * 0.12;
		}
		vec3 frame_col = mix(vec3(0.11, 0.13, 0.16), vec3(0.06, 0.07, 0.09), night_factor);
		base_c = mix(frame_col, mix(glass_day, glass_night, night_factor), mullion);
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
	} else {
		em = base_c * mix(0.12, 0.95, night_factor) * (1.0 - abandoned_mode);
		rough = 0.32;
	}

	if (is_wall > 0.5 && kind < 0.42 && uv_m.y > 0.35 && style_c < 0.98) {
		float floor_h = (style_c > 0.65) ? 3.6 : 3.0;
		float ground_shop = (style_c > 0.35 && style_c < 0.65 && uv_m.y < 4.5) ? 1.0 : 0.0;
		float cell_w = (style_c > 0.65) ? 2.6 : ((ground_shop > 0.5) ? 3.8 : 3.2);
		float wy = (ground_shop > 0.5) ? fract(uv_m.y / 4.5) : fract((uv_m.y - (style_c > 0.35 && style_c < 0.65 ? 4.5 : 0.0)) / floor_h);
		float wx = fract(uv_m.x / cell_w);
		float f_idx = floor(uv_m.y / floor_h);
		float c_idx = floor(uv_m.x / cell_w);

		float win_h_lo = (ground_shop > 0.5) ? 0.10 : 0.24;
		float win_h_hi = (ground_shop > 0.5) ? 0.78 : 0.76;
		float win_w_lo = (ground_shop > 0.5) ? 0.08 : 0.24;
		float win_w_hi = (ground_shop > 0.5) ? 0.92 : 0.76;
		float in_frame = step(win_w_lo, wx) * step(wx, win_w_hi) * step(win_h_lo, wy) * step(wy, win_h_hi);
		float in_glass = step(win_w_lo + 0.04, wx) * step(wx, win_w_hi - 0.04) * step(win_h_lo + 0.04, wy) * step(wy, win_h_hi - 0.04);

		if (in_frame > 0.5) {
			if (in_glass > 0.5) {
				if (abandoned_mode > 0.5) {
					// Boarded-up plywood planks across abandoned windows
					float plank = step(0.10, fract(wy * 6.5));
					base_c = mix(vec3(0.08, 0.07, 0.06), vec3(0.28, 0.21, 0.13) * (0.85 + n_fine * 0.3), plank);
					rough = 0.92;
					metal = 0.0;
				} else {
					float p_rnd = hash21(vec2(c_idx, f_idx) + b_seed * 41.0);
					vec3 room_day = mix(vec3(0.06, 0.09, 0.13), vec3(0.18, 0.23, 0.28), (1.0 - wy) * 0.6 + p_rnd * 0.4);
					float curtain = (style_c < 0.55) ? step(0.70, p_rnd) * (1.0 - smoothstep(0.05, 0.16, min(wx - win_w_lo, win_w_hi - wx))) : 0.0;
					vec3 glass_c = mix(room_day, vec3(0.58, 0.54, 0.48), curtain * 0.55);
					// Subtle central window mullion bar
					float cross_bar = step(abs(wx - 0.5), 0.025) + step(abs(wy - 0.50), 0.025) * step(style_c, 0.55);
					glass_c = mix(glass_c, vec3(0.68, 0.66, 0.62), clamp(cross_bar, 0.0, 1.0));
					float lit_chance = (style_c < 0.25) ? 0.62 : ((style_c < 0.65) ? mix(0.72, 0.35, late_night) : mix(0.55, 0.14, late_night));
					float lit = step(1.0 - lit_chance, hash21(vec2(c_idx * 1.3, f_idx * 2.1) + b_seed * 73.0)) * (1.0 - clamp(cross_bar, 0.0, 1.0));
					vec3 lt = win_light_tint(hash21(vec2(c_idx, f_idx) + b_seed * 97.0));
					base_c = mix(glass_c, glass_c * 0.35, night_factor);
					em = lt * lit * night_factor * (ground_shop > 0.5 ? 1.65 : 1.30);
					rough = 0.14;
					metal = 0.18;
				}
			} else {
				base_c = mix(vec3(0.72, 0.70, 0.66), vec3(0.32, 0.30, 0.27), abandoned_mode);
				rough = 0.55;
			}
		}
		float base_dirt = smoothstep(0.0, 1.3, uv_m.y);
		base_c *= mix(0.70, 1.0, base_dirt);
		if (abandoned_mode > 0.5) {
			base_c *= mix(0.65, 0.96, n_stain);
		}
	}

	ALBEDO = clamp(base_c, vec3(0.0), vec3(1.0));
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = em;
}
