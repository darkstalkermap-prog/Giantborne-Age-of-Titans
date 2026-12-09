extends IntegrationSuite
## MOVE1 (docs/systems/MOVE1.md): the skinned giant's feet on the ground under them. The clips set the soles on a flat
## plane through the actor's origin; on a slope the foot facing uphill buried its toes with its heel in the air (the
## owner: "still tip toes") and the downhill one hung over the ground. PoseBrainModifier._fit_ground fits each foot to
## the ground under it: standing on a 20-degree slope facing up it, down it and across it, both soles lie on it (heel
## and toe within SOLE_TOL x k); walking up it, every planted foot does; on flat ground standing changes nothing, and
## the run's stance no longer presses the sole into the floor.

const SLOPE_DEG := 20.0
const SLOPE_AT := Vector3(40.0, 3.0, 0.0)
## A sole point's distance from the ground that counts as on it (stage-1 metres, x k).
const SOLE_TOL := 0.03


func before_each() -> void:
	SkinnedRig.enable_for_tests()
	await super()


func after_each() -> void:
	await super()
	SkinnedRig.reset_for_tests()


func _rig(p: GiantPlayer) -> SkinnedRig:
	return p.rig as SkinnedRig


## A 20-degree slope rising toward -Z (the giant's front at yaw 0), clear of the test floor.
func _slope() -> void:
	var b := add_box(Vector3(16.0, 1.0, 40.0), SLOPE_AT)
	b.rotation.x = deg_to_rad(SLOPE_DEG)


func _ground_under(p: GiantPlayer, at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 6.0, HitQueryAdapter.LAYER_WORLD)
	q.exclude = [p.get_rid()]
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else -INF


## Each sole point's height over the ground under it (stage-1 metres): {"l": [heel, toe], "r": [heel, toe]}, on the
## rig's `posed` (the final bones).
func _soles(p: GiantPlayer) -> Dictionary:
	var rig := _rig(p)
	var out := {}
	var got := func() -> void:
		var k := maxf(rig.body_scale, 0.01)
		for side: String in ["l", "r"]:
			var pts := rig.modifier().sole_points(rig.skeleton(), side)
			var row: Array = []
			for pt: Vector3 in pts:
				var w := rig.body.global_transform * pt
				row.append((w.y - _ground_under(p, w)) / k)
			out[side] = row
	rig.posed.connect(got)
	await get_tree().process_frame
	await get_tree().process_frame
	rig.posed.disconnect(got)
	return out


func _stand(p: GiantPlayer, at: Vector3, yaw: float) -> void:
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.facing_yaw = yaw
	p.rotation.y = yaw
	p.camera_rig.yaw = yaw
	await step_ticks(90)


func test_standing_on_a_slope_the_soles_lie_on_it() -> void:
	_slope()
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	assert_true(_rig(p).layers_on(), "the skinned layers run")
	for stage in [1, 5]:
		await _stand(p, Vector3(0, 0.05, 0), 0.0)   # (he grows on the flat: growing asks for clearance)
		TitanDuel.prepare(p, stage)
		await step_ticks(60)
		assert_eq(p.growth.stage(), stage, "stage %d" % stage)
		for facing: Array in [["up it", 0.0], ["down it", PI], ["across it", PI * 0.5]]:
			await _stand(p, SLOPE_AT + Vector3(0, 3.0, 0), float(facing[1]))
			var s := await _soles(p)
			print("    stage %d facing %s: heel / toe over the slope l %s r %s (m)" % [stage, facing[0], s.l, s.r])
			for side: String in ["l", "r"]:
				for i in 2:
					assert_true(absf(float(s[side][i])) <= SOLE_TOL, "stage %d facing %s: the %s foot's %s on the slope (%.3f m)"
						% [stage, facing[0], side, ["heel", "toe"][i], float(s[side][i])])
			var fit := _rig(p).modifier().ground_fit
			assert_true(float(fit.drop) <= 0.0, "the pelvis only comes down (%.3f)" % float(fit.drop))


func test_walking_up_a_slope_the_planted_foot_lies_on_it() -> void:
	_slope()
	var p := spawn_player(SLOPE_AT + Vector3(0, 6.0, 12.0), 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	await _stand(p, SLOPE_AT + Vector3(0, 6.0, 12.0), 0.0)
	var rig := _rig(p)
	var worst := {"under": 0.0, "over": 0.0, "n": 0}
	var take := func() -> void:
		var k := maxf(rig.body_scale, 0.01)
		for side: String in ["l", "r"]:
			var lk: Dictionary = rig.modifier().foot_lock[side]
			var pts := rig.modifier().sole_points(rig.skeleton(), side)
			var hs: Array = []
			for pt: Vector3 in pts:
				var w := rig.body.global_transform * pt
				hs.append((w.y - _ground_under(p, w)) / k)
			if not bool(lk.on) or float(lk.w) < 1.0:
				continue   # (lifting)
			worst.under = minf(float(worst.under), minf(float(hs[0]), float(hs[1])))
			worst.over = maxf(float(worst.over), minf(float(hs[0]), float(hs[1])))
			worst.n = int(worst.n) + 1
	p.router.set_injected_move(Vector2(0, 0.6))
	await step_ticks(30)
	rig.posed.connect(take)
	await step_ticks(120)
	rig.posed.disconnect(take)
	p.router.set_injected_move(Vector2.ZERO)
	print("    walking up the slope: %d planted frames, the sole's lowest point %.3f .. %.3f m off it" % [worst.n, worst.under, worst.over])
	assert_true(int(worst.n) > 20, "the feet were planted on the slope (%d frames)" % worst.n)
	assert_true(float(worst.under) >= -SOLE_TOL, "no planted sole sinks into the slope (%.3f m)" % worst.under)
	assert_true(float(worst.over) <= SOLE_TOL, "no planted sole hangs over it (%.3f m)" % worst.over)


func test_flat_ground_standing_is_unchanged_and_the_run_stays_on_the_floor() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	await step_ticks(60)
	var s := await _soles(p)
	for side: String in ["l", "r"]:
		for i in 2:
			assert_true(absf(float(s[side][i])) <= 0.01, "standing on the floor: %s %s at %.3f m" % [side, ["heel", "toe"][i], float(s[side][i])])
	assert_near(float(_rig(p).modifier().ground_fit.drop), 0.0, 1e-4, "flat ground: the pelvis stays")
	var rig := _rig(p)
	var low := {"v": INF}
	var take := func() -> void:
		var k := maxf(rig.body_scale, 0.01)
		for side: String in ["l", "r"]:
			for pt: Vector3 in rig.modifier().sole_points(rig.skeleton(), side):
				low.v = minf(float(low.v), (rig.body.global_transform * pt).y / k)
	p.router.set_injected_move(Vector2(0, 1.0))
	await step_ticks(60)
	rig.posed.connect(take)
	await step_ticks(120)
	rig.posed.disconnect(take)
	p.router.set_injected_move(Vector2.ZERO)
	print("    running on the floor: the soles' lowest point %.3f m" % low.v)
	assert_true(float(low.v) >= -0.01, "running, no sole is pressed into the floor (%.3f m)" % low.v)
