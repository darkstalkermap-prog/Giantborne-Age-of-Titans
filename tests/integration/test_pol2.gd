extends IntegrationSuite
## POL2 (docs/systems/POL2.md): the feats' polish and the titans' wake.
##   * Camp Stomp grows with the giant: more pieces, spread wider, stone watch posts that walking into does not wreck,
##     a par; each size keeps its own best.
##   * Roar Rout: a roar of the giant's scatters the raider patrols it reaches (score), the roar is ready again soon and
##     costs no essence while it runs, a scattered patrol forms again; the same start / result / best flow.
##   * The meal: the ring grows with the giant and the sheep he will eat glows.
##   * Felled trees grow back out of sight (the setting "Felled trees grow back"); a Tree Toppler stone's wood stands
##     again when the stone is ready.
##   * Hard per titan: a titan's record may tune Hard for him (hard_damage_taken_mult, hard_blow_mult).
##   * The titans' warm models are kept for their first spawn (TitanWarmUp.take_model).

const HUD_PATH := "res://ui/hud/feat_hud.gd"
const TREE_Z := -9.0
const BASTION := "res://scenes/enemies/bastion.tscn"
const KING := "res://scenes/enemies/ogre_king.tscn"
const STONEBACK := "res://scenes/enemies/stoneback.tscn"

var felled: Array = []


func before_each() -> void:
	await super()
	felled.clear()
	Events.tree_felled.connect(_on_felled)
	_clear_bests()


func after_each() -> void:
	if Events.tree_felled.is_connected(_on_felled):
		Events.tree_felled.disconnect(_on_felled)
	Settings.values = Settings.DEFAULTS.duplicate(true)
	Difficulty.reset()
	GiantFeat.active = null
	_clear_bests()
	PersonRig.reset_for_tests()
	await super()


func _on_felled(tick: int, holder: String, key: String, at: Vector3, dir: Vector3, height: float) -> void:
	felled.append([tick, holder, key, at, dir, height])


func _clear_bests() -> void:
	for k: String in WorldState.flags.keys():
		if str(k).begins_with(GiantFeat.FLAG_PREFIX + "test."):
			WorldState.flags.erase(k)


func _feat(kind: String, at: Vector3, id := "test.feat") -> GiantFeat:
	var f := GiantFeat.new()
	f.site_id = id
	f.kind = kind
	f.display_name = "A test feat"
	add_child(f)
	f.global_position = at
	return f


static func _profile(stage: int) -> Dictionary:
	for rec: Dictionary in GameData.records_of_type("growth_profile"):
		if int(rec.get("stage", 0)) == stage:
			return rec
	return {}


func _giant(stage: int) -> GiantPlayer:
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	if stage > 1:
		p.set_profile(_profile(stage))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 40)
	await step_ticks(2)
	return p


# --------------------------------------------------------------------------- Camp Stomp grows with him

