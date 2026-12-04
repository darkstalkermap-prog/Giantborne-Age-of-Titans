extends IntegrationSuite
## Play 1: the swing's feel - presentation only, the blow's numbers untouched. The windup coils and then drives
## into the tested arc (AttackGeometry.pose_for: the ACTIVE arc and the windup's length are the action's); the
## hit-stop's ticks are as they were, whatever the weapon; a weapon family weighs its blow (WeaponFeel: the camera's
## kick and shake, the burst); the weapon's trail draws through the blow only.

const LIGHT := "ability.light_1"
const HEAVY := "ability.heavy_1"
const STAMP := "ability.low_stamp"


func test_the_windup_coils_then_drives_into_the_arc() -> void:
	var a := GameData.get_action(LIGHT)
	assert_true(a != null and not a.arc.is_empty(), "the light swings an arc")
	var idle := Vector2(10.0, -20.0)
	var windup := Vector2(float(a.arc.windup_yaw_deg), float(a.arc.windup_pitch_deg))
	var start := Vector2(float(a.arc.yaw_start_deg), float(a.arc.pitch_start_deg))
	var at := func(f: float) -> Vector2: return AttackGeometry.pose_for(a, ActionDef.Phase.WINDUP, f, idle)
	assert_true((at.call(0.0) as Vector2).is_equal_approx(idle), "it starts from where the arm was")
	assert_true((at.call(1.0) as Vector2).is_equal_approx(start), "and ends on the arc's start (the blow takes it on)")
	var coil: Vector2 = at.call(AttackGeometry.COIL_AT)
	assert_true(coil.distance_to(start) > windup.distance_to(start) + 0.5,
		"drawn back past the windup (%.1f vs %.1f deg from the start)" % [coil.distance_to(start), windup.distance_to(start)])
	var d := AttackGeometry.DRIVE_AT
	var early := (at.call(d + 0.02) as Vector2).distance_to(at.call(d))
	var late := (at.call(1.0) as Vector2).distance_to(at.call(0.98))
	assert_true(late > 4.0 * early, "driven into the arc gathering speed (%.2f then %.2f deg a step)" % [early, late])
	for f: float in [0.0, 0.3, 0.7, 1.0]:
		assert_true(AttackGeometry.pose_for(a, ActionDef.Phase.ACTIVE, f, idle).is_equal_approx(AttackGeometry.arc_point(a, f)),
			"the blow itself is the tested arc (%.1f)" % f)


func test_the_hitstop_and_the_numbers_stay() -> void:
	assert_eq(PlayerAttack.HITSTOP_TICKS, Vector2(2.0, 5.0), "the hit-stop's ticks are as they were")
	assert_eq(PlayerAttack.HITSTOP_HEAVY, 1.5, "and a heavy's share")
	# Swing 2 (on purpose): a landed heavy holds two ticks more - 5 at stage 1 (was 3), 10 at stage 8 (was 8); a light's
	# 2 to 5 as they were
	assert_eq(PlayerAttack.HITSTOP_HEAVY_EXTRA, 2, "a heavy's two ticks more")
	assert_eq(PlayerAttack.HITSTOP_HEAVY_MAX, 10, "at most 10 (0.17 s)")
	var p := spawn_player(Vector3.ZERO)
	await step_ticks(2)
	assert_eq(p.attack.hitstop_ticks(GameData.get_action(LIGHT)), 2, "a stage-1 light holds 2 ticks")
	assert_eq(p.attack.hitstop_ticks(GameData.get_action(HEAVY)), 5, "a stage-1 heavy 5")
	var before := p.attack.hitstop_ticks(GameData.get_action(HEAVY))
	p.weapon = p.weapon.duplicate()
	p.weapon["family"] = "hammer"
	assert_eq(p.attack.hitstop_ticks(GameData.get_action(HEAVY)), before, "a heavier weapon holds no longer")


func test_a_weapon_family_weighs_its_blow() -> void:
	assert_true(WeaponFeel.weight("fists") < WeaponFeel.weight("sword") and WeaponFeel.weight("sword") < WeaponFeel.weight("axe")
		and WeaponFeel.weight("axe") < WeaponFeel.weight("club") and WeaponFeel.weight("club") < WeaponFeel.weight("hammer")
		and WeaponFeel.weight("hammer") < WeaponFeel.weight("tree"), "fists, sword, axe, club, hammer, tree: lightest to heaviest")
	assert_eq(WeaponFeel.weight("axe"), 1.0, "an axe is the measure")
	assert_eq(WeaponFeel.weight("nothing"), 1.0, "an unknown family weighs 1")


func test_the_trail_draws_only_through_the_blow() -> void:
	var a := GameData.get_action(LIGHT)
	assert_true(WeaponTrail.swinging({"action": a, "phase": ActionDef.Phase.ACTIVE, "phase_fraction": 0.5}), "through the blow")
	assert_true(WeaponTrail.swinging({"action": a, "phase": ActionDef.Phase.RECOVERY, "phase_fraction": 0.05}),
		"and the first of its follow-through")
	assert_false(WeaponTrail.swinging({"action": a, "phase": ActionDef.Phase.WINDUP, "phase_fraction": 0.9}), "not the windup")
	assert_false(WeaponTrail.swinging({"action": a, "phase": ActionDef.Phase.RECOVERY, "phase_fraction": 0.5}), "nor the settle")
	assert_false(WeaponTrail.swinging({"action": GameData.get_action(STAMP), "phase": ActionDef.Phase.ACTIVE}), "nor a stamp")
