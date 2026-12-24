shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_leaf_maps = true;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	if (UV2.x > 0.5) {
		vec4 detail = texture(leaves, UV);
		vec2 shape = fract(UV * 2.0) - 0.5;
		if ((use_leaf_maps && detail.a < 0.52) || (!use_leaf_maps && abs(shape.x) + abs(shape.y) > 0.52)) {
			discard;
		}
		ALBEDO = use_leaf_maps ? detail.rgb * mix(vec3(0.47, 0.55, 0.37), vec3(0.66, 0.71, 0.49), COLOR.g) : base;
		BACKLIGHT = ALBEDO * 0.23;
		vec3 up = (VIEW_MATRIX * vec4(0, 1, 0, 0)).xyz;
		NORMAL = normalize(mix(NORMAL, up, 0.38));
	} else {
		NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
		vec2 uv = vec2(atan(local_pos.z, local_pos.x) / 3.14159, local_pos.y * 0.75);
		ALBEDO = use_leaf_maps ? mix(base, texture(bark, uv).rgb, 0.68) : base;
	}
	ROUGHNESS = 0.88;
}
