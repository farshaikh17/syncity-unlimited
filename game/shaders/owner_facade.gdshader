shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// The walls and roofs of the owner buildings at the middle and far detail levels (and the glass towers at every level).
// mode 0 (masonry): keeps the baked wall texture but gives every building its own wall colour (brick, cream, ochre, stone)
//        and roof colour (gravel, clay tile, slate, green), chosen from where the building stands.
// mode 1 (glass tower): draws big window bays, floor bands, a lit shop front and a coloured roof with plant boxes from nothing but
//        the position on the wall, so it needs no texture and reads from far away.
// Same building, same look, always: the choice comes from the building's position, never from chance.

global uniform float sky_sun_elevation;
global uniform float city_green_roofs; // 1 while the Roof Gardens policy is on

uniform sampler2D planted_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shingle_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform int mode = 0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_tex = true;
uniform vec2 half_size = vec2(5.0, 5.0);
uniform float floor_m = 3.2;
uniform float bay_m = 3.4;
uniform float glass_hue = 0.0;

varying vec3 v_pos;
varying vec3 v_nrm;
varying vec2 v_id;
varying vec3 v_sc;

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 wall_palette(float r) {
	if (r < 0.20) return vec3(0.50, 0.23, 0.17);   // red brick
	if (r < 0.34) return vec3(0.43, 0.26, 0.20);   // brown brick
	if (r < 0.48) return vec3(0.80, 0.72, 0.56);   // cream
	if (r < 0.60) return vec3(0.74, 0.58, 0.34);   // ochre
	if (r < 0.70) return vec3(0.70, 0.66, 0.58);   // sandstone
	if (r < 0.80) return vec3(0.84, 0.82, 0.78);   // white render
	if (r < 0.90) return vec3(0.50, 0.55, 0.62);   // grey blue
	return vec3(0.68, 0.45, 0.38);                 // dusty rose
}

vec3 roof_palette(float r) {
	if (r < 0.18) return vec3(0.17, 0.17, 0.18);   // tar
	if (r < 0.38) return vec3(0.40, 0.39, 0.36);   // gravel
	if (r < 0.56) return vec3(0.60, 0.27, 0.17);   // red tile
	if (r < 0.68) return vec3(0.40, 0.26, 0.19);   // brown tile
	if (r < 0.78) return vec3(0.40, 0.47, 0.52);   // metal, blue grey
	if (r < 0.85) return vec3(0.34, 0.46, 0.40);   // metal, green grey
	if (r < 0.92) return vec3(0.24, 0.27, 0.32);   // slate
	return vec3(0.30, 0.43, 0.22);                 // green roof
}

// Things standing on a roof, one per three-metre cell: water tanks, stair houses, air units, solar panels and a few roof gardens.
// Returns the colour for this spot, or the roof colour itself where the cell is empty.
vec3 roof_things(vec3 rc, vec2 p, float idh, float edge) {
	vec2 cell = floor(p / 3.0);
	vec2 cf = fract(p / 3.0);
	float k = h21(cell + idh * 40.0);
	float inner = step(0.16, edge);
	vec2 c = cf - 0.5;
	if (k < 0.07) {
		// Water tank: a rusty-brown round tank with a pale lid.
		float r = length(c);
		vec3 tank = mix(vec3(0.42, 0.30, 0.22), vec3(0.45, 0.50, 0.52), step(0.5, h21(cell + 5.0)));
		rc = mix(rc, mix(tank, vec3(0.55, 0.53, 0.50), step(r, 0.17)) * 0.9, step(r, 0.36) * inner);
	} else if (k < 0.13) {
		// Stair house: a plain concrete box with a dark door side.
		vec2 a = abs(c);
		float inbox = step(a.x, 0.34) * step(a.y, 0.30);
		vec3 sh = vec3(0.62, 0.58, 0.50) * (0.85 + 0.2 * h21(cell + 9.0));
		sh = mix(sh, vec3(0.24, 0.22, 0.20), step(0.18, c.y) * step(abs(c.x), 0.07));
		rc = mix(rc, sh, inbox * inner);
	} else if (k < 0.24) {
		// Air units: two small grey boxes side by side.
		float u1 = step(abs(c.x + 0.2), 0.14) * step(abs(c.y), 0.2);
		float u2 = step(abs(c.x - 0.2), 0.14) * step(abs(c.y), 0.2);
		vec3 au = vec3(0.60, 0.61, 0.60) * (1.0 - 0.35 * step(fract(c.y * 10.0), 0.4));
		rc = mix(rc, au, max(u1, u2) * inner);
	} else if (k < 0.31) {
		// Solar panels: dark blue rows with thin light frames.
		float inb = step(abs(c.x), 0.40) * step(abs(c.y), 0.38);
		float row = step(fract(p.y * 1.4), 0.08) + step(fract(p.x * 1.4), 0.05);
		vec3 sp = mix(vec3(0.08, 0.13, 0.26), vec3(0.50, 0.52, 0.55), clamp(row, 0.0, 1.0));
		rc = mix(rc, sp, inb * inner);
	} else if (k < 0.36) {
		// Roof garden: a green patch with a lighter lawn centre.
		float inb = step(abs(c.x), 0.46) * step(abs(c.y), 0.46);
		vec3 gd = mix(vec3(0.20, 0.36, 0.16), vec3(0.34, 0.50, 0.22), h21(floor(p * 2.0)));
		rc = mix(rc, gd, inb * inner);
	}
	return rc;
}

void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_pos = VERTEX * sc;
	v_nrm = NORMAL;
	v_id = MODEL_MATRIX[3].xz;
	v_sc = sc;
}

