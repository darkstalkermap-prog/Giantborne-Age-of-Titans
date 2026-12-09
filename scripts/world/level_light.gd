class_name LevelLight
extends RefCounted
## The level's daylight (look step 1): what a render preset's `light` block does to the level's WorldEnvironment
## and Sun. Before it the world was lit by a flat ambient colour and one white sun with no tone mapping, which
## left faces, bodies and plate without form and metal with nothing to mirror. A preset with `light` gets:
##   * a procedural sky that lights the scene - ambient and reflections from its radiance (a 128 px map made once:
##     the sky never changes, so no per-frame cost) - mixed with the level's own ambient colour, so the storm's
##     darkening (StormWeather writes ambient_light_color) still reads; the background stays the level's flat
##     colour (the depth fog meets it at the horizon, and drawing the sky would add a pass on low);
##   * the sky's lower half a warm, earthy bounce, so shadows on sand and walls stay warm instead of going teal;
##     with `sky_warm` (0 to 1; look step 2: low, which has no sun shadows, so every face turned from the sun is lit by
##     the sky alone and read flat and cool grey) its upper half warmed toward a hazy, sunlit WARM_SKY too;
##   * a warm sun (its energy the preset's `sun` times the scene's own), softly filtered shadows where the preset
##     has them (`shadow_blur`);
##   * filmic tone mapping (`tonemap`: "filmic", "aces", "agx" or "linear", at `exposure` and `white`), so bright
##     sand and plaster roll off instead of clipping, and a faint glow where the preset asks for it (`glow`; never
##     on low: it is an extra pass);
##   * look 6: the haze (aerial perspective; the depth fog's colour stays the level's) - `fog_m` [from, to] (metres:
##     the depth fog's distances in place of the level's own, the Valley scene's 120-300 m or the world block's
##     400-1,800 m), `fog_curve` (the fog's curve: under 1 the near haze comes sooner) and `fog_sun_scatter` (the haze
##     toward the sun takes its warm colour); each key left out keeps the level's own value.
## Presentation only. Absolute: apply() may run again (a graphics setting change) and gives the same result; a
## preset without `light` puts the scene's own light back.

## The sky's gradient (linear-ish colours as ProceduralSkyMaterial takes them). The horizon is lifted toward the
## level's own background colour (the fog meets it), so the light and the distance agree. Look 6: the top a greyer
## blue (was 0.30, 0.45, 0.68): it lights the sun's shadows, which read purple-blue on grey stone; at `sky_warm` 0.3
## it is 0.44, 0.48, 0.57.
const SKY_TOP := Color(0.346, 0.446, 0.634)
const SKY_HORIZON := Color(0.70, 0.74, 0.78)
const GROUND_HORIZON := Color(0.62, 0.55, 0.42)
const GROUND_BOTTOM := Color(0.24, 0.21, 0.16)
const SUN_COLOR := Color(1.0, 0.94, 0.84)
## Look step 2: the warm haze the upper sky leans toward with a preset's `sky_warm`.
const WARM_SKY := Color(0.66, 0.56, 0.42)
## How much of the ambient comes from the sky (the rest is the level's ambient colour).
const SKY_SHARE := 0.8
const TONEMAPS := {"linear": Environment.TONE_MAPPER_LINEAR, "filmic": Environment.TONE_MAPPER_FILMIC,
	"aces": Environment.TONE_MAPPER_ACES, "agx": Environment.TONE_MAPPER_AGX}
const META_BASE := "level_light_base"


