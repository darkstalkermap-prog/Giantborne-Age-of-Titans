class_name AbilitiesPage
extends VBoxContainer
## H1: the player screen's Abilities tab - the hotbar (the eight keys and the ultimate, each with its ability's icon,
## name and key) above every ability the giant knows (an evolved one marked so), and the detail of the one hovered or
## in focus (what it does, its costs and cooldown, where it sits). Abilities are put on keys only at a shrine (P12's
## rule: PlayerProgression.can_change_loadout): standing at one (within its activation radius), drag an ability onto a
## key (or press Enter / A on it, then on the key), drag a key onto another to swap them, onto the list to empty it;
## anywhere else the same moves are refused with that reason and the tab says where to do it.

const GOLD := Color(1.0, 0.86, 0.45)
const KEY_PX := 70
const KNOWN_PX := 60

var screen: UiScreen
var player: GiantPlayer
var key_tiles: Dictionary = {}     ## slot key -> AbilityTile
var known_tiles: Array[AbilityTile] = []
var _note: Label
var _status: Label
var _keys_row: HBoxContainer
var _known: GridContainer
var _detail_icon: ItemIcon
var _detail_title: Label
var _detail_body: Label
var _held: Dictionary = {}


func setup(p_screen: UiScreen, p: GiantPlayer) -> void:
	screen = p_screen
	player = p


func _ready() -> void:
	name = "Abilities"
	add_theme_constant_override("separation", 8)
	add_child(UiKit.label("Hotbar", 18, GOLD))
	_note = UiKit.label("", 13, UiKit.WARN)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_note)
	_keys_row = HBoxContainer.new()
	_keys_row.add_theme_constant_override("separation", 6)
	add_child(_keys_row)
	for key: String in GiantPlayer.SLOT_KEYS:
		var t := AbilityTile.new()
		t.page = self
		t.slot_key = key
		t.name = "Key_" + key
		t.custom_minimum_size = Vector2(KEY_PX + 26, KEY_PX + 40)
		_keys_row.add_child(t)
		key_tiles[key] = t
	add_child(UiKit.label("Known abilities", 18, GOLD))
	_known = GridContainer.new()
	_known.columns = 10
	_known.add_theme_constant_override("h_separation", 6)
	_known.add_theme_constant_override("v_separation", 6)
	_known.set_drag_forwarding(Callable(), _can_drop_known, _drop_known)
	add_child(_known)
	var det := UiKit.panel(Color(0.12, 0.13, 0.16, 0.95))
	add_child(det)
	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 10)
	det.add_child(dh)
	_detail_icon = ItemIcon.new()
	_detail_icon.custom_minimum_size = Vector2(96, 96)   # U1: the ability's picture, large
	_detail_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	dh.add_child(_detail_icon)
	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh.add_child(dv)
	_detail_title = UiKit.label("", 16, GOLD)
	dv.add_child(_detail_title)
	_detail_body = UiKit.label("", 13)
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.custom_minimum_size = Vector2(500, 0)
	dv.add_child(_detail_body)
	_status = UiKit.label("", 13, UiKit.MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)


func on_shown() -> void:
	refresh()


## The shrine the giant stands at (PlayerScreen.shrine_here), or null.
func shrine() -> Node:
	return PlayerScreen.shrine_here(player)


func refresh() -> void:
	if _keys_row == null or player == null or player.progression == null:
		return
	var check: Dictionary = player.progression.can_change_loadout(shrine())
	_note.text = ("At %s: drag an ability onto a key, or a key onto another to swap them." % str(shrine().call(
		"display_name"))) if bool(check.ok) else (str(check.message) + " Rest at one and its Loadout tab - or this tab, "
		+ "standing there - puts them on keys.")
	_note.add_theme_color_override("font_color", UiKit.GOOD if bool(check.ok) else UiKit.WARN)
	var pad := InputBindings.last_device_is_pad()
	for key: String in key_tiles:
		var t: AbilityTile = key_tiles[key]
		t.set_ability(str(player.controller.loadout.get(key, "")), LoadoutTabTitle.title(key, pad))
	for c in _known.get_children():
		_known.remove_child(c)
		c.queue_free()
	known_tiles.clear()
	for id: Variant in player.known_abilities:
		var t := AbilityTile.new()
		t.page = self
		t.custom_minimum_size = Vector2(KNOWN_PX + 22, KNOWN_PX + 30)
		_known.add_child(t)
		var evolved: String = player.progression.evolved_into(str(id))
		t.set_ability(str(id), "evolved" if evolved != "" else "")
		known_tiles.append(t)
	if _detail_title.text == "":
		_show(str(player.controller.loadout.get("slot_1", "")))


