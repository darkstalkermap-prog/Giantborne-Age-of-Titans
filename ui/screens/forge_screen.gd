class_name ForgeScreen
extends UiScreen
## The forge screen (plan §2.10.2, §3.14 design 6; P12; B1; C5): ScreenStack SCREENS["forge"], opened when a Forge is
## used (Events.ui_screen_requested("forge", {"forge": forge})). It pauses the game. It fills the screen in the player
## screen's frame (PlayerScreen.MARGIN / BOTTOM, its tabs, its cards), so the two read as one. Three tabs, switched by
## their buttons, Enter on a focused one, the mouse or Q / E, pad LB / RB:
##   * Make (C5, docs/systems/C5.md): at the top the next titan (CraftGuide.next_titan: the one the player is heading
##     for) with his portrait and, in plain words, the gear that helps against him; on the left everything a forge can
##     make, in folds (C5 fix-up): the next titan's group open at the top, every other titan not yet beaten folded to
##     one header (his portrait, his name, "2 things you can make"), "Plain gear" its own fold, and every beaten titan
##     under one "Beaten titans" fold at the bottom. A header opens and closes with Enter, a click or pad A; the folds
##     and the toggle "Show only what I can make now" (only those rows, every fold open) are kept for the session
##     (ForgeScreen.folds, only_can_make). Each row its picture, its name and one state word (can make, need more, you
##     have it, beat him first, another forge); on the right the chosen
##     thing: a big picture, what it does in plain words, every material with what you have against what it takes (a
##     green tick when there is enough, the count in red when not) and where it is found ("Found: Trolls in the
##     Greywood"), then a big Make button and Pin (CraftGuide.pin: the quest tracker shows what is still missing and
##     where to find it, until it is made or unpinned).
##   * Weapon: the weapon in hand and what the forge would make of it (P12's one reforge: its damage multiplier and the
##     stage it fits, the cost against what the giant carries, Reforge enabled only when Forge.can_upgrade passes).
##   * Reforge: every armour piece owned - its tier now and the next one's numbers, Reforge to the next tier
##     (Forge.refit: P31's forge tiers and the set's refit steps), and its authored perks, one chosen (Forge.set_perk).
## Leave (or Esc / pad B) closes it. args: {"forge": Forge, "player": GiantPlayer, "tab": "Make" | "Weapon" | ...}.
## Focus (P16): the tab row with Leave, then (Make) the filter toggle, the list's headers and rows top to bottom, then
## the chosen row's buttons (its action, Pin), then its perks; every direction wraps. Enter / A on a row moves to its
## action when it can be done; on a header it opens or closes the fold (the focus stays on it).
## Read API for tests: show_tab(i), select(i), rows_text(), headers_text(), detail_text(), info_text(), status_text(),
## result_text(), material_lines(), banner_text(), press_reforge(), press_action(), press_pin(), press_perk(id),
## toggle_fold(key), set_only_can_make(on), open_all_folds(), reset_session().

const TABS := ["Make", "Weapon", "Reforge"]
const GOLD := UiKit.HEADING
const LIST_W := 420.0
const ROW_ICON := 40.0
const PICTURE_PX := 128.0
const MAT_ICON := 36.0
const BANNER_PX := 64.0
const WEAPON_ROW := "weapon"
## A recipe's state as one word (Forge.can_craft's reason).
const STATE_WORDS := {"": "can make", "owned": "you have it", "missing_items": "need more", "locked": "not yet",
	"works": "another forge", "forge_tier": "another forge"}
const HEADER_H := 50.0
const HEADER_PIC := 36.0
## C5 fix-up: the Make list's folds, kept for the session: key ("next", "titan:<id>", "plain", "beaten") -> open.
## Unset: only "next" is open.
static var folds := {}
## C5 fix-up: "Show only what I can make now", kept for the session.
static var only_can_make := false

var forge: Forge
var player: GiantPlayer
var _title: Label
var _banner: HBoxContainer
var _banner_pic: TextureRect
var _banner_head: Label
var _banner_text: Label
var _banner_why: Label
var _info: Label
var _cost: VBoxContainer
var _status: Label
var _result: Label
var _picture: ItemIcon
var _name: Label
var _plain: Label
## The chosen row's action (Make / Reforge / Forge it) - its text says what it does.
var reforge_button: Button
## C5: Pin / Unpin the chosen recipe (the tracker shows what it still needs).
var pin_button: Button
var leave_button: Button
var _tab_buttons: Array[Button] = []
var _current := 0
var _list: VBoxContainer
var _scroll: ScrollContainer
var _detail: VBoxContainer
var _actions: HBoxContainer
var _perks: HFlowContainer
var _perk_note: Label
var row_buttons: Array[Button] = []
var perk_buttons: Array[Button] = []
## C5 fix-up: the Make list's fold headers (each with meta "key") and its filter toggle.
var header_buttons: Array[Button] = []
var filter_button: Button
var _list_items: Array[Button] = []   ## every focusable thing in the list, top to bottom
var _header_lines := PackedStringArray()
var _rows: Array = []        ## per row: {"kind": weapon | recipe | piece, "id"}
var _chosen := 0             ## the chosen row's index in _rows (-1: it is folded away)
var _row_now: Dictionary = {}   ## the chosen row (its detail shows, even while its fold is closed)
var _detail_lines := PackedStringArray()
var _material_lines := PackedStringArray()


## C5: a material's mark - a green tick when there is enough, a red ring when not (drawn: no font glyph needed).
class Mark:
	extends Control
	var ok := false

	func _init(p_ok: bool) -> void:
		ok = p_ok
		custom_minimum_size = Vector2(24, 24)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.42
		if ok:
			draw_circle(c, r, Color(0.20, 0.55, 0.26))
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.5, 0.0), c + Vector2(-r * 0.12, r * 0.42),
				c + Vector2(r * 0.55, -r * 0.45)]), Color(0.95, 1.0, 0.92), maxf(2.0, r * 0.28), true)
		else:
			draw_arc(c, r, 0.0, TAU, 32, UiKit.BAD, maxf(2.0, r * 0.22), true)
			draw_line(c + Vector2(-r * 0.4, -r * 0.4), c + Vector2(r * 0.4, r * 0.4), UiKit.BAD, maxf(2.0, r * 0.22), true)


