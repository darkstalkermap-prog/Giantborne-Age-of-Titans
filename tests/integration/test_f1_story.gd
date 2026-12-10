extends IntegrationSuite
## F1 (decisions F1-1, F1-4..F1-7): the finale's story, records and saves - the roster's tenth slot filled
## (enemy.worldbreaker), quest.worldbreaker starting on the last chain's end (lead.worldbreaker.awake) and ending on his
## fall (campaign.finale), no quest XP and no level beyond 20 (his kill's XP kept past the cap), his encounter waiting
## for the awake flag at the Horns' foot, the finale's end screen (EndScreen's finale lines; GameSession opens it once
## on his defeated flag set in play) with Continue back into the world, and the saves (the F1 fixture - the E4 road's
## end, the chain torn out, a stage-10 giant at level 20 - validates as schema 3 and starts the quest; E4's still loads).

const FIXTURES := "res://tests/fixtures/saves/"
const F1_FIXTURE := "v3_m18_f1_worldbreaker_awake.json"
const LEVEL_20_XP := 34950


func before_each() -> void:
	await super()
	WorldState.clear()
	GameSession.finale_requested = false


func after_each() -> void:
	WorldState.clear()
	GameSession.finale_requested = false
	await super()


func test_the_roster_s_tenth_slot() -> void:
	var roster := GameData.get_record("titan_roster.signature")
	var w: Dictionary = (roster.titans as Array).filter(func(t: Dictionary) -> bool: return str(t.id) == "titan.worldbreaker")[0]
	assert_eq(str(w.enemy), "enemy.worldbreaker", "the Worldbreaker's slot filled")
	assert_eq(str(w.defeated_flag), "boss.worldbreaker.defeated", "his defeated flag")
	assert_eq(Array(w.boss_ids), ["world.horns.worldbreaker"], "his boss id")
	assert_eq((roster.titans as Array).back().id, "titan.worldbreaker", "the last of the ten")


func test_the_quest_starts_on_the_chain_and_ends_on_his_fall() -> void:
	var q := GameData.get_record("quest.worldbreaker")
	assert_false(q.is_empty(), "quest.worldbreaker")
	var ctx := QuestConditions.empty_context()
	ctx.flags = {"lead.worldbreaker.heard": true}
	assert_false(QuestConditions.all_hold(q.start_conditions, ctx), "not on Brann's rumour alone")
	ctx.flags = {"lead.worldbreaker.awake": true}
	assert_true(QuestConditions.all_hold(q.start_conditions, ctx), "on the last chain's end")
	var last: Dictionary = (q.stages as Array).back()
	assert_eq(JSON.stringify(last.complete_when).contains("boss.worldbreaker.defeated"), true, "ends on his fall")
	assert_true(bool((q.on_complete_flags as Dictionary).get("campaign.finale", false)), "the finale reached")
	for st: Dictionary in q.stages:
		assert_eq(int(st.get("xp", 0)), 0, "%s: no quest XP (level 20 before him)" % str(st.id))
	assert_true(GameData.get_record("quest.last_chain").on_complete_flags.has("lead.worldbreaker.awake"),
		"E4's quest still ends on the awake flag")


func test_his_encounter_waits_for_him_to_wake() -> void:
	var e := GameData.get_record("encounter.horns_worldbreaker")
	assert_eq(Array(e.requires_flags), ["lead.worldbreaker.awake"], "only once the last chain is torn out")
	assert_true(Array(e.forbids_flags).has("boss.worldbreaker.outcome"), "never after his fall")
	var s: Dictionary = (e.spawns as Array)[0]
	assert_eq(str(s.definition), "enemy.worldbreaker", "him")
	assert_true(bool(s.persist_death), "he dies once")
	var at := Vector2(float(s.position_m[0]), float(s.position_m[2]))
	assert_true(at.distance_to(Vector2(-376, -1634)) < 120.0, "at the Horns' foot, by the Hornstone (%.0f m)" %
		at.distance_to(Vector2(-376, -1634)))
	assert_true(Rect2(-500, -1640, 1000, 430).has_point(at), "on the Hoarfell's walkable upland")


