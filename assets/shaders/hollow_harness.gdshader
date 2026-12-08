shader_type spatial;
// The Hollow Titan's own harness (HollowModel._wear_harness): the pieces of his generated suit of armour
// (tools/titans/fit_body.py --pieces) in their painted picture. Each piece is a part of one hull, cut out: a shell
// with nothing behind it, so both its faces are drawn, and the inner one is what hollow_armour.gdshader makes of an
// inner face - near black, lit only by the oath-knot's pale gold where it faces it. The same states as that shader
// (HollowModel sets them on both): crack, resonance, knot_pos / knot_glow, life.
// The picture is a painter's: iron painted grey, rust and cloth painted in colour. What it colours is rough and no
// metal; the grey is iron. A piece is rigid and unskinned, so VERTEX is the model's rest pose: the cracks lie in it
// and do not slide.
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float paint_gain = 0.55;   // (a sheet's paint is lit for a studio: under the game's sun dark iron bleaches to pink)
uniform float paint_gamma = 1.2;
uniform float iron_metal : hint_range(0.0, 1.0) = 0.35;
uniform float iron_rough : hint_range(0.0, 1.0) = 0.5;
uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform float resonance : hint_range(0.0, 1.0) = 0.0;
uniform vec3 knot_pos = vec3(0.0, 24.4, 1.4);
uniform float knot_glow = 1.0;
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform vec3 oath_light : source_color = vec3(1.0, 0.83, 0.52);
uniform float seed_offset = 0.0;

varying vec3 local_pos;
varying vec3 local_nrm;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i + vec3(0, 0, 0)), hash3(i + vec3(1, 0, 0)), f.x),
		mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
		mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

vec3 hash33(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453123);
}

// the distance to the nearest cell edge of a 3D Voronoi (F2 - F1): small along the edges - a crack's path
float cell_edge(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int k = -1; k <= 1; k++) {
		for (int j = -1; j <= 1; j++) {
			for (int h = -1; h <= 1; h++) {
				vec3 g = vec3(float(h), float(j), float(k));
				vec3 o = hash33(i + g);
				float d = length(g + o - f);
				if (d < f1) {
					f2 = f1;
					f1 = d;
				} else if (d < f2) {
					f2 = d;
				}
			}
		}
	}
	return f2 - f1;
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise3(p);
		p = p * 2.07 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	local_pos = VERTEX;
	local_nrm = NORMAL;
}

void fragment() {
	vec3 paint = texture(albedo_tex, UV).rgb;
	float hi = max(paint.r, max(paint.g, paint.b));
	float lo = min(paint.r, min(paint.g, paint.b));
	// what the paint colours (rust, the cloth) against what it leaves grey (the iron)
	float dull = smoothstep(0.2, 0.36, (hi - lo) / max(hi, 0.02));
	vec3 col = pow(paint, vec3(paint_gamma)) * paint_gain;
	float metal = mix(iron_metal, 0.0, dull);
	float rough = mix(iron_rough, 0.92, dull);
	vec3 p = local_pos + vec3(seed_offset);
	// damage: splits along a cellular pattern that open as the plate fails (as hollow_armour's)
	float splits = 0.0;
	if (crack > 0.01) {
		float e = cell_edge(p * 0.42 + vec3(5.3));
		float reach = smoothstep(0.55 - 0.35 * crack, 0.75 - 0.3 * crack, fbm(p * 0.3 + 2.0));
		float w = mix(0.03, 0.1, crack);
		splits = (1.0 - smoothstep(w * 0.4, w, e)) * reach;
		// the split's lips: bare iron where the plate tore. On this dark, painted iron a black split alone is not
		// seen (hollow_armour's plates are paler): the pale lip beside it is what reads from the ground.
		float lip = (1.0 - smoothstep(w, w * 1.8, e)) * reach * (1.0 - splits);
		col = mix(col, vec3(0.5, 0.47, 0.42), lip * 0.6);
		metal = mix(metal, 0.85, lip);
		rough = mix(rough, 0.38, lip);
		col = mix(col, vec3(0.01), splits);
		metal = mix(metal, 0.0, splits);
		rough = mix(rough, 0.95, splits);
	}
	vec3 emit = vec3(0.0);
	if (!FRONT_FACING) {
		// inside the shell: nothing - near black, the knot's light on what faces it
		vec3 to_knot = knot_pos - local_pos;
		float d = length(to_knot);
		float facing = clamp(dot(-normalize(local_nrm), to_knot / max(d, 0.001)), 0.0, 1.0);
		col = vec3(0.012, 0.011, 0.01);
		metal = 0.0;
		rough = 0.95;
		emit = oath_light * knot_glow * life * facing * facing * 0.16 / (1.0 + 0.08 * d * d);
	} else {
		// the oath's light in the deepest of the splits only
		emit += oath_light * splits * smoothstep(0.7, 1.0, crack) * 0.12 * life;
		// the echo: a pale pulse along what the paint shows bright - the worn edges, the gilt
		float edge = smoothstep(0.18, 0.5, hi);
		float pulse = 0.5 + 0.5 * sin(TIME * mix(2.0, 9.0, resonance) + p.y * 0.4);
		emit += vec3(0.75, 0.8, 0.85) * resonance * resonance * (0.25 + 0.75 * edge) * pulse * 0.5 * life;
	}
	ALBEDO = col;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	EMISSION = emit;
}
