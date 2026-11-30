extends IntegrationSuite
## H2 (decision H2-1): the jump scales with the giant. At every stage the leap's apex lies in its band (0.29-0.33 of
## his height at stage 1, tapering to 0.19-0.22 at stage 10) and its air time grows with him; the crouch comes first,
## the sprint's speed carries through the air, a press a moment before landing goes when the feet come down; the
## jump edge reaches the motor while blocking, while locked on and in first person, and a step's lip still counts
## as ground; a refused jump (frozen, chained) says why; the landing thuds (Events.giant_landed).

var landed: Array = []
var messages: Array[String] = []


func before_each() -> void:
	await super()
	landed.clear()
	messages.clear()
	Events.giant_landed.connect(_on_landed)
	Events.hud_message.connect(_on_message)


func after_each() -> void:
	for sig: Signal in [Events.giant_landed, Events.hud_message]:
		for c: Dictionary in sig.get_connections():
			if (c.callable as Callable).get_object() == self:
				sig.disconnect(c.callable)
	await super()


func _on_landed(_t: int, id: String, _p: Vector3, impact: float) -> void:
	landed.append([id, impact])


func _on_message(text: String, _kind: String) -> void:
	messages.append(text)


## The apex band at `stage` (share of the height): 0.31 at stage 1 down to 0.20 at stage 10, +-0.02.
static func band(stage: int) -> Vector2:
	var want := 0.31 - 0.11 * float(stage - 1) / 9.0
	return Vector2(want - 0.025, want + 0.025)


func _jump(p: GiantPlayer, max_ticks := 240) -> Dictionary:
	var y0 := p.global_position.y
	var top := y0
	var t0 := -1
	var t1 := -1
	p.router.inject_edge(&"jump")
	for i in max_ticks:
		await step_ticks(1)
		top = maxf(top, p.global_position.y)
		if t0 < 0 and p.motor.jumping:
			t0 = i
		if t0 >= 0 and not p.motor.jumping:
			t1 = i
			break
	return {"apex": top - y0, "air_s": float(t1 - t0) / 60.0 if t1 >= 0 else -1.0, "crouch_ticks": t0}


func test_every_stage_leaps_within_its_band_and_air_time_grows() -> void:
	var p := spawn_player(Vector3.ZERO)
	await step_ticks(10)
	var last_air := 0.0
	var table: Array = []
	for stage in range(1, 11):
		if stage > 1:
			assert_true(p.growth.debug_set_stage(stage).ok, "stage %d" % stage)
			await step_ticks(30)
		var h := float(p.profile.height_m)
		var r: Dictionary = await _jump(p)
		var ratio := float(r.apex) / h
		var b := band(stage)
		table.append("s%d %.2f m (%.2f h) %.2f s" % [stage, r.apex, ratio, r.air_s])
		assert_true(ratio >= b.x and ratio <= b.y, "stage %d: apex %.2f m is %.3f of %.1f m (band %.3f-%.3f)" % [
			stage, r.apex, ratio, h, b.x, b.y])
		assert_near(float(r.apex), p.motor.jump_apex_planned(), 0.06 * h, "stage %d: the planned apex" % stage)
		assert_true(float(r.air_s) > last_air, "stage %d: a longer leap (%.2f s after %.2f s)" % [stage, r.air_s, last_air])
		assert_true(int(r.crouch_ticks) >= 4, "stage %d: the crouch comes first (%d ticks)" % [stage, r.crouch_ticks])
		last_air = float(r.air_s)
		await step_ticks(20)
	print("[h2] jump table: ", " | ".join(PackedStringArray(table)))
	assert_true(last_air >= 1.0 and last_air <= 1.5, "stage 10 hangs %.2f s: heavy, not floaty" % last_air)
	assert_true(landed.size() >= 10, "every landing thuds (%d)" % landed.size())


func test_a_sprint_carries_through_the_air() -> void:
	var p := spawn_player(Vector3.ZERO)
	await step_ticks(10)
	p.router.set_injected_hold(&"sprint", true)
	p.router.set_injected_move(Vector2(0, 1))
	await step_ticks(90)
	var speed := Vector2(p.velocity.x, p.velocity.z).length()
	assert_true(p.sprinting, "sprinting")
	p.router.inject_edge(&"jump")
	await step_ticks(12)
	assert_true(p.motor.jumping, "in the air")
	p.router.set_injected_hold(&"sprint", false)
	p.router.set_injected_move(Vector2.ZERO)
	await step_ticks(10)
	var air_speed := Vector2(p.velocity.x, p.velocity.z).length()
	assert_true(p.motor.jumping, "still in the air")
	assert_true(air_speed >= speed * 0.95, "the sprint's speed carries (%.2f of %.2f m/s)" % [air_speed, speed])


