// E2: fire (CinderFx: his burning ground, the brand's head, a fallen ember): an upright flame drawn on a camera-facing
// quad, added light (never a dark quad), its shape and its tongues from scrolling noise. A MultiMesh of them is one
// draw call for every flame of the fight. INSTANCE_CUSTOM: r the flame's seed, g its strength (0 out .. 1), b how fast
// its tongues rise, a spare. The quad is 1 x 1 m, its foot at y = 0; the instance's basis scales it.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://assets/shaders/cinder_common.gdshaderinc"

uniform float energy : hint_range(0.0, 8.0) = 1.3;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	// upright billboard: the quad's x along the camera's right, y the instance's own up
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz * vec3(1.0, 0.0, 1.0) + vec3(1e-4, 0.0, 0.0));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 world = MODEL_MATRIX[3].xyz + right * VERTEX.x * sx + vec3(0.0, 1.0, 0.0) * VERTEX.y * sy;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float seed = v_custom.r * 91.7;
	float strength = v_custom.g;
	float rise = 1.2 + v_custom.b * 1.6;
	vec2 uv = vec2(UV.x - 0.5, 1.0 - UV.y);
	// E5: a fire, not a candle - three tongues side by side (each its own height, lean and flicker) over a broad bed of
	// low flame, a dim glow round it all so the flames of a patch run together; the tongues torn by scrolling noise.
	float n1 = cn_fbm(vec2(uv.x * 2.6 + seed, uv.y * 1.8 - TIME * rise));
	float n2 = cn_noise(vec2(uv.x * 7.0 - seed, uv.y * 4.5 - TIME * rise * 1.7));
	float body = 0.0;
	float tip = 0.0;
	for (int j = 0; j < 3; j++) {
		float fj = float(j);
		float off = (fj - 1.0) * 0.24 + (cn_noise(vec2(seed + fj * 3.1, 0.5)) - 0.5) * 0.12;
		float hj = (j == 1 ? 0.62 : 0.42) + 0.38 * cn_noise(vec2(seed * 1.7 + fj * 5.3, TIME * 0.7 * rise + fj));
		float wob = (cn_noise(vec2(uv.y * 1.6 - TIME * (1.0 + 0.2 * fj), seed + fj * 2.0)) - 0.5) * 0.3 * uv.y;
		float x = abs(uv.x - off + wob);
		float h = uv.y / hj;
		float w = (j == 1 ? 0.2 : 0.15) * (1.0 - smoothstep(0.0, 1.0, h)) * (0.65 + 0.7 * n2) + 0.01;
		float b = (1.0 - smoothstep(w * 0.05, w * 1.15, x)) * (1.0 - smoothstep(0.45, 1.0, h));
		body = max(body, b);
		tip = max(tip, b * smoothstep(0.35, 0.9, h));
	}
	// the bed: a low band of flame along the foot
	float bed = (1.0 - smoothstep(0.0, 0.16 + 0.08 * n1, uv.y)) * (1.0 - smoothstep(0.3, 0.5, abs(uv.x)));
	body = max(body, bed * (0.7 + 0.3 * n2));
	body = clamp(body * (0.8 + 0.5 * n1), 0.0, 1.0) * smoothstep(0.0, 0.05, uv.y);
	// hottest low in the middle, red and thin at the tips
	float temp = clamp(body * (1.05 - uv.y * 0.75) * 0.95 + 0.1 * n2 - tip * 0.25, 0.0, 1.0);
	vec3 c = cn_fire(temp * 0.92) * body * body;
	// the glow round it (dim, wide, warm): what makes neighbouring flames read as one fire
	float halo = (1.0 - smoothstep(0.0, 0.5, length(vec2(uv.x * 1.1, (uv.y - 0.28) * 0.9)))) * 0.16;
	c += vec3(1.0, 0.35, 0.06) * halo;
	ALBEDO = c * strength * energy;
}
