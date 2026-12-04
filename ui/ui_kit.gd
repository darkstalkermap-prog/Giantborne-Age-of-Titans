class_name UiKit
extends RefCounted
## Tiny helpers for building the prototype UI in code (flat colours, readable sizes).

const BG := Color(0.07, 0.08, 0.10, 0.82)
const BG_LIGHT := Color(0.16, 0.17, 0.20, 0.92)
const BORDER := Color(1, 1, 1, 0.10)
const TEXT := Color(0.93, 0.93, 0.95)
const MUTED := Color(0.65, 0.67, 0.72)
const HEALTH := Color(0.78, 0.22, 0.20)
const STAMINA := Color(0.36, 0.72, 0.30)
const ESSENCE := Color(0.30, 0.52, 0.92)
const FURY := Color(0.92, 0.55, 0.18)
const WARN := Color(1.0, 0.72, 0.35)
const BAD := Color(1.0, 0.42, 0.38)
const GOOD := Color(0.55, 0.95, 0.55)


static func box(color := BG, radius := 6, border := true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border:
		sb.border_color = BORDER
		sb.set_border_width_all(1)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


static func label(text: String, size := 16, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func panel(color := BG) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func bar(fill: Color, height := 14) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.min_value = 0.0
	b.max_value = 1.0
	b.step = 0.0
	var bg := box(Color(0, 0, 0, 0.55), 3, false)
	bg.content_margin_top = 0
	bg.content_margin_bottom = 0
	var fg := box(fill, 3, false)
	fg.content_margin_top = 0
	fg.content_margin_bottom = 0
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func button(text: String, size := 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_ALL
	return b


## P39f: the colour of an open tab's title and underline.
const TAB_OPEN := Color(1.0, 0.84, 0.45)
const TAB_OPEN_BG := Color(0.20, 0.22, 0.26, 1.0)
const TAB_UNDERLINE_PX := 3


## P39f (FOLLOWUPS: "the shrine's tab row does not show the open tab"): marks a tab button open or not. The open
## tab stands on a lit box with a gold underline and a gold title; the others keep the plain button with a muted
## title (white when hovered). The focus outline stays the theme's, so the focus and the open tab read apart.
static func set_tab_open(b: Button, open: bool) -> void:
	b.set_meta("tab_open", open)
	var title := TAB_OPEN if open else MUTED
	for c: String in ["font_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(c, title)
	for c: String in ["font_hover_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, TAB_OPEN if open else TEXT)
	for st: String in ["normal", "hover", "pressed", "hover_pressed"]:
		if open:
			b.add_theme_stylebox_override(st, open_tab_box())
		else:
			b.remove_theme_stylebox_override(st)


## True for a tab button set_tab_open() marked open.
static func is_tab_open(b: Button) -> bool:
	return b != null and bool(b.get_meta("tab_open", false))


## The open tab's box: TAB_OPEN_BG with a TAB_UNDERLINE_PX gold underline, with the theme button's content
## margins (an open tab is as big as a closed one: the row does not move when the tab changes).
static func open_tab_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = TAB_OPEN_BG
	sb.border_color = TAB_OPEN
	sb.border_width_bottom = TAB_UNDERLINE_PX
	sb.set_corner_radius_all(3)
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	var base := ThemeDB.get_default_theme().get_stylebox("normal", "Button")
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_content_margin(side, base.get_content_margin(side) if base != null else 4.0)
	return sb


# --------------------------------------------------------------------------- U1: the screens' shared look

## U1 (docs/systems/U1.md §2): the cards' ground, the selected thing's frame and ground, the headings' colour.
const CARD := Color(0.10, 0.105, 0.12, 0.96)
const CARD_RIM := Color(0.78, 0.66, 0.42, 0.22)
const SELECTED := Color(1.0, 0.80, 0.36)
const SELECTED_BG := Color(0.22, 0.20, 0.16, 1.0)
const HEADING := Color(0.90, 0.78, 0.52)
## Body text and headings at 1280 x 720 (rule 5: nothing under 12 px).
const BODY_PX := 16
const SMALL_PX := 13
const TITLE_PX := 24


## A card: a dark, slightly warm ground with a thin bronze rim and roomy margins (one idea per card).
static func card(color := CARD, margin := 12) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(color, 6, false)
	sb.border_color = CARD_RIM
	sb.set_border_width_all(1)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin - 2
	sb.content_margin_bottom = margin - 2
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A row of a list (the journal's quests, a talent, a settlement): left-aligned text, a quiet ground; hovered a
## little lighter, focused or chosen on SELECTED_BG with a SELECTED frame (rule 6: the selected thing is obvious).
static func list_button(text: String, size := BODY_PX) -> Button:
	var b := button(text, size)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.custom_minimum_size = Vector2(0, 40)
	var normal := box(Color(1, 1, 1, 0.03), 4, false)
	normal.content_margin_left = 12
	var hover := box(Color(1, 1, 1, 0.08), 4, false)
	hover.content_margin_left = 12
	var sel := selected_box()
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", sel)
	b.add_theme_stylebox_override("hover_pressed", sel)
	b.add_theme_stylebox_override("focus", sel)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_focus_color", SELECTED)
	b.add_theme_color_override("font_hover_color", TEXT)
	b.add_theme_color_override("font_pressed_color", SELECTED)
	return b


## The chosen row's box: SELECTED_BG with a 2 px SELECTED frame.
static func selected_box() -> StyleBoxFlat:
	var sb := box(SELECTED_BG, 4, false)
	sb.border_color = SELECTED
	sb.set_border_width_all(2)
	sb.content_margin_left = 12
	return sb


## Marks a list row chosen (kept lit while the focus is elsewhere, e.g. on the detail's buttons).
static func set_chosen(b: Button, chosen: bool) -> void:
	if chosen:
		b.add_theme_stylebox_override("normal", selected_box())
		b.add_theme_color_override("font_color", SELECTED)
	else:
		var normal := box(Color(1, 1, 1, 0.03), 4, false)
		normal.content_margin_left = 12
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_color_override("font_color", TEXT)
	b.set_meta("chosen", chosen)


## A group's heading in a list ("MAIN", "SIDE", "DONE"): small capitals in the heading colour.
static func group_label(text: String) -> Label:
	var l := label(text.to_upper(), SMALL_PX, HEADING)
	l.add_theme_constant_override("outline_size", 0)
	return l


## A wrapped body line.
static func body(text: String, size := BODY_PX, color := TEXT) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_constant_override("outline_size", 0)
	return l


## An action button (the journal's Track, a card's Open): a raised bronze-rimmed box, lit gold when focused.
static func action_button(text: String, size := 17) -> Button:
	var b := button(text, size)
	b.custom_minimum_size = Vector2(150, 42)
	var normal := box(Color(0.20, 0.19, 0.17, 1.0), 5, false)
	normal.border_color = Color(0.78, 0.66, 0.42, 0.55)
	normal.set_border_width_all(1)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.27, 0.25, 0.21, 1.0)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.bg_color = SELECTED_BG
	focus.border_color = SELECTED
	focus.set_border_width_all(2)
	var off := normal.duplicate() as StyleBoxFlat
	off.bg_color = Color(0.14, 0.14, 0.15, 1.0)
	off.border_color = Color(1, 1, 1, 0.08)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", focus)
	b.add_theme_stylebox_override("hover_pressed", focus)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_color_override("font_focus_color", SELECTED)
	b.add_theme_color_override("font_disabled_color", MUTED)
	return b


## "[A]  Track" on a pad, "[Enter]  Track" on the keyboard: a button's words with the button that does it (rule 4).
static func prompt(text: String, key: String, pad_button: String) -> String:
	return "[%s]  %s" % [pad_button if InputBindings.last_device_is_pad() else key, text]
