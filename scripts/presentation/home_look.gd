class_name HomeLook
extends Node
## HOME2 (docs/systems/HOME2.md): the light of the giant's home. While he stands in his castle above the clouds the
## level's daylight turns to a low golden evening: the dusk sky scan behind and over him (its radiance made once and
## shared, as LevelLight's), the sun dropped low in the west so it pours in through his gate down the hall and lays
## the columns' long shadows over the floor, its light warm gold; the sky's fill a little lower, so the shade under
## the columns and walls reads and the hearth and the trophies' gold glow in it. Going back down puts the level's own
## light back exactly as it was. Presentation only: nothing in the simulation reads it, it costs nothing per frame
## (set_home() is called on arrival and on leaving), and with the setting off the home keeps the world's daylight.

const SETTING := "home_evening_light"
const TEXT := "Golden evening light in your home above the clouds"
## The evening sun: from the west-north-west, low, so it shines in through the west gate down the hall (+x) and a
## little across it toward the south row (-z), lighting its plinths' faces.
const SUN_DIR := Vector3(0.88, 0.0, -0.47)
const SUN_ELEVATION_DEG := 21.0
const SUN_COLOR := Color(1.0, 0.76, 0.5)
const SUN_SHARE := 0.95
## The sky's fill, as a share of the level's (the shade reads; the dusk scan is brighter than the day's at its rim).
const AMBIENT_SHARE := 0.5
const EXPOSURE_SHARE := 0.88
const SATURATION := 1.22
const PANORAMA := "dusk"
## The dusk scan's brightness here (its own is a sunset's glare; the sky over the hall is a calmer gold).
const PANORAMA_K := 0.62

var active := false
var _base := {}
var _env: Environment = null
var _sun: DirectionalLight3D = null


func _ready() -> void:
	name = "HomeLook"
	if not Settings.changed.is_connected(_on_setting):
		Settings.changed.connect(_on_setting)


func _exit_tree() -> void:
	set_home(false)


static func enabled() -> bool:
	return bool(Settings.get_value(SETTING))


## Turns the evening light on (he is home) or puts the level's light back. True when it changed anything.
func set_home(on: bool) -> bool:
	on = on and enabled()
	if on == active:
		return false
	if on:
		return _apply()
	_restore()
	return true


func _level() -> Node:
	var n := get_parent()
	while n != null:
		if n.has_method("world_environment") and n.has_method("sun_light"):
			return n
		n = n.get_parent()
	return null


func _apply() -> bool:
	var level := _level()
	if level == null:
		return false
	var we := level.call("world_environment") as WorldEnvironment
	_env = we.environment if we != null else null
	_sun = level.call("sun_light") as DirectionalLight3D
	if _env == null and _sun == null:
		return false
	_base = {}
	if _env != null:
		_base.merge({"sky": _env.sky, "bg": _env.background_mode, "sky_rot": _env.sky_rotation,
			"amb_e": _env.ambient_light_energy, "exp": _env.tonemap_exposure, "fog_col": _env.fog_light_color,
			"adj": _env.adjustment_enabled, "sat": _env.adjustment_saturation})
	if _sun != null:
		_base.merge({"sun_basis": _sun.global_transform.basis, "sun_e": _sun.light_energy, "sun_c": _sun.light_color})
		var el := deg_to_rad(SUN_ELEVATION_DEG)
		var shine := (SUN_DIR.normalized() * cos(el) + Vector3.DOWN * sin(el)).normalized()
		var t := _sun.global_transform
		t.basis = Basis.looking_at(shine, Vector3.UP)
		_sun.global_transform = t
		_sun.light_energy = float(_base.sun_e) * SUN_SHARE
		_sun.light_color = SUN_COLOR
	if _env != null:
		var info := LevelLight.panorama_info(PANORAMA)
		if not info.is_empty() and _env.background_mode == Environment.BG_SKY:
			_env.sky = LevelLight.panorama_sky(PANORAMA, PANORAMA_K)
			_env.sky_rotation = Vector3(0.0, LevelLight.panorama_yaw(info, _sun), 0.0)
			_env.fog_light_color = LevelLight.horizon_color(info).lerp(Color(1.0, 0.78, 0.55), 0.35)
		_env.ambient_light_energy = float(_base.amb_e) * AMBIENT_SHARE
		_env.tonemap_exposure = float(_base.exp) * EXPOSURE_SHARE
		_env.adjustment_enabled = true
		_env.adjustment_saturation = maxf(float(_base.sat), SATURATION) if bool(_base.adj) else SATURATION
	active = true
	return true


func _restore() -> void:
	if not active:
		return
	active = false
	if _sun != null and is_instance_valid(_sun) and _base.has("sun_basis"):
		var t := _sun.global_transform
		t.basis = _base.sun_basis as Basis
		_sun.global_transform = t
		_sun.light_energy = float(_base.sun_e)
		_sun.light_color = _base.sun_c as Color
	if _env != null and _base.has("amb_e"):
		_env.sky = _base.sky as Sky
		_env.background_mode = int(_base.bg) as Environment.BGMode
		_env.sky_rotation = _base.sky_rot as Vector3
		_env.ambient_light_energy = float(_base.amb_e)
		_env.tonemap_exposure = float(_base.exp)
		_env.fog_light_color = _base.fog_col as Color
		_env.adjustment_enabled = bool(_base.adj)
		_env.adjustment_saturation = float(_base.sat)
	_base = {}


## A graphics change re-applies the level's light (LevelRoot.apply_graphics, connected before this): the level's own
## light is put back first and taken again as the new base; the setting itself turns the evening on or off at once.
func _on_setting(key: String) -> void:
	if key == SETTING:
		if not enabled():
			_restore()
		elif get_parent() != null and get_parent().has_method("at_home") and bool(get_parent().call("at_home")):
			_apply()
		return
	if active and (key == "graphics_quality" or key == Settings.GRAPHICS_WEB_KEY or DisplaySettings.LEVEL_KEYS.has(key)):
		_restore()
		var level := _level()
		if level != null and level.has_method("apply_graphics"):
			level.call("apply_graphics")
		_apply()
