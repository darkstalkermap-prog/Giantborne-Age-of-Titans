// The giant's plate armour (look step 1): the forged plates of tools/giant/kit/giant_plates.py, one part a piece
// (helm, cuirass, tassets, pauldrons, vambraces, legs) shared by every armour set, each set drawn in its finish and
// colour (GiantLook.PLATE_FINISH: the index entry's "plate" and "color").
//   * plates_tex is the plates' one baked atlas: RG the tangent-space normal's X and Y (OpenGL, Y up; Z rebuilt) -
//     the rolled edges, the rivets, the dents and the hammer's facets - and B the baked occlusion (the overlaps of
//     the lames, the plate's own hollows).
//   * look step 2: detail_tex is the finish's scanned material (assets/scans/, tools/scans/build_scans.py): RG the
//     scan's normal X and Y, B its second channel (metal, leather, stone: the scan's roughness; bark: its moss;
//     ice: its height, the veins low), A its albedo detail (0.75 = the colour itself), tiled detail_scale times over
//     the atlas's UVs and sampled again at a quarter of that for the wear's large patches.
//   * finish: 0 metal (its colour: iron, steel, blackened, bronze, gilt or verdigris; where the scan is rough and in
//     the baked hollows it corrodes toward corrode_color by `corrode`, the worn edges bright and smooth), 1 boiled
//     leather, 2 cut stone, 3 bark (moss in the scan's mossy places), 4 ice (clear and glossy, its veins cracks of
//     deeper blue and white rime). COLOR.a 1 is the trim (the brow band): trim_color metal.
//   * the build sliders push a vertex along the skin's normal under it (UV2: octahedral, 0.5 + 0.5 e; the glTF's V
//     flip undone), by the skin's build weights there (COLOR.g brawn, COLOR.b girth) times build_max_m, as the skin
//     moves (the plate's own normals point both ways through it); `lift_m` more (look step 2: tassets worn over a
//     skirt stand off it). GiantLook keeps build and lift_m at 0 and moves the plate's mesh on the CPU instead
//     (GiantLook.built_gear, 2026-12-07): on a skinned mesh VERTEX arrives here already posed, and a rest-pose normal
//     added to it pushed a plate off its limb as the limb turned.
//   * RigPaint's tint and flash as on every giant shader; first person as the cloth's (COLOR.r the region).
shader_type spatial;
render_mode cull_back;

uniform sampler2D plates_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D detail_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 base_color : source_color = vec3(0.53, 0.54, 0.57);
uniform vec3 trim_color : source_color = vec3(0.71, 0.55, 0.20);
uniform int finish = 0;
uniform float relief : hint_range(0.0, 2.0) = 1.0;
uniform float detail_scale = 9.0;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.3;
uniform vec2 build = vec2(0.0);
uniform float build_max_m = 0.0;
uniform float lift_m = 0.0;
uniform float corrode : hint_range(0.0, 1.0) = 0.4;
uniform vec3 corrode_color : source_color = vec3(0.30, 0.17, 0.09);
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 flash = vec3(0.0);

#include "res://assets/shaders/giant_first_person.gdshaderinc"
varying vec3 v_fp_pos;
varying flat float v_fp_on;
varying float v_trim;

vec3 octa_decode(vec2 e) {
	vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
	if (n.z < 0.0) {
		n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
	}
	return normalize(n);
}

void vertex() {
	v_fp_pos = VERTEX;
	vec3 skin_n = octa_decode(vec2(UV2.x, 1.0 - UV2.y) * 2.0 - 1.0);
	VERTEX += skin_n * (dot(COLOR.gb * 2.0 - 1.0, build) * build_max_m + lift_m);
	v_trim = COLOR.a;
	v_fp_on = fp_in_head(fp_camera_mesh(MODEL_MATRIX, CAMERA_POSITION_WORLD)) * fp_region_shown(clamp(int(COLOR.r * 16.0), 0, 15));
}

