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
