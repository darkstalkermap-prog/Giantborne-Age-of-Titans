shader_type spatial;
// F2: the light before the Worldbreaker's bare heart (WorldbreakerModel): a billboard of soft cold light, added to what
// is behind it, brightest at its middle; `glow` its strength (his wrath raises it, his fall puts it out).

render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.55, 0.72, 1.0);
uniform float glow : hint_range(0.0, 2.0) = 0.6;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float a = pow(clamp(1.0 - r, 0.0, 1.0), 2.2);
	float pulse = 0.85 + 0.15 * sin(TIME * 1.8);
	ALBEDO = tint * a * glow * pulse * 0.9;
}