func test_the_camp_grows_with_the_giant() -> void:
	assert_eq(GiantFeat.camp_tier_for(1), 0, "stage 1: the small camp")
	assert_eq(GiantFeat.camp_tier_for(3), 1, "stage 3: the raiders' camp")
	assert_eq(GiantFeat.camp_tier_for(9), 2, "stage 9: the great war camp")
	assert_eq(GiantFeat.best_key("a.camp", "camp", 1), "a.camp", "the small camp keeps FEATS1's best")
	assert_eq(GiantFeat.best_key("a.camp", "camp", 6), "a.camp.t3", "a bigger camp its own")
	assert_eq(GiantFeat.best_key("a.towers", "boulders", 6), "a.towers", "one best for the other kinds")
	var p := await _giant(1)
	var f := _feat("camp", Vector3(0, 0, -2))
	await step_ticks(2)
	assert_eq(f.pieces_total(), 8, "the small camp: eight pieces")
	var small_reach := _reach(f)
	assert_true(p.growth.debug_set_stage(6).ok, "stage 6")
	assert_true(f.start(p), "starts")
	var tier: Dictionary = GiantFeat.CAMP_TIERS[2]
	assert_eq(f.pieces_total(), 8 + int(tier.extra), "a bigger camp: %d pieces" % f.pieces_total())
	var tough: Array = []
	for t: Dictionary in f._targets:
		if bool(t.get("tough", false)):
			tough.append(t)
	assert_eq(tough.size(), int(tier.tough), "stone watch posts")
	assert_true(_reach(f) > small_reach * 1.8, "spread wider (%.1f m against %.1f m)" % [_reach(f), small_reach])
	assert_near(f.time_s(), float(tier.time_s), 0.01, "the tier's time")
	# walking into a watch post does not wreck it; walking into the rest does
	p.global_position = ((tough[0] as Dictionary).node as Node3D).global_position + Vector3(0, 0.05, 0)
	await step_ticks(3)
	assert_eq(int((tough[0] as Dictionary).state), 0, "a watch post stands a giant walking into it")
	for t: Dictionary in f._targets:
		if not bool(t.get("tough", false)):
			p.global_position = (t.node as Node3D).global_position + Vector3(0, 0.05, 0)
			await step_ticks(2)
	assert_eq(f.pieces_left(), tough.size(), "only the posts left")
	# a stomp's circle brings them down
	for t: Dictionary in tough:
		Events.area_pulse.emit(Sim.tick, p.entity.entity_id, "ability.heavy_footfall", (t.node as Node3D).global_position, 4.0)
	await step_ticks(2)
	assert_false(f.running, "all smashed: it ends")
	var r := GiantFeat.last_result
	assert_true(bool(r.counted) and bool(r.new_best), "a score and a best: %s" % str(r))
	assert_true(bool(r.under_par), "under par (%.1f s, par %d s)" % [float(r.score), int(r.par_s)])
	assert_eq(int(r.xp), int(round(int(GiantFeat.reward_for("camp", 6, true).xp) * GiantFeat.PAR_XP_MULT)),
		"under par: half again the XP")
	assert_true(GiantFeat.result_lines(r)[2].contains("UNDER PAR!"), "the card says so: %s" % str(GiantFeat.result_lines(r)))
	assert_true(GiantFeat.best_of("test.feat.t3", WorldState.flags) > 0.0, "kept as the great war camp's best")
	assert_true(GiantFeat.best_of("test.feat", WorldState.flags) < 0.0, "the small camp's best untouched")
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


## The farthest camp piece from the feat's stone (m, flat).
func _reach(f: GiantFeat) -> float:
	var out := 0.0
	for t: Dictionary in f._targets:
		var at := (t.node as Node3D).position
		out = maxf(out, Vector2(at.x - 0.5, at.z + 10.0).length())
	return out


# --------------------------------------------------------------------------- Roar Rout

func test_roar_rout_scatters_the_patrols_a_roar_reaches() -> void:
	assert_true(GiantFeat.KINDS.has("roar"), "a fourth kind")
	var sites := 0
	for s: Dictionary in GiantFeat.all_sites():
		if str(s.kind) == "roar":
			sites += 1
	assert_true(sites >= 2, "placed (%d)" % sites)
	var p := await _giant(2)
	var f := _feat("roar", Vector3(0, 0, -3), "test.roar")
	var hud: Variant = (load(HUD_PATH) as GDScript).new()
	add_child(hud)
	await step_ticks(2)
	p.known_abilities.erase("ability.thunder_roar")
	assert_true(f.blocked_reason(p).contains("Thunder Roar"), "needs the roar: %s" % f.blocked_reason(p))
	p.known_abilities.append("ability.thunder_roar")
	assert_eq(f.blocked_reason(p), "", "then it may start")
	f.interact(p)
	assert_true(f.running, "E starts it")
	await get_tree().process_frame
	assert_true(hud.visible_text().contains("Roar to scatter the raider patrols!"), "its line: %s" % hud.visible_text())
	assert_eq(f.pieces_total(), 5, "five patrols")
	var t0: Dictionary = f._targets[0]
	var at := (t0.node as Node3D).global_position
	var pools := p.entity.combatant.pools
	Events.ability_effect.emit(Sim.tick, "someone_else", "ability.thunder_roar", "roar", at, 9.0, 0.0, 360.0)
	assert_eq(int(f.score), 0, "another's roar does not count")
	Events.ability_effect.emit(Sim.tick, p.entity.entity_id, "ability.thunder_roar", "roar", f.global_position
		+ Vector3(0, 0, 40), 6.0, 0.0, 360.0)
	assert_eq(int(f.score), 0, "a roar out of reach does not either")
	pools.essence = 50.0
	var west := (at - f.global_position)
	west.y = 0.0
	Events.ability_effect.emit(Sim.tick, p.entity.entity_id, "ability.thunder_roar", "roar", at + west.normalized() * 6.0,
		6.0, 0.0, 360.0)
	assert_eq(int(f.score), 1, "his roar scatters the patrol it reaches")
	assert_eq(int(t0.state), 1, "it runs")
	assert_eq(f.counter_text(), "Patrols 1", "the counter")
	assert_near(pools.essence, 75.0, 0.01, "the roar's essence given back")
	assert_true(p.controller.cooldowns.remaining_s("ability.thunder_roar", Sim.tick) <= GiantFeat.FAST_ROAR_S + 0.01,
		"the next roar is ready soon")
	var fig := (t0.figures as Array)[0] as Node3D
	var home: Vector3 = (t0.homes as Array)[0]
	await step_ticks(int(GiantFeat.FLEE_S * 0.8 * Sim.TICK_RATE))
	assert_true(fig.position.distance_to(home) > 3.0, "the raiders run off (%.1f m)" % fig.position.distance_to(home))
	await step_ticks(int((GiantFeat.FLEE_S * 0.2 + 0.5) * Sim.TICK_RATE))
	assert_false(fig.visible, "and are gone")
	await step_ticks(int(GiantFeat.REFORM_S * Sim.TICK_RATE) + 4)
	assert_eq(int(t0.state), 0, "the patrol forms again at its post")
	assert_true(fig.visible and fig.position.is_equal_approx(home), "where it stood")
	var r := f.finish(true)
	assert_true(bool(r.counted) and bool(r.new_best) and str(r.score_text) == "1 patrol", "its score: %s" % str(r))
	assert_eq(GiantFeat.best_of("test.roar", WorldState.flags), 1.0, "kept")
	await get_tree().process_frame
	assert_true(hud.card_text().contains("ROAR ROUT"), "the result card: %s" % hud.card_text())
	var page := FeatsPage.new()
	page.setup(null, p)
	add_child(page)
	page.refresh()
	var text := "\n".join(page.lines())
	assert_true(text.contains("Roar Rout") and text.contains("Roar to scatter the raider patrols!"), "on the Feats page")
	page.queue_free()
	hud.queue_free()
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