## C5 fix-up: a fold's arrow - pointing right when closed, down when open (drawn: no font glyph needed).
class Arrow:
	extends Control
	var open := false

	func _init(p_open: bool) -> void:
		open = p_open
		custom_minimum_size = Vector2(14, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := 5.0
		var pts := PackedVector2Array([c + Vector2(-r * 0.6, -r), c + Vector2(r * 0.8, 0.0), c + Vector2(-r * 0.6, r)]) \
			if not open else PackedVector2Array([c + Vector2(-r, -r * 0.6), c + Vector2(r, -r * 0.6), c + Vector2(0.0, r * 0.8)])
		draw_colored_polygon(pts, UiKit.HEADING)


## C5 fix-up: the filter's box - empty, or ticked when on.
class Check:
	extends Control
	var on := false

	func _init(p_on: bool) -> void:
		on = p_on
		custom_minimum_size = Vector2(20, 20)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
		draw_rect(r, Color(0, 0, 0, 0.35))
		draw_rect(r, UiKit.GOOD if on else UiKit.MUTED, false, 2.0)
		if on:
			draw_polyline(PackedVector2Array([r.position + Vector2(r.size.x * 0.2, r.size.y * 0.5),
				r.position + Vector2(r.size.x * 0.42, r.size.y * 0.75), r.position + Vector2(r.size.x * 0.82, r.size.y * 0.25)]),
				UiKit.GOOD, 2.5, true)


func _ready() -> void:
	forge = args.get("forge") as Forge
	player = args.get("player") as GiantPlayer
	if player == null and is_inside_tree():
		player = get_tree().get_first_node_in_group("player") as GiantPlayer
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var frame := UiKit.panel(Color(0.07, 0.08, 0.10, 0.98))
	frame.name = "Frame"
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = PlayerScreen.MARGIN.x
	frame.offset_top = PlayerScreen.MARGIN.y
	frame.offset_right = -PlayerScreen.MARGIN.x
	frame.offset_bottom = -PlayerScreen.BOTTOM
	add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	frame.add_child(v)
	# the tab row: the tabs, the forge's name, Leave (the player screen's top row)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	v.add_child(top)
	for i in TABS.size():
		var b := UiKit.button(str(TABS[i]), 16)
		b.name = "Tab_" + str(TABS[i])
		b.pressed.connect(show_tab.bind(i))
		top.add_child(b)
		_tab_buttons.append(b)
	var spring := Control.new()
	spring.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spring)
	_title = UiKit.label(forge.display_name if forge != null else "Forge", 18, GOLD)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_title)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(16, 0)
	top.add_child(gap)
	leave_button = UiKit.button("Leave", 16)
	leave_button.name = "Leave"
	leave_button.pressed.connect(cancel)
	top.add_child(leave_button)
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.08)
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	# C5: the next titan and what helps against him
	var bcard := UiKit.card(UiKit.CARD, 8)
	bcard.name = "Banner"
	v.add_child(bcard)
	_banner = HBoxContainer.new()
	_banner.add_theme_constant_override("separation", 12)
	bcard.add_child(_banner)
	_banner_pic = TextureRect.new()
	_banner_pic.custom_minimum_size = Vector2(BANNER_PX, BANNER_PX)
	_banner_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_banner.add_child(_banner_pic)
	var bv := VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.alignment = BoxContainer.ALIGNMENT_CENTER
	bv.add_theme_constant_override("separation", 2)
	_banner.add_child(bv)
	_banner_head = UiKit.label("", 20, GOLD)
	bv.add_child(_banner_head)
	var hl := HBoxContainer.new()
	hl.add_theme_constant_override("separation", 14)
	bv.add_child(hl)
	_banner_head.reparent(hl)
	_banner_why = UiKit.label("", UiKit.SMALL_PX, UiKit.MUTED)
	_banner_why.size_flags_vertical = Control.SIZE_SHRINK_END
	hl.add_child(_banner_why)
	_banner_text = UiKit.body("", UiKit.BODY_PX)
	bv.add_child(_banner_text)
	# the list and the chosen thing
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	var lcard := UiKit.card(UiKit.CARD, 6)
	lcard.custom_minimum_size = Vector2(LIST_W, 0)
	row.add_child(lcard)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	lcard.add_child(lv)
	# C5 fix-up: "Show only what I can make now"
	filter_button = UiKit.list_button("Show only what I can make now", 15)
	filter_button.name = "Filter"
	filter_button.custom_minimum_size = Vector2(LIST_W - 30, 36)
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var sb := filter_button.get_theme_stylebox(st)
		if sb is StyleBoxFlat:
			var dup := (sb as StyleBoxFlat).duplicate() as StyleBoxFlat
			dup.content_margin_left = 40
			filter_button.add_theme_stylebox_override(st, dup)
	filter_button.pressed.connect(func() -> void: set_only_can_make(not only_can_make))
	lv.add_child(filter_button)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	_scroll.add_child(_list)
	var rcard := UiKit.card(UiKit.CARD, 14)
	rcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(rcard)
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rcard.add_child(rs)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	rs.add_child(right)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	right.add_child(head)
	_picture = ItemIcon.new()
	_picture.custom_minimum_size = Vector2(PICTURE_PX, PICTURE_PX)
	head.add_child(_picture)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_theme_constant_override("separation", 4)
	head.add_child(hv)
	_name = UiKit.label("", UiKit.TITLE_PX, GOLD)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(_name)
	_plain = UiKit.body("", 18)
	hv.add_child(_plain)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 2)
	hv.add_child(_detail)
	_info = UiKit.body("", UiKit.BODY_PX)
	right.add_child(_info)
	_cost = VBoxContainer.new()
	_cost.add_theme_constant_override("separation", 4)
	right.add_child(_cost)
	_status = UiKit.body("", 15, UiKit.WARN)
	right.add_child(_status)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 12)
	right.add_child(_actions)
	reforge_button = UiKit.action_button("Make", 22)
	reforge_button.name = "Action"
	reforge_button.custom_minimum_size = Vector2(220, 56)
	reforge_button.pressed.connect(_on_action)
	_actions.add_child(reforge_button)
	pin_button = UiKit.action_button("Pin", 17)
	pin_button.name = "Pin"
	pin_button.custom_minimum_size = Vector2(150, 56)
	pin_button.tooltip_text = "Show what you still need on the screen while you play."
	pin_button.pressed.connect(press_pin)
	_actions.add_child(pin_button)
	_perk_note = UiKit.body("", UiKit.SMALL_PX, UiKit.MUTED)
	right.add_child(_perk_note)
	_perks = HFlowContainer.new()
	_perks.add_theme_constant_override("h_separation", 8)
	right.add_child(_perks)
	_result = UiKit.body("", 16, UiKit.GOOD)
	right.add_child(_result)
	show_tab(maxi(0, TABS.find(str(args.get("tab", _default_tab())))))


