extends IntegrationSuite
## PERF6 (docs/systems/PERF6.md): the work around the giant spread and cut. The quests' clock evaluation is read a
## share of the quests a tick (a clock-free quest only every few rounds) and still finds a change within its round;
## flags replaced without an event bring the whole evaluation at once; each settlement is polled on a tick of its own;
## the encounter director passes over a sleeping encounter until the giant could wake it, and a forced activation
## still wakes it; a fallen titan's site is kept for the data revision; the hotbar's cooldown sweeps rest while none
## runs and follow one that starts; the quest tracker's clock pass waits for something new and still shows it; the
## XP bar follows the giant's experience.

const Fx := preload("res://tests/support/quest_fixtures.gd")
const BAILEY := "res://scenes/test/bailey_test.tscn"
const FAR_ENC := "encounter.test_perf6_far"
const FAR_ID := "test.perf6.far_1"


func after_each() -> void:
	TestFixtures.restore_all()
	await super()


func _widget(hud: Hud, file: String) -> Node:
	for c in hud.get_children():
		if c is HudWidget and c.get_script() != null and (c.get_script() as Script).resource_path.ends_with(file):
			return c
	return null


func _hud() -> Hud:
	var layer := CanvasLayer.new()
	world.add_child(layer)
	var hud := Hud.new()
	layer.add_child(hud)
	return hud


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


# --------------------------------------------------------------------------- the quests

func test_the_rules_of_the_spread_evaluation() -> void:
	assert_eq(Quests.watch_share(58), 3, "58 quests: 3 a tick, all within the 20 ticks of a round")
	assert_eq(Quests.watch_share(20), 1, "20 quests: one a tick")
	assert_eq(Quests.watch_share(1), 1, "one quest: read on the first tick")
	assert_true(Quests.watch_share(58) * Quests.EVALUATE_EVERY_TICKS >= 58, "every quest read within a round")
	assert_true(QuestConditions.clock_free(Fx.flag_cond("test.f")), "a flag: clock-free (its change marks the quests)")
	assert_true(QuestConditions.clock_free({"type": "all", "of": [Fx.flag_cond("a"), {"type": "has_item",
		"item": "item.x"}]}), "all of clock-free ones: clock-free")
	assert_false(QuestConditions.clock_free({"type": "near", "target": "x", "radius_m": 10}),
		"near: the clock (where he stands)")
	assert_false(QuestConditions.clock_free({"type": "any", "of": [Fx.flag_cond("a"), {"type": "level_at_least",
		"level": 3}]}), "one clock part makes the whole a clock one")
	assert_false(QuestConditions.clock_free({"type": "not", "of": {"type": "weapon_equipped", "weapon": "w"}}),
		"not of a clock one")
	assert_false(QuestConditions.clock_free({"type": "some_new_type"}), "an unknown type: the clock reads it")
	assert_true(QuestConditions.clock_free(null), "no condition: nothing to read")
	assert_true(QuestConditions.clock_free([]), "no start conditions: nothing to read")


func test_needs_clock_follows_the_quests_state_and_stage() -> void:
	Fx.install([
		Fx.quest("quest.test_perf6_flag", [Fx.stage("a", Fx.flag_cond("test.perf6.never"))],
			{"auto_start": false, "start_conditions": [Fx.flag_cond("test.perf6.go")]}),
		Fx.quest("quest.test_perf6_level", [Fx.stage("a", {"type": "level_at_least", "level": 99})],
			{"auto_start": false, "start_conditions": [Fx.flag_cond("test.perf6.go")]}),
	])
	Fx.activate(["quest.test_perf6_flag", "quest.test_perf6_level"])
	var flag_rec := Quests.quest_record("quest.test_perf6_flag")
	var level_rec := Quests.quest_record("quest.test_perf6_level")
	assert_false(Quests.needs_clock(flag_rec), "inactive, started by a flag only: the clock need not read it")
	assert_false(Quests.needs_clock(level_rec), "the same for the other")
	WorldState.set_flag("test.perf6.go", true)
	await step_ticks(2)
	assert_eq(Quests.quest_state("quest.test_perf6_flag"), Quests.ACTIVE, "the flag started it at once")
	assert_eq(Quests.quest_state("quest.test_perf6_level"), Quests.ACTIVE, "and the other")
	assert_false(Quests.needs_clock(flag_rec), "a stage done by a flag: not the clock's")
	assert_true(Quests.needs_clock(level_rec), "a stage done at a level: the clock's")
	WorldState.set_flag("test.perf6.never", true)
	await step_ticks(2)
	assert_true(Quests.is_complete("quest.test_perf6_flag"), "its flag done it at once")
	assert_false(Quests.needs_clock(flag_rec), "a complete quest: never the clock's")


