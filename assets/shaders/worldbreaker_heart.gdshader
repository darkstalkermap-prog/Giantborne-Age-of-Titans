shader_type spatial;
// F1: the Worldbreaker's heart (WorldbreakerModel): a knot of pale crystal in his breast that burns cold. `glow`
// (0..1) its light: dim under the breaststone, bright bare, rising with his wrath, gone at his fall.
// F2: depth - the core burns white and the light fades blue toward the crystals' tips (their rest position's distance
// from `centre`); each facet catches it differently (the flat-shaded facets' facing), the edges of a crystal seen
// side-on glow brighter (light through its length), and a slow pulse runs out from the core along the shards.

render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

uniform vec3 core : source_color = vec3(0.92, 0.97, 1.0);
uniform vec3 mid : source_color = vec3(0.55, 0.74, 1.0);
uniform vec3 edge : source_color = vec3(0.16, 0.27, 0.52);
uniform float glow : hint_range(0.0, 2.0) = 0.6;
uniform vec3 centre = vec3(0.0, 24.9, 3.05);

varying vec3 rp;

void vertex() {
	rp = vec3(UV.x, UV.y, UV2.x);
}

void fragment() {
	float d = length(rp - centre);
	float inner = 1.0 - smoothstep(0.25, 1.6, d);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.0);
	// the facets: a facet's own tilt to the view picks its brightness (a crystal, not a disc)
	float facet = 0.55 + 0.45 * abs(fract(dot(NORMAL, vec3(3.1, 5.7, 2.3)) * 1.7) * 2.0 - 1.0);
	float pulse = 0.82 + 0.18 * sin(TIME * 1.8 - d * 3.2);
	vec3 c = mix(edge, mid, clamp(inner * 1.4 + rim * 0.5, 0.0, 1.0));
	c = mix(c, core, inner * inner);
	c *= facet * (0.75 + 0.6 * rim);
	ALBEDO = c * glow * pulse * 1.6;
}
