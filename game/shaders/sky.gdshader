shader_type sky;

uniform float cloud_time = 0.0;
uniform float overcast = 0.0;
uniform float sun_elevation = 0.8;
uniform vec3 sun_direction = vec3(0.3, 0.85, 0.4);
uniform vec3 zenith_day : source_color = vec3(0.20, 0.44, 0.78);
uniform vec3 horizon_day : source_color = vec3(0.68, 0.79, 0.90);
uniform vec3 zenith_sunset : source_color = vec3(0.20, 0.25, 0.48);
uniform vec3 horizon_sunset : source_color = vec3(0.92, 0.56, 0.34);
uniform vec3 zenith_night : source_color = vec3(0.03, 0.06, 0.14);
uniform vec3 horizon_night : source_color = vec3(0.08, 0.14, 0.25);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p = rot * p * 2.03 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sun_dir = normalize(sun_direction);
	float sun_y = sun_elevation;

	float day_w = smoothstep(-0.08, 0.24, sun_y);
	float sunset_w = (1.0 - smoothstep(0.05, 0.36, abs(sun_y))) * smoothstep(-0.18, 0.04, sun_y + 0.06);
	float up = clamp(dir.y, 0.0, 1.0);
	float h_curve = pow(1.0 - up, 2.8);

	vec3 z_col = mix(zenith_night, zenith_day, day_w);
	z_col = mix(z_col, zenith_sunset, sunset_w * 0.75);
	vec3 h_col = mix(horizon_night, horizon_day, day_w);
	h_col = mix(h_col, horizon_sunset, sunset_w * 0.85);

	// Desaturate gently under overcast conditions (e.g. industrial overcast capture).
	vec3 ov_z = vec3(0.42, 0.46, 0.50);
	vec3 ov_h = vec3(0.64, 0.67, 0.70);
	z_col = mix(z_col, ov_z, overcast * day_w * 0.85);
	h_col = mix(h_col, ov_h, overcast * day_w * 0.85);

	vec3 sky_col = mix(z_col, h_col, h_curve);

	// Soft Mie sun halo & crisp solar/lunar disc
	float sun_dot = max(dot(dir, sun_dir), 0.0);
	float mie = pow(sun_dot, 8.0) * 0.28 * mix(0.2, 1.0, day_w) * (1.0 - overcast * 0.75);
	float sun_disc = smoothstep(0.99935, 0.99968, sun_dot) * (1.0 - overcast * 0.85);
	vec3 sun_tint = mix(vec3(1.0, 0.58, 0.32), vec3(1.0, 0.97, 0.90), smoothstep(0.0, 0.35, sun_y));
	sky_col += sun_tint * mie * day_w;
	sky_col += sun_tint * sun_disc * 3.5 * smoothstep(-0.04, 0.05, sun_y);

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
		vec2 cuv = (dir.xz / (dir.y + 0.18)) * 0.85 + vec2(cloud_time * 0.012, cloud_time * 0.005);
		float c1 = fbm(cuv);
		float c2 = fbm(cuv * 2.1 + vec2(cloud_time * 0.018, -cloud_time * 0.006));
		float cloud_thresh = mix(0.51, 0.30, overcast);
		float density = smoothstep(cloud_thresh, cloud_thresh + 0.22, c1 * 0.72 + c2 * 0.28);
		float horizon_fade = smoothstep(0.015, 0.18, dir.y);
		density *= horizon_fade * mix(0.68, 0.92, overcast);

		vec3 cloud_lit = mix(vec3(0.18, 0.24, 0.36), vec3(0.98, 0.97, 0.95), day_w);
		cloud_lit = mix(cloud_lit, vec3(1.0, 0.68, 0.46), sunset_w * 0.75);
		cloud_lit = mix(cloud_lit, vec3(0.74, 0.76, 0.80), overcast * day_w * 0.7);
		vec3 cloud_shade = mix(vec3(0.06, 0.10, 0.18), vec3(0.56, 0.63, 0.74), day_w);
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

	COLOR = sky_col;
}
