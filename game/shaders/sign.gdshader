shader_type spatial;

// Street signs: their own colours by day, and a little of the same colour shining back at night so they stay readable.

uniform float glow = 0.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.8;
	EMISSION = COLOR.rgb * glow;
}
