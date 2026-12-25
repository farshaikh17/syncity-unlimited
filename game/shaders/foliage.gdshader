shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

// COLOR.rgb = sRGB tint. COLOR.a = kind: 1.0 broad leaves, 0.5 needles and other evergreens, 0.0 bark and stone.
// UV2.x > 0.5 marks an atlas leaf-spray card (uses leaf_atlas with alpha cutout).
// UV2.y carries per-vertex ambient occlusion (0.45 deep inside crown -> 1.0 outer sunlit tips).
uniform float wind_strength = 0.16;
uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bark_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_textures = false;
// 1 = ragged leafy edges, 0 = plain crowns, for slow graphics chips.
global uniform float detail_level;
global uniform float weather_snow;
global uniform float season_autumn;
global uniform float season_bare;

varying float v_height;
varying float v_tint;
varying float v_tint2;
varying vec3 v_local;
varying vec3 v_local_n;
varying vec2 v_uv2;

void vertex() {
	v_height = clamp(VERTEX.y / 6.5, 0.0, 1.0);
	vec3 inst_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_tint = fract(sin(dot(inst_pos.xz, vec2(12.9898, 78.233))) * 43758.5453);
	v_tint2 = fract(sin(dot(inst_pos.xz, vec2(39.3468, 11.135))) * 24634.6345);
	v_local = VERTEX + vec3(v_tint * 37.0, 0.0, v_tint2 * 53.0);
	v_local_n = NORMAL;
	v_uv2 = UV2;
	float phase = inst_pos.x * 0.13 + inst_pos.z * 0.17 + TIME * 1.45;
	float gust = sin(phase) * 0.65 + cos(phase * 0.63 + 1.4) * 0.35;
	float sway = v_height * v_height * wind_strength * gust;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
}