# --------------------------------------------------------------------------- the meal

func test_the_meal_glows_and_its_ring_grows_with_the_giant() -> void:
	var p := spawn_player(Vector3(0, 0.05, 1))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	assert_near(FoodSource.ring_size(p), 1.0, 0.001, "stage 1: the ring as it was")
	var f := FoodSource.new()
	f.kind = FoodSource.KIND_FLOCK
	add_child(f)
	f.global_position = Vector3(0, 0, -2)
	p.entity.combatant.pools.health = p.entity.combatant.pools.health_max * 0.5
	p.interact.refresh()
	await step_ticks(2)
	if p.interact.current_candidate().get("node") != f:
		fail("the flock is the prompt: %s" % str(p.interact.current_candidate()))
		return
	var i := f.marked_index()
	assert_true(i >= 0, "ringed")
	var part := f._parts[i] as Node3D
	assert_eq(f.glowing_part(), part, "the ringed sheep glows")
	var lit := 0
	for mi: Node in part.get_children():
		if mi is MeshInstance3D and (mi as MeshInstance3D).material_overlay != null:
			lit += 1
	assert_eq(lit, part.get_child_count(), "every shape of it")
	assert_true(p.growth.debug_set_stage(6).ok, "stage 6")
	var big := FoodSource.ring_size(p)
	assert_true(big > 3.0 and big <= FoodSource.RING_MAX, "a stage-6 giant's ring is bigger (%.2f)" % big)
	assert_true(f.eat(p), "eaten")
	await step_ticks(3)
	assert_true(f.glowing_part() != part, "the eaten one glows no more")
	for mi: Node in part.get_children():
		if mi is MeshInstance3D:
			assert_true((mi as MeshInstance3D).material_overlay == null, "its glow taken off")
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


# --------------------------------------------------------------------------- trees grow back

func _tree(at: Vector3, height: float) -> Dictionary:
	var root := Node3D.new()
	root.name = "TreeRoot"
	world.add_child(root)
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = HitQueryAdapter.LAYER_WORLD
	body.collision_mask = 0
	root.add_child(body)
	var cs := CollisionShape3D.new()
	cs.name = "Tree000"
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.5
	cyl.height = height * 0.6
	cs.shape = cyl
	cs.position = at + Vector3.UP * cyl.height * 0.5
	body.add_child(cs)
	var scenery := Node3D.new()
	scenery.name = "Scenery"
	root.add_child(scenery)
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 2.0
	cone.height = height
	mm.mesh = cone
	mm.instance_count = 1
	var o := at + Vector3.UP * height * 0.5
	mm.buffer = PackedFloat32Array([1, 0, 0, o.x, 0, 1, 0, o.y, 0, 0, 1, o.z])
	mmi.multimesh = mm
	scenery.add_child(mmi)
	return {"root": root, "shape": cs, "mmi": mmi}


