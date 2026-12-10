extends IntegrationSuite
## E4 in the real world (scenes/world/world.tscn, deterministic streaming): stage 10 (140 ft, 42.7 m) and the last chain.
##   * the Hornstone grows a stage-9 giant of level 20 to stage 10 once the Hollow Titan has fallen - with room for him at
##     the stone - and refuses it before (naming the empty king) and at level 19;
##   * the last chain will not move for a stage-9 giant (its refusal and a size_gate_blocked event); a stage-10 giant
##     tears it out: world.horns.last_chain_broken, quest.last_chain done, lead.worldbreaker.awake, the chain's look
##     whipping back into the cleft (its dust and the camera's shake), no XP; a save of the world keeps it broken;
##   * a stage-10 giant fits at every checkpoint of the world its respawn may use (as D3's stage-9 check).

const SCENE := "res://scenes/world/world.tscn"
const HORN_PAD := Vector2(-386.0, -1580.0)
const CHAIN_ID := "world.horns.last_chain"


func after_each() -> void:
	get_tree().paused = false
	for f in Formation.live():
		f.dissolve()
	FactionState.reset_for_tests()
	WanderDirector.reset_for_tests()
	GameSession.expansion = ExpansionState.defaults()
	await super()


func _world(xz: Vector2, stage: int) -> WorldRoot:
	GameSession.start_world_for_tests("world.cp.cairnlands")
	GameSession.level_id = GameSession.WORLD_LEVEL_ID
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
	assert_eq(p.current_growth_stage(), stage, "the giant is stage %d" % stage)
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


func _node_by_world_id(id: String, group := "interactables") -> Node:
	for n in get_tree().get_nodes_in_group(group):
		if str(n.get("world_id")) == id or str(n.get("interact_id")) == id:
			return n
	return null


func _set_level(p: GiantPlayer, level: int) -> void:
	if int(p.progression.level) < level:
		p.progression.add_xp(Progression.xp_for_level(level) - int(p.progression.xp), "test")
	p.controller.level = int(p.progression.level)


func test_the_hornstone_grows_stage_10_once_the_empty_king_is_at_rest() -> void:
	var w := await _world(HORN_PAD, 9)
	var p := w.player()
	_set_level(p, 19)
	WorldState.set_flag("act.two.begun", true)
	WorldState.set_flag("visited.world.shrine.hornstone", true)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 120)
	await step_ticks(30)
	var shrine := _node_by_world_id("world.shrine.hornstone", "shrines") as Node3D
	assert_true(shrine != null, "the Hornstone's shrine is loaded")
	if shrine == null:
		return
	var r: Dictionary = p.growth.grow_to(10, shrine)
	assert_eq([r.ok, r.reason], [false, "requirement"], "the Hollow Titan keeping his watch: refused")
	assert_true(str(r.message).contains("empty king"), "naming what is still needed: %s" % r.message)
	WorldState.set_flag("boss.hollow.defeated", true)
	r = p.growth.grow_to(10, shrine)
	assert_eq([r.ok, r.reason], [false, "level"], "at level 19: refused for the level")
	_set_level(p, 20)
	r = p.growth.grow_to(10, shrine)
	assert_true(bool(r.ok), "level 20 and his fall: the Hornstone grows stage 10 here, with room for him (%s)" % r)
	await step_ticks(260)
	assert_eq(p.growth_stage, 10, "stage 10 at the stone")
	assert_true(p.is_on_floor(), "standing at the stone")
	assert_near(p.entity.combatant.height_m, 42.672, 1e-3, "140 ft")
	assert_near(p.rig.scale.x, 1.0, 1e-4, "the growth's swell has settled")
	assert_eq(int(p.progression.level), 20, "level 20, the last")


