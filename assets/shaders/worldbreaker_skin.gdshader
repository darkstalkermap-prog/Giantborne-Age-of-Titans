shader_type spatial;
// F1: the Worldbreaker's hide and the rock on him (WorldbreakerModel). The vertex colour: r = rock (0 the hide, 1 a
// crag), g = iron, b = the piece's tone, a = how open the surface is (low in a crease). UV and UV2.x carry the rest
// position, so the grain, the seams and the lichen are fixed to him however he moves. The hide is a weathered dark
// stone, close-grained, split by fine seams; the crags a coarser, paler rock with frost on what faces up; the iron
// black and rust-streaked. `crack`: a plate failing (its seams open and the cold light shows in them); `wrath`: the
// light in him rising (faint in his seams, brighter near his heart); `life`: it going out at his fall.

render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 hide_dark : source_color = vec3(0.37, 0.355, 0.33);
uniform vec3 hide_light : source_color = vec3(0.6, 0.57, 0.51);
uniform vec3 rock_dark : source_color = vec3(0.42, 0.41, 0.385);
uniform vec3 rock_light : source_color = vec3(0.68, 0.66, 0.62);
uniform vec3 lichen : source_color = vec3(0.4, 0.42, 0.3);
uniform vec3 frost : source_color = vec3(0.74, 0.76, 0.79);
uniform vec3 iron_col : source_color = vec3(0.11, 0.105, 0.1);
uniform vec3 rust : source_color = vec3(0.33, 0.19, 0.1);
uniform vec3 glow_col : source_color = vec3(0.7, 0.84, 1.0);
uniform vec3 heart_pos = vec3(0.0, 24.9, 3.05);
uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform float wrath : hint_range(0.0, 1.0) = 0.0;
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float bump_strength = 0.55;

varying vec3 rp;
varying vec4 vcol;
varying vec3 world_n;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i + vec3(0, 0, 0)), hash3(i + vec3(1, 0, 0)), f.x),
			mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
			mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec3(1.7, 9.2, 3.1);
		a *= 0.5;
	}
	return s;
}

// a network of seams: 0 on a seam, 1 away from it
float seams(vec3 p) {
	float n = vnoise(p) * 2.0 - 1.0;
	float m = vnoise(p * 2.1 + vec3(4.0)) * 2.0 - 1.0;
	return smoothstep(0.0, 0.09, abs(n)) * smoothstep(0.0, 0.07, abs(m) + 0.035);
}

void vertex() {
	rp = vec3(UV.x, UV.y, UV2.x);
	vcol = COLOR;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float rock = vcol.r;
	float iron = vcol.g;
	float tone = vcol.b;
	float ao = vcol.a;
	// the grain: fine in the hide, coarse in the rock
	vec3 q = rp * mix(0.9, 0.55, rock);
	float grain = fbm(q * 1.6);
	float fine = vnoise(rp * 9.0);
	float seam = seams(rp * mix(0.75, 0.5, rock));
	float wide_seam = seams(rp * 0.22 + vec3(3.0));
	float h = grain * 0.7 + fine * 0.18 - (1.0 - seam) * 0.35 - (1.0 - wide_seam) * 0.5;
	vec3 base = mix(mix(hide_dark, hide_light, smoothstep(0.25, 0.85, grain + (tone - 0.5) * 0.4)),
		mix(rock_dark, rock_light, smoothstep(0.2, 0.9, grain + (tone - 0.5) * 0.5)), rock);
	// lichen in the hollows of the rock and the hide's old flats; frost on what faces the sky
	float lich = smoothstep(0.55, 0.75, fbm(rp * 0.35 + vec3(11.0))) * (0.45 + 0.55 * rock) * (1.0 - iron);
	base = mix(base, lichen * (0.6 + 0.5 * grain), lich * 0.55);
	float up = clamp(world_n.y, 0.0, 1.0);
	float fr = smoothstep(0.55, 0.95, up) * smoothstep(0.35, 0.7, grain + 0.25 * rock) * (1.0 - iron);
	base = mix(base, frost, fr * 0.6);
	// the iron: black, hammered, rust bleeding from it
	vec3 ir = mix(iron_col, rust, smoothstep(0.45, 0.8, fbm(rp * 2.5)) * 0.8);
	base = mix(base, ir, iron);
	// the seams dark, the creases darker
	float dark = mix(0.68, 1.0, seam) * mix(0.82, 1.0, wide_seam);
	base *= mix(1.0, dark, 1.0 - iron * 0.7);
	base *= mix(0.55, 1.0, ao);
	// a plate failing: wide cracks opening across it
	float cr = 0.0;
	if (crack > 0.0) {
		float cs = seams(rp * 0.9 + vec3(7.0));
		cr = (1.0 - cs) * smoothstep(0.0, 0.5, crack) * (0.6 + 0.4 * crack);
		base *= 1.0 - cr * 0.7;
	}
	// the cold light in him: in his seams, near his heart and in a failing plate's cracks
	float near_heart = exp(-dot(rp - heart_pos, rp - heart_pos) / 30.0);
	float light = ((1.0 - wide_seam) * (1.0 - seam * 0.6) * (0.25 + 0.75 * near_heart) * wrath + cr * 0.7) * life * (1.0 - iron);
	EMISSION = glow_col * light * 0.9;
	ALBEDO = base;
	ROUGHNESS = mix(mix(0.82, 0.92, rock), 0.55, iron);
	METALLIC = iron * 0.55;
	// the grain's relief, from the screen's derivatives of its height
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	float k = bump_strength * mix(1.0, 1.6, rock) * (1.0 - iron * 0.6);
	NORMAL = normalize(abs(det) * NORMAL - grad * k);
}