func test_no_level_beyond_twenty() -> void:
	var kill := int(GameData.get_record("enemy.worldbreaker").xp_reward)
	assert_true(kill > 0, "his kill pays (kept)")
	assert_eq(Progression.level_for_xp(LEVEL_20_XP), 20, "level 20 before him")
	assert_eq(Progression.level_for_xp(LEVEL_20_XP + kill), 20, "and after him: no level beyond 20")


func test_the_finale_lines() -> void:
	var flags := {}
	var roster := GameData.get_record("titan_roster.signature")
	for t: Dictionary in roster.titans:
		if str(t.get("defeated_flag", "")) != "":
			flags[str(t.defeated_flag)] = true
	var sum := EndScreen.finale_summary(flags)
	assert_eq(int(sum.of), (roster.titans as Array).size(), "of the roster's titans")
	assert_eq(int(sum.titans), int(sum.of) - _without_flag(roster), "every titan with a defeated flag fell")
	sum.merge({"time_s": 3723.0, "deaths": 4, "level": 20, "stage": 10})
	var lines := EndScreen.finale_lines(sum)
	assert_eq(lines[0], "Time: 1:02:03", "the time")
	assert_eq(lines[2], "Level 20, Titan", "level and size (FIX1: the size's name, no stage number)")
	assert_true(lines[3].begins_with("Titans brought down: "), "the titans")
	assert_eq(lines[lines.size() - 1], EndScreen.FINALE_EPILOGUE, "the epilogue last")


func _without_flag(roster: Dictionary) -> int:
	var n := 0
	for t: Dictionary in roster.titans:
		n += 1 if str(t.get("defeated_flag", "")) == "" else 0
	return n


func test_his_fall_opens_the_finale_once() -> void:
	var opened: Array = []
	var on_screen := func(screen: String, a: Dictionary) -> void:
		if screen == "end":
			opened.append(a)
	Events.ui_screen_requested.connect(on_screen)
	WorldState.set_flag(GameSession.FINALE_FLAG, true)
	await TestWait.until(self, func() -> bool: return not opened.is_empty(), int((GameSession.FINALE_DELAY_S + 2.0) * 60))
	Events.ui_screen_requested.disconnect(on_screen)
	assert_eq(opened.size(), 1, "the end screen asked for once")
	if opened.is_empty():
		return
	assert_true(bool(opened[0].get("finale", false)), "the finale's")
	assert_true(QuestConditions.truthy(WorldState.get_flag(GameSession.FINALE_DONE_FLAG)), "campaign.finale set")
	WorldState.set_flag(GameSession.FINALE_FLAG, false)
	WorldState.set_flag(GameSession.FINALE_FLAG, true)
	await step_ticks(5)
	assert_eq(opened.size(), 1, "never twice")


## Review fix: a quit to the title inside the finale's delay neither opens the end screen on the title nor keeps the
## next game from its own finale (finale_requested is reset with the session).
func test_a_quit_inside_the_delay_drops_that_game_s_finale_only() -> void:
	var opened: Array = []
	var on_screen := func(screen: String, a: Dictionary) -> void:
		if screen == "end":
			opened.append(a)
	Events.ui_screen_requested.connect(on_screen)
	WorldState.set_flag(GameSession.FINALE_FLAG, true)
	assert_true(GameSession.finale_requested, "asked for")
	var doc := GameSession.snapshot_document("test")
	assert_true(QuestConditions.truthy((doc.world.flags as Dictionary).get(GameSession.FINALE_DUE_FLAG)),
		"a checkpoint inside the delay keeps the finale due")
	assert_false(WorldState.has_flag(GameSession.FINALE_DUE_FLAG), "never set in play")
	GameSession.go_to_title()
	assert_false(GameSession.finale_requested, "the session's request forgotten")
	await step_ticks(int((GameSession.FINALE_DELAY_S + 1.0) * 60))
	assert_eq(opened.size(), 0, "the old game's timer opens nothing on the title")
	assert_false(WorldState.has_flag(GameSession.FINALE_DONE_FLAG), "nor writes into the cleared world")
	# the next game's fall still opens its finale
	WorldState.set_flag(GameSession.FINALE_FLAG, true)
	assert_true(GameSession.finale_requested, "the next game asks again")
	await TestWait.until(self, func() -> bool: return not opened.is_empty(), int((GameSession.FINALE_DELAY_S + 2.0) * 60))
	Events.ui_screen_requested.disconnect(on_screen)
	assert_eq(opened.size(), 1, "the next game's finale opens")


