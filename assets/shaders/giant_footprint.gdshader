// W1: a giant's footprint pressed into soft ground (GiantTrail). One flat quad a print in one MultiMesh (one draw
// call for every print), laid over the ground (alpha-mixed: the compatibility renderer tone-maps a material's colour
// before blending, so a multiplied quad would darken its whole rectangle). The print is drawn from a height texture
// (tools/textures/build_w1_textures.py: assets/w1/print_bare.png - heel, arch, ball, five toes - or print_shod.png
// - a sole's tread): R its depth, G the soil pushed up round its rim, B the crumbled wall, A its cover. The shader
// lights it from that height (a normal from its slopes), so the floor reads pressed in and the rim raised, and colours
// it by the ground it is in (per instance), with that ground's grain (assets/w1/ground_grain.png):
//   0 grass - the blades crushed flat and yellowed in the floor, tufts round it;
//   1 soil - trodden earth, crumbs and clods;
//   2 mud - dark and wet, a sheen of water lying in the floor;
//   3 snow - packed blue-grey snow in the floor, bright loose snow thrown up round it;
//   4 sand - damp, darker sand pressed down, dry grains heaped round it.
// Per instance (INSTANCE_CUSTOM): r its birth (s, on `now`'s clock), g how deep (0..1, by stage), b the foot plus
// twice the ground (b = side + 2 x ground; side 0 left - mirrored - 1 right), a a seed (+ 1 for a bare foot). It
// presses in over PRESS_S and fades out over the last FADE share of `life`. The quad is pulled toward the camera by
// `lift` m in view space, so it never sinks into the terrain's facets.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, skip_vertex_transform;

uniform float now = 0.0;
uniform float life = 40.0;
uniform float fade = 0.4;
uniform float press_s = 0.12;
uniform float lift = 0.05;
uniform sampler2D print_bare : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D print_shod : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D grain_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
// How steep the print's walls look (the normal's strength).
uniform float relief = 5.0;

// Per ground: the floor (pressed), the rim (pushed up), the wall's shadowed soil, roughness.
const vec3 G_FLOOR[5] = vec3[5](vec3(0.25, 0.27, 0.12), vec3(0.24, 0.18, 0.12), vec3(0.13, 0.1, 0.07),
	vec3(0.66, 0.72, 0.8), vec3(0.5, 0.42, 0.3));
const vec3 G_RIM[5] = vec3[5](vec3(0.21, 0.3, 0.11), vec3(0.32, 0.25, 0.17), vec3(0.2, 0.15, 0.1),
	vec3(0.95, 0.96, 0.98), vec3(0.72, 0.63, 0.47));
const vec3 G_WALL[5] = vec3[5](vec3(0.15, 0.13, 0.08), vec3(0.17, 0.12, 0.08), vec3(0.09, 0.07, 0.05),
	vec3(0.55, 0.62, 0.72), vec3(0.4, 0.33, 0.23));
const float G_ROUGH[5] = float[5](0.95, 1.0, 0.35, 0.7, 0.95);

varying vec4 custom;

void vertex() {
	custom = INSTANCE_CUSTOM;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float d = length(v.xyz);
	v.xyz *= max(0.0, 1.0 - lift / max(d, 0.001));
	VERTEX = v.xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	TANGENT = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
	BINORMAL = normalize((MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz);
	// a print past its life is wholly faded (fragment: `shown` is 0 from age >= life): collapse its quad so it is
	// never rasterized
	if (now - INSTANCE_CUSTOM.r >= life) {
		VERTEX = vec3(0.0);
	}
}

vec4 print_at(vec2 uv, float bare) {
	return bare > 0.5 ? texture(print_bare, uv) : texture(print_shod, uv);
}

void fragment() {
	float born = custom.r;
	float deep = custom.g;
	float side = mod(custom.b, 2.0) > 0.5 ? 1.0 : -1.0;
	int kind = clamp(int(floor(custom.b * 0.5 + 0.01)), 0, 4);
	float bare = custom.a >= 1.0 ? 1.0 : 0.0;
	float seed = fract(custom.a);
	// the left foot is the texture mirrored across
	vec2 uv = vec2(0.5 + (UV.x - 0.5) * side, UV.y);
	vec4 t = print_at(uv, bare);
	// the height: the floor pressed down by its depth, the rim pushed up; its slopes give the normal
	vec2 px = vec2(1.0 / 256.0, 1.0 / 512.0) * 1.5;
	vec4 tx0 = print_at(uv - vec2(px.x, 0.0), bare);
	vec4 tx1 = print_at(uv + vec2(px.x, 0.0), bare);
	vec4 ty0 = print_at(uv - vec2(0.0, px.y), bare);
	vec4 ty1 = print_at(uv + vec2(0.0, px.y), bare);
	float k_rim = kind == 3 ? 0.7 : (kind == 4 ? 0.55 : 0.4);
	float hx = (-tx1.r + k_rim * tx1.g) - (-tx0.r + k_rim * tx0.g);
	float hy = (-ty1.r + k_rim * ty1.g) - (-ty0.r + k_rim * ty0.g);
	float k = relief * (0.6 + 0.6 * deep);
	// (u across, v down the texture: a slope toward +u tilts the normal toward -u; the mirror flips u)
	vec3 n = normalize(vec3(-hx * k * side, hy * k, 1.0));
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	// press-in and fade-out
	float age = now - born;
	float shown = smoothstep(0.0, press_s, age) * (1.0 - smoothstep(life * (1.0 - fade), life, age));
	// the ground's grain at the print's own scale (a print is a few metres: about 2 tiles along it)
	vec4 gr = texture(grain_tex, UV * vec2(1.0, 2.0) * 1.3 + seed * 17.0);
	float grain = kind == 0 ? gr.g : (kind == 3 ? gr.a : (kind == 4 ? gr.b : gr.r));
	float depth = t.r;
	float floor_k = smoothstep(0.02, 0.35, depth);
	vec3 col = mix(G_RIM[kind], G_FLOOR[kind], floor_k);
	col = mix(col, G_WALL[kind], clamp(t.b * 0.8, 0.0, 1.0));
	// the deepest floor darker (less light reaches it), grain through it all
	col *= 1.0 - 0.25 * smoothstep(0.4, 1.0, depth) * deep;
	if (kind == 0) {
		// crushed grass: yellowed blades in the floor, live tufts in the rim
		col = mix(col, vec3(0.36, 0.35, 0.17), floor_k * grain * 0.3);
		col *= 0.86 + 0.24 * grain;
	} else if (kind == 3 || kind == 4) {
		col *= 0.9 + 0.15 * grain;
	} else {
		col *= 0.78 + 0.4 * grain;
	}
	ALBEDO = col;
	float rough = G_ROUGH[kind];
	if (kind == 2) {
		// water lying in the deepest part of the floor
		rough = mix(0.8, 0.12, smoothstep(0.45, 0.8, depth));
	}
	ROUGHNESS = rough;
	SPECULAR = kind == 2 ? 0.6 : 0.3;
	// the cover: the floor all of it, the rim as much as it is raised (thrown snow and sand most)
	float cover = max(smoothstep(0.0, 0.12, depth), clamp(t.g * (kind >= 3 ? 1.4 : 1.0), 0.0, 1.0));
	cover = max(cover, t.b * 0.9) * t.a;
	ALPHA = clamp(cover * (0.55 + 0.45 * deep) * 1.25, 0.0, 0.97) * shown;
}
