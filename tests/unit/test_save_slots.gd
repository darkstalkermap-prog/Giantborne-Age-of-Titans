extends TestSuite
## SaveSlots (plan §2.9, §15 "corrupt save -> backup with a message"): the round trip keeps types
## (ints are ints, ancestry and level_exempt kept), a corrupt or invalid main file falls back to
## the backup with a clear message, a newer-version file is refused and kept aside without ever
## becoming the backup, unknown ids are dropped with a message, and validate() names problems.
## Every test works in user://test_saves/ (GameSession.reset_for_tests points SaveSlots there).

const TEST_PATH := "user://test_saves/valley_1.json"


func before_each() -> void:
	SaveSlots.path_override = TEST_PATH
	SaveSlots.delete_slot(true)


func after_each() -> void:
	SaveSlots.delete_slot(true)
	SaveSlots.path_override = TEST_PATH


## A complete save document as GameSession writes it.
func _doc(health := 695.0, respawn := "valley.shrine.grove") -> Dictionary:
	var c := CharacterState.new_game(GameData.get_record("progression.default"), GameData.get_record("player.giant"))
	c.level = 3
	c.xp = 268
	c.unspent_attribute_points = 3
	c.talent_points = 2
	c.growth_stage = 2
	c.attributes.endurance = 13
	c.level_exempt = ["ability.stone_skin"]
	c.loadout.slots[2] = "ability.stone_skin"
	(c.known_abilities as Array).append("ability.stone_skin")
	c.resources = {"health": health, "stamina": 110.0, "essence": 102.0, "fury": 0.0}
	return {"schema_version": SaveSlots.SCHEMA_VERSION, "build_version": "0.2.0-m3", "saved_at_unix": 1793836800,
		"slot": SaveSlots.SLOT, "level": "level.valley",
		"checkpoint": {"respawn": respawn, "reason": "quest_stage"},
		"character": c,
		"world": {"schema_version": 2,
			"deltas": {"valley.hollow.fence_pen": {"destroyed": true, "damage_stage": 1, "health": 0.0, "loot_awarded": true},
				"valley.ruins.practice_gate": {"destroyed": false, "damage_stage": 1, "health": 96.0},
				"valley.forest.wolf_a1": {"killed": true}},
			"inventory": {"item.wood_scrap": 1},
			"flags": {"quest.main.stage": "hurl", "reward.tutorial.awaken": true}},
		"stats": {"deaths": 1, "checkpoint_loads": 1, "play_time_s": 512.4}}


