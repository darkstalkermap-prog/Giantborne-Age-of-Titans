// J1 (docs/systems/J1.md): the beanstalk's material - one shader for its three parts (BeanstalkModel builds the
// meshes, BeanstalkSite sets the uniforms):
//   part 0  the vines - the twisted rope, side vines, roots, leaf stalks, tendrils: the bark scan
//           (assets/scans/bark.png, packed: RG normal, B moss, A detail over 0.75) over a muted green that turns to
//           ridged, grey-brown bark down the old rope (COLOR.r the bark's age, COLOR.b the height fraction), moss in
//           its furrows; COLOR.g 1 the heaved earth round the foot; COLOR.a 0 a cut face (the stump);
//   part 1  leaves, pods and flowers - a heart leaf drawn in its own plane (UV x across, y along, in leaf lengths
//           from where its stalk joins it): veins fanning out from the base, a paler midrib, mottling, a yellower
//           rim (COLOR.b, 1 at the edge), a paler underside, light through it; COLOR.g varies each leaf's green,
//           COLOR.r how freely it flutters; COLOR.a 0.5 a pea flower (cream, a lilac blush), 0 a bean pod;
//   part 2  the far LOD's leaf cards - each card one leaf, cut to the same heart (heart_r: BeanstalkModel.heart_r)
//           with alpha scissor and coloured as part 1, so the far stalk keeps the near one's shape and colour.
// Wind (all parts): the stalk bends as a whole (more with height: (y / stalk_height)^1.7), slowly, with a second
// faster wave; `storm` adds a hard sway and shake; leaves flutter on their own. `frost` whitens the leaves and
// rimes the vines; `scorch` blackens the foot (chapter 8's fires); `wither` browns and dries everything (the felled
// trunk's leaves).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform int part = 0;
uniform sampler2D bark_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float stalk_height = 50.0;
uniform float wind = 1.0;
uniform float storm : hint_range(0.0, 1.0) = 0.0;
uniform float frost : hint_range(0.0, 1.0) = 0.0;
uniform float scorch : hint_range(0.0, 1.0) = 0.0;
uniform float wither : hint_range(0.0, 1.0) = 0.0;
uniform vec3 green_young : source_color = vec3(0.40, 0.50, 0.25);
uniform vec3 green_old : source_color = vec3(0.33, 0.39, 0.21);
uniform vec3 wood : source_color = vec3(0.37, 0.33, 0.26);
uniform vec3 leaf_a : source_color = vec3(0.24, 0.36, 0.15);
uniform vec3 leaf_b : source_color = vec3(0.36, 0.46, 0.20);
uniform vec3 soil : source_color = vec3(0.30, 0.24, 0.17);
uniform vec3 dry : source_color = vec3(0.52, 0.42, 0.24);
uniform vec3 frost_col : source_color = vec3(0.86, 0.92, 0.98);

varying float h_frac;
varying vec3 obj_pos;
varying float view_dist;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// the heart leaf's outline: its radius (leaf lengths) at angle th from the tip (BeanstalkModel.heart_r)
float heart_r(float th) {
	float r = 0.47 + 0.53 * pow(max(1.0 - th / 0.8, 0.0), 1.7);
	r *= 1.0 - 0.15 * smoothstep(1.4, 2.5, th);
	r *= 1.0 - 0.92 * smoothstep(2.55, PI, th);
	return r;
}

vec3 sway(vec3 v) {
	float h = clamp(v.y / max(stalk_height, 0.5), 0.0, 1.2);
	float bend = pow(h, 1.7);
	float amp = (0.008 + 0.04 * storm) * stalk_height * wind;
	float t = TIME;
	vec2 d = vec2(sin(t * 0.31 + 0.6) + 0.45 * sin(t * 0.83 + v.y * 0.04), cos(t * 0.27) * 0.6 + 0.35 * sin(t * 0.71 + 1.3));
	d += storm * vec2(sin(t * 2.3 + v.y * 0.08), cos(t * 1.9 + v.y * 0.07)) * 0.8;
	v.xz += d * amp * bend;
	return v;
}

