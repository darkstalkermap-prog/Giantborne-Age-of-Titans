extends IntegrationSuite
## H3 (decision H3-2): smooth motion - bodies drawn between the simulation's ticks. The tree's root is off and each body
## the sim moves opts in (the giant, an enemy) while what is posed in _process under it (his rig, his camera rig) is
## off; with it on (forced here: headless runs keep it off), a body is drawn between its last two ticks; a teleport
## (GameSession.place_player, or any move over MotionSmoothing.TELEPORT_M in one tick) is drawn where it lands, not
## swept there; the camera follows the giant where he is drawn; and the simulation is the same tick for tick with it
## on or off (render-only).


func after_each() -> void:
	MotionSmoothing.forced = null
	MotionSmoothing.apply(get_tree())
	await super()


func _on(on: bool) -> void:
	MotionSmoothing.forced = on
	MotionSmoothing.apply(get_tree())


func test_bodies_opt_in_and_what_is_posed_in_process_does_not() -> void:
	_on(true)
	var p := spawn_player(Vector3(0, 0.05, 0))
	var s := spawn_soldier(Vector3(6, 0.05, -6))
	await step_ticks(2)
	assert_eq(get_tree().root.physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_OFF, "the root is off")
	assert_true(get_tree().physics_interpolation, "the tree interpolates (forced on)")
	assert_eq(p.physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_ON, "the giant is on")
	assert_true(p.is_physics_interpolated_and_enabled(), "and interpolated")
	assert_eq(p.get_node("Visual").physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_OFF, "his rig is off")
	assert_eq(p.camera_rig.physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_OFF, "his camera rig is off")
	assert_false(p.camera_rig.camera.is_physics_interpolated_and_enabled(), "the camera is not interpolated")
	assert_eq(s.physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_ON, "a soldier is on")
	var late := Node3D.new()
	p.add_child(late)
	assert_eq(late.physics_interpolation_mode, Node.PHYSICS_INTERPOLATION_MODE_OFF, "a child added later is off")
	_on(false)
	assert_false(get_tree().physics_interpolation, "off again")
	assert_false(MotionSmoothing.active, "inactive")


func test_headless_runs_keep_it_off_unless_forced() -> void:
	MotionSmoothing.forced = null
	assert_true(bool(Settings.get_value("smooth_motion")), "the setting is on by default")
	assert_false(MotionSmoothing.wanted(), "headless: off")
	MotionSmoothing.apply(get_tree())
	assert_false(get_tree().physics_interpolation, "the tree does not interpolate")
	_on(true)
	assert_true(MotionSmoothing.wanted(), "forced on")


func test_a_body_is_drawn_between_ticks_and_a_teleport_is_not_swept() -> void:
	_on(true)
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	await step_ticks(5)
	# a walk: drawn behind the tick (the tests' frames land on a tick: the fraction is 0, he is drawn at the last one)
	p.router.set_injected_move(Vector2(0, 1))
	await step_ticks(30)
	var drawn := MotionSmoothing.drawn_position(p)
	var moved := p.velocity * Sim.DT
	assert_true(Vector2(moved.x, moved.z).length() > 0.03, "he walks (%.3f m a tick)" % moved.length())
	assert_true(drawn.distance_to(p.global_position) > 0.02, "drawn behind his tick (%.3f m)" % drawn.distance_to(p.global_position))
	assert_true(drawn.distance_to(p.global_position) < moved.length() * 1.5 + 0.01, "by at most a tick's move")
	# the camera follows the drawn giant: its pivot is over where he is drawn
	assert_near(MotionSmoothing.drawn_offset(p).length(), drawn.distance_to(p.global_position), 1e-4, "the offset")
	p.router.set_injected_move(Vector2.ZERO)
	await step_ticks(30)
	# a teleport by GameSession (a respawn, a fast travel): drawn where he is put at once
	GameSession.place_player(p, Transform3D(Basis.IDENTITY, Vector3(30, 0.05, 30)))
	await step_ticks(1)
	assert_true(MotionSmoothing.drawn_position(p).distance_to(p.global_position) < 0.05,
		"place_player: drawn where he was put (%.2f m off)" % MotionSmoothing.drawn_position(p).distance_to(p.global_position))
	await step_ticks(10)
	# any jump over TELEPORT_M in one tick (a debug move): the sim's watch snaps it
	var snapped := Sim.teleports_snapped
	p.global_position = Vector3(-30, 0.05, 30)
	await step_ticks(1)
	assert_true(Sim.teleports_snapped > snapped, "the watch saw it")
	assert_true(MotionSmoothing.drawn_position(p).distance_to(p.global_position) < 0.05,
		"drawn where he landed (%.2f m off)" % MotionSmoothing.drawn_position(p).distance_to(p.global_position))


func test_the_camera_frames_the_drawn_giant() -> void:
	_on(true)
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	p.router.set_injected_move(Vector2(0, 1))
	await step_ticks(40)
	await get_tree().process_frame
	assert_true(MotionSmoothing.drawn_position(p).distance_to(p.global_position) > 0.02, "drawn apart from his tick")
	# the rig's pivot comes from the drawn place: moving the drawn and tick places apart moves it with the drawn one
	assert_true(p.camera_rig._pp().distance_to(MotionSmoothing.drawn_position(p)) < 1e-4, "the rig reads the drawn giant")
	p.router.set_injected_move(Vector2.ZERO)


## The simulation's record of a short scripted fight: the giant walks, jumps and swings at a soldier who fights back.
func _run_fight() -> Array:
	Sim.reseed(Sim.DEFAULT_SEED)
	Sim.tick = 100000   # the same ticks in both runs (the AI's rhythms read them)
	var p := spawn_player(Vector3(0, 0.05, 0))
	var s := spawn_soldier(Vector3(0, 0.05, -5), 0.0, "test.det_soldier", true)
	await step_ticks(5)
	var log: Array = []
	for i in 150:
		if i == 10:
			p.router.set_injected_move(Vector2(0, 1))
		if i == 40:
			p.router.inject_edge(&"jump")
		if i == 80:
			p.router.set_injected_move(Vector2.ZERO)
			p.router.inject_edge(&"light")
		if i == 110:
			p.router.inject_edge(&"heavy")
		await step_ticks(1)
		log.append([p.global_position, p.velocity, s.global_position if is_instance_valid(s) else Vector3.INF,
			p.entity.combatant.pools.health, s.entity.combatant.pools.health if is_instance_valid(s) else -1.0])
	p.queue_free()
	if is_instance_valid(s):
		s.queue_free()
	await step_ticks(3)
	return log


func test_the_simulation_is_the_same_with_it_on_or_off() -> void:
	_on(false)
	var off: Array = await _run_fight()
	_on(true)
	var on: Array = await _run_fight()
	assert_eq(on.size(), off.size(), "the same ticks")
	var first := -1
	for i in off.size():
		if var_to_bytes(off[i]) != var_to_bytes(on[i]):
			first = i
			break
	assert_eq(first, -1, "every tick bit-identical (first difference at tick %d)" % first)