## GROW1: a giant with the gods' weapon in hand opens on the Weapon tab (its upgrade is what a town forge is for).
func _default_tab() -> String:
	if player != null and is_instance_valid(player) and player.equipment != null \
			and GodWeapons.is_god_id(player.equipment.weapon_id()):
		return "Weapon"
	return str(TABS[0])


func on_open() -> void:
	refresh()


## Make: the chosen row (A / Enter moves to its Make); Weapon and Reforge: the action when it can be done, else Leave.
func first_focus() -> Control:
	if current_tab() == "Make" and _chosen >= 0 and _chosen < row_buttons.size():
		return row_buttons[_chosen]
	if current_tab() == "Make" and not _list_items.is_empty():
		return _list_items[0]
	if reforge_button != null and not reforge_button.disabled:
		return reforge_button
	return leave_button


## The tab row with Leave, the list's rows, the chosen row's buttons (its action, Pin), its perks (P16, wrapping).
func focus_rows() -> Array:
	var rows: Array = []
	var tabs: Array = _tab_buttons.duplicate()
	tabs.append(leave_button)
	rows.append(tabs)
	if filter_button != null and filter_button.visible:
		rows.append([filter_button])
	for b in _list_items:
		rows.append([b])
	var acts: Array = [reforge_button]
	if pin_button.visible:
		acts.append(pin_button)
	rows.append(acts)
	if not perk_buttons.is_empty():
		rows.append(perk_buttons.duplicate())
	return rows


func nav_hint(pad: bool) -> String:
	if pad:
		return "D-pad / left stick: move     LB / RB: tabs     A: choose     B: leave"
	return "Arrows: move     Q / E: tabs     Enter: choose     Esc: leave     (or use the mouse)"


func tab_names() -> PackedStringArray:
	return PackedStringArray(TABS)


func current_tab() -> String:
	return str(TABS[_current])


func tab_buttons() -> Array[Button]:
	return _tab_buttons.duplicate()


## Shows tab `i` (TABS order): its rows, the first chosen (Make: the pinned recipe, else the next titan's first).
func show_tab(i: int) -> void:
	if i < 0 or i >= TABS.size():
		return
	_current = i
	_chosen = 0
	_row_now = {}
	for k in _tab_buttons.size():
		UiKit.set_tab_open(_tab_buttons[k], k == i)
	_build_rows()
	if current_tab() == "Make":
		var pin := CraftGuide.pinned()
		for k in _rows.size():
			if str((_rows[k] as Dictionary).id) == pin:
				_chosen = k
	_row_now = _rows[_chosen] if _chosen < _rows.size() else {}
	_mark_chosen()
	_refresh_detail()
	_refresh_banner()
	if is_inside_tree():
		refresh_focus()
		if _tab_buttons[i].is_visible_in_tree():
			_tab_buttons[i].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if stack == null or stack.top() != self:
		return
	var step := UiNav.tab_step(event)
	if step != 0:
		show_tab((_current + step + TABS.size()) % TABS.size())
		get_viewport().set_input_as_handled()


## Chooses row `i` of the list (its detail and buttons).
func select(i: int) -> void:
	if i < 0 or i >= _rows.size():
		return
	_chosen = i
	_row_now = _rows[i]
	_mark_chosen()
	_refresh_detail()
	if is_inside_tree():
		refresh_focus()


func refresh() -> void:
	_build_rows()
	_find_chosen()
	_mark_chosen()
	_refresh_detail()
	_refresh_banner()
	if is_inside_tree():
		refresh_focus()


## After the list is built again: the chosen row's place in it (-1 when its fold is closed), or the first row when
## nothing was chosen yet.
func _find_chosen() -> void:
	if _row_now.is_empty():
		_chosen = 0
		_row_now = _rows[0] if not _rows.is_empty() else {}
		return
	_chosen = -1
	for k in _rows.size():
		var r: Dictionary = _rows[k]
		if str(r.kind) == str(_row_now.kind) and str(r.id) == str(_row_now.id):
			_chosen = k
			_row_now = r
	if _chosen < 0 and current_tab() != "Make" and not _rows.is_empty():
		_chosen = 0
		_row_now = _rows[0]


func _mark_chosen() -> void:
	_chosen = clampi(_chosen, -1, _rows.size() - 1)
	for k in row_buttons.size():
		UiKit.set_chosen(row_buttons[k], k == _chosen)
		_pad_row(row_buttons[k])


# --------------------------------------------------------------------------- the banner

