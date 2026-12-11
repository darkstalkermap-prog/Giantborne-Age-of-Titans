// FIX2 (docs/systems/FIX2.md): what of the giant's hall (HomeHall: its plinths, standards, hearth and banners) stands
// between the camera and the giant fades out of the way, as the trees do (SceneryFade; the camera rig sets the global
// parameters every frame). It is scenery_fade.gdshader's rule - the near sphere round the camera and the cone from the
// camera to his middle, dithered - with its constants (keep equal: test_fix2 reads them), except that the cone stops
// at him: nothing behind him fades, so the plinth he faces and its standard stay whole. A shadow pass fades nothing.
// Used by castle_stone.gdshader when HALL_FADE is defined (HomeHall's own copy of the castle's stone) and by
// home_banner.gdshader.

global uniform vec4 scenery_fade_camera;
global uniform vec4 scenery_fade_focus;

const float HF_CONE_FADE = 0.8;
const float HF_CONE_APEX_M = 0.5;
const float HF_CONE_EDGE = 0.35;
const float HF_EDGE_M = 0.5;
const float HF_NEAR_CORE = 0.75;
const float HF_SAME_CAMERA_M = 0.5;
// how far past his middle the cone still fades (m): the front half of his own body's depth
const float HF_PAST_M = 1.0;

float hf_cone(vec3 p, vec3 cam, vec4 focus) {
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
	float r = HF_CONE_APEX_M + focus.w * min(s / len, 1.0);
	float across = 1.0 - smoothstep(r, r + r * HF_CONE_EDGE + HF_EDGE_M, d);
	float along = 1.0 - smoothstep(len, len + HF_PAST_M, s);
	return HF_CONE_FADE * across * along;
}

// 0 (drawn whole) .. 1 (gone) for world point p seen from `eye`.
float hall_fade(vec3 p, vec3 eye) {
	if (scenery_fade_camera.w <= 0.0 || distance(eye, scenery_fade_camera.xyz) > HF_SAME_CAMERA_M) {
		return 0.0;
	}
	vec3 cam = scenery_fade_camera.xyz;
	float near_r = scenery_fade_camera.w;
	float f = 1.0 - smoothstep(near_r * HF_NEAR_CORE, near_r, distance(p, cam));
	return max(f, hf_cone(p, cam, scenery_fade_focus));
}

float hf_bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

// True when this pixel of world point p goes (the 4 x 4 ordered dither of scenery_fade.gdshader).
bool hall_fade_discard(vec3 p, vec3 eye, vec2 fragcoord) {
	float fade = hall_fade(p, eye);
	if (fade <= 0.0) {
		return false;
	}
	vec2 a = mod(floor(fragcoord), 4.0);
	float t = hf_bayer2(a * 0.5) * 0.25 + hf_bayer2(a);
	return fade >= t + 1.0 / 32.0;
}
