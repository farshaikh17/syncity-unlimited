shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

global uniform float weather_wet;
global uniform float weather_snow;
global uniform float street_surface_maps;
uniform sampler2D asphalt_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_roughness : filter_linear_mipmap, repeat_enable;
uniform sampler2D paving_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D paving_roughness : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_roughness : filter_linear_mipmap, repeat_enable;

// Material kind encoded in COLOR.a (rounded): 0.0=asphalt, 0.35=sidewalk concrete, 0.7=marking/paint, 0.86=kerb, 0.96=grass strips or concrete.
// UV.x = metres from the middle of a straight road, UV.y = half its width (0 where traffic does not run straight)
// On kerbs UV carries the direction along the kerb so its joints cross the stone, including on curving streets.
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

	// How many metres one pixel covers: fine texture fades out before it can flicker.
	float px = max(length(dFdx(xz)), length(dFdy(xz)));
	float fine = 1.0 - smoothstep(0.10, 0.45, px);
	float broad = noise2(xz * 0.11 + 3.7);
	float mapped = street_surface_maps * (1.0 - smoothstep(0.036, 0.22, px));
	vec3 world_x = vec3(1.0, 0.0, 0.0);
	vec3 world_z = vec3(0.0, 0.0, 1.0);
	mat3 view_rotation = mat3(VIEW_MATRIX);
	mat3 world_rotation = mat3(INV_VIEW_MATRIX);

	if (kind < 0.2) {
		// Asphalt: grey and a little warm, worn paler where wheels run, dark in the gutters, with a few repaired patches.
		float grit = (noise2(xz * 5.5) - 0.5) * 0.23 * fine;
		// Aged areas and darker resurfacing, persistent across chunk boundaries.
		float repair_noise = noise2(xz * 0.21 + 11.4);
		float seam = smoothstep(0.58, 0.66, repair_noise);
		float repair_edge = (smoothstep(0.57, 0.60, repair_noise) - smoothstep(0.64, 0.69, repair_noise)) * fine;
		base_c *= 0.79 + grit + (broad - 0.5) * 0.24 - seam * 0.19 - repair_edge * 0.09;
		if (UV.y > 0.1) {
			float x = abs(UV.x);
			// Two lanes each way on wide roads, one on narrow ones. The oil line in the middle of a lane is dark, the wheel tracks are pale.
			float lanes = UV.y > 3.0 ? 2.0 : 1.0;
			float lane = fract(x / UV.y * lanes);
			float tracks = 1.0 - smoothstep(0.0, 0.23, abs(abs(lane - 0.5) - 0.25));
			float oil = 1.0 - smoothstep(0.0, 0.14, abs(lane - 0.5));
			base_c *= 1.0 + tracks * 0.12 - oil * 0.12;
			base_c *= 1.0 - 0.28 * smoothstep(UV.y - 0.55, UV.y - 0.05, x);
		}
		vec2 cell = floor(xz / 16.0);
		vec2 f = (fract(xz / 16.0) - vec2(0.5)) * 16.0;
		float manhole = (1.0 - smoothstep(0.40, 0.40 + max(px, 0.05), length(f - vec2(1.1, 0.7)))) * step(0.72, hash21(cell));
		base_c *= 1.0 - manhole * 0.45;
		rough = mix(0.90, 0.70, max(seam * 0.4, manhole));
		if (mapped > 0.0) {
			vec2 tile = xz / 2.15;
			vec3 scan = texture(asphalt_color, tile).rgb / vec3(0.091, 0.082, 0.061);
			base_c *= mix(vec3(1.0), clamp(scan, vec3(0.45), vec3(1.82)), mapped * 0.69);
			NORMAL = road_map_normal(NORMAL, texture(asphalt_normal, tile).xy * 2.0 - 1.0, world_x, world_z, view_rotation, mapped * 0.34);
			rough = mix(rough, clamp(texture(asphalt_roughness, tile).r, 0.70, 0.98), mapped * 0.67);
		}
	} else if (kind < 0.5) {
		// Paving slabs, each a slightly different shade.
		vec2 slab = xz / 1.2;
		vec2 edge = abs(fract(slab) - 0.5);
		float joint = smoothstep(0.47 - min(px / 1.2, 0.10), 0.49, max(edge.x, edge.y)) * fine;
		base_c *= 1.0 + (hash21(floor(slab)) - 0.5) * 0.16 * fine - joint * 0.30 + (broad - 0.5) * 0.24;
		rough = 0.86;
		if (mapped > 0.0) {
			vec2 tile = xz / 1.8 + 0.5;
			vec3 scan = texture(paving_color, tile).rgb / vec3(0.224, 0.177, 0.071);
			base_c *= mix(vec3(1.0), clamp(scan, vec3(0.52), vec3(1.43)), mapped * 0.44);
			NORMAL = road_map_normal(NORMAL, texture(paving_normal, tile).xy * 2.0 - 1.0, world_x, world_z, view_rotation, mapped * 0.18);
			rough = mix(rough, clamp(texture(paving_roughness, tile).r, 0.65, 0.95), mapped * 0.58);
		}
	} else if (kind < 0.82) {
		// Road paint, worn thin in places.
		base_c *= 0.88 + 0.15 * noise2(xz * 2.2) - 0.31 * fine * smoothstep(0.61, 0.84, noise2(xz * 13.1));
		rough = 0.72;
	} else if (kind < 0.90) {
		vec2 heading = length(UV) > 0.5 ? normalize(UV) : vec2(1.0, 0.0);
		float along = dot(xz, heading);
		float joint = 1.0 - smoothstep(0.007, 0.028 + px * 0.45, abs(fract(along / 1.1 + 0.5) - 0.5));
		base_c *= (0.90 + hash21(vec2(floor(along / 1.1 + 0.5), 817.0)) * 0.19) * (1.0 - joint * fine * 0.36);
		if (mapped > 0.0) {
			vec3 world_u = vec3(heading.x, 0.0, heading.y);
			bool upright = abs((world_rotation * NORMAL).y) < 0.6;
			vec3 world_v = upright ? vec3(0.0, 1.0, 0.0) : vec3(-heading.y, 0.0, heading.x);
			vec2 tile = vec2(along, dot(v_world_pos, world_v)) / 0.92;
			vec3 scan = texture(stone_color, tile).rgb / vec3(0.369, 0.320, 0.247);
			base_c *= mix(vec3(1.0), clamp(scan, vec3(0.58), vec3(1.35)), mapped * 0.48);
			NORMAL = road_map_normal(NORMAL, texture(stone_normal, tile).xy * 2.0 - 1.0, world_u, world_v, view_rotation, mapped * 0.25);
			rough = mix(rough, clamp(texture(stone_roughness, tile).r, 0.63, 0.95), mapped * 0.58);
		}
	} else {
		// Grass strips, kerb stones and concrete.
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
