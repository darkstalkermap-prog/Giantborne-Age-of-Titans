class_name DisplaySettings
extends RefCounted
## DESK2: the desktop build's display settings (docs/DESKTOP_BUILD.md). The Web build has none of them (the browser
## owns the window, its frame pacing and the canvas), so its settings page shows no Display rows and apply() does
## nothing there. Saved like every setting (Settings.DEFAULTS, RANGES, ENUMS):
##   window_mode        "windowed" | "fullscreen" (borderless, the whole screen)
##   vsync              on: frames wait for the screen's refresh (no tearing); off: as fast as the limit allows
##   max_fps            "0" (none) | "30" | "60" | "120" | "144" (Engine.max_fps)
##   render_scale       0.5 .. 1.0: the 3D view's resolution under the window's (the UI stays sharp); on Forward+
##                      below 1.0 it is upscaled with AMD FSR 1, else bilinear (LevelRoot._apply_3d_scale)
##   shadow_detail      "normal" (2048 px sun shadows) | "high" (4096; the desktop renderer's default)
##   ambient_occlusion  on: the soft shade in creases and under things (Forward+ only: LevelLight.apply_full)
## Window, vsync and the frame limit are applied here (Settings._ready and on change); the 3D scale, the shadow size
## and the ambient occlusion by the level (LevelRoot.apply_graphics, which listens for these keys too).

const WINDOW_MODES := ["windowed", "fullscreen"]
const FPS_LIMITS := ["0", "30", "60", "120", "144"]
const SHADOW_DETAILS := ["normal", "high"]
const SHADOW_SIZE := {"normal": 2048, "high": 4096}
const RENDER_SCALE_RANGE := [0.5, 1.0]
## The keys the window applies itself.
const WINDOW_KEYS := ["window_mode", "vsync", "max_fps"]
## The keys a level applies (LevelRoot re-applies its graphics when one changes).
const LEVEL_KEYS := ["render_scale", "shadow_detail", "ambient_occlusion"]


## True where the rows exist and take effect: a desktop game (not the Web build).
static func available() -> bool:
	return not OS.has_feature("web")


## 1 when the command line turned vsync off before the settings were applied (-1: not looked yet).
static var _vsync_forced_off := -1


## Applies the window keys (`key` one of them, or "" for all): nothing on the Web or without a real display.
static func apply(key := "") -> void:
	if not available() or DisplayServer.get_name() == "headless":
		return
	if key == "" or key == "window_mode":
		var full := str(Settings.get_value("window_mode")) == "fullscreen"
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want and not (not full
				and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED):
			DisplayServer.window_set_mode(want)
	if _vsync_forced_off < 0:
		# Godot's own --disable-vsync (for measuring) leaves vsync off at start where the project turns it on: it wins
		_vsync_forced_off = 1 if DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED 			and int(ProjectSettings.get_setting("display/window/vsync/vsync_mode", 1)) != DisplayServer.VSYNC_DISABLED else 0
	if (key == "" or key == "vsync") and _vsync_forced_off == 0:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(Settings.get_value("vsync"))
			else DisplayServer.VSYNC_DISABLED)
	if key == "" or key == "max_fps":
		Engine.max_fps = fps_limit(str(Settings.get_value("max_fps")))


## The frame limit of a saved value (0 = none; an unknown value = none).
static func fps_limit(v: String) -> int:
	return int(v) if FPS_LIMITS.has(v) else 0


## The 3D view's scale the setting asks for (1.0 on the Web: the level's own cap rules there).
static func render_scale() -> float:
	if not available():
		return 1.0
	return clampf(float(Settings.get_value("render_scale")), RENDER_SCALE_RANGE[0], RENDER_SCALE_RANGE[1])


## The sun's shadow map size the setting asks for.
static func shadow_size() -> int:
	return int(SHADOW_SIZE.get(str(Settings.get_value("shadow_detail")), 4096))


## Whether ambient occlusion is wanted (a preset's ssao is used only then).
static func ambient_occlusion() -> bool:
	return bool(Settings.get_value("ambient_occlusion"))
