extends IntegrationSuite
## W2: the drawn swing's body. Over the light chain and the heavy blow of every weapon family at its fit stage (and
## the fists' guard), on the skinned body (PoseBrainModifier):
##   - the rear hand stays on the haft through every two-handed swing (off_hold = 1 wherever both hands are on it in
##     full: the shoulders turn and the lead grip is pulled in rather than the rear hand letting go);
##   - on a light swing the weapon arm is bent outside the strike (the top of the windup, the stroke's first and last
##     frames, the follow-through): never within ELBOW_STRAIGHT_DEG of straight, where the round-1 swing held the arm
##     out at full stretch from the windup's top to the recovery;
##   - the drawn weapon still matches the hit area at every active frame of a fitted weapon: within MAX_ANGLE_DEG of
##     the tested segment (the contract's own 15 degrees, tests/slow/test_skinned_rig_motion.gd) and the outer half of
##     the visible weapon within OUTER_RADII x the hit radius of it;
##   - the fists' guard (block "fists") holds both fists up before the face, the forearms upright.
## Presentation only: the tested segment is the simulation's own (GiantPlayer.weapon_segment_global), unchanged.

## The weapon families at the stage they fit (the sword at 1 and the oak at 3 are fitted; the pine and the fists at 4).
const WEAPONS := [["weapon.sword", 1], ["weapon.club", 1], ["weapon.hammer", 1], ["weapon.axe", 1],
	["weapon.quarry_maul", 1], ["weapon.cinder_maul", 1], ["weapon.tree_oak", 3], ["weapon.tree_pine", 4]]
## The angle between the upper arm's and the forearm's bones on the rig; this skeleton's arm reads about 22 degrees at
## full stretch (its bones are not collinear), so the bound is that plus a clear bend.
const ELBOW_STRAIGHT_DEG := 40.0
const MAX_ANGLE_DEG := 15.0
const OUTER_RADII := 1.0
## Where a light swing's arm must be bent: the windup from this fraction on, the active phase before / after these.
const WINDUP_FROM := 0.4
const ACTIVE_EDGE := [0.05, 0.95]


func _grounded() -> GiantPlayer:
	SkinnedRig.enable_for_tests()
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 40)
	await step_ticks(5)
	return p


## The angle between the upper arm and the forearm bones of `side`.
static func _flex(sk: Skeleton3D, side: String) -> float:
	var u := sk.get_bone_global_pose(sk.find_bone("upperarm_" + side)).origin
	var e := sk.get_bone_global_pose(sk.find_bone("lowerarm_" + side)).origin
	var w := sk.get_bone_global_pose(sk.find_bone("hand_" + side)).origin
	return rad_to_deg((e - u).angle_to(w - e))


