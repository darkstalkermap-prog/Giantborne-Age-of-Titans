class_name AdaptiveQuality
extends Node
## PERF3: the picture eases off when the game keeps running slowly (Settings "adaptive_quality", on by default). Made by
## LevelRoot (RUNTIME_NODES) in the Valley and the world. It times the frames of play (wall clock, between two process
## frames: the web build draws on the same thread, so this is the whole frame) in windows of WINDOW_S; a window's
## median slower than SLOW_MS (under 24 frames a second) for SLOW_WINDOWS windows in a row takes one step down:
##   * the 3D view's resolution, a step of SCALES at a time (LevelRoot.set_adaptive: the preset's own scale times it;
##     the text and the HUD stay sharp), then
##   * the sun's shadows off (the shadow pass draws the near scenery a second time).
## A step that does not make the frames faster (the next window's median not GAIN under the one before it: the frames
## are slow for another reason, the scripts or the draw calls) is taken back and that kind of step is not tried again
## until the level changes or the setting is switched. After UP_WINDOWS fast windows in a row (median under FAST_MS)
## the last step is undone; one undone and slow again within RETRY_S waits twice as long before it is tried again.
## Paused frames, the loading screen and a hidden or unfocused window are not timed, nor the first START_S after the
## level starts (its shaders and streaming). Headless runs never step (no picture; `force_for_tests`). Off: the full
## picture of the preset at once.

const SETTING := "adaptive_quality"
## Settings > Advanced row text.
const TEXT := "Lower the 3D resolution, then the shadows, while the game runs slowly"
## The 3D view's share of the preset's resolution at each step.
const SCALES := [1.0, 0.85, 0.72, 0.6]
const WINDOW_S := 2.0
## A window's median frame (ms) slower than this is slow (24 frames a second), faster than FAST_MS fast (50).
const SLOW_MS := 41.7
const FAST_MS := 20.0
const SLOW_WINDOWS := 2
const UP_WINDOWS := 8
## A step down must bring the median to under this share of the window's before it.
const GAIN := 0.93
## A frame longer than this is not timed (a hitch, a hidden tab's frames): the medians are about steady frames.
const MAX_FRAME_MS := 250.0
const START_S := 6.0
const RETRY_S := 30.0
const MAX_UP_WINDOWS := 60

## Tests: step without a display.
static var force_for_tests := false

## The resolution step (index into SCALES) and whether the sun's shadows are on.
var scale_step := 0
var shadows := true
## The kinds of step that did not help this level ("scale", "shadows").
var useless := {}
## The steps taken, last first undone: ["scale" | "shadows", ...].
var taken: Array = []

var _frames := PackedFloat32Array()
var _window_t := 0.0
var _last_us := 0
var _played_s := 0.0
var _slow := 0
var _fast := 0
var _up_windows := UP_WINDOWS
var _trial := {}            # the step being judged: {"kind", "before_ms"}
var _undone_at := -1.0      # _played_s when a step was last undone (a slow window soon after it doubles the wait)


func _ready() -> void:
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)


func enabled() -> bool:
	return bool(Settings.get_value(SETTING)) and (force_for_tests or DisplayServer.get_name() != "headless")


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := float(now - _last_us) / 1000.0
	_last_us = now
	if not enabled() or not _timing_now():
		return
	if ms <= 0.0 or ms > MAX_FRAME_MS:
		return
	add_frame(ms)


## Times one frame of `ms` (tests feed it directly); a full window is judged.
func add_frame(ms: float) -> void:
	_played_s += ms / 1000.0
	if _played_s < START_S:
		return
	_frames.append(ms)
	_window_t += ms / 1000.0
	if _window_t >= WINDOW_S:
		var sorted := _frames.duplicate()
		sorted.sort()
		var median := sorted[sorted.size() / 2]
		_frames.clear()
		_window_t = 0.0
		judge(median)


## One window's median frame (ms): a step down, a step judged, a step undone, or nothing.
func judge(median: float) -> void:
	if not _trial.is_empty():
		var kind := str(_trial.kind)
		if median > float(_trial.before_ms) * GAIN:
			useless[kind] = true
			_undo(kind)
		_trial = {}
		_slow = 0
		_fast = 0
		return
	if median > SLOW_MS:
		_fast = 0
		_slow += 1
		if _undone_at >= 0.0 and _played_s - _undone_at < RETRY_S:
			_up_windows = mini(_up_windows * 2, MAX_UP_WINDOWS)
			_undone_at = -1.0
		if _slow >= SLOW_WINDOWS:
			_slow = 0
			_step_down(median)
	elif median < FAST_MS:
		_slow = 0
		_fast += 1
		if _fast >= _up_windows and not taken.is_empty():
			_fast = 0
			_undo(str(taken.back()))
			_undone_at = _played_s
	else:
		_slow = 0
		_fast = 0


func _step_down(median: float) -> void:
	var kind := ""
	if not useless.has("scale") and scale_step < SCALES.size() - 1:
		kind = "scale"
		scale_step += 1
	elif not useless.has("shadows") and shadows:
		kind = "shadows"
		shadows = false
	if kind == "":
		return
	taken.append(kind)
	_trial = {"kind": kind, "before_ms": median}
	_apply()


func _undo(kind: String) -> void:
	var i := taken.rfind(kind)
	if i < 0:
		return
	taken.remove_at(i)
	if kind == "scale":
		scale_step = maxi(scale_step - 1, 0)
	else:
		shadows = true
	_apply()


## Back to the preset's full picture, nothing learnt (the setting switched, a new level).
func reset() -> void:
	scale_step = 0
	shadows = true
	useless.clear()
	taken.clear()
	_trial = {}
	_slow = 0
	_fast = 0
	_up_windows = UP_WINDOWS
	_undone_at = -1.0
	_frames.clear()
	_window_t = 0.0
	_apply()


## The 3D view's share now (1: the preset's).
func scale() -> float:
	return float(SCALES[clampi(scale_step, 0, SCALES.size() - 1)])


func _apply() -> void:
	var root := get_parent() as LevelRoot
	if root != null:
		root.set_adaptive(scale(), shadows)


func _timing_now() -> bool:
	var tree := get_tree()
	if tree == null or tree.paused:
		return false
	var main := tree.current_scene
	if main != null and main.has_method("is_loading") and bool(main.call("is_loading")):
		return false
	if not DisplayServer.window_is_focused() and not force_for_tests:
		return false
	return true


func _on_settings_changed(key: String) -> void:
	if key == SETTING:
		_played_s = 0.0
		reset()
