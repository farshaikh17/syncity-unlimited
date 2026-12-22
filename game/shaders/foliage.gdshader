shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float wind_strength = 0.16;

varying float v_height;

void vertex() {
	v_height = clamp(VERTEX.y / 6.0, 0.0, 1.0);
	vec3 inst_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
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
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	// Leaves scatter light, so bend the hard facet normals toward the sky for a softer, brighter crown.
	vec3 up_v = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(NORMAL, up_v, 0.38 * step(0.12, v_height)));
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	BACKLIGHT = col * 0.45;
}
