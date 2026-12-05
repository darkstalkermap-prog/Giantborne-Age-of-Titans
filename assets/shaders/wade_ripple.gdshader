// W1: the rings a giant's legs send across the water he wades (GiantTrail). One flat quad a ring in one MultiMesh
// (one draw call for every ring), laid on the water's surface: a crest of light foam running outward with a darker
// trough just inside it, the ring opening fast and slowing (an ease-out on its life), thinning and fading as it
// spreads, its edge a little uneven (value noise round it) so it never reads as a drawn circle. Rings from a leg
// that moves overlap into a wake; a footfall's ring is wider and stronger, and while he stands they come slowly and
// gently. Per instance (INSTANCE_CUSTOM): r its birth (s, on `now`'s clock), g its life (s), b its strength (0..1),
// a a seed. The quad's scale is the ring's widest radius. The crest is broken into a lace of foam
// (assets/w1/foam.png, tools/textures/build_w1_textures.py, sampled in world space so its bubbles keep their size on
// every ring, drifting slowly outward), so it reads as water thrown white, not a painted line. No screen reads (the
// compatibility renderer).
// The follow-up (ankle-deep rings were faint, worst by a bank and in bright light): the crest is never thinner than
// `crest_min_m` (GiantTrail sets it from his height, so it holds a few pixels from his camera), its foam is denser
// at its top, and a dark band runs on both sides of it - the trough inside and the shadowed face outside - so the
// crest reads against bright water as well as dark. INSTANCE_CUSTOM.a's whole part is the ring's kind: 0 a ring, 1 a
// splat - the white water churned round a foot slapped down in the shallows, a foamy disc that bursts open with a
// ring at its edge and breaks up from the middle as it fades (its fraction is the seed).
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float now = 0.0;
uniform vec3 foam : source_color = vec3(0.84, 0.88, 0.88);
uniform vec3 trough : source_color = vec3(0.05, 0.08, 0.09);
uniform float lift = 0.04;
uniform sampler2D foam_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
// The foam texture's tile (m) in the world.
uniform float foam_tile_m = 3.5;
// The crest's least width (m): GiantTrail sets it by his height.
uniform float crest_min_m = 0.12;

varying vec4 custom;
varying vec2 world_xz;
varying float radius_m;

void vertex() {
	custom = INSTANCE_CUSTOM;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	radius_m = max(length(MODEL_MATRIX[0].xyz) * 0.5, 0.01);
	// a ring past its life is wholly clear (fragment: step(age, life)): collapse its quad so it is never rasterized
	if (now - INSTANCE_CUSTOM.r > max(INSTANCE_CUSTOM.g, 0.01)) {
		VERTEX = vec3(0.0);
	}
}

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

float vnoise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}

void fragment() {
	float kind = floor(custom.a);
	float seed = fract(custom.a);
	float age = now - custom.r;
	float life = max(custom.g, 0.01);
	float t = clamp(age / life, 0.0, 1.0);
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	// the ring opens fast and slows (a splat bursts open faster); its edge wavers a little
	float rr = 1.0 - pow(1.0 - t, kind > 0.5 ? 3.5 : 2.2);
	float k = (seed * 6.2831 + ang) * 1.0;
	rr *= 1.0 + 0.035 * (vnoise1(k * 2.0 + seed * 50.0) - 0.5) + 0.02 * sin(ang * 5.0 + seed * 30.0);
	// the crest's width: a share of the ring, never under crest_min_m
	float w = max(0.05 + 0.1 * t, crest_min_m / radius_m);
	float crest = exp(-pow((r - rr) / w, 2.0));
	float dip = exp(-pow((r - rr + 1.7 * w) / (w * 1.3), 2.0));
	// the crest's shadowed outer face: a thin darker band just outside it
	float face = exp(-pow((r - rr - 1.3 * w) / (w * 0.7), 2.0));
	// a second, fainter ring behind the first
	float rr2 = rr * 0.72;
	float crest2 = exp(-pow((r - rr2) / (w * 0.9), 2.0)) * 0.45;
	float strength = custom.b * pow(1.0 - t, 1.25) * smoothstep(0.0, 0.08, t) * step(age, life);
	float edge = 1.0 - smoothstep(0.92, 1.0, r);
	// the lace of foam on the crest, drifting outward with it
	vec2 out_dir = normalize(p + vec2(1e-4));
	float lace = texture(foam_tex, world_xz / foam_tile_m + out_dir * t * 0.15 + seed * 7.0).r;
	float lace2 = texture(foam_tex, world_xz / (foam_tile_m * 0.43) - out_dir * t * 0.1).r;
	float froth = clamp(0.25 + 1.1 * lace * (0.6 + 0.6 * lace2), 0.0, 1.4);
	// denser at the crest's top: the foam there is unbroken
	froth = mix(froth, max(froth, 0.95), smoothstep(0.55, 0.95, crest));
	float body = crest + crest2;
	if (kind > 0.5) {
		// a splat: churned white water filling the disc, breaking up from the middle outward as it fades
		float hole = smoothstep(0.0, 1.0, t * 1.6) * rr;
		float fill = smoothstep(rr + w, rr - w * 0.5, r) * smoothstep(hole - 0.25, hole + 0.05, r);
		body = max(crest * 1.2, fill * (0.45 + 0.75 * lace));
		dip *= 0.4;
	}
	float a_foam = clamp(body * strength * froth, 0.0, 1.0) * edge;
	float a_dip = clamp((dip * 0.75 + face * 0.45) * strength, 0.0, 1.0) * edge;
	ALBEDO = mix(trough, foam, a_foam / max(a_foam + a_dip, 1e-4));
	ALPHA = clamp(a_foam * 0.95 + a_dip * 0.6, 0.0, 0.92);
}
