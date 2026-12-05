class_name InventoryPage
extends HBoxContainer
## H1: the player screen's Inventory tab (decisions H1-1, H1-4, H1-5) - the giant and what he wears beside his bag.
##   * The giant in the middle (the creator's GiantPreview in his worn look, where a display draws it; a still
##     portrait on the Low preset, which the Web starts on), his slots around him in body order (U1, docs/systems/U1.md
##     §1.5, the layout of the well-known action RPGs): head, shoulders, chest, arms on the left; waist, legs, trinket
##     on the right; the weapon in a row along the bottom, under him - each a tile with its piece's icon (ItemIcon)
##     and name, or the slot's outline when empty, and an eye when the piece is hidden on him (it still counts).
##   * The bag: BagOrder's cells (the player's own arrangement, saved), category tabs each with its picture (all,
##     weapons, armour, materials, trophies: FilterTab) and a sort button (by kind, newest, name), "NEW" on what came
##     since the bag was last seen, and what the bag holds counted in its corner (weapons, armour, materials).
##   * The detail under the bag: what is hovered or focused - its icon large, its name in its rarity's colour, its
##     kind and its buttons with their keys (Put on, Take off, Show / Hide) beside the icon; under them one plain line
##     of words and what it does against what is worn now (an armour piece's numbers before -> after:
##     CharacterScreen.compare_lines, each with a green up or a red down arrow; a weapon's damage and fit). The stats
##     panel shows the same change.
## Mouse: drag a thing from the bag onto the giant or a slot to put it on (the slots it fits light up; one it does not
## fit says why - "Iron Greaves go on the legs", "Not in a fight", "the Oathblade needs a stage-4 giant"), drag a slot
## onto the bag to take its piece off, drag within the bag to move a thing (onto another: they swap); right-click or
## double-click puts on or takes off at once. Hover shows a tooltip with the comparison.
## Keyboard and pad (nothing is mouse-only): Enter / A picks up the thing in focus and places it on the slot or cell
## the focus is moved to (Esc / B puts it back), F / pad X puts on or takes off at once.
## The rules are the game's own: Armour (out of combat only), PlayerEquipment.equip_weapon (its refusals), and in a
## fight nothing changes (InventoryScreen.blocked_reason): the tab says so and shows what he carries.

const LEFT_SLOTS := ["head", "shoulders", "chest", "arms"]
const RIGHT_SLOTS := ["waist", "legs", "trinket"]
## U1: the weapon's row along the bottom, under the giant.
const BOTTOM_SLOTS := ["weapon"]
## Every slot, in the focus's reading order.
const ALL_SLOTS := ["head", "shoulders", "chest", "arms", "waist", "legs", "trinket", "weapon"]
const SLOT_NAMES := InventoryScreen.SLOT_NAMES
const CELL_PX := 58
const TILE := Vector2(98, 116)
const DOLL_W := 196
const BAG_ROWS_SHOWN := 5
const FILTERS := [["all", "All"], ["weapon", "Weapons"], ["armour", "Armour"], ["material", "Materials"],
	["trophy", "Trophies"]]
## U1: each category tab's picture (IconBook's icon of a thing of that kind).
const FILTER_ICONS := {"all": "item.trophy_bone", "weapon": "weapon.sword", "armour": "armour.iron_hauberk",
	"material": "item.iron_ingot", "trophy": "item.ogre_tusk"}
const VALID := Color(0.45, 0.85, 0.45)
const INVALID := Color(0.85, 0.35, 0.30)
const LIFTED := Color(1.0, 0.82, 0.35)
const GOLD := Color(1.0, 0.86, 0.45)
const MOUSE_HINT := "Drag a thing onto the giant or a slot · right-click: put on / take off"

var screen: UiScreen
var player: GiantPlayer
var stats: StatsPanel
var preview: GiantPreview = null
var doll: Control
var filter := "all"
var sort_mode := "kind"
var status: Label
var sort_button: Button
var filter_buttons: Dictionary = {}
var slot_tiles: Dictionary = {}      ## slot -> SlotTile
var cells: Array[BagCell] = []
var detail_buttons: Array[Button] = []
var _cell_entries: Array = []
var _fresh: Dictionary = {}
var _held: Dictionary = {}            ## the thing picked up with Enter / A (drag data's shape), {} none
var _shown_id := ""                   ## the thing the detail shows ("" none; "slot:<slot>" a slot)
var _grid: GridContainer
var _scroll: ScrollContainer
var _detail_icon: ItemIcon
## U1: the bag's counts in its corner ("Weapons 4 · Armour 9 · Materials 23").
var counts: Label
var _detail_title: Label
var _detail_kind: Label
var _detail_body: VBoxContainer
var _body_text := ""
var _detail_row: HBoxContainer
var _combat: Label
var _empty_note: Label
var _drag_active := false
var _drop_cover: Control


func setup(p_screen: UiScreen, p: GiantPlayer, p_stats: StatsPanel) -> void:
	screen = p_screen
	player = p
	stats = p_stats


