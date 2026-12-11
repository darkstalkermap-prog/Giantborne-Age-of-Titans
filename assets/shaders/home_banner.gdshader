// HOME2 (docs/systems/HOME2.md): the banners in the giant's hall, in the gods' colours (HomeHall builds them: one
// mesh for every banner, each a strip of quads hanging from its gilt rod). The cloth is the vertex colour (the deep
// blue of the heavens); drawn on it, from its UV (x across 0..1, y down 0..1): a gilt border, a band of white cloud
// scrolls, the gods' gilt sun with its rays, and a swallowtail cut at its foot; a fine weave over all. It stirs a
// little in the high wind, more toward its foot (UV2.x is each banner's own phase), in the vertex shader: no script.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform vec3 gilt : source_color = vec3(0.93, 0.72, 0.32);
uniform vec3 cloud : source_color = vec3(0.92, 0.9, 0.84);
// the banner's height over its width (so the sun is round)
uniform float aspect = 2.6;
uniform float sway_m = 0.7;

varying vec3 tint;
varying vec3 wpos;

// FIX2: a banner between the camera and the giant fades out of the way (hall_fade.gdshaderinc).
#include "res://assets/shaders/hall_fade.gdshaderinc"

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	float phase = UV2.x;
	float down = UV.y;
	float w = sin(TIME * 0.8 + phase + down * 2.2) * 0.7 + sin(TIME * 1.7 + phase * 1.3 + down * 4.0) * 0.3;
	VERTEX += NORMAL * w * sway_m * down * down;
	tint = COLOR.rgb;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (hall_fade_discard(wpos, INV_VIEW_MATRIX[3].xyz, FRAGCOORD.xy)) {
		discard;
	}
	vec2 uv = UV;
	// the swallowtail: a V cut up into the foot
	float notch = 1.0 - 0.1 * (1.0 - abs(uv.x * 2.0 - 1.0));
	if (uv.y > notch) {
		discard;
	}
	vec3 c = tint;
	// a slow sheen down the cloth's folds
	c *= 0.86 + 0.14 * sin(uv.x * 31.0 + sin(uv.y * 7.0) * 2.0);
	// the weave
	float weave = hash(floor(uv * vec2(160.0, 160.0 * aspect)));
	c *= 0.94 + 0.08 * weave;
	float g = 0.0;
	// the border: down both sides, along the top, and following the swallowtail
	float side = min(uv.x, 1.0 - uv.x);
	g = max(g, step(side, 0.055) * step(0.022, side));
	g = max(g, step(uv.y, 0.035) * step(0.012, uv.y));
	g = max(g, step(notch - uv.y, 0.03) * step(0.008, notch - uv.y));
	// the gods' sun: a gilt disc, a ring round it and twelve rays
	vec2 p = vec2(uv.x - 0.5, (uv.y - 0.3) * aspect);
	float r = length(p);
	float a = atan(p.y, p.x);
	g = max(g, step(r, 0.15));
	g = max(g, step(abs(r - 0.205), 0.016));
	float ray = step(0.6, cos(a * 12.0)) * step(0.24, r) * step(r, 0.34);
	g = max(g, ray);
	// a band of cloud scrolls under it
	float band = uv.y - 0.6;
	float scroll = step(abs(band - 0.025 * sin(uv.x * 37.7)), 0.018);
	c = mix(c, cloud, scroll);
	g = max(g, step(abs(uv.y - 0.66), 0.006) * step(0.08, side));
	g = max(g, step(abs(uv.y - 0.54), 0.006) * step(0.08, side));
	c = mix(c, gilt * (0.85 + 0.2 * weave), g);
	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.45, g);
	METALLIC = 0.0;
}