func _write_text(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_paths() -> void:
	assert_eq(SaveSlots.path(), TEST_PATH, "the override wins")
	SaveSlots.path_override = ""
	assert_eq(SaveSlots.path(), "user://saves/valley_1.json", "the one slot (decision 14)")
	assert_eq(SaveSlots.rejected_path(2), "user://saves/valley_1.schema2.rejected.json", "where a newer save is kept")
	SaveSlots.path_override = TEST_PATH
	assert_false(SaveSlots.exists(), "no slot yet")
	var r := SaveSlots.read()
	assert_false(r.ok, "nothing to read")
	assert_eq(r.source, "none", "no source")


func test_round_trip_keeps_types_ancestry_and_level_exempt() -> void:
	var doc := _doc()
	var w := SaveSlots.write(doc)
	assert_true(w.ok, "written: %s" % w.message)
	assert_true(SaveSlots.exists(), "the slot exists")
	assert_false(FileAccess.file_exists(TEST_PATH + ".tmp"), "no temp file left")
	var r := SaveSlots.read()
	assert_true(r.ok, "read back: %s" % r.message)
	assert_eq(r.source, "main", "from the main file")
	assert_eq(r.message, "", "no message for a clean file")
	var c: Dictionary = r.data.character
	assert_eq(c, CharacterState.normalize(doc.character), "the character dictionary is equal after the round trip")
	for key: String in ["level", "xp", "unspent_attribute_points", "talent_points", "growth_stage"]:
		assert_eq(typeof(c[key]), TYPE_INT, "%s is an int" % key)
	assert_eq(c.level, 3, "level")
	assert_eq(c.xp, 268, "xp")
	assert_eq(typeof(c.attributes.endurance), TYPE_INT, "attributes are ints")
	assert_eq(c.ancestry, "ancestry.neutral", "ancestry kept")
	assert_eq(c.level_exempt, ["ability.stone_skin"], "level_exempt kept")
	assert_eq(c.loadout.slots[2], "ability.stone_skin", "loadout kept")
	assert_near(float(c.resources.health), 695.0, 1e-6, "resources kept")
	assert_eq(r.data.checkpoint, {"respawn": "valley.shrine.grove", "reason": "quest_stage"}, "checkpoint kept")
	assert_eq(r.data.level, "level.valley", "level kept")
	assert_true(WorldState.from_save_dict(r.data.world), "the world part loads into WorldState")
	assert_eq(typeof(WorldState.get_delta("valley.ruins.practice_gate").damage_stage), TYPE_INT, "damage stages are ints")
	assert_near(float(WorldState.get_delta("valley.ruins.practice_gate").health), 96.0, 1e-6, "a cracked gate keeps its health")
	assert_eq(WorldState.count_of("item.wood_scrap"), 1, "inventory")
	assert_eq(WorldState.get_flag("quest.main.stage"), "hurl", "flags")
	WorldState.clear()


func test_corrupt_main_recovers_from_the_backup() -> void:
	assert_true(SaveSlots.write(_doc(400.0)).ok, "first save")
	assert_true(SaveSlots.write(_doc(300.0)).ok, "second save (the first becomes the backup)")
	_write_text(TEST_PATH, "{ this is not json")
	var r := SaveSlots.read()
	assert_true(r.ok, "recovered")
	assert_eq(r.source, "backup", "from the backup")
	assert_near(float(r.data.character.resources.health), 400.0, 1e-6, "the previous valid copy")
	assert_true(str(r.message).contains("corrupt") and str(r.message).contains("Recovered"),
		"a clear message: %s" % r.message)


func test_invalid_content_also_falls_back_to_the_backup() -> void:
	assert_true(SaveSlots.write(_doc(400.0)).ok, "first save")
	assert_true(SaveSlots.write(_doc(300.0)).ok, "second save")
	_write_text(TEST_PATH, JSON.stringify({"schema_version": 1, "level": "level.valley",
		"checkpoint": {"respawn": ""}, "character": "not an object", "world": {"schema_version": 2}}))
	var r := SaveSlots.read()
	assert_true(r.ok, "recovered")
	assert_eq(r.source, "backup", "from the backup")
	assert_near(float(r.data.character.resources.health), 400.0, 1e-6, "the previous valid copy")
	assert_true(str(r.message).contains("invalid") and str(r.message).contains("Recovered"),
		"a clear message: %s" % r.message)
	DirAccess.remove_absolute(TEST_PATH + ".bak")
	var none := SaveSlots.read()
	assert_false(none.ok, "without a backup an invalid file does not load")
	assert_true(str(none.message).contains("invalid"), "and says why: %s" % none.message)


func test_future_version_is_rejected_kept_and_never_becomes_the_backup() -> void:
	assert_true(SaveSlots.write(_doc(400.0)).ok, "first save")
	assert_true(SaveSlots.write(_doc(300.0)).ok, "second save: backup = first")
	# P20: the build's own version is 2 (save schema 2), so "a newer build" writes SCHEMA_VERSION + 1.
	var future := SaveSlots.SCHEMA_VERSION + 1
	var newer := JSON.stringify({"schema_version": future, "note": "written by a newer build"})
	_write_text(TEST_PATH, newer)
	var r := SaveSlots.read()
	assert_eq(int(r.future_version), future, "the newer version is reported")
	var kept := SaveSlots.rejected_path(future)
	assert_eq(kept, "user://test_saves/valley_1.schema%d.rejected.json" % future, "kept beside the slot")
	assert_true(FileAccess.file_exists(kept), "the newer file is kept")
	assert_eq(FileAccess.get_file_as_string(kept), newer, "unchanged")
	assert_true(str(r.message).contains("newer") and str(r.message).contains("valley_1.schema%d.rejected.json" % future),
		"the message says so: %s" % r.message)
	assert_true(r.ok and r.source == "backup", "the older backup still loads")
	assert_near(float(r.data.character.resources.health), 400.0, 1e-6, "it is the first save")
	assert_true(SaveSlots.write(_doc(200.0)).ok, "a new checkpoint is written over the newer file")
	var bak := SaveIO.read_json(TEST_PATH + ".bak", SaveSlots.SCHEMA_VERSION)
	assert_true(bak.ok, "the backup is still loadable")
	assert_near(float(bak.data.character.resources.health), 400.0, 1e-6, "the backup was not overwritten by the newer file")
	assert_true(FileAccess.file_exists(kept), "the rejected copy is still there")
	assert_near(float(SaveSlots.read().data.character.resources.health), 200.0, 1e-6, "the new save reads")


## Review fix: write() keeps a newer build's main file from the backup check's own read (no read() first), and leaves
## the caller's document as it was.
func test_a_write_over_a_newer_main_keeps_it() -> void:
	assert_true(SaveSlots.write(_doc(400.0)).ok, "first save")
	assert_true(SaveSlots.write(_doc(350.0)).ok, "second save: backup = first")
	var future := SaveSlots.SCHEMA_VERSION + 2
	var newer := JSON.stringify({"schema_version": future, "note": "written by a newer build"})
	_write_text(TEST_PATH, newer)
	var doc := _doc(300.0)
	doc["schema_version"] = 1
	var before := doc.duplicate(true)
	assert_true(SaveSlots.write(doc).ok, "a checkpoint over the newer file")
	assert_eq(doc, before, "the caller's document is unchanged")
	assert_eq(FileAccess.get_file_as_string(SaveSlots.rejected_path(future)), newer, "the newer file is kept first")
	var bak := SaveIO.read_json(TEST_PATH + ".bak", SaveSlots.SCHEMA_VERSION)
	assert_near(float(bak.data.character.resources.health), 400.0, 1e-6, "and never becomes the backup")
	var r := SaveSlots.read()
	assert_eq(int(r.data.schema_version), SaveSlots.SCHEMA_VERSION, "written at this build's schema")
	assert_near(float(r.data.character.resources.health), 300.0, 1e-6, "the new save reads")
	assert_true(SaveSlots.loads(r.data), "and loads")
	var old: Dictionary = (r.data as Dictionary).duplicate(true)
	old["level"] = ""
	assert_false(SaveSlots.loads(old), "a current document is still validated")


func test_future_version_without_a_backup_does_not_load() -> void:
	_write_text(TEST_PATH, JSON.stringify({"schema_version": 5}))
	var r := SaveSlots.read()
	assert_false(r.ok, "not loaded")
	assert_eq(int(r.future_version), 5, "version 5 reported")
	assert_true(FileAccess.file_exists(SaveSlots.rejected_path(5)), "kept as schema5.rejected")
	assert_true(str(r.message).contains("newer version"), "clear message: %s" % r.message)


func test_unknown_ids_are_dropped_with_a_message() -> void:
	var doc := _doc()
	doc.character.loadout.slots[5] = "ability.not_real"
	(doc.character.known_abilities as Array).append("ability.not_real")
	doc.world.inventory["item.vanished"] = 2
	assert_true(SaveSlots.write(doc).ok, "written")
	var r := SaveSlots.read()
	assert_true(r.ok, "still loads")
	assert_eq(r.data.character.loadout.slots[5], "", "the unknown ability left its slot")
	assert_false((r.data.character.known_abilities as Array).has("ability.not_real"), "and the known list")
	assert_false((r.data.world.inventory as Dictionary).has("item.vanished"), "an unknown item is dropped")
	assert_eq(int(r.data.world.inventory["item.wood_scrap"]), 1, "known items stay")
	assert_true((r.dropped as PackedStringArray).has("ability.not_real") and (r.dropped as PackedStringArray).has("item.vanished"),
		"both are listed")
	assert_true(str(r.message).contains("ability.not_real"), "the message names them: %s" % r.message)


func test_validate_names_the_problems() -> void:
	assert_eq(SaveSlots.validate(_doc()), PackedStringArray(), "a full document is valid")
	var text := "\n".join(SaveSlots.validate({}))
	for want in ["schema_version", "level", "checkpoint.respawn", "character", "world"]:
		assert_true(text.contains(want), "an empty document misses %s" % want)
	var doc := _doc()
	doc.world.schema_version = 9
	doc.world.flags = []
	doc.checkpoint.respawn = 4
	doc.stats = "lots"
	var bad := "\n".join(SaveSlots.validate(doc))
	for want in ["world.schema_version", "world.flags", "checkpoint.respawn", "stats"]:
		assert_true(bad.contains(want), "reports %s (%s)" % [want, bad])
	doc = _doc()
	doc.schema_version = SaveSlots.SCHEMA_VERSION + 1   # P20: 2 is this build's own version now
	assert_true("\n".join(SaveSlots.validate(doc)).contains("schema_version"), "a newer document is not valid here")


func test_write_creates_the_folder_and_delete_removes_the_slot() -> void:
	SaveSlots.path_override = "user://test_saves/nested/deeper/valley_1.json"
	assert_true(SaveSlots.write(_doc()).ok, "the folders are created")
	assert_true(SaveSlots.write(_doc()).ok, "a second write makes a backup")
	assert_true(FileAccess.file_exists(SaveSlots.path() + ".bak"), "backup present")
	SaveSlots.delete_slot()
	assert_false(SaveSlots.exists(), "slot and backup removed")
	DirAccess.remove_absolute("user://test_saves/nested/deeper")
	DirAccess.remove_absolute("user://test_saves/nested")
	SaveSlots.path_override = TEST_PATH


func test_a_failed_write_reports_it() -> void:
	_write_text("user://test_saves/blocked", "a file where the folder should be")
	SaveSlots.path_override = "user://test_saves/blocked/valley_1.json"
	var w := SaveSlots.write(_doc())
	assert_false(w.ok, "the write fails")
	assert_true(str(w.message) != "", "with a message: %s" % w.message)
	DirAccess.remove_absolute("user://test_saves/blocked")
	SaveSlots.path_override = TEST_PATH


# --------------------------------------------------------------------------- M10: the giant's look (P42)

const FIXTURES := "res://tests/fixtures/saves/"
## deep_eq: numbers by value (a JSON round trip turns 1 into 1.0 and back).
const Look := preload("res://tests/unit/test_appearance_record.gd")


func _fixture(fixture_name: String) -> Dictionary:
	var r := JsonIO.read_file(FIXTURES + fixture_name + ".json")
	assert_true(r.ok, "fixture %s reads" % fixture_name)
	return r.data if r.ok else {}


func _look() -> Dictionary:
	var r := Appearance.preset_record("iron_veteran")
	r.preset = ""
	r.hair.grey = 0.55
	return r


func test_a_look_round_trips_exactly_through_write_and_read() -> void:
	var doc := _doc()
	doc.character["appearance"] = _look()
	assert_true(SaveSlots.write(doc).ok, "written")
	var r := SaveSlots.read()
	assert_true(r.ok and str(r.source) == "main", "read back")
	assert_eq(str(r.message), "", "a clean look adds nothing to the message")
	var back: Dictionary = r.data.character.get("appearance", {})
	assert_true(Look.deep_eq(back, _look()), "the record comes back exactly: %s" % back)
	assert_eq(typeof(back.v), TYPE_INT, "its version is an int again")
	assert_false((_doc().character as Dictionary).has("appearance"), "a character from new_game has no look")
	assert_true(SaveSlots.write(_doc()).ok, "a save without a look")
	assert_false((SaveSlots.read().data.character as Dictionary).has("appearance"), "reads back without the key")


func test_a_look_with_unknown_ids_loads_with_the_message() -> void:
	var doc := _fixture("v2_appearance_unknown_ids")
	assert_true(SaveSlots.write(doc).ok, "the fixture is written as the slot")
	var r := SaveSlots.read()
	assert_true(r.ok and str(r.source) == "main", "it loads from the main file")
	var look: Dictionary = r.data.character.appearance
	assert_eq(str(look.skin), "skin.ruddy", "an unknown skin: the default")
	assert_eq(str(look.hair.style), "hair.long_back", "an unknown hair style: the default")
	assert_eq(look.scars, ["scar.brow"], "the unknown scar dropped, the known one kept")
	assert_eq(str(look.hair.color), "haircolor.copper", "the known choices are kept")
	for id: String in ["skin.violet", "hair.mohawk", "scar.dragon", "dye.gold_leaf"]:
		assert_true((r.dropped as PackedStringArray).has(id), "%s is listed as dropped" % id)
		assert_true(str(r.message).contains(id), "and named in the message: %s" % r.message)


func test_a_broken_look_loads_with_the_default_and_the_note() -> void:
	var main := _fixture("v2_appearance_broken")
	var backup := _fixture("v2_appearance")
	assert_true(SaveSlots.write(backup).ok, "a good save first (it becomes the backup)")
	assert_true(SaveSlots.write(main).ok, "then the save with the broken look")
	var r := SaveSlots.read()
	assert_true(r.ok, "it loads")
	assert_eq(str(r.source), "main", "a broken look alone never sends the read to the backup")
	assert_true(Look.deep_eq(r.data.character.appearance, Appearance.default_record()), "the look is the default")
	assert_true(str(r.message).contains(Appearance.NOTE_BROKEN), "the note is in the message: %s" % r.message)
	assert_false(str(r.message).contains(SaveSlots.RECOVERED_TEXT), "no recovery is reported")
	assert_eq(r.notes, PackedStringArray([Appearance.NOTE_BROKEN]), "read() returns the notes")
	assert_true(SaveSlots.validate(main).is_empty(), "validate() never fails a save over its look")


func test_a_later_builds_look_loads_and_is_kept_as_it_is() -> void:
	var doc := _fixture("v2_appearance_v3_future")
	var raw: Dictionary = doc.character.appearance
	assert_true(SaveSlots.write(doc).ok, "written")
	var r := SaveSlots.read()
	assert_true(r.ok and str(r.source) == "main", "it loads")
	assert_true(Look.deep_eq(r.data.character.appearance, raw), "the later build's record is kept untouched")
	assert_true(str(r.message).contains(Appearance.NOTE_FUTURE), "with its note: %s" % r.message)
	var look := Appearance.to_look(r.data.character.appearance, str(r.data.character.ancestry))
	assert_eq(str(look.hair_mesh), str(GiantLook.DEFAULT_LOOK.hair_mesh), "the default look is shown")


func test_a_damaged_main_file_with_a_look_recovers_it_from_the_backup() -> void:
	var doc := _doc(400.0)
	doc.character["appearance"] = _look()
	assert_true(SaveSlots.write(doc).ok, "first save")
	var second := _doc(300.0)
	second.character["appearance"] = Appearance.default_record()
	assert_true(SaveSlots.write(second).ok, "second save (the first becomes the backup)")
	_write_text(TEST_PATH, "{ this is not json")
	var r := SaveSlots.read()
	assert_true(r.ok and str(r.source) == "backup", "recovered from the backup")
	assert_true(Look.deep_eq(r.data.character.appearance, _look()), "with the backup's look")


# --------------------------------------------------------------------------- M11: the look record v2 (P53)

## Plan M11 §2.5: a look from before clothing by slot is migrated in memory with the one message, and the flag
## appearance.slots_seen goes into the document; a load that finds the flag says nothing more. The file on disk is
## not rewritten by a read.
func test_a_version_1_look_is_migrated_with_the_note_once() -> void:
	var doc := _fixture("v2_appearance")
	assert_true(SaveSlots.write(doc).ok, "an M10 save with a look")
	var on_disk := FileAccess.get_file_as_string(TEST_PATH)
	var r := SaveSlots.read()
	assert_true(r.ok and str(r.source) == "main", "it loads")
	assert_eq(int(r.data.character.appearance.v), Appearance.RECORD_VERSION, "the look is version 2 in memory")
	assert_true(str(r.message).contains(Appearance.NOTE_MIGRATED), "the message says so: %s" % r.message)
	assert_true((r.notes as PackedStringArray).has(Appearance.NOTE_MIGRATED), "it is one of the notes")
	assert_true(QuestConditions.truthy((r.data.world.flags as Dictionary).get(SaveSlots.SLOTS_SEEN_FLAG)),
		"the flag %s is set in the document" % SaveSlots.SLOTS_SEEN_FLAG)
	assert_eq(FileAccess.get_file_as_string(TEST_PATH), on_disk, "reading wrote nothing")
	assert_true(SaveSlots.write(r.data).ok, "the next checkpoint writes the document")
	var again := SaveSlots.read()
	assert_eq(int(JsonIO.read_file(TEST_PATH).data.character.appearance.v), Appearance.RECORD_VERSION,
		"the checkpoint wrote version 2")
	assert_false(str(again.message).contains(Appearance.NOTE_MIGRATED), "and the next load says nothing")
	var seen := _fixture("v2_appearance")
	seen.world.flags[SaveSlots.SLOTS_SEEN_FLAG] = true
	assert_true(SaveSlots.write(seen).ok, "a version-1 look whose save has seen the message")
	assert_false(str(SaveSlots.read().message).contains(Appearance.NOTE_MIGRATED), "is migrated without a second message")


func test_the_version_2_fixtures_load() -> void:
	var good := _fixture("v2_appearance_v2")
	assert_true(SaveSlots.write(good).ok, "a 0.12 save")
	var r := SaveSlots.read()
	# (B4: a save past the Valley is given the Ogre King's parts once, and says so: decision B4-1)
	var owed := " ".join(ExpansionState.give_owed(good.duplicate(true), ExpansionState.owed_parts(good)))
	assert_true(r.ok and str(r.message).replace(owed, "").strip_edges() == "", "loads cleanly: '%s'" % r.message)
	assert_true(Look.deep_eq(r.data.character.appearance, good.character.appearance), "its look kept exactly")
	assert_false((r.data.world.flags as Dictionary).has(SaveSlots.SLOTS_SEEN_FLAG), "no migration, no flag")
	assert_true(SaveSlots.write(_fixture("v2_appearance_v2_unknown_slot")).ok, "unknown and misplaced clothing")
	var u := SaveSlots.read()
	assert_true(u.ok and str(u.source) == "main", "loads from the main file")
	assert_true(str(u.message).contains("garment.dragon_scale") and str(u.message).contains("garment.boots"),   # P54
		"the message names them: %s" % u.message)
	assert_true(SaveSlots.write(_fixture("v2_appearance_v2_broken")).ok, "a broken slots block")
	var b := SaveSlots.read()
	assert_true(b.ok and str(b.source) == "main", "never sends the read to the backup")
	assert_eq(b.notes, PackedStringArray([Appearance.NOTE_SLOTS]), "the clothing's note alone")
	assert_eq(str(b.data.character.appearance.skin), "skin.weathered", "the rest of the look kept")
