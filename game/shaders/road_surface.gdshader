shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"
#include "res://game/shaders/showcase_surface.gdshaderinc"

global uniform float weather_wet;
global uniform float weather_snow;

// Material kind encoded in COLOR.a (rounded): 0.0=asphalt, 0.35=sidewalk concrete, 0.7=marking/paint, 1.0=grass strips, kerbs, bridge concrete.
// UV.x = metres from the middle of a straight road, UV.y = half its width (0 where traffic does not run straight)
varying vec3 v_world_pos;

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

	if (kind < 0.2) {
		// Asphalt: grey and a little warm, worn paler where wheels run, dark in the gutters, with a few repaired patches.
		float grit = (noise2(xz * 5.5) - 0.5) * 0.23 * fine;
		// Aged areas and darker resurfacing, persistent across chunk boundaries.
		float repair_noise = noise2(xz * 0.21 + 11.4);
		float seam = smoothstep(0.58, 0.66, repair_noise);
		float repair_edge = (smoothstep(0.57, 0.60, repair_noise) - smoothstep(0.64, 0.69, repair_noise)) * fine;
		base_c *= 1.0 + grit + (broad - 0.5) * 0.38 - seam * 0.24 - repair_edge * 0.11;
		if (UV.y > 0.1) {
			float x = abs(UV.x);
			// Two lanes each way on wide roads, one on narrow ones. The oil line in the middle of a lane is dark, the wheel tracks are pale.
			float lanes = UV.y > 3.0 ? 2.0 : 1.0;
			float lane = fract(x / UV.y * lanes);
			float tracks = 1.0 - smoothstep(0.0, 0.23, abs(abs(lane - 0.5) - 0.25));
			float oil = 1.0 - smoothstep(0.0, 0.14, abs(lane - 0.5));
			base_c *= 1.0 + tracks * 0.17 - oil * 0.16;
			base_c *= 1.0 - 0.28 * smoothstep(UV.y - 0.55, UV.y - 0.05, x);
		}
		vec2 cell = floor(xz / 16.0);
		vec2 f = (fract(xz / 16.0) - vec2(0.5)) * 16.0;
		float manhole = (1.0 - smoothstep(0.40, 0.40 + max(px, 0.05), length(f - vec2(1.1, 0.7)))) * step(0.72, hash21(cell));
		base_c *= 1.0 - manhole * 0.45;
		rough = mix(0.90, 0.70, max(seam * 0.4, manhole));
	} else if (kind < 0.5) {
		// Paving slabs, each a slightly different shade.
		vec2 slab = xz / 1.2;
		vec2 edge = abs(fract(slab) - 0.5);
		float joint = smoothstep(0.47 - min(px / 1.2, 0.10), 0.49, max(edge.x, edge.y)) * fine;
		base_c *= 1.0 + (hash21(floor(slab)) - 0.5) * 0.16 * fine - joint * 0.30 + (broad - 0.5) * 0.24;
		rough = 0.86;
	} else if (kind < 0.82) {
		// Road paint, worn thin in places.
		base_c *= 0.92 + 0.12 * noise2(xz * 2.2);
		rough = 0.72;
	} else {
		// Grass strips, kerb stones and concrete.
		float green = smoothstep(0.03, 0.12, base_c.g - max(base_c.r, base_c.b));
		base_c *= 1.0 + (noise2(xz * mix(0.9, 2.6, green)) - 0.5) * mix(0.12, 0.42, green);
		rough = 0.90;
	}

	if (showcase_enabled && kind < 0.50) {
		float layer = step(0.2, kind);
		vec2 surface_uv = xz * mix(0.40, 0.65, layer);
		float art = showcase_weight(xz);
		vec3 maps = texture(showcase_surfaces, vec3(surface_uv, layer)).rgb;
		vec3 photo = texture(showcase_colors, vec3(surface_uv, layer)).rgb;
		float tone = mix(0.62, 0.91, broad);
		if (kind < 0.2 && UV.y > 0.1) {
			tone *= 1.0 - 0.20 * smoothstep(UV.y - 0.6, UV.y, abs(UV.x));
		}
		base_c = mix(base_c, photo * tone, art * 0.72);
		NORMAL = showcase_normal(NORMAL, VERTEX, surface_uv, maps.rg * 2.0 - 1.0, art * fine * 0.26);
		rough = mix(rough, maps.b, art * 0.75);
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