func test_a_clock_condition_is_still_found_within_its_round() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	var recs: Array = [Fx.quest("quest.test_perf6_clock", [Fx.stage("grow", {"type": "level_at_least", "level": 3})])]
	var ids: Array = ["quest.test_perf6_clock"]
	for i in 30:   # more quests than a tick reads, so the round is spread
		var id := "quest.test_perf6_fill_%d" % i
		recs.append(Fx.quest(id, [Fx.stage("a", Fx.flag_cond("test.perf6.never"))]))
		ids.append(id)
	Fx.install(recs)
	Fx.activate(ids)
	await step_ticks(3)
	assert_eq(Quests.quest_state("quest.test_perf6_clock"), Quests.ACTIVE, "started")
	assert_eq(Quests.watch_share(ids.size()), 2, "31 quests: two a tick")
	await step_ticks(Quests.EVALUATE_EVERY_TICKS * 2)   # the clock's rounds, nothing to find
	assert_eq(Quests.quest_state("quest.test_perf6_clock"), Quests.ACTIVE, "nothing found while below level 3")
	var round_before := Quests._watch_round
	p.progression.level = 3   # no event: only the clock can see it
	var ticks := 0
	while Quests.quest_state("quest.test_perf6_clock") != Quests.COMPLETED and ticks < Quests.EVALUATE_EVERY_TICKS * 3:
		await step_ticks(1)
		ticks += 1
	assert_eq(Quests.quest_state("quest.test_perf6_clock"), Quests.COMPLETED, "the clock found the level")
	assert_true(ticks <= Quests.EVALUATE_EVERY_TICKS + 2,
		"within one round of %d ticks (took %d)" % [Quests.EVALUATE_EVERY_TICKS, ticks])
	assert_true(Quests._watch_round > round_before or ticks <= Quests.EVALUATE_EVERY_TICKS, "the rounds go on")
	p.queue_free()


func test_flags_replaced_without_an_event_bring_the_whole_evaluation() -> void:
	Fx.install([Fx.quest("quest.test_perf6_quiet", [Fx.stage("a", Fx.flag_cond("test.perf6.quiet"))])])
	Fx.activate(["quest.test_perf6_quiet"])
	await step_ticks(3)
	assert_eq(Quests.quest_state("quest.test_perf6_quiet"), Quests.ACTIVE, "started")
	var old := WorldState.flags
	var flags := old.duplicate()
	flags["test.perf6.quiet"] = true
	WorldState.flags = flags   # (a save read in place: no flag_changed)
	assert_false(Quests._stores_seen(), "the quests see the flags were replaced")
	await step_ticks(2)
	assert_eq(Quests.quest_state("quest.test_perf6_quiet"), Quests.COMPLETED, "done on the next tick, not some rounds on")
	assert_true(Quests._stores_seen(), "and the new store noted")
	WorldState.flags = old


# --------------------------------------------------------------------------- the settlements

func test_each_settlement_is_polled_on_a_tick_of_its_own() -> void:
	for n: int in [1, 2, 5, 7, 12, 30]:
		var seen := {}
		for i in n:
			var slot := SettlementWatch.poll_slot(i, n)
			assert_true(slot >= 0 and slot < SettlementWatch.POLL_TICKS, "%d of %d: a tick of the round" % [i, n])
			seen[slot] = int(seen.get(slot, 0)) + 1
		assert_eq(seen.size(), n, "%d settlements: each on a tick of its own" % n)
	for n: int in [0, 1, 6, 29, 30, 31, 45, 70]:
		var listed := 0
		for slot in SettlementWatch.POLL_TICKS:
			var r := SettlementWatch.poll_range(slot, n)
			for i in range(r.x, r.y):
				assert_eq(SettlementWatch.poll_slot(i, n), slot, "%d settlements: %d polled on its own tick %d" % [n, i, slot])
				listed += 1
		assert_eq(listed, n, "%d settlements: the ticks' ranges cover each once" % n)
	# over any POLL_TICKS ticks every settlement is polled exactly once
	var n := 7
	var polls := {}
	for tick in range(1000, 1000 + SettlementWatch.POLL_TICKS):
		for i in n:
			if tick % SettlementWatch.POLL_TICKS == SettlementWatch.poll_slot(i, n):
				polls[i] = int(polls.get(i, 0)) + 1
	assert_eq(polls.size(), n, "every settlement polled within the round")
	for i: int in polls:
		assert_eq(polls[i], 1, "settlement %d polled once a round" % i)
	var big := 45   # more settlements than ticks: still each once a round
	var count := 0
	for tick in SettlementWatch.POLL_TICKS:
		for i in big:
			if tick == SettlementWatch.poll_slot(i, big):
				count += 1
	assert_eq(count, big, "45 settlements: all polled within the 30 ticks")


