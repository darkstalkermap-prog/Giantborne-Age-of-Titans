// HOME2 (docs/systems/HOME2.md): the sea of clouds under the giant's home (HomeSky: one wide ring of quads round the
// castle, below its floor). Soft heaped cloud from a few octaves of value noise in world space, drifting slowly;
// the tops lit warm from the sun's side, the hollows cool; open in places, so the world shows far below through the
// gaps. It fades in from its inner rim (the castle's own cloud bank is there) and, far out, into the sky's colour at
// the horizon, so its edge is never seen. Unshaded and blended, never written to depth: one draw call.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform vec3 lit_col : source_color = vec3(1.0, 0.94, 0.84);
uniform vec3 shade_col : source_color = vec3(0.74, 0.73, 0.83);
uniform vec3 horizon_col : source_color = vec3(0.94, 0.88, 0.82);
// toward the sun over the sea (x, z)
uniform vec2 sun_xz = vec2(-0.88, 0.47);
uniform vec3 centre = vec3(0.0);
uniform float inner_m = 140.0;
uniform float outer_m = 2300.0;
uniform float scale_m = 620.0;
uniform float cover = 0.47;

varying vec3 wp;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float heap(vec2 p) {
	float n = noise(p) * 0.55;
	n += noise(p * 2.13 + vec2(5.2, 1.3)) * 0.28;
	n += noise(p * 4.37 + vec2(2.7, 9.1)) * 0.17;
	return n;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = (wp.xz + vec2(TIME * 1.6, TIME * 0.7)) / scale_m;
	float h = heap(q);
	// a sample a little toward the sun: higher there, this side is in its own shade
	float hs = heap(q + normalize(sun_xz) * 0.05);
	float d = length(wp.xz - centre.xz);
	float far = smoothstep(outer_m * 0.3, outer_m, d);
	// far out the gaps close (the sea seen edge-on is unbroken)
	float c = cover - far * 0.3;
	// a heap's edge is soft but short; its middle stands thick and white
	float dens = smoothstep(c - 0.01, c + 0.06, h);
	float thick = smoothstep(c, c + 0.22, h);
	float lit = clamp(0.3 + thick * 0.55 + (h - hs) * 5.0, 0.0, 1.0);
	vec3 col = mix(shade_col, lit_col, lit);
	col = mix(col, horizon_col, far * 0.7);
	float rim = smoothstep(inner_m, inner_m * 1.6, d) * (1.0 - smoothstep(outer_m * 0.9, outer_m, d));
	ALBEDO = col;
	ALPHA = clamp(max(dens, far * 0.9) * rim, 0.0, 1.0);
}
