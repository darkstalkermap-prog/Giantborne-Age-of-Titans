// WORLD1: the grass, flowers and ferns GrassField scatters round the camera (scripts/world/nature/grass_field.gd):
// alpha cut cards from the foliage atlas, lit as the ground under them is (their normals lean up), darker at the
// root, swaying in the wind (COLOR.a: 0 at the root, 1 at the tip), and shrinking into the ground toward the field's
// edge (`fade_m`: from x to y metres from the camera), so no clump pops in or out as the camera moves.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

#include "res://assets/shaders/nature_common.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 fade_m = vec2(30.0, 45.0);
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.4;
uniform float wind_strength = 0.18;
uniform float variation = 0.22;
uniform float atlas_px = 2048.0;

varying float inst_k;
varying vec3 inst_tint;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float d = distance(origin.xz, CAMERA_POSITION_WORLD.xz);
	float shrink = 1.0 - smoothstep(fade_m.x, fade_m.y, d);
	// sink the clump toward its root as it fades
	VERTEX = mix(origin, VERTEX, shrink);
	float h = n_hash(origin.xz * 0.913 + 1.3);
	float h2 = n_hash(origin.xz * 0.377 + 8.1);
	inst_tint = vec3(1.0) + variation * vec3((h - 0.5) * 0.7, (h2 - 0.5) * 0.3, (h - 0.5) * -0.6);
	inst_tint *= 0.9 + 0.2 * n_noise(origin.xz * 0.06);
	vec2 w = n_wind(VERTEX, TIME, wind_strength) * COLOR.a;
	VERTEX.xz += w;
	inst_k = shrink;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
}

void fragment() {
	if (inst_k <= 0.001) {
		discard;
	}
	vec4 c = texture(atlas, UV);
	vec2 dx = dFdx(UV * atlas_px);
	vec2 dy = dFdy(UV * atlas_px);
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	if (c.a * (1.0 + mip * 0.2) < alpha_cut) {
		discard;
	}
	ALBEDO = c.rgb * tint.rgb * inst_tint * mix(0.7, 1.0, COLOR.r);
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	BACKLIGHT = ALBEDO * 0.25;
}
