// HOME3 (docs/systems/HOME3.md): a slain titan's head on its mount in the giant's hall (HomeHeads), lit like a
// museum piece without a lamp of its own: his own painted picture, a warm key light falling on his face from above
// and in front (in the head's own frame, so every head is lit on its face whichever way it is turned), a rim from
// behind so his silhouette stands out against his banner in the evening's shade, and a faint glow of his element where
// his picture is painted bright in that colour (his eyes, the ice, the embers). With `statue` on he is cast in gilt
// bronze instead, his picture's light and dark kept as the casting's detail. Static: no TIME, nothing per frame.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_tex = false;
uniform bool statue = false;
uniform vec4 bronze : source_color = vec4(0.72, 0.52, 0.24, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float glow = 0.9;
uniform vec4 key_color : source_color = vec4(1.0, 0.82, 0.6, 1.0);
uniform float key = 0.42;
uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float rim = 0.55;

varying vec3 key_dir;

void vertex() {
	// the key light: from above his brow and a little to one side, in front of his face (+Z in the head's frame)
	key_dir = normalize((MODELVIEW_MATRIX * vec4(0.35, 0.75, 0.85, 0.0)).xyz);
}

void fragment() {
	vec3 pic = has_tex ? texture(albedo_tex, UV).rgb : vec3(0.7);
	vec3 base = pic;
	if (statue) {
		float lum = dot(pic, vec3(0.299, 0.587, 0.114));
		base = bronze.rgb * (0.55 + 0.7 * lum);
		METALLIC = 0.85;
		ROUGHNESS = 0.32;
	} else {
		METALLIC = 0.0;
		ROUGHNESS = 0.72;
	}
	ALBEDO = base;
	float lit = max(dot(NORMAL, key_dir), 0.0);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 e = base * key_color.rgb * key * lit + rim_color.rgb * rim * edge * (statue ? 0.8 : 0.5);
	if (!statue) {
		// his element's glow: where the picture is bright and close to it in colour
		vec3 g = normalize(glow_color.rgb + 0.001);
		vec3 c = normalize(pic + 0.001);
		float hue = smoothstep(0.93, 0.99, dot(g, c));
		float bright = smoothstep(0.55, 0.85, max(pic.r, max(pic.g, pic.b)));
		e += glow_color.rgb * glow * hue * bright;
	}
	EMISSION = e;
}