func test_the_last_chain_breaks_only_for_a_140_ft_giant() -> void:
	var w := await _world(Vector2(-404.0, -1598.0), 9)
	var p := w.player()
	await step_ticks(20)
	var chain := _node_by_world_id(CHAIN_ID, "breakables") as BreakableProp
	assert_true(chain != null, "the last chain is in its chunk")
	if chain == null:
		return
	assert_eq(chain.record.get("id"), "prop.last_chain", "prop.last_chain")
	# E5: the Hornstone's setting laid beside it (the wall, the cleft, the things of a man's size)
	var setting := chain.get_node_or_null(HornSetting.NAME) as HornSetting
	assert_true(setting != null and setting.done(), "the Hornstone's setting is laid (%s)" % (setting.built if setting else "none"))
	var blocked := []
	var on_blocked := func(_t: int, id: String, needed: int, _m: String) -> void: blocked.append([id, needed])
	Events.size_gate_blocked.connect(on_blocked)
	var r := chain.heave(p)
	assert_eq([r.ok, r.reason], [false, "stage"], "a stage-9 giant cannot move it")
	assert_true(str(r.message).contains("Grow bigger"), "told to grow, in plain words (FIX1): %s" % r.message)
	assert_eq(blocked, [[CHAIN_ID, 10]], "and the gate's event asks stage 10")
	Events.size_gate_blocked.disconnect(on_blocked)
	var xp_before := int(p.progression.xp)
	WorldState.set_flag("lead.worldbreaker.heard", true)
	TitanDuel.prepare(p, 10)
	_set_level(p, 20)
	xp_before = int(p.progression.xp)
	await step_ticks(10)
	var point := chain.get_node_or_null("HeavePoint") as HeavePoint
	assert_eq(point.prompt_text(p), "Tear out the last chain", "its own prompt")
	r = chain.heave(p)
	assert_true(bool(r.ok), "a stage-10 giant tears it out (%s)" % r)
	await step_ticks(3)
	assert_true(chain.destroyed, "the staple is out of the rock")
	assert_true(bool(WorldState.get_flag("world.horns.last_chain_broken")), "the last chain broken")
	var look := chain.get_node_or_null("Broken/Torn") as LastChainLook
	assert_true(look != null and look.breaking(), "the chain seen whipping back into the cleft")
	await step_ticks(200)
	assert_true(look != null and not look.breaking() and look.dust_raised >= 3 and look.shakes >= 2,
		"its dust off the lip and the ground's shake (dust %d, shakes %d)" % [look.dust_raised if look else -1, look.shakes if look else -1])
	await step_ticks(30)
	assert_true(Quests.is_complete("quest.last_chain"), "quest.last_chain done")
	assert_true(bool(WorldState.get_flag("lead.worldbreaker.awake")), "the Worldbreaker awake (the lead goes on)")
	assert_eq(int(p.progression.xp), xp_before, "no XP: the giant is at level 20, the last")
	# a save of the world keeps it broken
	var delta := WorldState.get_delta(CHAIN_ID)
	assert_true(bool(delta.get("destroyed", false)), "the world's record of it: destroyed (a save keeps it)")


func test_a_stage_10_giant_fits_where_its_respawn_may_wake_it() -> void:
	var w := await _world(HORN_PAD, 10)
	var p := w.player()
	var idx := w.index()
	var prof := PlayerGrowth.find_profile(GameData.records_of_type("growth_profile"), 10)
	var cap := CapsuleShape3D.new()
	cap.radius = float(prof.capsule_radius_m)
	cap.height = float(prof.capsule_total_height_m)
	var tight: Array = []
	var checked := 0
	for id: String in idx.checkpoint_ids():
		if idx.max_stage_of(id) < 10:
			continue
		var at := idx.position_of(id)
		if not at.is_finite():
			continue
		if str(idx.checkpoint(id).get("kind", "")) == "shrine":
			at = PlayerGrowth.shrine_spot(idx.spawn_transform(id), float(prof.capsule_radius_m)).origin
		await _place(w, Vector2(at.x, at.z))
		await step_ticks(2)
		var y := w.height_at(at)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.transform = Transform3D(Basis(), Vector3(at.x, y + cap.height * 0.5 + 0.3, at.z))
		q.collision_mask = PlayerGrowth.CLEARANCE_MASK & ~HitQueryAdapter.LAYER_ACTORS
		q.exclude = [p.get_rid()]
		checked += 1
		var hits := p.get_world_3d().direct_space_state.intersect_shape(q, 4)
		if not hits.is_empty():
			tight.append(id)
			var names := []
			for h: Dictionary in hits:
				var o := h.collider as Node
				names.append(str(o.get_path()) if o != null else "?")
			print("    TIGHT %s at %s (%s): %s" % [id, at, str(idx.checkpoint(id).get("kind", "")), names])
	print("    test_e4_world: %d checkpoints a stage-10 giant may wake at, tight: %s" % [checked, tight])
	assert_true(checked >= 20, "the world's checkpoints (%d)" % checked)
	assert_eq(tight, [], "a stage-10 giant fits at every checkpoint whose max_stage lets it wake there")
