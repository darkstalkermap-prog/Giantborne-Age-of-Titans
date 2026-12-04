extends IntegrationSuite
## W1 (the owner: "at the correct size be able to walk through and knock trees out of the way"): a tree no taller
## than the stage's tree_fell_height_m that the giant walks into goes over in his way without stopping him - its
## trunk no longer collides (nobody gets stuck on it), its scenery instance is hidden, the fall's presentation
## (FallingTrees) leans it over, lands it and lays it down; a taller tree stops him as before; stages 1-3 fell none.
## A world chunk's trunk (TerrainChunk.TRUNKS_GROUP) and a level's "Tree###" shape both count.

const TREE_Z := -9.0

var felled: Array = []


func before_each() -> void:
	await super()
	felled.clear()
	Events.tree_felled.connect(_on_felled)


func after_each() -> void:
	if Events.tree_felled.is_connected(_on_felled):
		Events.tree_felled.disconnect(_on_felled)
	await super()


func _on_felled(tick: int, holder: String, key: String, at: Vector3, dir: Vector3, height: float) -> void:
	felled.append([tick, holder, key, at, dir, height])


static func _profile(stage: int) -> Dictionary:
	for rec: Dictionary in GameData.records_of_type("growth_profile"):
		if int(rec.get("stage", 0)) == stage:
			return rec
	return {}


func _giant(stage: int) -> GiantPlayer:
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	p.set_profile(_profile(stage))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 40)
	await step_ticks(2)
	return p


## A tree as the levels build one: `root` holds a body with a trunk cylinder ("Tree000", or in the trunks' group)
## and, beside it, "Scenery" with a MultiMesh instance standing on the trunk, `height` m tall.
func _tree(at: Vector3, height: float, world_trunk := false) -> Dictionary:
	var root := Node3D.new()
	root.name = "TreeRoot"
	world.add_child(root)
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = HitQueryAdapter.LAYER_WORLD
	body.collision_mask = 0
	if world_trunk:
		body.add_to_group(TerrainChunk.TRUNKS_GROUP)
	root.add_child(body)
	var cs := CollisionShape3D.new()
	cs.name = "Trunk" if world_trunk else "Tree000"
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
	var o := at + Vector3.UP * height * 0.5   # (through the buffer: the headless renderer keeps no transforms)
	mm.buffer = PackedFloat32Array([1, 0, 0, o.x, 0, 1, 0, o.y, 0, 0, 1, o.z])
	mmi.multimesh = mm
	scenery.add_child(mmi)
	return {"root": root, "shape": cs, "mmi": mmi}


func _walk(p: GiantPlayer, ticks: int) -> void:
	p.router.set_injected_move(Vector2(0, 1))
	await step_ticks(ticks)
	p.router.set_injected_move(Vector2.ZERO)


func test_the_profiles_fell_from_stage_4() -> void:
	var last := 0.0
	for stage in range(1, 11):
		var h := float(_profile(stage).get("tree_fell_height_m", 0.0))
		if stage <= 3:
			assert_eq(h, 0.0, "stage %d fells no tree" % stage)
		else:
			assert_true(h > last, "stage %d fells taller trees than the stage before (%.1f m)" % [stage, h])
			assert_true(h < float(_profile(stage).height_m), "and only trees shorter than himself")
		last = h
	assert_eq(int(GameData.get_record("prop.tree_small").get("trample_stage", 0)), 4, "a prop pine breaks under stage 4")


func test_a_stage_3_giant_is_stopped_by_a_tree() -> void:
	var p := await _giant(3)
	var t := _tree(Vector3(0, 0, TREE_Z), 9.0)
	await _walk(p, 150)
	assert_true(felled.is_empty(), "no tree felled at stage 3")
	assert_false((t.shape as CollisionShape3D).disabled, "the trunk stands")
	assert_true(p.global_position.z > TREE_Z, "and stops him short of it (z %.2f)" % p.global_position.z)


