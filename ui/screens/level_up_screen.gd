class_name LevelUpScreen
extends UiScreen
## GROW1: a level's reward (ScreenStack SCREENS["level_up"]; the owner chose "Pick 1 of 2 cards"): "Level 7!" in large
## gold over a warm glow, "Choose your reward", and two big cards in plain words (LevelCards.offer: "Hit harder",
## "Tougher skin", "New move: Bulwark"). A click, Enter / pad A on the focused card, or 1 / 2 takes one
## (LevelCards.take); while more choices wait, the next two cards follow at once ("1 more to choose"). Esc / pad B:
## "Later" - the choice waits (a small "Choose your reward" on the HUD; the Giant screen's Skills tab opens it again).
## Opened by GrowOverlay when the giant is out of combat, and from the Skills tab. It pauses the game.
## args: {"player": GiantPlayer}. Read API (tests): cards(), offer, take(i), later_button.

const CARD := Vector2(340, 400)

var player: GiantPlayer
## The two cards shown (LevelCards.offer).
var offer: Array = []
var later_button: Button
var taken := 0
var _cards: Array[Button] = []
var _row: HBoxContainer
var _title: Label
var _sub: Label
var _more: Label


func _ready() -> void:
	player = args.get("player") as GiantPlayer
	if player == null and is_inside_tree():
		player = get_tree().get_first_node_in_group("player") as GiantPlayer
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.03, 0.66)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var glow := ChoiceCards.glow(Vector2(1000, 640), 0.38)
	glow.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	glow.offset_left = -500
	glow.offset_right = 500
	glow.offset_top = -360
	glow.offset_bottom = 280
	add_child(glow)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_bottom = -34
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	_title = UiKit.label("", 46, ChoiceCards.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_outline_color", Color(0.25, 0.14, 0.02))
	_title.add_theme_constant_override("outline_size", 6)
	v.add_child(_title)
	_sub = UiKit.label("Choose your reward", 22, UiKit.TEXT)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	v.add_child(gap)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 40)
	v.add_child(_row)
	_more = UiKit.label("", 16, UiKit.MUTED)
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_more)
	var lh := HBoxContainer.new()
	lh.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(lh)
	later_button = UiKit.button("Later", 16)
	later_button.name = "Later"
	later_button.pressed.connect(cancel)
	lh.add_child(later_button)
	_build()


func _prog() -> PlayerProgression:
	return player.progression if player != null and is_instance_valid(player) else null


func _build() -> void:
	for c in _cards:
		_row.remove_child(c)
		c.queue_free()
	_cards.clear()
	var prog := _prog()
	offer = LevelCards.offer(prog)
	_title.text = "Level %d!" % (prog.level if prog != null else 1)
	var left := LevelCards.pending(prog)
	_more.text = "" if left <= 1 else ("%d more to choose after this" % (left - 1))
	for i in offer.size():
		var c: Dictionary = offer[i]
		var b := ChoiceCards.card(str(c.picture), str(c.title), str(c.line), str(i + 1), CARD, 180.0)
		b.name = "Card_%d" % (i + 1)
		b.pressed.connect(take.bind(i))
		_row.add_child(b)
		_cards.append(b)
	if is_inside_tree():
		refresh_focus()
		var f := first_focus()
		if f != null and f.is_visible_in_tree():
			f.grab_focus()


func first_focus() -> Control:
	return _cards[0] if not _cards.is_empty() else later_button


func focus_rows() -> Array:
	return [_cards.duplicate(), [later_button]]


func nav_hint(pad: bool) -> String:
	if pad:
		return "D-pad / left stick: move     A: take it     B: later"
	return "Click a card, or press 1 or 2     Esc: later"


func cards() -> Array[Button]:
	return _cards.duplicate()


## Takes card `i`: LevelCards.take, then the next two cards, or closes when none waits. {ok, message}.
func take(i: int) -> Dictionary:
	if i < 0 or i >= offer.size():
		return {"ok": false, "message": ""}
	var out := LevelCards.take(_prog(), offer[i])
	if not bool(out.get("ok", false)):
		_more.text = str(out.get("message", ""))
		return out
	taken += 1
	Events.hud_message.emit("%s!" % str(out.message), "good")
	if LevelCards.pending(_prog()) > 0:
		_build()
	else:
		close({"taken": taken})
	return out


func _unhandled_input(event: InputEvent) -> void:
	if stack == null or stack.top() != self:
		return
	var n := ChoiceCards.number_key(event)
	if n >= 1 and n <= _cards.size():
		take(n - 1)
		get_viewport().set_input_as_handled()
