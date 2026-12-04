// J1 (docs/systems/J1.md): the soft gold mark round the thing a chapter's errand wants now (the bean patch, the
// millpond's edge, a fence panel, the goose, the nest, the coal pan, a fire, the stalk's foot, the castle's carving
// and table) - QuestMarks' gold, quieter: a ring laid on the ground (COLOR.a 1: UV.x across it, 0 inside .. 1
// outside) and a low curtain of light rising from it (COLOR.a 0: UV.y 0 at the ground .. 1 at its top), breathing
// slowly, a ripple running outward now and then. Added on, never written to depth.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.32, 1.0);
uniform float strength = 0.75;
uniform float phase = 0.0;

void fragment() {
	float breathe = 0.78 + 0.22 * sin(TIME * 2.1 + phase);
	float a;
	if (COLOR.a > 0.5) {
		float u = UV.x;
		// the ring itself, soft at both edges, and a ripple running out from inside it every few seconds
		float ring = smoothstep(0.0, 0.45, u) * smoothstep(1.0, 0.55, u);
		float ripple_at = fract(TIME * 0.35 + phase * 0.1);
		float ripple = (1.0 - smoothstep(0.0, 0.12, abs(u - ripple_at))) * (1.0 - ripple_at) * 0.6;
		a = (ring + ripple) * breathe;
	} else {
		float v = UV.y;
		a = (1.0 - smoothstep(0.0, 1.0, v)) * smoothstep(0.0, 0.08, v) * 0.32 * breathe;
		float facing = abs(dot(NORMAL, VIEW));
		a *= smoothstep(0.0, 0.35, facing);
	}
	ALBEDO = tint.rgb * strength * a;
}
