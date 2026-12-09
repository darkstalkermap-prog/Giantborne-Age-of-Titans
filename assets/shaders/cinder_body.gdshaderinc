// The Cinder Titan's own body and its plates: what cinder_body.gdshader and cinder_body_plate.gdshader share (see the
// first for what it draws). CINDER_PLATE: a plate cut out of his skin (tools/titans/plates.py), drawn on both faces,
// the hollow side dark. `crack` (CinderModel.set_plate_crack) splits a plate open onto the fire inside him; `bare` 1 on
// the skin under a plate (shown once it breaks): a raw crust, its net of thin cracks running all over it and hotter.

// DESK1: a vertex colour authored as a screen (sRGB) colour, in the space the renderer lights in: unchanged on the
// web's compatibility renderer (its output is sRGB), made linear on the desktop's Forward+.
vec3 desk_vc(vec3 c, bool srgb_out) {
	return srgb_out ? c : mix(pow((c + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}
#include "res://assets/shaders/cinder_common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float heat : hint_range(0.0, 1.0) = 1.0;
uniform float glow_energy : hint_range(0.0, 10.0) = 2.2;
uniform float crack_cells = 64.0;
uniform float solid_fire : hint_range(0.0, 1.0) = 0.0;
uniform float graft_gain = 1.0;
uniform float rest_cracks : hint_range(0.0, 1.0) = 0.0;   // a net of thin lava cracks laid over the body in its rest pose
uniform float rest_crack_cells = 0.7;
uniform float paint_gain = 1.0;   // the paint's own brightness (a generated paint is made for a studio, not for his fire)
uniform float fire_from : hint_range(0.0, 1.0) = 0.10;
uniform float fire_to : hint_range(0.0, 1.0) = 0.34;
uniform float fire_floor : hint_range(0.0, 1.0) = 0.16;   // how bright the paint must be to be fire and not a warm stone
uniform float grain_cells = 110.0;
uniform float crack : hint_range(0.0, 1.0) = 0.0;   // a plate's split (0 whole .. 1 little holds it)
uniform float bare : hint_range(0.0, 1.0) = 0.0;    // the skin a broken plate left bare
uniform vec3 ash_color : source_color = vec3(0.36, 0.345, 0.33);
uniform vec3 ember_color : source_color = vec3(0.16, 0.05, 0.025);
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 flash = vec3(0.0);

void fragment() {
	vec3 at = texture(albedo_tex, UV).rgb;
	// COLOR.a: 1 on the generated skin; 0 where a part was grafted on (the rig's own hands) or drawn in under a plate -
	// there the paint is the vertex colour (the forearms' skin tone, from tools/titans/fit_body.py) mottled by a noise
	// in the rest pose, and no crack net in UV (their UVs are not a skin's)
	float net = COLOR.a;
	float mottle = 0.45 + 1.1 * (0.5 * cn_fbm(UV2 * 2.6) + 0.5 * cn_fbm(UV2.yx * 2.6 + 3.7));
	at = mix(desk_vc(COLOR.rgb, OUTPUT_IS_SRGB) * graft_gain * mottle, at, net);
	float lum = dot(at, vec3(0.299, 0.587, 0.114));
	// the fire in the paint: its orange, and bright enough to be the furnace and not a brown stone
	float painted = smoothstep(fire_from, fire_to, at.r - at.b) * smoothstep(fire_floor, fire_floor + 0.3, at.r);
	float fire = painted * net * (1.0 - solid_fire);
	// the paint lays its fire on in wide patches; a furnace under a crust shows as veins. So a painted patch is crust
	// too - thin, ember-dark - and the fire is the net of cracks across it (Voronoi seams in UV, as cinder_skin's),
	// wide where the paint is hottest. Outside the patches the same net runs fine and only here and there.
	vec2 q = UV * crack_cells + (vec2(cn_fbm(UV * 11.0), cn_fbm(UV * 11.0 + 3.1)) - 0.5) * 1.6;
	vec2 e = cn_cell_edge(q);
	// (a paint that carries its own cracks needs few of these)
	float live = smoothstep(0.62, 0.78, cn_fbm(UV * 7.0 + vec2(e.y * 0.25))) * net * (1.0 - solid_fire);
	float width = mix(0.03, 0.11, fire);
	float seam = (1.0 - smoothstep(width * 0.3, width, e.x)) * max(fire, live * 0.8);
	float near = (1.0 - smoothstep(width, width * 3.5, e.x)) * max(fire, live * 0.6);
	vec3 a = mix(at, ember_color * (0.7 + 0.9 * cn_fbm(UV * 40.0)), painted * (1.0 - solid_fire) * 0.92);
	// (a paint with its own cracks has an atlas of small islands: a noise in UV would speckle it, so it is left as painted)
	a *= mix(0.8 + 0.4 * cn_fbm(UV2 * 6.0), mix(0.8 + 0.4 * cn_fbm(UV * grain_cells), paint_gain, solid_fire), net);
	float ash = smoothstep(0.5, 0.82, cn_fbm(UV * 34.0 + 2.0));
	a = mix(a, ash_color * (0.55 + 0.5 * lum), ash * 0.16 * (1.0 - fire) * (1.0 - solid_fire * net));
	// quenched: the crust greys with steam and the fire sinks
	a = mix(a, ash_color * 0.85 * (0.7 + 0.3 * lum), (1.0 - heat) * 0.4);
	a = mix(a, vec3(0.22, 0.07, 0.03), seam * 0.5);
	float flick = 0.82 + 0.18 * sin(TIME * 1.7 + UV.x * 40.0) * sin(TIME * 0.9 + UV.y * 31.0);
	float t = mix(0.08, 0.55, heat) * (0.8 + 0.2 * flick);
	vec3 emit = cn_fire(t + 0.15 * seam) * seam * glow_energy * mix(0.15, 1.0, heat);
	// a dull warmth round the cracks and under the thin crust of a painted patch
	emit += cn_fire(0.05) * (near * 0.3 + fire * 0.12) * heat;
	// solid_fire (the head): what the paint lights is small and meant - his eyes - and burns whole
	// (in the paint's own colour, so a cut gem keeps its facets and a crack its orange, and is not one white blot)
	emit += mix(cn_fire(t), at * 1.3, 0.6) * painted * solid_fire * glow_energy * 0.7 * mix(0.15, 1.0, heat);
	// the thin cracks: a generated paint blurs them away and its atlas is too broken to draw them in UV, so the net is
	// laid in the rest pose (UV2: seen a little from the side, so no face of him lies along it), live in patches -
	// and on bare skin everywhere, wider and hotter: the crust there is new and thin
	vec2 rq = UV2 * rest_crack_cells * (1.0 + 0.6 * bare);
	rq += (vec2(cn_fbm(rq * 0.35), cn_fbm(rq * 0.35 + 3.1)) - 0.5) * 1.3;
	vec2 re = cn_cell_edge(rq);
	float rlive = max(smoothstep(0.5, 0.64, cn_fbm(rq * 0.5 + 5.0)) * rest_cracks * net, bare) * (1.0 - painted * net);
	float rwide = 1.0 + 0.9 * bare;
	float rseam = (1.0 - smoothstep(0.006 * rwide, 0.026 * rwide, re.x)) * rlive;
	a = mix(a, vec3(0.2, 0.06, 0.025), rseam * 0.7);
	emit += cn_fire(t - 0.16 + 0.12 * bare) * rseam * glow_energy * (0.5 + 0.5 * bare) * mix(0.15, 1.0, heat);
	emit += cn_fire(0.05) * (1.0 - smoothstep(0.026 * rwide, 0.12 * rwide, re.x)) * rlive * (0.15 + 0.25 * bare) * heat;
	// a plate split (set_plate_crack): splits in the rest coordinate (his own metres: cells of 3 m, then of 1.2 m,
	// a little bent so none runs ruled) open onto the fire, the crust lifted dark along their lips
	if (crack > 0.001) {
		vec2 c2 = UV2 + 0.35 * vec2(cn_noise(UV2 * 0.7 + 3.0), cn_noise(UV2 * 0.7 + 19.0));
		float w = mix(0.06, 0.12, crack);
		float e1 = cn_cell_edge(c2 / 3.0 + 31.0).x * 3.0;
		float e2 = cn_cell_edge(c2 / 1.2 + 57.0).x * 1.2;
		float fine = smoothstep(0.6, 0.85, crack);
		float split = max(1.0 - smoothstep(w * 0.5, w, e1), (1.0 - smoothstep(w * 0.35, w * 0.7, e2)) * fine);
		float lip = clamp(max(1.0 - smoothstep(w, w * 2.6, e1), (1.0 - smoothstep(w * 0.7, w * 1.8, e2)) * fine) - split, 0.0, 1.0);
		a = mix(a, a * 0.5, lip * 0.7);
		a = mix(a, vec3(0.25, 0.07, 0.02), split);
		// (molten orange: hotter and it read white, a light and not a wound)
		emit += cn_fire(t + 0.12) * split * glow_energy * 0.75 * mix(0.2, 1.0, heat);
		emit += cn_fire(0.08) * lip * 0.4 * heat;
	}
#ifdef CINDER_PLATE
	// (the hollow side of the shell - its fallen copy lies hollow side up as often as not: dark, a dull glow in it)
	if (!FRONT_FACING) {
		a = vec3(0.06, 0.05, 0.045) * mottle;
		emit = cn_fire(0.05) * 0.15 * heat * mottle;
		fire = 0.0;
	}
#endif
	ALBEDO = a * mix(vec3(1.0), tint.rgb, clamp(tint.a, 0.0, 1.0));
	ROUGHNESS = mix(0.93, 0.8, fire);
	METALLIC = 0.0;
	SPECULAR = 0.25;
	EMISSION = flash + emit;
}
