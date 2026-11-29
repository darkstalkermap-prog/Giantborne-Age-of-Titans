extends IntegrationSuite
## F2 (decision F2-2): pulled down onto his knee, the Worldbreaker's breast is what a stage-10 giant's heavy blows reach.
## F1 left a heavy at his lowered breast landing on his head (FOLLOWUPS "From F1"): the campaign's stage-10 weapons carry
## a perk, and a perk's sweep (AttackRunner._p31_run_weapon_arc) struck the first box it touched instead of the region the
## lock aims at (HitFactory.pick_titan_regions, as every other sweep). A heavy swung at his breaststone from where a
## giant stands to strike him (before him and a little to either side, at the distances the duels fight from) lands on
## the breaststone - or on his bare heart once it is off - not on his head.

const WB := "res://scenes/enemies/worldbreaker.tscn"
## Where the giant stands to strike him while he kneels: [distance from his middle, degrees round from his front].
## G1 (decision G1-1): he is 80 m now, so the spots are F2's carried up with him (4/3 of 30-38 m): his kneeling breast
## is that much farther before his middle.
const SPOTS := [[40.0, 0.0], [45.0, 0.0], [50.0, 0.0], [43.0, 25.0], [43.0, -25.0], [48.0, 40.0]]


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()


func after_each() -> void:
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()
	await super()


func _setup(spot: Array) -> Dictionary:
	var t := (load(WB) as PackedScene).instantiate() as WorldbreakerEnemy
	t.entity_id = "test.f2.worldbreaker"
	t.position = Vector3(0, 0.05, 0)
	t.ai_enabled = false
	world.add_child(t)
	await step_ticks(2)
	t.dormant = false
	t.rotation.y = PI    # (he faces +Z)
	t.facing_yaw = PI
	var yaw := PI + deg_to_rad(float(spot[1]))
	var at := Vector3(-sin(yaw), 0.0, -cos(yaw)) * float(spot[0]) + Vector3(0, 0.05, 0)
	var p := spawn_player(at, 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	TitanDuel.prepare(p, 10)
	p.router.use_injection = true
	await step_ticks(2)
	return {"t": t, "p": p}


func _face(p: GiantPlayer, to: Vector3) -> void:
	var d := to - p.global_position
	d.y = 0.0
	p.facing_yaw = atan2(-d.x, -d.z)
	p.rotation.y = p.facing_yaw
	p.camera_rig.yaw = p.facing_yaw


## Down on his knee (a fetter's topple), the giant locked on `plate`; one heavy; the regions it struck.
func _heavy_at(spot: Array, plate: String, bare := false) -> Array:
	var s := await _setup(spot)
	var t: WorldbreakerEnemy = s.t
	var p: GiantPlayer = s.p
	if bare:
		t.break_plate("breaststone")
	assert_true(t.knock_down("shackle_l"), "down on his knee")
	await TestWait.until(self, func() -> bool: return t.down_elapsed_s() > float(t.topple.kneel_s) + 0.3, 400)
	_face(p, t.global_position)
	p.targeting.try_lock()
	t.lock_choice = plate
	await step_ticks(20)
	hits.clear()
	p.entity.combatant.pools.stamina = p.entity.combatant.pools.stamina_max
	p.router.inject_edge(&"heavy")
	await step_ticks(150)
	var out := []
	for r in hits:
		if r.event.target_id == t.entity_id and r.event.attacker_id == p.entity.entity_id:
			out.append(r.event.region)
	p.queue_free()
	t.queue_free()
	await step_ticks(2)
	return out


func test_down_the_heavies_at_his_breast_strike_the_breaststone() -> void:
	var on_breast := 0
	var on_head := 0
	var report := []
	for spot: Array in SPOTS:
		var regions := await _heavy_at(spot, "breaststone")
		report.append("%s:%s" % [str(spot), str(regions)])
		if regions.has("chest"):
			on_breast += 1
		if regions.has("head"):
			on_head += 1
	print("F2_KNEEL breast ", report)
	assert_true(on_breast >= SPOTS.size() - 1, "the heavies at his breast strike it (%d of %d)" % [on_breast, SPOTS.size()])
	assert_eq(on_head, 0, "none lands on his head")


func test_down_the_heavies_at_his_bare_heart_strike_it() -> void:
	var on_heart := 0
	var report := []
	for spot: Array in SPOTS.slice(0, 3):
		var regions := await _heavy_at(spot, "heart", true)
		report.append("%s:%s" % [str(spot), str(regions)])
		if regions.has("heart"):
			on_heart += 1
	print("F2_KNEEL heart ", report)
	assert_true(on_heart >= 2, "his bare heart struck (%d of 3)" % on_heart)


## G1 (decision G1-1): standing, 80 m, nothing above his belly is in a stage-10 giant's reach - its heavies at him land
## on his shins, fetters, thighs or the stone hide of his belly (at its head's height), never his breast, his heart
## (bare or not), his shoulders, arms or head.
func test_standing_nothing_above_his_belly_is_in_reach() -> void:
	var high := 0
	var report := []
	for spot: Array in [[30.0, 0.0], [40.0, 0.0], [36.0, 30.0]]:
		var s := await _setup(spot)
		var t: WorldbreakerEnemy = s.t
		var p: GiantPlayer = s.p
		t.break_plate("breaststone")   # (his heart bare: still out of reach standing)
		await step_ticks(2)
		_face(p, t.global_position)
		p.targeting.try_lock()
		await step_ticks(20)
		hits.clear()
		p.entity.combatant.pools.stamina = p.entity.combatant.pools.stamina_max
		p.router.inject_edge(&"heavy")
		await step_ticks(150)
		var regions := []
		for r in hits:
			if r.event.target_id == t.entity_id and r.event.attacker_id == p.entity.entity_id:
				regions.append(r.event.region)
				if not (r.event.region in ["shin_l", "shin_r", "legs", "torso"]):
					high += 1
		report.append("%s:%s" % [str(spot), str(regions)])
		p.queue_free()
		t.queue_free()
		await step_ticks(2)
	print("G1_STANDING ", report)
	assert_eq(high, 0, "standing, only his legs and belly are struck (%s)" % str(report))
