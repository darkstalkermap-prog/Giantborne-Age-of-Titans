extends IntegrationSuite
## F1 (decisions F1-2, F1-3): the Worldbreaker in his test arena (scenes/test/worldbreaker_test.tscn) - his scene and
## record, crouched asleep until a blow (or his territory) wakes him and his intro first; every blow of his telegraphed
## on the ground (Hammerfall's line, the Backhand's cone, the Stamp's ring, the Heave's and the Grasp's circles, the Last
## Chain's line, Rupture's circles along its line); his phases (his wrath, the Sundering: the breaststone off) and his
## fall (his loot, the defeated flag); and his look in play: his own body (nothing of the Stormcaller's drawn), every clip
## his own, the last chain hanging from his wrist, his heart shown bare, his boulders drawn where the sim lays them, his
## fall onto his knees and hands.

const ARENA := "res://scenes/test/worldbreaker_test.tscn"

var level: Node3D = null
var telegraphs: Array = []
var counts := {}


func before_each() -> void:
	await super()
	counts.clear()
	telegraphs.clear()
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()
	Events.loot_awarded.connect(_on_loot_count)
	Events.telegraph_started.connect(_on_telegraph)


func after_each() -> void:
	for sig: Signal in [Events.loot_awarded, Events.telegraph_started]:
		for c: Dictionary in sig.get_connections():
			if (c.callable as Callable).get_object() == self:
				sig.disconnect(c.callable)
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()
	PersonRig.reset_for_tests()
	await super()


func _on_loot_count(_t: int, _w: String, item: String, c: int, _r: String) -> void:
	counts[item] = int(counts.get(item, 0)) + c


func _on_telegraph(t: int, key: String, action_id: String, _target: String, shape: String, origin: Vector3,
		_yaw: float, _radius: float, _length: float, duration: float) -> void:
	telegraphs.append([t, key, action_id, shape, origin, duration])


func _load(stage := 10, layers := false) -> Dictionary:
	if layers:
		PersonRig.enable_for_tests()
	level = (load(ARENA) as PackedScene).instantiate() as Node3D
	level.set("stage", 0)
	world.add_child(level)
	var p := level.get_node("Player") as GiantPlayer
	p.router.use_injection = true
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	TitanDuel.prepare(p, stage)
	var t := level.get_node("Worldbreaker") as WorldbreakerEnemy
	return {"player": p, "titan": t}


func _blow(p: GiantPlayer, t: TitanEnemy, region: String, power: float) -> void:
	var e := HitEvent.new()
	e.tick = Sim.tick
	e.instance_id = Sim.new_instance_id()
	e.attacker_id = p.entity.entity_id
	e.target_id = t.entity_id
	e.action_id = "ability.light_1"
	e.power = power
	e.damage_split = {"physical": 1.0}
	e.category = "melee"
	e.region = region
	e.attacker_position = p.global_position
	e.hit_point = t.global_position + Vector3.UP * 20.0
	Sim.queue_hit(e)
	await step_ticks(2)


func _strike(t: WorldbreakerEnemy, p: GiantPlayer, action_id: String, max_ticks := 500) -> void:
	if t.controller.action != null:
		t.controller.call("_finish_action", true)
	t.brain.target_id = p.entity.entity_id
	t.controller.force_action(GameData.get_action(action_id))
	var guard := 0
	while t.controller.action != null and guard < max_ticks:
		await step_ticks(1)
		guard += 1
	await step_ticks(120)


func test_his_scene_his_sleep_and_his_intro() -> void:
	var s := await _load()
	var t: WorldbreakerEnemy = s.titan
	var p: GiantPlayer = s.player
	assert_eq(str(t.entity.definition_id), "enemy.worldbreaker", "the Worldbreaker")
	assert_true(t.get_node("Visual") is WorldbreakerRig, "his rig")
	assert_true(t.get_node("Hurtboxes").get_child_count() >= 12, "his plates', heart's and body's hurtboxes")
	assert_true(t.get_node_or_null("Anchors/PlateHeart") != null, "the heart's lock anchor")
	assert_true(t.dormant, "crouched asleep")
	await _blow(p, t, "shin_l", 10.0)
	await step_ticks(4)
	assert_false(t.dormant, "a blow wakes him")
	assert_eq(t.controller.action_id(), "ability.worldbreaker_wake", "his intro first")