// a leaf's colour at leaf-plane point uv (edge: 0 at the base, 1 at the rim; tint 0..1): its veins fanning from the
// base, mottled, its rim yellower, darker toward the stalk
vec3 leaf_colour(vec2 uv, float edge, float tint, bool front, out float vein_out) {
	vec3 base = mix(leaf_a, leaf_b, tint);
	float d = length(uv);
	float th = atan(abs(uv.x), uv.y);
	// the main veins: the midrib and three pairs fanning out, the lowest into the lobes
	float vein = 0.0;
	for (int k = 0; k < 4; k++) {
		float a = float(k) * 0.62;
		float pd = abs(d * sin(th - a));
		float on = step(0.0, cos(th - a)) * (1.0 - smoothstep(0.0, heart_r(a) * 0.95, d));
		float w = (k == 0 ? 0.018 : 0.011) * (1.0 - 0.6 * d);
		vein = max(vein, (1.0 - smoothstep(w * 0.4, w, pd)) * on);
	}
	// the side veins: arching out of the midrib
	float side = fract(uv.y * 7.0 - abs(uv.x) * 3.5);
	float sv = (1.0 - smoothstep(0.0, 0.07, min(side, 1.0 - side))) * smoothstep(0.03, 0.08, abs(uv.x)) * 0.3;
	float mott = noise2(uv * 9.0 + tint * 31.0) * 0.6 + noise2(uv * 23.0) * 0.4;
	base *= 0.86 + 0.24 * mott;
	base = mix(base, base * 1.28 + vec3(0.03, 0.04, 0.0), max(vein * 0.75, sv));
	base = mix(base, base * vec3(1.12, 1.08, 0.72), smoothstep(0.7, 1.0, edge) * 0.45);
	base *= mix(0.82, 1.0, smoothstep(0.0, 0.3, d));
	if (!front) {
		base = base * vec3(1.1, 1.14, 1.0) + vec3(0.03, 0.035, 0.02);
	}
	vein_out = vein;
	return base;
}