func _refresh_banner() -> void:
	if _banner == null:
		return
	# GROW1: the next titan's card is the Make tab's (the Weapon and Reforge tabs are about what he holds and wears)
	(_banner.get_parent() as Control).visible = current_tab() == "Make"
	var t := CraftGuide.next_titan()
	if t.is_empty():
		_banner_pic.texture = null
		_banner_pic.visible = false
		_banner_head.text = "Every titan has fallen."
		_banner_text.text = "Gear made here still makes you tougher."
		return
	_banner_pic.texture = InfoPages.titan_portrait(str(t.id))
	_banner_pic.visible = _banner_pic.texture != null
	_banner_head.text = "Next titan: %s" % str(t.get("display_name", ""))
	_banner_why.text = why_text(CraftGuide.next_pick(CraftGuide.next_context()).why)
	_banner_why.visible = _banner_why.text != ""
	var charms := CraftGuide.charms_for(str(t.id))
	if charms.is_empty():
		_banner_text.text = "You can beat him with what you have."
	else:
		var plain := CraftGuide.plain_of(charms[0])
		_banner_text.text = "The %s helps: %s You can win without it." % [CraftGuide.made_name(charms[0]),
			plain.substr(0, 1).to_lower() + plain.substr(1)]


## C5 fix-up: why he is next, in a few words (CraftGuide.next_pick's reason).
static func why_text(why: String) -> String:
	match why:
		CraftGuide.WHY_TRACKED:
			return "The quest you follow leads to him."
		CraftGuide.WHY_QUEST:
			return "One of your quests leads to him."
		CraftGuide.WHY_NEAR:
			return "He is the nearest titan you are big enough for."
		CraftGuide.WHY_READY:
			return "You are big enough to face him."
	return ""


## The banner's two lines (tests).
func banner_text() -> String:
	if _banner_head == null:
		return ""
	return "%s\n%s%s" % [_banner_head.text, _banner_text.text, ("\n" + _banner_why.text) if _banner_why.visible else ""]


# --------------------------------------------------------------------------- the rows

func _build_rows() -> void:
	if _list == null:
		return
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	row_buttons.clear()
	header_buttons.clear()
	_list_items.clear()
	_header_lines = PackedStringArray()
	_rows.clear()
	if filter_button != null:
		filter_button.visible = current_tab() == "Make"
		_draw_filter()
	match current_tab():
		"Make":
			_build_make()
		"Weapon":
			_section("Your weapon")
			var wid := ""
			if player != null and is_instance_valid(player) and player.equipment != null:
				wid = player.equipment.weapon_id()
			_row(_weapon_row_text(), {"kind": WEAPON_ROW, "id": wid}, wid)
		"Reforge":
			var eq := Forge._equipment()
			var any := false
			for sid: String in Armour.set_ids():
				for id: Variant in Armour.set_pieces(sid):
					if Armour.owns(eq, str(id)):
						if not any:
							_section("Your armour")
						any = true
						var t := Armour.tier_of(eq, str(id))
						_row("%s  (tier %d of %d)" % [Armour.piece_name(str(id), t), t, Armour.MAX_TIER],
							{"kind": "piece", "id": str(id)}, str(id))
			if not any:
				var none := UiKit.body("You have no armour yet. Make some on the Make tab first.", 15, UiKit.MUTED)
				none.custom_minimum_size = Vector2(LIST_W - 30, 0)
				_list.add_child(none)


## C5 fix-up: the Make list - the next titan's fold, every other titan's not yet beaten, "Plain gear", then "Beaten
## titans"; with only_can_make, just the rows that can be made now under their groups' names (no folds).
func _build_make() -> void:
	var by_id := {}
	var ids := PackedStringArray()
	for tab: String in ["armour", "weapon"]:
		for r: Dictionary in _recipes(tab):
			by_id[str(r.recipe)] = r
			ids.append(str(r.recipe))
	var groups := CraftGuide.groups(ids)
	if only_can_make:
		var any := false
		for g: Dictionary in groups:
			var can: Array = (g.charms + g.parts).filter(func(rid: String) -> bool: return _can_make(g, by_id[rid], rid))
			if can.is_empty():
				continue
			any = true
			_section(_group_title(g), bool(g.next))
			for rid: String in can:
				_recipe_row(by_id[rid])
		if not any:
			var none := UiKit.body("Nothing yet. Gather more, then come back.", 15, UiKit.MUTED)
			none.custom_minimum_size = Vector2(LIST_W - 30, 0)
			_list.add_child(none)
		return
	var beaten: Array = []
	for g: Dictionary in groups:
		if bool(g.defeated):
			beaten.append(g)
			continue
		var key := "next" if bool(g.next) else ("plain" if str(g.titan) == "" else "titan:" + str(g.titan))
		var open := fold_open(key)
		_header(key, _group_title(g), _count_words(_can_count(g, by_id)), str(g.titan), open, bool(g.next))
		if open:
			_group_rows(g, by_id)
	if not beaten.is_empty():
		var open := fold_open("beaten")
		var n := 0
		for g: Dictionary in beaten:
			n += _can_count(g, by_id)
		_header("beaten", "Beaten titans (%d)" % beaten.size(), _count_words(n), "", open, false)
		if open:
			for g: Dictionary in beaten:
				var l := UiKit.label("   " + str(g.name), 14, UiKit.MUTED)
				_list.add_child(l)
				_group_rows(g, by_id)


func _group_title(g: Dictionary) -> String:
	if str(g.titan) == "":
		return "Plain gear"
	return ("Next titan: %s" % str(g.name)) if bool(g.next) else str(g.name)


## A group's rows: his charms, then "Made from his remains" and what is.
func _group_rows(g: Dictionary, by_id: Dictionary) -> void:
	for rid: String in g.charms:
		_recipe_row(by_id[rid])
	if not (g.parts as Array).is_empty() and str(g.titan) != "":
		_list.add_child(UiKit.label("  Made from his remains", UiKit.SMALL_PX, UiKit.MUTED))
	for rid: String in g.parts:
		_recipe_row(by_id[rid], str(g.titan) != "" and not bool(g.defeated))


