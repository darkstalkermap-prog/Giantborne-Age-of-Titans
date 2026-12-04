// W1: a giant's footprint pressed into soft ground (GiantTrail). One flat quad a print in one MultiMesh (one draw
// call for every print), drawn multiplied over the ground under it (blend_mul): it only darkens what is there, so it
// reads on grass, earth, mud and snow alike with no textures and no screen reads (the compatibility renderer, the
// Web). The print is a signed distance field in the quad: heel, the outer edge of the arch, the ball and - bare
// feet - five toes, or a shoe's rounded front; inside it the trodden floor darkens toward the walls (the heel and
// the toes press deepest), a thin dark crease marks its edge and a faint ring of pushed-up soil lies round it; value
// noise breaks the edge and the floor so no two prints are alike. Per instance (INSTANCE_CUSTOM): r its birth (s, on
// `now`'s clock), g how deep (0..1, by stage), b the foot (0 left, 1 right: mirrored), a a seed (+ 1 for a bare
// foot). It presses in over PRESS_S and fades out over the last FADE share of `life`. The quad is pulled toward the
// camera by `lift` m in view space, so it never sinks into the terrain's facets.
shader_type spatial;
render_mode blend_mul, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform float now = 0.0;
uniform float life = 40.0;
uniform float fade = 0.4;
uniform float press_s = 0.12;
uniform float lift = 0.05;
uniform vec3 tint : source_color = vec3(0.86, 0.8, 0.72);

varying vec4 custom;

void vertex() {
	custom = INSTANCE_CUSTOM;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float d = length(v.xyz);
	v.xyz *= max(0.0, 1.0 - lift / max(d, 0.001));
	VERTEX = v.xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// an ellipse's distance (approximate: negative inside), centre c, radii r
float ell(vec2 p, vec2 c, vec2 r) {
	vec2 q = (p - c) / r;
	return (length(q) - 1.0) * min(r.x, r.y);
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

void fragment() {
	float born = custom.r;
	float deep = custom.g;
	float side = custom.b > 0.5 ? 1.0 : -1.0;
	float bare = custom.a >= 1.0 ? 1.0 : 0.0;
	float seed = fract(custom.a) * 97.0;
	// x across the foot (+ the outer side), y along it (+ the toe); the quad is twice as long as wide
	vec2 p = vec2((UV.x - 0.5) * 2.0 * side, (0.5 - UV.y) * 2.0);
	vec2 pn = p * vec2(1.0, 2.0);   // (isotropic units for the noise)
	float wob = (vnoise(pn * 3.1 + seed) - 0.5) * 0.08 + (vnoise(pn * 9.0 + seed * 1.7) - 0.5) * 0.035;
	float d = ell(p, vec2(0.04, -0.62), vec2(0.5, 0.3));            // heel
	d = smin(d, ell(p, vec2(0.24, -0.16), vec2(0.34, 0.42)), 0.12);   // the outer edge of the arch
	d = smin(d, ell(p, vec2(-0.04, 0.28), vec2(0.74, 0.3)), 0.14);    // ball
	float toes = ell(p, vec2(-0.02, 0.56), vec2(0.7, 0.36));          // a shoe's front
	if (bare > 0.5) {
		toes = ell(p, vec2(-0.44, 0.78), vec2(0.21, 0.17));           // the big toe
		toes = min(toes, ell(p, vec2(-0.08, 0.76), vec2(0.13, 0.12)));
		toes = min(toes, ell(p, vec2(0.17, 0.70), vec2(0.12, 0.11)));
		toes = min(toes, ell(p, vec2(0.38, 0.62), vec2(0.1, 0.095)));
		toes = min(toes, ell(p, vec2(0.56, 0.51), vec2(0.09, 0.085)));
		d = min(d, toes);
	} else {
		d = smin(d, toes, 0.12);
	}
	d += wob;
	// press-in and fade-out
	float age = now - born;
	float shown = smoothstep(0.0, press_s, age) * (1.0 - smoothstep(life * (1.0 - fade), life, age));
	// the trodden floor: darker toward its walls, deepest at the heel and the toes; soil grain in it
	float inside = 1.0 - smoothstep(-0.03, 0.0, d);
	float wall = smoothstep(-0.16, -0.01, d) * inside;
	float press = 0.45 + 0.35 * smoothstep(0.1, -0.7, p.y) + 0.35 * smoothstep(0.45, 0.85, p.y);
	float grain = vnoise(pn * 14.0 + seed * 3.0);
	float floor_dark = inside * (0.22 + 0.2 * press + 0.12 * grain) + wall * 0.22;
	// the crease at its edge, and the pushed-up soil round it
	float crease = exp(-pow(d / 0.018, 2.0)) * 0.25;
	float rim = (1.0 - smoothstep(0.0, 0.16, d)) * step(0.0, d) * 0.1 * (0.6 + 0.8 * vnoise(pn * 6.0 + seed));
	float dark = clamp((floor_dark + crease + rim) * deep, 0.0, 0.85) * shown;
	ALBEDO = vec3(1.0) - dark * (vec3(1.0) - tint * 0.55);
}
