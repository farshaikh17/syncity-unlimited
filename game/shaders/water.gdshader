shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

#include "res://game/shaders/noise.gdshaderinc"

uniform float time_sec = 0.0;
uniform float sea_level = 0.0;
uniform vec2 map_world_size = vec2(1024.0, 1024.0);
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform float has_height_tex = 0.0;
// Real land around the map (the plots next door), covering one map width on every side. Used outside the map when set.
uniform sampler2D apron_tex : filter_linear, repeat_disable;
uniform float has_apron_tex = 0.0;
uniform float night_factor = 0.0;
uniform vec3 shallow_col : source_color = vec3(0.24, 0.35, 0.37);
uniform vec3 deep_col : source_color = vec3(0.14, 0.22, 0.25);
uniform vec3 foam_col : source_color = vec3(0.84, 0.88, 0.90);

varying vec3 v_world_pos;

vec2 wave_grad(vec2 p) {
	return (noise_slope(p).yz * 0.70 + noise_slope(p * 2.05 + 3.7).yz * 0.42) * 0.62;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos) * 1.303 / abs(PROJECTION_MATRIX[1][1]);
	float wave_atten = 1.0 - smoothstep(220.0, 1400.0, cam_dist);

	// Two crossing sets of ripples a few metres long, on a slow swell. Ripples fade with distance, before they start to sparkle.
	float ripple = 1.0 - smoothstep(90.0, 420.0, cam_dist);
	vec2 g1 = wave_grad(xz * vec2(0.17, 0.26) + vec2(time_sec * 0.42, time_sec * 0.21));
	vec2 g2 = wave_grad(xz * vec2(0.33, 0.21) + vec2(-time_sec * 0.31, time_sec * 0.38));
	vec2 swell = wave_grad(xz * 0.040 + vec2(time_sec * 0.10, -time_sec * 0.07));
	vec2 g = (g1 + g2) * mix(0.03, 0.30, ripple) + swell * mix(0.02, 0.07, wave_atten);
	vec3 wnorm = normalize(vec3(g.x, 1.0, g.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz);

	float depth = 7.0;
	if (has_height_tex > 0.5) {
		vec2 uv = xz / map_world_size;
		// The land around the map is the map mirrored at its edges, so its shores are found the same way.
		bool outside = any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)));
		if (has_apron_tex > 0.5 && outside) {
			if (all(greaterThan(uv, vec2(-1.0))) && all(lessThan(uv, vec2(2.0)))) {
				depth = max(0.0, sea_level - texture(apron_tex, (uv + 1.0) / 3.0).r);
			}
		} else if (all(greaterThan(uv, vec2(-0.5))) && all(lessThan(uv, vec2(1.5)))) {
			vec2 mirrored = 1.0 - abs(1.0 - mod(uv + 2.0, 2.0));
			float bed_h = texture(height_tex, mirrored).r;
			depth = max(0.0, sea_level - bed_h);
		}
	}

	float shallow_w = exp(-depth * 0.24);
	vec3 water_rgb = mix(deep_col, shallow_col, shallow_w);
	// Silt catches light in the very shallow strip; retain a darker channel farther out.
	float silt = (1.0 - smoothstep(0.15, 1.65, depth)) * (0.20 + 0.20 * shallow_w);
	water_rgb = mix(water_rgb, vec3(0.17, 0.135, 0.085), silt);
	// Wide lighter and darker lanes, as wind draws them on a lake or a bay. They show from every height.
	water_rgb *= 0.86 + 0.30 * noise2(xz * vec2(0.0045, 0.011) + vec2(time_sec * 0.004, 0.0));

	// Soft animated shoreline foam band.
	float foam_noise = noise2(xz * 0.14 + vec2(time_sec * 0.22, -time_sec * 0.12));
	float wave_edge = sin(depth * 3.8 - time_sec * 1.4 + foam_noise * 2.5) * 0.5 + 0.5;
	float foam = (1.0 - smoothstep(0.05, 1.35, depth)) * (0.15 + 0.70 * wave_edge * foam_noise);
	water_rgb = mix(water_rgb, foam_col, clamp(foam * 0.72, 0.0, 0.80));

	// Fresnel reflection tint from sky mood (cool blue day, muted navy night).
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.4);
	vec3 refl_col = mix(vec3(0.34, 0.45, 0.54), vec3(0.06, 0.12, 0.24), night_factor);
	water_rgb = mix(water_rgb, refl_col, clamp(fres * 0.62, 0.0, 0.68));

	// Smooth reflected sky. The low-resolution sky cubemap showed up as blotches and hard seams on calm water.
	vec3 up_col = mix(vec3(0.20, 0.32, 0.45), vec3(0.02, 0.04, 0.10), night_factor);
	vec3 mirror_dir = reflect(-normalize(CAMERA_POSITION_WORLD - v_world_pos), wnorm);
	RADIANCE = vec4(mix(refl_col, up_col, smoothstep(0.0, 0.75, mirror_dir.y)), 1.0);

	ALBEDO = water_rgb;
	ROUGHNESS = mix(mix(0.18, 0.30, 1.0 - wave_atten), 0.45, clamp(foam + night_factor * 0.5, 0.0, 1.0));
	METALLIC = 0.04;
	SPECULAR = mix(0.45, 0.12, night_factor);
	ALPHA = clamp(0.74 + (1.0 - shallow_w) * 0.24 + foam * 0.16, 0.72, 0.98);
}
