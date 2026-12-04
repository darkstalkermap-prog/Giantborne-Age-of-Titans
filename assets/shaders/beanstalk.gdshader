// J1 (docs/systems/J1.md): the beanstalk's material - one shader for its three parts (BeanstalkModel builds the
// meshes, BeanstalkSite sets the uniforms):
//   part 0  the vine - braided strands, tendrils: the bark scan (assets/scans/bark.png, packed: RG normal, B moss,
//           A detail over 0.75) over a green that turns woody and grey-brown down the old stalk, moss in the furrows;
//   part 1  leaves and pods - the leaf drawn in its own UV (u across -1..1, v from the stalk 0 to the tip 1): midrib,
//           paired side veins, a paler underside, light through it; COLOR.g varies each leaf's green, COLOR.r is
//           how freely it flutters;
//   part 2  the far cards - leaf masses for the far LOD (the stalk seen across the map): noisy clumps cut with
//           alpha scissor, the same greens.
// Wind (all parts): the stalk bends as a whole (more with height: (y / stalk_height)^1.7), slowly, with a second
// faster wave; `storm` adds a hard sway and shake. `frost` whitens the leaves and rimes the vine; `scorch` blackens
// the vine near the root (chapter 8's fires); `felled` is unused by the stump (its own mesh).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform int part = 0;
uniform sampler2D bark_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float stalk_height = 50.0;
uniform float wind = 1.0;
uniform float storm : hint_range(0.0, 1.0) = 0.0;
uniform float frost : hint_range(0.0, 1.0) = 0.0;
uniform float scorch : hint_range(0.0, 1.0) = 0.0;
uniform vec3 green_young : source_color = vec3(0.30, 0.52, 0.17);
uniform vec3 green_old : source_color = vec3(0.26, 0.33, 0.14);
uniform vec3 wood : source_color = vec3(0.36, 0.30, 0.21);
uniform vec3 leaf_a : source_color = vec3(0.22, 0.44, 0.12);
uniform vec3 leaf_b : source_color = vec3(0.36, 0.55, 0.16);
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

vec3 sway(vec3 v) {
	float h = clamp(v.y / max(stalk_height, 0.5), 0.0, 1.2);
	float bend = pow(h, 1.7);
	float amp = (0.012 + 0.05 * storm) * stalk_height * wind;
	float t = TIME;
	vec2 d = vec2(sin(t * 0.31 + 0.6) + 0.45 * sin(t * 0.83 + v.y * 0.04), cos(t * 0.27) * 0.6 + 0.35 * sin(t * 0.71 + 1.3));
	d += storm * vec2(sin(t * 2.3 + v.y * 0.08), cos(t * 1.9 + v.y * 0.07)) * 0.8;
	v.xz += d * amp * bend;
	return v;
}

