extends IntegrationSuite
## PERF3 (docs/systems/PERF3.md): the frame-pacing work's rules. The journal is built once an opening; the grass
## field makes a few new cells a frame and keeps its near cells; a forge's smithy and a waystone's monument are read
## once a process; the loading screen's lamp warm-up stands at the giant with no light of its own, once a level; the
## adaptive quality steps the 3D view's resolution down after slow seconds and back up after fast ones, never below
## its floor, only with its setting on.

const Fx := preload("res://tests/support/quest_fixtures.gd")
const Wux := preload("res://tests/support/world_ux_fixtures.gd")


func test_the_journal_is_built_once_an_opening() -> void:
	InputBindings.reset_device()
	var layer := CanvasLayer.new()
	add_child(layer)
	var stack := ScreenStack.new()
	stack.name = "ScreenStack"
	layer.add_child(stack)
	GameSession.level_id = Wux.LEVEL
	Fx.install([Fx.quest("quest.test_perf3", [Fx.stage("go", Fx.flag_cond("test.flag.never"), 0,
		{"objective": "Look about"})], {"display_name": "Perf Errand"})])
	Fx.activate(["quest.test_perf3"], [], "quest.test_perf3")
	var j := PlayerScreen.open_page(stack, "journal") as JournalScreen
	assert_true(j != null and stack.is_open("journal"), "the journal opens")
	if j != null:
		assert_eq(j.builds, 1, "its rows are built once (before: three times in the opening frame)")
		assert_true(j.lines().size() > 0, "and shows its rows")
		await get_tree().process_frame
		j.on_open()
		assert_eq(j.builds, 2, "a later opening builds it again (the quests may have changed)")
	stack.close_all()
	layer.queue_free()
	await get_tree().process_frame


func test_the_grass_field_makes_a_few_cells_a_frame_and_keeps_its_near_ones() -> void:
	var holder := Node3D.new()
	add_child(holder)
	var g := GrassField.new()
	g.everywhere = true
	holder.add_child(g)
	g.set_density(1.0)
	g.set_process(false)
	var at := Vector3(4, 0, 4)
	g.refill(at, GrassField.NEW_CELLS_PER_FRAME)
	assert_eq(g._cells.size(), GrassField.NEW_CELLS_PER_FRAME, "at most NEW_CELLS_PER_FRAME new cells a refill")
	assert_true(g._dirty, "the rest wait for the next frames")
	g.refill(at)
	var all := g._cells.size()
	assert_true(all > 30, "a whole refill makes the field round the camera (%d cells)" % all)
	assert_false(g._dirty, "and nothing waits")
	var near := Vector2i(0, 0)
	assert_true(g._cells.has(near), "the camera's own cell is made")
	# walk far enough to pass the cache's size: the cells far behind go, the near ones stay
	var x := 0.0
	while g._cells.size() <= GrassField.CACHE_CELLS and x < 4000.0:
		x += GrassField.CELL_M * 4.0
		g.refill(Vector3(x, 0, 4))
	var c := Vector2i(floori(x / GrassField.CELL_M), 0)
	assert_true(g._cells.has(c), "the cells round the camera stay after the cache is trimmed")
	assert_false(g._cells.has(near), "the cells far behind are dropped")
	holder.free()


func test_a_forges_smithy_and_a_waystones_monument_are_read_once() -> void:
	var a := Forge.smithy_scene()
	assert_true(a != null and a == Forge.smithy_scene(), "the smithy scene is kept, not parsed again per forge")
	var b := Waystone.monument_scene()
	assert_true(b != null and b == Waystone.monument_scene(), "the monument scene is kept, not parsed again per waystone")


func test_the_lamp_warm_up_stands_at_the_giant_once_a_level() -> void:
	var before := LightWarmUp.warmed.duplicate()
	LightWarmUp.warmed.clear()
	var level := Node3D.new()
	level.name = "Perf3Level"
	add_child(level)
	var w := LightWarmUp.place(level, Vector3(10, 2, -5))
	assert_true(w != null, "placed behind the loading screen")
	if w != null:
		assert_eq(w.light_energy, 0.0, "it lights nothing")
		assert_false(w.shadow_enabled, "casts no shadow (no lamp in the game does)")
		assert_true(w.omni_range >= 30.0, "reaches the giant, the ground round him and the camera (%.0f m)" % w.omni_range)
		assert_true(w.global_position.distance_to(Vector3(10, 2, -5)) < 3.0, "at the giant")
	LightWarmUp.remove(w)
	assert_true(LightWarmUp.place(level, Vector3.ZERO) == null, "once a level a process")
	level.free()
	LightWarmUp.warmed = before
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var hold := src.substr(src.find("func hold_until_drawn("), 1800)
	var drawn := hold.find("await get_tree().process_frame")
	assert_true(hold.find("LightWarmUp.place(") > 0 and hold.find("LightWarmUp.place(") < drawn
		and hold.find("LightWarmUp.remove(") > drawn, "the loading screen's frames draw it, then it goes")


func _adaptive() -> Array:
	var root := LevelRoot.new()
	root.level_id = "level.test_perf3"
	add_child(root)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	root.add_child(sun)
	root.set("_sun_shadows", 1)
	root.set("_shadow_base_m", 60.0)
	var a := AdaptiveQuality.new()
	root.add_child(a)
	a.set_process(false)
	return [root, a, sun]


func _windows(a: AdaptiveQuality, ms: float, n: int) -> void:
	for w in n:
		a.judge(ms)


