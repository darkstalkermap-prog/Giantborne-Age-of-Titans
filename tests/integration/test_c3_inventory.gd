extends IntegrationSuite
## C3 (decision C3-5): the inventory on I - the worn slots, the bag, loot landing in it, putting things on and
## taking them off, the Bastion set worn, and pad and keyboard rows. H1: the bag is the player screen's Inventory tab
## (InventoryPage); test_player_screen drives its mouse and its pick-up and place.
##   * empty: eight worn tiles (the seven armour slots and the weapon), the club in hand, an empty bag that says so;
##   * loot: what came since the bag was last looked at is in a cell with its count and marked new; the mark clears
##     once seen; a crate's loot (the real loot path) lands too;
##   * a hide piece in the bag: chosen, then chosen again, it is put on (its slot shows it, the bag no longer holds
##     it); the slot chosen and Take off puts it back in the bag; a weapon cell puts the weapon in hand;
##   * the Bastion set worn: all seven slots show it, armour and poise in the stats;
##   * the rows: the filter chips and sort, four rows of two slots and the bag's row, the bag's other rows; I closes it.

const CRATE := "res://scenes/world/crate.tscn"

var stack: ScreenStack


func before_each() -> void:
	await super()
	GameSession.expansion["equipment"] = Armour.empty()
	GameSession.expansion["bag"] = {"order": [], "got": []}
	InventoryScreen.reset_seen()
	stack = null


func after_each() -> void:
	if stack != null and is_instance_valid(stack):
		stack.close_all()
	stack = null
	GameSession.expansion["equipment"] = Armour.empty()
	GameSession.expansion["bag"] = {"order": [], "got": []}
	InventoryScreen.reset_seen()
	await super()


func _player() -> GiantPlayer:
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	await step_ticks(1)
	return p


func _open(p: GiantPlayer) -> InventoryPage:
	if stack == null:
		var layer := CanvasLayer.new()
		world.add_child(layer)
		stack = ScreenStack.new()
		layer.add_child(stack)
		await get_tree().process_frame
	var inv := PlayerScreen.open_page(stack, "inventory", {"player": p}) as InventoryPage
	await get_tree().process_frame
	return inv


## The things in the bag's cells, in order (the empty cells left out).
static func _things(inv: InventoryPage) -> Array:
	return inv.cell_ids().filter(func(id: Variant) -> bool: return str(id) != "")


func test_empty_then_loot_lands_in_the_bag() -> void:
	var p := await _player()
	var inv := await _open(p)
	assert_true(inv != null and stack.is_open("inventory"), "I's screen opens")
	var tiles := InventoryScreen.worn_tiles(p)
	assert_eq(tiles.size(), 8, "eight worn slots")
	var slots: Array = []
	for t: Dictionary in tiles:
		slots.append(str(t.slot))
	for s: String in ExpansionState.ARMOUR_SLOTS:
		assert_true(slots.has(s), "the %s slot" % s)
	assert_true(slots.has("weapon"), "and the weapon's")
	for t: Dictionary in tiles:
		if str(t.slot) == "weapon":
			assert_eq(str(t.id), "weapon.club", "the club in hand")
		else:
			assert_eq(str(t.id), "", "%s empty" % t.slot)
	assert_eq(_things(inv).size(), 0, "an empty bag")
	assert_true(inv.empty_text().contains("lands here"), "that says so")
	var ps := stack.top() as PlayerScreen
	assert_eq(int(StatsPanel.snapshot(p).armour), 0, "his numbers: no armour")
	assert_true(ps.stats != null and ps.stats.is_visible_in_tree(), "beside the bag")
	stack.close_all()   # seen: an empty bag
	WorldState.add_item("item.iron_ingot", 3, "loot")
	WorldState.add_item("item.stoneback_slab", 1, "loot")
	inv = await _open(p)
	var ids := _things(inv)
	assert_eq(ids.size(), 2, "two kinds of things (%s)" % [ids])
	assert_eq(str(ids[0]), "item.iron_ingot", "by kind, then by name")
	var fresh := InventoryScreen.fresh_ids()
	assert_true(fresh.has("item.iron_ingot") and fresh.has("item.stoneback_slab"), "both new")
	assert_eq(InventoryPage.slot_for({"id": "item.iron_ingot"}), "", "a material is not worn")
	var icon := (stack.top() as Node).find_child("Cell_item_iron_ingot", true, false)
	assert_true(icon != null, "the iron's cell")
	if icon != null:
		var ic := icon.find_child("Icon", false, false) as ItemIcon
		assert_true(ic != null and ic.count == 3 and ic.fresh and ic.kind == "ingot", "its icon: an ingot, x3, new")
	inv.cell_of("item.iron_ingot").grab_focus()
	assert_true(inv.detail_text().begins_with("Iron Ingot  x3"), "in focus: its name and count (%s)" % inv.detail_text())
	assert_true(inv.detail_text().contains("Common material  ·  new"), "its kind, new (%s)" % inv.detail_text())
	stack.close_all()
	assert_true(InventoryScreen.fresh_ids().is_empty(), "seen: no longer new")
	# a crate broken: its loot through the real path
	var crate := (load(CRATE) as PackedScene).instantiate() as BreakableProp
	crate.world_id = "c3.crate"
	crate.loot_table = "loot.crate_armory"
	crate.position = Vector3(0, 0, -3)
	world.add_child(crate)
	await step_ticks(2)
	var before := InventoryScreen.bag_entries(p).size()
	var inv_before := WorldState.inventory.duplicate()
	queue_hit("player", crate.entity.entity_id, Vector3(0, 1, -1), 5000.0)
	await step_ticks(4)
	var gained := false
	for id: String in WorldState.inventory:
		if int(WorldState.inventory[id]) > int(inv_before.get(id, 0)):
			gained = true
			assert_true(InventoryScreen.fresh_ids().has(id), "the crate's %s is new in the bag" % id)
	assert_true(gained, "the crate's loot came")
	assert_true(InventoryScreen.bag_entries(p).size() >= before, "and is in the bag")


