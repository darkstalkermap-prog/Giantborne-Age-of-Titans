// The titans' look pilot: the Cinder Titan's own body (CinderModel._wear_body; assets/creatures/cinder.glb, a generated
// body fitted on the Stormcaller's skeleton by tools/titans/fit_body.py). Its texture is the body's own painted
// crust - charred basalt with the fire in its cracks - and the fire is read from the paint: where the texture is the
// orange of the furnace (red well over blue) the crust is open, and that is what glows. `heat` 1 hot .. 0 quenched as
// cinder_skin.gdshader's: the fire sinks to a dull red and the crust greys with the steam. A grain of noise in UV
// keeps the crust from blurring when the giant stands at his ankle. RigPaint's `tint` and `flash` as on every actor
// shader.
shader_type spatial;

#include "res://assets/shaders/cinder_common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float heat : hint_range(0.0, 1.0) = 1.0;
uniform float glow_energy : hint_range(0.0, 10.0) = 1.5;
uniform float fire_from : hint_range(0.0, 1.0) = 0.10;
uniform float fire_to : hint_range(0.0, 1.0) = 0.34;
uniform float grain_cells = 110.0;
uniform vec3 ash_color : source_color = vec3(0.36, 0.345, 0.33);
uniform vec3 ember_color : source_color = vec3(0.16, 0.05, 0.025);
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 flash = vec3(0.0);

void fragment() {
	vec3 at = texture(albedo_tex, UV).rgb;
	float lum = dot(at, vec3(0.299, 0.587, 0.114));
	// the fire in the paint: its orange, and bright enough to be the furnace and not a brown stone
	float fire = smoothstep(fire_from, fire_to, at.r - at.b) * smoothstep(0.16, 0.5, at.r);
	// the crust: the paint with its lit cracks put out (the glow is EMISSION's), a grain for the near view, ash dusting it
	vec3 a = mix(at, ember_color, fire * 0.85);
	a *= 0.8 + 0.4 * cn_fbm(UV * grain_cells);
	float ash = smoothstep(0.5, 0.82, cn_fbm(UV * 34.0 + 2.0));
	a = mix(a, ash_color * (0.55 + 0.5 * lum), ash * 0.16 * (1.0 - fire));
	// quenched: the crust greys with steam and the fire sinks
	a = mix(a, ash_color * 0.85 * (0.7 + 0.3 * lum), (1.0 - heat) * 0.4 * (1.0 - fire * 0.5));
	float flick = 0.82 + 0.18 * sin(TIME * 1.7 + UV.x * 40.0) * sin(TIME * 0.9 + UV.y * 31.0);
	float t = mix(0.08, 0.55, heat) * (0.8 + 0.2 * flick);
	// broken by a coarse noise so a wide painted patch reads as veined fire and not as one flat lamp
	float vein = 0.4 + 1.1 * cn_fbm(UV * 58.0 + 7.0);
	vec3 emit = cn_fire(t + 0.2 * fire) * fire * vein * glow_energy * mix(0.12, 1.0, heat);
	ALBEDO = a * mix(vec3(1.0), tint.rgb, clamp(tint.a, 0.0, 1.0));
	ROUGHNESS = mix(0.93, 0.78, fire);
	METALLIC = 0.0;
	SPECULAR = 0.25;
	EMISSION = flash + emit;
}
