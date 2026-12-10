extends HudWidget
## FEATS1 (docs/systems/FEATS1.md): the giant feats on the HUD (GiantFeat).
##   * The start: the feat's one plain line ("Throw boulders at the old towers!") large across the upper middle for
##     LINE_S, then fading.
##   * While it runs: a small panel at the top centre, under the compass - the feat's name, its counter ("Towers 3",
##     "Smashed 5 of 8") and the seconds left, the counter flashing gold when it goes up.
##   * The end: a result card in the middle of the upper screen for CARD_S - the feat's name, the score, the best
##     (or NEW BEST!) and the reward ("+190 XP  +1 Iron Ingot") - then fading. Nothing to press; play goes on.
## It reads GiantFeat's statics (active, started_serial, result_serial), so a start or a result is shown once. An
## overlay: it reports no layout region. Read API: visible_text(), run_text(), card_text().

const LINE_S := 2.6
const CARD_S := 6.0
const FADE_S := 0.6
const MAX_FRAME_S := 0.1
const RUN_TOP := 40.0
const GOLD := Color(1.0, 0.84, 0.42)
const PALE := Color(0.95, 0.93, 0.88)

var _line: Label
var _line_left := 0.0
var _run: PanelContainer
var _run_title: Label
var _run_count: Label
var _run_time: Label
var _card: PanelContainer
var _card_title: Label
var _card_score: Label
var _card_best: Label
var _card_reward: Label
var _card_left := 0.0
var _seen_start := 0
var _seen_result := 0
var _last_count := ""
var _flash := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_seen_start = GiantFeat.started_serial
	_seen_result = GiantFeat.result_serial
	_line = HudKit.label("", HudKit.TITLE, GOLD, HudKit.Z_OVERLAY_TEXT)
	HudKit.set_font_size(_line, 34)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.anchor_left = 0.0
	_line.anchor_right = 1.0
	_line.anchor_top = 0.27
	_line.anchor_bottom = 0.27
	_line.offset_bottom = 44
	_line.visible = false
	add_child(_line)
	_build_run()
	_build_card()


func _build_run() -> void:
	_run = HudKit.panel(Color(0.04, 0.045, 0.06, 0.78))
	_run.anchor_left = 0.5
	_run.anchor_right = 0.5
	_run.offset_left = -170
	_run.offset_right = 170
	_run.offset_top = RUN_TOP
	_run.visible = false
	add_child(_run)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	_run.add_child(v)
	_run_title = HudKit.label("", HudKit.SMALL, GOLD)
	_run_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_run_title)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	_run_count = HudKit.label("", HudKit.TITLE, PALE)
	row.add_child(_run_count)
	_run_time = HudKit.label("", HudKit.TITLE, PALE)
	row.add_child(_run_time)


func _build_card() -> void:
	_card = HudKit.panel(Color(0.04, 0.045, 0.06, 0.86))
	HudKit.set_z(_card, HudKit.Z_OVERLAY)   # over the world's place labels (their text shares the text layers)
	_card.anchor_left = 0.5
	_card.anchor_right = 0.5
	_card.anchor_top = 0.33   # (under GROW1's "LEVEL 7!" banner, which a reward's XP may bring)
	_card.anchor_bottom = 0.33
	_card.offset_left = -230
	_card.offset_right = 230
	_card.visible = false
	add_child(_card)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 4)
	_card.add_child(v)
	_card_title = HudKit.label("", HudKit.TITLE, GOLD, HudKit.Z_OVERLAY_TEXT)
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_title)
	_card_score = HudKit.label("", HudKit.BIG, PALE, HudKit.Z_OVERLAY_TEXT)
	_card_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_score)
	_card_best = HudKit.label("", HudKit.BIG, GOLD, HudKit.Z_OVERLAY_TEXT)
	_card_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_best)
	_card_reward = HudKit.label("", HudKit.BIG, UiKit.GOOD, HudKit.Z_OVERLAY_TEXT)
	_card_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_card_reward)


## The run panel's words for feat `f`: [name, counter, time] ("BOULDER TOSS", "Towers 3", "0:27").
static func run_words(f: GiantFeat) -> PackedStringArray:
	var left := ceili(f.time_left())
	return PackedStringArray([GiantFeat.title_of(f.kind).to_upper(), f.counter_text(),
		"%d:%02d" % [left / 60, left % 60]])


func _process(delta: float) -> void:
	var dt := minf(delta, MAX_FRAME_S)
	if GiantFeat.started_serial != _seen_start:
		_seen_start = GiantFeat.started_serial
		_line.text = GiantFeat.started_line
		_line_left = LINE_S + FADE_S
		_line.modulate.a = 1.0
		_line.visible = true
		_card_left = 0.0
		_card.visible = false
	if GiantFeat.result_serial != _seen_result:
		_seen_result = GiantFeat.result_serial
		show_result(GiantFeat.last_result)
	if _line_left > 0.0:
		_line_left = HudWidget.fade_step(_line, _line_left, dt, FADE_S, MAX_FRAME_S)
	if _card_left > 0.0:
		_card_left = HudWidget.fade_step(_card, _card_left, dt, FADE_S, MAX_FRAME_S)
	var f := GiantFeat.active
	if f == null or not is_instance_valid(f) or not f.running:
		_run.visible = false
		_last_count = ""
		return
	var w := run_words(f)
	_run_title.text = w[0]
	if w[1] != _last_count:
		if _last_count != "":
			_flash = 0.5
		_last_count = w[1]
		_run_count.text = w[1]
	_run_time.text = w[2]
	_flash = maxf(0.0, _flash - dt)
	HudKit.set_font_color(_run_count, GOLD if _flash > 0.0 else PALE)
	HudKit.set_font_color(_run_time, Color(1.0, 0.55, 0.4) if f.time_left() <= 5.0 else PALE)
	_run.visible = true


## Shows the result card of `r` (a GiantFeat.finish() result) now.
func show_result(r: Dictionary) -> void:
	if r.is_empty():
		return
	var lines := GiantFeat.result_lines(r)
	_card_title.text = lines[0]
	_card_score.text = lines[1]
	_card_best.text = lines[2]
	_card_best.visible = lines[2] != ""
	_card_reward.text = lines[3]
	_card_reward.visible = lines[3] != ""
	_card_left = CARD_S + FADE_S
	_card.modulate.a = 1.0
	_card.visible = true
	_line.visible = false
	_line_left = 0.0


func run_text() -> String:
	return "%s %s %s" % [_run_title.text, _run_count.text, _run_time.text] if _run.visible else ""


func card_text() -> String:
	if not _card.visible:
		return ""
	return "\n".join([_card_title.text, _card_score.text, _card_best.text, _card_reward.text])


func visible_text() -> String:
	var parts: PackedStringArray = []
	if _line.visible:
		parts.append(_line.text)
	if _run.visible:
		parts.append(run_text())
	if _card.visible:
		parts.append(card_text())
	return "\n".join(parts)
