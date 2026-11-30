shader_type spatial;
render_mode cull_disabled;
// H2 (decision H2-4): a rigid cloak made to hang like cloth - the Hollow Titan's mantle. MantleSway swings its hem by
// `swing` (the mesh's own units, its own space) from a damped pendulum driven by how he moves; the cloth bends into it
// from the top (`top_y`) down to the hem (`hem_y`), more the lower it hangs, with a slow ripple of the air along the
// hem. Lit as the plain cloth was (its colour, rough).

uniform vec3 albedo : source_color = vec3(0.2, 0.075, 0.06);
uniform float roughness_value = 0.97;
uniform vec3 swing = vec3(0.0);
uniform float top_y = 29.6;
uniform float hem_y = 11.5;
uniform float ripple = 0.12;
uniform float ripple_time = 0.0;

void vertex() {
	float g = clamp((top_y - VERTEX.y) / max(top_y - hem_y, 0.001), 0.0, 1.0);
	float bend = g * g * (1.5 - 0.5 * g);
	vec3 off = swing * bend;
	// the air along the hem: a slow wave across, mostly outward from his back
	float w = sin(ripple_time * 1.3 + VERTEX.x * 0.55) * 0.6 + sin(ripple_time * 0.7 - VERTEX.x * 0.31 + 1.7) * 0.4;
	off += normalize(vec3(VERTEX.x, 0.0, VERTEX.z) + vec3(0.0, 0.0, -0.001)) * w * ripple * bend;
	VERTEX += off;
}

void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = roughness_value;
}
