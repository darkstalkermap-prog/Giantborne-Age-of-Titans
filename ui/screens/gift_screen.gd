class_name GiftScreen
extends UiScreen
## GROW1: the gods' gift (ScreenStack SCREENS["gift"]) - at the landing, the end of the opening's golden descent (and
## on a New Game made through the creator, or at a shrine in a game saved before this), the gods offer three weapons
## as three big cards: a picture, a name and one line each ("Club: fast and simple"). A click, Enter / pad A on the
## focused card, or its number key 1-3 takes it (GodWeapons.choose): it is held at once and the screen closes. It
## pauses the game; Esc does not close it (the gift is the first thing a new giant does, one press).
## args: {"player": GiantPlayer}. Read API (tests): cards(), choose(i), chosen_id.

const CARD := Vector2(300, 380)

var player: GiantPlayer
var chosen_id := ""
var _cards: Array[Button] = []
var _ids: PackedStringArray = []


func _ready() -> void:
	player = args.get("player") as GiantPlayer
	if player == null and is_inside_tree():
		player = get_tree().get_first_node_in_group("player") as GiantPlayer
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.03, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var glow := ChoiceCards.glow(Vector2(1100, 700), 0.30)
	glow.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	glow.offset_left = -550
	glow.offset_right = 550
	glow.offset_top = -380
	glow.offset_bottom = 320
	add_child(glow)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_bottom = -34
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var title := UiKit.label("The gods give you a weapon", 40, ChoiceCards.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := UiKit.label("Pick one. It grows with you, and a town forge makes it stronger.", 19, UiKit.TEXT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	v.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	v.add_child(row)
	var i := 0
	for c: Dictionary in GodWeapons.cards():
		i += 1
		var b := ChoiceCards.card(str(c.id), str(c.name), str(c.line), str(i), CARD)
		b.name = "Card_" + str(c.name)
		b.tooltip_text = str(c.title)
		b.pressed.connect(choose.bind(i - 1))
		row.add_child(b)
		_cards.append(b)
		_ids.append(str(c.id))


func first_focus() -> Control:
	return _cards[0] if not _cards.is_empty() else null


func focus_rows() -> Array:
	return [_cards.duplicate()]


func nav_hint(pad: bool) -> String:
	if pad:
		return "D-pad / left stick: move     A: take it"
	return "Click a weapon, or press 1, 2 or 3"


## The gift cannot be put off: Esc and pad B do nothing here.
func cancel() -> void:
	pass


func cards() -> Array[Button]:
	return _cards.duplicate()


## Takes the weapon of card `i` and closes. {ok, message}.
func choose(i: int) -> Dictionary:
	if i < 0 or i >= _ids.size() or chosen_id != "":
		return {"ok": false, "message": ""}
	var out := GodWeapons.choose(player, _ids[i])
	if bool(out.get("ok", false)):
		chosen_id = _ids[i]
		close({"chosen": chosen_id})
	return out


func _unhandled_input(event: InputEvent) -> void:
	if stack == null or stack.top() != self:
		return
	var n := ChoiceCards.number_key(event)
	if n >= 1 and n <= _cards.size():
		choose(n - 1)
		get_viewport().set_input_as_handled()
