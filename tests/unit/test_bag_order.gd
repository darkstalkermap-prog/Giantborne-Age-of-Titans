extends TestSuite
## H1 (decision H1-4): the bag's arrangement - BagOrder's rules and the save. A thing not placed goes into the first
## empty cell in the bag's kind order; one no longer held frees its cell; a move swaps; the sorts lay it out afresh;
## there is always a free row. The save: an old save (0.18.0-m18, no "bag") loads with the bag in kind order; a save this
## build writes (tests/fixtures/saves/v3_h1_bag_arranged.json: the arrangement with gaps and a later build's thing)
## loads it back, the unknown thing's cell freed; the field is additive (a document without it validates, one with a
## broken one is refused with its reason).

const FIXTURE_DIR := "res://tests/fixtures/saves/"


func before_each() -> void:
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()


func after_each() -> void:
	SaveSlots.delete_slot(true)
	GameSession.persist = false
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()


static func _e(id: String, kind := "material", name := "") -> Dictionary:
	return {"id": id, "name": name if name != "" else id, "count": 1, "kind": kind, "description": ""}


func test_arranging_moving_and_sorting() -> void:
	var entries := [_e("weapon.sword", "weapon", "Kingsguard Sword"), _e("item.hide", "material", "Wolf Hide"),
		_e("item.iron_ingot", "material", "Iron Ingot")]
	var bag := BagOrder.normalized(null)
	var cells := BagOrder.arrange(entries, bag)
	assert_eq(bag.order, ["weapon.sword", "item.hide", "item.iron_ingot"], "nothing placed yet: the kind order")
	assert_eq(cells.size(), BagOrder.COLS * 5, "at least five rows")
	assert_eq(str(cells[0].id), "weapon.sword", "the first cell")
	assert_true((cells[3] as Dictionary).is_empty(), "then empty cells")
	assert_true(BagOrder.move(bag, 0, 10), "a move to an empty cell")
	assert_eq(bag.order[10], "weapon.sword", "there")
	assert_eq(bag.order[0], "", "its cell freed")
	assert_true(BagOrder.move(bag, 1, 2), "onto another thing")
	assert_eq(bag.order.slice(1, 3), ["item.iron_ingot", "item.hide"], "they swap")
	assert_false(BagOrder.move(bag, 0, 4), "an empty cell does not move")
	# a new thing takes the first free cell; one gone frees its cell
	entries.append(_e("item.ogre_tusk", "trophy"))
	entries.remove_at(1)   # the hide is gone
	cells = BagOrder.arrange(entries, bag)
	assert_eq(bag.order[0], "item.ogre_tusk", "the new thing in the first free cell")
	assert_eq(bag.order[2], "", "the hide's cell freed")
	assert_eq(bag.got, ["weapon.sword", "item.iron_ingot", "item.ogre_tusk"], "the order things came in, the gone left out")
	assert_eq(cells.size(), BagOrder.COLS * 5, "the cells")
	BagOrder.move(bag, 0, 39)
	cells = BagOrder.arrange(entries, bag)
	assert_eq(cells.size(), BagOrder.COLS * 6, "a thing in the last row: a free row more")
	BagOrder.sort(entries, bag, "newest")
	assert_eq(bag.order, ["item.ogre_tusk", "item.iron_ingot", "weapon.sword"], "newest first")
	BagOrder.sort(entries, bag, "name")
	assert_eq(bag.order, ["item.iron_ingot", "item.ogre_tusk", "weapon.sword"], "by name (Iron Ingot, item.ogre_tusk, Kingsguard Sword)")
	BagOrder.sort(entries, bag, "kind")
	assert_eq(bag.order, ["weapon.sword", "item.iron_ingot", "item.ogre_tusk"], "by kind: the bag's own order")


func test_an_old_save_loads_and_a_new_one_keeps_the_arrangement() -> void:
	var old: Dictionary = JsonIO.read_file(FIXTURE_DIR + "v3_m18_f1_worldbreaker_awake.json").data
	assert_false(old.has("bag"), "a 0.18 save has no bag field")
	assert_true(ExpansionState.validate(old).is_empty(), "it validates")
	var st := ExpansionState.from_doc(old)
	assert_eq(st.bag, {"order": [], "got": []}, "an empty arrangement")
	var raw: Dictionary = JsonIO.read_file(FIXTURE_DIR + "v3_h1_bag_arranged.json").data
	_put("v3_h1_bag_arranged")
	var r := SaveSlots.read()
	assert_true(r.ok, "a save with the arrangement loads: %s" % str(r.get("message", "")))
	var loaded := ExpansionState.from_doc(r.data)
	assert_eq(loaded.bag.order, raw.bag.order, "the arrangement read back")
	# drawn: the later build's thing frees its cell, the rest stay where they were
	WorldState.clear()
	for id: String in ["item.titan_iron", "item.ogre_tusk", "item.iron_ingot"]:
		WorldState.add_item(id, 1, "test")
	var entries := InventoryScreen.bag_entries(null)
	var cells := BagOrder.arrange(entries, loaded.bag)
	assert_true((cells[0] as Dictionary).is_empty(), "the first cell empty, as left")
	assert_eq(str(cells[1].id), "item.titan_iron", "the titan iron second")
	assert_eq(str(cells[3].id), "item.ogre_tusk", "the tusk fourth")
	assert_true((cells[4] as Dictionary).is_empty(), "the unknown thing's cell freed")
	assert_eq(str(cells[5].id), "item.iron_ingot", "the ingot sixth")
	var bad := old.duplicate(true)
	bad["bag"] = ["not", "an", "object"]
	assert_eq(ExpansionState.validate(bad), PackedStringArray(["bag: must be an object"]), "a broken field is named")
	var doc := ExpansionState.write_into({}, loaded)
	assert_true(doc.has("bag") and ExpansionState.validate(doc).is_empty(), "written back into the next checkpoint")


func _put(fixture_name: String) -> void:
	var text := FileAccess.get_file_as_string(FIXTURE_DIR + fixture_name + ".json")
	DirAccess.make_dir_recursive_absolute(SaveSlots.path().get_base_dir())
	var f := FileAccess.open(SaveSlots.path(), FileAccess.WRITE)
	f.store_string(text)
	f.close()
