// WORLD1: the ground of the Valley (its ground and road planes) and of a streamed world without a frost band (the
// chunks' terrain): nature_ground.gdshaderinc's textured layers. The Valley's weights come from its ground mask
// (`mask`, over `mask_rect`: R gravel road, G dirt, B forest floor, A paving; the rest grass), sampled through a little
// noise so a road's or a field's edge wanders as worn ground does; a world's from its vertex colours (the surface
// cells: soft grass, hard gravel, wet mud, tinted by the region) when `vertex_surface` is on.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://assets/shaders/nature_common.gdshaderinc"
#include "res://assets/shaders/nature_ground.gdshaderinc"

uniform sampler2D mask : filter_linear, repeat_disable;
// x0, z0, width, depth (metres); zero size: no mask
uniform vec4 mask_rect = vec4(0.0);
uniform bool vertex_surface = false;
// how far (m) the mask's edges wander
uniform float edge_wander_m = 2.2;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// The world's surface weights from a vertex colour: green soft ground, grey hard ground, dark olive wet ground.
vec4 surface_weights(vec3 c) {
	float green = c.g - max(c.r, c.b);
	float soft = smoothstep(0.04, 0.11, green);
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	float hard = (1.0 - soft) * smoothstep(0.36, 0.45, lum);
	float wet = max(0.0, 1.0 - soft - hard);
	return vec4(soft, 0.0, wet, hard);
}

void fragment() {
	vec3 n = normalize(world_nrm);
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	vec4 w0 = vec4(1.0, 0.0, 0.0, 0.0);
	vec2 w1 = vec2(0.0);
	vec3 region = vec3(1.0);
	if (mask_rect.z > 0.0) {
		vec2 wob = vec2(n_noise(world_pos.xz * 0.11), n_noise(world_pos.xz * 0.11 + 7.7)) - 0.5;
		if (nature_detail > 0.5) {
			// (the low preset keeps the broad wander only)
			wob += (vec2(n_noise(world_pos.xz * 0.43 + 3.0), n_noise(world_pos.xz * 0.43 + 1.3)) - 0.5) * 0.4;
		}
		vec2 muv = (world_pos.xz + wob * edge_wander_m * 2.0 - mask_rect.xy) / mask_rect.zw;
		vec4 m = texture(mask, muv);
		float grass = max(0.0, 1.0 - m.r - m.g - m.b - m.a);
		w0 = vec4(grass, m.b, m.g, m.r);
		w1 = vec2(0.0, m.a);
	} else if (vertex_surface) {
		w0 = surface_weights(COLOR.rgb);
		// the region's cast: the vertex colour over the colour its surface alone would give
		vec3 base = vec3(0.36, 0.5, 0.26) * w0.x + vec3(0.34, 0.33, 0.25) * w0.z + vec3(0.5, 0.49, 0.45) * w0.w;
		region = clamp(COLOR.rgb / max(base, vec3(0.05)), vec3(0.6), vec3(1.5));
		region = mix(vec3(1.0), region, 0.6);
	}
	float steep = 1.0 - smoothstep(rock_slope.y, rock_slope.x, n.y);
	GroundSample g = nature_ground(world_pos, n, dist, w0, w1, steep);
	ALBEDO = g.albedo * region;
	NORMAL = normalize((VIEW_MATRIX * vec4(g.normal, 0.0)).xyz);
	ROUGHNESS = g.rough;
	SPECULAR = 0.4;
}
