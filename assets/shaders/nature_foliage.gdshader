// WORLD1: a tree's needles and leaves, a fern's fronds, a bush's twigs (tools/builders/nature.gd builds the cards): alpha
// cut cards from the foliage atlas (assets/world/nature/foliage.png, CC0 scans), drawn from both sides with the
// canopy's rounded normals the mesh carries (so a crown shades as one soft mass, lit side and shade side, not as a
// heap of flat cards), light through the leaves from behind, a darker inside (the mesh's vertex colour: its ambient
// occlusion), each tree a little different in colour (a hash of its position), swaying in the wind (COLOR.a: how free
// the vertex is) and fading out of the giant's way (the scenery fade).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx, world_vertex_coords;

#include "res://assets/shaders/nature_common.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
// off for a felled tree (FallingTrees draws the one he pushes over whole)
uniform bool scenery_fade_on = true;
// How far the colour wanders from tree to tree (hue toward yellow or blue, and brightness).
uniform float variation = 0.18;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.42;
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform float translucency : hint_range(0.0, 1.0) = 0.35;
// Metres the free tips move at a full gust (0: still).
uniform float wind_strength = 0.35;
// The atlas's size in texels (the alpha's mip compensation).
uniform float atlas_px = 2048.0;

varying vec3 world_pos;
varying vec3 inst_tint;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float h = n_hash(origin.xz * 0.731 + 3.1);
	float h2 = n_hash(origin.xz * 1.37 + 9.7);
	inst_tint = vec3(1.0) + variation * vec3((h - 0.5) * 0.6 + (h2 - 0.5) * 0.4, (h - 0.5) * 0.35, (h2 - 0.5) * -0.5);
	inst_tint *= 1.0 + (h2 - 0.5) * variation;
	if (wind_strength > 0.0) {
		vec2 w = n_wind(VERTEX, TIME + h * 6.0, wind_strength) * COLOR.a;
		VERTEX.xz += w;
		VERTEX.y -= dot(w, w) * 0.15 * COLOR.a;
	}
	world_pos = VERTEX;
}

void fragment() {
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	if (scenery_fade_on && n_faded(world_pos, eye, FRAGCOORD.xy)) {
		discard;
	}
	vec4 c = texture(atlas, UV);
	// keep the cards' coverage in the smaller mips (alpha testing thins a crown out at a distance otherwise)
	vec2 dx = dFdx(UV * atlas_px);
	vec2 dy = dFdy(UV * atlas_px);
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	float a = c.a * (1.0 + mip * 0.22);
	if (a < alpha_cut) {
		discard;
	}
	ALBEDO = c.rgb * tint.rgb * inst_tint * COLOR.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.35;
	BACKLIGHT = ALBEDO * translucency;
}