void vertex() {
	obj_pos = VERTEX;
	h_frac = COLOR.b;
	vec3 v = VERTEX;
	if (part == 1) {
		// the leaves flutter about their own surface, more in a storm
		float ph = dot(v, vec3(1.7, 0.9, 1.3));
		float fl = COLOR.r * (0.6 + 2.2 * storm) * wind;
		v += NORMAL * sin(TIME * (3.1 + 3.0 * storm) + ph) * 0.06 * fl * max(UV.y, 0.0);
	}
	if (part == 2) {
		v.y += sin(TIME * 0.7 + v.x * 0.1) * 0.4 * wind;
	}
	VERTEX = sway(v);
	view_dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec3 col;
	float rough = 0.85;
	float spec = 0.35;
	if (part == 0 && COLOR.a < 0.5) {
		// the cut face of the stump: pale wood, growth rings round the braid's strands, a dark rim
		float rr = length(obj_pos.xz);
		float ring = 0.5 + 0.5 * sin(rr * 9.0 + noise2(obj_pos.xz * 0.8) * 3.0);
		col = mix(vec3(0.62, 0.52, 0.36), vec3(0.5, 0.4, 0.27), ring * 0.6);
		col *= 0.85 + 0.25 * noise2(obj_pos.xz * 3.0);
		rough = 0.9;
	} else if (part == 0) {
		vec4 s = texture(bark_tex, UV * vec2(1.0, 1.0));
		float detail = 1.0 - smoothstep(120.0, 600.0, view_dist);
		// young and green at the top, woody and grey down the old foot of the stalk
		float woody = smoothstep(0.45, 0.0, h_frac) * smoothstep(0.0, 1.0, stalk_height / 60.0);
		vec3 base = mix(green_young, green_old, smoothstep(0.9, 0.3, h_frac));
		base = mix(base, wood, woody * 0.75);
		float streak = noise2(vec2(UV.x * 3.0, UV.y * 0.35));
		base *= 0.85 + 0.3 * streak;
		col = mix(base, base * (s.a / 0.75) * 1.05, detail);
		col = mix(col, vec3(0.17, 0.24, 0.08) * (s.a / 0.75), s.b * 0.55 * detail * (0.4 + woody));
		NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), vec3(s.rg, 1.0), 0.9 * detail);
		rough = mix(0.62, 0.92, woody);
		// frost on the vine: rime in the furrows and on what faces up
		float rime = frost * smoothstep(0.35, 0.75, s.a * 0.6 + noise2(UV * 9.0) * 0.5 + NORMAL.y * 0.2);
		col = mix(col, frost_col, rime * 0.85);
		rough = mix(rough, 0.45, rime);
		// scorch near the root
		float burn = scorch * smoothstep(0.06, 0.0, h_frac + noise2(UV * vec2(4.0, 0.5)) * 0.03);
		col = mix(col, vec3(0.05, 0.04, 0.035), burn * 0.9);
	} else if (part == 1 && COLOR.a < 0.5) {
		// a bean pod: smooth, waxy, the beans showing as swellings (the mesh's), paler toward its tip
		col = mix(vec3(0.42, 0.55, 0.17), vec3(0.6, 0.62, 0.24), smoothstep(0.2, 1.0, UV.y));
		col *= 0.9 + 0.15 * noise2(UV * vec2(3.0, 20.0));
		col = mix(col, frost_col, frost * 0.7);
		rough = 0.45;
		spec = 0.5;
		BACKLIGHT = vec3(0.12, 0.16, 0.03);
	} else if (part == 1) {
		float u = UV.x;
		float v = UV.y;
		vec3 base = mix(leaf_a, leaf_b, COLOR.g);
		// midrib and paired side veins running out and up to the edge
		float rib = 1.0 - smoothstep(0.0, 0.05, abs(u));
		float vein_t = fract(v * 6.0 - abs(u) * 2.2);
		float vein = (1.0 - smoothstep(0.0, 0.08, min(vein_t, 1.0 - vein_t))) * smoothstep(0.08, 0.2, abs(u)) * (1.0 - abs(u));
		float mott = noise2(vec2(u * 6.0, v * 9.0) + COLOR.g * 31.0);
		base *= 0.88 + 0.22 * mott;
		base = mix(base, base * 1.35 + vec3(0.04, 0.05, 0.0), max(rib * 0.8, vein * 0.45));
		// edges a little yellow and darker toward the base
		base = mix(base, base * vec3(1.15, 1.1, 0.7), smoothstep(0.75, 1.0, abs(u)) * 0.5);
		base *= mix(0.8, 1.0, smoothstep(0.0, 0.35, v));
		if (!FRONT_FACING) {
			base = base * vec3(1.12, 1.18, 1.0) + vec3(0.03, 0.04, 0.02);
		}
		col = base;
		float rime = frost * smoothstep(0.25, 0.7, mott * 0.7 + abs(u) * 0.5);
		col = mix(col, frost_col, rime);
		rough = mix(0.62, 0.4, rime);
		spec = 0.45;
		BACKLIGHT = vec3(0.24, 0.34, 0.06) * (1.0 - rime);
		NORMAL_MAP = vec3(0.5 + (rib * sign(u)) * -0.08 + vein * 0.05, 0.5, 1.0);
	} else {
		// far cards: leaf clumps around a darker middle, cut by alpha scissor
		vec2 q = UV * 2.0 - 1.0;
		float r = length(q * vec2(1.0, 0.85));
		float n = noise2(UV * 7.0 + COLOR.g * 17.0) * 0.55 + noise2(UV * 19.0) * 0.45;
		float a = smoothstep(1.0, 0.55, r + (n - 0.5) * 0.7);
		ALPHA = a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		col = mix(leaf_a, leaf_b, n) * mix(0.65, 1.05, n) * mix(0.75, 1.0, UV.y);
		col = mix(col, frost_col, frost * 0.8);
		rough = 0.9;
		spec = 0.2;
		BACKLIGHT = vec3(0.12, 0.17, 0.03);
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