func _show(id: String) -> void:
	if _detail_title == null:
		return
	if id == "":
		_detail_icon.visible = false
		_detail_title.text = "An empty key"
		_detail_body.text = "Put an ability on it at a shrine."
		return
	var def := GameData.get_action(id)
	_detail_icon.visible = true
	_detail_icon.set_thing(id)
	_detail_title.text = def.display_name if def != null else id
	var lines := PackedStringArray()
	lines.append(IconBook.kind_line(id))
	var words := CharacterScreen.material_text(GameData.get_record(id))
	if words != "":
		lines.append(words)
	if def != null:
		var costs := PackedStringArray()
		if def.stamina_cost > 0.0:
			costs.append("%d stamina" % roundi(def.stamina_cost))
		if def.essence_cost > 0.0:
			costs.append("%d essence" % roundi(def.essence_cost))
		if def.fury_cost > 0.0:
			costs.append("%d fury" % roundi(def.fury_cost))
		if def.cooldown_s > 0.0:
			costs.append("cooldown %.0f s" % def.cooldown_s)
		if not costs.is_empty():
			lines.append("Costs " + ", ".join(costs))
	if player != null and player.progression != null:
		var ev: String = player.progression.evolved_into(id)
		if ev != "":
			lines.append("Evolved into %s." % GameData.get_action(ev).display_name)
		else:
			lines.append(str(player.progression.slot_hint(id)))
	_detail_body.text = "\n".join(lines)


## Why `data` cannot go onto key `key` now ("" when it can).
func refusal(key: String, data: Dictionary) -> String:
	if player == null or player.progression == null:
		return "No giant in play."
	var check: Dictionary = player.progression.can_change_loadout(shrine())
	if not bool(check.ok):
		return str(check.message)
	var id := str(data.get("id", ""))
	var def := GameData.get_action(id)
	if def != null and (def.kind == "ultimate") != (key == "ultimate"):
		return "Only an ultimate goes on the ultimate key." if key == "ultimate" else "An ultimate goes on the ultimate key."
	if id != "" and player.progression.evolved_into(id) != "":
		return "%s has evolved: put %s on the key instead." % [def.display_name,
			GameData.get_action(player.progression.evolved_into(id)).display_name]
	return ""


func can_drop_on_key(key: String, data: Variant) -> bool:
	if not (data is Dictionary) or str((data as Dictionary).get("h1", "")) != "ability":
		return false
	var why := refusal(key, data)
	_say(why if why != "" else "Put %s on this key" % _name(str(data.get("id", ""))), UiKit.BAD if why != "" else UiKit.GOOD)
	return why == ""


## Puts `data`'s ability on key `key` (a key's own: they swap): {ok, message}.
func drop_on_key(key: String, data: Dictionary) -> Dictionary:
	_held = {}
	var why := refusal(key, data)
	if why != "":
		_say(why, UiKit.BAD)
		refresh()
		return {"ok": false, "message": why}
	var out: Dictionary = player.progression.set_slot(key, str(data.get("id", "")), shrine())
	_say(("On the key: %s" % _name(str(data.get("id", "")))) if bool(out.ok) else str(out.message),
		UiKit.GOOD if bool(out.ok) else UiKit.BAD)
	refresh()
	return out


