extends IntegrationSuite
## W1 (the owner: "at the correct size be able to walk through and knock trees out of the way"): a tree no taller
## than the stage's tree_fell_height_m that the giant walks into goes over in his way without stopping him - its
## trunk no longer collides (nobody gets stuck on it), its scenery instance is hidden, the fall's presentation
## (FallingTrees) leans it over, lands it and lays it down; a taller tree stops him as before; stages 1-3 fell none.
## A world chunk's trunk (TerrainChunk.TRUNKS_GROUP) and a level's "Tree###" shape both count.
## The follow-up: a tree taller than that but no taller than tree_push_height_m (about 1.65 of his height) is
## shouldered over - it goes too, but he slows while he leans into it and it is pressed over slowly first; only a
## taller one stops him. A stage-5 giant crosses a stand of the Greywood's heights on a straight line.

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
	var last_push := 0.0
	for stage in range(1, 11):
		var h := float(_profile(stage).get("tree_fell_height_m", 0.0))
		var push := float(_profile(stage).get("tree_push_height_m", 0.0))
		var tall := float(_profile(stage).height_m)
		if stage <= 3:
			assert_eq(h, 0.0, "stage %d fells no tree" % stage)
			assert_eq(push, 0.0, "and shoulders none over")
		else:
			assert_true(h > last, "stage %d fells taller trees than the stage before (%.1f m)" % [stage, h])
			assert_true(h < tall, "and walks over only trees shorter than himself")
			assert_true(push > last_push, "stage %d shoulders over taller trees than the stage before (%.1f m)" % [stage, push])
			assert_true(push > tall * 1.4 and push < tall * 1.8,
				"a tree up to about 1.65 of his height is shouldered over (%.1f m at %.1f m)" % [push, tall])
		last = h
		last_push = push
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
	assert_true(PlayerTrees.instance_hidden(mm, 0), "the standing tree is hidden")
	assert_true(PlayerTrees.instance_transform(mm, 0).origin.distance_to(Vector3(0.6, 5.5, TREE_Z)) < 0.01,
		"where it stood (BUG2: never moved away, which stretched the MultiMesh's bounds)")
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


## WORLD1: a Valley tree is three MultiMeshes in its Scenery - the near cards, the far LOD's hull (drawn from 85 m)
## and the low preset's shadow-only hull: all three go with the felled tree, only the near one falls.
func test_a_felled_tree_takes_its_far_lod_and_its_shadow_but_only_the_near_one_falls() -> void:
	var p := await _giant(5)
	var t := _tree(Vector3(0.6, 0, TREE_Z), 11.0)
	var near := t.mmi as MultiMeshInstance3D
	var twins: Array = []
	for k in 2:
		var twin := MultiMeshInstance3D.new()
		twin.multimesh = near.multimesh.duplicate() as MultiMesh
		twin.multimesh.mesh = BoxMesh.new()
		if k == 0:
			twin.visibility_range_begin = 85.0
		else:
			twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		near.get_parent().add_child(twin)
		twins.append(twin)
	await step_ticks(1)
	await _walk(p, 150)
	assert_eq(felled.size(), 1, "the tree goes over")
	for mmi: MultiMeshInstance3D in [near] + twins:
		assert_true(PlayerTrees.instance_hidden(mmi.multimesh, 0), "%s: hidden" % mmi.name)
	await step_ticks(1)
	assert_eq(p.trees.falling.started, 1, "a falling tree starts")
	var shown := 0
	var meshes: Array = []
	for mi: MeshInstance3D in (p.trees.falling._slots[0] as Dictionary).parts:
		if mi.visible:
			shown += 1
			meshes.append(mi.mesh)
	assert_eq(shown, 1, "one piece falls")
	assert_true(meshes.size() == 1 and meshes[0] is CylinderMesh, "the near trees' (%s)" % [meshes])