# --------------------------------------------------------------------------- the encounter director

static func _far_record() -> Dictionary:
	return {"schema_version": 1, "id": FAR_ENC, "type": "encounter", "level": "level.bailey_test",
		"display_name": "Test: a far encounter", "center_m": [0, 0, -300], "activate_radius_m": 60,
		"deactivate_radius_m": 900, "leash_radius_m": 0, "alert_group": false, "requires_flags": [],
		"forbids_flags": [], "counts_toward_budget": true,
		"spawns": [{"entity_id": FAR_ID, "definition": "enemy.soldier", "position_m": [0.0, 0.05, -300.0],
			"yaw_deg": 0, "ai_enabled": false, "persist_death": true}]}


func test_a_sleeping_encounter_is_passed_over_until_the_giant_could_wake_it() -> void:
	TestFixtures.record_override(FAR_ENC, _far_record())
	var level := (load(BAILEY) as PackedScene).instantiate() as Node3D
	world.add_child(level)
	var p := level.get_node("Player") as GiantPlayer
	p.router.use_injection = true
	await step_ticks(2)
	var d := level.get_node("EncounterDirector") as EncounterDirector
	p.global_position = Vector3(0, 0.05, 30)
	await step_ticks(2)
	d.update_now()
	var enc: EncounterDirector.Encounter = d._encounters[FAR_ENC]
	assert_eq(d.encounter_state(FAR_ENC), EncounterDirector.DORMANT, "330 m off: dormant")
	var at := p.global_position
	var room := Vector2(at.x - enc.center.x, at.z - enc.center.z).length() - enc.activate_r
	assert_true(room > 200.0, "far beyond its radius (%.0f m)" % room)
	assert_true(enc.skip_m > 0.0, "passed over")
	var moved := Vector2(at.x - enc.skip_at.x, at.z - enc.skip_at.z).length()
	assert_true(enc.skip_m - moved <= room + 0.5,
		"never longer than he could walk before reaching its radius (%.0f m left of %.0f)" % [enc.skip_m - moved, room])
	p.global_position = Vector3(0, 0.05, -100)   # 200 m off: still beyond the radius
	await step_ticks(2)
	d.update_now()
	assert_eq(d.encounter_state(FAR_ENC), EncounterDirector.DORMANT, "still dormant 200 m off")
	p.global_position = Vector3(0, 0.05, -260)   # within the radius
	await step_ticks(2)
	d.update_now()
	assert_eq(d.encounter_state(FAR_ENC), EncounterDirector.ACTIVE, "the giant within its radius: it wakes as before")
	assert_true(enc.skip_m < 0.0, "an active encounter is never passed over")
	level.queue_free()


func test_a_forced_activation_wakes_a_passed_over_encounter() -> void:
	TestFixtures.record_override(FAR_ENC, _far_record())
	var level := (load(BAILEY) as PackedScene).instantiate() as Node3D
	world.add_child(level)
	var p := level.get_node("Player") as GiantPlayer
	p.router.use_injection = true
	await step_ticks(2)
	var d := level.get_node("EncounterDirector") as EncounterDirector
	p.global_position = Vector3(0, 0.05, 30)
	await step_ticks(2)
	d.update_now()
	assert_true(d._encounters[FAR_ENC].skip_m > 0.0, "passed over")
	d.force_activate(FAR_ENC)
	d.update_now()
	assert_eq(d.encounter_state(FAR_ENC), EncounterDirector.ACTIVE, "a quest's forced activation wakes it though far")
	assert_eq(d.member_status(FAR_ID), EncounterDirector.SPAWNED, "its member in the world")
	level.queue_free()


# --------------------------------------------------------------------------- a fallen titan's site

func test_a_titans_site_is_kept_for_the_data_revision() -> void:
	var t := {"id": "titan.test_perf6", "boss_ids": ["test.perf6.boss"]}
	TestFixtures.record_override("encounter.test_perf6_lair", {"schema_version": 1, "id": "encounter.test_perf6_lair",
		"type": "encounter", "level": "level.bailey_test", "center_m": [10, 0, 20],
		"spawns": [{"entity_id": "test.perf6.boss", "definition": "enemy.soldier", "position_m": [10, 0, 20]}]})
	var s := TitanSalvage.site(t)
	assert_eq(str(s.get("level", "")), "level.bailey_test", "found on its level")
	assert_eq(s.get("at"), Vector3(10, 0, 20), "at its encounter's centre")
	assert_true(is_same(TitanSalvage.site(t), s), "asked again: the kept answer")
	TestFixtures.record_override("encounter.test_perf6_lair", {"center_m": [40, 0, 50]})
	assert_eq(TitanSalvage.site(t).get("at"), Vector3(40, 0, 50), "the data changed: worked out again")
	assert_true(TitanSalvage.site({"id": "titan.none", "boss_ids": ["test.perf6.nobody"]}).is_empty(),
		"no encounter: none")


