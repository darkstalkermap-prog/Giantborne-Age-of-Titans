extends IntegrationSuite
## H1 (docs/systems/H1.md, decisions H1-1..H1-5): the one player screen.
##   * I opens it on the Inventory tab, paused; I again closes it; C, J and M open it on their tabs (on its own tab a
##     key closes it); the pause menu's Character reaches it;
##   * every tab by a click on its button, Q / E, the number keys and the pad's LB / RB (wrapping);
##   * the mouse: a piece dragged from the bag onto its slot is put on, onto the giant too; onto the wrong slot it is
##     refused with the reason and nothing changes; a slot dragged onto the bag takes its piece off; a thing dragged
##     onto another cell moves there (they swap) and the arrangement is the save's (written, read back); right-click
##     puts on at once;
##   * the keyboard and pad: Enter / A picks a thing up and places it on the slot moved to; Esc / B puts it back
##     first; F / pad X put on at once;
##   * the stats panel shows a hovered piece's differences (green and red) and planned attribute points';
##   * in a fight the screen opens but nothing in the bag changes;
##   * every tab fits a 1280 x 720 window: no control outside the frame, no label wider than its page;
##   * FU1: the 3D world is not drawn under it (Viewport.disable_3d), and is drawn again when it closes.

const VIEW := Vector2(1280, 720)

var stack: ScreenStack


func before_each() -> void:
	await super()
	GameSession.expansion["equipment"] = Armour.empty()
	GameSession.expansion["bag"] = {"order": [], "got": []}
	InventoryScreen.reset_seen()
	InputBindings.reset_device()
	var layer := CanvasLayer.new()
	layer.layer = 10
	world.add_child(layer)
	var frame := Control.new()
	frame.size = VIEW
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(frame)
	stack = ScreenStack.new()
	stack.name = "ScreenStack"
	frame.add_child(stack)
	await get_tree().process_frame


func after_each() -> void:
	if is_instance_valid(stack):
		stack.close_all()
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	GameSession.expansion["equipment"] = Armour.empty()
	GameSession.expansion["bag"] = {"order": [], "got": []}
	InventoryScreen.reset_seen()
	await super()


# --------------------------------------------------------------------------- helpers

func _player() -> GiantPlayer:
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	await step_ticks(1)
	return p


func _stock(p: GiantPlayer) -> void:
	var eq := Armour.empty()
	for id: String in ["armour.iron_hauberk", "armour.iron_greaves", "armour.hide_bracers", "armour.iron_nasal_helm"]:
		Armour.grant(eq, id)
	GameSession.expansion["equipment"] = eq
	p.equipment.grant_weapon("weapon.sword")
	WorldState.add_item("item.iron_ingot", 3, "test")
	WorldState.add_item("item.hide", 2, "test")


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var k := InputEventKey.new()
		k.physical_keycode = code
		k.keycode = code
		k.pressed = down
		Input.parse_input_event(k)
		await get_tree().process_frame
	await get_tree().process_frame


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		e.device = 0
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame


## A mouse button at canvas point `at` (sent as the window's event: Input.parse_input_event, as a hand's click).
func _mouse(at: Vector2, button := MOUSE_BUTTON_LEFT, pressed := true, mask := -1, dbl := false) -> void:
	var pos := get_viewport().get_final_transform() * at
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	e.button_mask = mask if mask >= 0 else ((1 << (button - 1)) if pressed else 0)
	e.double_click = dbl
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await get_tree().process_frame


func _motion(from: Vector2, to: Vector2, held: bool) -> void:
	for i in 6:
		var e := InputEventMouseMotion.new()
		var p := get_viewport().get_final_transform() * from.lerp(to, float(i + 1) / 6.0)
		e.position = p
		e.global_position = p
		e.relative = (to - from) / 6.0
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame


## A mouse drag from `a` to `b` (press, move past the drag threshold, release).
func _drag(a: Vector2, b: Vector2) -> void:
	await _motion(a - Vector2(1, 1), a, false)
	await _mouse(a, MOUSE_BUTTON_LEFT, true, MOUSE_BUTTON_MASK_LEFT)
	await _motion(a, a + Vector2(14, 14), true)
	await _motion(a + Vector2(14, 14), b, true)
	await _mouse(b, MOUSE_BUTTON_LEFT, false, 0)
	await get_tree().process_frame


