extends IntegrationSuite
## FEATS1 (docs/systems/FEATS1.md): the giant feats - their places and kinds, that none starts on its own, Camp Stomp
## and Boulder Toss from the start to the result card (score, best kept in the flags, the reward, the cooldown), the
## setting "Show feats", the compass's and the map's marks near the giant, the Giant screen's Feats page, the HUD's
## run panel and result card; and the sheep (HUNT1's limit): they run from the giant and the one "Eat a sheep" would
## take is ringed.

const HUD_PATH := "res://ui/hud/feat_hud.gd"

var _xp: Array = []


func before_each() -> void:
	await super()
	_xp.clear()
	Events.xp_award_requested.connect(_on_xp)
	_clear_bests()


func after_each() -> void:
	if Events.xp_award_requested.is_connected(_on_xp):
		Events.xp_award_requested.disconnect(_on_xp)
	Settings.set_value(GiantFeat.SETTING, true, false)
	_clear_bests()
	GiantFeat.active = null
	await super()


func _on_xp(amount: int, source: String) -> void:
	_xp.append([amount, source])


func _clear_bests() -> void:
	for s: Dictionary in GiantFeat.all_sites():
		WorldState.flags.erase(GiantFeat.FLAG_PREFIX + str(s.id))


func _feat(kind: String, at: Vector3, id := "test.feat") -> GiantFeat:
	var f := GiantFeat.new()
	f.site_id = id
	f.kind = kind
	f.display_name = "A test feat"
	add_child(f)
	f.global_position = at
	return f


func test_the_feats_and_their_places() -> void:
	var ids := {}
	var kinds := {}
	for s: Dictionary in GiantFeat.all_sites():
		assert_false(ids.has(s.id), "%s: one place per id" % s.id)
		ids[s.id] = true
		assert_true(GiantFeat.KINDS.has(str(s.kind)), "%s: a known kind" % s.id)
		kinds[str(s.kind)] = true
	assert_true(kinds.size() >= 3, "three kinds of feat at least")
	assert_true(GiantFeat.sites_of("level.valley").size() >= 2, "feats in the Valley")
	assert_true(GiantFeat.sites_of("level.world").size() >= 4, "feats in the Old Kingdom")
	for k: String in GiantFeat.KINDS:
		var line := str(GiantFeat.kind_of(k).line)
		assert_true(line.ends_with("!") and line.split(" ").size() <= 8, "%s: one plain line (%s)" % [k, line])
	assert_true(bool(Settings.DEFAULTS[GiantFeat.SETTING]), "Show feats is on by default")
	assert_eq(GiantFeat.score_text("boulders", 1), "1 tower", "one tower")
	assert_eq(GiantFeat.score_text("boulders", 7), "7 towers", "seven")
	assert_eq(GiantFeat.score_text("camp", 23.44), "23.4 s", "a time")
	assert_true(GiantFeat.beats("camp", 20.0, 25.0) and not GiantFeat.beats("camp", 30.0, 25.0), "less time is better")
	assert_true(GiantFeat.beats("boulders", 8, 7) and not GiantFeat.beats("boulders", 7, 7), "more towers is better")
	assert_true(GiantFeat.beats("trees", 1, -1.0), "a first score is a best")
	var plain := GiantFeat.reward_for("camp", 2, false)
	var best := GiantFeat.reward_for("camp", 2, true)
	assert_true(int(best.xp) > int(plain.xp) and not (best.items as Dictionary).is_empty()
		and (plain.items as Dictionary).is_empty(), "more for a new best")


