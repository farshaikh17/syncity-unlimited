shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

// COLOR.rgb = sRGB tint. COLOR.a = kind: 1.0 broad leaves, 0.5 needles and other evergreens, 0.0 bark and stone.
// Quaternius stylized low-poly trees use clean vertex colours, volumetric geometric lobes, and zero alpha discards.
uniform float wind_strength = 0.16;
uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bark_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_textures = false;

global uniform float detail_level;
global uniform float weather_snow;
global uniform float season_autumn;
global uniform float season_bare;

varying float v_height;
varying float v_tint;
varying float v_tint2;
varying vec3 v_local;
varying vec3 v_local_n;

void vertex() {
	v_height = clamp(VERTEX.y / 6.5, 0.0, 1.0);
	vec3 inst_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_tint = fract(sin(dot(inst_pos.xz, vec2(12.9898, 78.233))) * 43758.5453);
	v_tint2 = fract(sin(dot(inst_pos.xz, vec2(39.3468, 11.135))) * 24634.6345);
	v_local = VERTEX + vec3(v_tint * 37.0, 0.0, v_tint2 * 53.0);
	v_local_n = NORMAL;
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
	vec3 up_v = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;

	// Per-tree colour variety: subtly warmer or cooler, lighter or darker than its neighbour.
	vec3 own = mix(vec3(0.88, 0.98, 0.98), vec3(1.10, 1.02, 0.90), v_tint) * mix(0.92, 1.08, v_tint2);

	vec3 col = base;
	float under = clamp(v_local_n.y * 0.5 + 0.5, 0.0, 1.0);

	if (leaves > 0.5) {
		// Clean stylized Quaternius low-poly foliage: solid colors with subtle lighting and seasonal shifts.
		col *= own;

		// Autumn yellowing/orange/red for broad-leaved species only.
		vec3 fall = mix(vec3(0.55, 0.30, 0.06), vec3(0.60, 0.15, 0.05), step(0.6, v_tint));
		fall = mix(vec3(0.60, 0.48, 0.08), fall, step(0.3, v_tint));
		float fall_amt = clamp(season_autumn * 1.5 - v_tint2 * 0.6, 0.0, 0.9) * broad;
		col = mix(col, fall, fall_amt);

		// Winter bareness tone shift.
		col = mix(col, vec3(0.12, 0.12, 0.08), season_bare * broad * 0.35);

		// Volumetric top-down lighting contrast.
		col *= mix(0.70, 1.10, under);

		// Winter snow dusting on upward-facing facets.
		col = mix(col, vec3(0.85, 0.88, 0.94), weather_snow * 0.85 * smoothstep(0.40, 0.85, under));

		// Smooth normal curve for soft toon lighting while preserving faceted low-poly silhouette.
		NORMAL = normalize(mix(NORMAL, up_v, 0.20));
		ROUGHNESS = 0.88;
		SPECULAR = 0.15;
		BACKLIGHT = col * 0.22;
	} else {
		// Solid bark, stone, or grass tuft.
		NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
		col = mix(col, vec3(0.85, 0.88, 0.94), weather_snow * 0.45 * smoothstep(0.55, 0.90, under));
		ROUGHNESS = 0.92;
		SPECULAR = 0.12;
		BACKLIGHT = vec3(0.0);
	}

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	METALLIC = 0.0;
}
