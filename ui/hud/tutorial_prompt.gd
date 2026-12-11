extends HudWidget
## The tutorial prompt (plan §2.10.1, §3.15 design 5; P13): left-centre, (16..396, -70..70 around
## the vertical centre). The prompt the tutorial director shows now (Quests.current_tutorial()),
## its {placeholders} resolved to key or button names for the device the prompts follow (P16:
## InputBindings.last_device_is_pad - the last device used, or the "Button prompts" setting); the
## text follows a device switch at once. Hidden while no prompt is shown. Read API:
## visible_text(), shown_id().
## OPEN1: with the clean HUD (Hud.clean(), the default) the prompt is one short line in the top centre, under the
## region banner (CLEAN_TOP .. CLEAN_TOP + CLEAN_H, CLEAN_W wide), without its TIP title, in large text; a prompt
## fades out SHOW_S after it appears (FADE_S) - it stays the director's current prompt (shown_id(), visible_text())
## until its action dismisses it, and a new prompt shows at once. "HUD style: Full" keeps the left-centre box.
## GUIDE1 (the new-player audit, finding 1: 27 of 44 tips were cut at two lines): the clean HUD shows the tip's short
## form (its record's "short", 8 words or fewer; TutorialText.text_of) and the full HUD its whole text; neither is ever
## cut - the label has no line limit and the panel is as tall as its lines (_fit), up to its region (CLEAN_LINES lines
## of the clean form, FULL_MAX_H for the full box), and every shipped tip fits it on both devices (test_guide1).
## The whole text of every tip seen is in the journal's Tips (JournalScreen).

const TITLE := "TIP"
const CLEAN_TOP := 262.0
const CLEAN_H := 60.0
const CLEAN_W := 540.0
const SHOW_S := 7.0
const FADE_S := 1.0
## GUIDE1: the clean line's most lines, and the full box's width and tallest height (centred on the screen's middle).
const CLEAN_LINES := 2
## GUIDE1: the Basic setting "Show tips" (on by default; off, no tip shows - the journal's Tips still has them).
const SHOW_SETTING := "show_tips"
const FULL_W := 400.0
const FULL_MAX_H := 184.0
const LINE_SLACK := 6.0

var _panel: PanelContainer
var _title: Label
var _label: Label
var _id := ""
var _shown_for := 0.0
var _clean := false
## PERF4: the words are made again at least this often (frames) while the prompt stays.
const TEXT_FRAMES := 20
var _text_frame := 0
var _text_pad := false
var _text_clean := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = HudKit.panel(Color(0.05, 0.07, 0.09, 0.82))
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = 16
	_panel.offset_right = 16 + FULL_W
	_panel.offset_top = -70
	_panel.offset_bottom = 70
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(v)
	_title = HudKit.label(TITLE, HudKit.SMALL, Color(0.55, 0.85, 1.0))
	v.add_child(_title)
	_label = HudKit.label("", HudKit.TEXT)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(FULL_W - 32.0, 0)
	v.add_child(_label)
	_panel.visible = false
	_place(Hud.clean())