func test_a_feat_never_starts_on_its_own() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var f := _feat("camp", Vector3(0, 0, -6))
	await step_ticks(120)
	assert_false(f.running, "standing by it starts nothing")
	assert_true(GiantFeat.active == null, "no feat runs")
	assert_false(GiantFeat.bot_run(), "a test is no bot's run")
	assert_true(f.offered(p), "the stone is offered")
	assert_eq(f.prompt_text(p), "Start Camp Stomp", "its prompt")
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_camp_stomp_from_start_to_result() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var f := _feat("camp", Vector3(0, 0, -2))
	var hud: Variant = (load(HUD_PATH) as GDScript).new()
	add_child(hud)
	await step_ticks(2)
	assert_eq(f.blocked_reason(p), "", "it may start")
	f.interact(p)
	assert_true(f.running and GiantFeat.active == f, "E starts it")
	await get_tree().process_frame
	assert_true(hud.visible_text().contains("Smash the old raider camp, fast!"), "the start line: %s" % hud.visible_text())
	assert_true(hud.run_text().contains("CAMP STOMP") and hud.run_text().contains("Smashed 0 of 8"),
		"the run panel: %s" % hud.run_text())
	# he walks over the camp: every piece he touches is wrecked
	for t: Dictionary in f._targets:
		p.global_position = (t.node as Node3D).global_position + Vector3(0, 0.05, 0)
		await step_ticks(2)
	assert_false(f.running, "all smashed: it ends")
	var r := GiantFeat.last_result
	assert_true(bool(r.counted) and bool(r.new_best), "a score and a first best: %s" % str(r))
	assert_true(GiantFeat.best_of("test.feat", WorldState.flags) > 0.0, "the best kept in the flags: %s %s"
		% [str(WorldState.flags.get(GiantFeat.FLAG_PREFIX + "test.feat")), str(r)])
	assert_true(not _xp.is_empty() and str(_xp[-1][1]) == "feat" and int(_xp[-1][0]) > 0, "XP given")
	await get_tree().process_frame
	var card: String = hud.card_text()
	assert_true(card.contains("CAMP STOMP") and card.contains("Your score:") and card.contains("NEW BEST!")
		and card.contains("XP"), "the result card: %s" % card)
	assert_true(f.blocked_reason(p).begins_with("Ready again in"), "then it rests: %s" % f.blocked_reason(p))
	assert_false(f.start(p), "no restart while it rests")
	await step_ticks(int(GiantFeat.COOLDOWN_S * Sim.TICK_RATE) + 2)
	assert_eq(f.blocked_reason(p), "", "it can be tried again")
	assert_true(f.start(p), "again")
	assert_eq(f.pieces_left(), f.pieces_total(), "the camp stands again")
	# walking away stops it without a score
	p.global_position = f.global_position + Vector3(GiantFeat.LEAVE_M + 10.0, 0.05, 0)
	await step_ticks(2)
	assert_false(f.running, "walking away stops it")
	assert_false(bool(GiantFeat.last_result.counted), "no score")
	hud.queue_free()
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_boulder_toss_counts_the_towers_hit() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var f := _feat("boulders", Vector3(0, 0, -3), "test.towers")
	await step_ticks(2)
	assert_true(f.blocked_reason(p).contains("Grow"), "too small at stage 1: %s" % f.blocked_reason(p))
	assert_true(p.growth.debug_set_stage(2).ok, "stage 2")
	if not p.progression.knows("ability.boulder_hurl"):
		assert_true(f.blocked_reason(p).contains("Boulder Hurl"), "needs the move: %s" % f.blocked_reason(p))
		p.known_abilities.append("ability.boulder_hurl")
	p.known_abilities.erase("ability.boulder_hurl")
	assert_true(f.blocked_reason(p).contains("Boulder Hurl"), "needs the move: %s" % f.blocked_reason(p))
	p.known_abilities.append("ability.boulder_hurl")
	assert_true(f.start(p), "starts")
	var body := (f._targets[0].body as StaticBody3D).get_child(0) as CollisionShape3D
	assert_false(body.disabled, "the towers are solid while it runs")
	# a boulder of his lands on the first tower; one of someone else's on the second does not count
	var t0 := (f._targets[0].node as Node3D).global_position
	var t1 := (f._targets[1].node as Node3D).global_position
	Events.projectile_spawned.emit(Sim.tick, 9001, p.entity.entity_id, "ability.boulder_hurl", Vector3.ZERO,
		Vector3.ZERO, "boulder")
	assert_true(p.controller.cooldowns.remaining_s("ability.boulder_hurl", Sim.tick) <= GiantFeat.FAST_HURL_S + 0.01,
		"quick hands: the hurl is ready sooner")
	Events.projectile_impact.emit(Sim.tick, 9001, t0 + Vector3(1.4, 3.0, 0), "")
	Events.projectile_spawned.emit(Sim.tick, 9002, "someone_else", "ability.boulder_hurl", Vector3.ZERO,
		Vector3.ZERO, "boulder")
	Events.projectile_impact.emit(Sim.tick, 9002, t1 + Vector3(0, 2.0, 0), "")
	assert_eq(int(f.score), 1, "one tower down")
	assert_eq(f.counter_text(), "Towers 1", "the counter")
	await step_ticks(int((GiantFeat.FALL_S + GiantFeat.DOWN_S + GiantFeat.SINK_S + GiantFeat.RISE_S) * Sim.TICK_RATE) + 10)
	assert_eq(int(f._targets[0].state), 0, "it rises again")
	var r := f.finish(true)
	assert_true(bool(r.counted) and bool(r.new_best), "a best")
	assert_eq(GiantFeat.best_of("test.towers", WorldState.flags), 1.0, "kept")
	assert_true(not (r.items as Dictionary).is_empty(), "a new best gives materials")
	assert_true(body.disabled, "not solid once it is over")
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_show_feats_off_hides_them() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var f := _feat("camp", Vector3(0, 0, -20))
	await step_ticks(2)
	var near := GiantFeat.near(get_tree(), p.global_position)
	assert_eq(near.size(), 1, "near him: on the compass and the map")
	var marks := HudCompass.feat_markers(p.global_position, 0.0, near)
	assert_true(marks.size() == 1 and str(marks[0].kind) == "feat", "a feat mark ahead")
	assert_true(HudCompass.CLEAN_KINDS.has("feat"), "shown in the clean HUD too")
	assert_eq(GiantFeat.near(get_tree(), p.global_position + Vector3(GiantFeat.NEAR_M + 50.0, 0, 0)).size(), 0,
		"not when far")
	Settings.set_value(GiantFeat.SETTING, false, false)
	await step_ticks(31)
	assert_false(f.visible, "hidden")
	assert_false(f.offered(p), "not offered")
	assert_eq(GiantFeat.near(get_tree(), p.global_position).size(), 0, "no marks")
	Settings.set_value(GiantFeat.SETTING, true, false)
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_the_feats_page_lists_the_bests() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(2)
	WorldState.set_flag(GiantFeat.FLAG_PREFIX + "valley.towers", 6)
	var page := FeatsPage.new()
	page.setup(null, p)
	add_child(page)
	page.refresh()
	var text := "\n".join(page.lines())
	assert_true(text.contains("Giant feats"), "its heading")
	for k: String in GiantFeat.KINDS:
		assert_true(text.contains(GiantFeat.title_of(k)), "%s listed" % k)
	assert_true(text.contains("Best: 6 towers"), "a best: %s" % text)
	assert_true(text.contains("Not tried yet"), "and the untried")
	assert_true(PlayerScreen.GROUPS["Titans"].has("Feats"), "beside the Titans")
	page.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_sheep_run_from_the_giant_and_the_meal_is_ringed() -> void:
	var p := spawn_player(Vector3(0, 0.05, 1))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var f := FoodSource.new()
	f.kind = FoodSource.KIND_FLOCK
	add_child(f)
	f.global_position = Vector3(0, 0, -2)
	var before: Array = []
	for s: Node3D in f._parts:
		before.append(s.global_position)
	await step_ticks(60)
	var moved := 0
	for i in f._parts.size():
		var s := f._parts[i] as Node3D
		var d0 := Vector2((before[i] as Vector3).x - p.global_position.x, (before[i] as Vector3).z - p.global_position.z).length()
		var d1 := Vector2(s.global_position.x - p.global_position.x, s.global_position.z - p.global_position.z).length()
		if d1 > d0 + 0.5:
			moved += 1
		assert_true(Vector2(s.position.x, s.position.z).length() <= FoodSource.ROAM_M + 0.01, "sheep %d stays by the flock" % i)
	assert_true(moved >= 3, "the sheep near him run off (%d)" % moved)
	var pools := p.entity.combatant.pools
	pools.health = pools.health_max * 0.5
	p.rotation.y = 0.0
	p.interact.refresh()
	await step_ticks(2)
	if p.interact.current_candidate().get("node") == f:
		var ringed := f.marked_index()
		assert_true(ringed >= 0, "the sheep E would take is ringed")
		assert_eq(ringed, f.target_index(p.global_position), "the nearest one")
		assert_true(f.eat(p), "eaten")
		assert_true(int(f._ready_at[ringed]) > Sim.tick, "the ringed one was taken")
	else:
		fail("the flock is the prompt: %s" % str(p.interact.current_candidate()))
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_tree_toppler_counts_his_felled_trees_nearby() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var f := _feat("trees", Vector3(0, 0, -3), "test.trees")
	await step_ticks(2)
	assert_true(f.blocked_reason(p).contains("Grow"), "too small below stage 4")
	assert_true(p.growth.debug_set_stage(4).ok, "stage 4")
	assert_true(f.start(p), "starts")
	var id := p.entity.entity_id
	Events.tree_felled.emit(Sim.tick, id, "t1", Vector3(10, 0, 0), Vector3.RIGHT, 9.0)
	Events.tree_felled.emit(Sim.tick, id, "t2", Vector3(0, 0, 20), Vector3.RIGHT, 9.0)
	Events.tree_felled.emit(Sim.tick, "someone", "t3", Vector3(0, 0, 5), Vector3.RIGHT, 9.0)
	Events.tree_felled.emit(Sim.tick, id, "t4", Vector3(GiantFeat.AREA_M + 30.0, 0, 0), Vector3.RIGHT, 9.0)
	assert_eq(f.counter_text(), "Trees 2", "his, near the stone")
	await step_ticks(int(float(GiantFeat.kind_of("trees").time_s) * Sim.TICK_RATE) + 4)
	assert_false(f.running, "the time runs out")
	assert_true(bool(GiantFeat.last_result.counted) and str(GiantFeat.last_result.score_text) == "2 trees",
		"its score: %s" % str(GiantFeat.last_result))
	f.queue_free()
	p.queue_free()
	await step_ticks(2)
