extends IntegrationSuite
## G2 (decisions G2-4, G2-5): the towering framing's controls and its way between framings.
##   * The stick is relative to what the player sees: under the framing (locked on the Worldbreaker, and free while the
##     view drifts round the pair) its forward is the screen's forward and its right the screen's right, however far the
##     view has turned past the controls' yaw; the controls' yaw (the swing's and the lock's) stays within the lock's
##     TOWER_CONTROL_ORBIT_DEG, so a heavy still turns to the locked plate (test_f2_kneel_hits keeps its spots).
##   * The way between two framings is checked: where a crest stands across the eased way, the camera cuts to the new
##     framing instead of easing through it, and the giant's body stays in sight on every frame.
##   * The search is bounded: at most TOWER_SWEEPS_PER_FRAME sweeps a frame for the search (and the few checks of the
##     framing held and the eased point), its cost printed (G2_COST).

const WB := "res://scenes/enemies/worldbreaker.tscn"


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()


func after_each() -> void:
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
	t.entity_id = "test.g2.worldbreaker"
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


## The camera's forward and right on the ground.
static func screen_axes(cam: Camera3D) -> Array:
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	var r := cam.global_transform.basis.x
	r.y = 0.0
	return [f.normalized(), r.normalized()]


static func deg_between(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)))


func _cleanup(p: GiantPlayer, t: TitanEnemy) -> void:
	if p.targeting.locked_entity() != null:
		p.targeting.release_lock("manual")
	p.router.set_injected_move(Vector2.ZERO)
	p.queue_free()
	t.queue_free()
	await step_ticks(2)


func test_the_stick_is_relative_to_the_screen() -> void:
	var report := []
	for locked: bool in [true, false]:
		var t := await _titan(Vector3(0, 0.05, 0))
		var p := await _player(Vector3(0, 0.05, 45))
		_face(p, t.global_position)
		if locked:
			p.targeting.try_lock()
		await step_ticks(420)
		var rig := p.camera_rig
		var axes := screen_axes(rig.camera)
		var to_him := t.global_position - p.global_position
		var tag := "locked" if locked else "free"
		var turned := rad_to_deg(absf(rig.view_yaw_extra))
		var fwd := p.motor.move_dir_world(Vector2(0, 1))
		var right := p.motor.move_dir_world(Vector2(1, 0))
		var aim := rig.lock_focus_point() - p.global_position if locked else to_him   # (the lock frames a plate: his shin)
		var control_off := absf(deg_between(Vector3(-sin(rig.yaw), 0, -cos(rig.yaw)), aim))
		report.append("%s: view turned %.1f past the controls, stick forward %.2f deg off the screen's, right %.2f, controls %.1f off him" % [
			tag, turned, deg_between(fwd, axes[0]), deg_between(right, axes[1]), control_off])
		assert_near(rig.tower_weight, 1.0, 0.001, "%s: the towering framing" % tag)
		assert_true(turned > 5.0, "%s: the view has turned past the controls (%.1f deg): the test means something" % [tag, turned])
		assert_true(absf(deg_between(fwd, axes[0])) < 1.0, "%s: the stick's forward is the screen's (%.2f deg)" % [tag,
			deg_between(fwd, axes[0])])
		assert_true(absf(deg_between(right, axes[1])) < 1.0, "%s: the stick's right is the screen's (%.2f deg)" % [tag,
			deg_between(right, axes[1])])
		if locked:
			assert_true(control_off <= CameraRig.TOWER_CONTROL_ORBIT_DEG + 1.0,
				"locked: the controls' yaw (the swing's) stays on the lock's line (%.1f deg off him)" % control_off)
		# walking: the giant goes where the screen points
		var from := p.global_position
		p.router.set_injected_move(Vector2(0, 1))
		await step_ticks(90)
		var went := p.global_position - from
		p.router.set_injected_move(Vector2.ZERO)
		var axes2 := screen_axes(rig.camera)
		report.append("%s: walked %.1f m, %.1f deg off the screen's forward" % [tag, Vector2(went.x, went.z).length(),
			deg_between(went, axes2[0])])
		assert_true(Vector2(went.x, went.z).length() > 3.0, "%s: it walked (%.1f m)" % [tag, Vector2(went.x, went.z).length()])
		assert_true(absf(deg_between(went, axes2[0])) < 8.0, "%s: up the screen (%.1f deg off)" % [tag,
			deg_between(went, axes2[0])])
		await _cleanup(p, t)
	print("G2_CONTROLS ", report)


func test_without_the_framing_the_stick_is_as_it_was() -> void:
	var t := await _titan(Vector3(0, 0.05, 0))
	var p := await _player(Vector3(0, 0.05, 45))
	Settings.set_value("boss_framing", false, false)
	_face(p, t.global_position)
	p.targeting.try_lock()
	await step_ticks(120)
	var to_him := t.global_position - p.global_position
	assert_eq(p.camera_rig.tower_weight, 0.0, "no framing")
	assert_true(absf(deg_between(p.motor.move_dir_world(Vector2(0, 1)), to_him)) < 1.0,
		"locked without the framing: forward is toward the target (as before)")
	Settings.set_value("boss_framing", true, false)
	await _cleanup(p, t)


