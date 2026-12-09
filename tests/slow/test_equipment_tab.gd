extends IntegrationSuite
## B1: the equipment and the forge's three tabs, as a player meets them. H1 moved the Character menu's Equipment tab
## into the player screen's Inventory tab (InventoryPage): the seven slots with what each wears and its Show / Hide;
## a piece's numbers before -> after; putting one on and taking it off; the set bonuses and the totals (the stats
## panel); the pad's way through it (a slot, its piece picked up, the bag); the forge's tabs (C5: Make, Weapon, Reforge)
## (LB / RB) with their rows, details and actions. Every tab of both fits 1280 x 720 above the footer.

const VIEW := Vector2(1280, 720)
const FORGE := "res://scenes/world/forge.tscn"

var stack: ScreenStack
var frame: Control


func before_each() -> void:
	await super()
	InputBindings.reset_device()
	var layer := CanvasLayer.new()
	layer.layer = 10
	world.add_child(layer)
	frame = Control.new()
	frame.size = VIEW
	layer.add_child(frame)
	stack = ScreenStack.new()
	frame.add_child(stack)
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()
	ForgeScreen.reset_session()
	await get_tree().process_frame


func after_each() -> void:
	if is_instance_valid(stack):
		stack.close_all()
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	InputBindings.reset_device()
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()
	await super()


func _player() -> GiantPlayer:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(1)
	return p


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = pressed
		e.device = 0
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _rect(c: Control) -> Rect2:
	return Rect2(c.get_global_rect().position - frame.get_global_rect().position, c.size)


func _owns(ids: Array) -> void:
	for id: Variant in ids:
		Armour.grant(GameSession.expansion.equipment, str(id))


func _inventory(p: GiantPlayer) -> InventoryPage:
	var inv := PlayerScreen.open_page(stack, "inventory", {"player": p}) as InventoryPage
	await get_tree().process_frame
	await get_tree().process_frame
	return inv


func test_the_equipment_tab_puts_armour_on_and_off() -> void:
	var p := await _player()
	_owns(["armour.iron_hauberk", "armour.iron_greaves", "armour.quarry_greaves", "armour.quarry_pauldrons"])
	var inv := await _inventory(p)
	assert_eq(inv.slot_tiles.size(), 8, "the seven armour slots and the weapon")
	assert_eq(inv.slot_tiles["head"].item, "", "the head empty")
	var legs: Array = CharacterScreen.slot_options("legs").map(func(o: Dictionary) -> String: return str(o.label))
	assert_eq(legs, ["Iron Greaves", "Quarry Greaves"], "the legs' pieces owned, the sets in order")
	var cmp := CharacterScreen.compare_lines(p, "legs", "armour.quarry_greaves")
	assert_true(Array(cmp).any(func(l: String) -> bool: return l.begins_with("Armour 0 -> 8") and l.ends_with("better")),
		"before -> after: %s" % [cmp])
	assert_true(Array(cmp).any(func(l: String) -> bool: return l.contains("Weight 0.0 -> 3.0: worse")), "its weight")
	inv.cell_of("armour.quarry_greaves").grab_focus()
	assert_true(inv.detail_text().contains("Armour 0 -> 8"), "the detail shows them: %s" % inv.detail_text())
	assert_true(bool(inv.put_on("armour.quarry_greaves").ok), "put on")
	assert_eq(str(GameSession.expansion.equipment.slots.legs), "armour.quarry_greaves", "worn")
	assert_eq(inv.slot_tiles["legs"].item, "armour.quarry_greaves", "the slot says so")
	assert_true(bool(inv.put_on("armour.quarry_pauldrons").ok), "the pauldrons")
	var sets := StatsPanel.sets_text(p)
	assert_true(sets.contains("Quarry set, 2 pieces - Quarried: Poise +10"), "the 2-piece bonus earned: %s" % sets)
	assert_true(sets.contains("Not yet: Quarry set, 4 pieces (2 worn) - Stonebound"), "the 4-piece not yet")
	assert_eq(int(StatsPanel.snapshot(p).armour), 17, "the totals")
	# show / hide: hidden still counts
	inv.slot_tiles["shoulders"].grab_focus()
	assert_true(inv.detail_buttons.any(func(b: Button) -> bool: return b.text == "Hide on the giant"), "a Hide button")
	inv.toggle_shown("shoulders")
	await get_tree().process_frame
	assert_true(Armour.is_hidden(GameSession.expansion.equipment, "shoulders"), "hidden")
	assert_true(inv.slot_tiles["shoulders"].hidden_piece, "the slot says so")
	assert_eq(int(StatsPanel.snapshot(p).armour), 17, "and it still counts")
	assert_false((p.appearance.look().accessories as Array).has("Armour_quarry_pauldrons"), "not drawn")
	# take it off
	assert_true(bool(inv.take_off("legs").ok), "taken off")
	assert_eq(str(GameSession.expansion.equipment.slots.legs), "", "the legs empty")
	assert_true(Armour.owns(GameSession.expansion.equipment, "armour.quarry_greaves"), "and still owned")


