extends IntegrationSuite
## F1 in the real world (scenes/world/world.tscn, deterministic streaming): the Worldbreaker at the foot of the Sundered
## Horns.
##   * before the last chain is torn out nothing of him is there; once it is (quest.last_chain's end: lead.worldbreaker.awake)
##     his encounter brings
##     him up at the cliff's foot east of the Hornstone, crouched asleep (dormant), on the ground and clear of the
##     Hornstone, and quest.worldbreaker starts and leads the stage-10 giant there;
##   * the territory: a giant walking up to him (its engage area) wakes him - his intro first, the boss engaged, no
##     checkpoint while he hunts;
##   * his fall: the territory's defeated flag, his outcome, quest.worldbreaker done, campaign.finale and the finale's
##     end screen (GameSession.open_finale) once, no level beyond 20 - and the world goes on (Continue).

const SCENE := "res://scenes/world/world.tscn"
const WB_ID := "world.horns.worldbreaker"
const APPROACH := Vector2(-300.0, -1500.0)
const ENGAGE := Vector2(-300.0, -1594.0)
const HORNSTONE := Vector2(-376.0, -1634.0)


func after_each() -> void:
	get_tree().paused = false
	for f in Formation.live():
		f.dissolve()
	FactionState.reset_for_tests()
	WanderDirector.reset_for_tests()
	GameSession.expansion = ExpansionState.defaults()
	GameSession.finale_requested = false
	await super()


func _world(xz: Vector2, stage: int) -> WorldRoot:
	GameSession.start_world_for_tests("world.cp.cairnlands")
	GameSession.level_id = GameSession.WORLD_LEVEL_ID
	GameSession.finale_requested = false
	var w := (load(SCENE) as PackedScene).instantiate() as WorldRoot
	world.add_child(w)
	w.streamer.deterministic = true
	var p := w.player()
	p.router.use_injection = true
	p.entity.apply_status("status.debug_invulnerable", NAN, -1.0, "test")
	GameSession.on_level_ready(w, p)
	await _place(w, xz)
	TitanDuel.prepare(p, stage)
	await step_ticks(10)
	return w


func _place(w: WorldRoot, xz: Vector2) -> void:
	var p := w.player()
	var at := Vector3(xz.x, 300.0, xz.y)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.global_position = at
	var guard := 0
	while not w.streamer.ring_ready(at) and guard < 900:
		w.streamer.load_ring_slice(at)
		await step_ticks(1)
		guard += 1
	var y := w.height_at(at)
	p.global_position = Vector3(xz.x, (y if not is_nan(y) else 100.0) + 0.3, xz.y)
	p.velocity = Vector3.ZERO
	p.process_mode = Node.PROCESS_MODE_INHERIT


func _him() -> WorldbreakerEnemy:
	var d := get_tree().get_first_node_in_group(EncounterDirector.GROUP) as EncounterDirector
	return d.spawned(WB_ID) as WorldbreakerEnemy if d != null else null


func _the_story_so_far() -> void:
	for f: String in ["act.two.begun", "boss.hollow.defeated", "world.kingsward.at_rest", "lead.worldbreaker.heard"]:
		WorldState.set_flag(f, true)
	WorldState.set_flag("boss.hollow.outcome", "slain")