func _ready() -> void:
	name = "Inventory"
	add_theme_constant_override("separation", 14)
	mouse_filter = Control.MOUSE_FILTER_PASS
	# ---- the giant and his slots
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	add_child(left)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	left.add_child(row)
	var lcol := VBoxContainer.new()
	lcol.add_theme_constant_override("separation", 6)
	row.add_child(lcol)
	var mid := VBoxContainer.new()   # U1: the giant, and his weapon in a row along the bottom under him
	mid.add_theme_constant_override("separation", 6)
	row.add_child(mid)
	doll = Control.new()
	doll.name = "Doll"
	doll.custom_minimum_size = Vector2(DOLL_W, TILE.y * 3 + 12)
	doll.mouse_filter = Control.MOUSE_FILTER_STOP
	doll.set_drag_forwarding(Callable(), _can_drop_doll, _drop_doll)
	mid.add_child(doll)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 6)
	mid.add_child(bottom)
	var sil := InventoryScreen.Silhouette.new()
	sil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	doll.add_child(sil)
	if CharacterScreen.wants_preview():
		preview = GiantPreview.new()
		preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if low_preset():
			preview.still = true
		doll.add_child(preview)
		sil.visible = false
	# the giant takes drops through a cover laid over him only while a drag is under way (the preview's own
	# viewport would swallow them; at rest a drag on him turns him)
	_drop_cover = Control.new()
	_drop_cover.name = "DropCover"
	_drop_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drop_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drop_cover.set_drag_forwarding(Callable(), _can_drop_doll, _drop_doll)
	doll.add_child(_drop_cover)
	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 6)
	row.add_child(rcol)
	for slot: String in LEFT_SLOTS:
		lcol.add_child(_make_slot(slot))
	for slot: String in RIGHT_SLOTS:
		rcol.add_child(_make_slot(slot))
	for slot: String in BOTTOM_SLOTS:
		var t := _make_slot(slot)
		t.custom_minimum_size = Vector2(DOLL_W - 20, TILE.y)
		bottom.add_child(t)
	status = UiKit.label(MOUSE_HINT, 13, UiKit.MUTED)
	status.name = "Status"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(TILE.x * 2 + DOLL_W + 12, 40)
	left.add_child(status)
	# ---- the bag
	var bag := VBoxContainer.new()
	bag.add_theme_constant_override("separation", 6)
	bag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(bag)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	bag.add_child(head)
	var title := UiKit.label("Bag", 18, GOLD)
	title.custom_minimum_size = Vector2(44, 0)
	head.add_child(title)
	for f: Array in FILTERS:
		var b := FilterTab.new()
		b.text = str(f[1])
		b.icon_id = str(FILTER_ICONS.get(f[0], ""))
		b.add_theme_font_size_override("font_size", 13)
		b.name = "Filter_" + str(f[0])
		b.pressed.connect(set_filter.bind(str(f[0])))
		head.add_child(b)
		filter_buttons[f[0]] = b
	var under := HBoxContainer.new()   # U1: what the bag holds, counted, and the sort
	under.add_theme_constant_override("separation", 8)
	bag.add_child(under)
	counts = UiKit.label("", 13, UiKit.MUTED)
	counts.name = "Counts"
	counts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	under.add_child(counts)
	sort_button = UiKit.button(BagOrder.SORT_NAMES[sort_mode], 13)
	sort_button.name = "Sort"
	sort_button.tooltip_text = "Lay the bag out afresh: by kind, newest first or by name"
	sort_button.pressed.connect(cycle_sort)
	under.add_child(sort_button)
	_combat = UiKit.label("", 13, UiKit.WARN)
	_combat.visible = false
	bag.add_child(_combat)
	_empty_note = UiKit.label("Your bag is empty: loot from fights, titans' plates and quests lands here.", 13,
		UiKit.MUTED)
	_empty_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_note.visible = false
	bag.add_child(_empty_note)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(BagOrder.COLS * (CELL_PX + 4), BAG_ROWS_SHOWN * (CELL_PX + 4))
	_scroll.follow_focus = true
	_scroll.set_drag_forwarding(Callable(), _can_drop_bag, _drop_bag)
	bag.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = BagOrder.COLS
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_grid)
	# the detail
	var det := UiKit.panel(Color(0.12, 0.13, 0.16, 0.95))
	det.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag.add_child(det)
	var dbox := VBoxContainer.new()   # (the head - icon, name, kind, buttons - then the lines under it at full width,
	dbox.add_theme_constant_override("separation", 6)   # so the buttons stay in the panel however long the lines run)
	det.add_child(dbox)
	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 10)
	dbox.add_child(dh)
	_detail_icon = ItemIcon.new()
	_detail_icon.custom_minimum_size = Vector2(72, 72)
	_detail_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_icon.visible = false
	dh.add_child(_detail_icon)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 2)
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh.add_child(dv)
	_detail_title = UiKit.label("", 17, GOLD)
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_detail_title)
	_detail_kind = UiKit.label("", 12, UiKit.MUTED)
	dv.add_child(_detail_kind)
	_detail_row = HBoxContainer.new()
	_detail_row.add_theme_constant_override("separation", 8)
	dv.add_child(_detail_row)
	_detail_body = VBoxContainer.new()
	_detail_body.add_theme_constant_override("separation", 1)
	dbox.add_child(_detail_body)


static func low_preset() -> bool:
	return Settings.graphics_quality == "low"


func _make_slot(slot: String) -> SlotTile:
	var t := SlotTile.new()
	t.page = self
	t.slot = slot
	t.name = "Slot_" + slot
	t.custom_minimum_size = TILE
	slot_tiles[slot] = t
	return t


# --------------------------------------------------------------------------- the page's life

## When the tab shows (and when the screen opens on it).
func on_shown() -> void:
	refresh()
	_refresh_preview()


## The marks of what is new are taken when the screen opens (InventoryScreen.fresh_ids).
func take_fresh() -> void:
	_fresh = InventoryScreen.fresh_ids()


func refresh() -> void:
	if _grid == null:
		return
	var why := blocked()
	_combat.text = why + ": you can look, but armour and weapons change out of a fight." if why != "" else ""
	_combat.visible = why != ""
	for f: Variant in filter_buttons:
		UiKit.set_tab_open(filter_buttons[f], str(f) == filter)
	sort_button.text = str(BagOrder.SORT_NAMES[sort_mode])
	_refresh_slots()
	_refresh_bag()
	_empty_note.visible = not _has_things()
	_show_detail(_shown_id)
	if stats != null:
		stats.refresh()
	if screen != null and screen.is_inside_tree():
		screen.refresh_focus()


func _refresh_slots() -> void:
	var eq: Dictionary = GameSession.expansion.get("equipment", {})
	for t: Dictionary in InventoryScreen.worn_tiles(player):
		var tile: SlotTile = slot_tiles.get(str(t.slot))
		if tile == null:
			continue
		tile.item = str(t.id)
		tile.hidden_piece = str(t.slot) != "weapon" and str(t.id) != "" and Armour.is_hidden(eq, str(t.slot))
		tile.set_content(str(t.id), str(t.text), Armour.tier_of(eq, str(t.id)) if str(t.id).begins_with("armour.") else 0)
		tile.set_state(_slot_state(str(t.slot)))


func _refresh_bag() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	cells.clear()
	var entries := InventoryScreen.bag_entries(player)
	if counts != null:
		counts.text = count_text(entries)
	var bag := BagOrder.live()
	var arranged := BagOrder.arrange(entries, bag)
	if filter == "all":
		_cell_entries = arranged
	else:
		_cell_entries = []
		for e: Variant in arranged:
			if e is Dictionary and not (e as Dictionary).is_empty() and _matches(e):
				_cell_entries.append(e)
		while _cell_entries.size() < BagOrder.COLS * BAG_ROWS_SHOWN or _cell_entries.size() % BagOrder.COLS != 0:
			_cell_entries.append({})
	for i in _cell_entries.size():
		var c := BagCell.new()
		c.page = self
		c.index = i
		c.custom_minimum_size = Vector2(CELL_PX, CELL_PX)
		_grid.add_child(c)
		var e: Dictionary = _cell_entries[i]
		c.set_entry(e, _fresh.has(str(e.get("id", ""))), e.get("id", "") == _held.get("id", "-"))
		cells.append(c)