# --------------------------------------------------------------------------- the HUD

func test_the_cooldown_sweeps_rest_while_none_runs_and_follow_one_that_starts() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	var hud := _hud()
	await step_ticks(2)
	await _frames(Hud.HOTBAR_FRAMES + 2)
	var id := str(p.controller.loadout.get("slot_1", ""))
	assert_true(id != "", "slot 1 holds an ability")
	var shade := hud._slots[0].cooldown as ColorRect
	assert_eq(shade.anchor_top, 1.0, "ready: no sweep")
	assert_true(hud._cool_settled, "every slot ready: the sweeps rest")
	var rev := p.controller.cooldowns.revision
	p.controller.cooldowns.start(id, 2.0, Sim.tick)
	assert_eq(p.controller.cooldowns.revision, rev + 1, "a cooldown started moves the revision on")
	await _frames(2)
	assert_true(shade.anchor_top < 1.0, "the sweep shows the cooldown at once (%.2f)" % shade.anchor_top)
	assert_false(hud._cool_settled, "and follows it")
	var first := shade.anchor_top
	await step_ticks(30)
	await _frames(1)
	assert_true(shade.anchor_top > first, "the sweep moves as it runs down")
	await step_ticks(110)
	await _frames(2)
	assert_eq(shade.anchor_top, 1.0, "ready again: the sweep gone")
	assert_true(hud._cool_settled, "and the sweeps rest again")
	p.controller.cooldowns.clear()
	assert_eq(p.controller.cooldowns.revision, rev + 2, "cleared: the revision moves on")
	p.queue_free()


func test_the_tracker_waits_for_something_new_and_still_shows_it() -> void:
	Fx.install([Fx.quest("quest.test_perf6_main", [Fx.stage("go", Fx.flag_cond("test.perf6.never"), 0,
		{"objective": "Walk to the old mill"})], {"display_name": "The Mill"})])
	Fx.activate(["quest.test_perf6_main"], [], "quest.test_perf6_main")
	var p := spawn_player(Vector3(0, 0.05, 0))
	var hud := _hud()
	await step_ticks(3)
	await _frames(3)
	var tracker = _widget(hud, "quest_tracker.gd")
	assert_true(tracker != null, "the HUD has its tracker")
	assert_eq(str(tracker.lines_now().get("main_text", "")), "Walk to the old mill", "the objective shown")
	tracker._seen = tracker.lines_inputs()
	assert_false(tracker.lines_stale(), "nothing new: the clock pass has nothing to show")
	Quests.invalidate_objectives()
	assert_true(tracker.lines_stale(), "the objectives dropped: new lines to work out")
	tracker._seen = tracker.lines_inputs()
	WorldState.set_flag("test.perf6.other", true)
	assert_true(tracker.lines_stale(), "a quests' state change: new lines")
	# the objective's words changed in the data, no quest event: the clock pass still shows them
	TestFixtures.record_override("quest.test_perf6_main", {"stages": [Fx.stage("go", Fx.flag_cond("test.perf6.never"),
		0, {"objective": "Walk to the new mill"})]})
	var frames := 0
	while str(tracker.lines_now().get("main_text", "")) != "Walk to the new mill" and frames < 60:
		await _frames(1)
		frames += 1
	assert_eq(str(tracker.lines_now().get("main_text", "")), "Walk to the new mill", "the new words shown")
	assert_true(frames <= tracker.QUEST_FRAMES + 2, "within the clock's %d frames (took %d)" % [tracker.QUEST_FRAMES, frames])
	p.queue_free()


func test_the_xp_bar_follows_the_giants_experience() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	var hud := _hud()
	await step_ticks(2)
	await _frames(2)
	var bar = _widget(hud, "xp_bar.gd")
	assert_true(bar != null, "the HUD has its XP bar")
	var before: float = bar._bar.value
	var needed := int(p.progression.level_progress()[1])
	p.progression.xp += maxi(1, needed / 2)
	await _frames(1)
	assert_true(bar._bar.value > before, "more experience: the bar fills (%.2f -> %.2f)" % [before, bar._bar.value])
	var words: String = (bar.get_script() as Script).call("bar_text", int(p.progression.level),
		p.progression.level_progress())
	assert_eq(str(bar._text), words, "its words follow")
	p.queue_free()