func test_a_tree_too_tall_for_the_stage_stops_him() -> void:
	var p := await _giant(5)
	var t := _tree(Vector3(0, 0, TREE_Z), 26.0)
	await _walk(p, 150)
	assert_true(felled.is_empty(), "a 26 m tree stands against a stage-5 giant (14.6 m; he shoulders over 24 m)")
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


## Walks him straight on for `ticks`, recording his flat speed each tick.
func _walk_speeds(p: GiantPlayer, ticks: int) -> Array:
	var speeds: Array = []
	p.router.set_injected_move(Vector2(0, 1))
	for i in ticks:
		await step_ticks(1)
		speeds.append(Vector2(p.velocity.x, p.velocity.z).length())
	p.router.set_injected_move(Vector2.ZERO)
	return speeds


func test_a_stage_5_giant_shoulders_a_taller_tree_over_slowing_as_he_does() -> void:
	var runs: Array = []
	for run in 2:
		felled.clear()
		var p := await _giant(5)
		var tall := float(p.profile.height_m)
		var t := _tree(Vector3(0.4, 0, TREE_Z - 6.0), 20.0)
		await step_ticks(1)
		assert_true(20.0 > tall and 20.0 > p.trees.fell_height(), "a 20 m pine is taller than the stage-5 giant")
		var e: float = p.trees.effort(20.0)
		assert_true(e >= 0.0 and e <= 1.0, "it is shouldered over (effort %.2f)" % e)
		var start_tick := Sim.tick
		var speeds: Array = await _walk_speeds(p, 240)
		assert_eq(felled.size(), 1, "run %d: the tree goes over" % run)
		assert_true((t.shape as CollisionShape3D).disabled, "its trunk no longer collides")
		assert_eq(p.trees.shoved_count, 1, "shouldered, not walked over")
		assert_true(p.global_position.z < TREE_Z - 9.0, "he walks on through (z %.2f)" % p.global_position.z)
		var walk := float(p.profile.walk_speed_mps)
		var at := int(felled[0][0]) - start_tick
		var before := float(speeds[maxi(at - 2, 0)])
		var slowest := walk
		for i in range(at, mini(at + 40, speeds.size())):
			slowest = minf(slowest, float(speeds[i]))
		assert_true(before > walk * 0.9, "at full stride until he meets it (%.2f m/s)" % before)
		assert_true(slowest < walk * 0.6, "he slows while he leans into it (%.2f of %.2f m/s)" % [slowest, walk])
		assert_true(slowest > 0.5, "but never stops dead (%.2f m/s)" % slowest)
		assert_true(float(speeds[speeds.size() - 1]) > walk * 0.9, "and is back to his stride after")
		assert_true(p.trees.falling.slot_state(0).shove_s > 0.3, "the fall leans it slowly under his shoulder first")
		await step_ticks(1)
		var lean: bool = await TestWait.until(self, func() -> bool: return p.trees.falling.landed >= 1, 420)
		assert_true(lean, "and it lands")
		runs.append([at, felled[0][2], snappedf((felled[0][4] as Vector3).x, 0.0001), snappedf(p.global_position.z, 0.001)])
		p.queue_free()
		(t.root as Node).queue_free()
		await step_ticks(2)
	assert_eq(runs[0], runs[1], "the same walk shoulders the same tree over on the same tick the same way")


