// The Frostbound Titan's body (look step 1): his palette atlas as the person shader draws it (person.gdshader: the
// albedo's light pattern times the band's colour, the orm map's occlusion and roughness, its B the band), and where the
// band is his skin (1), ice: relief_tex (tools/giant/kit/frostbound_relief.py, over the atlas's own UVs) holds the
// ice's tangent-space normal in RG (OpenGL, Y up; Z rebuilt) and its height in B (0.5 his old surface): crystal facets
// of different heights, the seams between them, a few proud shards, frost and hairline cracks. The ice takes the
// ice plates' look (ice_plate.gdshader): a pale grey-blue, deeper and darker in the seams and the hollows, rime-white
// on the high facets, glossy, a sky-white rim toward grazing angles and a faint cold light held inside it.
// The kilt, the loincloth, the belt and his hair draw as before. RigPaint's `tint` and `flash` as on every actor
// shader. Only the material: his mesh, rig, clips and hits are his own.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D band_tex : hint_default_black, filter_nearest, repeat_disable;
uniform sampler2D relief_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 skin_color : source_color = vec3(0.64, 0.70, 0.75);
uniform vec3 hair_color : source_color = vec3(0.17, 0.13, 0.1);
uniform vec3 cloth_color : source_color = vec3(0.43, 0.41, 0.36);
uniform vec3 faction_color : source_color = vec3(0.48, 0.16, 0.13);
uniform vec3 ice_color : source_color = vec3(0.44, 0.58, 0.72);
uniform vec3 deep_color : source_color = vec3(0.17, 0.29, 0.45);
uniform vec3 rime_color : source_color = vec3(0.78, 0.84, 0.90);
uniform vec3 rim_color : source_color = vec3(0.86, 0.93, 1.0);
uniform vec3 deep_glow : source_color = vec3(0.10, 0.22, 0.38);
uniform float inner_light : hint_range(0.0, 2.0) = 0.16;
uniform float relief_depth : hint_range(0.0, 3.0) = 1.6;
uniform float normal_depth : hint_range(0.0, 2.0) = 1.0;
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 flash = vec3(0.0);
// Look step 2: the ice scan (assets/scans/ice.png, packed: normal XY, B its height, A albedo detail over 0.75), tiled
// scan_scale times over the UVs: its darkest veins read as cracks deep in the ice, its height (the large scale) as
// clouded and clear ice, its relief in the normal; 0 leaves the ice as it was.
uniform sampler2D scan_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float scan_mix : hint_range(0.0, 1.0) = 0.0;
uniform float scan_scale = 6.0;
uniform float scan_normal = 0.8;

const float SKIN_ROUGH_MIN = 0.58;
const float AO_LIGHT = 0.35;

void fragment() {
	vec4 at = texture(albedo_tex, UV);
	vec3 a = at.rgb;
	vec4 orm = texture(orm_tex, UV);
	ivec2 size = textureSize(band_tex, 0);
	ivec2 px = clamp(ivec2(UV * vec2(size)), ivec2(0), size - 1);
	int band = int(texelFetch(band_tex, px, 0).b * 5.0);
	float rough = orm.g;
	float metal = 0.0;
	float spec = 0.35;
	vec3 nm = texture(normal_tex, UV).rgb;
	vec3 glow = vec3(0.0);
	if (band == 1) {
		vec3 r = texture(relief_tex, UV).rgb;
		vec2 rn = (r.rg * 2.0 - 1.0) * relief_depth;
		float h = r.b;                                   // 0.5 his old surface
		float seam = 1.0 - smoothstep(0.36, 0.47, h);      // the seams and the hollows
		float high = smoothstep(0.55, 0.75, h);           // the high facets and the shards
		float light = dot(a, vec3(0.3333)) / 0.6;          // the atlas's own light pattern (its folds and its form)
		// each facet its own depth of colour (its height: the lower facets bluer), the seams deep, rime on the highest
		float facet = smoothstep(0.38, 0.62, h);
		vec3 ice = mix(deep_color, ice_color, 0.45 + 0.55 * facet);
		ice = mix(ice, deep_color * 0.8, seam * 0.7) * mix(0.88, 1.06, clamp(light, 0.0, 1.0));
		ice = mix(ice, rime_color, high * 0.4);
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		ice = mix(ice, rim_color, fres * mix(0.3, 0.12, high));
		float vein = 0.0;
		if (scan_mix > 0.0) {
			vec4 s = texture(scan_tex, UV * scan_scale);
			float cloud = texture(scan_tex, UV * scan_scale * 0.23 + vec2(0.37, 0.61)).b * 1.3;
			vein = (1.0 - smoothstep(0.3, 0.6, s.a)) * scan_mix;
			ice *= mix(1.0, mix(0.72, 1.08, clamp(cloud - 0.4, 0.0, 1.0)), scan_mix);
			ice = mix(ice, deep_color * 0.5, vein * 0.75 * (1.0 - high));
			rn += (s.rg * 2.0 - 1.0) * scan_normal * scan_mix;
		}
		a = ice;
		rough = mix(mix(mix(0.18, 0.62, high), 0.45, seam), 0.32, vein);
		spec = 0.6;
		glow = deep_glow * inner_light * (0.6 + seam);
		vec3 mn = nm * 2.0 - 1.0;
		nm = normalize(vec3(mn.xy + rn, mn.z)) * 0.5 + 0.5;
	} else {
		vec3 mul = vec3(1.0);
		if (band == 2) {
			mul = hair_color;
			spec = 0.3;
		} else if (band == 3) {
			mul = cloth_color;
		} else if (band == 4) {
			mul = faction_color;
		}
		a *= mul;
	}
	AO = orm.r;
	AO_LIGHT_AFFECT = AO_LIGHT;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = normal_depth;
	ALBEDO = a * mix(vec3(1.0), tint.rgb, clamp(tint.a, 0.0, 1.0));
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	EMISSION = flash + glow;
}