func test_a_pad_goes_through_the_equipment_tab() -> void:
	var p := await _player()
	_owns(["armour.hide_hooded_mantle"])
	var inv := await _inventory(p)
	assert_eq(_focus(), inv.cell_of("armour.hide_hooded_mantle"), "the mantle in the bag has the focus")
	await _pad(JOY_BUTTON_A)
	assert_eq(inv.slot_tiles["shoulders"].state(), "valid", "A picks it up: its slot lights up")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _pad(JOY_BUTTON_DPAD_LEFT)
	assert_eq(_focus(), inv.slot_tiles["shoulders"], "down, left, left: the shoulders")
	await _pad(JOY_BUTTON_A)
	assert_eq(str(GameSession.expansion.equipment.slots.shoulders), "armour.hide_hooded_mantle", "A puts it on")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	assert_eq((stack.top() as PlayerScreen).current_group(), "Skills", "RB: the next tab (GROW1: Skills)")


func test_the_forge_tabs() -> void:
	var p := await _player()
	var f := (load(FORGE) as PackedScene).instantiate() as Forge
	f.world_id = "test.b1_forge_tabs"
	f.position = Vector3(10, 0, 0)
	world.add_child(f)
	await step_ticks(1)
	WorldState.add_item("item.hide", 9, "test")
	var screen := stack.open("forge", {"forge": f, "player": p}) as ForgeScreen
	await get_tree().process_frame
	assert_eq(Array(screen.tab_names()), ["Make", "Weapon", "Reforge"], "three tabs (C5: Make first)")
	assert_eq(screen.current_tab(), "Make", "it opens on Make")
	assert_true(screen.banner_text().begins_with("Next titan: Stoneback"), "the next titan: %s" % screen.banner_text())
	assert_true(screen.banner_text().contains("Steady Charm"), "and the gear that helps: %s" % screen.banner_text())
	assert_true(screen.rows_text()[0].begins_with("Steady Charm"), "his charm first: %s" % screen.rows_text()[0])
	screen.open_all_folds()   # (C5 fix-up: the list opens folded)
	assert_eq(screen.row_buttons.size(), 85 + _titan_weapons(),
		"every armour recipe (C5: 59 pieces and the ten charms; the four generated gear sets' 16) and every titan weapon, in one list")
	assert_true(Array(screen.rows_text()).any(func(t: String) -> bool: return t.begins_with("Quarry Maul")),
		"the titan weapon with Stoneback's group")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	assert_eq(screen.current_tab(), "Weapon", "RB: Weapon")
	assert_true(screen.rows_text().has("Oak Club"), "Weapon: the weapon in hand: %s" % [screen.rows_text()])
	screen.show_tab(0)
	var hood := -1
	for k in screen.row_buttons.size():
		if screen.rows_text()[k].begins_with("Hooded Hide Mantle"):
			hood = k
	screen.select(hood)
	assert_true(screen.detail_text().contains("Blows hurt"), "what it does, in plain words (GROW1: no stat jargon): %s" % screen.detail_text())
	assert_false(screen.reforge_button.disabled, "three hides: Make")
	assert_eq(screen.reforge_button.text, "Make", "the action says what it does")
	assert_true(screen.press_action().ok, "made")
	assert_true(Armour.owns(GameSession.expansion.equipment, "armour.hide_hooded_mantle"), "owned")
	screen.show_tab(2)
	assert_eq(screen.rows_text(), PackedStringArray(["Hooded Hide Mantle  (tier 1 of 3)"]), "Reforge: the piece owned")
	screen.select(0)
	assert_eq(screen.reforge_button.text, "Reforge to tier 2", "its next tier")
	assert_eq(screen.perk_buttons.size(), 3, "its three perks to choose from")
	var out := screen.press_perk("armour_perk.frostproof")
	assert_true(out.ok, "a perk chosen: %s" % out.message)
	assert_eq(Armour.perk_of(GameSession.expansion.equipment, "armour.hide_hooded_mantle"), "armour_perk.frostproof", "kept")
	assert_true(screen.press_action().ok, "two hides: tier 2")
	assert_eq(screen.rows_text()[0], "Reforged Hooded Hide Mantle  (tier 2 of 3)", "the row follows")


