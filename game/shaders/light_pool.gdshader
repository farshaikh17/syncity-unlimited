shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;

uniform float intensity = 0.0;
uniform vec3 light_color : source_color = vec3(1.0, 0.76, 0.42);

void fragment() {
	vec2 d = UV * 2.0 - vec2(1.0);
	float r = length(d);
	// A soft middle and a long faint edge: no hot spot, no visible rim.
	float falloff = pow(clamp(1.0 - r * r, 0.0, 1.0), 3.0) * 0.65;
	ALBEDO = light_color * falloff * intensity;
	ALPHA = falloff * clamp(intensity, 0.0, 1.0);
}