func test_a_stage_5_giant_walks_a_tree_over_without_stopping() -> void:
	var p := await _giant(5)
	var t := _tree(Vector3(0.6, 0, TREE_Z), 11.0)
	await step_ticks(1)
	assert_near(float(p.trees.tree_info(t.shape).height), 11.0, 0.05, "the tree's height is its scenery's top")
	var start := p.global_position.z
	await _walk(p, 150)
	assert_eq(felled.size(), 1, "the tree goes over")
	assert_true((t.shape as CollisionShape3D).disabled, "its trunk no longer collides")
	assert_true(p.global_position.z < TREE_Z - 2.0, "he walked on through (z %.2f)" % p.global_position.z)
	var walked := start - p.global_position.z
	var expect := float(_profile(5).walk_speed_mps) * 150.0 / 60.0
	assert_true(walked > expect * 0.8, "without slowing down (%.1f of about %.1f m)" % [walked, expect])
	var dir: Vector3 = felled[0][4]
	assert_true(dir.dot(Vector3.FORWARD) > 0.6, "it falls the way he walks (%s)" % dir)
	assert_true(dir.x > 0.0, "and off his flank (the trunk stood right of his line)")
	var mm := (t.mmi as MultiMeshInstance3D).multimesh
	assert_true(PlayerTrees.instance_transform(mm, 0).origin.y < -1000.0, "the standing tree is hidden")
	# the fall's presentation
	await step_ticks(1)
	assert_eq(p.trees.falling.started, 1, "a falling tree starts")
	var down: bool = await TestWait.until(self, func() -> bool: return p.trees.falling.landed >= 1, 360)
	assert_true(down, "and lands")
	# leaves shaken as it goes, splinters as it snaps, dust and leaves where it lands (pooled bursts)
	assert_true(p.trees.falling.bursts >= 5, "its bits fly: leaves, splinters, dust (%d bursts)" % p.trees.falling.bursts)
	var lying: bool = await TestWait.until(self, func() -> bool:
		return int(p.trees.falling.slot_state(0).phase) == FallingTrees.Phase.LYING, 120)
	assert_true(lying, "and lies there")
	var st: Dictionary = p.trees.falling.slot_state(0)
	assert_near(float(st.angle), float(st.rest), 0.01, "on the ground")


func test_a_tree_too_tall_for_the_stage_stops_him() -> void:
	var p := await _giant(5)
	var t := _tree(Vector3(0, 0, TREE_Z), 16.0)
	await _walk(p, 150)
	assert_true(felled.is_empty(), "a 16 m tree stands against a stage-5 giant (12 m)")
	assert_false((t.shape as CollisionShape3D).disabled, "its trunk stands")
	assert_true(p.trees.blocked_count > 0, "counted as too tall")
	assert_true(p.global_position.z > TREE_Z, "he is stopped")


func test_a_world_trunk_goes_over_too_and_the_same_walk_fells_the_same() -> void:
	var runs: Array = []
	for run in 2:
		felled.clear()
		var p := await _giant(7)
		var a := _tree(Vector3(0.0, 0, TREE_Z), 16.0, true)
		var b := _tree(Vector3(-1.5, 0, TREE_Z - 12.0), 18.0, true)
		var start_tick := Sim.tick
		await _walk(p, 200)
		assert_true((a.shape as CollisionShape3D).disabled and (b.shape as CollisionShape3D).disabled,
			"run %d: a colossus fells both world trunks" % run)
		var seq: Array = []
		for f: Array in felled:
			seq.append([int(f[0]) - start_tick, f[2], snappedf((f[4] as Vector3).x, 0.0001)])
		runs.append(seq)
		p.queue_free()
		(a.root as Node).queue_free()
		(b.root as Node).queue_free()
		await step_ticks(2)
	assert_eq(runs[0].size(), 2, "two trees")
	assert_eq(runs[0], runs[1], "the same walk fells the same trees on the same ticks the same way")
