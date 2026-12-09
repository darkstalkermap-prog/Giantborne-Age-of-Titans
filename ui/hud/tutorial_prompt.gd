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

const TITLE := "TIP"
const CLEAN_TOP := 262.0
const CLEAN_H := 60.0
const CLEAN_W := 540.0
const SHOW_S := 7.0
const FADE_S := 1.0

var _panel: PanelContainer
var _title: Label
var _label: Label
var _id := ""
var _shown_for := 0.0
var _clean := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = HudKit.panel(Color(0.05, 0.07, 0.09, 0.82))
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = 16
	_panel.offset_right = 396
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
	_label.custom_minimum_size = Vector2(364, 0)
	_label.max_lines_visible = 5
	v.add_child(_label)
	_panel.visible = false
	_place(Hud.clean())


## OPEN1: the left-centre box (full) or the clean HUD's short centred line.
func _place(is_clean: bool) -> void:
	_clean = is_clean
	_title.visible = not is_clean
	HudKit.set_font_size(_label, HudKit.BIG if is_clean else HudKit.TEXT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if is_clean else HORIZONTAL_ALIGNMENT_LEFT
	_label.custom_minimum_size = Vector2(CLEAN_W - 24.0 if is_clean else 364.0, 0)
	_label.max_lines_visible = 2 if is_clean else 5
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
		_panel.offset_right = 396
		_panel.offset_top = -70
		_panel.offset_bottom = 70
		_panel.modulate.a = 1.0


func _process(delta: float) -> void:
	if Hud.clean() != _clean:
		_place(not _clean)
	var t: Dictionary = Quests.current_tutorial() if Quests.is_active() else {}
	if t.is_empty():
		_panel.visible = false
		_id = ""
		return
	var id := str(t.get("id", ""))
	if id != _id:
		_shown_for = 0.0
	_id = id
	_shown_for += minf(delta, 0.1)
	_label.text = TutorialText.resolve(str(t.get("text", "")), InputBindings.last_device_is_pad())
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