func _can_drop_known(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and str((data as Dictionary).get("h1", "")) == "ability" \
		and str((data as Dictionary).get("from", "")) != "" and refusal(str(data.from), {"id": ""}) == ""


func _drop_known(_at: Vector2, data: Variant) -> void:
	drop_on_key(str((data as Dictionary).get("from", "")), {"id": ""})


func press_tile(t: AbilityTile) -> void:
	if not _held.is_empty():
		if t.slot_key != "":
			drop_on_key(t.slot_key, _held)
		elif str(_held.get("from", "")) != "":
			drop_on_key(str(_held.from), {"id": ""})
		_held = {}
		return
	if t.ability == "":
		return
	_held = {"h1": "ability", "id": t.ability, "from": t.slot_key}
	_say("Holding %s: move to a key and press Enter / A, Esc / B to put it back." % _name(t.ability), InventoryPage.LIFTED)


func cancel_pick() -> bool:
	if _held.is_empty():
		return false
	_held = {}
	_say("", UiKit.MUTED)
	return true


func _say(text: String, color: Color) -> void:
	if _status != null:
		_status.text = text
		_status.add_theme_color_override("font_color", color)


static func _name(id: String) -> String:
	if id == "":
		return "nothing"
	var def := GameData.get_action(id)
	return def.display_name if def != null else id


func first_focus() -> Control:
	return key_tiles.get("slot_1")


func focus_rows() -> Array:
	var rows: Array = [key_tiles.values()]
	for i in range(0, known_tiles.size(), _known.columns):
		rows.append(known_tiles.slice(i, mini(i + _known.columns, known_tiles.size())))
	return rows


func nav_hint(pad: bool) -> String:
	if pad:
		return "A: pick up / place (at a shrine)     LB / RB: tabs     B: close"
	return "Drag an ability onto a key (at a shrine)     Q / E or 1-8: tabs     Esc: close"


func status_text() -> String:
	return _status.text if _status != null else ""


func note_text() -> String:
	return _note.text if _note != null else ""


## A key of the hotbar (slot_key set) or a known ability (slot_key ""): its icon, its name and the key's label.
class AbilityTile:
	extends Button

	var page: AbilitiesPage
	var slot_key := ""
	var ability := ""
	var _icon: ItemIcon
	var _cap: Label
	var _name: Label
	var _mouse := false

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		var col := VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.offset_top = 3
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 0)
		add_child(col)
		_cap = UiKit.label("", 11, AbilitiesPage.GOLD)
		_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(_cap)
		_icon = ItemIcon.new()
		_icon.custom_minimum_size = Vector2(0, (AbilitiesPage.KEY_PX if slot_key != "" else AbilitiesPage.KNOWN_PX) - 16)
		col.add_child(_icon)
		_name = UiKit.label("", 11)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_name.max_lines_visible = 2
		col.add_child(_name)
		add_theme_stylebox_override("focus", InventoryPage._focus_box())
		pressed.connect(func() -> void:
			if _mouse:
				_mouse = false
				page._show(ability)
				if page._held.is_empty():
					return
			page.press_tile(self))
		focus_entered.connect(func() -> void: page._show(ability))
		mouse_entered.connect(func() -> void: page._show(ability))
		gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
				_mouse = true)

	func set_ability(id: String, caption: String) -> void:
		ability = id
		if _icon == null:
			return
		if id != "":
			_icon.set_thing(id)
		else:
			_icon.set_empty_slot("trinket")
		_cap.text = caption
		var def := GameData.get_action(id) if id != "" else null
		_name.text = def.display_name if def != null else ("(empty)" if slot_key != "" else "")
		_name.add_theme_color_override("font_color", UiKit.TEXT if id != "" else UiKit.MUTED)
		tooltip_text = _name.text
		modulate = Color(1, 1, 1, 0.55) if caption == "evolved" else Color.WHITE

	func _get_drag_data(_at: Vector2) -> Variant:
		_mouse = false
		if ability == "":
			return null
		var ghost := ItemIcon.of(ability)
		ghost.size = Vector2(52, 52)
		ghost.position = Vector2(-26, -26)
		var holder := Control.new()
		holder.add_child(ghost)
		set_drag_preview(holder)
		return {"h1": "ability", "id": ability, "from": slot_key}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if slot_key == "":
			return page._can_drop_known(Vector2.ZERO, data)
		return page.can_drop_on_key(slot_key, data)

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if slot_key == "":
			page._drop_known(Vector2.ZERO, data)
		else:
			page.drop_on_key(slot_key, data)


## The keys' captions: "1", "R", "LT+Rt" (the device in use; LoadoutTab.slot_title without its words).
class LoadoutTabTitle:
	static func title(key: String, pad: bool) -> String:
		var label := Progression.slot_key_label(key)
		if pad:
			var combo := InputBindings.short_pad_label("ultimate" if key == "ultimate" else key.replace("slot_", "ability_"))
			if combo != "":
				label = combo
		return ("Ultimate " if key == "ultimate" else "") + "[%s]" % label
