class_name AdaptiveQuality
extends Node
## PERF3: the picture eases off when the game keeps running slowly (Settings "adaptive_quality", on by default). Made by
## LevelRoot (RUNTIME_NODES) in the Valley and the world. It times the frames of play (wall clock, between two process
## frames: the web build draws on the same thread, so this is the whole frame) in windows of WINDOW_S; a window's
## median slower than SLOW_MS (under 24 frames a second) for SLOW_WINDOWS windows in a row takes the 3D view's
## resolution one step of SCALES down (LevelRoot.set_adaptive: the preset's own scale times it; the text and the HUD
## stay sharp). A step that does not make the frames faster (the next window's median not GAIN under the one before
## it: the frames are slow for another reason, the scripts or the draw calls) is taken back and no step is tried again
## until the level changes or the setting is switched. After UP_WINDOWS fast windows in a row (median under FAST_MS)
## the last step is undone; one undone and slow again within RETRY_S waits twice as long before it is tried again.
## (The sun's shadows are left alone: switching them off in play made every visible material's programs again - a
## 3.4 s frame in the Web build on a software GPU.)
## PERF4 (the owner's report from a town: 24-38 frames a second with 80-240 draw calls): fewer pixels cannot help a
## frame held up by the game's own work. Each frame's logic - from the first physics tick (or the first process
## callback) to the last process callback (LogicMarks; the drawing comes after it, on the same thread in the browser)
## - is timed beside the whole frame. A slow window whose median logic is CPU_SHARE of its median frame or more is
## CPU-bound: no step is taken for it, and any step already taken is undone at once (back to the player's chosen
## picture). The windows judged CPU-bound are counted (cpu_bound_windows) and noted in the frame recorder.
## Paused frames, the loading screen and a hidden or unfocused window are not timed, nor the first START_S after the
## level starts (its shaders and streaming). Headless runs never step (no picture; `force_for_tests`). Off: the full
## picture of the preset at once.

const SETTING := "adaptive_quality"
## Settings > Advanced row text.
const TEXT := "Lower the 3D resolution while the game runs slowly (the text stays sharp)"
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
## PERF4: a slow window whose median logic is at least this share of its median frame is CPU-bound.
const CPU_SHARE := 0.6
## PERF4: this node's process callback runs after every other (the end of the frame's logic).
const LAST_PRIORITY := 1000000

## Tests: step without a display.
static var force_for_tests := false

## The resolution step (index into SCALES).
var scale_step := 0
## True once a step did not help this level (no more are tried).
var useless := false

var _frames := PackedFloat32Array()
var _window_t := 0.0
var _last_us := 0
var _played_s := 0.0
var _slow := 0
var _fast := 0
var _up_windows := UP_WINDOWS
var _trial := {}            # the step being judged: {"kind", "before_ms"}
var _undone_at := -1.0      # _played_s when a step was last undone (a slow window soon after it doubles the wait)
## PERF4: the windows judged CPU-bound this level, and whether the last one was.
var cpu_bound_windows := 0
var cpu_bound := false
var _logic := PackedFloat32Array()
var _marks: LogicMarks = null


## PERF4: marks where the frame's logic begins - the first physics tick of the frame, else the first process callback.
class LogicMarks extends Node:
	var start_us := 0

	func _ready() -> void:
		process_priority = -LAST_PRIORITY
		process_physics_priority = -LAST_PRIORITY

	func _physics_process(_delta: float) -> void:
		if start_us == 0:
			start_us = Time.get_ticks_usec()

	func _process(_delta: float) -> void:
		if start_us == 0:
			start_us = Time.get_ticks_usec()


func _ready() -> void:
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	process_priority = LAST_PRIORITY
	_marks = LogicMarks.new()
	_marks.name = "LogicMarks"
	add_child(_marks)


func enabled() -> bool:
	return bool(Settings.get_value(SETTING)) and (force_for_tests or DisplayServer.get_name() != "headless")


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := float(now - _last_us) / 1000.0
	_last_us = now
	var logic := -1.0
	if _marks != null:
		if _marks.start_us > 0:
			logic = float(now - _marks.start_us) / 1000.0
		_marks.start_us = 0
	if not enabled() or not _timing_now():
		return
	if ms <= 0.0 or ms > MAX_FRAME_MS:
		return
	add_frame(ms, logic)


## Times one frame of `ms` (tests feed it directly), `logic_ms` of it the game's logic (< 0: not known); a full
## window is judged.
func add_frame(ms: float, logic_ms := -1.0) -> void:
	_played_s += ms / 1000.0
	if _played_s < START_S:
		return
	_frames.append(ms)
	if logic_ms >= 0.0:
		_logic.append(logic_ms)
	_window_t += ms / 1000.0
	if _window_t >= WINDOW_S:
		var sorted := _frames.duplicate()
		sorted.sort()
		var median := sorted[sorted.size() / 2]
		var logic_median := -1.0
		if _logic.size() * 2 >= _frames.size():
			var ls := _logic.duplicate()
			ls.sort()
			logic_median = ls[ls.size() / 2]
		_frames.clear()
		_logic.clear()
		_window_t = 0.0
		judge(median, logic_median)


## PERF4: whether a window of median frame `median` and median logic `logic_median` (ms; < 0: not known) was held up
## by the game's own work rather than the drawing.
static func is_cpu_bound(median: float, logic_median: float) -> bool:
	return logic_median >= 0.0 and median > 0.0 and logic_median >= CPU_SHARE * median


## One window's median frame (ms) and median logic (ms; < 0: not known): a step down, a step judged, a step undone,
## or nothing. PERF4: a slow CPU-bound window takes no step and undoes any taken (the player's picture back).
func judge(median: float, logic_median := -1.0) -> void:
	cpu_bound = median > SLOW_MS and is_cpu_bound(median, logic_median)
	if cpu_bound:
		cpu_bound_windows += 1
		_slow = 0
		_fast = 0
		_trial = {}
		if scale_step > 0:
			scale_step = 0
			FrameRecorder.note("adaptive_quality", "CPU-bound (logic %.1f of %.1f ms): the full picture back" % [
				logic_median, median])
			_apply()
		elif cpu_bound_windows == 1:
			FrameRecorder.note("adaptive_quality", "CPU-bound (logic %.1f of %.1f ms): the picture kept" % [
				logic_median, median])
		return
	if not _trial.is_empty():
		if median > float(_trial.before_ms) * GAIN:
			useless = true
			_step_up()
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
		if _fast >= _up_windows and scale_step > 0:
			_fast = 0
			_step_up()
			_undone_at = _played_s
	else:
		_slow = 0
		_fast = 0


func _step_down(median: float) -> void:
	if useless or scale_step >= SCALES.size() - 1:
		return
	scale_step += 1
	_trial = {"before_ms": median}
	_apply()


func _step_up() -> void:
	scale_step = maxi(scale_step - 1, 0)
	_apply()


## Back to the preset's full picture, nothing learnt (the setting switched, a new level).
func reset() -> void:
	scale_step = 0
	useless = false
	cpu_bound = false
	cpu_bound_windows = 0
	_logic.clear()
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
	FrameRecorder.note("adaptive_quality", "3D scale %.2f" % scale())   # (a report's frames say why)
	var root := get_parent() as LevelRoot
	if root != null:
		root.set_adaptive(scale(), true)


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
