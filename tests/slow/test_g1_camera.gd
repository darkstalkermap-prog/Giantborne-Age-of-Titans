extends IntegrationSuite
## G1 (decisions G1-1, G1-2): the Worldbreaker towers in play. At 80 m (1.87 x a stage-10 giant) and through the towering
## framing, at every fight distance (30, 45, 70 and 110 m), locked on him and with the free camera, his head stands well
## above the giant's on the screen, he draws taller than the giant, the camera looks up at him, and the two are not one in
## front of the other (the free camera stands to the side and drifts round the pair). Where the world is in its road (a
## wall behind the giant, a cliff beside it) the framing turns or comes in rather than giving way to the usual arm or
## pressing against the giant's back; with Settings' boss framing off, the usual camera.

const WB := "res://scenes/enemies/worldbreaker.tscn"
const DISTANCES := [30.0, 45.0, 70.0, 110.0]


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()


func after_each() -> void:
	Settings.set_value("boss_framing", true, false)
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()
	await super()


func _player(at: Vector3) -> GiantPlayer:
	var p := spawn_player(at, 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	TitanDuel.prepare(p, 10)
	p.router.use_injection = true
	p.camera_rig.set_mode(CameraRig.Mode.THIRD_PERSON, false)
	await step_ticks(2)
	return p


func _titan(at: Vector3) -> WorldbreakerEnemy:
	var t := (load(WB) as PackedScene).instantiate() as WorldbreakerEnemy
	t.entity_id = "test.g1.worldbreaker"
	t.position = at
	t.ai_enabled = false
	world.add_child(t)
	await step_ticks(2)
	t.dormant = false
	return t


func _face(p: GiantPlayer, to: Vector3) -> void:
	var d := to - p.global_position
	d.y = 0.0
	p.facing_yaw = atan2(-d.x, -d.z)
	p.rotation.y = p.facing_yaw
	p.camera_rig.yaw = p.facing_yaw


## [right, up] degrees off the camera's forward at which `point` is seen.
static func view_deg(cam: Camera3D, point: Vector3) -> Vector2:
	var local := cam.global_transform.affine_inverse() * point
	return Vector2(rad_to_deg(atan2(local.x, -local.z)), rad_to_deg(atan2(local.y, -local.z)))


## What the camera shows of the two: their heads' and feet's heights on the screen (degrees), their screen heights, the
## gap between them across the screen (degrees; < 0 overlapping) and the camera's pitch.
static func measure(cam: Camera3D, p: GiantPlayer, t: TitanEnemy) -> Dictionary:
	var h := p.entity.combatant.height_m
	var tall := t.entity.combatant.height_m
	var his_head := view_deg(cam, t.global_position + Vector3.UP * tall)
	var his_feet := view_deg(cam, t.global_position)
	var its_head := view_deg(cam, p.global_position + Vector3.UP * h)
	var its_feet := view_deg(cam, p.global_position)
	var its_mid := view_deg(cam, p.global_position + Vector3.UP * h * 0.5)
	var his_mid := view_deg(cam, t.global_position + Vector3.UP * tall * 0.5)
	# half widths across the screen: the giant's shoulders (0.24 of its height), his (15 m at 80)
	var d_its := cam.global_position.distance_to(p.global_position + Vector3.UP * h * 0.5)
	var d_his := cam.global_position.distance_to(t.global_position + Vector3.UP * tall * 0.5)
	var w_its := rad_to_deg(atan(0.24 * h / d_its))
	var w_his := rad_to_deg(atan(15.0 * tall / 80.0 / d_his))
	var gap := absf(his_mid.x - its_mid.x) - w_its - w_his
	return {"his_head": his_head.y, "its_head": its_head.y, "over": his_head.y - its_head.y,
		"his_h": his_head.y - his_feet.y, "its_h": its_head.y - its_feet.y,
		"ratio": (his_head.y - his_feet.y) / maxf(its_head.y - its_feet.y, 0.01), "gap": gap,
		"pitch": rad_to_deg(p.camera_rig.pitch), "half": cam.fov * 0.5, "feet": its_feet.y, "his_x": his_mid.x,
		"its_x": its_mid.x}


func _shot(d: float, locked: bool) -> Dictionary:
	var t := await _titan(Vector3(0, 0.05, 0))
	var p := await _player(Vector3(0, 0.05, d))
	_face(p, t.global_position)
	if locked:
		p.targeting.try_lock()
	await step_ticks(420)
	var m := measure(p.camera_rig.camera, p, t)
	m["weight"] = p.camera_rig.tower_weight
	m["fallback"] = p.camera_rig.tower_fallback
	if locked:
		p.targeting.release_lock("manual")
	p.queue_free()
	t.queue_free()
	await step_ticks(2)
	return m


func test_he_towers_at_every_distance_locked_and_free() -> void:
	var report := []
	for locked: bool in [true, false]:
		for d: float in DISTANCES:
			var m := await _shot(d, locked)
			var tag := "%s %d m" % ["locked" if locked else "free", int(d)]
			report.append("%s: his head %.1f, the giant's %.1f (over %.1f), heights %.1f/%.1f (x%.2f), gap %.1f, pitch %.1f, half fov %.1f" % [
				tag, m.his_head, m.its_head, m.over, m.his_h, m.its_h, m.ratio, m.gap, m.pitch, m.half])
			assert_near(float(m.weight), 1.0, 0.001, "%s: the towering framing" % tag)
			assert_true(float(m.over) >= (6.0 if d < 100.0 else 3.5), "%s: his head well above the giant's (%.1f deg)" % [tag, m.over])
			assert_true(float(m.ratio) >= (1.35 if d < 100.0 else 1.15), "%s: he draws taller than the giant (x%.2f)" % [tag, m.ratio])
			assert_true(float(m.his_head) < float(m.half) and float(m.feet) > -float(m.half), "%s: both in the frame" % tag)
			assert_true(float(m.pitch) > 0.0, "%s: the camera looks up at him (%.1f deg)" % [tag, m.pitch])
			assert_true(float(m.gap) > 0.0, "%s: the two side by side, not one before the other (%.1f deg)" % [tag, m.gap])
	print("G1_CAMERA ", report)


func test_a_wall_behind_the_giant_the_framing_turns_or_comes_in() -> void:
	var t := await _titan(Vector3(0, 0.05, 0))
	var p := await _player(Vector3(0, 0.05, 45))
	add_box(Vector3(400, 60, 6), Vector3(0, 30, 45 + 40))   # a cliff 40 m behind the giant, 60 m high
	_face(p, t.global_position)
	p.targeting.try_lock()
	await step_ticks(400)
	var rig := p.camera_rig
	var pivot := p.global_position + Vector3.UP * float(p.profile.camera_pivot_height_m)
	var arm := rig.camera.global_position.distance_to(pivot)
	var m := measure(rig.camera, p, t)
	print("G1_WALL arm %.1f k %.2f turn %.1f fallback %.2f over %.1f cam %s yaw %.1f" % [arm, rig.tower_arm_k,
		rad_to_deg(rig.tower_turn), rig.tower_fallback, m.over, str(rig.camera.global_position), rad_to_deg(rig.yaw)])
	assert_true(rig.camera.global_position.z < 45 + 40 - 1.0, "the camera this side of the wall")
	assert_true(arm > 0.6 * float(p.profile.camera_distance_m), "not pressed against the giant's back (%.1f m)" % arm)
	assert_true(rig.tower_fallback < 0.3, "the low framing kept, not the usual arm (%.2f)" % rig.tower_fallback)
	assert_true(float(m.over) >= 6.0, "his head still well above the giant's (%.1f)" % m.over)
	assert_false(rig.head_hidden, "its head drawn")
	p.targeting.release_lock("manual")
	p.queue_free()
	t.queue_free()
	await step_ticks(2)


func test_a_cliff_beside_the_giant_the_framing_turns_the_other_way() -> void:
	var t := await _titan(Vector3(0, 0.05, 0))
	var p := await _player(Vector3(0, 0.05, 45))
	add_box(Vector3(6, 80, 400), Vector3(70, 40, 45))   # a cliff 70 m to the giant's right, where the lock turns
	_face(p, t.global_position)
	p.targeting.try_lock()
	await step_ticks(400)
	var rig := p.camera_rig
	var pivot := p.global_position + Vector3.UP * float(p.profile.camera_pivot_height_m)
	var arm := rig.camera.global_position.distance_to(pivot)
	var m := measure(rig.camera, p, t)
	arm = rig.camera.global_position.distance_to(pivot)
	print("G1_WALL2 arm %.1f k %.2f turn %.1f fallback %.2f cam %s yaw %.1f choice %d" % [arm, rig.tower_arm_k,
		rad_to_deg(rig.tower_turn), rig.tower_fallback, str(rig.camera.global_position), rad_to_deg(rig.yaw), rig.tower_choice])
	assert_true(rig.camera.global_position.x < 67.0, "this side of the cliff (its face at 67)")
	assert_true(rig.tower_fallback < 0.3, "the low framing kept (%.2f)" % rig.tower_fallback)
	assert_true(arm > float(p.profile.camera_distance_m), "not pressed against it (%.1f m)" % arm)
	assert_true(float(m.over) >= 6.0, "his head still well above the giant's (%.1f)" % m.over)


func test_the_setting_turns_it_off() -> void:
	assert_true(bool(Settings.DEFAULTS.get("boss_framing", false)), "on by default")
	var t := await _titan(Vector3(0, 0.05, 0))
	var p := await _player(Vector3(0, 0.05, 45))
	_face(p, t.global_position)
	p.targeting.try_lock()
	await step_ticks(200)
	assert_true(p.camera_rig.tower_weight > 0.9, "on: the towering framing")
	Settings.set_value("boss_framing", false, false)
	await step_ticks(200)
	assert_eq(p.camera_rig.tower_weight, 0.0, "off: the usual camera")
	assert_eq(p.camera_rig.camera.fov, float(Settings.get_value("fov_deg")), "off: the usual lens")
	Settings.set_value("boss_framing", true, false)
	await step_ticks(200)
	assert_true(p.camera_rig.tower_weight > 0.9, "on again")