func _centre(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


func _open(p: GiantPlayer, tab := "Inventory") -> PlayerScreen:
	var ps := stack.open("player", {"player": p, "tab": tab}) as PlayerScreen
	await get_tree().process_frame
	await get_tree().process_frame
	return ps


func _inv(ps: PlayerScreen) -> InventoryPage:
	return ps.page("Inventory") as InventoryPage


# --------------------------------------------------------------------------- opening and the tabs

func test_i_opens_it_and_every_tab_is_reachable() -> void:
	var p := await _player()
	await _key(KEY_I)
	var ps := stack.top() as PlayerScreen
	assert_true(ps != null, "I opens the player screen")
	if ps == null:
		return
	assert_eq(ps.current_tab(), "Inventory", "on its Inventory tab")
	assert_true(get_tree().paused, "the game pauses")
	assert_eq(ps.tab_names(), PackedStringArray(PlayerScreen.TABS), "the tabs")
	assert_true(stack.is_open("inventory") and not stack.is_open("map"), "the old names follow its tab")
	assert_true(ps.build_ms() < 400.0, "it builds at once (%.1f ms)" % ps.build_ms())
	# GROW1 (the Giant screen): four tabs - Bag, Skills, Titans, Map - over the eight H1 pages (PlayerScreen.GROUPS);
	# current_tab() names the page, current_group() the tab. E and Q: next and previous, wrapping
	for i in range(1, PlayerScreen.TABS.size()):
		await _key(KEY_E)
		assert_eq(ps.current_group(), str(PlayerScreen.TABS[i]), "E: the next tab")
	await _key(KEY_E)
	assert_eq(ps.current_tab(), "Inventory", "E wraps")
	await _key(KEY_Q)
	assert_eq(ps.current_group(), "Map", "Q wraps back")
	# the number keys
	for i in PlayerScreen.TABS.size():
		await _key(KEY_1 + i)
		assert_eq(ps.current_group(), str(PlayerScreen.TABS[i]), "%d: its tab" % (i + 1))
	await _key(KEY_5)
	assert_eq(ps.current_group(), "Map", "5: no fifth tab")
	# the pad's shoulders
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	assert_eq(ps.current_tab(), "Inventory", "RB: the next (wrapping)")
	await _pad(JOY_BUTTON_LEFT_SHOULDER)
	assert_eq(ps.current_group(), "Map", "LB: the previous")
	# a click on each tab's button, then on each of its pages' buttons in the row under it
	for tb: Button in ps.tab_buttons().slice(0, PlayerScreen.TABS.size()):
		await _mouse(_centre(tb))
		await _mouse(_centre(tb), MOUSE_BUTTON_LEFT, false)
		assert_eq(ps.current_group(), tb.text, "a click opens %s" % tb.text)
		assert_true(UiKit.is_tab_open(tb), "its button shows it open")
		var pages: Array = PlayerScreen.GROUPS[tb.text]
		for page_name: String in pages:
			if pages.size() > 1:
				var sb: Button = ps.tab_buttons().filter(func(b: Button) -> bool: return b.name == "Sub_" + page_name)[0]
				assert_true(sb.is_visible_in_tree(), "%s has its button under %s" % [page_name, tb.text])
				await _mouse(_centre(sb))
				await _mouse(_centre(sb), MOUSE_BUTTON_LEFT, false)
				assert_true(UiKit.is_tab_open(sb), "its button shows it open")
			assert_eq(ps.current_tab(), page_name, "the page %s" % page_name)
			assert_true(ps.page(page_name) != null and ps.page(page_name).visible, "its page shows")
	assert_eq(PlayerScreen.GROUPS["Skills"], ["Abilities", "Character", "Talents"], "Skills: the moves, then the advanced pages")
	# the dedicated keys: another tab opens theirs, their own closes the screen
	await _key(KEY_C)
	assert_eq(ps.current_tab(), "Character", "C: the Character tab")
	await _key(KEY_J)
	assert_eq(ps.current_tab(), "Journal", "J: the journal")
	assert_true(stack.is_open("journal"), "is_open names the journal")
	await _key(KEY_M)
	assert_eq(ps.current_tab(), "Map", "M: the map")
	assert_true(ps.page("Map") is MapScreen, "the map is the MapScreen as a page")
	await _key(KEY_M)
	assert_false(stack.any_open(), "M on the map closes it")
	assert_false(get_tree().paused, "and the game runs again")
	await _key(KEY_I)
	assert_true(stack.top() is PlayerScreen, "I opens it again")
	await _key(KEY_I)
	assert_false(stack.any_open(), "I on the Inventory tab closes it")
	await _key(KEY_J)
	assert_eq((stack.top() as PlayerScreen).current_tab(), "Journal", "J opens it on the journal")
	await _key(KEY_ESCAPE)
	assert_false(stack.any_open(), "Esc closes it")
	stack.open("character", {"player": p})
	assert_eq((stack.top() as PlayerScreen).current_tab(), "Character", "the old Character name opens its tab")
	stack.open("map", {"player": p})
	assert_eq(stack.count(), 1, "an old name opened again shows its tab, no second screen")
	assert_eq((stack.top() as PlayerScreen).current_tab(), "Map", "on the map")


func test_pause_menu_character_entry() -> void:
	var p := await _player()
	var pm := stack.open("pause") as PauseMenu
	await get_tree().process_frame
	var b := pm.item("Character")
	assert_true(b != null, "the pause menu has Character")
	if b != null:
		b.pressed.emit()
	await get_tree().process_frame
	assert_true(stack.top() is PlayerScreen and (stack.top() as PlayerScreen).current_tab() == "Character",
		"it opens the player screen on its Character tab")
	assert_true((stack.top() as PlayerScreen).player == p, "with the giant")



## FU1: the world is not drawn under the player screen (it covers all but a thin rim); the pause menu leaves it
## drawn, and closing the screen draws it again.
func test_world_not_drawn_under_it() -> void:
	var p := await _player()
	var vp := stack.get_viewport()
	assert_false(vp.disable_3d, "the world is drawn before")
	stack.open("pause")
	await get_tree().process_frame
	assert_false(vp.disable_3d, "the pause menu is see-through: the world is drawn under it")
	stack.close_all()
	await get_tree().process_frame
	var ps := await _open(p)
	assert_true(ps.covers_world(), "the player screen covers the world")
	assert_true(vp.disable_3d, "the world is not drawn under it")
	ps.close()
	await get_tree().process_frame
	assert_false(vp.disable_3d, "closed, the world is drawn again")
	ps = await _open(p)
	vp.disable_3d = false   # a screen closed over it (the creator's on_close) turned it on again
	var over := stack.open("pause") as PauseMenu
	await get_tree().process_frame
	over.close()
	await get_tree().process_frame
	assert_true(vp.disable_3d, "a change of the stack turns it off again while the player screen is open")
	stack.close_all()
	await get_tree().process_frame
	assert_false(vp.disable_3d, "and on again once it closes")

# --------------------------------------------------------------------------- the mouse

func test_drag_to_equip_unequip_and_rearrange() -> void:
	var p := await _player()
	_stock(p)
	var ps := await _open(p)
	var inv := _inv(ps)
	await get_tree().process_frame
	var greaves := inv.cell_of("armour.iron_greaves")
	assert_true(greaves != null, "the greaves are in the bag")
	# the wrong slot: refused with the reason
	await _drag(_centre(greaves), _centre(inv.slot_tiles["head"]))
	assert_eq(str(GameSession.expansion.equipment.slots.head), "", "nothing put on the head")
	assert_true(inv.status_text().contains("legs") and inv.status_text().contains("not the head"),
		"the reason shown (%s)" % inv.status_text())
	# its own slot
	greaves = inv.cell_of("armour.iron_greaves")
	await _drag(_centre(greaves), _centre(inv.slot_tiles["legs"]))
	assert_eq(str(GameSession.expansion.equipment.slots.legs), "armour.iron_greaves", "dragged onto the legs: worn")
	assert_true(inv.cell_of("armour.iron_greaves") == null, "no longer in the bag")
	assert_eq(inv.slot_tiles["legs"].item, "armour.iron_greaves", "its slot shows it")
	# onto the giant himself
	await _drag(_centre(inv.cell_of("armour.iron_hauberk")), _centre(inv.doll))
	assert_eq(str(GameSession.expansion.equipment.slots.chest), "armour.iron_hauberk", "dropped on the giant: worn")
	# a slot back onto the bag
	await _drag(_centre(inv.slot_tiles["legs"]), _centre(inv.cells[inv.cells.size() - 1]))
	assert_eq(str(GameSession.expansion.equipment.slots.legs), "", "the legs dragged onto the bag: taken off")
	assert_true(inv.cell_of("armour.iron_greaves") != null, "back in the bag")
	# the weapon slot never empties
	await _drag(_centre(inv.slot_tiles["weapon"]), _centre(inv.cells[inv.cells.size() - 1]))
	assert_eq(p.equipment.weapon_id(), "weapon.club", "the club stays in hand")
	assert_true(inv.status_text().contains("always holds a weapon"), "and says why (%s)" % inv.status_text())
	# rearranging: onto an empty cell, then onto another thing (they swap)
	var ids := inv.cell_ids()
	var ingot_at := ids.find("item.iron_ingot")
	var far := ids.size() - 2
	await _drag(_centre(inv.cells[ingot_at]), _centre(inv.cells[far]))
	assert_eq(inv.cell_ids()[far], "item.iron_ingot", "moved to the empty cell")
	assert_eq(str(BagOrder.live().order[far]), "item.iron_ingot", "kept in the bag's arrangement")
	var hide_at := inv.cell_ids().find("item.hide")
	await _drag(_centre(inv.cells[hide_at]), _centre(inv.cells[far]))
	assert_eq(inv.cell_ids()[far], "item.hide", "onto the ingot: the hide moves there")
	assert_eq(inv.cell_ids()[hide_at], "item.iron_ingot", "and the ingot takes its place")
	# the arrangement goes into the save and comes back
	var doc := ExpansionState.write_into({}, GameSession.expansion)
	var back := ExpansionState.from_doc(JSON.parse_string(JSON.stringify(doc)))
	assert_eq(back.bag.order, BagOrder.live().order, "written and read back")
	assert_true(ExpansionState.validate(doc).is_empty(), "the document validates")
	# right-click: on at once
	await _mouse(_centre(inv.cell_of("armour.hide_bracers")), MOUSE_BUTTON_RIGHT)
	await _mouse(_centre(inv.cell_of("armour.hide_bracers")) if inv.cell_of("armour.hide_bracers") != null
		else Vector2.ZERO, MOUSE_BUTTON_RIGHT, false)
	assert_eq(str(GameSession.expansion.equipment.slots.arms), "armour.hide_bracers", "right-click puts it on")
	await _mouse(_centre(inv.slot_tiles["arms"]), MOUSE_BUTTON_RIGHT)
	await _mouse(_centre(inv.slot_tiles["arms"]), MOUSE_BUTTON_RIGHT, false)
	assert_eq(str(GameSession.expansion.equipment.slots.arms), "", "right-click on its slot takes it off")
	# a weapon onto the weapon slot
	await _drag(_centre(inv.cell_of("weapon.sword")), _centre(inv.slot_tiles["weapon"]))
	assert_eq(p.equipment.weapon_id(), "weapon.sword", "the sword dragged onto the weapon slot: in hand (%s)" % inv.status_text())


func test_keyboard_pick_up_and_place() -> void:
	var p := await _player()
	_stock(p)
	var ps := await _open(p)
	var inv := _inv(ps)
	var c := inv.cell_of("armour.iron_nasal_helm")
	c.grab_focus()
	await _key(KEY_ENTER)
	assert_eq(str(inv.holding().get("id", "")), "armour.iron_nasal_helm", "Enter picks the helm up")
	assert_eq(inv.slot_tiles["head"].state(), "valid", "its slot lights up")
	assert_eq(inv.slot_tiles["legs"].state(), "dim", "the others dim")
	await _key(KEY_ESCAPE)
	assert_true(inv.holding().is_empty() and stack.any_open(), "Esc puts it back first, the screen stays")
	inv.cell_of("armour.iron_nasal_helm").grab_focus()
	await _key(KEY_ENTER)
	inv.slot_tiles["head"].grab_focus()
	await _key(KEY_ENTER)
	assert_eq(str(GameSession.expansion.equipment.slots.head), "armour.iron_nasal_helm", "placed on the head: worn")
	# a slot picked up and placed on the bag: off
	inv.slot_tiles["head"].grab_focus()
	await _key(KEY_ENTER)
	inv.cells[inv.cells.size() - 1].grab_focus()
	await _key(KEY_ENTER)
	assert_eq(str(GameSession.expansion.equipment.slots.head), "", "the head's helm placed on the bag: off")
	# F at once, and the pad's A and X
	inv.cell_of("armour.iron_greaves").grab_focus()
	await _key(KEY_F)
	assert_eq(str(GameSession.expansion.equipment.slots.legs), "armour.iron_greaves", "F puts it on")
	inv.cell_of("armour.hide_bracers").grab_focus()
	await _pad(JOY_BUTTON_A)
	inv.slot_tiles["arms"].grab_focus()
	await _pad(JOY_BUTTON_A)
	assert_eq(str(GameSession.expansion.equipment.slots.arms), "armour.hide_bracers", "pad A, A: placed")
	inv.slot_tiles["arms"].grab_focus()
	await _pad(JOY_BUTTON_X)
	assert_eq(str(GameSession.expansion.equipment.slots.arms), "", "pad X takes it off")
	await _pad(JOY_BUTTON_B)
	assert_false(stack.any_open(), "B closes the screen")


func test_stat_deltas_and_planned_points() -> void:
	var p := await _player()
	_stock(p)
	var ps := await _open(p)
	var inv := _inv(ps)
	inv.cell_of("armour.iron_hauberk").grab_focus()
	await get_tree().process_frame
	var d := ps.stats.delta_values()
	assert_true(float(d.get("armour", 0.0)) > 0.0, "the hauberk's armour shows as a gain (%s)" % str(d))
	assert_true(ps.stats.delta_title().contains("Iron Hauberk"), "named: %s" % ps.stats.delta_title())
	assert_true(inv.detail_text().contains("Armour") and inv.detail_text().contains("->"), "the detail compares")
	var tip := inv.tooltip_for("armour.iron_hauberk")
	assert_true(tip != null and tip.get_child_count() > 0, "a tooltip with its comparison")
	tip.free()
	inv.cell_of("weapon.sword").grab_focus()
	await get_tree().process_frame
	assert_true(ps.stats.delta_values().has("damage"), "the sword's damage difference")
	# planned attribute points
	p.progression.unspent_attribute_points = 3
	ps.show_tab_named("Character")
	var cp := ps.page("Character") as CharacterPage
	cp.panel_ui.add_point("endurance")
	await get_tree().process_frame
	assert_true(float(ps.stats.delta_values().get("health_max", 0.0)) > 0.0, "a point of Endurance: more health")
	assert_eq(int(ps.stats.delta_values().get("endurance", 0)), 1, "and the attribute itself")
	cp.panel_ui.reset()
	assert_true(ps.stats.delta_values().is_empty(), "reset: no difference")


func test_in_a_fight_nothing_changes() -> void:
	var p := await _player()
	_stock(p)
	p.entity.combatant.pools.mark_combat()
	var ps := await _open(p)
	assert_true(ps != null and stack.is_open("player"), "the screen opens in a fight")
	var inv := _inv(ps)
	var r := inv.put_on("armour.iron_hauberk")
	assert_false(bool(r.ok), "nothing is put on")
	assert_true(str(r.message).begins_with(InventoryScreen.COMBAT_MESSAGE), "it says why: %s" % r.message)
	assert_eq(str(GameSession.expansion.equipment.slots.chest), "", "unchanged")


# --------------------------------------------------------------------------- the layout

func test_every_tab_fits_1280x720() -> void:
	var p := await _player()
	_stock(p)
	var ps := await _open(p)
	var view := Rect2(Vector2.ZERO, VIEW)
	var frame := ps.get_node("Frame") as Control
	assert_true(view.encloses(frame.get_global_rect()), "the frame is inside the window")
	assert_true(frame.get_global_rect().end.y <= 720.0 - 30.0, "and above the footer hint")
	for tab: String in PlayerScreen.PAGES:   # GROW1: every page of the four tabs
		ps.show_tab_named(tab)
		await get_tree().process_frame
		await get_tree().process_frame
		var bad := PackedStringArray()
		var fr := frame.get_global_rect().grow(1.0)
		for n in ps.page(tab).find_children("*", "Control", true, false):
			var c := n as Control
			if not c.is_visible_in_tree() or _in_scroll(c, ps.page(tab)) or c.get_global_rect().size == Vector2.ZERO:
				continue
			if not fr.encloses(c.get_global_rect()):
				bad.append("%s %s" % [c.name, str(c.get_global_rect())])
		assert_true(bad.is_empty(), "%s: every control inside the frame: %s" % [tab, ", ".join(bad.slice(0, 6))])
	assert_true(ps.stats.get_global_rect().end.y <= frame.get_global_rect().end.y + 1.0, "the stats panel fits")


func _in_scroll(c: Control, stop: Node) -> bool:
	var n := c.get_parent()
	while n != null and n != stop.get_parent():
		if n is ScrollContainer:
			return true
		n = n.get_parent()
	return false