void fragment() {
	vec3 base = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float leaves = step(0.25, COLOR.a);
	float broad = step(0.75, COLOR.a);
	float is_card = step(0.5, v_uv2.x) * leaves;
	vec3 up_v = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;

	// Per-tree colour variety: subtly warmer or cooler, lighter or darker than its neighbour.
	vec3 own = mix(vec3(0.84, 0.96, 0.96), vec3(1.12, 1.03, 0.86), v_tint) * mix(0.86, 1.14, v_tint2);

	vec3 col = base;
	float under = clamp(v_local_n.y * 0.5 + 0.5, 0.0, 1.0);
	float card_ao = v_uv2.x > 0.5 ? clamp(v_uv2.y, 0.38, 1.05) : 1.0;

	if (is_card > 0.5 && has_textures) {
		// Atlas leaf-spray card (close trees and street trees).
		vec4 tex = texture(leaf_atlas, UV);
		float alpha_cut = 0.42;
		// Thin out a fraction of broadleaf trees in deep winter.
		if (broad > 0.5 && season_bare * 0.4 > v_tint2) {
			alpha_cut = 0.66;
		}
		if (tex.a < alpha_cut) {
			discard;
		}
		// Normalize tint so the photographed leaf veins and variation stay crisp and muted.
		float tex_luma = max(dot(tex.rgb, vec3(0.2126, 0.7152, 0.0722)), 0.02);
		vec3 species_tint = mix(vec3(1.0), base / max(dot(base, vec3(0.2126, 0.7152, 0.0722)), 0.06), 0.45);
		// Keep dark realistic green tones matching ART-REALISM (#2F4224 to #5A7036).
		float target_gain = clamp(dot(base, vec3(0.2126, 0.7152, 0.0722)) * 2.15, 0.42, 0.98);
		col = tex.rgb * species_tint * mix(0.75, 1.15, clamp(target_gain, 0.0, 1.0));
		col *= mix(0.68, 1.0, smoothstep(0.03, 0.28, tex_luma));
		col *= own;

		// Autumn yellowing/orange/red for broad-leaved species only.
		vec3 fall = mix(vec3(0.48, 0.26, 0.05), vec3(0.54, 0.11, 0.045), step(0.6, v_tint));
		fall = mix(vec3(0.56, 0.44, 0.07), fall, step(0.3, v_tint));
		float fall_amt = clamp(season_autumn * 1.5 - v_tint2 * 0.6, 0.0, 0.9) * broad;
		col = mix(col, fall * (0.65 + 0.75 * tex_luma), fall_amt);
		col = mix(col, vec3(0.085, 0.095, 0.042), season_bare * broad * 0.45);

		// Soft crown ambient occlusion: dark core, sunlit outer tips and upper canopy.
		col *= mix(0.50, 1.12, card_ao) * mix(0.72, 1.10, under);
		col = mix(col, vec3(0.80, 0.84, 0.90), weather_snow * 0.78 * smoothstep(0.40, 0.86, under + (card_ao - 0.65) * 0.55));

		// Smooth volumetric crown shading: bend card normals gently skyward so fronds never look like flat planes.
		vec3 crown_n = normalize(mix(NORMAL, up_v, 0.34));
		NORMAL = crown_n;
		ROUGHNESS = 0.88;
		SPECULAR = 0.18;
		BACKLIGHT = col * 0.28;
	} else if (leaves > 0.5) {
		// Mid/far LOD crowns, bushes, and fallback when textures are unavailable.
		vec3 an = abs(v_local_n);
		vec2 leaf_uv = an.y > 0.62 ? v_local.xz : (an.x > an.z ? v_local.zy : v_local.xy);
		vec3 clump = noise_slope(leaf_uv * 1.7);
		float fine = noise2(leaf_uv * 4.9 + 11.3);
		float leaf = clump.x * 0.6 + fine * 0.4;

		vec3 fall = mix(vec3(0.52, 0.28, 0.06), vec3(0.58, 0.12, 0.05), step(0.6, v_tint));
		fall = mix(vec3(0.58, 0.46, 0.08), fall, step(0.3, v_tint));
		col = mix(col, fall, clamp(season_autumn * 1.5 - v_tint2 * 0.6, 0.0, 0.9) * broad);
		col = mix(col, vec3(0.085, 0.10, 0.040), season_bare * broad * 0.45);
		col *= own;

		if (broad > 0.5 && season_bare * 0.4 > v_tint2) {
			if (leaf > 0.64 || (detail_level > 0.5 && dot(NORMAL, VIEW) < (leaf - 0.30) * 1.4)) {
				discard;
			}
			col = mix(vec3(0.19, 0.125, 0.065), vec3(0.16, 0.15, 0.085), v_tint);
		} else if (detail_level > 0.5) {
			float facing = dot(NORMAL, VIEW);
			if (facing < (leaf - 0.38) * 1.2) {
				discard;
			}
		}

		col *= mix(0.58, 1.12, under) * mix(0.42, 1.28, smoothstep(0.22, 0.78, leaf));
		col = mix(col, vec3(0.80, 0.84, 0.90), weather_snow * 0.75 * smoothstep(0.45, 0.85, under + (leaf - 0.5) * 0.5));

		vec3 rough_n = NORMAL + (VIEW_MATRIX * vec4(clump.y, 0.0, clump.z, 0.0)).xyz * 0.9;
		NORMAL = normalize(mix(rough_n, up_v, 0.30));
		ROUGHNESS = 0.90;
		SPECULAR = 0.22;
		BACKLIGHT = col * 0.26;
	} else {
		// Solid bark, stone, or grass tuft.
		NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
		if (has_textures && UV.x + UV.y > 0.0001) {
			vec3 bark_sample = texture(bark_tex, UV).rgb;
			float bark_luma = dot(bark_sample, vec3(0.299, 0.587, 0.114));
			// Preserve white birch bark contrast while tinting dark trunks with real bark furrows.
			float is_birch = smoothstep(0.42, 0.62, dot(base, vec3(0.333)));
			vec3 dark_bark = mix(base, bark_sample * 0.85, 0.78);
			float lenticel = smoothstep(0.58, 0.68, sin(v_local.y * 19.0 + sin(v_local.x * 7.0) * 1.4));
			vec3 birch_bark = base * mix(0.82, 1.04, bark_luma) * mix(1.0, 0.34, lenticel * 0.55);
			col = mix(dark_bark, birch_bark, is_birch);
		}
		col = mix(col, vec3(0.80, 0.84, 0.90), weather_snow * 0.45 * smoothstep(0.55, 0.90, under));
		ROUGHNESS = 0.94;
		SPECULAR = 0.14;
		BACKLIGHT = vec3(0.0);
	}

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	METALLIC = 0.0;
}