func test_every_blow_of_his_is_telegraphed() -> void:
	var s := await _load()
	var t: WorldbreakerEnemy = s.titan
	var p: GiantPlayer = s.player
	t.wake("test")
	await step_ticks(340)
	t.ai_enabled = false
	for pair: Array in [["ability.worldbreaker_hammer", "line"], ["ability.worldbreaker_backhand", "cone"],
			["ability.worldbreaker_stomp", "circle"], ["ability.worldbreaker_heave", "circle"],
			["ability.worldbreaker_cast", "line"]]:
		telegraphs.clear()
		if p.fetter != null:
			p.fetter.release_all("death")
		await _strike(t, p, str(pair[0]))
		var shown := telegraphs.filter(func(x: Array) -> bool: return str(x[2]) == str(pair[0]))
		assert_false(shown.is_empty(), "%s telegraphed" % pair[0])
		if not shown.is_empty():
			assert_eq(str(shown[0][3]), str(pair[1]), "%s: a %s on the ground" % [pair[0], pair[1]])
			# F2: every warning at least 1.25 s (the readable floor the finale's balance keeps)
			assert_true(float(shown[0][5]) >= 1.25 - 1e-3, "%s: warned %.2f s ahead" % [pair[0], float(shown[0][5])])
	# the Grasp: for a chained giant - its circle at the giant's feet
	telegraphs.clear()
	p.fetter.bind(t.entity_id, "hook")
	t._haul_due = false
	await _strike(t, p, "ability.worldbreaker_grasp")
	var grasp := telegraphs.filter(func(x: Array) -> bool: return str(x[2]) == "ability.worldbreaker_grasp")
	assert_false(grasp.is_empty(), "the Grasp telegraphed")
	if not grasp.is_empty():
		assert_eq(str(grasp[0][3]), "circle", "a circle")
		assert_true(float(grasp[0][5]) >= 2.0, "warned %.1f s ahead (time to heave or tear free)" % float(grasp[0][5]))
	p.fetter.release_all("death")
	telegraphs.clear()
	t.ai_enabled = true   # (Rupture's bursts are his brain's hazards: they burst while his AI runs)
	await _strike(t, p, "ability.worldbreaker_rupture")
	var bursts := telegraphs.filter(func(x: Array) -> bool: return str(x[2]) == "ability.worldbreaker_rupture_strike")
	assert_eq(bursts.size(), 7, "Rupture: seven circles along its line")
	if not bursts.is_empty():
		assert_true(float(bursts[0][5]) >= 1.9, "each warned 2.0 s before it bursts (G2: 1.6)")


## G2 (decision G2-3): the ground splits under a giant once - standing where two of Rupture's bursts reach it, it is struck
## by one of them, not both.
func test_rupture_strikes_a_giant_once() -> void:
	var s := await _load()
	var t: WorldbreakerEnemy = s.titan
	var p: GiantPlayer = s.player
	t.wake("test")
	await step_ticks(340)
	t.ai_enabled = false
	var fwd := -t.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	# between the third and the fourth burst (24 m out, every 14.7 m): 61 m before him
	p.global_position = t.global_position + fwd * 61.0 + Vector3.UP * 0.5
	await step_ticks(30)
	var r := float(GameData.get_action("ability.worldbreaker_rupture_strike").param("arena_hazard", {}).get("radius_m",
		GameData.get_action("ability.worldbreaker_rupture_strike").radius_m))
	var cap := float(p.profile.get("capsule_radius_m", 3.0))
	var flat := Vector2(p.global_position.x - t.global_position.x, p.global_position.z - t.global_position.z).length()
	var reach := 0
	for i in 7:
		if absf(flat - (24.0 + 14.7 * i)) < r + cap:
			reach += 1
	assert_true(reach >= 2, "two bursts' circles reach its body (%d)" % reach)
	hits.clear()
	t.ai_enabled = true
	await _strike(t, p, "ability.worldbreaker_rupture")
	await step_ticks(240)
	var struck := 0
	for h in hits:
		if h.event.target_id == p.entity.entity_id and h.event.action_id == "ability.worldbreaker_rupture_strike" \
				and h.outcome == HitResult.Outcome.HIT:
			struck += 1
	assert_eq(struck, 1, "struck once by the line (%d)" % struck)


