extends IntegrationSuite
## W1: both hands on the weapon as drawn. Over every two-handed weapon's light chain, heavy blow and guard (the hammer,
## the axe, the maul, the club's heavy blow at stage 1; the oak at stage 3), wherever the off hand holds the weapon in
## full (PoseBrainModifier.off_hold = 1: both hands on it and the haft within the off arm's reach) the off fist's centre lies on the weapon's own haft as drawn (within
## OFF_ON_HAFT x the body's scale of the line from the weapon's butt to its tip, and between them), a fist's breadth
## or more from the weapon fist; the weapon fist stays on its target, the wrists within the limit. One-handed weapons
## (the sword) never put the off hand on.

## The off fist's centre from the haft's line (stage-1 metres, x body_scale: about a haft's radius, the fist still closed
## round it - where the wrist's limit and the arm's reach leave it a little off its place), the weapon fist's from its
## target.
const OFF_ON_HAFT_M := 0.06
const FIST_ON_TARGET_M := 0.012


func _grounded(stage := 1) -> GiantPlayer:
	SkinnedRig.enable_for_tests()
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 40)
	if stage != 1:
		assert_true(p.growth.debug_set_stage(stage).ok, "stage %d" % stage)
	await step_ticks(5)
	return p


## Runs the light chain, the heavy and a guard with `id`, measuring every posed frame; returns the worst numbers.
func _measure(p: GiantPlayer, id: String) -> Dictionary:
	var rig := p.get_node("Visual") as SkinnedRig
	assert_true(bool(p.equipment.grant_weapon(id, true).get("ok", false)), "%s equipped" % id)
	await step_ticks(20)
	var mod := rig.modifier()
	var sk := rig.skeleton()
	var hand_l := sk.find_bone("hand_l")
	var w := {"frames": 0, "two": 0, "haft": 0.0, "along_lo": 1.0, "along_hi": 0.0, "gap": INF, "fist": 0.0, "wrist": 0.0,
		"shown": 0.0}
	var cb := func() -> void:
		w.frames = int(w.frames) + 1
		w.fist = maxf(float(w.fist), float(mod.stats.get("fist_error_m", 0.0)))
		w.wrist = maxf(float(w.wrist), float(mod.stats.get("wrist_deg", 0.0)))
		w.shown = maxf(float(w.shown), mod.two_w)
		if mod.two_w >= 1.0:
			w.full = int(w.get("full", 0)) + 1
		if mod.off_hold < 1.0:
			return
		w.two = int(w.two) + 1
		var seg := rig.visible_weapon_segment()
		var fist: Vector3 = seg[0]
		var tip: Vector3 = seg[1]
		var u := (tip - fist).normalized()
		var length := float(p.weapon_length)
		var butt := fist - u * mod.grip_main * length
		var hl := sk.global_transform * sk.get_bone_global_pose(hand_l)
		var off := hl * (mod._grip_local.l as Vector3)
		var on := Geometry3D.get_closest_point_to_segment(off, butt, tip)
		if off.distance_to(on) / rig.body_scale > float(w.haft):
			var st := rig.rig_state()
			var a: ActionDef = st.get("action")
			w.where = "%s ph %d f %.2f state %d lim %s" % [a.id if a else "-", int(st.get("phase", 0)), float(st.get("phase_fraction", 0)), int(st.get("state", 0)), str(mod.stats.get("arm_limited", 0))]
		w.haft = maxf(float(w.haft), off.distance_to(on) / rig.body_scale)
		var along := (on - butt).dot(u) / length
		w.along_lo = minf(float(w.along_lo), along)
		w.along_hi = maxf(float(w.along_hi), along)
		w.gap = minf(float(w.gap), on.distance_to(fist) / rig.body_scale)
	rig.posed.connect(cb)
	for i in 3:
		p.entity.combatant.pools.stamina = p.entity.combatant.pools.stamina_max
		p.router.inject_light_attack()
		await step_ticks(30)
	await TestWait.until(self, func() -> bool: return p.controller.action == null, 150)
	p.entity.combatant.pools.stamina = p.entity.combatant.pools.stamina_max
	p.router.inject_edge(&"heavy")
	await step_ticks(3)
	await TestWait.until(self, func() -> bool: return p.controller.action == null, 250)
	await step_ticks(20)
	p.router.set_injected_hold(&"block", true)
	p.router.inject_edge(&"block_press")
	await step_ticks(40)
	p.router.set_injected_hold(&"block", false)
	p.router.inject_edge(&"block_release")
	await step_ticks(30)
	rig.posed.disconnect(cb)
	return w


func _check(what: String, w: Dictionary, scale: float) -> void:
	assert_true(int(w.frames) > 150, "%s: measured (%d frames)" % [what, int(w.frames)])
	assert_true(int(w.get("full", 0)) > 20, "%s: both hands meant to be on it (%d frames)" % [what, int(w.get("full", 0))])
	assert_true(float(w.two) >= 0.8 * float(w.get("full", 0)), "%s: and the off hand on it in most of them (%d of %d frames)" % [
		what, int(w.two), int(w.get("full", 0))])
	assert_true(float(w.haft) <= OFF_ON_HAFT_M, "%s: the off fist on the haft (%.3f m from it; %s)" % [what, float(w.haft), str(w.get("where", ""))])
	assert_true(float(w.along_lo) >= -0.005 and float(w.along_hi) <= 1.005, "%s: between the butt and the tip (%.2f..%.2f)" % [
		what, float(w.along_lo), float(w.along_hi)])
	assert_true(float(w.gap) >= WeaponGrip.FIST_GAP_M * 0.9, "%s: a fist's breadth from the weapon fist (%.2f m)" % [what, float(w.gap)])
	assert_true(float(w.fist) <= FIST_ON_TARGET_M * scale, "%s: the weapon fist on its target (%.4f m)" % [what, float(w.fist)])
	assert_true(float(w.wrist) <= PoseBrainModifier.MAX_WRIST_DEG + 0.5, "%s: the wrist within the limit (%.1f)" % [what, float(w.wrist)])


func test_both_hands_stay_on_every_two_handed_weapon() -> void:
	var p := await _grounded()
	var rig := p.get_node("Visual") as SkinnedRig
	var report := PackedStringArray()
	for id: String in ["weapon.hammer", "weapon.axe", "weapon.quarry_maul", "weapon.club"]:
		var w := await _measure(p, id)
		_check("stage 1 %s" % id, w, rig.body_scale)
		report.append("%s %.3f m" % [id.trim_prefix("weapon."), float(w.haft)])
	assert_true(p.growth.debug_set_stage(3).ok, "stage 3")
	await step_ticks(5)
	var oak := await _measure(p, "weapon.tree_oak")
	_check("stage 3 weapon.tree_oak", oak, rig.body_scale)
	report.append("tree_oak %.3f m" % float(oak.haft))
	print("    test_weapon_grip_hands: the off fist's worst distance from the haft: %s" % ", ".join(report))


func test_a_one_handed_sword_keeps_the_off_hand_free() -> void:
	var p := await _grounded()
	var w := await _measure(p, "weapon.sword")
	assert_true(float(w.shown) <= 0.0, "the sword: the off hand never on it (%.2f)" % float(w.shown))
	assert_true(float(w.wrist) <= PoseBrainModifier.MAX_WRIST_DEG + 0.5, "the sword: the wrist within the limit (%.1f)" % float(w.wrist))