void vertex() {
	obj_pos = VERTEX;
	h_frac = COLOR.b;
	vec3 v = VERTEX;
	if (part == 1 && COLOR.a > 0.25) {
		// the leaves flutter about their own surface, more in a storm
		float ph = dot(v, vec3(1.7, 0.9, 1.3));
		float fl = COLOR.r * (0.6 + 2.2 * storm) * wind;
		v += NORMAL * sin(TIME * (2.7 + 3.0 * storm) + ph) * 0.05 * fl * (1.0 + stalk_height * 0.004);
	}
	if (part == 2) {
		v += NORMAL * sin(TIME * 1.1 + dot(v, vec3(0.1, 0.07, 0.13))) * 0.25 * wind;
	}
	VERTEX = sway(v);
	view_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 col;
	float rough = 0.85;
	float spec = 0.35;
	if (part == 0 && COLOR.a < 0.5) {
		// a cut face: pale wood, growth rings round each vine, a darker rim, the axe's smooth slant
		float rr = length(UV);
		float ring = 0.5 + 0.5 * sin(rr * 6.0 + noise2(UV * 1.3) * 2.5);
		col = mix(vec3(0.66, 0.56, 0.40), vec3(0.52, 0.42, 0.29), ring * 0.55);
		col *= 0.85 + 0.22 * noise2(obj_pos.xz * 2.0);
		col = mix(col, dry * 0.6, wither * 0.3);
		rough = 0.9;
	} else if (part == 0 && COLOR.g > 0.5) {
		// the heaved earth round the foot: dark, crumbly, a little grass coming back on it
		float n = noise2(obj_pos.xz * 0.9) * 0.6 + noise2(obj_pos.xz * 4.0) * 0.4;
		col = soil * (0.75 + 0.45 * n);
		col = mix(col, vec3(0.30, 0.38, 0.18), smoothstep(0.55, 0.8, noise2(obj_pos.xz * 0.35)) * 0.5);
		rough = 0.97;
		spec = 0.15;
		float burn0 = scorch * (1.0 - smoothstep(0.0, 12.0, length(obj_pos.xz)));
		col = mix(col, vec3(0.06, 0.05, 0.04), burn0 * 0.8);
	} else if (part == 0) {
		vec4 s = texture(bark_tex, UV);
		float detail = 1.0 - smoothstep(150.0, 700.0, view_dist);
		// young and green at the top, ridged woody bark down the old rope
		float age = COLOR.r;
		float woody = smoothstep(0.5, 0.02, h_frac) * smoothstep(0.0, 1.0, stalk_height / 40.0) * age;
		vec3 base = mix(green_young, green_old, smoothstep(0.95, 0.35, h_frac));
		base = mix(base, wood, woody * 0.85);
		float streak = noise2(vec2(UV.x * 3.0, UV.y * 0.3));
		base *= 0.84 + 0.3 * streak;
		col = mix(base, base * (s.a / 0.75) * 1.05, detail * (0.55 + 0.45 * woody));
		col = mix(col, vec3(0.19, 0.25, 0.10) * (s.a / 0.75), s.b * 0.5 * detail * (0.3 + woody));
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), vec3(s.rg, 1.0), (0.5 + 0.45 * woody) * detail);
		rough = mix(0.6, 0.93, woody);
		// frost on the vine: rime in the furrows and on what faces up
		float rime = frost * smoothstep(0.35, 0.75, s.a * 0.6 + noise2(UV * 9.0) * 0.5 + NORMAL.y * 0.2);
		col = mix(col, frost_col, rime * 0.85);
		rough = mix(rough, 0.45, rime);
		// scorch near the root
		float burn = scorch * smoothstep(0.06, 0.0, h_frac + noise2(UV * vec2(4.0, 0.5)) * 0.03);
		col = mix(col, vec3(0.05, 0.04, 0.035), burn * 0.9);
		col = mix(col, mix(dry, wood, 0.5) * (s.a / 0.75), wither * 0.6);
	} else if (part == 1 && COLOR.a < 0.25) {
		// a bean pod: smooth, waxy, the beans showing as swellings (the mesh's), paler toward its tip
		col = mix(vec3(0.42, 0.52, 0.2), vec3(0.56, 0.58, 0.27), smoothstep(0.2, 1.0, UV.y));
		col *= 0.9 + 0.15 * noise2(UV * vec2(3.0, 20.0));
		col = mix(col, frost_col, frost * 0.7);
		col = mix(col, dry, wither * 0.7);
		rough = 0.45;
		spec = 0.5;
		BACKLIGHT = vec3(0.1, 0.13, 0.03);
	} else if (part == 1 && COLOR.a < 0.75) {
		// a pea flower: cream, blushing lilac into its throat
		col = mix(vec3(0.62, 0.52, 0.72), vec3(0.95, 0.92, 0.84), smoothstep(0.1, 0.9, UV.y));
		col = mix(col, frost_col, frost * 0.6);
		col = mix(col, dry, wither * 0.8);
		rough = 0.6;
		BACKLIGHT = vec3(0.35, 0.3, 0.3);
	} else if (part == 1) {
		float vein;
		vec3 base = leaf_colour(UV, COLOR.b, COLOR.g, FRONT_FACING, vein);
		col = base;
		float mott = noise2(UV * 9.0 + COLOR.g * 31.0);
		float rime = frost * smoothstep(0.25, 0.7, mott * 0.7 + COLOR.b * 0.5);
		col = mix(col, frost_col, rime);
		col = mix(col, mix(dry, dry * vec3(0.8, 0.7, 0.55), mott), wither * (0.6 + 0.4 * COLOR.b));
		rough = mix(0.65, 0.45, rime);
		spec = 0.4;
		BACKLIGHT = vec3(0.2, 0.28, 0.06) * (1.0 - rime) * (1.0 - wither * 0.7);
		NORMAL_MAP = vec3(0.5 + sign(UV.x) * vein * -0.06, 0.5, 1.0);
	} else {
		// a far card: the same heart, cut out
		vec2 uv = UV;
		float d = length(uv);
		float th = atan(abs(uv.x), uv.y);
		float rim = heart_r(th);
		ALPHA = 1.0 - smoothstep(rim * 0.94, rim, d);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		float vein;
		col = leaf_colour(uv, clamp(d / max(rim, 0.01), 0.0, 1.0), COLOR.g, FRONT_FACING, vein);
		col = mix(col, frost_col, frost * 0.8);
		rough = 0.7;
		spec = 0.35;
		BACKLIGHT = vec3(0.2, 0.28, 0.06);
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