func test_a_stage_5_giant_crosses_a_stand_of_greywood_pines() -> void:
	# the Greywood's pines stand 15-24 m (10th-90th percentile, 19.7 m the median): on his line, staggered
	var p := await _giant(5)
	var heights := [15.5, 19.5, 17.0, 23.0, 21.0, 18.5, 24.0]
	var trees: Array = []
	for i in heights.size():
		trees.append(_tree(Vector3(0.9 if i % 2 == 0 else -0.9, 0, -7.0 - 6.5 * i), float(heights[i])))
	var end_z := -7.0 - 6.5 * (heights.size() - 1)
	# MOVE1: at most 12 s, until he is past the stand - at 8.4 m/s (7.6 before) twelve seconds carried him off the end
	# of the test's 60 m floor, and the fall put him back at the start
	p.router.set_injected_move(Vector2(0, 1))
	await TestWait.until(self, func() -> bool: return p.global_position.z < end_z - 4.5, 60 * 12)
	p.router.set_injected_move(Vector2.ZERO)
	assert_eq(felled.size(), heights.size(), "every pine on his line goes over (%d of %d)" % [felled.size(), heights.size()])
	assert_eq(p.trees.blocked_count, 0, "none stops him")
	assert_true(p.global_position.z < end_z - 4.0, "he crosses the stand (z %.1f past %.1f)" % [p.global_position.z, end_z])
	assert_true(p.trees.shoved_count >= 5, "most of them shouldered over (%d)" % p.trees.shoved_count)
	for t: Dictionary in trees:
		(t.root as Node).queue_free()


## BUG2 (the owner: "I pushed over a tree and all other trees disappeared"): a forest's trees are a few MultiMeshes
## (a chunk's or a Valley district's species, each with a visibility_range_end), and the renderer measures that range
## from the centre of the MultiMesh's AABB. The felled tree used to be moved to y -10000: the bounds reached 10 km
## down, their centre went past every visibility range and the whole MultiMesh - every other tree of it - was culled.
## Now only the felled instance changes, it is scaled to nothing where it stood and the bounds stay on the forest.
func test_felling_one_tree_of_a_forest_leaves_the_others_and_the_bounds_alone() -> void:
	var p := await _giant(5)
	var t := _tree(Vector3(0.6, 0, TREE_Z), 11.0)
	var mmi := t.mmi as MultiMeshInstance3D
	mmi.visibility_range_end = 85.0
	# eight more trees of the same MultiMesh, off his line
	var mm := mmi.multimesh
	var buf := mm.buffer
	var others: Array = []
	for i in 8:
		var o := Vector3(30.0 + 6.0 * (i % 4), 5.5, -10.0 - 8.0 * (i / 4))
		others.append(o)
		buf.append_array(PackedFloat32Array([1, 0, 0, o.x, 0, 1, 0, o.y, 0, 0, 1, o.z]))
	mm.instance_count = 0
	mm.instance_count = 9
	mm.buffer = buf
	var before := _bounds(mm)
	await step_ticks(1)
	await _walk(p, 150)
	assert_eq(felled.size(), 1, "the tree he walked into goes over")
	mm = mmi.multimesh
	assert_true(PlayerTrees.instance_hidden(mm, 0), "it is hidden")
	assert_eq(mm.instance_count, 9, "no instance is dropped")
	assert_true(mm.visible_instance_count == -1 or mm.visible_instance_count == 9, "and every one is still drawn")
	assert_true(mmi.visible and mmi.is_visible_in_tree(), "the forest's node stays shown")
	for i in others.size():
		var x := PlayerTrees.instance_transform(mm, i + 1)
		assert_false(PlayerTrees.instance_hidden(mm, i + 1), "tree %d stands" % (i + 1))
		assert_true(x.origin.is_equal_approx(others[i]) and x.basis.is_equal_approx(Basis()), "tree %d is where it was" % (i + 1))
	var after := _bounds(mm)
	assert_true(before.encloses(after), "the bounds do not grow (%s in %s)" % [after, before])
	assert_true(after.get_center().distance_to(before.get_center()) < 5.0,
		"their centre stays on the forest (%s, was %s): its visibility range keeps it drawn" % [after.get_center(), before.get_center()])


## The instances' origins' bounds (the dummy renderer of headless runs computes no MultiMesh AABB).
func _bounds(mm: MultiMesh) -> AABB:
	var box := AABB(PlayerTrees.instance_transform(mm, 0).origin, Vector3.ZERO)
	for i in range(1, mm.instance_count):
		box = box.expand(PlayerTrees.instance_transform(mm, i).origin)
	return box
