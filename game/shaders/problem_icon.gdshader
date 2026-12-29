shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, fog_disabled, cull_disabled, shadows_disabled;

// COLOR.rgb = badge colour, INSTANCE_CUSTOM.x = glyph (0 bolt, 1 drop, 2 briefcase, 3 empty house, 4 warning, 5 coin)
uniform float pixels = 22.0;

varying flat int v_glyph;

void vertex() {
	v_glyph = int(INSTANCE_CUSTOM.x + 0.5);
	vec4 view = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	// abs(): some render targets flip Y in the projection.
	// Constant screen size, capped so icons never grow bigger than the building they mark.
	float meters_per_pixel = 2.0 * -view.z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float size = clamp(meters_per_pixel * pixels, 0.5, 26.0);
	view.xyz += vec3(VERTEX.xy * size, 0.0);
	VERTEX = view.xyz;
	POSITION = PROJECTION_MATRIX * view;
}

float box(vec2 p, vec2 c, vec2 h) {
	vec2 d = abs(p - c) - h;
	return max(d.x, d.y);
}

float seg(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r = length(p);
	float g = 1.0;
	if (v_glyph == 0) {
		g = min(min(seg(p, vec2(0.14, 0.52), vec2(-0.20, 0.02), 0.09), seg(p, vec2(-0.20, 0.02), vec2(0.20, 0.02), 0.09)), seg(p, vec2(0.20, 0.02), vec2(-0.12, -0.52), 0.09));
	} else if (v_glyph == 1) {
		float t = clamp((p.y + 0.16) / 0.66, 0.0, 1.0);
		g = min(length(p - vec2(0.0, -0.16)) - 0.32, max(abs(p.x) - mix(0.31, 0.0, t), max(-0.16 - p.y, p.y - 0.5)));
	} else if (v_glyph == 2) {
		g = min(box(p, vec2(0.0, -0.08), vec2(0.42, 0.27)), max(box(p, vec2(0.0, 0.26), vec2(0.18, 0.13)), -box(p, vec2(0.0, 0.24), vec2(0.10, 0.07))));
	} else if (v_glyph == 4) {
		// A warning triangle with its mark.
		g = min(min(seg(p, vec2(0.0, 0.50), vec2(-0.50, -0.34), 0.07), seg(p, vec2(-0.50, -0.34), vec2(0.50, -0.34), 0.07)), seg(p, vec2(0.50, -0.34), vec2(0.0, 0.50), 0.07));
		g = min(g, min(seg(p, vec2(0.0, 0.18), vec2(0.0, -0.04), 0.07), length(p - vec2(0.0, -0.20)) - 0.075));
	} else if (v_glyph == 5) {
		g = min(abs(length(p) - 0.46) - 0.07, min(seg(p, vec2(0.0, 0.20), vec2(0.0, -0.08), 0.08), length(p - vec2(0.0, -0.26)) - 0.09));
	} else {
		float roof = max(abs(p.x) - (0.52 - p.y) * 1.05, max(0.05 - p.y, p.y - 0.5));
		g = max(min(roof, box(p, vec2(0.0, -0.18), vec2(0.34, 0.26))), -box(p, vec2(0.0, -0.26), vec2(0.10, 0.18)));
	}
	float aa = fwidth(r) * 1.2;
	float disc = 1.0 - smoothstep(0.92 - aa, 0.92, r);
	float inner = 1.0 - smoothstep(0.80 - aa, 0.80, r);
	float glyph = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, g);
	vec3 badge = mix(vec3(1.0), pow(COLOR.rgb, vec3(2.2)), inner);
	ALBEDO = mix(badge, vec3(1.0), glyph);
	ALPHA = disc * 0.95;
}
