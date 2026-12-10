extends IntegrationSuite
## P27 (plan M6-M9 §2.14, §3.10 design 4): the journal on fixture quests and the stub level of
## tests/support/world_ux_fixtures.gd. JournalScreen.sections() lists the active quests with their
## step, objective and region, the waiting ones with their waiting_text, the completed ones, the
## oaths settled, the sealed places seen with the stage they need (gone once the seal opens) and the
## regions' journal notes; "Track" tracks a quest (Quests.track); and the screen with a pad: the Track
## buttons top to bottom, A tracks, B closes - and J closes it from a keyboard. M8 gate (F22): the
## shipped world's Regions section describes all five regions (each record's journal_note; m7_note is
## only the M7 rule's "still waiting for its package" now).

const Fx := preload("res://tests/support/quest_fixtures.gd")
const Wux := preload("res://tests/support/world_ux_fixtures.gd")

var stack: ScreenStack


func before_each() -> void:
	await super()
	InputBindings.reset_device()
	var layer := CanvasLayer.new()
	layer.layer = 10
	world.add_child(layer)
	stack = ScreenStack.new()
	stack.name = "ScreenStack"
	layer.add_child(stack)


func after_each() -> void:
	if is_instance_valid(stack):
		stack.close_all()
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	GameSession.mode = GameSession.Mode.SANDBOX
	await super()


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = pressed
		e.device = 0
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame


func _marker(id: String, pos: Vector3) -> void:
	var m := LevelMarker.new()
	m.marker_id = id
	m.position = pos
	world.add_child(m)


## The stub level as the campaign level, and four quests: the main one (two steps, on the second,
## its marker in the north), a side quest in the south, one waiting for stage 5 and one completed.
func _quests() -> void:
	Wux.install()
	GameSession.mode = GameSession.Mode.VALLEY
	GameSession.level_id = Wux.LEVEL
	_marker("test.m.town", Vector3(0, 0, -100))
	_marker("test.m.vista", Vector3(100, 0, 100))
	Fx.install([
		Fx.quest("quest.test_main", [Fx.stage("first", Fx.flag_cond("test.flag.first")),
			Fx.stage("north", Fx.flag_cond("test.flag.never"), 0, {"objective": "Climb to the town", "marker": "test.m.town"})],
			{"display_name": "The Main Thread"}),
		Fx.quest("quest.test_side_a", [Fx.stage("go", Fx.flag_cond("test.flag.never"), 0,
			{"objective": "Look out from the vista", "marker": "test.m.vista"})], {"display_name": "Side A"}),
		Fx.quest("quest.test_side_b", [Fx.stage("wait", Fx.flag_cond("test.flag.never"), 0,
			{"objective": "Open the sealed place", "waiting_text": "Waiting: stage 5"})], {"display_name": "Side B"}),
		Fx.quest("quest.test_done", [Fx.stage("go", Fx.flag_cond("test.flag.never"))],
			{"display_name": "An Old Errand", "auto_start": false}),
	])
	Fx.activate(["quest.test_main", "quest.test_side_a", "quest.test_side_b", "quest.test_done"], [], "quest.test_main")
	WorldState.set_flag("test.flag.first", true)
	WorldState.set_flag(Quests.stage_flag("quest.test_done"), "go")
	WorldState.set_flag(Quests.done_flag("quest.test_done"), true)


