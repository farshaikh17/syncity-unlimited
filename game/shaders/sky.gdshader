shader_type sky;

// Changing a normal uniform makes Godot re-filter the whole reflection cubemap. The values that move every
// frame are therefore global uniforms, and DayNightController bumps `bake_stamp` when a new bake is worth it.
global uniform float sky_cloud_time;
global uniform float sky_sun_elevation;
global uniform vec3 sky_sun_direction;
uniform float bake_stamp = 0.0;
uniform sampler2D noise_tex : filter_linear, repeat_enable, hint_default_white;
uniform float overcast = 0.0;
uniform vec3 zenith_day : source_color = vec3(0.22, 0.54, 0.90);
uniform vec3 horizon_day : source_color = vec3(0.76, 0.88, 0.96);
uniform vec3 zenith_sunset : source_color = vec3(0.24, 0.28, 0.56);
uniform vec3 horizon_sunset : source_color = vec3(0.98, 0.62, 0.38);
uniform vec3 zenith_night : source_color = vec3(0.026, 0.030, 0.050);
uniform vec3 zenith_blue : source_color = vec3(0.09, 0.12, 0.26);
uniform vec3 horizon_blue : source_color = vec3(0.34, 0.30, 0.40);
uniform vec3 horizon_night : source_color = vec3(0.075, 0.080, 0.105);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_tex, (i + f + 0.5) / 256.0, 0.0).r;
}

float fbm(vec2 p) {
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	float v = 0.52 * noise2(p);
	p = rot * p * 2.03 + vec2(13.1, 7.7);
	v += 0.26 * noise2(p);
	p = rot * p * 2.03 + vec2(13.1, 7.7);
	v += 0.13 * noise2(p);
	p = rot * p * 2.03 + vec2(13.1, 7.7);
	return v + 0.065 * noise2(p);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sun_dir = normalize(sky_sun_direction);
	float sun_y = sky_sun_elevation;

	float day_w = smoothstep(-0.08, 0.24, sun_y);
	float sunset_w = (1.0 - smoothstep(0.05, 0.36, abs(sun_y))) * smoothstep(-0.18, 0.04, sun_y + 0.06);
	float up = clamp(dir.y, 0.0, 1.0);
	float h_curve = pow(1.0 - up, 2.8);

	vec3 z_col = mix(zenith_night, zenith_day, day_w);
	z_col = mix(z_col, zenith_sunset, sunset_w * 0.75);
	vec3 h_col = mix(horizon_night, horizon_day, day_w);
	h_col = mix(h_col, horizon_sunset, sunset_w * 0.85);

	// Blue hour: soft and short, between the glow of the sunset and the grey night.
	float blue_w = smoothstep(-0.24, -0.08, sun_y) * (1.0 - smoothstep(-0.08, 0.02, sun_y)) * 0.65;
	z_col = mix(z_col, zenith_blue, blue_w);
	h_col = mix(h_col, horizon_blue, blue_w);

	// Desaturate gently under overcast conditions (e.g. industrial overcast capture).
	vec3 ov_z = vec3(0.42, 0.46, 0.50);
	vec3 ov_h = vec3(0.64, 0.67, 0.70);
	z_col = mix(z_col, ov_z, overcast * day_w * 0.85);
	h_col = mix(h_col, ov_h, overcast * day_w * 0.85);

	vec3 sky_col = mix(z_col, h_col, h_curve);

	// Soft Mie sun halo, warm horizon glow & crisp solar/lunar disc
	float sun_dot = max(dot(dir, sun_dir), 0.0);
	float horizon_warmth = pow(1.0 - up, 4.0) * pow(sun_dot, 2.0) * 0.14 * day_w * (1.0 - overcast * 0.8);
	float mie = pow(sun_dot, 8.0) * 0.26 * mix(0.2, 1.0, day_w) * (1.0 - overcast * 0.75);
	float sun_disc = smoothstep(0.99935, 0.99968, sun_dot) * (1.0 - overcast * 0.85);
	vec3 sun_tint = mix(vec3(1.0, 0.62, 0.34), vec3(1.0, 0.97, 0.89), smoothstep(0.0, 0.35, sun_y));
	sky_col += sun_tint * (mie + horizon_warmth) * day_w;
	sky_col += sun_tint * sun_disc * 3.4 * smoothstep(-0.04, 0.05, sun_y);

	// Subtle night moon & stars
	float night_w = 1.0 - day_w;
	if (night_w > 0.02 && dir.y > 0.02) {
		vec3 moon_dir = normalize(vec3(-sun_dir.x, max(-sun_dir.y, 0.35), -sun_dir.z));
		float moon_dot = max(dot(dir, moon_dir), 0.0);
		float moon_disc = smoothstep(0.9992, 0.9995, moon_dot);
		float moon_halo = pow(moon_dot, 24.0) * 0.22;
		sky_col += vec3(0.76, 0.84, 1.0) * (moon_disc * 1.4 + moon_halo) * night_w;
		vec2 star_uv = dir.xz / (dir.y + 0.15) * 90.0;
		float st = hash21(floor(star_uv));
		float st_mask = smoothstep(0.9965, 0.9995, st) * smoothstep(0.05, 0.40, dir.y);
		sky_col += vec3(0.78, 0.85, 1.0) * st_mask * night_w * 0.85;
	}

	// Drifting cumulus & wispy clouds
	if (dir.y > 0.015) {
		vec2 cuv = (dir.xz / (dir.y + 0.18)) * 0.85 + vec2(sky_cloud_time * 0.012, sky_cloud_time * 0.005);
		float c1 = fbm(cuv);
		float c2 = fbm(cuv * 2.1 + vec2(sky_cloud_time * 0.018, -sky_cloud_time * 0.006));
		float cloud_thresh = mix(0.51, 0.30, overcast);
		float density = smoothstep(cloud_thresh, cloud_thresh + 0.22, c1 * 0.72 + c2 * 0.28);
		float horizon_fade = smoothstep(0.015, 0.18, dir.y);
		density *= horizon_fade * mix(0.68, 0.92, overcast);

		vec3 cloud_lit = mix(vec3(0.18, 0.24, 0.36), vec3(1.0, 0.99, 0.96), day_w);
		cloud_lit = mix(cloud_lit, vec3(1.0, 0.72, 0.48), sunset_w * 0.75);
		cloud_lit = mix(cloud_lit, vec3(0.78, 0.80, 0.84), overcast * day_w * 0.7);
		vec3 cloud_shade = mix(vec3(0.06, 0.10, 0.18), vec3(0.64, 0.74, 0.86), day_w);
		cloud_shade = mix(cloud_shade, vec3(0.42, 0.34, 0.42), sunset_w * 0.6);
		float lit_fac = smoothstep(0.35, 0.75, fbm(cuv + sun_dir.xz * 0.18));
		vec3 cloud_col = mix(cloud_shade, cloud_lit, 0.45 + 0.55 * lit_fac);
		sky_col = mix(sky_col, cloud_col, density);
	}

	// Ground hemisphere matches the hazy horizon seamlessly (no black-brown band).
	if (dir.y < 0.0) {
		float down = clamp(-dir.y * 4.0, 0.0, 1.0);
		vec3 g_col = mix(h_col, h_col * vec3(0.76, 0.78, 0.74), down);
		sky_col = g_col;
	}

	COLOR = sky_col + vec3(bake_stamp * 1e-9);
}
