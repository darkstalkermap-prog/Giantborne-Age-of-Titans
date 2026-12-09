// WORLD1: what the nature shaders share (nature_foliage, nature_bark, nature_grass, nature_ground, nature_cliff):
//   * the scenery fade of scenery_fade.gdshader (M8 V1: a tree near the camera, or between it and the giant, dithers
//     out of the way) - the same global uniforms and constants; SceneryFade (scripts/presentation/scenery_fade.gd) holds
//     the rule on the CPU and tests/unit/test_nature_look.gd keeps these constants equal to its own;
//   * a cheap hash and value noise;
//   * the wind: a slow gust field over the world that sways what is tall and loose (a tree's crown and twigs, grass
//     blades), weighted per vertex by the mesh (COLOR.a: 0 rooted, 1 free).

global uniform vec4 scenery_fade_camera;
global uniform vec4 scenery_fade_focus;
global uniform vec4 scenery_fade_target;

const float CONE_FADE = 0.8;
const float CONE_APEX_M = 0.5;
const float CONE_EDGE = 0.35;
const float EDGE_M = 0.5;
const float FOCUS_REACH_RADII = 1.4;
const float TARGET_REACH_RADII = 0.5;
const float NEAR_CORE = 0.75;
const float SAME_CAMERA_M = 0.5;

float n_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float n_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(n_hash(i), n_hash(i + vec2(1.0, 0.0)), u.x), mix(n_hash(i + vec2(0.0, 1.0)), n_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float n_cone_fade(vec3 p, vec3 cam, vec4 focus, float reach_radii) {
	if (focus.w <= 0.0) {
		return 0.0;
	}
	vec3 axis = focus.xyz - cam;
	float len = length(axis);
	if (len < 0.01) {
		return 0.0;
	}
	axis /= len;
	vec3 rel = p - cam;
	float s = dot(rel, axis);
	if (s <= 0.0) {
		return 0.0;
	}
	float d = length(rel - axis * s);
	float r = CONE_APEX_M + focus.w * min(s / len, 1.0);
	float across = 1.0 - smoothstep(r, r + r * CONE_EDGE + EDGE_M, d);
	float reach = focus.w * reach_radii;
	float along = 1.0 - smoothstep(len + reach * 0.5, len + reach, s);
	return CONE_FADE * across * along;
}

// SceneryFade.fade_at: 0 (drawn whole) .. 1 (gone); nothing in a pass whose eye is not the camera (a shadow pass).
float n_scenery_fade(vec3 p, vec3 eye) {
	if (scenery_fade_camera.w <= 0.0 || distance(eye, scenery_fade_camera.xyz) > SAME_CAMERA_M) {
		return 0.0;
	}
	vec3 cam = scenery_fade_camera.xyz;
	float near_r = scenery_fade_camera.w;
	float f = 1.0 - smoothstep(near_r * NEAR_CORE, near_r, distance(p, cam));
	f = max(f, n_cone_fade(p, cam, scenery_fade_focus, FOCUS_REACH_RADII));
	f = max(f, n_cone_fade(p, cam, scenery_fade_target, TARGET_REACH_RADII));
	return f;
}

float n_bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

float n_bayer4(vec2 a) {
	a = mod(floor(a), 4.0);
	return n_bayer2(a * 0.5) * 0.25 + n_bayer2(a);
}

// True when the scenery fade removes this pixel.
bool n_faded(vec3 world_p, vec3 eye, vec2 frag) {
	float fade = n_scenery_fade(world_p, eye);
	return fade > 0.0 && fade >= n_bayer4(frag) + 1.0 / 32.0;
}

// The wind's push (world xz, metres) on a free point at `p` at time `t`: a slow sway, gusts rolling over the land and
// a quick flutter, `strength` metres at full gust.
vec2 n_wind(vec3 p, float t, float strength) {
	vec2 dir = normalize(vec2(0.8, 0.6));
	float gust = n_noise(p.xz * 0.02 + dir * t * 0.35);
	float sway = sin(t * 1.1 + dot(p.xz, vec2(0.05, 0.04))) * 0.5 + 0.5;
	float flutter = sin(t * 4.7 + p.x * 0.9 + p.z * 0.7 + p.y * 1.3);
	return dir * strength * (0.25 + 0.75 * gust) * (0.55 + 0.45 * sway) + vec2(flutter, -flutter * 0.6) * strength * 0.12;
}

// sRGB to linear when the pass writes linear (as scenery_fade.gdshader does for vertex colours).
vec3 n_to_linear(vec3 c, bool srgb_out) {
	if (srgb_out) {
		return c;
	}
	return mix(pow((c + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}