func test_swing_body_every_family() -> void:
	var p := await _grounded()
	var rig := p.get_node("Visual") as SkinnedRig
	var stage := 1
	for spec: Array in WEAPONS:
		if int(spec[1]) != stage:
			stage = int(spec[1])
			assert_true(p.growth.debug_set_stage(stage).ok, "stage %d" % stage)
			await step_ticks(5)
		var id := str(spec[0])
		assert_true(bool(p.equipment.grant_weapon(id, true).get("ok", false)), "%s equipped" % id)
		await step_ticks(20)
		var mod := rig.modifier()
		var sk := rig.skeleton()
		var w := {"two": 0, "hold": 1.0, "hold_at": "", "bent": 0, "flex": 999.0, "flex_at": "", "active": 0, "ang": 0.0,
			"ang_at": "", "out": 0.0, "out_at": ""}
		var cb := func() -> void:
			var st := rig.rig_state()
			var a: ActionDef = st.get("action")
			if a == null or a.hit_shape != "weapon_arc":
				return
			var ph := int(st.get("phase", 0))
			var f := float(st.get("phase_fraction", 0.0))
			var at := "%s ph %d f %.2f" % [a.id, ph, f]
			if mod.two_w >= 0.99:
				w.two = int(w.two) + 1
				if mod.off_hold / mod.two_w < float(w.hold):
					w.hold = mod.off_hold / mod.two_w
					w.hold_at = at
			var light := a.id.contains("light")
			var outside := (ph == ActionDef.Phase.WINDUP and f >= WINDUP_FROM) or ph == ActionDef.Phase.RECOVERY \
				or (ph == ActionDef.Phase.ACTIVE and (f < float(ACTIVE_EDGE[0]) or f > float(ACTIVE_EDGE[1])))
			if light and outside:
				w.bent = int(w.bent) + 1
				var fl := _flex(sk, "r")
				if fl < float(w.flex):
					w.flex = fl
					w.flex_at = at
			if ph == ActionDef.Phase.ACTIVE and float(mod.stats.get("arc", 0.0)) >= 0.999:
				w.active = int(w.active) + 1
				var seg := p.weapon_segment_global(a, f)
				var vis := rig.visible_weapon_segment()
				var vdir: Vector3 = (vis[1] as Vector3) - (vis[0] as Vector3)
				var ang := rad_to_deg(vdir.angle_to(seg[1] - seg[0]))
				if ang > float(w.ang):
					w.ang = ang
					w.ang_at = at
				var out := TipMatching.outer_half_deviation(vis[0], vdir.normalized(), vdir.length(), seg[0], seg[1]) \
					/ p.weapon_hit_radius()
				if out > float(w.out):
					w.out = out
					w.out_at = at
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
		rig.posed.disconnect(cb)
		print("SWING_BODY %s stage %d: hold %.2f (%s) flex %.1f (%s) angle %.1f (%s) outer %.2f radii (%s)" % [id, stage,
			float(w.hold), str(w.hold_at), float(w.flex), str(w.flex_at), float(w.ang), str(w.ang_at), float(w.out),
			str(w.out_at)])
		if id != "weapon.sword":
			assert_true(int(w.two) > 0,"%s: both hands go on the haft in some swing" % id)
		assert_true(float(w.hold) >= 0.999, "%s: the rear hand stays on the haft through every two-handed swing (off_hold %.2f at %s)" % [id, float(w.hold), str(w.hold_at)])
		assert_true(int(w.bent) > 20, "%s: the light swings' bent frames were measured (%d)" % [id, int(w.bent)])
		assert_true(float(w.flex) > ELBOW_STRAIGHT_DEG, "%s: the weapon arm is bent outside the strike (%.1f at %s)" % [id, float(w.flex), str(w.flex_at)])
		assert_true(int(w.active) > 10, "%s: active frames measured (%d)" % [id, int(w.active)])
		assert_true(float(w.ang) <= MAX_ANGLE_DEG, "%s: the drawn weapon within %.0f degrees of the hit area (%.1f at %s)" % [id, MAX_ANGLE_DEG, float(w.ang), str(w.ang_at)])
		assert_true(float(w.out) <= OUTER_RADII, "%s: the outer half within the hit radius (%.2f radii at %s)" % [id, float(w.out), str(w.out_at)])


## The fists' high guard: both fists up before the face (above the shoulders, in front of the chest, either side of
## the centre line), the forearms upright and the elbows down and in.
func test_fists_guard_high() -> void:
	var p := await _grounded()
	var rig := p.get_node("Visual") as SkinnedRig
	assert_true(p.growth.debug_set_stage(4).ok, "stage")
	await step_ticks(5)
	assert_true(bool(p.equipment.grant_weapon("weapon.fists", true).get("ok", false)), "fists equipped")
	await step_ticks(20)
	p.router.set_injected_hold(&"block", true)
	p.router.inject_edge(&"block_press")
	await step_ticks(40)
	var sk := rig.skeleton()
	var mod := rig.modifier()
	# the modified pose is read where the rig hands it over (outside the pass the skeleton holds the animation's)
	var got := {}
	var cb := func() -> void:
		for side: String in ["r", "l"]:
			got[side] = [mod._to_body(sk.get_bone_global_pose(sk.find_bone("upperarm_" + side)).origin),
				mod._to_body(sk.get_bone_global_pose(sk.find_bone("lowerarm_" + side)).origin),
				mod._to_body(sk.get_bone_global_pose(sk.find_bone("hand_" + side)).origin)]
	rig.posed.connect(cb)
	await step_ticks(2)
	rig.posed.disconnect(cb)
	assert_true(got.size() == 2, "the guard was posed")
	for side: String in got:
		var sh: Vector3 = got[side][0]
		var e: Vector3 = got[side][1]
		var h: Vector3 = got[side][2]
		var fore := (h - e).normalized()
		assert_true(h.y > sh.y, "%s fist above the shoulder (%.2f over %.2f)" % [side, h.y, sh.y])
		assert_true(h.z < sh.z - 0.15, "%s fist before the chest (%.2f, shoulder %.2f)" % [side, h.z, sh.z])
		assert_true(absf(h.x) < absf(sh.x), "%s fist inside the shoulder's line (%.2f, shoulder %.2f)" % [side, h.x, sh.x])
		assert_true(fore.y > 0.75, "%s forearm upright (%s)" % [side, str(fore)])
		assert_true(e.y < h.y, "%s elbow below the fist" % side)
	p.router.set_injected_hold(&"block", false)
	p.router.inject_edge(&"block_release")
	await step_ticks(10)


