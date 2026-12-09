// WORLD1: a tree's trunk and limbs (tools/builders/nature.gd): the pine bark scan (assets/world/nature/bark_*.png, CC0)
// with its normal map, darker at the foot and where the crown shades it (the mesh's vertex colour), each tree a
// little different in tone, the upper trunk swaying with the crown (COLOR.a), and the scenery fade.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

#include "res://assets/shaders/nature_common.gdshaderinc"

uniform sampler2D bark_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
// off for a felled tree (FallingTrees draws the one he pushes over whole)
uniform bool scenery_fade_on = true;
uniform float normal_depth = 1.0;
uniform float wind_strength = 0.35;

varying vec3 world_pos;
varying float inst_tone;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float h = n_hash(origin.xz * 0.731 + 3.1);
	inst_tone = 0.85 + 0.3 * n_hash(origin.xz * 2.11 + 1.7);
	if (wind_strength > 0.0) {
		vec2 w = n_wind(VERTEX, TIME + h * 6.0, wind_strength) * COLOR.a;
		VERTEX.xz += w;
	}
	world_pos = VERTEX;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	if (scenery_fade_on && n_faded(world_pos, eye, FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = texture(bark_albedo, UV).rgb * tint.rgb * COLOR.rgb * inst_tone;
	NORMAL_MAP = texture(bark_normal, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
}
