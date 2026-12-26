shader_type canvas_item;
// Frosted glass backing for Daylight floating panels (brief 50).
// Reads the screen behind the panel, applies a smooth blur (~22 px radius scaled by blur_radius),
// tints with panel_color, clips to rounded_rect corners, and draws a crisp 1 px edge with an
// optional brighter top highlight for dark mode.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 panel_color : source_color = vec4(0.973, 0.980, 0.992, 0.86);
uniform vec4 border_color : source_color = vec4(1.0, 1.0, 1.0, 0.90);
uniform vec4 top_edge_color : source_color = vec4(1.0, 1.0, 1.0, 0.90);
uniform float corner_radius = 18.0;
uniform float border_width = 1.0;
uniform float blur_radius = 22.0;
uniform float blur_strength = 1.0; // 1.0 = frosted blur, 0.0 = flat solid tint
uniform float saturation = 1.25;
uniform vec2 rect_size = vec2(200.0, 64.0);

float rounded_box_sdf(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 half_size = rect_size * 0.5;
	float r = min(corner_radius, min(half_size.x, half_size.y));
	vec2 p = UV * rect_size - half_size;
	float dist = rounded_box_sdf(p, half_size - vec2(0.5), r);
	if (dist > 0.75) {
		discard;
	}
	float edge_aa = clamp(0.75 - dist, 0.0, 1.0);

	vec3 bg = panel_color.rgb;
	float alpha = panel_color.a;
	if (blur_strength > 0.01) {
		vec2 px = SCREEN_PIXEL_SIZE;
		float rad = blur_radius * blur_strength;
		// 13-tap Gaussian-weighted disc sample at mip 2 for cheap, smooth ~22 px frosted blur.
		vec3 sum = textureLod(screen_texture, SCREEN_UV, 2.0).rgb * 0.18;
		float w = 0.18;
		const vec2 OFFSETS[12] = vec2[12](
			vec2( 0.50,  0.00), vec2(-0.50,  0.00), vec2( 0.00,  0.50), vec2( 0.00, -0.50),
			vec2( 0.87,  0.50), vec2(-0.87,  0.50), vec2( 0.87, -0.50), vec2(-0.87, -0.50),
			vec2( 0.50,  0.87), vec2(-0.50,  0.87), vec2( 0.50, -0.87), vec2(-0.50, -0.87)
		);
		for (int i = 0; i < 12; i++) {
			float weight = i < 4 ? 0.095 : 0.055;
			vec2 suv = clamp(SCREEN_UV + OFFSETS[i] * rad * px, vec2(0.001), vec2(0.999));
			sum += textureLod(screen_texture, suv, 2.5).rgb * weight;
			w += weight;
		}
		vec3 blurred = sum / w;
		float luma = dot(blurred, vec3(0.2126, 0.7152, 0.0722));
		blurred = mix(vec3(luma), blurred, saturation);
		bg = mix(blurred, panel_color.rgb, panel_color.a);
		alpha = 1.0;
	}

	// Crisp 1 px perimeter border with brighter top highlight.
	float in_border = smoothstep(-border_width - 0.8, -border_width + 0.3, dist);
	float top_factor = smoothstep(half_size.y * 0.1, -half_size.y * 0.85, p.y) * smoothstep(-r * 0.4, r * 0.1, half_size.y - abs(p.y));
	// Stronger highlight right along the top edge.
	float is_top = smoothstep(2.5, 0.0, UV.y * rect_size.y) * smoothstep(0.0, r * 0.5, min(UV.x * rect_size.x, (1.0 - UV.x) * rect_size.x));
	vec4 stroke = mix(border_color, top_edge_color, max(is_top, top_factor * 0.15));
	bg = mix(bg, stroke.rgb, in_border * stroke.a);
	COLOR = vec4(bg, alpha * edge_aa);
}