func _fell_one(p: GiantPlayer) -> Dictionary:
	var t := _tree(Vector3(0.6, 0, TREE_Z), 11.0)
	p.router.set_injected_move(Vector2(0, 1))
	await step_ticks(150)
	p.router.set_injected_move(Vector2.ZERO)
	await step_ticks(2)
	return t


func test_felled_trees_grow_back_out_of_sight() -> void:
	assert_true(bool(Settings.DEFAULTS[PlayerTrees.REGROW_SETTING]), "on by default")
	var p := await _giant(5)
	var t := await _fell_one(p)
	assert_eq(felled.size(), 1, "felled")
	var mmi := t.mmi as MultiMeshInstance3D
	var cs := t.shape as CollisionShape3D
	assert_true(PlayerTrees.instance_hidden(mmi.multimesh, 0) and cs.disabled, "down")
	assert_eq(p.trees.felled_waiting(), 1, "waiting to grow back")
	# not before its time, nor while he stands by it
	await step_ticks(PlayerTrees.REGROW_CHECK_TICKS + 1)
	assert_true(PlayerTrees.instance_hidden(mmi.multimesh, 0), "not before its time")
	(p.trees._felled[0] as Dictionary).due = Sim.tick
	await step_ticks(PlayerTrees.REGROW_CHECK_TICKS + 1)
	assert_true(PlayerTrees.instance_hidden(mmi.multimesh, 0) and cs.disabled, "not while he stands by it")
	# he walks off, away from it: out of sight it grows back, its trunk solid again
	p.global_position = Vector3(0, 0.05, 60.0)
	p.rotation.y = PI   # (facing +z: the tree behind him)
	if p.camera_rig != null:
		p.camera_rig.yaw = PI
	await step_ticks(PlayerTrees.REGROW_CHECK_TICKS + 1)
	var cam := get_viewport().get_camera_3d()
	assert_true(cam == null or not cam.is_position_in_frustum(Vector3(0.6, 2.0, TREE_Z)), "the tree out of sight")
	assert_eq(p.trees.regrown_count, 1, "grown back")
	assert_false(cs.disabled, "its trunk solid again")
	await step_ticks(int(PlayerTrees.GROW_S * Sim.TICK_RATE) + 2)
	var x := PlayerTrees.instance_transform(mmi.multimesh, 0)
	assert_false(PlayerTrees.instance_hidden(mmi.multimesh, 0), "drawn again")
	assert_true(x.basis.is_equal_approx(Basis()) and x.origin.is_equal_approx(Vector3(0.6, 5.5, TREE_Z)),
		"as it stood (%s)" % str(x))
	assert_eq(p.trees.felled_waiting(), 0, "nothing waiting")
	p.queue_free()
	await step_ticks(2)


func test_with_the_setting_off_they_stay_down_and_a_tree_toppler_hastens_its_wood() -> void:
	var p := await _giant(5)
	var t := await _fell_one(p)
	assert_eq(felled.size(), 1, "felled")
	Settings.set_value(PlayerTrees.REGROW_SETTING, false, false)
	(p.trees._felled[0] as Dictionary).due = Sim.tick
	p.global_position = Vector3(0, 0.05, 60.0)
	await step_ticks(PlayerTrees.REGROW_CHECK_TICKS + 1)
	assert_true(PlayerTrees.instance_hidden((t.mmi as MultiMeshInstance3D).multimesh, 0), "off: it stays down")
	Settings.set_value(PlayerTrees.REGROW_SETTING, true, false)
	(p.trees._felled[0] as Dictionary).due = Sim.tick + 100000
	# a Tree Toppler run there: its wood stands again when the stone is ready, in view or not
	p.global_position = Vector3(0, 0.05, 0)
	var f := _feat("trees", Vector3(0, 0, -3), "test.trees")
	await step_ticks(2)
	assert_true(f.start(p), "starts")
	Events.tree_felled.emit(Sim.tick, p.entity.entity_id, "t1", Vector3(10, 0, 0), Vector3.RIGHT, 9.0)
	f.finish(true)
	var w: Dictionary = p.trees._felled[0]
	assert_true(bool(w.hastened) and int(w.due) <= Sim.tick + int(GiantFeat.COOLDOWN_S * Sim.TICK_RATE),
		"hastened to the stone's rest: %s" % str(w.due))
	p.global_position = Vector3(30, 0.05, 0)   # (clear of its trunk, the tree in view)
	await step_ticks(int(GiantFeat.COOLDOWN_S * Sim.TICK_RATE) + PlayerTrees.REGROW_CHECK_TICKS + 2)
	assert_false((t.shape as CollisionShape3D).disabled, "the wood stands again for the next try")
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


