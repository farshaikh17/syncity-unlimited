shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float night_factor = 0.0;

// COLOR.a encodes part type:
//   0.00 = paintable body (tinted by INSTANCE_CUSTOM / COLOR instance tint? Actually UV2.x == 1.0 uses COLOR, wait:
//          Godot multiplies vertex COLOR * INSTANCE_COLOR, so we pass paint tint in INSTANCE_CUSTOM.rgb!)
//   0.35 = glass window
//   0.65 = tire / dark trim
//   0.85 = fixed accent / cargo / chrome
//   0.95 = headlight (emits warm white at night)
//   1.00 = taillight (emits red at night)

varying vec4 v_inst_color;

void vertex() {
	v_inst_color = INSTANCE_CUSTOM;
}

void fragment() {
	float part = COLOR.a;
	vec3 base_c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float rough = 0.55;
	float metal = 0.15;
	vec3 em = vec3(0.0);

	if (part < 0.20) {
		vec3 tint = (dot(v_inst_color.rgb, vec3(1.0)) > 0.01) ? v_inst_color.rgb : vec3(0.7, 0.72, 0.75);
		base_c = pow(tint, vec3(2.2));
		rough = 0.30;
		metal = 0.35;
	} else if (part < 0.50) {
		base_c = vec3(0.06, 0.09, 0.13);
		rough = 0.10;
		metal = 0.30;
	} else if (part < 0.75) {
		rough = 0.88;
		metal = 0.05;
	} else if (part < 0.90) {
		rough = 0.45;
		metal = 0.25;
	} else if (part < 0.97) {
		em = vec3(1.0, 0.91, 0.68) * (night_factor * 4.2 + 0.12);
		rough = 0.20;
	} else {
		em = vec3(1.0, 0.15, 0.10) * (night_factor * 3.4 + 0.14);
		rough = 0.25;
	}

	ALBEDO = base_c;
	ROUGHNESS = rough;
	METALLIC = metal;
	EMISSION = em;
}