## True when recipe row `r` of group `g` can be made now (not a part of a titan still standing).
static func _can_make(g: Dictionary, r: Dictionary, rid: String) -> bool:
	if str(r.get("reason", "x")) != "":
		return false
	return not ((g.parts as Array).has(rid) and str(g.titan) != "" and not bool(g.defeated))


func _can_count(g: Dictionary, by_id: Dictionary) -> int:
	var n := 0
	for rid: Variant in g.charms + g.parts:
		if _can_make(g, by_id[str(rid)], str(rid)):
			n += 1
	return n


## "2 things you can make", "1 thing you can make", "Nothing to make yet".
static func _count_words(n: int) -> String:
	if n <= 0:
		return "Nothing to make yet"
	return "%d thing%s you can make" % [n, "" if n == 1 else "s"]


## Whether fold `key` is open (unset: only "next").
static func fold_open(key: String) -> bool:
	return bool(folds.get(key, key == "next"))


## A fold's header: its arrow, the titan's small portrait, its title and how many things can be made in it.
func _header(key: String, title: String, count: String, titan_id: String, open: bool, lit: bool) -> void:
	var b := UiKit.list_button("", 15)
	b.name = "Fold_" + key.validate_node_name()
	b.custom_minimum_size = Vector2(LIST_W - 30, HEADER_H)
	b.set_meta("key", key)
	b.tooltip_text = ("Close" if open else "Open") + ": " + title
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.add_theme_constant_override("separation", 8)
	b.add_child(h)
	var arrow := Arrow.new(open)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(arrow)
	var tex := InfoPages.titan_portrait(titan_id) if titan_id != "" else null
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.custom_minimum_size = Vector2(HEADER_PIC, HEADER_PIC)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(pic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var t := UiKit.label(title, 16, UiKit.SELECTED if lit else GOLD)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	var c := UiKit.label(count, UiKit.SMALL_PX, UiKit.GOOD if not count.begins_with("Nothing") else UiKit.MUTED)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(c)
	b.pressed.connect(toggle_fold.bind(key))
	_list.add_child(b)
	header_buttons.append(b)
	_list_items.append(b)
	_header_lines.append("%s %s - %s" % ["open" if open else "closed", title, count])


## Opens or closes fold `key` (kept for the session); the focus stays on its header.
func toggle_fold(key: String) -> void:
	folds[key] = not fold_open(key)
	refresh()
	if is_inside_tree():
		for b in header_buttons:
			if str(b.get_meta("key", "")) == key and b.is_visible_in_tree():
				b.grab_focus()
				_reveal(b)


## Scrolls the list to header `c` once its new layout is done (the frames after a fold changed): an opened fold's
## header goes to the top of the list, so as much of what it holds shows as fits; a closed one is just kept in sight.
func _reveal(c: Control) -> void:
	if not is_inside_tree():
		return
	# (twice: the container sorts its new children, then the scroll bar takes the list's new length)
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(c) or not c.is_inside_tree() or _scroll == null:
			return
		var at := _list_items.find(c)
		if at >= 0 and at + 1 < _list_items.size() and not header_buttons.has(_list_items[at + 1]):
			_scroll.scroll_vertical = maxi(0, int((_list.get_global_transform().affine_inverse() * c.global_position).y) - 4)
		else:
			_scroll.ensure_control_visible(c)


## Every fold open (tests, the stills).
func open_all_folds() -> void:
	for g: Dictionary in CraftGuide.groups():
		var key := "next" if bool(g.next) else ("plain" if str(g.titan) == "" else "titan:" + str(g.titan))
		folds[key] = true
	folds["beaten"] = true
	refresh()


## "Show only what I can make now" on or off (kept for the session).
func set_only_can_make(on: bool) -> void:
	only_can_make = on
	refresh()
	if is_inside_tree() and filter_button != null and filter_button.is_visible_in_tree():
		filter_button.grab_focus()


## Forgets the folds and the filter (a new session; tests).
static func reset_session() -> void:
	folds = {}
	only_can_make = false


func _draw_filter() -> void:
	if filter_button == null:
		return
	for c in filter_button.get_children():
		if c is Check:
			filter_button.remove_child(c)
			c.queue_free()
	var box := Check.new(only_can_make)
	box.position = Vector2(12, 8)
	box.size = Vector2(20, 20)
	filter_button.add_child(box)
	filter_button.set_meta("on", only_can_make)


## `before_him`: made from a titan's remains who has not fallen yet - it says "beat him first" (unless owned).
func _recipe_row(r: Dictionary, before_him := false) -> void:
	var text := _recipe_row_text(r)
	var reason := str(r.get("reason", ""))
	if before_him and reason != "owned" and reason != "":
		text = text.get_slice("  - ", 0) + "  - beat him first"
		reason = "locked"
	_row(text, {"kind": "recipe", "id": str(r.recipe)}, str(r.makes), reason)


func _section(text: String, lit := false) -> void:
	var l := UiKit.group_label(text)
	if lit:
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", UiKit.SELECTED)
	_list.add_child(l)


func _row(text: String, data: Dictionary, thing := "", reason := "") -> void:
	var b := UiKit.list_button(text, 15)
	b.custom_minimum_size = Vector2(LIST_W - 30, ROW_ICON + 8)
	b.set_meta("reason", reason)
	_pad_row(b)
	if thing != "":
		var ic := ItemIcon.of(thing)
		ic.custom_minimum_size = Vector2(ROW_ICON, ROW_ICON)
		ic.size = Vector2(ROW_ICON, ROW_ICON)
		ic.position = Vector2(6, 4)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(ic)
	var i := _rows.size()
	b.pressed.connect(_on_row.bind(i))
	b.focus_entered.connect(_on_row_focus.bind(i))
	_list.add_child(b)
	row_buttons.append(b)
	_list_items.append(b)
	_rows.append(data)


## Room for the row's picture on the left of its words; a thing that cannot be made here reads quieter.
func _pad_row(b: Button) -> void:
	for st: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var sb := b.get_theme_stylebox(st)
		if sb is StyleBoxFlat:
			var dup := (sb as StyleBoxFlat).duplicate() as StyleBoxFlat
			dup.content_margin_left = ROW_ICON + 18
			b.add_theme_stylebox_override(st, dup)
	var reason := str(b.get_meta("reason", ""))
	if not bool(b.get_meta("chosen", false)) and reason in ["owned", "locked", "works", "forge_tier"]:
		b.add_theme_color_override("font_color", UiKit.MUTED)


func _on_row(i: int) -> void:
	select(i)
	if reforge_button != null and not reforge_button.disabled and is_inside_tree():
		reforge_button.grab_focus()


func _on_row_focus(i: int) -> void:
	if i != _chosen:
		_chosen = i
		_row_now = _rows[i]
		_mark_chosen()
		_refresh_detail()
		refresh_focus()


func _recipes(tab: String) -> Array:
	if forge == null or not is_instance_valid(forge):
		return []
	return forge.recipes(player, tab)


func _weapon_row_text() -> String:
	if player == null or not is_instance_valid(player) or player.equipment == null:
		return "No weapon"
	return player.equipment.weapon_name()


## "Steady Charm  - can make", "Quarry Pauldrons (shoulders)  - not yet".
static func _recipe_row_text(r: Dictionary) -> String:
	var slot := str(r.get("slot", ""))
	var slot_word := ""
	if slot != "" and slot != "trinket":
		slot_word = " (%s)" % str(Armour.SLOT_NAMES.get(slot, slot)).to_lower()
	return "%s%s  - %s" % [str(r.name), slot_word, str(STATE_WORDS.get(str(r.get("reason", "")), "not here"))]


# --------------------------------------------------------------------------- the detail

func _refresh_detail() -> void:
	if _detail == null:
		return
	for c in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	for c in _cost.get_children():
		_cost.remove_child(c)
		c.queue_free()
	for c in _perks.get_children():
		_perks.remove_child(c)
		c.queue_free()
	perk_buttons.clear()
	_detail_lines = PackedStringArray()
	_material_lines = PackedStringArray()
	_info.text = ""
	_status.text = ""
	_perk_note.text = ""
	_name.text = ""
	_plain.text = ""
	_picture.visible = false
	reforge_button.disabled = true
	pin_button.visible = false
	if forge == null or not is_instance_valid(forge):
		_info.text = "There is no forge here."
		return
	reforge_button.visible = not _row_now.is_empty()   # GROW1: no lone button over an empty page
	if _row_now.is_empty():
		reforge_button.text = "Make" if current_tab() == "Make" else "Reforge"
		return
	var row: Dictionary = _row_now
	match str(row.kind):
		WEAPON_ROW:
			_detail_weapon(str(row.id))
		"recipe":
			_detail_recipe(str(row.id))
		"piece":
			_detail_piece(str(row.id))


func _show_thing(id: String, name_text: String, plain: String) -> void:
	_picture.visible = id != ""
	if id != "":
		_picture.set_thing(id)
	_name.text = name_text
	_plain.text = plain
	_detail_lines.append(name_text)
	if plain != "":
		_detail_lines.append(plain)


func _dline(text: String, color := UiKit.MUTED, size := UiKit.SMALL_PX) -> void:
	var l := UiKit.body(text, size, color)
	_detail.add_child(l)
	_detail_lines.append(text)


## The materials: each its picture, a tick or a red ring, "have / need", its name and where it is found.
func _costs(cost: Array, heading := "You need") -> void:
	if cost.is_empty():
		return
	_cost.add_child(UiKit.group_label(heading))
	for c: Dictionary in cost:
		var have := int(c.held)
		var need := int(c.count)
		var ok := have >= need
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var ic := ItemIcon.of(str(c.item))
		ic.custom_minimum_size = Vector2(MAT_ICON, MAT_ICON)
		h.add_child(ic)
		var mark := Mark.new(ok)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(mark)
		var count := UiKit.label("%d / %d" % [mini(have, 999), need], 18, UiKit.GOOD if ok else UiKit.BAD)
		count.custom_minimum_size = Vector2(64, 0)
		count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(count)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", 0)
		h.add_child(words)
		words.add_child(UiKit.label(str(c.name), UiKit.BODY_PX))
		var found := CraftGuide.found_text(str(c.item))
		if found != "":
			words.add_child(UiKit.body("Found: " + found, UiKit.SMALL_PX, UiKit.MUTED))
		_cost.add_child(h)
		_material_lines.append("%s %s %d/%d%s" % ["ok" if ok else "short", str(c.name), have, need,
			(" - Found: " + found) if found != "" else ""])


## P12: the weapon in hand and its reforge. GROW1: the gods' weapon - its strength +0..+5 as pips, what the next step
## gives, and one button "Upgrade (needs 3 iron, 2 wood)".
func _detail_weapon(wid: String) -> void:
	var check := forge.can_upgrade(player)
	if bool(check.get("god", false)):
		_detail_god_weapon(wid, check)
		return
	_show_thing(wid, _weapon_row_text(), "")
	_info.text = info_text_for(check)
	if str(check.get("perk", "")) != "":
		_dline("Its perk: " + str(check.perk))
	_costs(check.cost)
	_status.text = "" if bool(check.ok) else str(check.message)
	reforge_button.text = "Reforge"
	reforge_button.disabled = not bool(check.ok)


func _detail_god_weapon(wid: String, check: Dictionary) -> void:
	var t := int(check.get("tier", 0))
	_show_thing(wid, _weapon_row_text(), "A gift of the gods. It fits you at every size.")
	_dline("Strength  %s  (+%d of +%d)" % [GodWeapons.pips(t), t, GodWeapons.MAX_TIER], GOLD, 20)
	_info.text = info_text_for(check)
	_costs(check.get("cost", []))
	# (the materials above already say what is short)
	_status.text = "" if bool(check.ok) or str(check.reason) == "missing_items" else str(check.message)
	if t >= GodWeapons.MAX_TIER:
		reforge_button.text = "As strong as it gets"
	else:
		reforge_button.text = "Upgrade (needs %s)" % GodWeapons.cost_words(GodWeapons.cost_of(t + 1))
	reforge_button.disabled = not bool(check.ok)


## B1 / C5: a recipe - a charm, an armour piece or a titan weapon - its Make and its Pin.
func _detail_recipe(recipe_id: String) -> void:
	var r := forge.can_craft(player, recipe_id)
	var makes := str(r.makes)
	var rec := GameData.get_record(makes)
	var plain := CraftGuide.plain_of(recipe_id)
	var against := str(GameData.get_record(recipe_id).get("helps_against", ""))
	if plain != "" and against != "":
		plain = "Against %s: %s" % [CraftGuide.titan_name(against), plain.substr(0, 1).to_lower() + plain.substr(1)]
	elif plain == "":
		plain = str(rec.get("description", ""))
	_show_thing(makes, str(r.name), plain)
	if makes.begins_with("weapon."):
		_dline("Damage x%.2f    Length %.1f m    Fits up to a %s" % [float(rec.get("damage_multiplier", 1.0)),
			float(rec.get("length_m", 0.0)), PlayerGrowth.size_name(int(rec.get("fit_max_stage", 6)))])   # FIX1
		reforge_button.text = "Forge it"
	else:
		var lines := piece_lines(makes, 1)
		for k in lines.size():
			if lines[k] != plain and lines[k] != str(rec.get("description", "")):
				_dline(lines[k])
		reforge_button.text = "Make"
	_costs(r.cost)
	_status.text = _plain_status(r)
	var gate := CraftGuide.group_of(recipe_id)
	if str(r.reason) not in ["", "owned"] and gate != "" and against == "" \
			and not CraftGuide.is_defeated(CraftGuide.titan(gate)):
		_status.text = "Beat %s first. It is made from what he leaves." % CraftGuide.titan_name(gate)
	reforge_button.disabled = not bool(r.ok)
	pin_button.visible = str(r.reason) != "owned"
	pin_button.text = "Unpin" if CraftGuide.pinned() == recipe_id else "Pin"


## The refusal in plain words ("" when it can be made).
static func _plain_status(r: Dictionary) -> String:
	match str(r.get("reason", "")):
		"":
			return ""
		"owned":
			return "You have it. Put it on in the Inventory."
		"missing_items":
			if CraftGuide.pinned() == str(r.get("recipe", "")):
				return "Not enough yet. It is pinned: follow the green sacks on your compass and map."
			return "Not enough yet. Pin it to see where to look."
	return str(r.get("message", ""))


## B1: an owned piece - its tier, the next one's numbers and Reforge, and its perks.
func _detail_piece(id: String) -> void:
	var eq := Forge._equipment()
	var t := Armour.tier_of(eq, id)
	_show_thing(id, "%s  (tier %d of %d)" % [Armour.piece_name(id, t), t, Armour.MAX_TIER], "")
	for l: String in piece_lines(id, t):
		_dline(l)
	var r := forge.can_refit(player, id)
	if str(r.reason) != "max_tier":
		_dline("Reforged to tier %d: %s" % [t + 1, ", ".join(piece_lines(id, t + 1).slice(0, 1))], UiKit.TEXT)
		_costs(r.cost)
	reforge_button.text = "Reforge to tier %d" % (t + 1) if str(r.reason) != "max_tier" else "Fully reforged"
	reforge_button.disabled = not bool(r.ok)
	_status.text = "" if bool(r.ok) else str(r.message)
	var cur := Armour.perk_of(eq, id)
	var pc := Forge.cost_lines(Armour.perk_cost(id))
	var cost_words := PackedStringArray()
	for c: Dictionary in pc:
		cost_words.append("%d %s (you have %d)" % [int(c.count), str(c.name), int(c.held)])
	var perks: Array = Armour.piece(id).get("perks", [])
	if perks.is_empty():
		return
	_perk_note.text = "Pick one perk. Each change costs %s." % ", ".join(cost_words)
	for pid: Variant in perks:
		var pk := Armour.perk(str(pid))
		var b := UiKit.button("%s%s" % [str(pk.get("display_name", pid)), " (set)" if str(pid) == cur else ""], 14)
		b.tooltip_text = str(pk.get("text", ""))
		var can := forge.can_set_perk(player, id, str(pid))
		b.disabled = not bool(can.ok)
		b.pressed.connect(press_perk.bind(str(pid)))
		_perks.add_child(b)
		perk_buttons.append(b)
		_detail_lines.append("perk %s: %s%s" % [str(pk.get("display_name", pid)), str(pk.get("text", "")),
			" (set)" if str(pid) == cur else ""])


## An armour piece at `tier` in plain words: "Blows hurt 8% less, harder to knock over" (GROW1; was "Armour 9 (blows
## 8% lighter alone), poise +10, weight 3"), its resistances and own modifiers, its set and the set's bonuses.
static func piece_lines(id: String, tier: int) -> PackedStringArray:
	var out := PackedStringArray()
	var rec := Armour.piece(id)
	if rec.is_empty():
		return out
	var eq := Armour.empty()
	eq.pieces[id] = {"tier": clampi(tier, 1, Armour.MAX_TIER), "perk": ""}
	eq.slots[str(rec.slot)] = id
	var m := Armour.modifiers(eq)
	var a := float((m.modifiers as Dictionary).get("armor_flat", 0.0))
	# GROW1: plain words, no stat jargon ("poise +8, weight 0.5" lives in the Giant screen's advanced pages)
	var parts := PackedStringArray()
	parts.append("Blows hurt %d%% less" % roundi((1.0 - 100.0 / (100.0 + a)) * 100.0))
	var poise := float((m.modifiers as Dictionary).get("poise_threshold_add", 0.0))
	if poise > 0.0:
		parts.append("harder to knock over")
	out.append(", ".join(parts))
	var extra := PackedStringArray()
	for t: Variant in m.resistances:
		extra.append("%s resistance +%d%%" % [str(t).capitalize(), roundi(float(m.resistances[t]) * 100.0)])
	if typeof(rec.get("modifiers")) == TYPE_DICTIONARY:
		extra.append_array(Talents.modifier_lines(rec.modifiers))
	if not extra.is_empty():
		out.append(", ".join(extra))
	out.append(str(rec.get("description", "")))
	var srec := Armour.set_record(str(rec.get("set", "")))
	for b: Variant in srec.get("bonuses", []):
		if typeof(b) == TYPE_DICTIONARY:
			out.append("%s, %d pieces - %s: %s" % [str(srec.get("display_name", "")), int(b.pieces), str(b.name), str(b.text)])
	return out


## The offer as text: "Your Oak Club becomes a Reinforced Club: it hits harder (x1.15) and fits a giant up to stage 6."
## GROW1: the gods' weapon: "Upgrade your Sky-oak Club to +2: it hits harder."
static func info_text_for(check: Dictionary) -> String:
	if str(check.get("from", "")) == "":
		return "You carry no weapon to reforge."
	if bool(check.get("god", false)):
		if int(check.get("tier", 0)) >= GodWeapons.MAX_TIER:
			return "Your %s is as strong as a forge can make it." % str(check.get("from_name", "weapon"))
		return "Upgrade it to +%d: it hits harder, and it still fits you at every size." % int(check.get("to_tier", 1))
	if str(check.get("to", "")) == "":
		return "Your %s is as good as it gets." % str(check.from_name)
	return "Your %s becomes a %s: it hits harder (x%.2f) and fits a giant up to a %s." % [str(check.from_name),
		str(check.to_name), float(check.to_multiplier), PlayerGrowth.size_name(int(check.to_fit))]   # FIX1


# --------------------------------------------------------------------------- doing it

## The Reforge button (also used by tests and the bot's screen path): Forge.upgrade (the Weapon tab's weapon row).
func press_reforge() -> Dictionary:
	if forge == null or not is_instance_valid(forge):
		return {"ok": false, "reason": "no_forge", "message": ""}
	var out := forge.upgrade(player)
	_show_result(out)
	return out


## The chosen row's action: the weapon's reforge, a recipe's making (a pinned recipe is unpinned once made), a piece's
## next tier.
func press_action() -> Dictionary:
	if forge == null or not is_instance_valid(forge) or _row_now.is_empty():
		return {"ok": false, "reason": "no_forge", "message": ""}
	var row: Dictionary = _row_now
	match str(row.kind):
		WEAPON_ROW:
			return press_reforge()
		"recipe":
			var out := forge.craft(player, str(row.id))
			if bool(out.get("ok", false)):
				if CraftGuide.pinned() == str(row.id):
					CraftGuide.unpin()
				if str(out.get("makes", "")).begins_with("armour."):
					out.message = "You made the %s. Put it on in the Inventory." % CraftGuide.made_name(str(row.id))
			_show_result(out)
			return out
		"piece":
			var out := forge.refit(player, str(row.id))
			_show_result(out)
			return out
	return {"ok": false, "reason": "unknown", "message": ""}


## C5: Pin / Unpin the chosen recipe ({"ok", "pinned": the recipe pinned now or ""}).
func press_pin() -> Dictionary:
	if _row_now.is_empty() or str(_row_now.kind) != "recipe":
		return {"ok": false, "pinned": CraftGuide.pinned()}
	var rid := str(_row_now.id)
	if CraftGuide.pinned() == rid:
		CraftGuide.unpin()
		_result.text = "Unpinned."
	else:
		CraftGuide.pin(rid)
		_result.text = "Pinned. Green sacks on your compass and map show where to look."
	_result.add_theme_color_override("font_color", UiKit.GOOD)
	_refresh_detail()
	if is_inside_tree():
		refresh_focus()
		if pin_button.is_visible_in_tree():
			pin_button.grab_focus()
	return {"ok": true, "pinned": CraftGuide.pinned()}


## Sets perk `perk_id` on the chosen piece (the Reforge tab).
func press_perk(perk_id: String) -> Dictionary:
	if forge == null or _row_now.is_empty() or str(_row_now.kind) != "piece":
		return {"ok": false, "reason": "unknown", "message": ""}
	var out := forge.set_perk(player, str(_row_now.id), perk_id)
	_show_result(out)
	return out


func _show_result(out: Dictionary) -> void:
	_result.text = str(out.get("message", ""))
	_result.add_theme_color_override("font_color", UiKit.GOOD if bool(out.get("ok", false)) else UiKit.WARN)
	refresh()
	if bool(out.get("ok", false)) and is_inside_tree() and (reforge_button.disabled or not reforge_button.is_visible_in_tree()):
		leave_button.grab_focus()


func _on_action() -> void:
	press_action()


func info_text() -> String:
	return _info.text if _info != null else ""


func status_text() -> String:
	return _status.text if _status != null else ""


func result_text() -> String:
	return _result.text if _result != null else ""


## C5 fix-up: the fold headers as text, top to bottom: "open Next titan: Stoneback - 1 thing you can make" (tests).
func headers_text() -> PackedStringArray:
	return _header_lines


## The list's rows as text (tests).
func rows_text() -> PackedStringArray:
	var out := PackedStringArray()
	for b in row_buttons:
		out.append(b.text)
	return out


## The chosen row's materials: "ok Wolf Hide 2/2 - Found: Wolves in the Greywood" or "short ..." (tests).
func material_lines() -> PackedStringArray:
	return _material_lines


## The chosen row's detail as text (tests).
func detail_text() -> String:
	return "\n".join(_detail_lines) + ("\n" + _info.text if _info != null and _info.text != "" else "") \
		+ ("\n" + _status.text if _status != null and _status.text != "" else "")