func _titan_weapons() -> int:
	var n := 0
	for rec: Dictionary in GameData.records_of_type("recipe"):
		if str(rec.makes).begins_with("weapon."):
			n += 1
	return n


func test_every_tab_of_both_fits_1280_by_720() -> void:
	var p := await _player()
	for sid: String in Armour.set_ids():
		_owns(Armour.set_pieces(sid))
	for id: Variant in Armour.set_pieces("armour_set.quarry"):
		Armour.equip(GameSession.expansion.equipment, str(id))
	Armour.equip(GameSession.expansion.equipment, "armour.iron_hauberk")
	Armour.equip(GameSession.expansion.equipment, "armour.iron_nasal_helm")
	Armour.equip(GameSession.expansion.equipment, "armour.hide_kilt")
	var inv := await _inventory(p)
	var ps := stack.top() as PlayerScreen
	var room := Rect2(Vector2.ZERO, Vector2(VIEW.x, _rect(stack.get_node("NavHint") as Control).position.y))
	var bad := PackedStringArray()
	for s: String in InventoryPage.ALL_SLOTS:
		inv.slot_tiles[s].grab_focus()
		await get_tree().process_frame
		await get_tree().process_frame
		for c: Control in [ps.get_node("Frame") as Control, ps.close_button, ps.stats]:
			if not room.grow(0.5).encloses(_rect(c)):
				bad.append("Inventory (%s): %s %s" % [s, c.name, _rect(c)])
		for b: Button in inv.detail_buttons:
			if not _rect(ps.get_node("Frame") as Control).grow(0.5).encloses(_rect(b)):
				bad.append("Inventory (%s): button %s outside the panel %s" % [s, b.text, _rect(b)])
	stack.close_all()
	var f := (load(FORGE) as PackedScene).instantiate() as Forge
	f.world_id = "test.b1_forge_fit"
	world.add_child(f)
	await step_ticks(1)
	var fs := stack.open("forge", {"forge": f, "player": p}) as ForgeScreen
	await get_tree().process_frame
	room = Rect2(Vector2.ZERO, Vector2(VIEW.x, _rect(stack.get_node("NavHint") as Control).position.y))
	for i in ForgeScreen.TABS.size():
		fs.show_tab(i)
		for k in mini(fs.row_buttons.size(), 12):
			fs.select(k)
			await get_tree().process_frame
			await get_tree().process_frame
			var cs: Array[Control] = [fs.get_node("Frame") as Control, fs.leave_button, fs.reforge_button]
			if fs.pin_button.visible:
				cs.append(fs.pin_button)
			for c: Control in cs:
				if not room.grow(0.5).encloses(_rect(c)):
					bad.append("forge %s row %d: %s %s" % [ForgeScreen.TABS[i], k, c.name, _rect(c)])
	assert_eq(bad, PackedStringArray(), "every tab of both screens fits above the footer")


