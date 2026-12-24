shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float night_factor = 0.0;
uniform bool showcase_glass = false;

// UV2.x = part: 0 paint, 1 glass, 2 dark trim/tyre, 3 headlight, 4 tail light, 5 light trim, 6 taxi sign, 7 load or rider, 8 canvas roof
void fragment() {
	int part = int(UV2.x + 0.5);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.34;
	METALLIC = 0.15;
	vec3 em = vec3(0.0);
	if (part == 1) {
		c = vec3(0.035, 0.05, 0.065);
		ROUGHNESS = 0.1;
		METALLIC = 0.3;
		if (showcase_glass) {
			float facing = max(dot(NORMAL, VIEW), 0.0);
			vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
			float sky = smoothstep(-0.16, 0.45, reflected.y);
			vec3 surroundings = mix(vec3(0.115, 0.121, 0.115), vec3(0.29, 0.36, 0.41), sky);
			float fresnel = mix(0.22, 0.69, pow(1.0 - facing, 2.2));
			c = mix(c, surroundings, fresnel);
			ROUGHNESS = 0.19;
			METALLIC = 0.0;
			SPECULAR = 0.17;
		}
	} else if (part == 2) {
		c = vec3(0.022);
		ROUGHNESS = 0.85;
		METALLIC = 0.0;
	} else if (part == 3) {
		c = vec3(0.75, 0.75, 0.70);
		em = vec3(1.0, 0.93, 0.76) * 3.0 * night_factor;
	} else if (part == 4) {
		c = vec3(0.42, 0.02, 0.02);
		em = vec3(1.0, 0.06, 0.03) * 1.6 * night_factor;
	} else if (part == 5) {
		c = vec3(0.52, 0.53, 0.53);
	} else if (part == 6) {
		c = vec3(0.9, 0.7, 0.2);
		em = c * 1.2 * night_factor;
	} else if (part == 7) {
		// Loads and riders' clothes: a paler shade of the paint, turned so that it differs from the cab.
		c = mix(c.gbr, vec3(0.42, 0.40, 0.36), 0.45);
		ROUGHNESS = 0.7;
		METALLIC = 0.0;
	} else if (part == 8) {
		c = vec3(0.80, 0.50, 0.03);
		ROUGHNESS = 0.75;
		METALLIC = 0.0;
	}
	ALBEDO = c;
	EMISSION = em;
}