func test_adaptive_quality_steps_down_on_slow_seconds_and_back_up_on_fast_ones() -> void:
	var before: Variant = Settings.get_value(AdaptiveQuality.SETTING)
	assert_eq(Settings.DEFAULTS.get(AdaptiveQuality.SETTING), true, "on by default")
	var parts := _adaptive()
	var root: LevelRoot = parts[0]
	var a: AdaptiveQuality = parts[1]
	var sun: DirectionalLight3D = parts[2]
	_windows(a, 30.0, 10)
	assert_eq(a.scale_step, 0, "30 frames a second: nothing changes")
	_windows(a, 60.0, AdaptiveQuality.SLOW_WINDOWS)
	assert_eq(a.scale_step, 1, "slow windows in a row: one resolution step down")
	assert_near(root.adaptive_scale, AdaptiveQuality.SCALES[1], 0.001, "the level's 3D view follows")
	a.judge(45.0)   # the trial: faster by more than GAIN asks
	assert_eq(a.scale_step, 1, "a step that helped stays")
	_windows(a, 45.0, AdaptiveQuality.SLOW_WINDOWS)
	assert_eq(a.scale_step, 2, "still slow: another step")
	a.judge(40.0)   # faster
	_windows(a, 15.0, AdaptiveQuality.UP_WINDOWS)
	assert_eq(a.scale_step, 1, "fast for long: one step back up")
	_windows(a, 15.0, AdaptiveQuality.UP_WINDOWS)
	assert_eq(a.scale_step, 0, "and the next")
	assert_near(root.adaptive_scale, 1.0, 0.001, "the preset's full picture")
	assert_true(sun.shadow_enabled, "the sun's shadows are never touched (switching them made every program again)")
	for i in 20:
		_windows(a, 200.0, AdaptiveQuality.SLOW_WINDOWS)
		a.judge(100.0)
	assert_eq(a.scale_step, AdaptiveQuality.SCALES.size() - 1, "never below its last step")
	assert_true(root.adaptive_scale >= AdaptiveQuality.SCALES.back() - 0.001, "nor the level below its floor")
	a.reset()
	_windows(a, 60.0, AdaptiveQuality.SLOW_WINDOWS)
	a.judge(59.0)   # no gain
	assert_eq(a.scale_step, 0, "a step that did not help is taken back")
	_windows(a, 60.0, AdaptiveQuality.SLOW_WINDOWS * 3)
	assert_eq(a.scale_step, 0, "and none is tried again in the level (the frames are slow for another reason)")
	_windows(a, 60.0, AdaptiveQuality.SLOW_WINDOWS)
	Settings.set_value(AdaptiveQuality.SETTING, false)
	assert_true(a.scale_step == 0 and root.adaptive_scale == 1.0 and sun.shadow_enabled, "switched off: the full picture at once")
	Settings.set_value(AdaptiveQuality.SETTING, before)
	root.free()


func test_adaptive_quality_times_only_play_with_a_display() -> void:
	var parts := _adaptive()
	var root: LevelRoot = parts[0]
	var a: AdaptiveQuality = parts[1]
	assert_false(a.enabled(), "headless: never steps (nothing is drawn)")
	AdaptiveQuality.force_for_tests = true
	assert_true(a.enabled(), "with a display (the setting on)")
	for i in 170:   # 10.2 s: START_S, then two slow windows
		a.add_frame(60.0)
	assert_eq(a.scale_step, 1, "slow frames past the start step it down")
	for i in 40:   # the next window as slow: the step did not help
		a.add_frame(60.0)
	assert_eq(a.scale_step, 0, "and it is taken back when the next window is no faster")
	a.reset()
	get_tree().paused = true
	assert_false(a._timing_now(), "paused frames are not timed")
	get_tree().paused = false
	AdaptiveQuality.force_for_tests = false
	root.free()
	assert_true(LevelRoot.RUNTIME_NODES.any(func(e: Array) -> bool: return e[0] == "AdaptiveQuality"),
		"the Valley and the world make it")


func test_the_loading_screen_draws_no_3d_until_the_warm_up() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/main.gd")
	var ready := src.substr(src.find("func _ready()"), 2600)
	var hide := ready.find("hide_3d_while_loading()")
	var shown := ready.find("get_viewport().disable_3d = not")
	assert_true(hide > 0 and hide < ready.find("await hold_until_world_ready(loading)"),
		"the 3D view is off while the world's ring streams in (its frames were up to 21 s with software GL)")
	assert_true(shown > ready.find("await hold_until_navigation_ready(nav_built)")
		and shown < ready.find("await hold_until_drawn(loading)"), "and on again for the warm-up's frames")
	var vp := get_viewport()
	var was := vp.disable_3d
	var main := Node.new()
	add_child(main)
	main.set_script(load("res://scripts/main.gd"))   # (in the tree without Main's _ready: no level, no title)
	assert_true(bool(main.call("hide_3d_while_loading")) == not was, "it says whether the view drew 3D before")
	assert_true(vp.disable_3d, "and the view draws none now")
	main.free()
	assert_eq(vp.disable_3d, was, "a load left early gives the view back")
	vp.disable_3d = was


func test_the_pause_menu_builds_its_settings_pages_when_first_shown() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var stack := ScreenStack.new()
	layer.add_child(stack)
	var menu := stack.open("pause") as PauseMenu
	assert_true(menu != null, "the pause menu opens")
	if menu != null:
		assert_true(menu._built_pages.is_empty(), "on its Main page, without building Settings or Controls")
		menu.show_page("Settings")
		assert_true(menu._built_pages.has("Settings"), "Settings is built when shown")
		assert_eq(menu.current_page(), "Settings", "and shown")
		assert_true(menu.focus_rows().size() > 3, "with its rows")
		menu.show_page("Controls")
		assert_eq(menu.current_page(), "Controls", "Controls the same")
		assert_true(menu.settings_pages() != null and menu._built_pages.size() == 2, "both built once")
	stack.close_all()
	layer.queue_free()
	await get_tree().process_frame
