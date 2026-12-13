extends HudWidget
## The XP bar (plan §2.10.1; P12): bottom-left, (16..340, -166..-152), just above the resource
## panel. A thin bar filled with the XP earned inside the current level, and the line
## "Lv 3  120 / 200 XP" ("Lv 20  MAX" at the level cap). For a moment after each gain it adds
## "+60" to the line. Reads player.progression; hidden when the giant has no progression component.
## OPEN1: with the clean HUD (Hud.clean()) the bar shows "Lv 3" without the numbers and fades with the resource
## bars (Hud.bars_alpha()); visible_text() still gives the whole line.

const GAIN_SHOW_S := 2.0

var _bar: ProgressBar
var _label: Label
var _text := ""
var _gain := 0
var _gain_left := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar = HudKit.bar(Color(0.86, 0.74, 0.30), 14)
	_bar.anchor_top = 1.0
	_bar.anchor_bottom = 1.0
	_bar.offset_left = 16
	_bar.offset_right = 340
	_bar.offset_top = -166
	_bar.offset_bottom = -152
	add_child(_bar)
	_label = HudKit.label("", HudKit.SMALL)
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.offset_left = 6
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_bar.add_child(_label)
	_bar.visible = false
	Events.xp_gained.connect(_on_xp_gained)


## "Lv 3  120 / 200 XP" for a level and its progress ([into, needed]; needed 0 = the cap).
static func bar_text(level: int, progress: Array) -> String:
	if int(progress[1]) <= 0:
		return "Lv %d  MAX" % level
	return "Lv %d  %d / %d XP" % [level, int(progress[0]), int(progress[1])]


## The fill (0..1) of the bar for a level's progress.
static func fill_for(progress: Array) -> float:
	var needed := int(progress[1])
	return 1.0 if needed <= 0 else clampf(float(progress[0]) / float(needed), 0.0, 1.0)


## What the bar shows now ("" while hidden).
func visible_text() -> String:
	return _text if _bar != null and _bar.visible else ""


func _on_xp_gained(_tick: int, amount: int, _source: String, _total: int) -> void:
	_gain = _gain + amount if _gain_left > 0.0 else amount
	_gain_left = GAIN_SHOW_S


func _process(delta: float) -> void:
	var p := player()
	var prog: Variant = p.progression if p != null else null
	if prog == null:
		_bar.visible = false
		_text = ""
		_seen = []
		return
	_bar.visible = true
	var gaining := _gain_left > 0.0
	if gaining:
		_gain_left -= minf(delta, 0.1)
	var is_clean := Hud.clean()
	# PERF6: the bar and its words are worked out again only when what they show changed
	var seen := [int(prog.level), int(prog.xp), gaining, _gain, is_clean, GameData.revision]
	if seen != _seen:
		_seen = seen
		var progress: Array = prog.level_progress()
		_bar.value = fill_for(progress)
		_text = bar_text(int(prog.level), progress)
		if gaining:
			_text += "   +%d" % _gain
		_label.text = ("Lv %d" % int(prog.level)) if is_clean else _text
	_bar.modulate.a = hud.bars_alpha() if is_clean and hud != null else 1.0


## PERF6: what the bar and its words were last worked out from (level, xp, the gain shown, the HUD style, the data).
var _seen: Array = []


func layout_controls() -> Dictionary:
	return {"xp_bar": _bar}