## U1: the bag's counts in its corner: "Weapons 4  ·  Armour 9  ·  Materials 23  ·  Trophies 2" (a stack counts its
## number).
static func count_text(entries: Array) -> String:
	var n := {"weapon": 0, "armour": 0, "material": 0, "trophy": 0}
	for e: Variant in entries:
		if not (e is Dictionary) or (e as Dictionary).is_empty():
			continue
		var k := str(e.get("kind", ""))
		k = "trophy" if k in ["trophy", "quest", "key"] else k
		if n.has(k):
			n[k] = int(n[k]) + maxi(1, int(e.get("count", 1)))
	return "Weapons %d  ·  Armour %d  ·  Materials %d  ·  Trophies %d" % [n.weapon, n.armour, n.material, n.trophy]


func _matches(e: Dictionary) -> bool:
	match filter:
		"trophy":
			return str(e.kind) in ["trophy", "quest", "key"]
		_:
			return str(e.kind) == filter


## The ids in the bag's cells, in order ("" an empty cell; tests).
func cell_ids() -> Array:
	var out: Array = []
	for e: Dictionary in _cell_entries:
		out.append(str(e.get("id", "")))
	return out


## The cell holding `id` (null when none).
func cell_of(id: String) -> BagCell:
	for c in cells:
		if c.id == id:
			return c
	return null


func set_filter(f: String) -> void:
	filter = f
	refresh()


## Lays the bag out afresh by the next sort (by kind, newest, name).
func cycle_sort() -> void:
	sort_mode = BagOrder.SORTS[(BagOrder.SORTS.find(sort_mode) + 1) % BagOrder.SORTS.size()]
	BagOrder.sort(InventoryScreen.bag_entries(player), BagOrder.live(), sort_mode)
	refresh()
	if sort_button.is_inside_tree():
		sort_button.grab_focus()


func first_focus() -> Control:
	for c in cells:
		if c.id != "":
			return c
	return slot_tiles["head"]


## Rows: the bag's tabs and sort; then each of the five slot rows (U1: the weapon's last) with the bag's rows beside
## them; the rest of the bag; the detail's buttons.
func focus_rows() -> Array:
	var rows: Array = []
	var top: Array = []
	for f: Array in FILTERS:
		top.append(filter_buttons[f[0]])
	top.append(sort_button)
	rows.append(top)
	var bag_rows: Array = []
	for i in range(0, cells.size(), BagOrder.COLS):
		bag_rows.append(cells.slice(i, mini(i + BagOrder.COLS, cells.size())))
	# U1: the slots' rows as they stand - head | waist, shoulders | legs, chest | trinket, arms, then the weapon under
	# the giant - each with the bag's row beside it
	var slot_rows: Array = [[slot_tiles.head, slot_tiles.waist], [slot_tiles.shoulders, slot_tiles.legs],
		[slot_tiles.chest, slot_tiles.trinket], [slot_tiles.arms], [slot_tiles.weapon]]
	for k in slot_rows.size():
		var r: Array = (slot_rows[k] as Array).duplicate()
		if k < bag_rows.size():
			r.append_array(bag_rows[k])
		rows.append(r)
	for k in range(slot_rows.size(), bag_rows.size()):
		rows.append(bag_rows[k])
	if not detail_buttons.is_empty():
		rows.append(detail_buttons.duplicate())
	return rows


func nav_hint(pad: bool) -> String:
	if pad:
		if not _held.is_empty():
			return "Move to a slot or a cell     A: place     B: put it back"
		return "A: pick up / place     X: put on / take off     LB / RB: tabs     B: close"
	if not _held.is_empty():
		return "Arrows: move to a slot or a cell     Enter: place     Esc: put it back"
	return "Drag to equip or move     Right-click or F: put on / take off     Enter: pick up     Q / E: tabs     Esc: close"


## The current fight's refusal ("" out of one).
func blocked() -> String:
	return InventoryScreen.blocked_reason(player)


# --------------------------------------------------------------------------- what may go where

## Why the drag or pick `data` cannot land on slot `slot` ("" when it can).
func refusal_for_slot(slot: String, data: Dictionary) -> String:
	var why := blocked()
	if str(data.get("from", "")) == "slot":
		return "" if str(data.get("slot", "")) == slot else "Take it off by dropping it on the bag."
	var id := str(data.get("id", ""))
	var rec := GameData.get_record(id)
	var name := str(rec.get("display_name", id))
	match str(rec.get("type", "")):
		"armour":
			var want := str(rec.get("slot", ""))
			if want != slot:
				return "%s go%s on the %s, not the %s." % [name, "" if name.ends_with("s") else "es",
					str(SLOT_NAMES.get(want, want)).to_lower(), str(SLOT_NAMES.get(slot, slot)).to_lower()] \
					if slot != "weapon" else "%s is armour: it goes on the %s." % [name, str(SLOT_NAMES.get(want, want)).to_lower()]
			if why != "":
				return why + "."
			var blocked_armour := Armour.change_blocked()
			return blocked_armour
		"weapon":
			if slot != "weapon":
				return "The %s is a weapon: drop it on the weapon slot or the giant." % name
			if why != "":
				return why + "."
			if player == null or player.equipment == null:
				return "No giant to hold it."
			var check: Dictionary = player.equipment.can_equip(id)
			return "" if bool(check.ok) else str(check.message)
	return "%s cannot be worn or held." % name


## Where `data` goes on the giant himself: its own slot ("" when it is not worn at all).
static func slot_for(data: Dictionary) -> String:
	var rec := GameData.get_record(str(data.get("id", "")))
	match str(rec.get("type", "")):
		"armour":
			return str(rec.get("slot", ""))
		"weapon":
			return "weapon"
	return ""


## A warning that does not refuse (a weapon too small for the giant now: it still goes in his hand).
func warning_for(data: Dictionary) -> String:
	var rec := GameData.get_record(str(data.get("id", "")))
	if str(rec.get("type", "")) == "weapon" and player != null and PlayerEquipment.too_small_at(rec, player.growth_stage):
		return "Too small for your size: it fits up to stage %d and hits for less." % int(rec.get("fit_max_stage", 6))
	return ""