## Applies `light` (a render preset's block; {} = the scene's own light) to `env` and `sun` (either may be null).
## Returns what it set (for LevelRoot.applied_graphics).
static func apply(env: Environment, sun: DirectionalLight3D, light: Dictionary) -> Dictionary:
	var out := {}
	if env != null:
		var base := _base(env, {"amb_src": env.ambient_light_source, "amb_e": env.ambient_light_energy,
			"refl": env.reflected_light_source, "tm": env.tonemap_mode, "exp": env.tonemap_exposure,
			"white": env.tonemap_white, "glow": env.glow_enabled, "sky": env.sky,
			"sky_contrib": env.ambient_light_sky_contribution, "adj": env.adjustment_enabled,
			"sat": env.adjustment_saturation, "fog_from": env.fog_depth_begin, "fog_to": env.fog_depth_end,
			"fog_curve": env.fog_depth_curve, "fog_scatter": env.fog_sun_scatter, "bg": env.background_mode,
			"fog_col": env.fog_light_color, "sky_rot": env.sky_rotation, "fog_sky": env.fog_sky_affect})
		if light.is_empty():
			env.ambient_light_source = int(base.amb_src) as Environment.AmbientSource
			env.ambient_light_energy = float(base.amb_e)
			env.reflected_light_source = int(base.refl) as Environment.ReflectionSource
			env.tonemap_mode = int(base.tm) as Environment.ToneMapper
			env.tonemap_exposure = float(base.exp)
			env.tonemap_white = float(base.white)
			env.glow_enabled = bool(base.glow)
			env.sky = base.sky as Sky
			env.ambient_light_sky_contribution = float(base.sky_contrib)
			env.adjustment_enabled = bool(base.adj)
			env.adjustment_saturation = float(base.sat)
			env.background_mode = int(base.get("bg", env.background_mode)) as Environment.BGMode
			env.fog_light_color = base.get("fog_col", env.fog_light_color) as Color
			env.sky_rotation = base.get("sky_rot", env.sky_rotation) as Vector3
			env.fog_sky_affect = float(base.get("fog_sky", env.fog_sky_affect))
			_apply_haze(env, base, {})
		else:
			env.sky = sky_for(env.background_color, float(light.get("sky_warm", 0.0)))
			var pano := str(light.get("panorama", ""))
			var info := panorama_info(pano)
			if not info.is_empty():
				# WORLD1: the photographed sky (a CC0 sky scan) behind the world and lighting it, turned so its
				# sun stands where the level's sun shines from, the haze its horizon's colour
				env.sky = panorama_sky(pano)
				env.background_mode = Environment.BG_SKY
				env.sky_rotation = Vector3(0.0, panorama_yaw(info, sun), 0.0)
				# (the haze veils the sky only a little: the depth fog would cover all of it)
				env.fog_sky_affect = float(light.get("fog_sky", 0.25))
				env.fog_light_color = horizon_color(info).lerp(base.get("fog_col", env.fog_light_color) as Color,
					clampf(float(light.get("fog_level_tint", 0.25)), 0.0, 1.0))
			else:
				env.background_mode = int(base.get("bg", env.background_mode)) as Environment.BGMode
				env.fog_light_color = base.get("fog_col", env.fog_light_color) as Color
				env.sky_rotation = base.get("sky_rot", env.sky_rotation) as Vector3
				env.fog_sky_affect = float(base.get("fog_sky", env.fog_sky_affect))
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = SKY_SHARE
			env.ambient_light_energy = float(light.get("ambient", base.amb_e))
			env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
			env.tonemap_mode = TONEMAPS.get(str(light.get("tonemap", "filmic")), Environment.TONE_MAPPER_FILMIC)
			env.tonemap_exposure = float(light.get("exposure", 1.0))
			env.tonemap_white = float(light.get("white", 6.0))
			# the filmic curve greys the world's flat colours a little: `saturation` gives it back (1: none)
			var sat := float(light.get("saturation", 1.0))
			env.adjustment_enabled = sat != 1.0
			env.adjustment_saturation = sat
			var glow := float(light.get("glow", 0.0))
			env.glow_enabled = glow > 0.0
			if glow > 0.0:
				env.glow_intensity = glow
				env.glow_bloom = 0.02
				env.glow_hdr_threshold = 1.2
			_apply_haze(env, base, light)
			out = {"sky": true, "tonemap": str(light.get("tonemap", "filmic")), "exposure": env.tonemap_exposure,
				"glow": glow, "ambient": env.ambient_light_energy, "fog_m": [env.fog_depth_begin, env.fog_depth_end]}
	if sun != null:
		var sb := _base(sun, {"e": sun.light_energy, "c": sun.light_color, "blur": sun.shadow_blur})
		if light.is_empty():
			sun.light_energy = float(sb.e)
			sun.light_color = sb.c as Color
			sun.shadow_blur = float(sb.blur)
		else:
			sun.light_energy = float(sb.e) * float(light.get("sun", 1.0))
			sun.light_color = SUN_COLOR
			sun.shadow_blur = float(light.get("shadow_blur", sb.blur))
			out["sun"] = sun.light_energy
	return out


## Look 6: the depth fog's distances, curve and sun scatter of `light` (fog_m, fog_curve, fog_sun_scatter), each
## absent key the level's own (`base`).
static func _apply_haze(env: Environment, base: Dictionary, light: Dictionary) -> void:
	var fog_m: Variant = light.get("fog_m")
	var ok := typeof(fog_m) == TYPE_ARRAY and (fog_m as Array).size() == 2
	env.fog_depth_begin = float(fog_m[0]) if ok else float(base.fog_from)
	env.fog_depth_end = float(fog_m[1]) if ok else float(base.fog_to)
	env.fog_depth_curve = float(light.get("fog_curve", base.fog_curve))
	env.fog_sun_scatter = float(light.get("fog_sun_scatter", base.fog_scatter))


## WORLD1: the sky scans (tools/world/build_nature.py: assets/world/nature/sky_<name>.jpg and sky.json - each one's
## energy, the azimuth and elevation of its sun and its horizon's colour).
const SKY_DIR := "res://assets/world/nature/"
static var _panos := {}


