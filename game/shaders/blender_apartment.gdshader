shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// For the buildings made by make_apartment.py: vertex colour is the base colour,
// alpha the material, UV2.x the corner shade baked in Blender, UV2.y a seed.
uniform bool use_maps = true;
uniform bool commercial_glow = false;
global uniform float sky_sun_elevation;
uniform sampler2DArray surface_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray surface_detail : repeat_enable, filter_linear_mipmap_anisotropic;
// Average brightness of each map, so a map adds pattern and the vertex colour sets the tone.
uniform vec4 map_average = vec4(0.5);

varying vec3 model_pos;
varying vec3 model_normal;

void vertex() {
	model_pos = VERTEX;
	model_normal = NORMAL;
}

void fragment() {
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	float rough = 0.85;
	float shade = UV2.x;
	if (COLOR.a > 0.57 && COLOR.a < 0.72) {
		float incidence = max(dot(NORMAL, VIEW), 0.0);
		float reflection = mix(0.20, 0.65, pow(1.0 - incidence, 3.0));
		vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		float sky = smoothstep(-0.30, 0.30, reflected.y);
		vec3 outside = mix(vec3(0.07, 0.07, 0.06), vec3(0.30, 0.36, 0.43), sky);
		float seed = UV2.y;
		float blind_from = 0.35 + 0.6 * fract(seed * 6.73);
		float blind = step(0.45, fract(seed * 5.31)) * step(blind_from, UV.y);
		float curtain = step(0.72, fract(seed * 3.77)) * step(abs(UV.x - 0.5), 0.5) * step(0.30, abs(UV.x - 0.5));
		vec3 room = color * mix(0.10, 0.45, seed);
		room = mix(room, vec3(0.42, 0.38, 0.30) * mix(0.5, 1.0, fract(seed * 9.1)), max(blind, curtain));
		if (commercial_glow) {
			float night = 1.0 - smoothstep(-0.12, 0.04, sky_sun_elevation);
			float lights_on = step(0.68, fract(seed * 17.21));
			outside *= mix(1.0, 0.22, night);
			EMISSION = vec3(1.0, 0.74, 0.44) * night * lights_on * mix(0.32, 0.58, blind);
		}
		color = mix(room, outside, reflection);
		rough = 0.08;
		shade = 1.0;
	} else if (use_maps && COLOR.a < 0.57) {
		vec3 axis = abs(model_normal);
		vec2 uv = axis.y > 0.5 ? model_pos.xz : vec2(axis.x > 0.5 ? model_pos.z : model_pos.x, -model_pos.y);
		float kind = COLOR.a < 0.10 ? 1.0 : (COLOR.a < 0.26 ? 0.0 : (COLOR.a < 0.42 ? 2.0 : 3.0));
		uv /= kind < 0.5 ? vec2(2.6, 1.3) : vec2(2.4);
		vec3 texel = texture(surface_color, vec3(uv, kind)).rgb;
		vec3 detail = texture(surface_detail, vec3(uv, kind)).rgb;
		float average = kind < 0.5 ? map_average.x : (kind < 1.5 ? map_average.y : (kind < 2.5 ? map_average.z : map_average.w));
		float pattern = dot(texel, vec3(0.2126, 0.7152, 0.0722)) / max(average, 0.02);
		float strength = kind < 0.5 ? 0.85 : (kind < 1.5 ? 0.35 : 0.55);
		color *= mix(1.0, pattern, strength);
		// Broad weathering, and grime where the wall meets the ground.
		float broad = texture(surface_color, vec3(uv / 7.0 + vec2(0.37, 0.11), 2.0)).r / max(map_average.z, 0.02);
		color *= mix(1.0, broad, 0.18);
		color *= mix(0.72, 1.0, smoothstep(0.0, 1.4, model_pos.y));
		rough = detail.b;
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec2 u = dFdx(uv);
		vec2 v = dFdy(uv);
		float handed = sign(u.x * v.y - u.y * v.x);
		vec3 tangent = (dx * v.y - dy * u.y) * handed;
		vec3 bitangent = (dy * u.x - dx * v.x) * handed;
		tangent *= inversesqrt(max(dot(tangent, tangent), 1e-12));
		bitangent *= inversesqrt(max(dot(bitangent, bitangent), 1e-12));
		NORMAL = normalize(NORMAL + (tangent * (detail.r * 2.0 - 1.0) + bitangent * (detail.g * 2.0 - 1.0)) * 0.5);
	} else {
		rough = 0.6;
	}
	if (commercial_glow && COLOR.a < 0.57) {
		float facade = 1.0 - smoothstep(0.55, 0.92, abs(model_normal.y));
		float daylight = smoothstep(-0.03, 0.25, sky_sun_elevation);
		color *= mix(1.0, 1.21, facade * daylight);
		shade = mix(shade, 1.0, facade * daylight * 0.18);
	}
	ALBEDO = color * mix(0.55, 1.0, shade);
	ROUGHNESS = rough;
	AO = shade;
	AO_LIGHT_AFFECT = 0.25;
}
