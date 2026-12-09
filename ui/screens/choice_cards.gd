class_name ChoiceCards
extends RefCounted
## GROW1: the big cards a choice is made from (the gods' gift: three weapons; a level's reward: two cards). One card is a
## Button: its key ("1") in the top-left corner, a large picture (ItemIcon: a weapon's drawn icon, a skill's picture),
## its name in large gold letters and one plain line under it. Mouse, keys and pad all choose: a click, Enter / A on the
## focused card, or its number key (the screen's own _unhandled_input).

const GOLD := Color(1.0, 0.84, 0.45)
const CARD_BG := Color(0.11, 0.105, 0.10, 0.97)
const CARD_HOVER := Color(0.20, 0.17, 0.12, 1.0)
const RIM := Color(0.78, 0.66, 0.42, 0.35)
const RIM_LIT := Color(1.0, 0.82, 0.40, 1.0)


static func _box(bg: Color, rim: Color, rim_px: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.border_color = rim
	b.set_border_width_all(rim_px)
	b.set_corner_radius_all(14)
	b.shadow_color = Color(0, 0, 0, 0.45)
	b.shadow_size = 10
	b.set_content_margin_all(16)
	return b


## A card `size` px: picture `pic_id` (a record id ItemIcon draws; "" = none), `title`, `line`, `key` ("1").
static func card(pic_id: String, title: String, line: String, key: String, size := Vector2(300, 380),
		pic_px := 170.0) -> Button:
	var b := Button.new()
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_ALL
	b.text = ""
	b.add_theme_stylebox_override("normal", _box(CARD_BG, RIM, 2))
	b.add_theme_stylebox_override("hover", _box(CARD_HOVER, RIM_LIT, 3))
	b.add_theme_stylebox_override("pressed", _box(CARD_HOVER, RIM_LIT, 4))
	b.add_theme_stylebox_override("hover_pressed", _box(CARD_HOVER, RIM_LIT, 4))
	b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), RIM_LIT, 4))
	b.set_meta("title", title)
	b.set_meta("line", line)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 16
	v.offset_right = -16
	v.offset_top = 40
	v.offset_bottom = -16
	v.alignment = BoxContainer.ALIGNMENT_BEGIN   # (the pictures and titles line up across the cards)
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	if pic_id != "":
		var ic := ItemIcon.of(pic_id)
		ic.custom_minimum_size = Vector2(pic_px, pic_px)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.name = "Picture"
		v.add_child(ic)
	var t := UiKit.label(title, 30, GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.name = "Title"
	v.add_child(t)
	var l := UiKit.label(line, 19, UiKit.TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.name = "Line"
	v.add_child(l)
	if key != "":
		var k := UiKit.label(key, 16, Color(0.08, 0.07, 0.05))
		k.name = "Key"
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var kb := StyleBoxFlat.new()
		kb.bg_color = GOLD
		kb.set_corner_radius_all(6)
		k.add_theme_stylebox_override("normal", kb)
		k.position = Vector2(12, 10)
		k.size = Vector2(28, 28)
		k.custom_minimum_size = Vector2(28, 28)
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(k)
	return b


## The number key pressed (1-9) in `event`, or 0.
static func number_key(event: InputEvent) -> int:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or k.ctrl_pressed or k.alt_pressed:
		return 0
	var n := int(k.physical_keycode) - int(KEY_0)
	if n >= 1 and n <= 9:
		return n
	n = int(k.physical_keycode) - int(KEY_KP_0)
	return n if n >= 1 and n <= 9 else 0


## A soft gold glow behind the cards (a radial gradient), `size` px.
static func glow(size: Vector2, alpha := 0.55) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.82, 0.42, alpha))
	g.set_color(1, Color(1.0, 0.82, 0.42, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.custom_minimum_size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