func _slot_state(slot: String) -> String:
	var data := _drag_data()
	if data.is_empty():
		return "lifted" if not _held.is_empty() and str(_held.get("slot", "")) == slot else ""
	if str(data.get("from", "")) == "slot":
		return "lifted" if str(data.get("slot", "")) == slot else ""
	if slot_for(data) != slot:
		return "dim"
	return "valid" if refusal_for_slot(slot, data) == "" else "invalid"


## The drag under way, or the thing held with Enter / A ({} none).
func _drag_data() -> Dictionary:
	if _drag_active and is_inside_tree():
		var d: Variant = get_viewport().gui_get_drag_data()
		if d is Dictionary and str((d as Dictionary).get("h1", "")) == "bag":
			return d
	return _held


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		var d: Variant = get_viewport().gui_get_drag_data() if is_inside_tree() else null
		_drag_active = d is Dictionary and str((d as Dictionary).get("h1", "")) == "bag"
		if _drop_cover != null:
			_drop_cover.mouse_filter = Control.MOUSE_FILTER_STOP if _drag_active else Control.MOUSE_FILTER_IGNORE
		if _drag_active:
			_refresh_slots()
			_say(_drag_say(d), UiKit.TEXT)
	elif what == NOTIFICATION_DRAG_END:
		if _drop_cover != null:
			_drop_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _drag_active:
			_drag_active = false
			if is_inside_tree():
				_refresh_slots()


func _drag_say(d: Dictionary) -> String:
	if str(d.get("from", "")) == "slot":
		return "Drop it on the bag to take it off."
	var s := slot_for(d)
	if s == "":
		return "Drop it on another cell to move it."
	var why := refusal_for_slot(s, d)
	return why if why != "" else "Drop it on the giant or the lit %s slot." % str(SLOT_NAMES.get(s, s)).to_lower()


# --------------------------------------------------------------------------- dropping

func _can_drop_doll(_at: Vector2, data: Variant) -> bool:
	if not (data is Dictionary) or str((data as Dictionary).get("h1", "")) != "bag":
		return false
	var s := slot_for(data)
	if str(data.get("from", "")) == "slot":
		return false
	var why := refusal_for_slot(s, data) if s != "" else "%s cannot be worn or held." % _name_of(str(data.get("id", "")))
	if why != "":
		_say(why, UiKit.BAD)
	else:
		_say(("Put on: %s" % _name_of(str(data.id))) + ("  (%s)" % warning_for(data) if warning_for(data) != "" else ""),
			UiKit.GOOD)
	return why == ""


func _drop_doll(_at: Vector2, data: Variant) -> void:
	drop_on_slot(slot_for(data), data)


func can_drop_on_slot(slot: String, data: Variant) -> bool:
	if not (data is Dictionary) or str((data as Dictionary).get("h1", "")) != "bag":
		return false
	if str(data.get("from", "")) == "slot" and str(data.get("slot", "")) == slot:
		return false
	var why := refusal_for_slot(slot, data)
	_say(why if why != "" else "Put on: %s" % _name_of(str(data.get("id", ""))), UiKit.BAD if why != "" else UiKit.GOOD)
	return why == ""


## Puts the dragged or held thing `data` on slot `slot`: {ok, message} (refusals say why and change nothing).
func drop_on_slot(slot: String, data: Dictionary) -> Dictionary:
	var why := refusal_for_slot(slot, data)
	if why != "":
		_say(why, UiKit.BAD)
		return {"ok": false, "message": why}
	if str(data.get("from", "")) == "slot":
		return {"ok": false, "message": ""}
	return put_on(str(data.get("id", "")))


func _can_drop_bag(_at: Vector2, data: Variant) -> bool:
	if not (data is Dictionary) or str((data as Dictionary).get("h1", "")) != "bag":
		return false
	if str(data.get("from", "")) != "slot":
		return false
	var why := take_off_refusal(str(data.get("slot", "")))
	_say(why if why != "" else "Take off: %s" % _name_of(str(data.get("id", ""))), UiKit.BAD if why != "" else UiKit.GOOD)
	return why == ""


func _drop_bag(_at: Vector2, data: Variant) -> void:
	take_off(str((data as Dictionary).get("slot", "")))


func can_drop_on_cell(index: int, data: Variant) -> bool:
	if not (data is Dictionary) or str((data as Dictionary).get("h1", "")) != "bag":
		return false
	if str(data.get("from", "")) == "slot":
		return _can_drop_bag(Vector2.ZERO, data)
	if int(data.get("index", -1)) == index:
		return false
	_say("Move %s here" % _name_of(str(data.get("id", ""))) + (" (they swap)" if index < cells.size()
		and cells[index].id != "" else ""), UiKit.TEXT)
	return true


## Drops `data` on bag cell `index`: a slot's piece comes off; a bag thing moves there (swapping with what is there).
func drop_on_cell(index: int, data: Dictionary) -> Dictionary:
	if str(data.get("from", "")) == "slot":
		return take_off(str(data.get("slot", "")))
	return move_thing(str(data.get("id", "")), index)


## Moves bag thing `id` to cell `index` of the cells shown (swapping with what is there); saved with the game.
func move_thing(id: String, index: int) -> Dictionary:
	var bag := BagOrder.live()
	var order: Array = bag.order
	var from := order.find(id)
	if from < 0:
		return {"ok": false, "message": ""}
	var to := index
	if filter != "all":   # a filtered view shows a compact list: swap with the thing in that cell, if any
		var other := str(_cell_entries[index].get("id", "")) if index < _cell_entries.size() else ""
		if other == "" or other == id:
			return {"ok": false, "message": ""}
		to = order.find(other)
	var ok := BagOrder.move(bag, from, to)
	refresh()
	if ok:
		_say("Moved: %s" % _name_of(id), UiKit.TEXT)
		_focus_id(id)
	return {"ok": ok, "message": ""}


# --------------------------------------------------------------------------- putting on and taking off

## Puts bag thing `id` on (a weapon in hand, a piece in its slot): {ok, message}.
func put_on(id: String) -> Dictionary:
	var s := slot_for({"id": id})
	var why := refusal_for_slot(s, {"id": id}) if s != "" else "%s cannot be worn or held." % _name_of(id)
	var out: Dictionary
	if why != "":
		out = {"ok": false, "message": why}
	elif s == "weapon":
		out = player.equipment.equip_weapon(id)
	else:
		out = CharacterScreen.apply_option(player, s, id)
	_after_change(out)
	if bool(out.ok):
		_focus_slot(s)
	return out