## C5: the Make tab - every row of a fresh giant's list (the next titan's charm first) fits 1280 x 720 with its Make and
## Pin; a material short shows red with where it is found, a material there a tick; Pin puts the recipe in the
## tracker and Unpin takes it out; Make takes the materials, gives the charm and unpins it.
func test_the_make_tab_fits_pins_and_makes() -> void:
	var p := await _player()
	var f := (load(FORGE) as PackedScene).instantiate() as Forge
	f.world_id = "test.c5_make"
	world.add_child(f)
	await step_ticks(1)
	WorldState.add_item("item.hide", 1, "test")
	var fs := stack.open("forge", {"forge": f, "player": p}) as ForgeScreen
	await get_tree().process_frame
	fs.open_all_folds()   # (C5 fix-up: every row, every fold open)
	var room := Rect2(Vector2.ZERO, Vector2(VIEW.x, _rect(stack.get_node("NavHint") as Control).position.y))
	var bad := PackedStringArray()
	for k in fs.row_buttons.size():
		fs.select(k)
		fs.row_buttons[k].grab_focus()
		await get_tree().process_frame
		await get_tree().process_frame
		var cs: Array[Control] = [fs.get_node("Frame") as Control, fs.leave_button, fs.reforge_button,
			fs.row_buttons[k]]
		if fs.pin_button.visible:
			cs.append(fs.pin_button)
		for c: Control in cs:
			if not room.grow(0.5).encloses(_rect(c)):
				bad.append("Make row %d (%s): %s %s" % [k, fs.rows_text()[k], c.name, _rect(c)])
	assert_eq(bad, PackedStringArray(), "every Make row fits above the footer, its Make and Pin on screen")
	fs.select(0)
	assert_true(fs.rows_text()[0].begins_with("Steady Charm") and fs.rows_text()[0].ends_with("need more"),
		"Stoneback's charm first, short: %s" % fs.rows_text()[0])
	var mats := fs.material_lines()
	assert_true(Array(mats).any(func(l: String) -> bool: return l.begins_with("short Wolf Hide 1/2 - Found: ")),
		"the hide short, with where it is found: %s" % [mats])
	assert_true(fs.reforge_button.disabled and fs.reforge_button.text == "Make", "Make waits for the materials")
	assert_true(fs.pin_button.visible and fs.pin_button.text == "Pin", "Pin offered")
	assert_eq(str(fs.press_pin().pinned), "recipe.charm_steady", "pinned")
	assert_eq(fs.pin_button.text, "Unpin", "the button turns to Unpin")
	assert_eq(str(CraftGuide.pin_lines().title), "Make: Steady Charm", "the tracker names it")
	assert_eq(str(fs.press_pin().pinned), "", "unpinned")
	assert_true(CraftGuide.pin_lines().is_empty(), "and the tracker lets it go")
	fs.press_pin()
	WorldState.add_item("item.hide", 1, "test")
	WorldState.add_item("item.iron_ingot", 1, "test")
	fs.refresh()
	fs.select(0)
	assert_false(fs.reforge_button.disabled, "everything there: Make")
	assert_true(Array(fs.material_lines()).all(func(l: String) -> bool: return l.begins_with("ok ")), "every tick green")
	assert_true(fs.press_action().ok, "made")
	assert_true(Armour.owns(GameSession.expansion.equipment, "armour.charm_steady"), "the charm is his")
	assert_eq(WorldState.count_of("item.hide") + WorldState.count_of("item.iron_ingot"), 0, "its materials spent")
	assert_eq(CraftGuide.pinned(), "", "a made recipe is unpinned")
	assert_true(fs.rows_text()[0].ends_with("you have it"), "the row says so: %s" % fs.rows_text()[0])


