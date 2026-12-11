extends IntegrationSuite
## PERF4 (docs/systems/PERF4.md): the town's frame. A skinned person poses less often the further it is from the
## camera; a titan far off and calm poses every other frame; the quests count their changes (state_revision) and the
## marks that read them wait for one; the alerts look only at the active encounters; a body at rest on the floor slides
## every REST_SLIDE_TICKS ticks and at once when anything moves it; the adaptive quality keeps (and gives back) the
## player's picture when the frames are held up by the game's own work; the shrine builds a tab without a button only
## when it is shown; the screens opened in play have their scripts loaded behind the loading screen.

const SHRINE := "res://scenes/world/shrine.tscn"
const Fx := preload("res://tests/support/quest_fixtures.gd")


func test_a_skinned_person_poses_less_often_with_its_distance_from_the_camera() -> void:
	var rig := PersonRig.new()
	rig._scale_seen = 1.0
	for row: Array in [[5.0, 1], [PersonRig.POSE_FULL_M + 1.0, 2], [PersonRig.POSE_HALF_M + 1.0, 3],
			[PersonRig.POSE_THIRD_M + 1.0, 4], [400.0, 4]]:
		rig._cam_distance = float(row[0])
		assert_eq(rig.pose_every(), int(row[1]), "%.0f m from the camera: every %d frame(s)" % [row[0], row[1]])
	rig._scale_seen = 4.0   # a bigger giant's camera stands further back: the bands are twice as far
	rig._cam_distance = PersonRig.POSE_FULL_M + 1.0
	assert_eq(rig.pose_every(), 1, "x the square root of the giant's scale: still every frame")
	rig._cam_distance = PersonRig.POSE_FULL_M * 2.0 + 1.0
	assert_eq(rig.pose_every(), 2, "and every second frame past twice the distance")
	rig.free()


func test_a_far_calm_titan_poses_every_other_frame() -> void:
	assert_eq(TitanRig.FAR_POSE_EVERY, 2, "every other frame")
	assert_true(TitanRig.FAR_POSE_M >= 100.0, "only far from the camera (%.0f m)" % TitanRig.FAR_POSE_M)
	var rig := TitanRig.new()
	assert_false(rig._far_and_calm(), "without a body in the world: every frame")
	rig.free()


func test_the_quests_count_their_changes() -> void:
	Fx.activate([])
	var before := Quests.state_revision
	WorldState.set_flag("test.perf4.flag", true)
	assert_true(Quests.state_revision > before, "a flag set moves state_revision on")
	var after_flag := Quests.state_revision
	WorldState.set_flag("test.perf4.flag", true)
	assert_eq(Quests.state_revision, after_flag, "the same value again: no change")
	await step_ticks(1)
	assert_eq(Quests.tutorial.state_revision, Quests.state_revision, "the tutorial looks at once after a change")
	Quests._memo["test.perf4"] = {}
	Quests.refresh_positions()
	assert_true(Quests._memo.is_empty(), "moved markers drop the kept objectives")


func test_the_alerts_look_only_at_the_active_encounters() -> void:
	var ed := EncounterDirector.new()
	var a := EncounterDirector.Encounter.new()
	a.id = "test.perf4.a"
	var b := EncounterDirector.Encounter.new()
	b.id = "test.perf4.b"
	ed._encounters = {a.id: a, b.id: b}
	ed._order = PackedStringArray([a.id, b.id])
	assert_eq(ed._active_encounters().size(), 0, "two dormant encounters: none active")
	var serial := EncounterDirector.Encounter.serial
	b.state = EncounterDirector.ACTIVE
	assert_true(EncounterDirector.Encounter.serial > serial, "a change of state moves the serial on")
	assert_eq(ed._active_encounters(), [b], "the active one is listed")
	var kept := EncounterDirector.Encounter.serial
	b.state = EncounterDirector.ACTIVE
	assert_eq(EncounterDirector.Encounter.serial, kept, "the same state again: no change")
	a.state = EncounterDirector.ACTIVE
	b.state = EncounterDirector.CLEARED
	assert_eq(ed._active_encounters(), [a], "and the list follows")
	ed.free()


func test_a_body_at_rest_slides_now_and_then_and_at_once_when_moved() -> void:
	var s := spawn_soldier(Vector3(4, 0.05, 0))
	await TestWait.until(self, func() -> bool: return s.is_on_floor() and s.velocity == Vector3.ZERO, 120)
	await step_ticks(3)
	assert_true(s.is_on_floor(), "standing on the floor")
	var counts: Array = []
	for i in EnemyActor.REST_SLIDE_TICKS * 2:
		await step_ticks(1)
		counts.append(s._rest_ticks)
	assert_true(counts.has(EnemyActor.REST_SLIDE_TICKS) or counts.has(EnemyActor.REST_SLIDE_TICKS - 1),
		"at rest it skips the slide for up to REST_SLIDE_TICKS ticks (%s)" % [counts])
	assert_true(counts.has(0), "and slides again after them (%s)" % [counts])
	var at := s.global_position
	s.knockback_velocity = Vector3(6, 0, 0)
	await step_ticks(1)
	assert_true(s.global_position.distance_to(at) > 0.01, "a knock slides at once")
	await TestWait.until(self, func() -> bool: return s.velocity == Vector3.ZERO and s.is_on_floor(), 240)
	s.global_position += Vector3(0, 3, 0)
	await step_ticks(1)
	assert_false(s.is_on_floor(), "set down in the air: it slides at once and falls (no floor under it)")


