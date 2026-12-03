// The giant's plate armour (look step 1): the forged plates of tools/giant/kit/giant_plates.py, one part a piece
// (helm, cuirass, tassets, pauldrons, vambraces, legs) shared by every armour set, each set drawn in its finish and
// colour (GiantLook.PLATE_FINISH: the index entry's "plate" and "color").
//   * plates_tex is the plates' one baked atlas: RG the tangent-space normal's X and Y (OpenGL, Y up; Z rebuilt) -
//     the rolled edges, the rivets, the dents and the hammer's facets - and B the baked occlusion (the overlaps of
//     the lames, the plate's own hollows). detail_tex is the finish's tileable map (a normal in RGB, the albedo
//     detail in A), at detail_scale over the atlas's UVs (its islands share one density).
//   * finish: 0 metal (its colour: iron, steel, blackened, bronze, gilt or verdigris; the edges the wear brightens
//     and the hollows the grime fills read from the baked normal and occlusion), 1 boiled leather, 2 cut stone,
//     3 bark, 4 ice (a pale, glassy, lit-through face). COLOR.a 1 is the trim (the brow band): trim_color metal.
//   * the build sliders push a vertex along the skin's normal under it (UV2: octahedral, 0.5 + 0.5 e; the glTF's V
//     flip undone), by the skin's build weights there (COLOR.g brawn, COLOR.b girth) times build_max_m, as the skin
//     moves (the plate's own normals point both ways through it).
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
	VERTEX += skin_n * dot(COLOR.gb * 2.0 - 1.0, build) * build_max_m;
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
	vec2 dn = (t.rg * 2.0 - 1.0) * detail_strength;
	float d = t.a / 0.75;   // 1 = the colour itself
	float edge = smoothstep(0.25, 0.6, length(r.rg * 2.0 - 1.0));   // the rolled beads' and the rivets' slopes
	float grime = 1.0 - smoothstep(0.55, 0.95, occ);                  // the hollows and the overlaps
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
		// forged metal: the colour mottled by the hammer's detail, the worn edges brighter and smoother, the hollows
		// dark and dull; a faint mirrored sky and horizon where the scene gives no reflection of its own (the creator)
		vec3 m = mix(base_color, trim_color, trim);
		col = m * mix(1.0, d, 0.5) * mix(1.0, 0.6, grime) + m * edge * 0.15;
		metal = mix(0.62, 0.45, grime);
		rough = clamp(0.34 + (1.0 - d) * 0.2 + grime * 0.3 - edge * 0.12, 0.12, 0.9);
		spec = 0.6;
		vec3 env = mix(vec3(0.05, 0.045, 0.04), vec3(0.34, 0.37, 0.42), smoothstep(-0.3, 0.6, u))
			+ vec3(0.25) * exp(-abs(u - 0.08) * 8.0);
		sheen = env * m * (0.45 + 0.55 * fres) * (1.0 - grime) * 0.8;
	} else if (finish == 1) {
		// boiled leather: warm, waxed, darker in the hollows and lighter where the edges are rubbed
		vec3 warm = base_color * vec3(1.15, 1.0, 0.82);
		col = mix(base_color, warm, 0.5) * mix(1.0, d, 0.6) * mix(1.0, 0.6, grime) + warm * edge * 0.25;
		rough = clamp(0.5 + (1.0 - d) * 0.2 + grime * 0.2, 0.0, 1.0);
		spec = 0.4;
	} else if (finish == 2) {
		// cut stone: mottled at two scales of the detail map, chisel marks in its pits, matte; the arrises chipped
		// lighter
		float mottle = texture(detail_tex, UV * detail_scale * 0.13 + vec2(0.53, 0.29)).a / 0.75;
		col = base_color * mix(0.7, 1.15, smoothstep(0.65, 1.3, mottle)) * mix(1.0, d, 0.6) * mix(1.0, 0.62, grime)
			+ base_color * edge * 0.2;
		col = mix(col * vec3(0.8, 0.82, 0.76), col, smoothstep(0.8, 1.15, mottle));
		rough = 0.88;
		spec = 0.25;
	} else if (finish == 3) {
		// bark: dark and fibrous, its grain the detail map drawn long, paler on the ridges, deep in the hollows
		float grain = texture(detail_tex, UV * vec2(detail_scale * 0.35, detail_scale * 1.6)).a / 0.75;
		col = base_color * mix(0.65, 1.2, smoothstep(0.6, 1.3, grain)) * mix(1.0, 0.45, grime) + base_color * edge * 0.3;
		dn *= 1.6;
		rough = 0.9;
		spec = 0.2;
	} else {
		// ice: pale and glassy - a cold, lit-through body colour, bright and sharp at grazing angles, its edges
		// frosted white, the hollows a deeper blue
		vec3 deep = base_color * vec3(0.55, 0.72, 0.95);
		col = mix(base_color * 0.82, deep, 0.25 + grime * 0.6) * mix(1.0, d, 0.3) + vec3(0.85, 0.92, 1.0) * edge * 0.2;
		rough = clamp(0.12 + (1.0 - d) * 0.25 + edge * 0.3, 0.05, 0.7);
		spec = 0.7;
		sheen = mix(vec3(0.08, 0.1, 0.14), vec3(0.5, 0.6, 0.72), smoothstep(-0.3, 0.6, u)) * fres * 0.6
			+ deep * 0.08;
	}
	ALBEDO = col * mix(vec3(1.0), tint.rgb, clamp(tint.a, 0.0, 1.0));
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = spec;
	AO = occ;
	AO_LIGHT_AFFECT = 0.25;
	vec2 n2 = rn + dn;
	NORMAL_MAP = vec3(n2 * 0.5 + 0.5, 1.0);
	NORMAL_MAP_DEPTH = 1.0;
	EMISSION = flash + sheen;
}