## C5 fix-up: the Make list in folds - the next titan's open at the top, every other titan standing folded to a header
## with his portrait and how many of his things can be made now, "Plain gear" its own fold, the beaten titans under
## one fold at the bottom; a header opens and closes with the pad's A, Enter or a click, the focus staying on it; the
## folds and "Show only what I can make now" are kept for the session; every row of every fold fits.
func test_the_make_tab_folds_and_its_filter() -> void:
	var p := await _player()
	var f := (load(FORGE) as PackedScene).instantiate() as Forge
	f.world_id = "test.c5_folds"
	world.add_child(f)
	await step_ticks(1)
	WorldState.add_item("item.hide", 3, "test")
	WorldState.add_item("item.wood_scrap", 1, "test")
	var fs := stack.open("forge", {"forge": f, "player": p}) as ForgeScreen
	await get_tree().process_frame
	var heads := fs.headers_text()
	assert_true(heads[0].begins_with("open Next titan: Stoneback"), "the next titan's fold, open, first: %s" % heads[0])
	assert_eq(heads.size(), 11, "the next, nine others standing, plain gear: %s" % [heads])
	for k in range(1, heads.size()):
		assert_true(heads[k].begins_with("closed "), "the others folded: %s" % heads[k])
	assert_true(heads[1].begins_with("closed The Ogre King - 1 thing you can make"), "his header counts: %s" % heads[1])
	assert_true(heads[heads.size() - 1].begins_with("closed Plain gear - "), "plain gear its own fold, last: %s" % heads[-1])
	assert_true(fs.row_buttons.size() <= 8, "a short list: %d rows" % fs.row_buttons.size())
	assert_true(fs.rows_text()[0].begins_with("Steady Charm"), "his charm first")
	# the pad: up from the first row to its header, A closes it, A opens it, the focus staying on it
	fs.row_buttons[0].grab_focus()
	await get_tree().process_frame
	await _pad(JOY_BUTTON_DPAD_UP)
	assert_eq(_focus(), fs.header_buttons[0], "up: the next titan's header")
	await _pad(JOY_BUTTON_A)
	assert_true(fs.headers_text()[0].begins_with("closed Next titan"), "A closes it")
	assert_eq(_focus(), fs.header_buttons[0], "the focus stays on it")
	assert_false(Array(fs.rows_text()).any(func(t: String) -> bool: return t.begins_with("Steady Charm")), "its rows gone")
	await _pad(JOY_BUTTON_A)
	assert_true(fs.headers_text()[0].begins_with("open Next titan"), "A opens it again")
	assert_eq(_focus(), fs.header_buttons[0], "still on it")
	# a click on another header opens his fold
	var ogre := fs.header_buttons[1]
	var at := get_viewport().get_final_transform() * ogre.get_global_rect().get_center()
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	Input.parse_input_event(mm)
	Input.flush_buffered_events()
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = at
		e.global_position = at
		if pressed:
			e.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame
	await get_tree().process_frame
	assert_true(fs.headers_text()[1].begins_with("open The Ogre King"), "a click opens it: %s" % fs.headers_text()[1])
	assert_true(Array(fs.rows_text()).any(func(t: String) -> bool: return t == "Thick-hide Charm  - can make"),
		"his charm, ready: %s" % [fs.rows_text()])
	# Enter on a header
	fs.header_buttons[1].grab_focus()
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var k := InputEventKey.new()
		k.keycode = KEY_ENTER
		k.physical_keycode = KEY_ENTER
		k.pressed = pressed
		Input.parse_input_event(k)
		Input.flush_buffered_events()
		await get_tree().process_frame
	await get_tree().process_frame
	assert_true(fs.headers_text()[1].begins_with("closed The Ogre King"), "Enter closes it")
	fs.toggle_fold("titan:titan.ogre_king")
	# kept for the session
	stack.close_all()
	fs = stack.open("forge", {"forge": f, "player": p}) as ForgeScreen
	await get_tree().process_frame
	assert_true(fs.headers_text()[1].begins_with("open The Ogre King"), "opened again: kept")
	# the beaten ones under one fold at the bottom
	stack.close_all()
	WorldState.set_flag("boss.stoneback.defeated", true)
	fs = stack.open("forge", {"forge": f, "player": p}) as ForgeScreen
	await get_tree().process_frame
	heads = fs.headers_text()
	assert_true(heads[heads.size() - 1].begins_with("closed Beaten titans (1)"), "the beaten fold last: %s" % [heads])
	assert_false(fs.banner_text().contains("Stoneback"), "never the next titan: %s" % fs.banner_text())
	assert_false(Array(fs.rows_text()).any(func(t: String) -> bool: return t.begins_with("Steady Charm")), "folded away")
	fs.toggle_fold("beaten")
	assert_true(Array(fs.rows_text()).any(func(t: String) -> bool: return t.begins_with("Quarry Maul")), "opened: his gear")
	var last := fs.header_buttons[fs.header_buttons.size() - 1]
	for i in 4:
		await get_tree().process_frame
	assert_eq(_focus(), last, "the focus on the beaten fold")
	var view := _rect(fs.get_node("Frame").find_child("Filter", true, false).get_parent().get_child(1) as Control)
	assert_true(view.grow(1.0).encloses(_rect(last)), "scrolled to it: %s in %s" % [_rect(last), view])
	var below: Control = fs._list_items[fs._list_items.find(last) + 1]
	assert_true(view.grow(1.0).encloses(_rect(below)), "and to what it holds: %s in %s" % [_rect(below), view])
	# the filter
	fs.set_only_can_make(true)
	assert_true(fs.headers_text().is_empty(), "filtered: no folds")
	assert_true(fs.row_buttons.size() >= 1, "what can be made")
	for t: String in fs.rows_text():
		assert_true(t.ends_with("can make"), "only what can be made: %s" % t)
	assert_eq(_focus(), fs.filter_button, "the focus stays on the toggle")
	stack.close_all()
	fs = stack.open("forge", {"forge": f, "player": p}) as ForgeScreen
	await get_tree().process_frame
	assert_true(ForgeScreen.only_can_make and fs.headers_text().is_empty(), "kept for the session")
	WorldState.remove_item("item.hide", 3, "test")
	fs.refresh()
	assert_eq(fs.row_buttons.size(), 0, "nothing to make: no rows")
	assert_true(fs.detail_text() == "" or not fs.reforge_button.visible or fs.reforge_button.disabled, "nothing to make")
	fs.set_only_can_make(false)
	assert_false(fs.headers_text().is_empty(), "off: the folds again")
	# every row of every fold fits
	fs.open_all_folds()
	await get_tree().process_frame
	var lcard := _rect(fs.get_node("Frame").find_child("Filter", true, false).get_parent() as Control)
	for b: Button in fs.header_buttons:
		assert_true(b.size.x <= lcard.size.x + 0.5, "%s fits the list's width" % b.name)


