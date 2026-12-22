shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

uniform vec3 smoke_color = vec3(0.70, 0.71, 0.72);
uniform float opacity = 0.24;

void fragment() {
	float fres = pow(clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
	ALBEDO = smoke_color;
	ALPHA = fres * opacity;
}