func _adaptive() -> Array:
	var root := LevelRoot.new()
	root.level_id = "level.test_perf4"
	add_child(root)
	var a := AdaptiveQuality.new()
	root.add_child(a)
	a.set_process(false)
	return [root, a]


func test_adaptive_quality_keeps_the_picture_when_the_game_itself_is_slow() -> void:
	assert_true(AdaptiveQuality.is_cpu_bound(40.0, 30.0), "30 of 40 ms the game's own work: CPU-bound")
	assert_false(AdaptiveQuality.is_cpu_bound(40.0, 8.0), "8 of 40 ms: the drawing holds it up")
	assert_false(AdaptiveQuality.is_cpu_bound(40.0, -1.0), "the logic not known: never CPU-bound")
	var parts := _adaptive()
	var root: LevelRoot = parts[0]
	var a: AdaptiveQuality = parts[1]
	for i in AdaptiveQuality.SLOW_WINDOWS * 3:
		a.judge(60.0, 50.0)
	assert_eq(a.scale_step, 0, "slow windows of mostly logic: the resolution is kept")
	assert_true(a.cpu_bound and a.cpu_bound_windows == AdaptiveQuality.SLOW_WINDOWS * 3, "and counted CPU-bound")
	for i in AdaptiveQuality.SLOW_WINDOWS:
		a.judge(60.0, 10.0)
	assert_eq(a.scale_step, 1, "slow windows held up by the drawing: one step down, as before")
	assert_near(root.adaptive_scale, AdaptiveQuality.SCALES[1], 0.001, "the level's view follows")
	a.judge(60.0, 50.0)
	assert_eq(a.scale_step, 0, "a CPU-bound window gives the player's picture back at once")
	assert_near(root.adaptive_scale, 1.0, 0.001, "the full picture")
	a.judge(30.0, 25.0)
	assert_false(a.cpu_bound, "a window that is not slow is not judged CPU-bound")
	a.reset()
	AdaptiveQuality.force_for_tests = true
	for i in 200:   # past START_S, then windows of 60 ms frames with 50 ms of logic
		a.add_frame(60.0, 50.0)
	assert_eq(a.scale_step, 0, "timed frames of mostly logic never step down")
	assert_true(a.cpu_bound_windows > 0, "the windows are judged CPU-bound")
	a.reset()
	for i in 200:
		a.add_frame(60.0, 10.0)
	assert_true(a.scale_step > 0 or a.useless, "timed frames of little logic try a step down (%d)" % a.scale_step)
	assert_eq(a.cpu_bound_windows, 0, "and none is judged CPU-bound")
	AdaptiveQuality.force_for_tests = false
	root.free()


func test_the_shrine_builds_a_tab_without_a_button_only_when_shown() -> void:
	InputBindings.reset_device()
	var layer := CanvasLayer.new()
	world.add_child(layer)
	var stack := ScreenStack.new()
	layer.add_child(stack)
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(1)
	var s: Shrine = (load(SHRINE) as PackedScene).instantiate()
	s.world_id = "test.perf4_shrine"
	s.shrine_id = "shrine.sandbox"
	s.position = Vector3(0, 0, -10)
	world.add_child(s)
	await step_ticks(1)
	var screen := stack.open("shrine", {"shrine": s, "player": p}) as ShrineScreen
	assert_true(screen != null, "the shrine screen opens")
	if screen == null:
		layer.queue_free()
		return
	var built: Array = []
	var waiting: Array = []
	for t in screen.tabs:
		(built if screen.is_built(t) else waiting).append(str(t.name))
	assert_true(built.has("Rest") and built.has("Grow"), "the tabs with a button are built (%s)" % [built])
	assert_true(waiting.has("Talents") and waiting.has("Loadout"), "the tabs without one wait (%s)" % [waiting])
	var talents := screen.tab("Talents")
	assert_true(talents != null and screen.is_built(talents), "asked for, a tab is built")
	var loadout_i := -1
	for i in screen.tabs.size():
		if str(screen.tabs[i].name) == "Loadout":
			loadout_i = i
	screen.show_tab(loadout_i)
	assert_true(screen.is_built(screen.tabs[loadout_i]) and screen.current_tab() == screen.tabs[loadout_i],
		"shown, a tab is built and shows")
	screen.notify_changed()   # every built tab refreshed, the waiting ones left alone
	stack.close_all()
	await get_tree().process_frame
	await get_tree().process_frame
	layer.queue_free()
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)


func test_the_screens_opened_in_play_load_their_scripts_behind_the_loading_screen() -> void:
	ScreenStack.warm_scripts()
	assert_eq(ScreenStack.warm_scripts(), 0, "once in the process")
	assert_true(ScreenStack._warm.size() >= ScreenStack.WARM_SCREENS.size() + 3,
		"the shrine's, the level-up card's and the player screen's scripts and the shrine's tabs (%d)" % ScreenStack._warm.size())
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var build := src.substr(src.find("func _build_level()"), 2000)
	assert_true(build.find("ScreenStack.warm_scripts()") > 0, "the level's build loads them (behind the loading label)")
