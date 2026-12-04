// J1 (docs/systems/J1.md): the cloud banks round the beanstalk's castle and the storm's clouds - soft lit puffs
// (flattened spheres) whose edges thin out with the view angle and a slow drifting noise; `dark` greys them for the
// storm, `flash` lights them from inside (lightning).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_disabled;

uniform vec3 tint : source_color = vec3(0.97, 0.97, 1.0);
uniform float dark : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 4.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.92;

varying vec3 world_pos;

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
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 drift = vec3(TIME * 0.6, 0.0, TIME * 0.25);
	float n = 0.6 * noise3(world_pos * 0.035 + drift * 0.02) + 0.4 * noise3(world_pos * 0.09 - drift * 0.03);
	float edge = smoothstep(0.05, 0.55, facing + (n - 0.5) * 0.5);
	ALPHA = opacity * edge;
	vec3 c = tint * mix(0.86, 1.04, n);
	c = mix(c, vec3(0.28, 0.3, 0.34) * mix(0.8, 1.1, n), dark);
	ALBEDO = c;
	EMISSION = vec3(0.8, 0.85, 1.0) * flash * n + c * 0.18 * (1.0 - dark);
}