func test_put_on_and_take_off_from_the_bag_and_the_slots() -> void:
	var p := await _player()
	var eq: Dictionary = GameSession.expansion.equipment
	assert_true(Armour.grant(eq, "armour.hide_kilt"), "a hide kilt owned")
	assert_true(bool(p.equipment.grant_weapon("weapon.sword").ok), "and a sword")
	var inv := await _open(p)
	assert_eq(_things(inv), ["weapon.sword", "armour.hide_kilt"], "weapons, then armour")
	assert_eq(inv.first_focus(), inv.cell_of("weapon.sword"), "the first cell has the focus")
	inv.cell_of("armour.hide_kilt").grab_focus()
	assert_true(inv.detail_text().contains("Armour 0 ->"), "its numbers before -> after (%s)" % inv.detail_text())
	var out := inv.quick("armour.hide_kilt")
	var waist := ""
	for t: Dictionary in InventoryScreen.worn_tiles(p):
		if str(t.slot) == str(Armour.piece("armour.hide_kilt").slot):
			waist = str(t.id)
	assert_eq(waist, "armour.hide_kilt", "put on at once")
	assert_false(inv.cell_ids().has("armour.hide_kilt"), "no longer in the bag")
	assert_true(str(out.message).begins_with("Put on") and inv.status_text().begins_with("Put on"), "said so")
	inv.slot_tiles["waist"].grab_focus()
	assert_true(inv.detail_text().contains("Hide"), "the slot in focus: what it wears")
	out = inv.take_off("waist")
	assert_true(bool(out.ok), "Take off")
	assert_true(inv.cell_ids().has("armour.hide_kilt"), "back in the bag")
	inv.put_on("weapon.sword")
	assert_eq(p.equipment.weapon_id(), "weapon.sword", "the sword in hand")
	assert_true(inv.cell_ids().has("weapon.club"), "the club in the bag")
	inv.drop_on_slot("weapon", {"h1": "bag", "from": "bag", "id": "weapon.club"})
	assert_eq(p.equipment.weapon_id(), "weapon.club", "the weapon slot takes the club back")


static func _f_key() -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_F
	ev.pressed = true
	return ev


