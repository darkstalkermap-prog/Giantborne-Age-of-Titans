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
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float now = 0.0;
uniform vec3 foam : source_color = vec3(0.84, 0.88, 0.88);
uniform vec3 trough : source_color = vec3(0.05, 0.08, 0.09);
uniform float lift = 0.04;
uniform sampler2D foam_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
// The foam texture's tile (m) in the world.
uniform float foam_tile_m = 3.5;

varying vec4 custom;
varying vec2 world_xz;

void vertex() {
	custom = INSTANCE_CUSTOM;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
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
	float age = now - custom.r;
	float life = max(custom.g, 0.01);
	float t = clamp(age / life, 0.0, 1.0);
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	// the ring opens fast and slows; its edge wavers a little
	float rr = 1.0 - pow(1.0 - t, 2.2);
	float k = (custom.a * 6.2831 + ang) * 1.0;
	rr *= 1.0 + 0.035 * (vnoise1(k * 2.0 + custom.a * 50.0) - 0.5) + 0.02 * sin(ang * 5.0 + custom.a * 30.0);
	float w = 0.05 + 0.1 * t;
	float crest = exp(-pow((r - rr) / w, 2.0));
	float dip = exp(-pow((r - rr + 1.7 * w) / (w * 1.3), 2.0));
	// a second, fainter ring behind the first
	float rr2 = rr * 0.72;
	float crest2 = exp(-pow((r - rr2) / (w * 0.9), 2.0)) * 0.45;
	float strength = custom.b * pow(1.0 - t, 1.25) * smoothstep(0.0, 0.08, t) * step(age, life);
	float edge = 1.0 - smoothstep(0.92, 1.0, r);
	// the lace of foam on the crest, drifting outward with it
	vec2 out_dir = normalize(p + vec2(1e-4));
	float lace = texture(foam_tex, world_xz / foam_tile_m + out_dir * t * 0.15 + custom.a * 7.0).r;
	float lace2 = texture(foam_tex, world_xz / (foam_tile_m * 0.43) - out_dir * t * 0.1).r;
	float froth = clamp(0.25 + 1.1 * lace * (0.6 + 0.6 * lace2), 0.0, 1.4);
	float a_foam = clamp((crest + crest2) * strength * froth, 0.0, 1.0) * edge;
	float a_dip = clamp(dip * strength * 0.55, 0.0, 1.0) * edge;
	ALBEDO = mix(trough, foam, a_foam / max(a_foam + a_dip, 1e-4));
	ALPHA = clamp(a_foam * 0.82 + a_dip * 0.5, 0.0, 0.85);
}