func test_the_journal_lists() -> void:
	_quests()
	await step_ticks(3)
	Quests.refresh_positions()
	var s := JournalScreen.sections()
	var active: Array = (s.active as Array).map(func(q: Dictionary) -> Array: return [q.id, q.step, q.steps, q.text, q.region, q.tracked])
	assert_eq(active, [["quest.test_main", 2, 2, "Climb to the town", "The North Test", true],
		["quest.test_side_a", 1, 1, "Look out from the vista", "The South Test", false]],
		"the active quests: step, objective and region; the main one tracked")
	assert_eq((s.waiting as Array).map(func(q: Dictionary) -> Array: return [q.id, q.waiting]),
		[["quest.test_side_b", "Waiting: stage 5"]], "the waiting quest with its waiting_text")
	assert_eq(s.completed, [{"id": "quest.test_done", "title": "An Old Errand"}], "the completed quest")
	assert_eq(s.oaths, [], "no oath settled yet")
	assert_eq(s.sealed, [], "no sealed place seen yet")
	var notes: Array = (s.regions as Array).filter(func(r: Dictionary) -> bool: return str(r.id).begins_with("region.test_p27"))
	assert_eq(notes, [{"id": Wux.NORTH, "name": "The North Test", "note": "The north comes later."}],
		"the region with a journal note (the south has none)")
	WorldState.set_flag("oath.march.outcome", "intimidate")
	WorldState.set_flag("sealed.test_p27_seal.seen", true)
	s = JournalScreen.sections()
	assert_eq(s.oaths, [{"oath": "march", "name": "Brannock's oath", "outcome": "intimidate"}], "an oath settled")
	assert_eq(s.sealed, [{"id": "poi.test_p27_seal", "name": "Seal", "stage": 5, "region": "The South Test"}],
		"a sealed place seen, with the stage it needs")
	var j := PlayerScreen.open_page(stack, "journal") as JournalScreen
	assert_true(j != null and stack.is_open("journal"), "the journal opens")
	var page := "\n".join(j.lines())
	# U1: the list's groups - Main, Side (a waiting quest among them), Done - then the world notes' sections
	for want: String in ["# Main", "* The Main Thread: Step 2 of 2: Climb to the town", "# Side",
			"Side B: Step 1 of 1: Open the sealed place  -  Waiting: stage 5", "# Done", "An Old Errand", "# Oaths",
			"Brannock's oath: Intimidate", "# Sealed places", "Seal (The South Test)  -  Grow bigger to open it", "# Regions",
			"The North Test: The north comes later."]:
		assert_true(page.contains(want), "the page shows '%s'" % want)
	assert_true(j.press_track("quest.test_side_a"), "Track a side quest")
	assert_eq(Quests.tracked_id(), "quest.test_side_a", "it is tracked")
	assert_eq(str(Quests.current_objective().quest_id), "quest.test_side_a", "the objective follows")
	assert_true(j.is_marked_tracked("quest.test_side_a"), "its row carries the tracked mark")
	assert_false(j.is_marked_tracked("quest.test_main"), "and the main quest's no longer does")
	assert_eq(j.selected_id(), "quest.test_side_a", "the tracked quest is the one shown on the right")
	assert_true(j.detail_text().contains("Look out from the vista."), "with its goal in one sentence")
	assert_eq(j.track_detail_button.text, "Tracked", "the right column's button says it is tracked")
	assert_true(j.lines().has("* Side A: Step 1 of 1: Look out from the vista"), "the page marks the tracked quest")
	assert_false(j.press_track("quest.test_done"), "a completed quest cannot be tracked")
	WorldState.record_destroyed(Wux.SEAL)
	j.rebuild()
	assert_false("\n".join(j.lines()).contains("# Sealed places"), "an opened seal leaves the list")
	j.close()


func test_the_journal_with_a_pad() -> void:
	_quests()
	await step_ticks(3)
	var j := PlayerScreen.open_page(stack, "journal") as JournalScreen
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(j.track_button("quest.test_main").has_focus(), "the first Track button has the focus")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_true(j.track_button("quest.test_side_a").has_focus(), "D-pad Down: the next quest")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_true(j.track_button("quest.test_side_b").has_focus(), "and the waiting one")
	await _pad(JOY_BUTTON_A)
	assert_eq(Quests.tracked_id(), "quest.test_side_b", "A tracks it")
	assert_true(j.track_button("quest.test_side_b").has_focus(), "the focus stays on it after the page is rebuilt")
	# U1: then the done quest, the world notes and the chosen quest's two buttons
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_true(j.track_button("quest.test_done").has_focus(), "the done quest's row")
	assert_eq(j.selected_id(), "quest.test_done", "the focus chooses the row it is on")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_true(j.track_button(JournalScreen.NOTES_ID).has_focus(), "the world notes' row (no buttons for them)")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	# GUIDE1: then the Tips row (every tip seen, in full)
	assert_true(j.track_button(JournalScreen.TIPS_ID).has_focus(), "the tips' row (no buttons for them)")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	var ps := stack.top() as PlayerScreen
	var f := get_viewport().gui_get_focus_owner()
	assert_true(ps.tab_buttons().has(f) or f == ps.close_button, "then the player screen's tab row (H1: the journal is its tab)")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	f = get_viewport().gui_get_focus_owner()
	assert_true(f is Button and str(f.name).begins_with("Sub_"), "then the Map tab's row of pages (GROW1: Map, Quests, Towns)")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_true(j.track_button("quest.test_main").has_focus(), "wrapping to the top")
	await _pad(JOY_BUTTON_B)
	assert_false(stack.is_open("journal"), "B closes the journal")
	stack.open("journal")
	await get_tree().process_frame
	var key := InputEventKey.new()
	key.physical_keycode = KEY_J
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().process_frame
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await get_tree().process_frame
	assert_false(stack.is_open("journal"), "J closes it again")


