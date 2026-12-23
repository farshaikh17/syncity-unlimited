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