## Review fix: a save taken while the finale waited (a quit inside the delay) opens it once the loaded level is
## entered, and the end screen's opening clears the mark.
func test_a_save_with_the_finale_due_opens_it_on_entry() -> void:
	var opened: Array = []
	var on_screen := func(screen: String, a: Dictionary) -> void:
		if screen == "end":
			opened.append(a)
	Events.ui_screen_requested.connect(on_screen)
	WorldState.set_flag(GameSession.FINALE_FLAG, true)
	var doc := GameSession.snapshot_document("test")
	GameSession.go_to_title()
	assert_true(WorldState.from_save_dict(doc.world), "the save's world loads")
	assert_false(GameSession.finale_requested, "a restored flag is not a change")
	await GameSession._on_level_entered_finale(Sim.tick, GameSession.WORLD_LEVEL_ID, "continue")
	assert_eq(opened.size(), 1, "the end screen opens on entry")
	if not opened.is_empty():
		assert_true(bool(opened[0].get("finale", false)), "the finale's")
	assert_false(WorldState.has_flag(GameSession.FINALE_DUE_FLAG), "the mark cleared")
	assert_false(QuestConditions.truthy((GameSession.snapshot_document("test").world.flags as Dictionary).get(
		GameSession.FINALE_DUE_FLAG)), "and not saved again")
	await GameSession._on_level_entered_finale(Sim.tick, GameSession.WORLD_LEVEL_ID, "continue")
	await step_ticks(5)
	Events.ui_screen_requested.disconnect(on_screen)
	assert_eq(opened.size(), 1, "once")


func test_the_end_screen_shows_the_finale_and_continues() -> void:
	var screen := EndScreen.new()
	screen.args = GameSession.finale_summary()
	add_child(screen)
	screen.on_open()
	assert_eq(screen._title.text, EndScreen.FINALE_TITLE, "\"The Worldbreaker\"")
	assert_eq(screen.visible_lines()[screen.visible_lines().size() - 1], EndScreen.FINALE_EPILOGUE, "the epilogue")
	var hints: Array = []
	var on_hud := func(text: String, _kind: String) -> void: hints.append(text)
	Events.hud_message.connect(on_hud)
	screen.press_continue()
	Events.hud_message.disconnect(on_hud)
	assert_true(hints.has(EndScreen.FINALE_CONTINUE_HINT), "Continue: the world is the giant's to roam")
	screen.queue_free()
	await step_ticks(1)


func test_the_saves() -> void:
	for f: String in ["v3_m17_e3_kingsward_road.json", "v3_m17_e4_hornstone_road.json", F1_FIXTURE]:
		var d := SaveSlots.migrate(JsonIO.read_file(FIXTURES + f).data)
		assert_eq(SaveSlots.validate(d), PackedStringArray(), "%s validates" % f)
		assert_eq(int(d.schema_version), 3, "%s: schema 3 (no new schema)" % f)
	var doc := SaveSlots.migrate(JsonIO.read_file(FIXTURES + F1_FIXTURE).data)
	assert_eq(int(doc.character.growth_stage), 10, "a stage-10 giant")
	assert_eq(int(doc.character.level), 20, "at level 20")
	var qctx := QuestConditions.empty_context()
	qctx.flags = doc.world.flags
	assert_true(QuestConditions.all_hold(GameData.get_record("quest.worldbreaker").start_conditions, qctx),
		"quest.worldbreaker starts on the save's first load")
	assert_true(QuestConditions.truthy((doc.world.flags as Dictionary).get("world.horns.last_chain_broken")),
		"the last chain torn out")
	var x := ExpansionState.from_doc(doc)
	assert_true(x.titans.has("titan.worldbreaker") == false or str((x.titans["titan.worldbreaker"] as Dictionary).get("state", "")) != ExpansionState.STATE_SLAIN,
		"the Worldbreaker not yet met")