## Why slot `slot`'s piece cannot come off now ("" when it can).
func take_off_refusal(slot: String) -> String:
	if slot == "weapon":
		return "A giant always holds a weapon: drop another on this slot to change it."
	var why := blocked()
	if why != "":
		return why + "."
	if str((GameSession.expansion.get("equipment", {}).get("slots", {}) as Dictionary).get(slot, "")) == "":
		return "Nothing to take off."
	return Armour.change_blocked()


## Takes slot `slot`'s piece off (into the bag): {ok, message}.
func take_off(slot: String) -> Dictionary:
	var why := take_off_refusal(slot)
	var out: Dictionary = {"ok": false, "message": why} if why != "" else CharacterScreen.apply_option(player, slot, "-")
	_after_change(out)
	return out


## Shows or hides slot `slot`'s piece on the giant (it still counts).
func toggle_shown(slot: String) -> void:
	var eq := CharacterScreen._equipment()
	if str(eq.slots.get(slot, "")) == "":
		return
	Armour.set_hidden(eq, slot, not Armour.is_hidden(eq, slot))
	Armour.refresh_player(player)
	Events.armour_changed.emit(Sim.tick, "hidden" if Armour.is_hidden(eq, slot) else "shown", str(eq.slots.get(slot, "")))
	_say(("Hidden on the giant (it still counts): %s" if Armour.is_hidden(eq, slot) else "Shown on the giant: %s")
		% _name_of(str(eq.slots.get(slot, ""))), UiKit.TEXT)
	refresh()
	_refresh_preview()


## Right-click, double-click, F or pad X on a cell or a slot: put on or take off at once.
func quick(id: String, slot := "") -> Dictionary:
	if slot != "":
		return take_off(slot)
	return put_on(id)


func _after_change(out: Dictionary) -> void:
	_held = {}
	refresh()
	_refresh_preview()
	_say(str(out.get("message", "")), UiKit.GOOD if bool(out.get("ok", false)) else UiKit.BAD)
	if stats != null:
		stats.clear_delta()


# --------------------------------------------------------------------------- pick up and place (keyboard, pad)

## Enter / A on a cell or a slot: picks the thing up, or places what is held there.
func press_cell(index: int) -> void:
	var e: Dictionary = _cell_entries[index] if index < _cell_entries.size() else {}
	if not _held.is_empty():
		var held := _held
		_held = {}
		drop_on_cell(index, held)
		return
	if e.is_empty():
		return
	_held = {"h1": "bag", "from": "bag", "id": str(e.id), "index": index}
	_refresh_slots()
	var s := slot_for(_held)
	_say("Holding %s: move to %s and press Enter / A to place it, Esc / B to put it back." % [str(e.name),
		"the lit %s slot or another cell" % str(SLOT_NAMES.get(s, s)).to_lower() if s != "" else "another cell"],
		LIFTED)
	if cell_of(str(e.id)) != null:
		cell_of(str(e.id)).set_lifted(true)


func press_slot(slot: String) -> void:
	if not _held.is_empty():
		var held := _held
		_held = {}
		if str(held.get("from", "")) == "slot":
			_say("", UiKit.TEXT)
			_refresh_slots()
			return
		drop_on_slot(slot, held)
		return
	var tile: SlotTile = slot_tiles.get(slot)
	if tile == null or tile.item == "" or slot == "weapon":
		_show_detail("slot:" + slot)
		return
	_held = {"h1": "bag", "from": "slot", "slot": slot, "id": tile.item}
	_refresh_slots()
	_say("Holding %s: move to the bag and press Enter / A to take it off, Esc / B to keep it on." % _name_of(tile.item),
		LIFTED)


## Esc / B while holding something puts it back (true); false when nothing was held.
func cancel_pick() -> bool:
	if _held.is_empty():
		return false
	_held = {}
	refresh()
	_say("Put back.", UiKit.MUTED)
	return true


func holding() -> Dictionary:
	return _held.duplicate()


func handle_key(event: InputEvent) -> bool:
	var quick_key := false
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
			and (event as InputEventKey).physical_keycode == KEY_F:
		quick_key = true
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed \
			and (event as InputEventJoypadButton).button_index == JOY_BUTTON_X:
		quick_key = true
	if not quick_key:
		return false
	# F / X acts on what the detail shows (its "[F] Put on" or "[F] Take off" button): the mouse may have moved the
	# detail to another thing than the focused cell. The focused cell or slot only when the detail shows nothing.
	if _shown_id.begins_with("slot:"):
		var tile: SlotTile = slot_tiles.get(_shown_id.substr(5))
		if tile != null and tile.item != "" and tile.slot != "weapon":
			quick("", tile.slot)
			return true
		return false
	if _shown_id != "":
		if _entry(_shown_id).is_empty():
			return false
		quick(_shown_id)
		return true
	var f := get_viewport().gui_get_focus_owner()
	if f is BagCell and (f as BagCell).id != "":
		quick((f as BagCell).id)
		return true
	if f is SlotTile and (f as SlotTile).item != "":
		quick("", (f as SlotTile).slot)
		return true
	return false


# --------------------------------------------------------------------------- the detail and the differences

