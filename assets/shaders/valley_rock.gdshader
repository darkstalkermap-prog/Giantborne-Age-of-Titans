// Look 6: the Valley's cliffs (the builder's boxes) as rock instead of flat card: the face's tone broken into
// strata along the height and weathered streaks down it, darker near its foot (the ground's contact), and the flat
// tops grown over in the grass's colour. World space, value noise, no texture; the detail fades with
// distance so far faces stay calm.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 albedo : source_color = vec3(0.46, 0.43, 0.38);
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
// The flat tops' cover (the Valley grass) and the height of the foot's darkening (m above y = 0).
uniform vec3 top_color : source_color = vec3(0.33, 0.40, 0.24);
uniform float foot_m = 4.0;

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

void fragment() {
	// World space from the view (no vertex(): the shadow pass keeps the plain depth material).
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(60.0, 220.0, dist);
	// the face's own horizontal axis
	float u = abs(n.x) > abs(n.z) ? world_pos.z : world_pos.x;
	float y = world_pos.y;
	float warp = vnoise(vec2(u * 0.03, 3.1)) * 2.5;
	float strata = vnoise(vec2(u * 0.025, (y + warp) * 0.42));
	float streak = vnoise(vec2(u * 0.16, y * 0.02 + 5.0));
	float broad = vnoise(vec2(u, y) * 0.012 + 9.0);
	vec3 col = albedo;
	col *= 0.88 + 0.24 * broad;
	col *= mix(1.0, 0.84 + 0.3 * strata, near);
	col *= mix(1.0, 0.88 + 0.15 * smoothstep(0.25, 0.75, streak), near * (1.0 - smoothstep(0.5, 0.8, n.y)));
	// the foot: darker where it meets the ground
	col *= mix(0.72, 1.0, smoothstep(0.0, foot_m, y));
	// the tops: grown over
	float top = smoothstep(0.75, 0.95, n.y);
	vec3 cover = top_color * (0.9 + 0.2 * vnoise(world_pos.xz * 0.08));
	col = mix(col, cover, top * 0.85);
	ALBEDO = col;
	ROUGHNESS = roughness;
}
