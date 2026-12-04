extends IntegrationSuite
## W1 (the owner: "foot prints starting at stage 3 as a giant walks", "water making waves if a giant walks through
## water proportionate to depth"): GiantTrail lays a print on every footfall from stage 3 - the foot that came down,
## the sides alternating, longer with his height - on soft ground only, never in water; in water each leg sends out
## rings, wider and stronger the deeper he stands and the faster he goes, a footfall a stronger one, a deep footfall
## spray. The pools are capped (a ring buffer each), and the trail never touches the simulation.


static func _profile(stage: int) -> Dictionary:
	for rec: Dictionary in GameData.records_of_type("growth_profile"):
		if int(rec.get("stage", 0)) == stage:
			return rec
	return {}


func _giant(stage: int, at := Vector3(0, 0.05, 0)) -> GiantPlayer:
	var p := spawn_player(at, 0.0)
	p.set_profile(_profile(stage))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 40)
	await step_ticks(2)
	return p


func _walk(p: GiantPlayer, ticks: int) -> void:
	p.router.set_injected_move(Vector2(0, 1))
	await step_ticks(ticks)
	p.router.set_injected_move(Vector2.ZERO)


## A level's water as Valley builds it: a "Water_*" MultiMesh of planes, its surface `surface_y` m up.
func _pool(surface_y: float, size := 100.0) -> Node3D:
	var lv := Node3D.new()
	lv.name = "PoolLevel"
	world.add_child(lv)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Water_Pool"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	mm.mesh = plane
	mm.instance_count = 1
	mm.buffer = PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, surface_y, 0, 0, 1, 0])
	mmi.multimesh = mm
	lv.add_child(mmi)
	return lv


func test_a_giant_has_a_trail_and_it_costs_two_capped_multimeshes() -> void:
	var p := await _giant(3)
	assert_true(p.trail != null, "the giant carries his trail")
	assert_eq(p.trail.prints.multimesh.instance_count, GiantTrail.PRINT_CAP, "prints in a capped pool")
	assert_eq(p.trail.ripples.multimesh.instance_count, GiantTrail.RIPPLE_CAP, "rings in a capped pool")
	assert_false(p.trail.prints.visible, "nothing drawn before the first print")
	assert_false(p.trail.ripples.visible, "nor before the first ring")


func test_no_prints_below_stage_3() -> void:
	var p := await _giant(2)
	var before := p.rig.footfalls
	await _walk(p, 120)
	assert_true(p.rig.footfalls > before + 2, "he took steps (%d)" % (p.rig.footfalls - before))
	assert_eq(p.trail.prints_made, 0, "a stage-2 giant leaves no prints")


func test_a_stage_3_giant_leaves_alternating_prints_his_size() -> void:
	var p := await _giant(3)
	var sides: Array = []
	var before := p.rig.footfalls
	p.router.set_injected_move(Vector2(0, 1))
	for i in 180:
		await step_ticks(1)
		if p.trail.prints_made > sides.size():
			sides.append(int(p.trail.last_print.side))
	p.router.set_injected_move(Vector2.ZERO)
	var steps := p.rig.footfalls - before
	assert_true(p.trail.prints_made >= steps - 1 and p.trail.prints_made > 2,
		"a print a footfall (%d prints, %d steps)" % [p.trail.prints_made, steps])
	assert_true(sides.has(1) and sides.has(-1), "both feet print (%s)" % [sides])
	var lp: Dictionary = p.trail.last_print
	var h := float(_profile(3).height_m)
	assert_near(float(lp.length), GiantTrail.FOOT_LENGTH * h, 0.01, "as long as his foot")
	assert_near(float((lp.at as Vector3).y), 0.0, 0.05, "on the ground")
	assert_true((lp.normal as Vector3).y > 0.99, "lying on it")
	assert_true(absf((lp.at as Vector3).x - p.global_position.x) < 0.3 * h, "under him")
	assert_true(p.trail.prints.visible, "drawn")


func test_prints_grow_with_the_stage_and_the_pool_is_capped() -> void:
	var p := await _giant(7)
	await _walk(p, 240)
	assert_true(p.trail.prints_made >= 2, "the colossus prints too (%d)" % p.trail.prints_made)
	assert_near(float(p.trail.last_print.length), GiantTrail.FOOT_LENGTH * float(_profile(7).height_m), 0.05,
		"a print his size")
	assert_true(p.trail.prints.multimesh.visible_instance_count <= GiantTrail.PRINT_CAP, "never more than the cap")
	for i in GiantTrail.PRINT_CAP + 5:
		p.trail._footfall_at(1 if i % 2 == 0 else -1, p.global_position + Vector3(i * 0.1, 0, 0))
	assert_eq(p.trail.prints.multimesh.visible_instance_count, GiantTrail.PRINT_CAP, "the oldest go first")


func test_no_print_on_hard_ground() -> void:
	var p := await _giant(4)
	var src := GDScript.new()
	src.source_code = "extends Node3D\nfunc surface_at(_p: Vector3) -> String:\n\treturn \"hard\"\n"
	src.reload()
	var lv := Node3D.new()
	lv.set_script(src)
	world.add_child(lv)
	p.trail.level_override = lv
	await _walk(p, 90)
	assert_eq(p.trail.prints_made, 0, "stone, roads and floors take no print")
	assert_true(p.trail.prints_skipped > 0, "the footfalls were seen (%d)" % p.trail.prints_skipped)