void fragment() {
	if (fp_shoulders_hidden(v_fp_pos, v_fp_on, FRAGCOORD.xy)) {
		discard;
	}
	vec3 r = texture(plates_tex, UV).rgb;
	vec2 rn = (r.rg * 2.0 - 1.0) * relief;
	float occ = r.b;
	vec4 t = texture(detail_tex, UV * detail_scale);
	vec4 big = texture(detail_tex, UV * detail_scale * 0.27 + vec2(0.37, 0.61));
	vec2 dn = (t.rg * 2.0 - 1.0) * detail_strength;
	float d = t.a / 0.75;   // 1 = the colour itself
	float bd = big.a / 0.75;
	float edge = smoothstep(0.25, 0.6, length(r.rg * 2.0 - 1.0));   // the rolled beads' and the rivets' slopes
	float grime = 1.0 - smoothstep(0.5, 0.95, occ);                   // the hollows and the overlaps
	vec3 col = base_color;
	float trim = step(0.5, v_trim);
	float metal = 0.0;
	float rough = 0.5;
	float spec = 0.5;
	vec3 sheen = vec3(0.0);
	vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float u = dot(reflect(-VIEW, NORMAL), up_v);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	if (finish == 0 || trim > 0.5) {
		// forged metal: the scan's worn steel tinted by the set's metal - bright and smooth where it is clean and on
		// the rubbed edges, corroded (rough, dark, the set's patina) where the scan is rough, in the large patches and
		// in the hollows the grime fills
		vec3 m = mix(base_color, trim_color, trim);
		float rust = smoothstep(0.55, 0.9, mix(t.b, big.b, 0.45) + grime * 0.35 - edge * 0.5) * corrode;
		vec3 bare = m * mix(0.8, 1.25, smoothstep(0.6, 1.3, d)) * mix(1.0, 0.78, grime);
		vec3 crust = mix(corrode_color * mix(0.7, 1.2, smoothstep(0.5, 1.2, bd)), m * 0.35, 0.25);
		col = mix(bare, crust, rust) + m * edge * 0.22 * (1.0 - rust);
		metal = mix(0.82, 0.15, rust);
		rough = clamp(mix(0.18 + t.b * 0.3, 0.85, rust) + grime * 0.15 - edge * 0.1, 0.08, 0.95);
		spec = 0.6;
		vec3 env = mix(vec3(0.05, 0.045, 0.04), vec3(0.34, 0.37, 0.42), smoothstep(-0.3, 0.6, u))
			+ vec3(0.3) * exp(-abs(u - 0.08) * 8.0);
		sheen = env * m * (0.35 + 0.65 * fres) * (1.0 - grime) * (1.0 - rust) * 0.7;
		dn *= mix(1.0, 2.2, rust);
	} else if (finish == 1) {
		// boiled leather: the scan's grain, warm and waxed, darker in the hollows and lighter where the edges are rubbed
		vec3 warm = base_color * vec3(1.15, 1.0, 0.82);
		col = mix(base_color, warm, 0.5) * mix(1.0, d, 0.8) * mix(0.85, 1.12, smoothstep(0.7, 1.25, bd))
			* mix(1.0, 0.55, grime) + warm * edge * 0.3;
		rough = clamp(t.b * 0.7 + 0.12 + grime * 0.15 - edge * 0.12, 0.25, 0.95);
		spec = 0.45;
	} else if (finish == 2) {
		// cut stone: the scanned rock mottled at two scales, matte; the arrises chipped lighter, lichen-dark hollows
		col = base_color * mix(0.72, 1.15, smoothstep(0.6, 1.35, bd)) * mix(1.0, d, 0.85) * mix(1.0, 0.6, grime)
			+ base_color * edge * 0.22;
		col = mix(col * vec3(0.8, 0.83, 0.74), col, smoothstep(0.75, 1.15, bd));
		rough = clamp(0.7 + t.b * 0.3, 0.0, 1.0);
		spec = 0.25;
		dn *= 1.4;
	} else if (finish == 3) {
		// bark: the scanned bark's deep furrows, paler ridges, moss in its mossy places and the plates' hollows
		float moss = clamp(t.b * 0.8 + grime * 0.5 - edge * 0.4, 0.0, 1.0);
		col = base_color * mix(0.55, 1.3, smoothstep(0.35, 1.25, d)) * mix(1.0, 0.5, grime) + base_color * edge * 0.25;
		col = mix(col, vec3(0.16, 0.2, 0.07) * mix(0.7, 1.3, d), moss * 0.75);
		dn *= 1.8;
		rough = 0.9;
		spec = 0.2;
	} else {
		// ice: clear and glossy - a cold body colour seen into (darker where the plate is thick: the hollows), the
		// scan's veins cracks of deep blue with a white fracture face, rime on the edges and the high places
		vec3 deep = base_color * vec3(0.42, 0.62, 0.92);
		float crack = 1.0 - smoothstep(0.3, 0.6, t.a);   // (the scan's darkest veins)
		float cloud = smoothstep(0.55, 1.2, bd);
		col = mix(deep, base_color * 0.95, 0.35 + cloud * 0.4 - grime * 0.3);
		col = mix(col, deep * 0.45, crack * 0.6) + vec3(0.9, 0.95, 1.0) * (edge * 0.35 + crack * 0.12);
		rough = clamp(0.06 + edge * 0.45 + crack * 0.25 + (1.0 - d) * 0.1, 0.04, 0.8);
		spec = 0.8;
		sheen = mix(vec3(0.06, 0.09, 0.14), vec3(0.5, 0.62, 0.75), smoothstep(-0.3, 0.6, u)) * fres * 0.7
			+ deep * 0.1 * (1.0 - grime);
	}
	ALBEDO = col * mix(vec3(1.0), tint.rgb, clamp(tint.a, 0.0, 1.0));
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = occ;
	AO_LIGHT_AFFECT = 0.35;
	vec2 n2 = rn + dn;
	NORMAL_MAP = vec3(n2 * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	EMISSION = flash + sheen;
}