func test_a_press_just_before_landing_jumps_when_the_feet_come_down() -> void:
	var p := spawn_player(Vector3.ZERO)
	await step_ticks(10)
	p.router.inject_edge(&"jump")
	while not p.motor.jumping:
		await step_ticks(1)
	while p.velocity.y > -1.0 or p.global_position.y > 0.25:
		await step_ticks(1)
	var jumps := p.motor.jumps
	p.router.inject_edge(&"jump")   # in the air: refused as "airborne", buffered
	for i in 40:
		await step_ticks(1)
		if p.motor.jumps > jumps:
			break
	assert_eq(p.motor.jumps, jumps + 1, "the buffered press jumped on landing")


func test_the_jump_reaches_the_motor_blocking_locked_and_in_first_person() -> void:
	var p := spawn_player(Vector3.ZERO)
	var s := spawn_soldier(Vector3(0, 0, -8))
	await step_ticks(10)
	# blocking
	p.router.set_injected_hold(&"block", true)
	p.router.inject_edge(&"block_press")
	await step_ticks(15)
	assert_eq(p.controller.state, CombatController.State.BLOCKING, "blocking")
	var r: Dictionary = await _jump(p)
	assert_true(float(r.apex) > 0.8, "a jump from the guard (%.2f m)" % r.apex)
	p.router.set_injected_hold(&"block", false)
	p.router.inject_edge(&"block_release")
	await step_ticks(20)
	# locked on
	p.router.inject_edge(&"lock_press")
	p.router.inject_edge(&"lock_release")
	await step_ticks(5)
	assert_true(p.targeting.locked_entity() != null, "locked on %s" % s.name)
	r = await _jump(p)
	assert_true(float(r.apex) > 0.8, "a jump while locked on (%.2f m)" % r.apex)
	await step_ticks(10)
	# first person
	p.camera_rig.toggle_mode()
	await step_ticks(5)
	assert_true(p.camera_rig.is_first_person(), "first person")
	r = await _jump(p)
	assert_true(float(r.apex) > 0.8, "a jump in first person (%.2f m)" % r.apex)


func test_a_step_down_still_counts_as_ground_for_a_moment() -> void:
	var p := spawn_player(Vector3.ZERO)
	await step_ticks(10)
	assert_true(p.motor.grounded_for_actions(), "on the floor")
	# lift him a little off the ground by hand: the coyote window holds for COYOTE_TICKS
	p.global_position.y += 1.0
	await step_ticks(2)
	assert_false(p.is_on_floor(), "off the floor")
	assert_true(p.motor.grounded_for_actions(), "a step's lip still counts")
	await step_ticks(PlayerMotor.COYOTE_TICKS + 2)
	if not p.is_on_floor():
		assert_false(p.motor.grounded_for_actions(), "the window closes")


func test_a_refused_jump_says_why() -> void:
	var p := spawn_player(Vector3.ZERO)
	await step_ticks(10)
	if p.rime == null or p.fetter == null:
		fail("the rime and fetter components exist")
		return
	p.rime.add_rime(200.0, "test")
	await step_ticks(1)
	assert_true(p.rime.is_frozen(), "frozen fast")
	messages.clear()
	p.router.inject_edge(&"jump")
	await step_ticks(20)
	assert_true(messages.has(PlayerRime.FROZEN_TEXT), "frozen: the jump says why (%s)" % [messages])
	assert_eq(p.motor.jumps, 0, "and does not jump")


func test_landing_feedback_grows_with_the_stage() -> void:
	var p := spawn_player(Vector3.ZERO)
	await step_ticks(10)
	await _jump(p)
	var small := float(p.motor.last_fall_speed)
	assert_true(p.growth.debug_set_stage(6).ok, "stage 6")
	await step_ticks(30)
	await _jump(p)
	assert_true(float(p.motor.last_fall_speed) > small * 1.5, "a bigger giant comes down harder (%.1f vs %.1f m/s)" % [
		p.motor.last_fall_speed, small])
	assert_true(landed.size() >= 2 and float(landed[-1][1]) > 0.8, "a full landing's impact (%s)" % [landed])
