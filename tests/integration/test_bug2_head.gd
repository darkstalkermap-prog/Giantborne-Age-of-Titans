extends IntegrationSuite
## BUG2: the giant's head no longer vanishes while the camera's arm grows back. The camera used to slide along the
## lengthened arm (a zoom out, a growth, a wall left behind), which put it right behind his head - and the camera then
## hid the head's render layer until the arm was half out again (a second or so of a headless giant).


func _grounded_player(pos: Vector3) -> GiantPlayer:
	var p := spawn_player(pos, 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	await step_ticks(60)
	return p


func _head_drawn(p: GiantPlayer) -> bool:
	return (p.camera_rig.camera.cull_mask & (1 << (CameraRig.HEAD_LAYER - 1))) != 0


## The frames (of `ticks`) the head was not drawn.
func _hidden_frames(p: GiantPlayer, ticks: int) -> int:
	var n := 0
	for i in ticks:
		await step_ticks(1)
		if not _head_drawn(p) or p.camera_rig.head_hidden:
			n += 1
	return n


func test_hides_head_side_rule() -> void:
	assert_true(CameraRig.hides_head_side(0.9, 1.0, 0.85), "an arm under 1.2 radii hides the head")
	assert_true(CameraRig.hides_head_side(6.0, 0.4, 0.85), "the camera right behind the head hides it")
	assert_false(CameraRig.hides_head_side(6.0, 0.85, 0.85), "out over the shoulder: the head shows")


func test_zooming_out_keeps_the_head() -> void:
	var p := await _grounded_player(Vector3(0, 0.05, 0))
	for i in 20:
		p.camera_rig.zoom(-1)
	await step_ticks(90)
	assert_true(_head_drawn(p), "zoomed in, the head shows")
	var before := p.camera_rig.current_distance
	for i in 20:
		p.camera_rig.zoom(1)
	var hidden := await _hidden_frames(p, 120)
	assert_true(p.camera_rig.current_distance > before + 1.0, "the arm grew out (%.2f -> %.2f m)" % [before, p.camera_rig.current_distance])
	assert_eq(hidden, 0, "the head stays drawn while the arm grows out")


func test_growing_keeps_the_head() -> void:
	var p := await _grounded_player(Vector3(0, 0.05, 0))
	assert_true(_head_drawn(p), "stage 1: the head shows")
	assert_true(p.growth.debug_set_stage(3).ok, "grown two stages at once")
	var hidden := await _hidden_frames(p, 150)
	assert_eq(hidden, 0, "the head stays drawn while the camera backs off for the bigger giant")
	assert_true(p.camera_rig.current_distance > 6.0, "the arm reached the bigger giant's distance (%.2f m)" % p.camera_rig.current_distance)


func test_the_head_comes_back_soon_after_a_wall() -> void:
	var p := await _grounded_player(Vector3(0, 0.05, 0))
	var wall := add_box(Vector3(10, 10, 1), Vector3(0, 5, 1.6))   # right behind him: the arm pressed short
	await step_ticks(3)
	assert_true(p.camera_rig.head_hidden, "pressed against the wall the head is hidden (as before)")
	wall.queue_free()
	var hidden := 0
	for i in 90:
		await step_ticks(1)
		if p.camera_rig.head_hidden:
			hidden += 1
	assert_false(p.camera_rig.head_hidden, "the head is back")
	assert_true(hidden <= 12, "back within a fifth of a second of the wall going (%d frames)" % hidden)


## A growth at a stone: the stage's numbers at once, the body swelling from the old size (GrowthMoment).
func test_a_growth_at_a_stone_keeps_the_head() -> void:
	var p := await _grounded_player(Vector3(0, 0.05, 0))
	for to: int in [2, 3, 4]:
		var k_old := PlayerGrowth.body_scale_for(p.profile)
		assert_true(p.growth.debug_set_stage(to).ok, "stage %d" % to)
		GrowthMoment.begin(p, k_old, PlayerGrowth.body_scale_for(p.profile), to)
		var hidden := await _hidden_frames(p, 240)
		assert_eq(hidden, 0, "growing to stage %d the head stays drawn" % to)