## A run of `ticks` with a crest across the way: {"cuts", "blind_frames", "most_blind"} - the frames from which the
## giant's chest is hidden behind the world.
func _watch(p: GiantPlayer, ticks: int) -> Dictionary:
	var rig := p.camera_rig
	var blind := 0
	var run := 0
	var most := 0
	var h := p.entity.combatant.height_m
	for i in ticks:
		await step_ticks(1)
		var space := p.get_world_3d().direct_space_state
		var chest := p.global_position + Vector3.UP * 0.55 * h
		var q := PhysicsRayQueryParameters3D.create(rig.camera.global_position, chest, HitQueryAdapter.OCCLUDER_MASK)
		var hidden := not space.intersect_ray(q).is_empty()
		if hidden:
			blind += 1
			run += 1
			most = maxi(most, run)
		else:
			run = 0
	return {"cuts": rig.tower_cuts, "blind_frames": blind, "most_blind": most}


func _settled(locked: bool) -> Dictionary:
	var t := await _titan(Vector3(0, 0.05, 0))
	var p := await _player(Vector3(0, 0.05, 70))
	_face(p, t.global_position)
	if locked:
		p.targeting.try_lock()
	await step_ticks(420)
	return {"p": p, "t": t}


func test_a_crest_across_the_way_the_camera_cuts() -> void:
	# 1: where the framing goes when its own arm is blocked (a pillar on the camera's arm), and the way it eases
	var s := await _settled(true)
	var p: GiantPlayer = s.p
	var rig := p.camera_rig
	var pivot := p.global_position + Vector3.UP * float(p.profile.camera_pivot_height_m) * rig.view_scale
	var cam := rig.camera.global_position
	var block := pivot.lerp(cam, 0.55)
	add_box(Vector3(5, 90, 5), Vector3(block.x, 45, block.z))
	var choice0 := rig.tower_choice
	var mid := Vector3.INF
	for i in 30:
		await step_ticks(1)
		if rig.tower_choice != choice0:
			mid = rig.tower_way_point([rig.get("_tower_want").arm, rig.get("_tower_want").side,
				rad_to_deg(float(rig.get("_tower_want").turn))], 0.5)
			break
	assert_true(mid.is_finite(), "the arm blocked, the framing moves (choice %d -> %d)" % [choice0, rig.tower_choice])
	await _cleanup(p, s.t)
	if not mid.is_finite():
		return
	# 2: the same, with a crest standing across that way: it cuts, and the giant stays in sight
	var s2 := await _settled(true)
	var p2: GiantPlayer = s2.p
	add_box(Vector3(5, 90, 5), Vector3(block.x, 45, block.z))
	var crest := mid.lerp(p2.global_position, 0.12)
	add_box(Vector3(14, maxf(crest.y + 8.0, 30.0) * 2.0, 14), Vector3(crest.x, 0, crest.z))
	var w := await _watch(p2, 240)
	print("G2_TRANSIT cuts %d, blind frames %d (most in a row %d), choice %d, arm %.2f turn %.1f" % [w.cuts,
		w.blind_frames, w.most_blind, p2.camera_rig.tower_choice, p2.camera_rig.tower_arm_k,
		rad_to_deg(p2.camera_rig.tower_turn)])
	assert_true(int(w.cuts) >= 1, "the way blocked: the camera cut (%d)" % int(w.cuts))
	assert_true(int(w.most_blind) <= 2, "the giant never hidden for more than a frame or two (%d in a row)" % int(w.most_blind))
	await _cleanup(p2, s2.t)


func test_the_search_is_bounded_and_its_cost_recorded() -> void:
	# the worst case: a box round the giant's back that leaves no framing clear, so every search tries them all
	var t := await _titan(Vector3(0, 0.05, 0))
	var p := await _player(Vector3(0, 0.05, 45))
	_face(p, t.global_position)
	p.targeting.try_lock()
	await step_ticks(200)
	var rig := p.camera_rig
	rig.tower_cost = {"frames": 0, "sweeps": 0, "usec": 0, "sweeps_max": 0, "usec_max": 0}
	add_box(Vector3(160, 120, 6), Vector3(0, 60, 45 + 12))
	add_box(Vector3(6, 120, 160), Vector3(14, 60, 45))
	add_box(Vector3(6, 120, 160), Vector3(-14, 60, 45))
	await step_ticks(300)
	var c: Dictionary = rig.tower_cost
	print("G2_COST frames %d sweeps %d (%.1f a frame, at most %d) %.0f usec a frame (at most %d usec), fallback %.2f" % [
		int(c.frames), int(c.sweeps), float(c.sweeps) / maxf(1.0, float(c.frames)), int(c.sweeps_max),
		float(c.usec) / maxf(1.0, float(c.frames)), int(c.usec_max), rig.tower_fallback])
	assert_true(int(c.frames) > 100, "the search ran (%d frames)" % int(c.frames))
	# the search's budget, the held framing's five sight lines, the eased point's two and F2's four steps
	assert_true(int(c.sweeps_max) <= CameraRig.TOWER_SWEEPS_PER_FRAME + 5 + 2 + 4 + 5,
		"at most the budget's sweeps in a frame (%d)" % int(c.sweeps_max))
	await _cleanup(p, t)
