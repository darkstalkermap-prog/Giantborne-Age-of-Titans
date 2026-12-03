extends IntegrationSuite
## H6 (decision H6-3; the owner: weak points "make sure they work"): the quest marks away from a conversation, on
## the map and on the compass.
##   - Old Bram's "?" (the owner saw one at stage 10, the Stoneback still standing): the Stoneback quest starts on
##     finding the quarry or coming near its lookout as well as in conversation, and its first stage, "Ask Old Bram
##     in Millford about the giant in the quarry", is handed in by Bram's "I'll go and look." - so a "?" over Bram
##     while that stage waits is right; it goes once the stage is handed in, and never shows once Stoneback is down;
##   - a "?" over a thing used with E when using it hands a stage in: a beacon to relight, a pickup a stage waits
##     on; nothing over it before the quest runs or once used; never a "!" over a thing;
##   - QuestMarks.world_marks(): the people's marks anywhere in the level, loaded or not (the encounters' people,
##     the layout's talkers from the world index) - the same marks as over the people themselves;
##   - the compass draws the nearest ones as kind "quest" (at most QUEST_LIMIT, within QUEST_M; none on the tracked
##     objective's diamond), and the map draws them in the chunks seen, where its labels keep clear of them.

const TAMSIN := "world.crownmarch.reeve_tamsin"
const BRAM := "world.crownmarch.quarryman_bram"
const MAERA_TALK := "world.hoarfell.maera_talk"


func _mark(dialogue: String) -> Dictionary:
	return QuestMarks.explain(GameData.get_record(dialogue), Quests.condition_context(), QuestMarks.quest_view())


static func _find(marks: Array, id: String) -> Dictionary:
	for m: Dictionary in marks:
		if str(m.id) == id:
			return m
	return {}


func test_bram_hands_in_the_stonebacks_first_stage() -> void:
	Quests.test_active = true
	assert_eq(str(_mark("dialogue.quarryman_bram").mark), "!", "before the quest: Bram offers it")
	# the quest started as the owner's saves had it: by finding the quarry, not by talking to Bram
	Quests.start_quest("quest.stoneback")
	assert_eq(Quests.stage_of("quest.stoneback"), "bram", "its first stage: ask Old Bram")
	var e := _mark("dialogue.quarryman_bram")
	assert_eq([str(e.mark), str(e.quest)], ["?", "quest.stoneback"], "a '?' over Bram: talking to him hands it in (%s)" % e)
	# handed in: the outcome flag Bram's "I'll go and look." sets
	WorldState.set_flag(QuestConditions.outcome_flag("dialogue.quarryman_bram", "told"), true)
	Quests.evaluate_now()
	assert_true(Quests.stage_of("quest.stoneback") != "bram", "the stage moved on (%s)" % Quests.stage_of("quest.stoneback"))
	assert_true(str(_mark("dialogue.quarryman_bram").mark) != "?", "no '?' over Bram after")


func test_no_bram_question_mark_once_stoneback_is_down() -> void:
	Quests.test_active = true
	Quests.start_quest("quest.stoneback")
	WorldState.set_flag("boss.stoneback.defeated", true)
	Quests.evaluate_now()
	assert_true(Quests.stage_of("quest.stoneback") != "bram", "the stage is past Bram (%s)" % Quests.stage_of("quest.stoneback"))
	assert_true(str(_mark("dialogue.quarryman_bram").mark) != "?", "no '?' over Bram with the Stoneback down (%s)" % _mark("dialogue.quarryman_bram"))


func test_a_beacon_and_a_pickup_wear_a_question_mark_while_a_stage_waits_on_them() -> void:
	Quests.test_active = true
	var b := BeaconFire.new()
	b.lit_flag = "world.shepherds_watch.lit"
	world.add_child(b)
	var pick := ItemPickup.new()
	pick.item_id = "item.supply_cache"
	pick.world_id = "test.h6.supply_cache"
	world.add_child(pick)
	assert_eq(QuestMarks.mark_for_interactable(b), "", "no quest waits on the beacon yet")
	assert_eq(QuestMarks.mark_for_interactable(pick), "", "no quest waits on the cache yet")
	Quests.start_quest("quest.watch_beacon")
	Quests.start_quest("quest.village_cache")
	assert_eq(Quests.stage_of("quest.village_cache"), "get_cache", "the cache's quest runs")
	assert_eq(QuestMarks.mark_for_interactable(b), "?", "relighting the beacon hands the stage in")
	assert_eq(QuestMarks.mark_for_interactable(pick), "?", "taking the cache hands the stage in")
	b.light()
	pick.interact(null)
	Quests.evaluate_now()
	assert_eq(QuestMarks.mark_for_interactable(b), "", "a lit beacon: nothing")
	assert_eq(QuestMarks.mark_for_interactable(pick), "", "a taken cache: nothing")
	# never a "!" over a thing: a use that would only start a quest (the Hearth's frost lead) wears nothing
	assert_eq(QuestMarks.mark_for_effects({"flags": {"settlement.last_hearth.tier_3.settled": true}},
		Quests.condition_context(), QuestMarks.quest_view()), "", "a use that would only start a quest: no mark")
	b.queue_free()
	pick.queue_free()


