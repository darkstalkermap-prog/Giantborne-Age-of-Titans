// J1 (docs/systems/J1.md): a shaft of sunlight falling through a gap in the cloud castle's walls (CloudCastle: two
// crossed quads along the shaft). Added on, never written to depth: soft at its sides (UV.x), brightest just inside
// the gap and fading as it falls (UV.y), with motes drifting slowly in it; fades out when seen edge-on or from close
// by, so it never shows a flat card.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.6, 1.0);
uniform float strength = 0.16;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.7);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float side = smoothstep(0.0, 0.7, across);
	// QuadMesh UV.y runs 0 at its top (the gap) to 1 at its foot
	float along = smoothstep(0.0, 0.12, UV.y) * mix(1.0, 0.35, UV.y);
	float motes = 0.75 + 0.25 * noise(vec2(UV.x * 6.0, UV.y * 18.0 - TIME * 0.15));
	float facing = abs(dot(NORMAL, VIEW));
	float near = smoothstep(4.0, 22.0, -VERTEX.z);
	ALBEDO = tint.rgb * strength * side * along * motes * smoothstep(0.1, 0.5, facing) * near;
}
