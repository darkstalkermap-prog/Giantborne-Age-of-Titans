// J1 (docs/systems/J1.md): the cloud castle's stone (CloudCastle builds the meshes: no UV, the vertex colour its
// stone's tint, its alpha what the face is). The project's CC0 stone scan (assets/scans/stone.png: RG its tangent
// normal, B its roughness, A its detail over 0.75; assets/scans/PROVENANCE.md) is laid on from three sides in world
// space, under:
//   1.0   ashlar - great coursed blocks (COURSE_M high, BLOCK_M long, every course offset), each block its own
//         shade, its joints sunk and dark;
//   0.85  dressed stone - a column's drums, an arch's voussoirs, the table: the scan and the weather only (the
//         geometry has the joints);
//   0.7   the floor's flagstones - big flags in offset rows, cracked, moss in their joints;
//   0.5   broken rock - a torn face, the foundation under the floor: coarser, darker;
//   0.3   the carving - a smoother, paler stone with grime in its hollows;
//   0.15  gilt - the carving's sun, the harp: worn gold.
// Weathering on all: rain streaks running down from the tops, grime toward the floor, lichen in blotches, moss on
// what faces up and in the joints - thicker toward the beanstalk (moss_at, moss_m), whose vines creep in.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// DESK1: a vertex colour authored as a screen (sRGB) colour, in the space the renderer lights in: unchanged on the
// web's compatibility renderer (its output is sRGB), made linear on the desktop's Forward+.
vec3 desk_vc(vec3 c, bool srgb_out) {
	return srgb_out ? c : mix(pow((c + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

uniform sampler2D scan : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float scan_scale = 0.11;
uniform float floor_y = 0.0;
uniform vec3 moss_at = vec3(0.0);
uniform float moss_m = 60.0;
uniform vec3 moss_col : source_color = vec3(0.27, 0.33, 0.15);
uniform vec3 lichen_col : source_color = vec3(0.70, 0.68, 0.52);
uniform vec3 grime_col : source_color = vec3(0.30, 0.28, 0.25);
uniform vec3 gilt_col : source_color = vec3(0.86, 0.66, 0.30);
// HOME2: the stone's tint once the hall is the giant's home (HomeSite: a warm, honeyed limestone; white: J1's own)
uniform vec3 tint : source_color = vec3(1.0);
// HOME3: the castle is built on its plan and scaled (JackPlaces.CASTLE_SCALE): its blocks, flags and the scan's grain
// scale with it, so a course of blocks still matches the stepped courses of the walls.
uniform float stone_k = 1.0;

const float COURSE_M = 2.6;
const float BLOCK_M = 5.4;
const float FLAG_M = 7.5;

varying vec3 wp;
varying vec3 wn;

// FIX2: HomeHall's own copy of this stone (HALL_FADE defined: its plinths, standards and hearth) fades out of the way
// between the camera and the giant (hall_fade.gdshaderinc). The castle itself is drawn without it.
#ifdef HALL_FADE
#include "res://assets/shaders/hall_fade.gdshaderinc"
#endif

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// the distance (m) to the nearest joint of a running bond of blocks w x hgt over plane point p (x along, y up), and
// the block's id
float bond(vec2 p, float w, float hgt, out vec2 id) {
	float row = floor(p.y / hgt);
	float off = hash2(vec2(row, 3.7)) * w;
	float x = p.x + off;
	float col = floor(x / w);
	// blocks of a course are not all one length
	float wj = w * (0.75 + 0.5 * hash2(vec2(col, row)));
	id = vec2(col, row);
	float fx = fract(x / w) * w;
	float fy = p.y - row * hgt;
	return min(min(fx, w - fx), min(fy, hgt - fy));
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
#ifdef HALL_FADE
	if (hall_fade_discard(wp, INV_VIEW_MATRIX[3].xyz, FRAGCOORD.xy)) {
		discard;
	}
#endif
	float kind = COLOR.a;
	// the point on the castle's plan (its floor at 0): the pattern's coordinates
	vec3 sp = vec3(wp.x, wp.y - floor_y, wp.z) / stone_k;
	vec3 an = abs(wn);
	vec3 w = pow(an, vec3(4.0));
	w /= (w.x + w.y + w.z);
	float sc = scan_scale * (kind > 0.45 && kind < 0.55 ? 1.8 : 1.0);
	vec4 sx = texture(scan, sp.zy * sc);
	vec4 sy = texture(scan, sp.xz * sc);
	vec4 sz = texture(scan, sp.xy * sc);
	vec4 s = sx * w.x + sy * w.y + sz * w.z;
	float detail = s.a / 0.75;
	// the scan's normal, each plane's own way round
	vec3 pert = vec3(0.0);
	pert += w.x * vec3(0.0, sx.g * 2.0 - 1.0, sx.r * 2.0 - 1.0);
	pert += w.y * vec3(sy.r * 2.0 - 1.0, 0.0, sy.g * 2.0 - 1.0);
	pert += w.z * vec3(sz.r * 2.0 - 1.0, sz.g * 2.0 - 1.0, 0.0);
	vec3 n = wn + pert * 0.55;
	vec3 base = desk_vc(COLOR.rgb, OUTPUT_IS_SRGB) * tint;
	float shade = 1.0;
	float joint = 0.0;
	float moss_in = 0.0;
	float y = sp.y;
	// along a vertical face
	vec2 face = vec2(an.x > an.z ? sp.z : sp.x, y);
	if (kind > 0.95) {
		vec2 id;
		float d = bond(face + vec2(0.0, 0.0), BLOCK_M, COURSE_M, id);
		joint = 1.0 - smoothstep(0.03, 0.11, d);
		float bh = hash2(id + 0.37);
		shade = 0.84 + 0.26 * bh;
		base *= mix(vec3(1.0), vec3(1.05, 1.0, 0.92), hash2(id + 9.1));
		// the arrises worn round: the block's edge a little paler, a little rounded
		float arris = 1.0 - smoothstep(0.16, 0.45, d);
		shade *= 1.0 + 0.06 * arris * (1.0 - joint);
		// the joints sunk: their faces turned a little away
		n -= wn * joint * 0.3;
		moss_in = joint;
	} else if (kind > 0.6 && kind < 0.8 && an.y > 0.6) {
		vec2 id;
		float d = bond(sp.xz, FLAG_M, FLAG_M * 0.8, id);
		joint = 1.0 - smoothstep(0.08, 0.22, d);
		float fh = hash2(id + 1.3);
		shade = 0.82 + 0.3 * fh;
		// cracks across some flags
		float crack = abs(noise2(sp.xz * 0.35 + id * 7.0) - 0.5);
		float cr = (1.0 - smoothstep(0.0, 0.025, crack)) * step(0.55, hash2(id + 4.4));
		joint = max(joint, cr * 0.8);
		moss_in = joint;
	} else if (kind > 0.25 && kind < 0.35) {
		shade = 1.05;
		base = mix(base, vec3(0.80, 0.77, 0.70), 0.3);
	}
	vec3 c = base * shade * mix(0.82, 1.12, detail);
	// rain streaks down the faces, grime toward the floor, lichen in blotches
	float streak = noise2(vec2(face.x * 0.7, y * 0.03)) * (1.0 - an.y);
	c *= 1.0 - 0.22 * smoothstep(0.55, 0.85, streak);
	c = mix(c, grime_col * detail, (1.0 - smoothstep(0.0, 5.0, y)) * 0.35 * (1.0 - an.y));
	float lich = smoothstep(0.66, 0.78, noise2(sp.xz * 0.11 + sp.y * 0.07 + vec2(3.0, 1.0)));
	c = mix(c, lichen_col * detail, lich * 0.4);
	// moss: what faces up, the joints, and all of it near the beanstalk
	float near = 1.0 - smoothstep(moss_m * 0.3, moss_m, length(wp - moss_at));
	float up = smoothstep(0.55, 0.95, wn.y);
	float moss = clamp(up * smoothstep(0.45, 0.7, noise2(sp.xz * 0.09) + near * 0.5) * 0.75 + moss_in * (0.25 + near * 0.6)
		+ near * near * 0.45 * smoothstep(0.4, 0.6, noise2(sp.xz * 0.2 + sp.y * 0.15)), 0.0, 1.0);
	c = mix(c, moss_col * mix(0.7, 1.15, detail), moss * 0.8);
	c = mix(c, c * 0.62, joint * (1.0 - moss * 0.5));
	float rough = 0.88;
	float metal = 0.0;
	if (kind < 0.22) {
		// gilt, rubbed back to the stone at its edges
		c = gilt_col * mix(0.7, 1.1, detail);
		metal = 0.85;
		rough = 0.38;
	}
	ALBEDO = c;
	ROUGHNESS = mix(rough, 0.97, moss);
	METALLIC = metal;
	SPECULAR = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n), 0.0)).xyz);
}
