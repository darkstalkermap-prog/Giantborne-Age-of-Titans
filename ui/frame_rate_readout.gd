class_name FrameRateReadout
extends CanvasLayer
## FPS1 (the owner: the web build plays "a little choppy"): the setting "Show frame rate" (Settings "show_frame_rate",
## off by default; the Settings page's row under "Graphics preset") shows a small readout in the bottom-right corner
## of every screen - play, the pause menu, the map, the other menus, the title:
##     60 FPS  slowest 22 ms
## - the frames drawn per second over the last half second, and (smaller) the slowest single frame of the last two
## seconds. It is white (the HUD's text colour) at FINE_FPS or more, yellow below FINE_FPS and red below BAD_FPS; the
## colour follows the number shown. A faint dark box and the HUD's drop shadow keep it readable on sky and on ground.
##
## The times are the real frame times: _process's delta (each drawn frame), not the simulation's fixed 60 Hz tick.
## Main makes one (scripts/main.gd), so it is there on every screen. It draws on its own canvas layer, LAYER, above
## the game's UI (Main's layer 10) and the beanstalk's fade (90). The bottom-right corner is free of every HUD panel,
## the menus' footer line and the full-screen frames at every supported size (tests/integration/test_fps1_frame_rate.gd).
##
## Cost: while the setting is off the readout is hidden and does not process at all. While it is on, each frame adds
## one to a count, adds the frame's time to a sum and keeps the larger of two numbers; only twice a second
## (REFRESH_S) are the two texts made (describe) and set.

const SETTING := "show_frame_rate"
## Above the game's UI (Main's layer 10) and the beanstalk's fade (90), so no screen covers it.
const LAYER := 100
## How often the text changes; the frames per second are counted over this long.
const REFRESH_S := 0.5
## The slowest frame shown is the slowest of the last HALVES half seconds (two seconds).
const HALVES := 4
## White at FINE_FPS frames per second or more, yellow below it, red below BAD_FPS.
const FINE_FPS := 55
const BAD_FPS := 30
const YELLOW := Color(1.0, 0.86, 0.30)
## The text's colour for each tier of describe(): fine (the HUD's text colour), yellow, red.
const COLORS := [UiKit.TEXT, YELLOW, UiKit.BAD]
## The two texts' sizes (px on a 720 px tall screen).
const RATE_PX := 16
const SLOWEST_PX := 12
## The faint box behind the text.
const BACK := Color(0.0, 0.0, 0.0, 0.45)
## The box's gap to the screen's right and bottom edges (px). With the box this low it stays under the full-screen
## frames (PlayerScreen.BOTTOM: the bottom 34 px are theirs to leave free).
const RIGHT := 10.0
const BOTTOM := 4.0
## What the readout says until its first half second is counted.
const WAITING := "-- FPS"

var _box: PanelContainer
var _rate: Label
var _slowest_text: Label
var _frames := 0          ## the frames drawn in this half second
var _seconds := 0.0       ## how long this half second has lasted so far
## The slowest frame (in seconds) of each of the last HALVES half seconds; [0] is this one.
var _slowest := PackedFloat64Array()


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS   # it counts while the game is paused too (the menus)
	_box = HudKit.panel(BACK, false)          # rectangles under the text (HudKit's rules)
	var back := _box.get_theme_stylebox("panel")
	back.content_margin_left = 6
	back.content_margin_right = 6
	back.content_margin_top = 1
	back.content_margin_bottom = 1
	_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # it grows left and up from the corner
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_left = -RIGHT
	_box.offset_right = -RIGHT
	_box.offset_top = -BOTTOM
	_box.offset_bottom = -BOTTOM
	add_child(_box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE   # it never takes a click
	row.add_theme_constant_override("separation", 6)
	_box.add_child(row)
	_rate = HudKit.label(WAITING, RATE_PX)
	_rate.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	row.add_child(_rate)
	_slowest_text = HudKit.label("", SLOWEST_PX)
	_slowest_text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	row.add_child(_slowest_text)
	_slowest.resize(HALVES)
	Settings.changed.connect(_on_setting)
	_apply()


func _on_setting(key: String) -> void:
	if key == SETTING:
		_apply()


## On: shown and counting from a fresh start. Off: hidden, and _process is not called at all.
func _apply() -> void:
	var on := bool(Settings.get_value(SETTING))
	visible = on
	set_process(on)
	_frames = 0
	_seconds = 0.0
	_slowest.fill(0.0)
	_rate.text = WAITING
	_slowest_text.text = ""
	_set_color(UiKit.TEXT)


## Each drawn frame (only while the setting is on): a count, a sum and a maximum; the text twice a second.
func _process(delta: float) -> void:
	_frames += 1
	_seconds += delta
	_slowest[0] = maxf(_slowest[0], delta)
	if _seconds >= REFRESH_S:
		_show()


## Shows the half second just counted, then starts the next one (the oldest half second leaves the two seconds).
func _show() -> void:
	var worst := 0.0
	for s in _slowest:
		worst = maxf(worst, s)
	var d := describe(_frames, _seconds, worst)
	_rate.text = str(d.rate)
	_slowest_text.text = str(d.slowest)
	_set_color(COLORS[int(d.tier)])
	_frames = 0
	_seconds = 0.0
	for i in range(HALVES - 1, 0, -1):
		_slowest[i] = _slowest[i - 1]
	_slowest[0] = 0.0


func _set_color(color: Color) -> void:
	HudKit.set_font_color(_rate, color)
	HudKit.set_font_color(_slowest_text, color)


## What the readout says (pure): `frames` frames were drawn in `seconds` seconds, and the slowest single frame of the
## last two seconds took `slowest_s` seconds. {"rate": "60 FPS", "slowest": "slowest 22 ms", "tier": 0, 1 or 2}.
static func describe(frames: int, seconds: float, slowest_s: float) -> Dictionary:
	var fps := roundi(frames / seconds) if seconds > 0.0 else 0
	return {"rate": "%d FPS" % fps, "slowest": "slowest %d ms" % roundi(slowest_s * 1000.0), "tier": tier(fps)}


## The colour tier of a frame rate (an index into COLORS): 0 fine, 1 yellow (below FINE_FPS), 2 red (below BAD_FPS).
static func tier(fps: int) -> int:
	if fps < BAD_FPS:
		return 2
	if fps < FINE_FPS:
		return 1
	return 0
