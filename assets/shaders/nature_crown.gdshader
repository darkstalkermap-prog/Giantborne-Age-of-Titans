// WORLD1: a far tree's crown (NatureMeshes.fir_hull / broadleaf_hull: an opaque hull in place of the near tree's
// cards - nothing alpha-tested, so a distant forest costs little): the foliage's colour (`albedo`, the atlas's average
// needles or leaves) mottled in world space as clumps of branches would be, darker inside and below (the mesh's
// vertex colour), each tree a little different in colour (the same hash of its position as nature_foliage), light
// through it from behind, and the scenery fade.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

#include "res://assets/shaders/nature_common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.2, 0.3, 0.16, 1.0);
uniform float variation = 0.18;
uniform float translucency : hint_range(0.0, 1.0) = 0.3;
uniform bool scenery_fade_on = true;

varying vec3 world_pos;
varying vec3 inst_tint;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float h = n_hash(origin.xz * 0.731 + 3.1);
	float h2 = n_hash(origin.xz * 1.37 + 9.7);
	inst_tint = vec3(1.0) + variation * vec3((h - 0.5) * 0.6 + (h2 - 0.5) * 0.4, (h - 0.5) * 0.35, (h2 - 0.5) * -0.5);
	inst_tint *= 1.0 + (h2 - 0.5) * variation;
	world_pos = VERTEX;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	if (scenery_fade_on && n_faded(world_pos, eye, FRAGCOORD.xy)) {
		discard;
	}
	float clump = n_noise(world_pos.xz * 0.9 + world_pos.y * 0.7);
	float fine = n_noise(world_pos.xy * 3.1 + world_pos.zy * 2.3);
	vec3 c = albedo.rgb * inst_tint * COLOR.rgb;
	c *= 0.72 + 0.4 * clump + 0.16 * (fine - 0.5);
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	BACKLIGHT = c * translucency;
}