func test_world_marks_name_the_people_anywhere() -> void:
	Quests.test_active = true
	var marks := QuestMarks.world_marks("level.world")
	var t := _find(marks, TAMSIN)
	var b := _find(marks, BRAM)
	assert_eq(str(t.get("mark", "")), "!", "the Reeve's '!' on the level's marks (%s)" % [marks])
	assert_eq(str(b.get("mark", "")), "!", "Bram's '!'")
	if not t.is_empty():
		assert_true((t.position as Vector3).distance_to(Vector3(-386, 8, 655)) < 20.0, "at the Reeve's place (%s)" % t.position)
	for m: Dictionary in marks:
		assert_true(str(m.mark) == "!" or str(m.mark) == "?", "a mark is '!' or '?' (%s)" % m)
	# the layout's talkers come from the world index: Maera at Last Hearth hands in the frost lead once it runs
	var idx := WorldIndex.for_level("level.world")
	assert_true(idx != null and idx.talkers.has(MAERA_TALK), "the world index knows Maera's talker")
	if idx != null and idx.talkers.has(MAERA_TALK):
		assert_eq(str((idx.talkers[MAERA_TALK] as Dictionary).dialogue), "dialogue.hearth_maera", "with her dialogue")
	Quests.start_quest("quest.stoneback")
	assert_eq(str(_find(QuestMarks.world_marks("level.world"), BRAM).get("mark", "")), "?", "Bram's '?' on the level's marks")
	Quests.test_active = false
	assert_eq(QuestMarks.world_marks("level.world"), [], "none while quests are off")


func test_the_compass_draws_the_nearest_quest_marks() -> void:
	var quests: Array = []
	for k in 5:
		quests.append({"id": "q%d" % k, "mark": "!" if k % 2 == 0 else "?", "position": Vector3(-40.0 + 20.0 * k, 0.0, -100.0 - 10.0 * k)})
	quests.append({"id": "far", "mark": "!", "position": Vector3(0, 0, -5000)})
	var marks := HudCompass.markers_for(Vector3.ZERO, 0.0, {}, {}, [], [], Vector2.INF, quests)
	var shown: Array = []
	for m: Dictionary in marks:
		if str(m.kind) == "quest":
			shown.append(str(m.id))
			assert_true(str(m.mark) == "!" or str(m.mark) == "?", "a quest mark carries its glyph (%s)" % m)
			var r := HudCompass.mark_rect("quest", HudCompass.HALF_WIDTH + float(m.x))
			assert_true(r.end.y <= HudCompass.LETTER_BASELINE - HudCompass.LETTER_CAP_PX, "above the letters' row (%s)" % r)
	assert_eq(shown, ["q0", "q1", "q2"], "the three nearest within reach")
	# one on the tracked objective's diamond is left out
	marks = HudCompass.markers_for(Vector3.ZERO, 0.0, {}, {}, [Vector3(-40, 0, -100)], [], Vector2.INF, quests)
	shown = []
	for m: Dictionary in marks:
		if str(m.kind) == "quest":
			shown.append(str(m.id))
	assert_false(shown.has("q0"), "none on the objective's diamond (%s)" % [shown])


func test_the_map_draws_the_marks_in_seen_chunks_clear_of_its_labels() -> void:
	Quests.test_active = true
	var grid := Discovery.chunk_grid(GameSession.WORLD_LEVEL_ID)
	assert_false(grid.is_empty(), "the world has chunks")
	assert_eq(MapScreen.quest_points_for(GameSession.WORLD_LEVEL_ID, grid, {}).size(), 0, "no marks in chunks not seen")
	# Millford's chunk seen: the Reeve's and Bram's '!' on the map
	var flags := {Discovery.seen_flag(Discovery.chunk_of(grid, Vector3(-386, 0, 655))): true}
	var pts := MapScreen.quest_points_for(GameSession.WORLD_LEVEL_ID, grid, flags)
	var ids: Array = pts.map(func(q: Dictionary) -> String: return str(q.id))
	assert_true(ids.has(TAMSIN) and ids.has(BRAM), "the Reeve and Bram marked on the map (%s)" % [ids])
	# the screen: every chunk seen, the marks drawn as show_level draws them on the level being played
	var layer := CanvasLayer.new()
	layer.layer = 10
	world.add_child(layer)
	var stack := ScreenStack.new()
	stack.name = "ScreenStack"
	layer.add_child(stack)
	var n: Vector2i = grid.grid
	for z in n.y:
		for x in n.x:
			WorldState.set_flag(Discovery.seen_flag("c%d_%d" % [x, z]), true)
	for id: String in Discovery.poi_table(GameSession.WORLD_LEVEL_ID):
		WorldState.set_flag(Discovery.discovered_flag(id), true)
	var map := PlayerScreen.open_page(stack, "map", {"level": GameSession.WORLD_LEVEL_ID}) as MapScreen
	assert_true(map != null, "the map opens")
	if map == null:
		return
	map._quests = MapScreen.quest_points_for(GameSession.WORLD_LEVEL_ID, grid, WorldState.flags)
	assert_true(map.quest_points().size() >= 2, "the marks on the open map (%d)" % map.quest_points().size())
	await get_tree().process_frame
	await get_tree().process_frame
	var font := map.view.get_theme_default_font()
	var bad := PackedStringArray()
	var seen_marks := 0
	for zoom in MapScreen.ZOOMS.size():
		map.set_zoom(zoom)
		map.select("poi.millford")
		var labels := map.layout_labels(font)
		var marks := map.mark_rects()
		for key: String in marks:
			if not key.begins_with("quest_"):
				continue
			seen_marks += 1
			for l: Dictionary in labels:
				if str(l.kind) != "selected" and (l.rect as Rect2).intersects(marks[key]):
					bad.append("zoom %d: %s's label covers %s" % [zoom, l.get("id", l.kind), key])
	assert_true(seen_marks >= 2, "quest marks on the view (%d)" % seen_marks)
	assert_eq(bad, PackedStringArray(), "the map's labels keep clear of the quest marks")
	stack.close_all()
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
