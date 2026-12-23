// Optional batch-wide textures for tools/showcase_materials.gd.
uniform bool showcase_enabled = false;
uniform vec4 showcase_bounds;
uniform sampler2DArray showcase_colors : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray showcase_surfaces : repeat_enable, filter_linear_mipmap_anisotropic;

// Leave an eight-metre blend at the fixture edge so the sample can be inspected
// in wider shots without painting a hard rectangle onto the surrounding land.
float showcase_weight(vec2 p) {
	vec2 edge = min(p - showcase_bounds.xy, showcase_bounds.zw - p);
	return smoothstep(0.0, 8.0, min(edge.x, edge.y));
}

// Recover the tangent frame from the same metre UVs used to sample the map.
vec3 showcase_normal(vec3 n, vec3 p, vec2 uv, vec2 xy, float strength) {
	vec3 p_x = dFdx(p);
	vec3 p_y = dFdy(p);
	vec2 uv_x = dFdx(uv);
	vec2 uv_y = dFdy(uv);
	float orient = sign(uv_x.x * uv_y.y - uv_x.y * uv_y.x);
	vec3 t = (p_x * uv_y.y - p_y * uv_x.y) * orient;
	vec3 b = (p_y * uv_x.x - p_x * uv_y.x) * orient;
	t *= inversesqrt(max(dot(t, t), 1e-16));
	b *= inversesqrt(max(dot(b, b), 1e-16));
	return normalize(n + (t * xy.x + b * xy.y) * strength);
}
