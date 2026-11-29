shader_type spatial;
// F3: the rock and the iron on the Worldbreaker (WorldbreakerModel: his plates, his beard, the dressing): Stoneback's
// tileable stone (albedo and normal) on box-projected UVs (tools/giant/kit/worldbreaker.py, STONE_TILE_M a repeat),
// coloured by the vertex colour: r rock (a coarser, paler stone than his hide, frost on what faces the sky), g the old
// kings' iron (black, hammered, rust bleeding from it), b hide; a the ambient occlusion the pipeline baked. `crack`: a
// plate failing (wide cracks open across it and the cold light shows in them); `wrath`: the light in him rising (in the
// stone's own cracks, the more the nearer his heart); `life`: it going out at his fall.

render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 rock_tint : source_color = vec3(0.86, 0.84, 0.8);
uniform vec3 frost : source_color = vec3(0.7, 0.72, 0.74);
uniform vec3 iron_col : source_color = vec3(0.085, 0.08, 0.075);
uniform vec3 rust : source_color = vec3(0.33, 0.18, 0.09);
uniform vec3 glow_col : source_color = vec3(0.7, 0.84, 1.0);
uniform vec3 heart_pos = vec3(0.0, 24.9, 3.05);
uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform float wrath : hint_range(0.0, 1.0) = 0.0;
uniform float life : hint_range(0.0, 1.0) = 1.0;

varying vec4 vcol;
varying vec3 world_n;
varying vec3 rest_p;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.71, 0.113, 0.419));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vcol = COLOR;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	rest_p = VERTEX;
}

void fragment() {
	float rock = vcol.r;
	float iron = vcol.g;
	float hide = vcol.b;
	float ao = vcol.a;
	vec3 tex = texture(albedo_tex, UV).rgb;
	float lum = dot(tex, vec3(0.333));
	vec3 base = tex * rock_tint;
	float up = clamp(world_n.y, 0.0, 1.0);
	base = mix(base, frost * (0.8 + 0.4 * lum), smoothstep(0.6, 0.95, up) * 0.45 * rock);
	float rn = vnoise(vec3(UV * 3.0, 1.7));
	vec3 ir = mix(iron_col, rust, smoothstep(0.45, 0.85, rn) * 0.75) * (0.8 + 0.5 * lum);
	base = mix(base, ir, iron);
	base = mix(base, vec3(0.25, 0.21, 0.165), hide);
	base *= mix(0.45, 1.0, ao);
	// the stone's own cracks (the tile's darkest lines) and, as a plate fails, wide ones across it
	float seam = 1.0 - smoothstep(0.08, 0.2, lum);
	float cr = 0.0;
	if (crack > 0.0) {
		float n = vnoise(vec3(UV * 1.3, 4.0)) * 2.0 - 1.0;
		float m = vnoise(vec3(UV * 2.7, 9.0)) * 2.0 - 1.0;
		cr = (1.0 - smoothstep(0.0, 0.07, abs(n)) * smoothstep(0.0, 0.06, abs(m) + 0.03)) * smoothstep(0.0, 0.5, crack)
			* (0.6 + 0.4 * crack);
		base *= 1.0 - cr * 0.7;
	}
	float near_heart = exp(-dot(rest_p - heart_pos, rest_p - heart_pos) / 30.0);
	float light = (seam * (0.25 + 0.75 * near_heart) * wrath + cr * 0.8) * life * (1.0 - iron) * rock;
	EMISSION = glow_col * light * 1.2;
	ALBEDO = base;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.4, iron);
	ROUGHNESS = mix(0.88, 0.5, iron);
	METALLIC = iron * 0.6;
}
