// WORLD1: the textured ground (nature_ground.gdshader, the Valley's ground and the world's terrain; frost_ground.gdshader
// south of its frost band). Six CC0 scans in one texture array (assets/world/nature/ground_*.png: grass, forest floor,
// dirt, gravel path, rock, paving; RGB colour and A height, and their normals) are mapped in world space and blended
// by their heights (pebbles and roots poke through the grass where two meet, not a cross-fade), from weights the
// caller gives: the Valley's ground mask (its roads, dirt, forest floor and paving drawn from the layout, the edges
// broken by noise) or the world's surface colours, plus bare earth in patches, rock on the steep ground, and a broad
// tone over everything so no two fields read alike. Near the eye each layer is drawn at its own scale, farther off at
// a quarter of it (so the repeat does not show), past FAR_M without normal maps. `nature_detail` (a global the graphics
// preset sets: 0 low, 1 the rest) drops the normal maps and the far scale on low.

global uniform float nature_detail;

uniform sampler2DArray ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray ground_normal : filter_linear_mipmap_anisotropic, repeat_enable;
// metres per repeat of each layer (grass, forest, dirt, path, rock, paving)
uniform float tile_grass = 3.2;
uniform float tile_forest = 3.0;
uniform float tile_dirt = 3.0;
uniform float tile_path = 2.6;
uniform float tile_rock = 7.0;
uniform float tile_paving = 4.5;
// each layer's colour (times its scan)
uniform vec4 tint_grass : source_color = vec4(0.76, 0.86, 0.64, 1.0);
uniform vec4 tint_forest : source_color = vec4(0.62, 0.6, 0.52, 1.0);
uniform vec4 tint_dirt : source_color = vec4(0.95, 0.9, 0.85, 1.0);
uniform vec4 tint_path : source_color = vec4(0.8, 0.76, 0.7, 1.0);
uniform vec4 tint_rock : source_color = vec4(0.82, 0.82, 0.84, 1.0);
uniform vec4 tint_paving : source_color = vec4(0.9, 0.88, 0.85, 1.0);
// how much bare earth breaks through the grass (0: none)
uniform float bare_earth = 0.45;
// the steep ground's rock: from this normal y to full at the second
uniform vec2 rock_slope = vec2(0.86, 0.7);

const int LAYER_GRASS = 0;
const int LAYER_FOREST = 1;
const int LAYER_DIRT = 2;
const int LAYER_PATH = 3;
const int LAYER_ROCK = 4;
const int LAYER_PAVING = 5;
const float NEAR_M = 26.0;
const float BLEND_M = 18.0;
const float FAR_M = 160.0;

struct GroundSample {
	vec3 albedo;
	vec3 normal;
	float rough;
};

float g_tile(int i) {
	return i == 0 ? tile_grass : i == 1 ? tile_forest : i == 2 ? tile_dirt : i == 3 ? tile_path : i == 4 ? tile_rock : tile_paving;
}

vec3 g_tint(int i) {
	return (i == 0 ? tint_grass : i == 1 ? tint_forest : i == 2 ? tint_dirt : i == 3 ? tint_path : i == 4 ? tint_rock : tint_paving).rgb;
}

// One layer at world xz (planar), near and far scales blended by distance: albedo + height (a) and the tangent normal.
void g_layer(int i, vec2 xz, float dist, bool normals, out vec4 col, out vec3 nt) {
	float t = 1.0 / g_tile(i);
	vec2 uv = xz * t;
	// rotate the far scale so its repeat does not line up with the near one's
	vec2 uv_far = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * xz * (t * 0.25);
	float far_k = nature_detail > 0.5 ? smoothstep(NEAR_M, NEAR_M + BLEND_M, dist) : 0.0;
	col = vec4(0.0);
	nt = vec3(0.0, 0.0, 1.0);
	if (far_k < 1.0) {
		col = texture(ground_albedo, vec3(uv, float(i)));
		if (normals) {
			nt = texture(ground_normal, vec3(uv, float(i))).rgb * 2.0 - 1.0;
		}
	}
	if (far_k > 0.0) {
		vec4 cf = texture(ground_albedo, vec3(uv_far, float(i)));
		col = mix(col, cf, far_k);
		if (normals) {
			nt = mix(nt, texture(ground_normal, vec3(uv_far, float(i))).rgb * 2.0 - 1.0, far_k);
		}
	}
}

