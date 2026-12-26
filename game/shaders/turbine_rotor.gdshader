shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform float spin_speed = 1.3;
uniform float spin_time = 0.0;

void vertex() {
	float a = (spin_time > 0.0 ? spin_time : TIME * spin_speed) + INSTANCE_CUSTOM.x * TAU;
	float s = sin(a);
	float c = cos(a);
	mat2 r = mat2(vec2(c, s), vec2(-s, c));
	VERTEX.xy = r * VERTEX.xy;
	NORMAL.xy = r * NORMAL.xy;
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.5;
}
