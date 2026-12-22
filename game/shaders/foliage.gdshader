shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float wind_strength = 0.16;
global uniform float weather_snow;
global uniform float season_autumn;
global uniform float season_bare;

varying float v_height;
varying float v_tint;

void vertex() {
	v_height = clamp(VERTEX.y / 6.0, 0.0, 1.0);
	vec3 inst_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	v_tint = fract(sin(dot(inst_pos.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float phase = inst_pos.x * 0.13 + inst_pos.z * 0.17 + TIME * 1.45;
	float gust = sin(phase) * 0.65 + cos(phase * 0.63 + 1.4) * 0.35;
	float sway = v_height * v_height * wind_strength * gust;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
}

void fragment() {
	vec3 col = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	// Gentle canopy vertical gradient: deeper shaded undersides, brighter sunlit tops.
	col *= mix(0.76, 1.12, v_height);
	// Broad-leaved trees turn yellow, orange and red in autumn; conifers (dark) and bark stay as they are.
	float leafy = step(0.25, COLOR.r) * step(COLOR.r, COLOR.g + 0.02) * step(0.2, COLOR.g);
	vec3 fall = mix(vec3(0.55, 0.30, 0.06), vec3(0.62, 0.12, 0.05), step(0.6, v_tint));
	fall = mix(vec3(0.62, 0.50, 0.08), fall, step(0.3, v_tint));
	col = mix(col, fall * (0.8 + 0.4 * v_height), season_autumn * leafy * 0.95);
	col = mix(col, vec3(0.80, 0.84, 0.90), weather_snow * 0.55 * v_height);
	if (leafy > 0.5 && season_bare > 0.02 && season_bare * 1.15 > v_tint + 0.1 * v_height) {
		// Winter crowns are a net of bare twigs: most of the crown is see-through, the rest is grey-brown.
		vec2 cell = floor(FRAGCOORD.xy * 0.5);
		if (fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453) < 0.52) {
			discard;
		}
		col = mix(vec3(0.17, 0.13, 0.10), vec3(0.80, 0.84, 0.90), weather_snow * 0.55 * v_height) * mix(0.8, 1.15, v_height);
	}
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	// Leaves scatter light, so bend the hard facet normals toward the sky for a softer, brighter crown.
	vec3 up_v = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(NORMAL, up_v, 0.38 * step(0.12, v_height)));
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	BACKLIGHT = col * 0.45;
}