## F / pad X acts on what the detail shows (its "[F] Put on" / "[F] Take off" button), not on the focused cell: a
## cell clicked (focused) and another hovered, F puts on the hovered one.
func test_f_acts_on_the_thing_the_detail_shows() -> void:
	var p := await _player()
	var eq: Dictionary = GameSession.expansion.equipment
	assert_true(Armour.grant(eq, "armour.hide_kilt"), "a hide kilt owned")
	assert_true(bool(p.equipment.grant_weapon("weapon.sword").ok), "and a sword")
	var inv := await _open(p)
	inv.cell_of("weapon.sword").grab_focus()
	inv.cell_of("armour.hide_kilt").mouse_entered.emit()
	assert_true(inv.detail_text().contains("Hide"), "the hovered kilt in the detail (%s)" % inv.detail_text())
	assert_true(inv.handle_key(_f_key()), "F taken")
	assert_eq(str(eq.slots.get("waist", "")), "armour.hide_kilt", "the kilt the detail showed is put on")
	assert_eq(p.equipment.weapon_id(), "weapon.club", "not the focused sword")
	# a worn slot hovered: F takes its piece off, whatever has the focus
	inv.cell_of("weapon.sword").grab_focus()
	inv.slot_tiles["waist"].mouse_entered.emit()
	assert_true(inv.handle_key(_f_key()), "F taken on the slot")
	assert_eq(str(eq.slots.get("waist", "")), "", "the hovered slot's kilt is taken off")
	assert_eq(p.equipment.weapon_id(), "weapon.club", "the sword still in the bag")


## The detail's title and kind line go back to their own colours after a thing's rarity colour.
func test_the_detail_colours_reset() -> void:
	var p := await _player()
	assert_true(bool(p.equipment.grant_weapon("weapon.sword").ok), "a sword")
	var inv := await _open(p)
	var title := inv._detail_title
	var kind := inv._detail_kind
	inv._show_detail("weapon.sword")
	var rarity: Color = IconBook.RARITY_COLORS[clampi(int(IconBook.spec("weapon.sword").rarity), 0, 4)]
	assert_eq(kind.get_theme_color("font_color"), rarity, "the sword's kind line in its rarity colour")
	inv._show_detail("slot:waist")
	assert_eq(title.get_theme_color("font_color"), InventoryPage.GOLD, "a slot's title gold")
	assert_eq(kind.get_theme_color("font_color"), UiKit.MUTED, "a slot's kind line muted, not the sword's colour")
	inv._show_detail("weapon.sword")
	inv._show_detail("")
	assert_eq(inv.detail_text().get_slice("\n", 0), "Your bag", "the empty detail")
	assert_eq(title.get_theme_color("font_color"), InventoryPage.GOLD, "\"Your bag\" gold, not the sword's colour")


func test_the_bastion_set_worn_and_the_rows() -> void:
	var p := await _player()
	var eq: Dictionary = GameSession.expansion.equipment
	for id: Variant in Armour.set_pieces("armour_set.bastion"):
		Armour.grant(eq, str(id))
		Armour.equip(eq, str(id))
	Armour.refresh_player(p)
	var inv := await _open(p)
	for t: Dictionary in InventoryScreen.worn_tiles(p):
		if str(t.slot) != "weapon":
			assert_true(str(t.id).begins_with("armour.bastion_"), "%s wears the Bastion's (%s)" % [t.slot, t.id])
	assert_eq(_things(inv).size(), 0, "nothing of it left in the bag")
	assert_true(int(StatsPanel.snapshot(p).armour) > 0, "armour in the stats")
	var rows := inv.focus_rows()
	assert_eq((rows[0] as Array).size(), InventoryPage.FILTERS.size() + 1, "the chips and the sort first")
	for k in 3:   # U1: head | waist, shoulders | legs, chest | trinket; then the arms; then the weapon, under the giant
		assert_true((rows[k + 1] as Array).size() >= 2 + BagOrder.COLS, "row %d: two slots and the bag's row" % (k + 1))
	assert_eq(rows[4][0], inv.slot_tiles.arms, "row 4: the arms and the bag's row")
	assert_eq(rows[5][0], inv.slot_tiles.weapon, "row 5: the weapon, in its row along the bottom")
	var key := InputEventAction.new()
	key.action = "inventory"
	key.pressed = true
	(stack.top() as PlayerScreen)._unhandled_input(key)
	await get_tree().process_frame
	assert_false(stack.is_open("inventory"), "I again closes it")
