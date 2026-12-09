// WORLD1: the Valley's cliffs and rock (tools/builders/nature.gd bakes their meshes: the layout's blocks with their
// faces broken into buttresses, ledges and bulges): the rock scan of the ground array mapped three ways in world space
// with its normals, in bands of lighter and darker strata, streaked down the fall line, a darker, damper foot, and
// grass and moss on the ledges and tops that face the sky - the same grass as the ground below.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://assets/shaders/nature_common.gdshaderinc"
#include "res://assets/shaders/nature_ground.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.62, 0.6, 0.56, 1.0);
// grass on faces whose normal y is above x, whole above y
uniform vec2 grass_up = vec2(0.55, 0.8);

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(world_nrm);
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	bool normals = nature_detail > 0.5 && dist < FAR_M;
	// grass and moss on what faces the sky (the rock under it not sampled where the grass is whole: the tops)
	float up = smoothstep(grass_up.x, grass_up.y, n.y + (n_noise(world_pos.xz * 0.3) - 0.5) * 0.25);
	vec3 col = vec3(0.0);
	vec3 nw = n;
	if (up < 0.98) {
		vec4 rock;
		g_rock_triplanar(world_pos, n, normals, rock, nw);
		col = rock.rgb * albedo.rgb * 1.25;
		// strata: broad bands of tone, wandering; streaks down the fall line
		float u = abs(n.x) > abs(n.z) ? world_pos.z : world_pos.x;
		// (the low preset: straight bands, no streaks - two noise lookups fewer a pixel)
		bool fine = nature_detail > 0.5;
		float band = n_noise(vec2(u * 0.01, world_pos.y * 0.16 + (fine ? n_noise(world_pos.xz * 0.02) * 3.0 : 0.0)));
		float streak = fine ? n_noise(vec2(u * 0.35, world_pos.y * 0.025)) : 0.5;
		col *= (0.82 + 0.32 * band) * (0.88 + 0.2 * streak);
		// a cooler, greyer rock than the scan's warm sandstone
		col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))), col, 0.55);
		// a damper, darker foot
		col *= mix(0.72, 1.0, smoothstep(0.0, 4.0, world_pos.y));
	}
	if (up > 0.0) {
		vec4 gc;
		vec3 gn;
		g_layer(LAYER_GRASS, world_pos.xz, dist, normals, gc, gn);
		vec3 grass = gc.rgb * tint_grass.rgb;
		float k = up >= 0.98 ? 1.0 : clamp(up + (gc.a - 0.5) * 0.6, 0.0, 1.0);
		col = mix(col, grass, k);
		nw = normalize(mix(nw, normalize(n + vec3(gn.x, 0.0, -gn.y) * 0.85), k));
	}
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ROUGHNESS = 0.92;
	SPECULAR = 0.35;
}
