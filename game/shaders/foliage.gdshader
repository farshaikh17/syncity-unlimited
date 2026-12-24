shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

// COLOR.rgb = sRGB tint. COLOR.a = kind: 1.0 broad leaves, 0.5 needles and other evergreens, 0.0 bark and stone.
uniform float wind_strength = 0.16;
// 1 = ragged leafy edges, 0 = plain crowns, for slow graphics chips.
global uniform float detail_level;
uniform sampler2D tree_sprigs : filter_linear_mipmap, repeat_disable;
global uniform float weather_snow;
global uniform float season_autumn;
global uniform float season_bare;

varying float v_height;
varying float v_tint;
varying float v_tint2;
varying vec3 v_local;
varying vec3 v_local_n;

void vertex() {
	v_height = clamp(VERTEX.y / 6.0, 0.0, 1.0);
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
	vec3 col = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float leaves = step(0.25, COLOR.a);
	float broad = step(0.75, COLOR.a);
	bool sprig = leaves > 0.5 && UV.x > 0.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	if (sprig) {
		vec4 scan = texture(tree_sprigs, UV);
		if (scan.a < mix(0.45, 0.29, smoothstep(0.005, 0.06, max(fwidth(UV.x), fwidth(UV.y))))) {
			discard;
		}
		col *= mix(0.44, 0.91, scan.r);
	}
	vec3 up_v = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;

	// Clumps of leaves: light tops, dark gaps between them. The noise fades to its middle value far away.
	vec3 an = abs(v_local_n);
	vec2 leaf_uv = an.y > 0.62 ? v_local.xz : (an.x > an.z ? v_local.zy : v_local.xy);
	vec3 clump = noise_slope(leaf_uv * 1.7);
	float fine = noise2(leaf_uv * 4.9 + 11.3);
	float leaf = clump.x * 0.6 + fine * 0.4;

	// Broad-leaved trees turn yellow, orange and red in autumn, each at its own moment.
	vec3 fall = mix(vec3(0.55, 0.30, 0.06), vec3(0.62, 0.12, 0.05), step(0.6, v_tint));
	fall = mix(vec3(0.62, 0.50, 0.08), fall, step(0.3, v_tint));
	col = mix(col, fall, clamp(season_autumn * 1.5 - v_tint2 * 0.6, 0.0, 0.9) * broad);
	// Winter: the trees that keep their leaves turn duller.
	col = mix(col, vec3(0.085, 0.10, 0.040), season_bare * broad * 0.45);

	// Every tree a little warmer or cooler, lighter or darker than the next one.
	vec3 own = mix(vec3(0.80, 0.95, 0.96), vec3(1.14, 1.04, 0.84), v_tint) * mix(0.84, 1.16, v_tint2);
	col *= mix(vec3(1.0), own, leaves);

	// Two trees in five thin out in winter and turn a soft russet, with small gaps between dry leaves.
	if (broad > 0.5 && season_bare * 0.4 > v_tint2) {
		if (leaf > 0.64 || (!sprig && detail_level > 0.5 && dot(NORMAL, VIEW) < (leaf - 0.30) * 1.4)) {
			discard;
		}
		col = mix(vec3(0.19, 0.125, 0.065), vec3(0.16, 0.15, 0.085), v_tint);
	} else if (!sprig && leaves > 0.5 && detail_level > 0.5) {
		// The rim of a crown is broken up by the leaves, so it never shows a smooth ball.
		float facing = dot(NORMAL, VIEW);
		if (facing < (leaf - 0.36) * 1.25) {
			discard;
		}
	}

	float under = (sprig ? abs(v_local_n.y) : v_local_n.y) * 0.5 + 0.5;
	col *= mix(1.0, mix(0.55, 1.12, under) * mix(0.36, 1.34, smoothstep(0.22, 0.78, leaf)), leaves * (sprig ? 0.38 : 1.0));
	col = mix(col, vec3(0.80, 0.84, 0.90), weather_snow * 0.75 * smoothstep(0.45, 0.85, under + (leaf - 0.5) * 0.5));

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	// Leaves scatter light, so bend the normals toward the sky for a softer, brighter crown.
	vec3 rough_n = NORMAL + (VIEW_MATRIX * vec4(clump.y, 0.0, clump.z, 0.0)).xyz * 0.9 * leaves;
	if (sprig) {
		vec3 lit_n = dot(NORMAL, up_v) < 0.0 ? -NORMAL : NORMAL;
		NORMAL = normalize(mix(lit_n, up_v, 0.52));
	} else {
		NORMAL = normalize(mix(rough_n, up_v, 0.30 * leaves));
	}
	ROUGHNESS = 0.90;
	SPECULAR = 0.25;
	METALLIC = 0.0;
	BACKLIGHT = col * 0.30 * leaves;
}