# --------------------------------------------------------------------------- Hard per titan

func test_hard_is_tuned_per_titan_from_his_record() -> void:
	assert_near(float(GameData.get_record("enemy.bastion").get("hard_blow_mult", 1.0)), 0.8, 1e-6, "the Broken Warden's")
	var bastion := TestSpawn.enemy(world, BASTION, Vector3(0, 0.05, -30), "test.pol2.bastion", false)
	var king := TestSpawn.enemy(world, KING, Vector3(30, 0.05, -30), "test.pol2.king", false)
	assert_near(Difficulty.titan_hard_scale(king), Difficulty.HARD_TITAN_SCALE, 1e-6, "the King: BAL1's 0.9")
	assert_near(Difficulty.titan_hard_blows(king), 1.0, 1e-6, "and his blows as Hard makes them")
	Settings.set_value(Difficulty.SETTING, Difficulty.HARD, false)
	await step_ticks(Difficulty.KEEP_TICKS + 2)
	var bc := bastion.entity.combatant
	assert_near(bc.damage_taken_mult(), 1.0, 1e-6, "the Warden on Hard: no extra health (his record)")
	assert_true(bc.statuses.has(Difficulty.HARD_BLOWS_STATUS), "his blows' status")
	assert_near(bc.modifier("outgoing_damage_mult"), 0.8, 1e-6, "his blows x0.8 before the giant's x1.4")
	assert_near(king.entity.combatant.damage_taken_mult(), 0.9, 1e-6, "the King x0.9 as BAL1 set")
	assert_false(king.entity.combatant.statuses.has(Difficulty.HARD_BLOWS_STATUS), "no blows status without a record")
	Settings.set_value(Difficulty.SETTING, Difficulty.NORMAL, false)
	await step_ticks(Difficulty.KEEP_TICKS + 2)
	assert_false(bc.statuses.has(Difficulty.HARD_BLOWS_STATUS) or bc.statuses.has(Difficulty.HARD_TITAN_STATUS),
		"Normal: both off")
	assert_near(bc.modifier("outgoing_damage_mult"), 1.0, 1e-6, "Normal as recorded")


# --------------------------------------------------------------------------- the titans' warm models

func test_a_titan_takes_the_warm_model_the_warm_up_kept() -> void:
	PersonRig.enable_for_tests()
	var level := Node3D.new()
	level.name = "PoolLevel"
	world.add_child(level)
	var w := TitanWarmUp.new()
	w._level = level
	level.add_child(w)
	var m := w._build(STONEBACK)
	assert_true(m != null, "the warm-up builds his model")
	if m == null:
		return
	w.drawing[STONEBACK] = m
	w._done()
	var key := str(TitanWarmUp.MODELS[STONEBACK])
	assert_true(TitanWarmUp.pooled().has(key), "kept, not freed")
	assert_true(m.get_parent() != null and m.get_parent().name == TitanWarmUp.POOL_NODE and not m.is_visible_in_tree(),
		"parked hidden under the level")
	assert_true(m.scale.is_equal_approx(Vector3.ONE), "at its own size again")
	var t := TestSpawn.enemy(level, STONEBACK, Vector3(0, 0.05, -40), "test.pol2.stoneback", false)
	await step_ticks(2)
	var rig := t.get_node_or_null("Visual") as TitanRig
	assert_true(rig != null and rig.model == m, "his rig took the kept model, not a new one")
	assert_true(m.is_visible_in_tree() or not t.is_visible_in_tree(), "drawn with him")
	assert_false(TitanWarmUp.pooled().has(key), "taken once")
	var fresh := TitanWarmUp.take_model(StonebackRig)
	assert_true(fresh != m and fresh != null, "the next one is built anew")
	fresh.free()
	level.queue_free()
	await step_ticks(2)