## The sky scans' records (tools/world/build_nature.py writes them to assets/world/nature/sky.json - not exported:
## tests/unit/test_nature_look.gd keeps these equal to it): energy, the sun's azimuth (the scan's u, degrees) and
## elevation, the horizon's colour (linear, over the energy).
const PANORAMAS := {
	"day": {"energy": 3.4247, "sun_azimuth_deg": 214.19, "sun_elevation_deg": 47.9, "horizon_rgb": [0.1239, 0.1334, 0.1613]},
	"dusk": {"energy": 4.4391, "sun_azimuth_deg": 220.69, "sun_elevation_deg": 4.66, "horizon_rgb": [0.24, 0.1815, 0.1529]},
}


## The record of panorama `name` ({} when there is none or its scan is missing).
static func panorama_info(name: String) -> Dictionary:
	var rec: Variant = PANORAMAS.get(name)
	return rec if typeof(rec) == TYPE_DICTIONARY and ResourceLoader.exists(SKY_DIR + "sky_%s.jpg" % name) else {}


## The panorama sky `name` (its scan at its energy times `energy_k`; radiance made once, shared).
static func panorama_sky(name: String, energy_k := 1.0) -> Sky:
	var key := "%s@%.3f" % [name, energy_k]
	if _panos.has(key):
		return _panos[key] as Sky
	var mat := PanoramaSkyMaterial.new()
	mat.panorama = load(SKY_DIR + "sky_%s.jpg" % name) as Texture2D
	mat.energy_multiplier = float(panorama_info(name).get("energy", 1.0)) * energy_k
	mat.filter = true
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_panos[key] = sky
	return sky


## The sky's yaw (radians) that puts the scan's sun in the direction `sun` shines from (0 without a sun). A panorama's
## u of a direction d is atan2(d.x, -d.z) / TAU + 0.5 (checked against a render of the scan's sun).
static func panorama_yaw(info: Dictionary, sun: DirectionalLight3D) -> float:
	if sun == null:
		return 0.0
	var to_sun := sun.global_transform.basis.z if sun.is_inside_tree() else sun.transform.basis.z
	var u_world := atan2(to_sun.x, -to_sun.z) / TAU + 0.5
	var u_scan := float(info.get("sun_azimuth_deg", 0.0)) / 360.0
	return wrapf((u_scan - u_world) * TAU, -PI, PI)


## The scan's horizon colour at its energy (sRGB, for the depth fog).
static func horizon_color(info: Dictionary) -> Color:
	var h: Array = info.get("horizon_rgb", [0.5, 0.5, 0.5])
	var e := float(info.get("energy", 1.0))
	return Color(float(h[0]) * e, float(h[1]) * e, float(h[2]) * e).linear_to_srgb()


## The scene's own values, read once (the first apply) and kept on the object.
static func _base(o: Object, now: Dictionary) -> Dictionary:
	if not o.has_meta(META_BASE):
		o.set_meta(META_BASE, now)
	return o.get_meta(META_BASE) as Dictionary


## DESK1: what only the Forward+ renderer has, from a render preset (its desktop block already laid over it, see
## LevelRoot.desktop_preset): `ssao` (the ambient occlusion's intensity; 0 or absent: off), `ssao_radius` (m),
## `ssil` (screen-space indirect light's intensity; 0 or absent: off), `sun_bias` and `sun_normal_bias` (the
## sun's shadow biases: Forward+'s acne at a giant's long shadow reach). Returns what it set.
static func apply_full(env: Environment, sun: DirectionalLight3D, preset: Dictionary) -> Dictionary:
	var out := {}
	if env != null:
		var ao := float(preset.get("ssao", 0.0))
		env.ssao_enabled = ao > 0.0
		if ao > 0.0:
			env.ssao_intensity = ao
			env.ssao_radius = float(preset.get("ssao_radius", 1.0))
		out["ssao"] = ao
		var il := float(preset.get("ssil", 0.0))
		env.ssil_enabled = il > 0.0
		if il > 0.0:
			env.ssil_intensity = il
		out["ssil"] = il
	if sun != null:
		if preset.has("sun_bias"):
			sun.shadow_bias = float(preset.sun_bias)
		if preset.has("sun_normal_bias"):
			sun.shadow_normal_bias = float(preset.sun_normal_bias)
		out["sun_bias"] = sun.shadow_bias
		out["sun_normal_bias"] = sun.shadow_normal_bias
	return out


## The daylight sky for a level whose background (and fog) is `horizon`, its upper half warmed by `warm` (0 to 1): one
## per colour and warmth, shared.
static var _skies := {}


static func sky_for(horizon: Color, warm := 0.0) -> Sky:
	var key := horizon.to_html() + ("" if warm == 0.0 else "/%.3f" % warm)
	if _skies.has(key):
		return _skies[key] as Sky
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = SKY_TOP.lerp(WARM_SKY, warm)
	mat.sky_horizon_color = SKY_HORIZON.lerp(horizon, 0.5).lerp(WARM_SKY, warm * 0.6)
	mat.sky_curve = 0.12
	mat.ground_bottom_color = GROUND_BOTTOM
	mat.ground_horizon_color = GROUND_HORIZON
	mat.ground_curve = 0.06
	mat.sun_angle_max = 20.0
	mat.sun_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_skies[key] = sky
	return sky