func test_his_phases_and_his_fall() -> void:
	var s := await _load()
	var t: WorldbreakerEnemy = s.titan
	var p: GiantPlayer = s.player
	t.wake("test")
	await step_ticks(340)
	var pools := t.entity.combatant.pools
	pools.health = pools.health_max * 0.55
	await _blow(p, t, "torso", 1.0)
	await TestWait.until(self, func() -> bool: return t.brain.boss_phase() >= 2, 600)
	assert_true(t.brain.boss_phase() >= 2, "his second phase at 60 %")
	pools.health = pools.health_max * 0.25
	await _blow(p, t, "torso", 1.0)
	await TestWait.until(self, func() -> bool: return t.sundered, 900)
	await step_ticks(2)
	assert_true(t.sundered, "his last phase: the Sundering")
	assert_true(t.heart_open, "his heart bare")
	pools.health = 1.0
	await _blow(p, t, "heart", 99999.0)
	await step_ticks(10)
	assert_false(t.entity.is_alive(), "his heart struck: he falls")
	assert_true(int(counts.get("item.titan_iron", 0)) >= 6, "the old kings' iron off him (%d)" % int(counts.get("item.titan_iron", 0)))


func test_his_look_in_play() -> void:
	var s := await _load(10, true)
	var t: WorldbreakerEnemy = s.titan
	var p: GiantPlayer = s.player
	var rig := t.get_node("Visual") as WorldbreakerRig
	await step_ticks(10)
	assert_true(rig.has_model(), "his model is drawn")
	var m := rig.wb_model()
	# F3: his modelled body (worldbreaker.glb), nothing of the Stormcaller's
	assert_true(m.hide != null and m.hide.visible and m.hide.skin != null, "his own hide, skinned")
	assert_eq(m.model.scene_file_path, "res://assets/creatures/worldbreaker.glb", "the modelled body")
	assert_true(m.skeleton.find_bone("index_01_l") >= 0 and m.skeleton.find_bone("thumb_03_r") >= 0, "his finger bones")
	assert_true(m.triangle_count > 20000 and m.triangle_count < 80000, "his body's triangles (%d)" % m.triangle_count)
	for piece: String in ["crown", "mantle_l", "mantle_r", "breaststone", "shackle_l", "shackle_r"]:
		assert_true(m.piece(piece) != null and m.piece(piece).visible, "his %s" % piece)
	for c: String in WorldbreakerClips.clips():
		assert_true(WorldbreakerClips.has(m, c), "his own %s" % c)
	assert_false(m.player.has_animation_library(HollowClips.LIBRARY), "none of the Hollow Titan's clips")
	assert_eq(rig.current_clip(), "dormant", "crouched asleep")
	assert_true(rig.chain_links > 6, "the last chain hanging from his wrist (%d links)" % rig.chain_links)
	assert_false(m.piece("heart").visible, "his heart dark under the breaststone")
	t.wake("test")
	await step_ticks(340)
	t.ai_enabled = false
	t.break_plate("breaststone")
	await step_ticks(30)
	assert_false(m.piece("breaststone").visible, "the breaststone is off him")
	assert_true(m.piece("heart").visible and m.heart_light.visible, "his heart bare and burning")
	var id := t.land_boulder(t.global_position + Vector3(0, 0, 50))
	await step_ticks(10)
	assert_true(rig.boulders_drawn.has(id), "his boulder drawn where it lies")
	var node := rig.boulders_drawn[id] as Node3D
	var sim_at: Vector3 = t.boulders[id].p
	assert_true(Vector2(node.global_position.x - sim_at.x, node.global_position.z - sim_at.z).length() < 2.0,
		"where the sim lays it")
	t.entity.combatant.pools.health = 1.0
	await _blow(p, t, "heart", 99999.0)
	await step_ticks(int(4.6 * 60.0))
	assert_eq(rig.current_clip(), "death", "his fall")
	assert_true(m.life < 0.5, "the light going out of him")
	assert_true(rig.boulders_drawn.is_empty(), "his boulders gone with him")
