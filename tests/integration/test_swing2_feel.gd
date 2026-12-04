extends IntegrationSuite
## Swing 2: the heavier windup reads as a deeper coil and a hold (AttackGeometry.pose_for, the skinned giant's keyed
## load: PoseBrainModifier._coil_key), and on the real giant a press during a swing's tail starts the next one on the
## cancel point's tick, a dodge cuts a heavy's tail, while a light chain's timing is as it was.

const LIGHT := "ability.light_1"
const HEAVY := "ability.heavy_1"


func test_a_heavy_coils_deeper_and_holds() -> void:
	var h := GameData.get_action(HEAVY)
	var l := GameData.get_action(LIGHT)
	var idle := Vector2(10.0, -20.0)
	var at := func(a: ActionDef, f: float) -> Vector2: return AttackGeometry.pose_for(a, ActionDef.Phase.WINDUP, f, idle)
	var hw := Vector2(float(h.arc.windup_yaw_deg), float(h.arc.windup_pitch_deg))
	var hs := Vector2(float(h.arc.yaw_start_deg), float(h.arc.pitch_start_deg))
	assert_true((at.call(h, 0.0) as Vector2).is_equal_approx(idle), "it starts from where the arm was")
	assert_true((at.call(h, 1.0) as Vector2).is_equal_approx(hs), "and ends on the arc's start")
	var coil: Vector2 = at.call(h, AttackGeometry.COIL_AT_HEAVY)
	assert_true(AttackGeometry.COIL_HEAVY > AttackGeometry.COIL, "deeper than a light's coil")
	assert_true(coil.distance_to(hs) > hw.distance_to(hs), "drawn back past the windup pose")
	var a: Vector2 = at.call(h, AttackGeometry.COIL_AT_HEAVY + 0.02)
	var b: Vector2 = at.call(h, AttackGeometry.HOLD_TO_HEAVY - 0.02)
	assert_true(a.distance_to(b) < 0.5 and b.distance_to(hs) >= a.distance_to(hs),
		"held (%.2f deg over the hold), still tightening" % a.distance_to(b))
	var early := (at.call(h, AttackGeometry.DRIVE_AT_HEAVY + 0.02) as Vector2).distance_to(at.call(h, AttackGeometry.DRIVE_AT_HEAVY))
	var late := (at.call(h, 1.0) as Vector2).distance_to(at.call(h, 0.98))
	assert_true(late > 4.0 * early, "then driven into the arc gathering speed")
	# a light's anticipation is Play 1's
	assert_true((at.call(l, AttackGeometry.COIL_AT) as Vector2).is_equal_approx(
		Vector2(float(l.arc.windup_yaw_deg), float(l.arc.windup_pitch_deg))
		+ (Vector2(float(l.arc.windup_yaw_deg), float(l.arc.windup_pitch_deg))
		- Vector2(float(l.arc.yaw_start_deg), float(l.arc.pitch_start_deg))) * AttackGeometry.COIL), "a light's coil unchanged")


func test_the_skinned_load_coils_about_the_shoulder() -> void:
	var sh := Vector3(0.3, 2.9, 0.0)
	var load := {"fist": sh + Vector3(-0.24, 0.82, 0.14), "weapon": Vector3(0.02, -0.42, 0.9).normalized(),
		"hand": Vector3(0.0, 1.0, 0.1).normalized(), "edge": Vector3.RIGHT}
	var deep := PoseBrainModifier._coil_key(load, sh, Basis.IDENTITY, true, false, PoseBrainModifier.HEAVY_COIL_DEG)
	assert_near((load.weapon as Vector3).angle_to(deep.weapon), deg_to_rad(PoseBrainModifier.HEAVY_COIL_DEG), 1e-4,
		"the weapon turned the coil's degrees")
	assert_near(((deep.fist as Vector3) - sh).length(), ((load.fist as Vector3) - sh).length(), 1e-5, "the fist about the shoulder")
	assert_true((deep.fist as Vector3).z > (load.fist as Vector3).z, "further back over the head")
	assert_true((deep.weapon as Vector3).y < (load.weapon as Vector3).y, "the weapon further down the back")
	var right := {"fist": sh + Vector3(0.04, -0.02, 0.1), "weapon": Vector3(0.3, 0.76, 0.58).normalized(),
		"hand": Vector3.UP, "edge": Vector3.DOWN}
	var side := PoseBrainModifier._coil_key(right, sh, Basis.IDENTITY, false, false, 10.0)
	assert_true((side.weapon as Vector3).z > (right.weapon as Vector3).z, "a blow from the right: the weapon further round behind")
	assert_eq(PoseBrainModifier._coil_key(load, sh, Basis.IDENTITY, true, false, 0.0), load, "no coil: the load itself")
	assert_true(PoseBrainModifier.HEAVY_LOAD_AT < PoseBrainModifier.LOAD_SHARE, "the heavy's load is reached, then held")
	# the lean as one vector: a lean with no direction is forward (_bend_spine's reading)
	assert_true(PoseBrainModifier._lean_vector(5.0, Vector3.ZERO).is_equal_approx(Vector3.FORWARD * 5.0), "forward")
	assert_true(PoseBrainModifier._lean_vector(-3.0, Vector3.LEFT * 2.0).is_equal_approx(Vector3.RIGHT * 3.0), "signed")


func test_the_real_giant_cuts_a_heavys_tail() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	await step_ticks(2)
	p.router.use_injection = true
	var c := p.controller
	var h := GameData.get_action(HEAVY)
	p.router.inject_edge(&"heavy")
	await TestWait.until(self, func() -> bool: return c.action_id() == HEAVY, 10)
	var start := Sim.tick
	var cp := h.windup_ticks + h.active_ticks + h.cancel_point_ticks(c._timeline_recovery)
	await TestWait.until(self, func() -> bool: return Sim.tick - start >= cp - 6, cp + 10)
	p.router.inject_edge(&"light")
	await TestWait.until(self, func() -> bool: return c.action != null and c.action.kind == "light", 30)
	assert_eq(c.action.kind, "light", "the buffered light took over the heavy's tail")
	assert_true(Sim.tick - start <= cp + 1, "on the cancel point (%d ticks of the heavy; its cancel point %d, its whole %d)"
		% [Sim.tick - start, cp, h.windup_ticks + h.active_ticks + c._timeline_recovery])
	# a dodge cuts the next heavy's tail from its cancel point
	await TestWait.until(self, func() -> bool: return c.state == CombatController.State.LOCOMOTION, 120)
	await step_ticks(70)   # (stamina back)
	p.router.inject_edge(&"heavy")
	await TestWait.until(self, func() -> bool: return c.action_id() == HEAVY and c.cancel_point_reached(), 120)
	assert_true(c.cancel_point_reached(), "the heavy's cancel point")
	p.router.inject_edge(&"dodge")
	await step_ticks(2)
	assert_eq(c.state, CombatController.State.DODGING, "a dodge from it")