// Rock on steep faces: three planar maps weighted by the normal (the top one is the caller's planar map).
void g_rock_triplanar(vec3 p, vec3 n, bool normals, out vec4 col, out vec3 nw) {
	float t = 1.0 / tile_rock;
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	// (a projection that hardly counts is not sampled: most of a cliff's pixels need one or two)
	w = max(w - 0.04, vec3(0.0));
	w /= (w.x + w.y + w.z);
	col = vec4(0.0);
	nw = n;
	vec3 nsum = vec3(0.0);
	if (w.x > 0.0) {
		vec3 uv = vec3(vec2(p.z, -p.y) * t, float(LAYER_ROCK));
		col += texture(ground_albedo, uv) * w.x;
		if (normals) {
			vec3 nx = texture(ground_normal, uv).rgb * 2.0 - 1.0;
			nsum += vec3(0.0, -nx.y, nx.x) * sign(n.x) * w.x;
		}
	}
	if (w.y > 0.0) {
		vec3 uv = vec3(p.xz * t, float(LAYER_ROCK));
		col += texture(ground_albedo, uv) * w.y;
		if (normals) {
			vec3 ny = texture(ground_normal, uv).rgb * 2.0 - 1.0;
			nsum += vec3(ny.x, 0.0, -ny.y) * w.y;
		}
	}
	if (w.z > 0.0) {
		vec3 uv = vec3(vec2(p.x, -p.y) * t, float(LAYER_ROCK));
		col += texture(ground_albedo, uv) * w.z;
		if (normals) {
			vec3 nz = texture(ground_normal, uv).rgb * 2.0 - 1.0;
			nsum += vec3(nz.x, -nz.y, 0.0) * sign(n.z) * w.z;
		}
	}
	if (normals) {
		// whiteout blend of each projection's normal into the world axes
		nw = normalize(n + nsum * 0.9);
	}
}

// The ground at world point `p` with geometric normal `n` (world), seen from `dist` metres, from the layer weights
// w0 (grass, forest, dirt, path) and w1 (rock, paving; unused). The caller adds rock on steep ground itself through
// `steep` (0..1).
GroundSample nature_ground(vec3 p, vec3 n, float dist, vec4 w0, vec2 w1, float steep) {
	GroundSample g;
	bool normals = nature_detail > 0.5 && dist < FAR_M;
	vec2 xz = p.xz;
	// a broad tone and bare earth breaking through the grass in patches
	float big = n_noise(xz * 0.012);
	float mid = n_noise(xz * 0.047 + 13.0);
	// (the fine noise only above the low preset: one lookup fewer a pixel)
	float fine = nature_detail > 0.5 ? n_noise(xz * 0.21 + 5.0) : 0.5;
	float bare = smoothstep(0.58, 0.78, mid * 0.7 + fine * 0.3) * bare_earth * w0.x;
	w0.x -= bare;
	w0.z += bare;
	float wr = steep;
	float keep = 1.0 - wr;
	float ws[6];
	ws[0] = w0.x * keep;
	ws[1] = w0.y * keep;
	ws[2] = w0.z * keep;
	ws[3] = w0.w * keep;
	ws[4] = wr;
	ws[5] = w1.y * keep;
	// sample the layers that count, and blend them by height
	vec4 cols[6];
	vec3 nts[6];
	float best = -10.0;
	for (int i = 0; i < 6; i++) {
		cols[i] = vec4(0.0);
		nts[i] = vec3(0.0, 0.0, 1.0);
		if (ws[i] > 0.02) {
			vec4 c;
			vec3 nt;
			if (i == LAYER_ROCK && steep > 0.0) {
				// (the rock's normal comes back in world space)
				g_rock_triplanar(p, n, normals, c, nt);
			} else {
				g_layer(i, xz, dist, normals, c, nt);
			}
			cols[i] = c;
			nts[i] = nt;
			best = max(best, ws[i] + c.a * 0.6);
		}
	}
	float depth = 0.18;
	float total = 0.0;
	vec3 albedo = vec3(0.0);
	vec3 nsum = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		if (ws[i] > 0.02) {
			float k = max(ws[i] + cols[i].a * 0.6 - best + depth, 0.0);
			total += k;
			albedo += cols[i].rgb * g_tint(i) * k;
			vec3 nw;
			if (i == LAYER_ROCK && steep > 0.0) {
				nw = nts[i];
			} else {
				// planar map: u along +x, the image's up along -z
				nw = normalize(n + vec3(nts[i].x, 0.0, -nts[i].y) * 0.85);
			}
			nsum += nw * k;
		}
	}
	albedo /= max(total, 1e-4);
	g.normal = normals ? normalize(nsum) : n;
	// the broad tone: drier and lighter, or darker and greener, in patches
	albedo *= mix(vec3(0.88, 0.92, 0.9), vec3(1.08, 1.04, 0.95), big * 0.75 + fine * 0.25);
	g.albedo = albedo;
	g.rough = 0.95;
	return g;
}