void fragment() {
	float idh = h21(floor(v_id * 0.5));
	float idh2 = h21(floor(v_id * 0.5) + 17.3);
	float night = smoothstep(0.10, -0.05, sky_sun_elevation);
	vec3 n = normalize(v_nrm);
	bool is_roof = n.y > 0.7;
	vec3 albedo = vec3(0.5);
	float rough = 0.9;
	float spec = 0.35;
	vec3 emit = vec3(0.0);

	if (is_roof) {
		vec3 rc = roof_palette(idh2);
		// Green roofs use the approved planting: those already green, and every tower while the Roof Gardens policy is on.
		bool planted = (mode == 0 && idh2 >= 0.92) || (mode == 1 && city_green_roofs > 0.5);
		if (planted) rc = texture(planted_tex, v_pos.xz * 0.5 + v_id).rgb;
		// The brown tiled roofs are wooden shingles.
		bool shingled = mode == 0 && idh2 >= 0.56 && idh2 < 0.68;
		if (shingled) rc = texture(shingle_tex, v_pos.xz * 0.5 + v_id).rgb;
		vec2 hs = half_size * v_sc.xz;
		float edge = min(hs.x - abs(v_pos.x), hs.y - abs(v_pos.z));
		rc = roof_things(rc, v_pos.xz, idh, edge);
		// Low parapet round the edge in a darker shade of the roof, never white.
		float par = step(edge, 0.55);
		rc = mix(rc, rc * 0.62 + vec3(0.06), par);
		if (mode == 0 && has_tex && !planted && !shingled) {
			float l = dot(texture(albedo_tex, UV).rgb, vec3(0.3, 0.55, 0.15));
			rc *= 0.75 + 0.5 * l;
		}
		albedo = rc;
		rough = 0.95;
		spec = 0.10;
	} else if (mode == 0) {
		vec3 t = has_tex ? texture(albedo_tex, UV).rgb : vec3(0.6);
		float lum = dot(t, vec3(0.3, 0.55, 0.15));
		float sat = max(t.r, max(t.g, t.b)) - min(t.r, min(t.g, t.b));
		vec3 pal = wall_palette(idh);
		// Plain wall (pale or low colour) takes the new colour; dark panes, trim and strongly coloured awnings stay as they are.
		float wallness = smoothstep(0.16, 0.34, lum) * (1.0 - smoothstep(0.10, 0.26, sat));
		// Every building its own shade of the palette colour: lightness and a little hue, from where it stands.
		pal *= vec3(0.90 + 0.20 * idh2, 0.93 + 0.14 * h11(idh * 91.7), 0.90 + 0.20 * h11(idh2 * 53.1));
		vec3 wall = pal * (0.62 + 0.62 * lum);
		albedo = mix(t * 0.95, wall, wallness);
		rough = mix(0.35, 0.92, wallness);
		spec = mix(0.6, 0.3, wallness);
	} else {
		// Glass tower: bays and floors from the position on the wall.
		bool side_x = abs(n.x) > abs(n.z);
		float u = side_x ? v_pos.z : v_pos.x;
		float v = v_pos.y;
		float fl = floor(v / floor_m);
		float fu = fract((u + 200.0) / bay_m);
		float fv = fract(v / floor_m);
		float bay = floor((u + 200.0) / bay_m);
		vec3 base = vec3(0.10, 0.20, 0.32);
		float gh = floor(idh2 * 3.0);
		if (gh > 0.5 && gh < 1.5) base = vec3(0.08, 0.24, 0.22);
		if (gh >= 1.5) base = vec3(0.20, 0.23, 0.27);
		// Sky in the glass: brighter higher up, with a slow shimmer from floor to floor.
		float sky = 0.62 + 0.38 * clamp(v / 80.0, 0.0, 1.0) + 0.12 * (h21(vec2(fl, bay)) - 0.5);
		vec3 glass = base * sky;
		float frame = step(fu, 0.035) + step(0.965, fu) + step(fv, 0.08);
		vec3 spandrel = vec3(0.34, 0.35, 0.37) * (0.8 + 0.2 * idh);
		float spand = step(fv, 0.22);
		albedo = mix(glass, spandrel, clamp(spand + frame * 0.6, 0.0, 1.0));
		rough = mix(0.45, 0.75, clamp(spand + frame, 0.0, 1.0));
		spec = 0.10;
		// Some windows only: each building has its own share (about a fifth to half), each lit window its own strength and warm tone,
		// and they come on one by one as the evening falls.
		float wr = h21(vec2(fl * 1.7, bay * 3.1) + idh * 50.0);
		float occ = mix(0.18, 0.50, idh);
		float lit = step(wr, night * occ) * (1.0 - spand) * (1.0 - frame);
		float wstr = mix(0.12, 0.36, h21(vec2(fl * 5.3 + 1.0, bay * 2.7) + idh * 31.0));
		vec3 wtone = mix(vec3(1.0, 0.50, 0.16), vec3(1.0, 0.70, 0.34), h21(vec2(bay * 1.3, fl * 4.1) + idh2 * 7.0));
		emit = wtone * wstr * lit;
		// Shop front: a lit window band with a coloured awning on the street side.
		if (v < floor_m * 1.2) {
			float awn = step(0.78, fv) * step(fv, 0.98);
			vec3 aw = mix(vec3(0.62, 0.16, 0.14), vec3(0.14, 0.40, 0.30), step(0.5, h21(vec2(bay, idh * 9.0))));
			if (n.z > 0.5 || n.z < -0.5) {
				albedo = mix(vec3(0.10, 0.12, 0.15), albedo, step(0.82, fv));
				albedo = mix(albedo, aw, awn);
				emit = vec3(1.0, 0.66, 0.32) * 0.6 * night * (1.0 - awn);
			}
		}
	}
	ALBEDO = albedo * COLOR.rgb;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = emit;
}
