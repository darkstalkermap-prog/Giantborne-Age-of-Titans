shader_type spatial;
render_mode cull_disabled;
// The Hollow Titan's own mantle (HollowModel._wear_harness): the generated suit's cloak, cut to the sheet's tatters, in
// its painted picture. It hangs and swings as mantle_sway.gdshader's cloak does - the same uniforms, so MantleSway
// drives it unchanged: the cloth bends into `swing` from `top_y` down to `hem_y` (the mesh's own space: the model's
// rest pose), more the lower it hangs, with a slow ripple of the air along the hem. Its inner face is the same cloth
// in shadow.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float paint_gain = 0.55;
uniform float paint_gamma = 1.2;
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
	vec3 paint = pow(texture(albedo_tex, UV).rgb, vec3(paint_gamma)) * paint_gain;
	ALBEDO = FRONT_FACING ? paint : paint * 0.45;
	ROUGHNESS = roughness_value;
	METALLIC = 0.0;
}
