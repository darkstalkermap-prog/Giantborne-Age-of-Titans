shader_type spatial;
// F3: the Worldbreaker's hide (WorldbreakerModel, assets/creatures/worldbreaker.glb): his own atlas, baked by
// tools/giant/kit/worldbreaker.py from his sculpted stone - albedo, the tangent-space normal, and the ORM (R ambient
// occlusion, G roughness, B the glow his wrath lights: his seams, the more the nearer his heart). Stoneback's tileable
// stone normal adds the grain the atlas is too coarse for (close up). `wrath`: the cold light rising in his seams;
// `life`: it going out at his fall.

render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap, hint_default_white;
uniform sampler2D detail_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float detail_repeat = 14.0;
uniform float detail_strength = 0.45;
uniform vec3 glow_col : source_color = vec3(0.7, 0.84, 1.0);
uniform float wrath : hint_range(0.0, 1.0) = 0.0;
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float glow_strength = 2.2;

void fragment() {
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = texture(albedo_tex, UV).rgb;
	vec3 n1 = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	vec3 n2 = texture(detail_tex, UV * detail_repeat).rgb * 2.0 - 1.0;
	vec3 n = normalize(vec3(n1.xy + n2.xy * detail_strength, n1.z));
	NORMAL_MAP = n * 0.5 + 0.5;
	ROUGHNESS = orm.g;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.35;
	SPECULAR = 0.35;
	// the cold light in his seams: faint over him, brighter near his heart (baked into B), only in his wrath
	EMISSION = glow_col * orm.b * wrath * life * glow_strength;
}
