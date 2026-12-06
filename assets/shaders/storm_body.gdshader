// The titans' look: the Stormcaller's own body (StormcallerModel._wear_own_body; assets/creatures/stormcaller_own.glb, a
// generated body fitted on his skeleton by tools/titans/fit_body.py). Its texture is the body's own painted picture -
// slate skin with the lightning's pale scars, the drowned bronze, the hide kilt, his braids, the lodestone - drawn wet,
// as his bronze is (storm_plate.gdshader).
// The vertex colour (fit_body.py): alpha 1 on the generated skin, 0 where a part was grafted on (the rig's own hands:
// there the paint is the vertex colour, the forearms' skin tone, mottled by a noise in the rest pose). Red 0 on the
// skin marks the storm's light - his lodestone (--glow-blue): it is a dark blue stone that glows, and burns brighter
// with `charge`. On his head (`paint_glow` 1) red 0 marks where the paint may burn - the front of his face and the
// crown's points - and there whatever the paint shows bright and blue is lit: his eyes, the crown's sparks.
// UV2 is the rest coordinate fit_body.py writes: what is laid in it stays on the skin when he moves (VERTEX does not:
// the renderer hands a skinned mesh's vertices over already posed). RigPaint's `tint` and `flash` as on every actor
// shader.
shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float paint_gain = 0.7;   // (a sheet's paint is lit for a studio: under the game's sun it bleaches)
uniform float graft_gain = 0.7;
uniform float wet : hint_range(0.0, 1.0) = 0.6;
uniform float roughness : hint_range(0.0, 1.0) = 0.8;
uniform vec3 rim_color : source_color = vec3(0.62, 0.70, 0.82);
uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float glow_energy : hint_range(0.0, 8.0) = 0.9;
uniform vec3 glow_color : source_color = vec3(0.36, 0.62, 1.0);
uniform vec3 stone_color : source_color = vec3(0.30, 0.46, 0.95);
uniform float paint_glow : hint_range(0.0, 1.0) = 0.0;
uniform float blue_from : hint_range(0.0, 1.0) = 0.04;
uniform float blue_to : hint_range(0.0, 1.0) = 0.12;
uniform float bright_from : hint_range(0.0, 1.0) = 0.5;
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 flash = vec3(0.0);

float sb_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float sb_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sb_hash(i), sb_hash(i + vec2(1.0, 0.0)), f.x), mix(sb_hash(i + vec2(0.0, 1.0)), sb_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec3 paint = texture(albedo_tex, UV).rgb;
	float net = COLOR.a;
	float mottle = 0.62 + 0.76 * (0.6 * sb_noise(UV2 * 2.6) + 0.4 * sb_noise(UV2 * 7.3 + 3.7));
	// (the lightning's pale scars run on over the grafted hands: thin lines where a slow noise crosses its middle)
	float scar = (1.0 - smoothstep(0.0, 0.035, abs(sb_noise(UV2 * 1.9 + 11.0) - 0.5))) * smoothstep(0.35, 0.6, sb_noise(UV2 * 0.9 + 5.0));
	vec3 graft = COLOR.rgb * graft_gain * mottle;
	graft = mix(graft, vec3(0.62, 0.63, 0.68) * graft_gain, scar * 0.55);
	vec3 at = mix(graft, paint * paint_gain, net);
	float lum = dot(paint, vec3(0.299, 0.587, 0.114));
	// the storm's light: the stone (marked on the vertices; its bronze setting, red over blue in the paint, is not it),
	// and on the head what the paint shows bright and blue
	float marked = 1.0 - smoothstep(0.25, 0.75, COLOR.r);
	float stone = (1.0 - paint_glow) * net * marked * (1.0 - smoothstep(0.05, 0.14, paint.r - paint.b));
	float eyes = paint_glow * marked * smoothstep(blue_from, blue_to, paint.b - paint.r) * smoothstep(bright_from, bright_from + 0.2, lum);
	at = mix(at, stone_color * (0.25 + 1.6 * lum) * paint_gain, stone * 0.8);
	float flick = 0.75 + 0.25 * sin(TIME * 23.0 + lum * 9.0) * sin(TIME * 7.0);
	vec3 emit = glow_color * (0.3 + 1.4 * lum) * max(stone, eyes) * glow_energy * (0.35 + 2.4 * charge * flick);
	// the wet sheen at grazing angles (the rain on him), a cold sky in it
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 col = mix(at, rim_color * 0.55, fres * wet * 0.35);
	ALBEDO = col * mix(vec3(1.0), tint.rgb, clamp(tint.a, 0.0, 1.0));
	ROUGHNESS = clamp(roughness - 0.18 * wet, 0.05, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.4;
	EMISSION = flash + emit;
}