## The soldier's cuts (PersonRig, W2): through the stroke and the follow-through the free hand stays before the body
## (in front of the left shoulder, not hung out to the side), the spine bends into the cut, and over the recovery's
## first part the weapon arm folds (the follow-through), where the round-1 recovery straightened it back to rest; the
## tested swing is unchanged (test_people_render checks the outer half against the capsule).
func test_soldier_cut_body() -> void:
	PersonRig.enable_for_tests()
	var stand := Node3D.new()
	stand.position = Vector3(0, 0.05, 6)
	world.add_child(stand)
	stand.add_to_group("player")
	for id: String in ["ability.soldier_slash", "ability.soldier_chop"]:
		var e := TestSpawn.enemy(world, "res://scenes/enemies/soldier.tscn", Vector3(0, 0.05, 0), "test.cut_" + id, false, PI)
		await step_ticks(30)
		var rig := e.rig as PersonRig
		assert_true(rig.skinned(), "the soldier is skinned")
		var act := GameData.get_action(id)
		if not e.controller.library.has(id):
			e.controller.add_action(act)
		var w := {"n": 0, "out": -9.0, "out_at": "", "fold": 0.0, "rec": 0}
		var cb := func() -> void:
			var st := rig.rig_state()
			if st.get("action") == null:
				return
			var ph := int(st.get("phase", 0))
			var f := float(st.get("phase_fraction", 0.0))
			var sk := rig.model().skeleton()
			var b := e.global_transform.affine_inverse() * sk.global_transform
			var shl := b * sk.get_bone_global_pose(sk.find_bone("upperarm_l")).origin
			var hl := b * sk.get_bone_global_pose(sk.find_bone("hand_l")).origin
			if ph == ActionDef.Phase.ACTIVE or (ph == ActionDef.Phase.RECOVERY and f < 0.4) \
					or (ph == ActionDef.Phase.WINDUP and f > 0.3):
				w.n = int(w.n) + 1
				# how far the free hand is out past its shoulder's line (actor space: +X right)
				var out := shl.x - hl.x
				if out > float(w.out):
					w.out = out
					w.out_at = "ph %d f %.2f" % [ph, f]
			if ph == ActionDef.Phase.RECOVERY and f > 0.1 and f < 0.35:
				w.rec = int(w.rec) + 1
				w.fold = maxf(float(w.fold), _flex(sk, "r"))
		rig.posed.connect(cb)
		e.controller.request(&"attack", {"action_id": id})
		await step_ticks(150)
		rig.posed.disconnect(cb)
		assert_true(int(w.n) > 10 and int(w.rec) > 3, "%s: frames measured (%d, %d)" % [id, int(w.n), int(w.rec)])
		assert_true(float(w.out) < 0.12, "%s: the free hand before the body, not out to the side (%.2f m past the shoulder at %s)" % [id, float(w.out), str(w.out_at)])
		assert_true(float(w.fold) > 100.0, "%s: the weapon arm folds in the follow-through (%.1f)" % [id, float(w.fold)])
		e.queue_free()
		await step_ticks(2)
