shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Bound only to the apartment specimen's existing render batches.
uniform bool use_maps = false;
uniform sampler2DArray surface_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray surface_detail : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 model_pos;
varying vec3 model_normal;

void vertex() {
	model_pos = VERTEX;
	model_normal = NORMAL;
}

void fragment() {
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	float rough = 0.85;
	if (COLOR.a > 0.57 && COLOR.a < 0.72) {
		// Opaque, shaded panes keep this in the same draw call as the wall.
		float edge = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
		float tint = mix(0.82, 1.24, UV2.y);
		color = mix(color * tint, vec3(0.24, 0.24, 0.23), 0.28 + edge * 0.38);
		rough = 0.20;
	} else if (use_maps && COLOR.a > 0.76 && COLOR.a < 0.85) {
		vec2 ground = model_pos.xz;
		vec3 soil = texture(surface_color, vec3(ground / 1.3, 4.0)).rgb;
		vec3 grass = texture(surface_color, vec3(ground / 1.8, 5.0)).rgb;
		float patch = texture(surface_color, vec3(ground / 3.8 + vec2(0.12, 0.48), 4.0)).r;
		float growth = smoothstep(0.17, 0.38, patch);
		color = mix(soil * 0.65, grass * vec3(0.62, 0.61, 0.54), growth);
		rough = mix(texture(surface_detail, vec3(ground / 1.3, 4.0)).b,
			texture(surface_detail, vec3(ground / 1.8, 5.0)).b, growth);
	} else if (use_maps && COLOR.a < 0.57) {
		vec3 axis = abs(model_normal);
		vec2 uv = axis.y > 0.5 ? model_pos.xz : vec2(axis.x > 0.5 ? model_pos.z : model_pos.x, -model_pos.y);
		float kind = COLOR.a < 0.10 ? 1.0 : (COLOR.a < 0.26 ? 0.0 : (COLOR.a < 0.42 ? 2.0 : 3.0));
		// Brick 02 has a 2:1 aspect. Give each brick about 22 cm of run.
		uv /= kind < 0.5 ? vec2(2.6, 1.3) : vec2(2.0);
		vec3 texel = texture(surface_color, vec3(uv, kind)).rgb;
		vec3 detail = texture(surface_detail, vec3(uv, kind)).rgb;
		float stain = smoothstep(0.0, 0.35, model_pos.y);
		float weight = mix(0.58, 0.83, stain);
		float diffuse = kind > 2.5 ? 0.60 : (kind > 0.5 && kind < 1.5 ? 0.58 : 0.72);
		color = mix(color, texel * diffuse, weight);
		rough = mix(rough, detail.b, weight);
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec2 u = dFdx(uv);
		vec2 v = dFdy(uv);
		float handed = sign(u.x * v.y - u.y * v.x);
		vec3 tangent = (dx * v.y - dy * u.y) * handed;
		vec3 bitangent = (dy * u.x - dx * v.x) * handed;
		tangent *= inversesqrt(max(dot(tangent, tangent), 1e-12));
		bitangent *= inversesqrt(max(dot(bitangent, bitangent), 1e-12));
		NORMAL = normalize(NORMAL + (tangent * (detail.r * 2.0 - 1.0) + bitangent * (detail.g * 2.0 - 1.0)) * 0.26);
	}
	ALBEDO = color;
	ROUGHNESS = rough;
}