## OPEN1: the left-centre box (full) or the clean HUD's short centred line.
func _place(is_clean: bool) -> void:
	_clean = is_clean
	_title.visible = not is_clean
	HudKit.set_font_size(_label, HudKit.BIG if is_clean else HudKit.TEXT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if is_clean else HORIZONTAL_ALIGNMENT_LEFT
	_label.custom_minimum_size = Vector2(text_width(is_clean), 0)
	_label.max_lines_visible = -1   # GUIDE1: never cut; the panel fits the lines (_fit)
	if is_clean:
		_panel.anchor_left = 0.5
		_panel.anchor_right = 0.5
		_panel.anchor_top = 0.0
		_panel.anchor_bottom = 0.0
		_panel.offset_left = -CLEAN_W * 0.5
		_panel.offset_right = CLEAN_W * 0.5
		_panel.offset_top = CLEAN_TOP
		_panel.offset_bottom = CLEAN_TOP + CLEAN_H
	else:
		_panel.anchor_left = 0.0
		_panel.anchor_right = 0.0
		_panel.anchor_top = 0.5
		_panel.anchor_bottom = 0.5
		_panel.offset_left = 16
		_panel.offset_right = 16 + FULL_W
		_panel.offset_top = -70
		_panel.offset_bottom = 70
		_panel.modulate.a = 1.0
	_fit()


## GUIDE1: true while the giant is dead (the death screen's words sit where the clean tip shows).
func _dead() -> bool:
	var p := player()
	return p != null and p.entity != null and not p.entity.is_alive()


## GUIDE1: the label's wrapping width in each style.
static func text_width(is_clean: bool) -> float:
	return CLEAN_W - 24.0 if is_clean else FULL_W - 32.0


## GUIDE1: the font size of the tip's text in each style.
static func font_size(is_clean: bool) -> int:
	return HudKit.BIG if is_clean else HudKit.TEXT


## GUIDE1: the panel as tall as its lines - downward from CLEAN_TOP in the clean HUD, centred in the full one.
func _fit() -> void:
	var h := _panel.get_combined_minimum_size().y
	var top := CLEAN_TOP if _clean else -maxf(h, 60.0) * 0.5
	var bottom := CLEAN_TOP + maxf(h, CLEAN_H) if _clean else maxf(h, 60.0) * 0.5
	if not is_equal_approx(_panel.offset_top, top):
		_panel.offset_top = top
	if not is_equal_approx(_panel.offset_bottom, bottom):
		_panel.offset_bottom = bottom


## GUIDE1: the tip's region is its tallest (the clean line's CLEAN_LINES lines, the full box's FULL_MAX_H).
func layout_regions(view: Vector2) -> Dictionary:
	var r := HudWidget.anchored_rect(_panel, view)
	if _clean:
		return {"tutorial_prompt": Rect2(r.position.x, CLEAN_TOP, r.size.x, max_clean_height())}
	return {"tutorial_prompt": Rect2(r.position.x, view.y * 0.5 - FULL_MAX_H * 0.5, r.size.x, FULL_MAX_H)}


## GUIDE1: the clean panel's tallest: CLEAN_LINES lines of its font and the panel's margins.
func max_clean_height() -> float:
	var font := get_theme_font("font", "Label")
	var line := font.get_height(HudKit.BIG) if font != null else 25.0
	var sb := _panel.get_theme_stylebox("panel")
	# (+ LINE_SLACK: a pad button's glyph from a fallback font makes its line a little taller)
	return maxf(CLEAN_H, CLEAN_LINES * line + (sb.get_minimum_size().y if sb != null else 0.0) + LINE_SLACK)


func _process(delta: float) -> void:
	if Hud.clean() != _clean:
		_place(not _clean)
	# PERF4: the prompt shown is read in place (its id); its words are made and the panel fitted again only when the
	# prompt, the HUD's style or the input device changed, or every TEXT_FRAMES frames (a copy of the prompt, its words
	# and the panel's measure every frame were most of this widget's time)
	var now: Dictionary = Quests.tutorial.current if Quests.is_active() else {}
	if now.is_empty() or not bool(Settings.get_value(SHOW_SETTING)) or _dead():   # GUIDE1: "Show tips" off hides them
		_panel.visible = false
		_id = ""
		return
	var id := str(now.get("id", ""))
	if id != _id:
		_shown_for = 0.0
	var pad := InputBindings.last_device_is_pad()
	_text_frame += 1
	if id != _id or pad != _text_pad or _clean != _text_clean or _text_frame >= TEXT_FRAMES or not _panel.visible:
		_text_frame = 0
		_text_pad = pad
		_text_clean = _clean
		var t: Dictionary = Quests.current_tutorial()
		var text := TutorialText.resolve(TutorialText.text_of(t, _clean), pad)
		if text != _label.text:
			_label.text = text
		_fit()
	_id = id
	_shown_for += minf(delta, 0.1)
	_panel.visible = true
	if _clean:
		_panel.modulate.a = clampf((SHOW_S + FADE_S - _shown_for) / FADE_S, 0.0, 1.0)


## OPEN1: how opaque the prompt is now (the clean HUD fades it after SHOW_S; tests).
func shown_alpha() -> float:
	return _panel.modulate.a if _panel != null and _panel.visible else 0.0


## The prompt's text as shown now ("" while hidden).
func visible_text() -> String:
	return _label.text if _panel != null and _panel.visible else ""


## The id of the prompt shown now ("" while hidden).
func shown_id() -> String:
	return _id if _panel != null and _panel.visible else ""


func layout_controls() -> Dictionary:
	return {"tutorial_prompt": _panel}