## C5 fix-up: the act-one case - in the Valley the main quest leads to the Ogre King, so the banner and the list name
## him (not Stoneback, the roster's first), and say why in a few words.
func test_the_banner_names_the_titan_the_player_is_heading_for() -> void:
	var p := await _player()
	var f := (load(FORGE) as PackedScene).instantiate() as Forge
	f.world_id = "test.c5_banner"
	world.add_child(f)
	await step_ticks(1)
	assert_true(Quests.start_quest("quest.main"), "the Valley's main quest")
	var fs := stack.open("forge", {"forge": f, "player": p}) as ForgeScreen
	await get_tree().process_frame
	assert_true(fs.banner_text().begins_with("Next titan: The Ogre King"), "him: %s" % fs.banner_text())
	assert_true(fs.banner_text().contains("The Thick-hide Charm helps: his big hits hurt less. You can win without it."),
		"what helps, in one plain sentence: %s" % fs.banner_text())
	assert_true(fs.banner_text().ends_with("The quest you follow leads to him."), "and why: %s" % fs.banner_text())
	assert_true(fs.headers_text()[0].begins_with("open Next titan: The Ogre King"), "his fold first, open")
	assert_true(fs.headers_text()[1].begins_with("closed Stoneback"), "Stoneback folded after him")
	stack.close_all()
	Quests.tracked_quest_id = ""
