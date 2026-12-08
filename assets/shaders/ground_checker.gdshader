// World-space checker for the sandbox floor: 4 m cells make distance and scale readable.
// Look 6: the ground is not one flat colour - broad patches (tens of metres) a little lighter and drier or darker
// and greener, and a finer mottle, so a wide field reads as ground with depth; the cell lines fade out with distance
// (they shimmered there). Two octaves of value noise, no texture.
shader_type spatial;

uniform vec3 color_a : source_color = vec3(0.40, 0.45, 0.36);
uniform vec3 color_b : source_color = vec3(0.35, 0.40, 0.32);
uniform vec3 line_color : source_color = vec3(0.28, 0.32, 0.26);
uniform float cell_size = 4.0;
uniform float line_width = 0.05;
// How strongly the broad patches and the mottle vary the ground (0: the flat checker).
uniform float variation : hint_range(0.0, 1.0) = 1.0;

varying vec3 world_pos;

float hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), u.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 cell = floor(world_pos.xz / cell_size);
	float checker = mod(cell.x + cell.y, 2.0);
	vec2 f = fract(world_pos.xz / cell_size);
	float edge = step(f.x, line_width / cell_size) + step(f.y, line_width / cell_size);
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	edge *= 1.0 - smoothstep(40.0, 110.0, dist);
	vec3 base = mix(color_a, color_b, checker);
	ALBEDO = mix(base, line_color, clamp(edge, 0.0, 1.0));
	if (variation > 0.0) {
		float big = vnoise(world_pos.xz * 0.021);
		float mottle = vnoise(world_pos.xz * 0.16 + 7.3);
		float v = big * 0.7 + mottle * 0.3;
		// darker and a touch greener in the low patches, lighter and drier (warmer, less blue) in the high ones
		vec3 tint = mix(vec3(0.85, 0.89, 0.88), vec3(1.1, 1.07, 0.99), v);
		ALBEDO *= mix(vec3(1.0), tint, variation);
	}
	ROUGHNESS = 0.95;
}