## Shows `key` in the detail (a bag thing's id, or "slot:<slot>"), and its change in the stats panel.
func _show_detail(key: String) -> void:
	_shown_id = key
	for b in detail_buttons:
		b.queue_free()
	detail_buttons.clear()
	if _detail_title == null:
		return
	if key == "":
		_detail_icon.visible = false
		_detail_title.text = "Your bag"
		HudKit.set_font_color(_detail_title, GOLD)
		_detail_kind.text = ""
		_set_body(PackedStringArray(["Hover over or move to a thing to see it here. Loot from fights, titans' plates and "
			+ "quests lands in the bag." if not _has_things() else "Hover over or move to a thing to see what it is and does."]))
		return
	if key.begins_with("slot:"):
		var slot := key.substr(5)
		var tile: SlotTile = slot_tiles.get(slot)
		var item := tile.item if tile != null else ""
		_detail_icon.visible = true
		if item != "":
			_detail_icon.set_thing(item)
		else:
			_detail_icon.set_empty_slot(slot)
		_detail_title.text = "%s: %s" % [str(SLOT_NAMES.get(slot, slot)), _name_of(item) if item != "" else "empty"]
		HudKit.set_font_color(_detail_title, GOLD)
		_detail_kind.text = IconBook.kind_line(item) if item != "" else ""
		HudKit.set_font_color(_detail_kind, UiKit.MUTED)
		var lines := PackedStringArray()
		if item != "":
			lines.append(_words(item))
			if slot != "weapon":
				lines.append_array(CharacterScreen.compare_lines(player, slot, "-"))
		else:
			lines.append("Drag a %s from the bag here, or onto the giant." % ("weapon" if slot == "weapon"
				else "%s piece" % str(SLOT_NAMES.get(slot, slot)).to_lower()))
		_set_body(lines)
		if item != "" and slot != "weapon":
			_detail_button(UiKit.prompt("Take off", "F", "X"), take_off.bind(slot))
			var eq: Dictionary = GameSession.expansion.get("equipment", {})
			_detail_button("Show on the giant" if Armour.is_hidden(eq, slot) else "Hide on the giant",
				toggle_shown.bind(slot))
		if stats != null:
			if item != "" and slot != "weapon":
				var after := (GameSession.expansion.get("equipment", {}) as Dictionary).duplicate(true)
				Armour.unequip(after, slot)
				stats.show_delta(StatsPanel.snapshot(player, after), "If you take off %s:" % _name_of(item))
			else:
				stats.clear_delta()
		return
	var e := _entry(key)
	if e.is_empty():
		_show_detail("")
		return
	_detail_icon.visible = true
	_detail_icon.set_thing(key, int(e.count), false)
	_detail_title.text = str(e.name) + ("  x%d" % int(e.count) if int(e.count) > 1 else "")
	var sp := IconBook.spec(key)
	HudKit.set_font_color(_detail_title, IconBook.RARITY_COLORS[clampi(int(sp.rarity), 0, 4)].lightened(0.15))
	_detail_kind.text = IconBook.kind_line(key) + ("  ·  new" if _fresh.has(key) else "")
	HudKit.set_font_color(_detail_kind, IconBook.RARITY_COLORS[clampi(int(sp.rarity), 0, 4)])
	_set_body(detail_lines(key))
	if str(e.kind) in ["armour", "weapon"]:
		_detail_button(UiKit.prompt("Put on", "F", "X"), put_on.bind(key))
	if stats != null:
		var after := after_snapshot(key)
		if after.is_empty():
			stats.clear_delta()
		else:
			stats.show_delta(after, "If you put on %s:" % str(e.name))


## The detail's lines, each in its colour: a number that gets better green, worse red, a warning amber.
func _set_body(lines: PackedStringArray) -> void:
	_body_text = "\n".join(lines)
	lines = split_pairs(lines)
	for c in _detail_body.get_children():
		_detail_body.remove_child(c)
		c.queue_free()
	for l: String in lines:
		var color := line_color(l)
		var lab := UiKit.label(l, 14 if _detail_body.get_child_count() == 0 else 13, color)
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.custom_minimum_size = Vector2(440, 0)
		var dir := 1 if color == UiKit.GOOD else (-1 if color == UiKit.BAD else 0)
		if dir == 0:
			_detail_body.add_child(lab)
			continue
		# U1: a number that gets better with a green up arrow, worse with a red down arrow
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		var arrow := StatArrow.new()
		arrow.up = dir > 0
		r.add_child(arrow)
		lab.custom_minimum_size = Vector2(420, 0)
		r.add_child(lab)
		_detail_body.add_child(r)