## M8 gate (F22): every region of the world has its line under Regions, from its journal_note.
func test_the_regions_section_describes_all_five_regions_of_the_world() -> void:
	var regions := GameData.records_of_type("region").filter(func(r: Dictionary) -> bool:
		return str(r.get("level", "")) == "level.world")
	assert_eq(regions.size(), 6, "the world's six regions (C1: the Hoarfell)")
	var s := JournalScreen.sections()
	var listed := {}
	for r: Dictionary in s.regions:
		listed[str(r.id)] = str(r.note)
	for rec: Dictionary in regions:
		var id := str(rec.id)
		assert_true(str(listed.get(id, "")) != "", "%s has its line under Regions (%s)" % [id, listed.keys()])
		assert_eq(str(listed.get(id, "")), str(rec.get("journal_note", "")), "%s's line is its journal_note" % id)
		assert_eq(str(rec.get("m7_note", "")), "", "%s no longer waits for its package (M8 ships them all)" % id)
	var j := PlayerScreen.open_page(stack, "journal") as JournalScreen
	var page := j.lines()
	var at := page.find("# Regions")
	assert_true(at >= 0, "the page has its Regions section")
	for rec: Dictionary in regions:
		assert_true(page.has("%s: %s" % [rec.display_name, rec.get("journal_note", "")]), "the page describes %s" % rec.id)
	j.close()


## U1: the right column's card - one sentence of what to do, the checklist (the done step ticked, the current lit),
## the reward still to earn and where to go - and "Show on map" tracking the quest and opening the Map tab on it.
func test_the_chosen_quest_card_and_show_on_map() -> void:
	_quests()
	await step_ticks(3)
	Quests.refresh_positions()
	var card := JournalScreen.quest_card("quest.test_main")
	assert_eq(card.title, "The Main Thread", "the quest's name")
	assert_eq(card.group, "main", "in the Main group")
	assert_eq(card.goal, "Climb to the town.", "one sentence: the current step's objective")
	assert_eq((card.steps as Array).map(func(st: Dictionary) -> Array: return [st.text, st.state]),
		[["Objective first", "done"], ["Climb to the town", "now"]], "the first step ticked, the second lit")
	assert_eq(card.where, "The North Test", "where to go")
	assert_eq(JournalScreen.quest_card("quest.test_side_b").state, "waiting", "a waiting quest says so")
	# MID1: the goal stays what to do; the stage's waiting_text is its hint (it read as a locked quest before)
	assert_eq(JournalScreen.quest_card("quest.test_side_b").goal, "Open the sealed place.", "what to do")
	assert_eq(str(JournalScreen.quest_card("quest.test_side_b").get("hint", "")), "Waiting: stage 5", "and the hint")
	assert_eq(JournalScreen.quest_card("quest.test_done").group, "done", "a completed quest is in Done")
	assert_eq(JournalScreen.reward_text([{"xp": 100, "items": [{"item": "item.iron_ingot", "count": 2}]},
		{"xp": 50}], 0), "150 XP and Iron Ingot x2", "the reward in plain words")
	var j := PlayerScreen.open_page(stack, "journal") as JournalScreen
	await get_tree().process_frame
	assert_true(j.select("quest.test_side_a"), "choose the side quest")
	assert_true(j.detail_text().contains("[ ] Look out from the vista"), "its step on the checklist")
	assert_true(j.show_on_map(), "Show on map")
	assert_eq(Quests.tracked_id(), "quest.test_side_a", "tracks it")
	var ps := stack.top() as PlayerScreen
	assert_eq(ps.current_tab(), "Map", "and shows the Map tab")
	var m := ps.page("Map") as MapScreen
	assert_true(m.map_center().distance_to(Vector2(100, 100)) < 60.0,
		"centred on its objective (%s)" % m.map_center())
	ps.show_tab_named("Journal")
	assert_true(j.select(JournalScreen.NOTES_ID), "the world notes")
	assert_false(j.show_on_map(), "have nothing to show on the map")
	j.close()


## U1 (the owner: "so easy to understand that a 5 year old could figure it out"): every shipped quest step says what to
## do in one short plain sentence - at most 18 words, a capital first, no rumour prefix ("Heard:"), no stray spaces.
func test_every_quest_step_reads_simply() -> void:
	var checked := 0
	for rec: Dictionary in GameData.records_of_type("quest"):
		for st: Variant in rec.get("stages", []):
			var text := str((st as Dictionary).get("objective", ""))
			if text == "":
				continue
			checked += 1
			var where := "%s/%s" % [rec.id, str(st.get("id", ""))]
			assert_true(text.split(" ", false).size() <= 18, "%s is short (%d words): %s" % [where,
				text.split(" ", false).size(), text])
			assert_eq(text.left(1), text.left(1).to_upper(), "%s starts with a capital" % where)
			assert_false(text.begins_with("Heard:"), "%s says what to do, not what was heard" % where)
			assert_false(text.contains("  ") or text.strip_edges() != text, "%s has no stray spaces" % where)
	assert_true(checked > 100, "every step checked (%d)" % checked)
