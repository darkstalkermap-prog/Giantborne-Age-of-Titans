// A piece of the giant's gear made outside the kit (the gear pilot: assets/wardrobe/, GiantLook.wear_parts): the body
// of giant_piece.gdshader (drawn on both sides) and giant_piece_one_sided.gdshader, which set the render mode.
//   * albedo_tex is the piece's own painted picture: no dye, no detail map, no normal map.
//   * the build sliders do not come here: GiantLook.built_piece moves the mesh's vertices once a build (a mesh on a
//     skeleton gets one constant TANGENT under the Compatibility renderer, so the skin's normal cannot ride there).
//   * first person as the cloth's (COLOR.r: the region of the skin under the vertex).
//   * RigPaint's tint and flash as on every giant shader.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 flash = vec3(0.0);

#include "res://assets/shaders/giant_first_person.gdshaderinc"
varying vec3 v_fp_pos;
varying flat float v_fp_on;

void vertex() {
	v_fp_pos = VERTEX;
	v_fp_on = fp_in_head(fp_camera_mesh(MODEL_MATRIX, CAMERA_POSITION_WORLD)) * fp_region_shown(clamp(int(COLOR.r * 16.0), 0, 15));
}

void fragment() {
	if (fp_shoulders_hidden(v_fp_pos, v_fp_on, FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = texture(albedo_tex, UV).rgb * mix(vec3(1.0), tint.rgb, clamp(tint.a, 0.0, 1.0));
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	EMISSION = flash;
}