## compare_lines puts two numbers on a line ("Poise ...: better    Weight ...: worse"): one a line, each its colour.
static func split_pairs(lines: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for l: String in lines:
		if l.contains("    ") and (l.contains(": better") or l.contains(": worse") or l.contains(" -> ")):
			for part: String in l.split("    ", false):
				out.append(part.strip_edges())
		else:
			out.append(l)
	return out


static func line_color(l: String) -> Color:
	if l.ends_with(": better") or l.ends_with("- better"):
		return UiKit.GOOD
	if l.ends_with(": worse") or l.ends_with("- worse"):
		return UiKit.BAD
	if l.begins_with("Too small") or l.contains("needs a stage") or l.begins_with("You are too small"):
		return UiKit.WARN
	return UiKit.TEXT


func _has_things() -> bool:
	for e: Dictionary in _cell_entries:
		if not e.is_empty():
			return true
	return false


func _detail_button(text: String, cb: Callable) -> void:
	var b := UiKit.button(text, 14)
	b.pressed.connect(cb)
	_detail_row.add_child(b)
	detail_buttons.append(b)


## The detail's lines for bag thing `id`: its words, then what it does (an armour piece's numbers before -> after, a
## weapon's damage and fit) and any warning.
func detail_lines(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var w := _words(id)
	if w != "":
		out.append(w)
	var rec := GameData.get_record(id)
	match str(rec.get("type", "")):
		"armour":
			var lines := CharacterScreen.compare_lines(player, str(rec.get("slot", "")), id)
			if lines.size() > 1:
				out.append_array(lines.slice(1))   # (its first line is the piece's own name)
		"weapon":
			var now := StatsPanel.snapshot(player)
			out.append("Damage x%.2f (now x%.2f)    Fits up to stage %d" % [float(rec.get("damage_multiplier", 1.0)),
				float(now.get("damage", 1.0)), int(rec.get("fit_max_stage", 6))])
			var warn := warning_for({"id": id})
			if warn != "":
				out.append(warn)
			if player != null and player.equipment != null:
				var check: Dictionary = player.equipment.can_equip(id)
				if not bool(check.ok) and str(check.reason) != "busy":
					out.append(str(check.message))
	return out


## The giant's numbers with bag thing `id` on instead ({} for a thing that is not worn).
func after_snapshot(id: String) -> Dictionary:
	var rec := GameData.get_record(id)
	match str(rec.get("type", "")):
		"armour":
			var after := (GameSession.expansion.get("equipment", {}) as Dictionary).duplicate(true)
			if after.is_empty():
				after = Armour.empty()
			Armour.equip(after, id)
			return StatsPanel.snapshot(player, after)
		"weapon":
			return StatsPanel.snapshot(player, null, id)
	return {}


## A thing's words as the player reads them (CharacterScreen.material_text: no package tag, its first sentence).
static func _words(id: String) -> String:
	return CharacterScreen.material_text(GameData.get_record(id))


static func _name_of(id: String) -> String:
	if id == "":
		return ""
	var rec := GameData.get_record(id)
	if str(rec.get("type", "")) == "armour":
		return Armour.piece_name(id, Armour.tier_of(GameSession.expansion.get("equipment", {}), id))
	return str(rec.get("display_name", id))


func _entry(id: String) -> Dictionary:
	for e: Dictionary in _cell_entries:
		if str(e.get("id", "")) == id:
			return e
	for e: Dictionary in InventoryScreen.bag_entries(player):
		if str(e.id) == id:
			return e
	return {}


## The empty bag's words ("" while it holds something; tests).
func empty_text() -> String:
	return _empty_note.text if _empty_note != null and _empty_note.visible else ""


## The detail's text (tests).
func detail_text() -> String:
	return "%s\n%s\n%s" % [_detail_title.text, _detail_kind.text, _body_text] if _detail_title != null else ""


func status_text() -> String:
	return status.text if status != null else ""


func _say(text: String, color: Color) -> void:
	if status == null:
		return
	status.text = text if text != "" else MOUSE_HINT
	status.add_theme_color_override("font_color", color if text != "" else UiKit.MUTED)


func _focus_id(id: String) -> void:
	var c := cell_of(id)
	if c != null and c.is_visible_in_tree():
		c.grab_focus()


func _focus_slot(slot: String) -> void:
	var t: SlotTile = slot_tiles.get(slot)
	if t != null and t.is_visible_in_tree():
		t.grab_focus()


func _refresh_preview() -> void:
	if preview == null or player == null or not is_instance_valid(player):
		return
	var rec: Dictionary = player.appearance.record() if player.appearance != null else Appearance.resolve(GameSession.character)
	var anc: String = player.appearance.ancestry() if player.appearance != null else ""
	preview.apply_look(Armour.look_of(rec, CharacterScreen._equipment(), anc))
	if preview.still:
		preview.render_once()


func set_preview_profile() -> void:
	if preview != null and player != null and is_instance_valid(player):
		preview.set_game_profile(player.profile)


## The tooltip of bag thing `id`: its icon, name, kind and rarity, words and what it would change.
func tooltip_for(id: String) -> Control:
	var p := UiKit.panel(Color(0.08, 0.09, 0.11, 0.98))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var ic := ItemIcon.of(id)
	ic.custom_minimum_size = Vector2(48, 48)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	h.add_child(v)
	v.add_child(UiKit.label(_name_of(id), 15, GOLD))
	var kind := UiKit.label(IconBook.kind_line(id), 12, IconBook.RARITY_COLORS[clampi(int(IconBook.spec(id).rarity), 0, 4)])
	v.add_child(kind)
	for l: String in split_pairs(detail_lines(id)):
		var lab := UiKit.label(l, 12, line_color(l))
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.custom_minimum_size = Vector2(300, 0)
		v.add_child(lab)
	return p


# --------------------------------------------------------------------------- the cells and slots

## A bag cell: its thing's icon and count; a drag source and target; hover and focus show it.
class BagCell:
	extends Button

	var page: InventoryPage
	var index := 0
	var id := ""
	var icon_node: ItemIcon = null
	var _mouse := false

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		pressed.connect(_on_pressed)
		# (hover and focus show the thing once: a click is a hover then a focus, and the same thing is not rebuilt)
		focus_entered.connect(func() -> void:
			if page._shown_id != id:
				page._show_detail(id))
		mouse_entered.connect(func() -> void:
			if id != "" and page._shown_id != id:
				page._show_detail(id))
		gui_input.connect(_on_input)

	func set_entry(e: Dictionary, fresh: bool, lifted: bool) -> void:
		id = str(e.get("id", ""))
		name = ("Cell_" + id.replace(".", "_")) if id != "" else "Cell_empty_%d" % index
		_style(Color(0.13, 0.14, 0.17, 0.95) if id != "" else Color(0.09, 0.10, 0.12, 0.9))
		if id != "":
			icon_node = ItemIcon.of(id, int(e.get("count", 1)), fresh)
			icon_node.name = "Icon"
			icon_node.tier = Armour.tier_of(GameSession.expansion.get("equipment", {}), id) if id.begins_with("armour.") else 0
			icon_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			icon_node.offset_left = 3
			icon_node.offset_top = 3
			icon_node.offset_right = -3
			icon_node.offset_bottom = -3
			add_child(icon_node)
			tooltip_text = str(e.get("name", id))
		set_lifted(lifted)

	func set_lifted(on: bool) -> void:
		if on:
			add_theme_stylebox_override("normal", InventoryPage._box(Color(0.30, 0.25, 0.12, 0.97), InventoryPage.LIFTED))
		elif id != "":
			_style(Color(0.13, 0.14, 0.17, 0.95))

	func _style(base: Color) -> void:
		add_theme_stylebox_override("normal", InventoryPage._box(base, Color(1, 1, 1, 0.08)))
		add_theme_stylebox_override("hover", InventoryPage._box(base.lightened(0.10), Color(1, 1, 1, 0.35)))
		add_theme_stylebox_override("pressed", InventoryPage._box(base.lightened(0.16), Color(1, 1, 1, 0.4)))
		add_theme_stylebox_override("focus", InventoryPage._focus_box())
		add_theme_stylebox_override("disabled", InventoryPage._box(base.darkened(0.2), Color(1, 1, 1, 0.05)))

	func _make_custom_tooltip(_for_text: String) -> Object:
		return page.tooltip_for(id) if id != "" else null

	func _on_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb == null or not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse = true
			if mb.double_click and id != "":
				page.quick(id)
				accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and id != "":
			page.quick(id)
			accept_event()

	func _on_pressed() -> void:
		if _mouse:
			_mouse = false
			if page._held.is_empty():
				page._show_detail(id)
				return
		page.press_cell(index)

	func _get_drag_data(_at: Vector2) -> Variant:
		_mouse = false
		if id == "":
			return null
		var ghost := ItemIcon.of(id)
		ghost.custom_minimum_size = Vector2(56, 56)
		ghost.size = Vector2(56, 56)
		ghost.position = Vector2(-28, -28)
		var holder := Control.new()
		holder.add_child(ghost)
		set_drag_preview(holder)
		return {"h1": "bag", "from": "bag", "id": id, "index": index}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return page.can_drop_on_cell(index, data)

	func _drop_data(_at: Vector2, data: Variant) -> void:
		page.drop_on_cell(index, data)


## A worn slot: the piece's icon and name (or the slot's outline), lit while a drag it accepts is under way.
class SlotTile:
	extends Button

	var page: InventoryPage
	var slot := ""
	var item := ""
	var hidden_piece := false
	var _icon: ItemIcon
	var _name: Label
	var _cap: Label
	var _eye: Label
	var _state := ""
	var _mouse := false

	func _ready() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_STOP
		var col := VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.offset_top = 4
		col.offset_bottom = -4
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 1)
		add_child(col)
		_cap = UiKit.label(str(InventoryScreen.SLOT_NAMES.get(slot, slot)), 12, UiKit.MUTED)
		_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(_cap)
		_icon = ItemIcon.of_slot(slot)
		_icon.name = "Icon"
		_icon.custom_minimum_size = Vector2(0, 52)
		col.add_child(_icon)
		_name = UiKit.label("", 12)
		_name.name = "Name"
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_name.max_lines_visible = 2
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_name.custom_minimum_size = Vector2(InventoryPage.TILE.x - 8, 0)
		col.add_child(_name)
		_eye = UiKit.label("hidden", 10, UiKit.WARN)
		_eye.position = Vector2(4, 4)
		_eye.visible = false
		add_child(_eye)
		pressed.connect(_on_pressed)
		focus_entered.connect(func() -> void:
			if page._shown_id != "slot:" + slot:
				page._show_detail("slot:" + slot))
		mouse_entered.connect(func() -> void:
			if page._shown_id != "slot:" + slot:
				page._show_detail("slot:" + slot))
		gui_input.connect(_on_input)
		set_state("")

	func set_content(id: String, text: String, tier := 0) -> void:
		item = id
		if _icon == null:
			return
		if id != "":
			_icon.set_thing(id)
			_icon.tier = tier
		else:
			_icon.set_empty_slot(slot)
		_name.text = text
		_name.add_theme_color_override("font_color", UiKit.TEXT if id != "" else UiKit.MUTED)
		_eye.visible = hidden_piece
		tooltip_text = "%s: %s" % [str(InventoryScreen.SLOT_NAMES.get(slot, slot)), text]

	## "" plain, "valid" (a drag it accepts), "invalid" (one meant for it that cannot land: red), "dim" (a drag for
	## another slot) or "lifted" (its own piece held).
	func set_state(st: String) -> void:
		_state = st
		var base := UiKit.BG_LIGHT
		var rim := Color(1, 1, 1, 0.10)
		match st:
			"valid":
				base = Color(0.14, 0.24, 0.14, 0.97)
				rim = InventoryPage.VALID
			"invalid":
				base = Color(0.26, 0.12, 0.11, 0.97)
				rim = InventoryPage.INVALID
			"lifted":
				base = Color(0.30, 0.25, 0.12, 0.97)
				rim = InventoryPage.LIFTED
		add_theme_stylebox_override("normal", InventoryPage._box(base, rim, 2 if st in ["valid", "invalid", "lifted"] else 1))
		add_theme_stylebox_override("hover", InventoryPage._box(base.lightened(0.08), rim if st != "" else Color(1, 1, 1, 0.35), 2))
		add_theme_stylebox_override("pressed", InventoryPage._box(base.lightened(0.14), rim, 2))
		add_theme_stylebox_override("focus", InventoryPage._focus_box())
		modulate = Color(1, 1, 1, 0.45) if st == "dim" else Color.WHITE

	func state() -> String:
		return _state

	func _on_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb == null or not mb.pressed:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse = true
			if mb.double_click and item != "" and slot != "weapon":
				page.quick("", slot)
				accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and item != "" and slot != "weapon":
			page.quick("", slot)
			accept_event()

	func _on_pressed() -> void:
		if _mouse:
			_mouse = false
			if page._held.is_empty():
				page._show_detail("slot:" + slot)
				return
		page.press_slot(slot)

	func _get_drag_data(_at: Vector2) -> Variant:
		_mouse = false
		if item == "":
			return null
		var ghost := ItemIcon.of(item)
		ghost.size = Vector2(56, 56)
		ghost.position = Vector2(-28, -28)
		var holder := Control.new()
		holder.add_child(ghost)
		set_drag_preview(holder)
		return {"h1": "bag", "from": "slot", "slot": slot, "id": item}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return page.can_drop_on_slot(slot, data)

	func _drop_data(_at: Vector2, data: Variant) -> void:
		page.drop_on_slot(slot, data)


## U1: a stat's arrow in the detail - a green triangle up (better than what is worn) or a red one down (worse).
class StatArrow:
	extends Control

	var up := true

	func _init() -> void:
		custom_minimum_size = Vector2(12, 16)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.5)
		var w := 5.5
		var pts := PackedVector2Array([c + Vector2(0, -w), c + Vector2(w, w * 0.7), c + Vector2(-w, w * 0.7)]) if up \
			else PackedVector2Array([c + Vector2(0, w), c + Vector2(w, -w * 0.7), c + Vector2(-w, -w * 0.7)])
		draw_colored_polygon(pts, UiKit.GOOD if up else UiKit.BAD)


