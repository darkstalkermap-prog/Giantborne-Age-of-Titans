extends IntegrationSuite
## F2 (decision F2-1): the towering framing. Behind the giant's shoulder at the usual high arm, the nearer 42.7 m giant
## drew as big as the 60 m Worldbreaker or bigger. While he is awake and in range the third-person camera eases to a
## framing of its own (low, far back, a longer lens, turned a little round the pair when locked): on the screen his head
## stands clearly above the giant's at the fight's distances, and both are in the frame. Nothing else changes: a titan
## whose record asks for no framing, a sleeping Worldbreaker and first person keep the usual camera.

const WB := "res://scenes/enemies/worldbreaker.tscn"
const STONEBACK := "res://scenes/enemies/stoneback.tscn"


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()


func after_each() -> void:
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()
	await super()


func _player(stage: int, at: Vector3) -> GiantPlayer:
	var p := spawn_player(at, 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	TitanDuel.prepare(p, stage)
	p.router.use_injection = true
	p.camera_rig.set_mode(CameraRig.Mode.THIRD_PERSON, false)
	await step_ticks(2)
	return p


func _titan(path: String, at: Vector3, awake := true) -> TitanEnemy:
	var t := (load(path) as PackedScene).instantiate() as TitanEnemy
	t.entity_id = "test.f2.titan"
	t.position = at
	t.ai_enabled = false
	world.add_child(t)
	await step_ticks(2)
	t.dormant = not awake
	return t


## The angle (degrees) above the camera's forward at which `point` is seen, in the camera's vertical plane.
func _up_deg(cam: Camera3D, point: Vector3) -> float:
	var local := cam.global_transform.affine_inverse() * point
	return rad_to_deg(atan2(local.y, -local.z))


func _face(p: GiantPlayer, to: Vector3) -> void:
	var d := to - p.global_position
	d.y = 0.0
	p.facing_yaw = atan2(-d.x, -d.z)
	p.rotation.y = p.facing_yaw
	p.camera_rig.yaw = p.facing_yaw


func test_his_head_stands_over_the_giants_on_the_screen() -> void:
	var t := await _titan(WB, Vector3(0, 0.05, 0))
	var report := []
	for d: float in [30.0, 45.0, 70.0]:
		var p := await _player(10, Vector3(0, 0.05, d))
		_face(p, t.global_position)
		p.targeting.try_lock()
		await step_ticks(300)
		var rig := p.camera_rig
		assert_near(rig.tower_weight, 1.0, 0.001, "%d m: the towering framing" % int(d))
		var cam := rig.camera
		var his := _up_deg(cam, t.global_position + Vector3.UP * t.entity.combatant.height_m)
		var its := _up_deg(cam, p.global_position + Vector3.UP * p.entity.combatant.height_m)
		var feet := _up_deg(cam, p.global_position)
		var half := cam.fov * 0.5
		report.append("%d m: his head %.1f, the giant's %.1f, its feet %.1f (half fov %.1f)" % [int(d), his, its, feet, half])
		assert_true(his > its + 1.5, "%d m: his head above the giant's on the screen (%.1f vs %.1f deg)" % [int(d), his, its])
		assert_true(his < half and feet > -half, "%d m: both in the frame" % int(d))
		assert_true(cam.global_position.y - p.global_position.y < p.entity.combatant.height_m,
			"%d m: the camera below the giant's head (it looks up)" % int(d))
		assert_true(cam.fov < float(Settings.get_value("fov_deg")), "%d m: the longer lens" % int(d))
		p.targeting.release_lock("manual")
		p.queue_free()
		await step_ticks(2)
	print("F2_CAMERA ", report)


func test_the_usual_camera_elsewhere() -> void:
	# a sleeping Worldbreaker: no framing
	var t := await _titan(WB, Vector3(0, 0.05, 0), false)
	var p := await _player(10, Vector3(0, 0.05, 45))
	_face(p, t.global_position)
	await step_ticks(120)
	assert_eq(p.camera_rig.tower_weight, 0.0, "asleep: the usual camera")
	assert_eq(p.camera_rig.camera.fov, float(Settings.get_value("fov_deg")), "the usual lens")
	# awake, then first person: none
	t.dormant = false
	await step_ticks(200)
	assert_true(p.camera_rig.tower_weight > 0.9, "awake: the towering framing")
	p.camera_rig.set_mode(CameraRig.Mode.FIRST_PERSON, false)
	await step_ticks(5)
	assert_eq(p.camera_rig.find_tower_foe(), null, "first person: none")
	assert_eq(p.camera_rig.camera.fov, float(Settings.get_value("fov_deg")), "first person: the usual lens")
	p.camera_rig.set_mode(CameraRig.Mode.THIRD_PERSON, false)
	# out of his range: it eases back
	t.record = t.record.duplicate(true)   # (his range cut to 30 m on this copy: the giant stands 45 m off)
	(t.record.camera_framing as Dictionary)["range_m"] = 30.0
	await step_ticks(200)
	assert_eq(p.camera_rig.tower_weight, 0.0, "beyond his range: the usual camera")
	t.queue_free()
	p.queue_free()
	await step_ticks(2)
	# another titan (no camera_framing in his record), towering over a small giant: the usual camera
	var s := await _titan(STONEBACK, Vector3(0, 0.05, 0))
	var q := await _player(3, Vector3(0, 0.05, 20))
	_face(q, s.global_position)
	q.targeting.try_lock()
	await step_ticks(120)
	assert_true(s.entity.combatant.height_m >= CameraRig.TOWER_RATIO * q.entity.combatant.height_m, "he towers over it")
	assert_eq(q.camera_rig.tower_weight, 0.0, "Stoneback: the usual camera")
	assert_eq(q.camera_rig.camera.fov, float(Settings.get_value("fov_deg")), "the usual lens")


func test_a_wall_behind_the_giant_gives_way_to_the_usual_arm() -> void:
	var t := await _titan(WB, Vector3(0, 0.05, 0))
	var p := await _player(10, Vector3(0, 0.05, 45))
	add_box(Vector3(300, 34, 6), Vector3(0, 17, 45 + 40))   # a ring wall 40 m behind the giant, 34 m high
	_face(p, t.global_position)
	p.targeting.try_lock()
	await step_ticks(300)
	var rig := p.camera_rig
	# G1 (decision G1-2): it turns round the pair or comes in first, and gives way to the usual arm only when none is clear
	assert_true(rig.tower_fallback > 0.2 or rig.tower_arm_k < 0.99 or absf(rig.tower_turn) > 0.01,
		"the low arm gives way (fallback %.2f, arm %.2f, turn %.2f)" % [rig.tower_fallback, rig.tower_arm_k, rig.tower_turn])
	var arm := rig.camera.global_position.distance_to(p.global_position + Vector3.UP * float(p.profile.camera_pivot_height_m))
	assert_true(arm > 0.6 * float(p.profile.camera_distance_m), "not pressed against the giant's back (%.1f m)" % arm)
	assert_false(rig.head_hidden, "its head drawn")
