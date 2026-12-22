// Shared tiling value noise, see game/shader_noise.gd. One texture fetch per call.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 noise_uv(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return (i + f + 0.5) / 256.0;
}

// The gradients come from the unsmoothed position, otherwise the mip level flickers at cell borders.
float noise2(vec2 p) {
	return textureGrad(noise_tex, noise_uv(p), dFdx(p) / 256.0, dFdy(p) / 256.0).r;
}

// x = value, yz = downhill slope along x and z.
vec3 noise_slope(vec2 p) {
	vec3 t = textureGrad(noise_tex, noise_uv(p), dFdx(p) / 256.0, dFdy(p) / 256.0).rgb;
	return vec3(t.r, t.r - t.g, t.r - t.b);
}