## U1: a category tab of the bag - its picture (IconBook's icon of a thing of the kind) before its word; lit gold when
## it is the tab shown.
class FilterTab:
	extends Button

	var icon_id := ""

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 30)
		# (the room the picture is painted in, before the word: a clear texture - a PlaceholderTexture2D draws a
		# magenta checker when rendered)
		icon = ImageTexture.create_from_image(Image.create_empty(22, 22, false, Image.FORMAT_RGBA8))

	func _draw() -> void:
		if icon_id == "":
			return
		var sb := get_theme_stylebox("normal")
		var r := Rect2(Vector2(sb.get_margin(SIDE_LEFT) if sb != null else 4.0, (size.y - 22) * 0.5), Vector2(22, 22))
		var painter := IconPaint.new(self, r, false)
		painter.paint(IconBook.spec(icon_id), false)


## The looks built so far, by [bg, rim, width]: every cell and slot of one look shares one box (a refresh built 5 new
## boxes for each cell). The boxes are shared, so nothing may change one after it is made.
static var _boxes := {}
static var _focus: StyleBoxFlat = null


static func _box(bg: Color, rim: Color, width := 1) -> StyleBoxFlat:
	var key := [bg, rim, width]
	if _boxes.has(key):
		return _boxes[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = rim
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(6)
	_boxes[key] = sb
	return sb


## The focus ring every control of the player screen shares (H1: a clear, gold, 2 px ring).
static func _focus_box() -> StyleBoxFlat:
	if _focus != null:
		return _focus
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(1.0, 0.84, 0.40)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(7)
	sb.expand_margin_left = 1
	sb.expand_margin_right = 1
	sb.expand_margin_top = 1
	sb.expand_margin_bottom = 1
	_focus = sb
	return sb