func test_he_comes_up_once_the_chain_is_torn_out() -> void:
	var w := await _world(APPROACH, 10)
	var p := w.player()
	_the_story_so_far()
	await step_ticks(120)
	assert_true(_him() == null, "nothing of him while the last chain holds")
	WorldState.set_flag("world.horns.last_chain_broken", true)   # (quest.last_chain ends: lead.worldbreaker.awake)
	await TestWait.until(self, func() -> bool: return _him() != null, 600)
	var t := _him()
	assert_true(t != null, "his encounter brings him up")
	if t == null:
		return
	await step_ticks(60)
	assert_true(t.dormant, "crouched asleep at the cliff's foot")
	var ground := w.height_at(t.global_position)
	assert_true(absf(t.global_position.y - ground) < 3.0, "on the ground (%.1f over it)" % (t.global_position.y - ground))
	var flat := Vector2(t.global_position.x, t.global_position.z)
	assert_true(flat.distance_to(HORNSTONE) > 60.0 and flat.distance_to(HORNSTONE) < 120.0,
		"beside the Hornstone, clear of it (%.0f m)" % flat.distance_to(HORNSTONE))
	await step_ticks(60)
	assert_true(Quests.stage_of("quest.worldbreaker") != "" or Quests.is_complete("quest.worldbreaker"),
		"quest.worldbreaker has started")
	assert_true(p.is_on_floor(), "the giant stands at the Horns' foot")


func test_walking_up_to_him_wakes_him_and_his_fall_is_the_finale() -> void:
	var w := await _world(APPROACH, 10)
	var p := w.player()
	_the_story_so_far()
	WorldState.set_flag("world.horns.last_chain_broken", true)
	WorldState.set_flag("lead.worldbreaker.awake", true)
	await TestWait.until(self, func() -> bool: return _him() != null, 600)
	var t := _him()
	assert_true(t != null, "he is there")
	if t == null:
		return
	await step_ticks(30)
	var engaged := []
	var on_engaged := func(_tick: int, boss_id: String) -> void: engaged.append(boss_id)
	Events.boss_engaged.connect(on_engaged)
	await _place(w, ENGAGE)
	await TestWait.until(self, func() -> bool: return not t.dormant, 300)
	Events.boss_engaged.disconnect(on_engaged)
	assert_false(t.dormant, "a giant walking up to him wakes him")
	assert_true(engaged.has(WB_ID), "the boss engaged (his territory)")
	assert_eq(t.controller.action_id(), "ability.worldbreaker_wake", "his intro first")
	var opened: Array = []
	var on_screen := func(screen: String, a: Dictionary) -> void:
		if screen == "end":
			opened.append(a)
	Events.ui_screen_requested.connect(on_screen)
	var xp_level := int(p.progression.level)
	t.entity.combatant.pools.health = 1.0
	var e := HitEvent.new()
	e.tick = Sim.tick
	e.instance_id = Sim.new_instance_id()
	e.attacker_id = p.entity.entity_id
	e.target_id = t.entity_id
	e.action_id = "ability.light_1"
	e.power = 99999.0
	e.damage_split = {"physical": 1.0}
	e.category = "melee"
	e.region = "torso"
	e.attacker_position = p.global_position
	e.hit_point = t.global_position + Vector3.UP * 20.0
	Sim.queue_hit(e)
	await TestWait.until(self, func() -> bool: return not opened.is_empty(), int((GameSession.FINALE_DELAY_S + 4.0) * 60))
	Events.ui_screen_requested.disconnect(on_screen)
	assert_false(t.entity.is_alive(), "he has fallen")
	assert_true(QuestConditions.truthy(WorldState.get_flag("boss.worldbreaker.defeated")), "his defeated flag")
	assert_ne_str(str(WorldState.get_flag("boss.worldbreaker.outcome", "")), "", "his outcome")
	assert_eq(opened.size(), 1, "the finale's end screen, once")
	if not opened.is_empty():
		assert_true(bool(opened[0].get("finale", false)), "the finale's")
	assert_true(QuestConditions.truthy(WorldState.get_flag("campaign.finale")), "campaign.finale")
	await step_ticks(30)
	assert_true(Quests.is_complete("quest.worldbreaker"), "quest.worldbreaker done")
	assert_eq(int(p.progression.level), maxi(xp_level, 20) if xp_level >= 20 else int(p.progression.level),
		"no level beyond 20")
	assert_true(int(p.progression.level) <= 20, "the cap holds")


func assert_ne_str(a: String, b: String, msg: String) -> void:
	assert_true(a != b, "%s (%s)" % [msg, a])
