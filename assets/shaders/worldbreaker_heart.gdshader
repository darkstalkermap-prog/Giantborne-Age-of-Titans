shader_type spatial;
// F1: the Worldbreaker's heart (WorldbreakerModel): a knot of pale crystal in his breast that burns cold. `glow`
// (0..1) its light: dim under the breaststone, bright bare, rising with his wrath, gone at his fall.

render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

uniform vec3 core : source_color = vec3(0.86, 0.93, 1.0);
uniform vec3 edge : source_color = vec3(0.32, 0.46, 0.7);
uniform float glow : hint_range(0.0, 2.0) = 0.6;

varying vec3 rp;

void vertex() {
	rp = vec3(UV.x, UV.y, UV2.x);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float pulse = 0.85 + 0.15 * sin(TIME * 1.7 + rp.y * 3.0);
	vec3 c = mix(edge, core, pow(facing, 0.6));
	ALBEDO = c * glow * pulse * 1.4;
}
