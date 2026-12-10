class_name TrophyScreen
extends UiScreen
## HUNT1 (docs/systems/HUNT1.md): the trophy wall after a titan falls - ScreenStack SCREENS["trophy"], opened by the
## victory moment (ui/hud/hunt_moment.gd) a few seconds after the kill. "<Titan> slain!", the ten titans as a wall of
## portraits (InfoPages.TitanPortrait: the slain ones in colour, the rest dark silhouettes) where the new one fills in
## from black with a gold rim, the count ("3 of 10 titans slain"), then his trophy (TitanTrophy) - its icon, its name,
## its gift in plain words, what it would replace - and "Equip now" / "Later". Equip now wears it at once
## (TitanTrophy.equip); either button, Esc or pad B closes. It pauses the game.
##
## args: {"titan": roster id, "player": GiantPlayer (else the first node in group "player")}.
##
## LATE1 hall mode (args "hall": true): opened at the trophy's plinth in his home (HomeSite). "<Titan>'s trophy", no
## reveal, and "Wear it" (while it stands on its plinth) or "Put it back" (while he wears it), and "Close".

const COLUMNS := 5
const CARD := Vector2(118, 132)
const REVEAL_S := 1.4
const HOLD_S := 0.35

var titan_id := ""
var player: GiantPlayer
var equip_button: Button
var later_button: Button
## The portrait of each titan, in the roster's order (tests).
var portraits: Array = []
var new_portrait: InfoPages.TitanPortrait
var equipped := false
## LATE1: opened from the trophy hall (args "hall").
var hall := false
var put_back_button: Button
var put_back := false
var _t := 0.0
var _title: Label
var _count: Label
var _gift: Label
var _replaces: Label


func _ready() -> void:
	titan_id = str(args.get("titan", ""))
	hall = bool(args.get("hall", false))
	player = args.get("player") as GiantPlayer
	if player == null and is_inside_tree():
		player = get_tree().get_first_node_in_group("player") as GiantPlayer
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var frame := UiKit.panel(Color(0.07, 0.08, 0.09, 0.97))
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	frame.offset_left = -360
	frame.offset_right = 360
	frame.offset_top = -265
	frame.offset_bottom = 255
	frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
	frame.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	frame.add_child(v)
	_title = UiKit.label(hall_title(titan_id) if hall else title_text(titan_id), 28, InfoPages.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_title)
	_count = UiKit.label(TitanHunt.count_text(WorldState.flags), 17, UiKit.TEXT)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_count)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	var center := CenterContainer.new()
	center.add_child(grid)
	v.add_child(center)
	for t: Dictionary in ExpansionState.roster():
		grid.add_child(_card(t))
	var trophy := TitanTrophy.of(titan_id)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	if not trophy.is_empty():
		var ic := ItemIcon.of(str(trophy.piece))
		ic.custom_minimum_size = Vector2(56, 56)
		row.add_child(ic)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	words.add_child(UiKit.label("Your trophy: %s" % str(trophy.get("name", "")) if not trophy.is_empty() else "", 18))
	_gift = UiKit.label(str(trophy.get("plain", "")), 16, UiKit.GOOD)
	words.add_child(_gift)
	var eq: Dictionary = GameSession.expansion.get("equipment", {})
	var rep := TitanTrophy.replaces(eq, titan_id)
	_replaces = UiKit.label("Takes the place of %s" % rep if rep != "" else "", 13, UiKit.MUTED)
	var worn := GiantHome.is_worn(eq, titan_id)
	_replaces.visible = rep != "" and not (hall and worn)
	words.add_child(_replaces)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	v.add_child(buttons)
	equip_button = UiKit.button(HALL_WEAR if hall else "Equip now", 18)
	equip_button.pressed.connect(equip_now)
	equip_button.visible = not trophy.is_empty() and not (hall and worn)
	buttons.add_child(equip_button)
	if hall:
		put_back_button = UiKit.button(HALL_PUT_BACK, 18)
		put_back_button.pressed.connect(put_back_now)
		put_back_button.visible = not trophy.is_empty() and worn
		buttons.add_child(put_back_button)
	later_button = UiKit.button("Close" if hall else "Later", 18)
	later_button.pressed.connect(cancel)
	buttons.add_child(later_button)


const HALL_WEAR := "Wear it"
const HALL_PUT_BACK := "Put it back"


## LATE1 hall mode: "The Frostbound Titan's trophy".
static func hall_title(id: String) -> String:
	var t := CraftGuide.titan(id)
	return "%s's trophy" % str(t.get("display_name", "A titan")) if not t.is_empty() else "A titan's trophy"


## "Stoneback slain!" ("A titan slain!" for an unknown id).
static func title_text(id: String) -> String:
	var t := CraftGuide.titan(id)
	return "%s slain!" % str(t.get("display_name", "A titan")) if not t.is_empty() else "A titan slain!"


func _card(t: Dictionary) -> Control:
	var id := str(t.get("id", ""))
	var won := ExpansionState.slain_by_flags(t, WorldState.flags) or id == titan_id
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	var pic := InfoPages.TitanPortrait.new()
	pic.texture = InfoPages.titan_portrait(id)
	pic.custom_minimum_size = CARD
	pic.slain = won
	pic.silhouette = not won
	col.add_child(pic)
	var name := UiKit.label(str(t.get("display_name", "???")) if won else "?", UiKit.SMALL_PX,
		UiKit.TEXT if won else UiKit.MUTED)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.custom_minimum_size = Vector2(CARD.x, 0)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.max_lines_visible = 2
	col.add_child(name)
	if id == titan_id and not hall:
		pic.reveal = 0.0
		new_portrait = pic
	portraits.append(pic)
	return col


func _process(delta: float) -> void:
	if new_portrait == null:
		return
	_t += minf(delta, 0.1)
	var k := clampf((_t - HOLD_S) / REVEAL_S, 0.0, 1.0)
	new_portrait.reveal = k * k * (3.0 - 2.0 * k)
	new_portrait.glow = (0.55 + 0.45 * sin(_t * 5.0)) * minf(1.0, _t / HOLD_S)


## Shows the moment's end at once (tests, stills).
func finish_reveal() -> void:
	_t = HOLD_S + REVEAL_S
	if new_portrait != null:
		new_portrait.reveal = 1.0
		new_portrait.glow = 1.0


## Wears the trophy and closes with {"equipped": true}.
func equip_now() -> void:
	var eq: Dictionary = GameSession.expansion.get("equipment", {})
	equipped = TitanTrophy.equip(eq, titan_id, player)
	close({"equipped": equipped, "titan": titan_id})


## LATE1 hall mode: takes the trophy off (back on its plinth) and closes with {"put_back": true}.
func put_back_now() -> void:
	var eq: Dictionary = GameSession.expansion.get("equipment", {})
	put_back = GiantHome.put_back(eq, titan_id, player)
	close({"put_back": put_back, "titan": titan_id})


func first_focus() -> Control:
	if equip_button != null and equip_button.visible:
		return equip_button
	return put_back_button if put_back_button != null and put_back_button.visible else later_button


func focus_rows() -> Array:
	var row: Array = []
	if equip_button != null and equip_button.visible:
		row.append(equip_button)
	if put_back_button != null and put_back_button.visible:
		row.append(put_back_button)
	if later_button != null:
		row.append(later_button)
	return [row]
