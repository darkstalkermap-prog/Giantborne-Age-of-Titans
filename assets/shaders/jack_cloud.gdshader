// J1 (docs/systems/J1.md): the beanstalk story's clouds (JackClouds builds them: one merged mesh of lumpy puffs a
// bank). Lit as weather is, not as a solid: the sun (sun_dir, sun_color: the level's own sun, JackClouds.
// light_from_sun) wraps round each puff, so its sunward side and the bank's top are a bright cream-white, the faces
// turned away a soft grey-blue, the flat underside and the bank's base (COLOR.r, a puff's place in the bank) a cool
// blue-grey with the ground's warm bounce in it; a silver rim where the sun is behind a puff's edge; edges thinning
// out with the view angle and a slow drifting noise (the bank's outline is never a sphere's). Drawn in the alpha
// pass with its opaque middle written to depth first (depth_prepass_alpha), so the puffs of one bank hide each other
// as solid shapes and only the soft rims blend. `dark` greys it to the storm's slate cloud, `flash` lights it from
// inside (lightning). COLOR.g a puff's opacity (mist under 1), COLOR.b a random per puff.
shader_type spatial;
render_mode blend_mix, depth_prepass_alpha, cull_back, unshaded;

uniform vec3 sun_dir = vec3(-0.38, 0.74, 0.55);
uniform vec4 sun_color : source_color = vec4(1.0, 0.94, 0.84, 1.0);
uniform vec3 top_col : source_color = vec3(1.0, 0.98, 0.94);
uniform vec3 shade_col : source_color = vec3(0.74, 0.79, 0.88);
uniform vec3 base_col : source_color = vec3(0.56, 0.61, 0.71);
uniform vec3 bounce_col : source_color = vec3(0.72, 0.66, 0.56);
uniform float brightness = 1.18;
uniform float dark : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 4.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float drift = 1.0;

varying vec3 world_pos;
varying vec3 world_n;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// a slow boil: the puffs swell and settle a little
	float b = sin(TIME * 0.11 + COLOR.b * 40.0 + VERTEX.y * 0.05) * 0.012 * drift;
	VERTEX += NORMAL * length(VERTEX) * b;
}

void fragment() {
	vec3 sun = normalize(sun_dir);
	vec3 t = vec3(TIME * 0.5, 0.0, TIME * 0.2) * drift;
	float n = 0.55 * noise3(world_pos * 0.03 + t * 0.02) + 0.3 * noise3(world_pos * 0.08 - t * 0.03) + 0.15 * noise3(world_pos * 0.2);
	// the cauliflower's small swellings bend the normal
	vec3 nw = normalize(world_n + (vec3(noise3(world_pos * 0.07 + 3.1), noise3(world_pos * 0.07 + 7.7), noise3(world_pos * 0.07 + 1.3)) - 0.5) * 0.7);
	float lit = clamp(dot(nw, sun) * 0.55 + 0.45, 0.0, 1.0);
	float up = clamp(nw.y * 0.5 + 0.5, 0.0, 1.0);
	float place = COLOR.r;
	// sunward and on top: cream-white; turned away: a soft grey-blue; underneath: blue-grey with a warm bounce
	vec3 c = mix(shade_col, top_col * sun_color.rgb, smoothstep(0.15, 0.85, lit * 0.75 + place * 0.25 + up * 0.15));
	float under = smoothstep(0.45, 0.05, up) * (1.0 - place * 0.6);
	c = mix(c, mix(base_col, bounce_col, 0.25 * smoothstep(0.3, 0.0, up)), under * 0.85);
	c *= 0.9 + 0.16 * n;
	// the silver rim where the sun is behind an edge
	vec3 view_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 3.0) * clamp(dot(-view_w, sun), 0.0, 1.0);
	c += sun_color.rgb * rim * 0.35;
	// the storm's slate cloud
	c = mix(c, vec3(0.3, 0.32, 0.36) * mix(0.75, 1.1, n) * mix(0.8, 1.0, up), dark);
	ALBEDO = c * brightness;
	ALBEDO += vec3(0.8, 0.85, 1.0) * flash * n;
	float edge = smoothstep(0.02, 0.5, facing + (n - 0.5) * 0.55);
	ALPHA = clamp(opacity * COLOR.g * edge, 0.0, 1.0);
}
