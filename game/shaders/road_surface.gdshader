shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

global uniform float weather_wet;
global uniform float weather_snow;
global uniform float detail_level;
uniform sampler2D asphalt_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_roughness : filter_linear_mipmap, repeat_enable;
uniform sampler2D paving_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D paving_roughness : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_roughness : filter_linear_mipmap, repeat_enable;

// Material kind encoded in COLOR.a (rounded): 0.0=asphalt, 0.35=sidewalk concrete, 0.7=marking/paint, 0.86=kerb stone, 0.96=grass strips, drains, bridge concrete.
// UV.x = metres from the middle of a straight road, UV.y = half its width (0 where traffic does not run straight)
// On kerbs UV carries the unit direction along the kerb so its joints cross the stone, including on curving streets.
varying vec3 v_world_pos;

vec3 road_map_normal(vec3 normal, vec2 slope, vec3 world_u, vec3 world_v, mat3 view_rotation, float strength) {
	vec3 relief = view_rotation * (world_u * slope.x + world_v * slope.y);
	return normalize(normal + (relief - normal * dot(normal, relief)) * strength);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base_c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	float kind = COLOR.a;
	vec2 xz = v_world_pos.xz;
	float rough = 0.88;

	// How many metres one pixel covers: fine detail fades out before it can flicker.
	float px = max(length(dFdx(xz)), length(dFdy(xz)));
	float fine = 1.0 - smoothstep(0.14, 0.55, px);
	float mid_vis = 1.0 - smoothstep(0.32, 1.05, px);
	float broad = noise2(xz * 0.09 + 3.7);
	float mapped = detail_level * (1.0 - smoothstep(0.06, 0.34, px));
	vec3 world_x = vec3(1.0, 0.0, 0.0);
	vec3 world_z = vec3(0.0, 0.0, 1.0);
	mat3 view_rotation = mat3(VIEW_MATRIX);
	mat3 world_rotation = mat3(INV_VIEW_MATRIX);

	if (kind < 0.2) {
		// Asphalt: crisp neutral-grey mineral aggregate with darker polished wheel tracks, tar-sealed rectangular patches, and a dark gutter shadow line.
		float grit = (noise2(xz * 6.5) - 0.5) * 0.14 * fine;
		float coarse = (noise2(xz * 1.4 + 7.1) - 0.5) * 0.10 * mid_vis;
		// Rectangular resurfacing patches aligned to road grid with thin dark bitumen seams.
		vec2 p_size = vec2(4.4, 3.8);
		vec2 p_cell = floor(xz / p_size);
		vec2 p_uv = fract(xz / p_size);
		float p_rng = hash21(p_cell + vec2(3.1, 7.7));
		float is_patch = step(0.76, p_rng);
		float p_pad_x = 0.08 + 0.14 * hash21(p_cell + vec2(11.3, 2.5));
		float p_pad_y = 0.08 + 0.16 * hash21(p_cell + vec2(5.9, 13.7));
		vec2 d_lo = p_uv - vec2(p_pad_x, p_pad_y);
		vec2 d_hi = (1.0 - vec2(p_pad_x, p_pad_y)) - p_uv;
		float p_dist = min(min(d_lo.x, d_hi.x) * p_size.x, min(d_lo.y, d_hi.y) * p_size.y);
		float patch_mask = smoothstep(-0.02, 0.04, p_dist) * is_patch * mid_vis;
		float patch_seam = (1.0 - smoothstep(0.015, 0.065 + px * 0.5, abs(p_dist))) * is_patch * fine;
		// Subtle older broad weathering on top of rectangular patches.
		float age_var = (broad - 0.5) * 0.18 - patch_mask * 0.28 - patch_seam * 0.34;
		base_c *= 0.72 + grit + coarse + age_var;
		rough = mix(0.91, 0.68, patch_mask);
		if (UV.y > 0.1) {
			float x = abs(UV.x);
			float lanes = UV.y > 3.0 ? 2.0 : 1.0;
			float lane = fract(x / UV.y * lanes);
			// Darker rubberized/polished twin wheel tracks per lane, faint oil line in the middle, lighter untrafficked edges.
			float tracks = 1.0 - smoothstep(0.0, 0.20, abs(abs(lane - 0.5) - 0.24));
			float oil = 1.0 - smoothstep(0.0, 0.10, abs(lane - 0.5));
			base_c *= 1.0 - tracks * 0.20 - oil * 0.08;
			rough = mix(rough, 0.72, tracks * 0.65);
			// Crisp gutter contact shadow & grime right beside the kerb so the raised edge always reads.
			float gutter = smoothstep(UV.y - 0.72, UV.y - 0.04, x);
			float kerb_ao = smoothstep(UV.y - 0.22, UV.y, x);
			base_c *= 1.0 - gutter * 0.26 - kerb_ao * 0.30;
		}
		// Cast-iron manhole covers placed off-centre in lanes so they read from street and play height.
		vec2 cell = floor(xz / 14.0);
		vec2 f = (fract(xz / 14.0) - vec2(0.5)) * 14.0;
		float mh_keep = step(0.42, hash21(cell + vec2(17.0, 9.0)));
		vec2 mh_off = vec2(mix(-1.1, 1.1, hash21(cell + 4.2)), mix(-1.2, 1.2, hash21(cell + 8.7)));
		float mh_d = length(f - mh_off);
		float mh_collar = (1.0 - smoothstep(0.44, 0.62 + px * 0.5, mh_d)) * mh_keep * mid_vis;
		float mh_lid = (1.0 - smoothstep(0.39, 0.43 + px * 0.5, mh_d)) * mh_keep * mid_vis;
		float mh_rim = (1.0 - smoothstep(0.025, 0.06 + px * 0.4, abs(mh_d - 0.39))) * mh_keep * fine;
		float mh_hatch = step(0.66, max(abs(fract((f.x - mh_off.x) * 8.0) - 0.5), abs(fract((f.y - mh_off.y) * 8.0) - 0.5))) * mh_lid * fine;
		base_c = mix(base_c, base_c * 0.68, mh_collar * 0.55);
		base_c = mix(base_c, vec3(0.065, 0.068, 0.072) * (1.0 - 0.28 * mh_hatch), mh_lid);
		base_c *= 1.0 - mh_rim * 0.45;
		rough = mix(rough, 0.56, mh_lid);
		if (mapped > 0.0) {
			vec2 tile = xz / 2.6;
			vec3 scan = texture(asphalt_color, tile).rgb / vec3(0.192, 0.192, 0.192);
			base_c *= mix(vec3(1.0), clamp(scan, vec3(0.55), vec3(1.55)), mapped * 0.72);
			NORMAL = road_map_normal(NORMAL, texture(asphalt_normal, tile).xy * 2.0 - 1.0, world_x, world_z, view_rotation, mapped * 0.42);
			rough = mix(rough, clamp(texture(asphalt_roughness, tile).r, 0.66, 0.98), mapped * 0.55);
		}
	} else if (kind < 0.5) {
		// Concrete paving slabs: clean 1.2 m grid flags with crisp dark mortar joints and gentle brushed concrete texture (no cobble noise).
		vec2 slab = xz / 1.2;
		vec2 slab_id = floor(slab);
		vec2 edge = abs(fract(slab) - 0.5);
		float max_e = max(edge.x, edge.y);
		float j_w = 0.028 + min(px / 1.2, 0.045);
		float joint = smoothstep(0.5 - j_w - 0.012, 0.5 - j_w * 0.35, max_e) * mid_vis;
		float bevel_hi = (smoothstep(0.455, 0.470, max_e) - smoothstep(0.470, 0.486, max_e)) * fine;
		float slab_var = (hash21(slab_id) - 0.5) * 0.18 * mid_vis;
		float weather = (broad - 0.5) * 0.16 + (noise2(xz * 0.65 + 4.3) - 0.5) * 0.08 * mid_vis;
		base_c *= clamp(1.0 + slab_var + weather + bevel_hi * 0.09 - joint * 0.44, 0.35, 1.30);
		rough = mix(0.86, 0.96, joint);
		if (mapped > 0.0) {
			vec2 tile = xz / 2.4 + 0.37;
			vec3 scan = texture(paving_color, tile).rgb / vec3(0.369, 0.320, 0.247);
			base_c *= mix(vec3(1.0), clamp(scan, vec3(0.68), vec3(1.30)), mapped * 0.46);
			NORMAL = road_map_normal(NORMAL, texture(paving_normal, tile).xy * 2.0 - 1.0, world_x, world_z, view_rotation, mapped * 0.20);
			rough = mix(rough, clamp(texture(paving_roughness, tile).r, 0.72, 0.96), mapped * 0.45);
		}
	} else if (kind < 0.82) {
		// Road paint: crisp traffic white with light weathered chipping close up.
		float chip = smoothstep(0.68, 0.88, noise2(xz * 11.5)) * fine;
		base_c *= 0.94 + 0.09 * noise2(xz * 2.6) - 0.22 * chip;
		rough = mix(0.68, 0.88, chip);
	} else if (kind < 0.90) {
		// Kerb stone: directional expansion joints every 0.95 m, subtle stone tint variation, and darkened upright riser.
		vec2 heading = length(UV) > 0.5 ? normalize(UV) : vec2(1.0, 0.0);
		float along = dot(xz, heading);
		float stone_idx = floor(along / 0.95 + 0.5);
		float joint = (1.0 - smoothstep(0.012, 0.036 + px * 0.5, abs(fract(along / 0.95 + 0.5) - 0.5))) * mid_vis;
		bool upright = abs((world_rotation * NORMAL).y) < 0.55;
		float riser_ao = upright ? 0.78 : 1.0;
		base_c *= (0.91 + hash21(vec2(stone_idx, 817.0)) * 0.18) * (1.0 - joint * 0.42) * riser_ao;
		rough = mix(0.84, 0.95, joint);
		if (mapped > 0.0) {
			vec3 world_u = vec3(heading.x, 0.0, heading.y);
			vec3 world_v = upright ? vec3(0.0, 1.0, 0.0) : vec3(-heading.y, 0.0, heading.x);
			vec2 tile = vec2(along, dot(v_world_pos, world_v)) / 1.15;
			vec3 scan = texture(stone_color, tile).rgb / vec3(0.199, 0.163, 0.127);
			base_c *= mix(vec3(1.0), clamp(scan, vec3(0.62), vec3(1.38)), mapped * 0.50);
			NORMAL = road_map_normal(NORMAL, texture(stone_normal, tile).xy * 2.0 - 1.0, world_u, world_v, view_rotation, mapped * 0.30);
			rough = mix(rough, clamp(texture(stone_roughness, tile).r, 0.68, 0.95), mapped * 0.50);
		}
	} else {
		// Grass strips, drains and bridge concrete.
		float green = smoothstep(0.03, 0.12, base_c.g - max(base_c.r, base_c.b));
		base_c *= 1.0 + (noise2(xz * mix(0.9, 2.6, green)) - 0.5) * mix(0.12, 0.42, green);
		rough = 0.90;
	}

	// Wet roads are darker and shine; snow settles on pavements first and is partly ploughed off the streets.
	float is_street = 1.0 - step(0.2, kind);
	base_c *= 1.0 - 0.34 * weather_wet * (0.6 + 0.4 * is_street);
	rough = mix(rough, 0.07, weather_wet * (0.55 + 0.4 * is_street));
	if (weather_snow > 0.01) {
		float snow_r = weather_snow * mix(0.9, 0.4, is_street) * (0.8 + 0.2 * noise2(xz * 1.7));
		base_c = mix(base_c, vec3(0.78, 0.80, 0.84), clamp(snow_r, 0.0, 1.0));
		rough = mix(rough, 0.75, clamp(snow_r, 0.0, 1.0));
	}

	ALBEDO = clamp(base_c, vec3(0.0), vec3(1.0));
	ROUGHNESS = rough;
	METALLIC = 0.0;
}