func test_wading_rings_grow_with_the_depth() -> void:
	var results := {}
	for depth: float in [0.5, 3.0]:
		var p := await _giant(5)
		var lv := _pool(depth)
		p.trail.level_override = lv
		await step_ticks(90)   # standing still: slow, gentle rings
		assert_near(float(p.trail.leg_depth[0]), depth - p.global_position.y, 0.06, "the water at his leg (%.1f m)" % depth)
		var still := p.trail.rings_made
		assert_true(still >= 2 and still <= 6, "standing in %.1f m: a few slow rings (%d in 1.5 s)" % [depth, still])
		assert_true(p.trail.collars_made > 10, "and the water broken round his legs (%d)" % p.trail.collars_made)
		var still_strength := float(p.trail.last_ring.strength)
		var prints := p.trail.prints_made
		var widest := 0.0
		p.router.set_injected_move(Vector2(0, 1))
		for i in 90:
			await step_ticks(1)
			widest = maxf(widest, float(p.trail.last_ring.radius))
		p.router.set_injected_move(Vector2.ZERO)
		var moving := p.trail.rings_made - still
		assert_true(moving > still * 2, "walking: a wake of rings (%d in 1.5 s)" % moving)
		assert_eq(p.trail.prints_made, prints, "no prints under water")
		results[depth] = {"still": still_strength, "radius": widest,
			"splashes": p.trail.splashes, "cue": p.trail.last_water_cue, "crowns": p.trail.crowns,
			"splats": p.trail.splats}
		assert_true(p.trail.ripples.multimesh.visible_instance_count <= GiantTrail.RIPPLE_CAP, "rings capped")
		p.queue_free()
		lv.queue_free()
		await step_ticks(2)
	assert_true(results[3.0].still > results[0.5].still, "deeper water, stronger rings (%s)" % [results])
	assert_true(results[3.0].radius > results[0.5].radius, "and wider")
	assert_eq(results[0.5].splashes, 0, "ankle-deep walking throws no spray")
	assert_true(results[3.0].splashes > 0, "thigh-deep footfalls throw spray")
	# the follow-up: a shallow footfall is seen - white water round the foot and a crown of drops; deep ones spray
	assert_true(results[0.5].crowns > 0, "an ankle-deep footfall throws a crown of drops (%d)" % results[0.5].crowns)
	assert_eq(results[3.0].crowns, 0, "a thigh-deep one throws spray instead")
	assert_true(results[0.5].splats > 0 and results[3.0].splats > 0, "every footfall in water churns it white")
	assert_eq(str(results[0.5].cue), "sfx.w1.water.shallow", "an ankle-deep footfall splashes")
	assert_true(str(results[3.0].cue) in ["sfx.w1.water.slosh", "sfx.w1.water.surge"],
		"a deep one sloshes or surges (%s)" % results[3.0].cue)


func test_a_print_takes_the_look_of_its_ground() -> void:
	var p := await _giant(4)
	var t := p.trail
	var up := Vector3.UP
	assert_eq(t.ground_kind(Vector3(0, 0, 0), "soft", up), GiantTrail.Ground.GRASS, "flat soft ground: grass")
	assert_eq(t.ground_kind(Vector3(0, 0, 0), "soft", Vector3(0.6, 0.8, 0).normalized()), GiantTrail.Ground.SOIL,
		"a bare slope: earth")
	assert_eq(t.ground_kind(Vector3(0, 0, 0), "wet", up), GiantTrail.Ground.MUD, "wet ground: mud")
	var lv := _pool(0.3, 20.0)
	t.level_override = lv
	var shore := Vector3(10.0 + GiantTrail.SHORE_M, 0, 0)   # just off the pool's edge
	assert_eq(t.ground_kind(shore, "soft", up), GiantTrail.Ground.SAND, "beside the water: sand")
	assert_eq(t.ground_kind(Vector3(200, 0, 0), "soft", up), GiantTrail.Ground.GRASS, "far from it: grass again")
	# a footfall records the ground its print took (the shader reads it from the custom data: b = side + 2 x ground)
	t.level_override = null
	lv.queue_free()
	t._footfall_at(1, p.global_position)
	assert_eq(int(t.last_print.ground), GiantTrail.Ground.GRASS, "the test floor is grass")


func test_the_trail_never_touches_the_simulation() -> void:
	# the same walk with and without the trail ends at the same place on the same tick
	var ends: Array = []
	for run in 2:
		var p := await _giant(5)
		if run == 1:
			p.trail.queue_free()
			p.trail = null
		var lv := _pool(1.0)
		if p.trail != null:
			p.trail.level_override = lv
		await _walk(p, 120)
		ends.append(p.global_position.snapped(Vector3.ONE * 0.0001))
		p.queue_free()
		lv.queue_free()
		await step_ticks(2)
	assert_eq(ends[0], ends[1], "the walk is the same with the trail as without")
