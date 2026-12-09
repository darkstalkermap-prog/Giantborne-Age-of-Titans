extends IntegrationSuite
## U1 (docs/systems/U1.md §1.3): the HUD's mini-map on the stub level of tests/support/world_ux_fixtures.gd - hidden
## where there is no world index and when the setting is off, its size from the setting, north up with the giant at
## its centre (a place north of him above the centre, one east to the right), turning with the camera when the setting
## asks, the tracked objective held on the rim as an arrow when it is beyond the map's edge and drawn inside when
## near, the zoom keys (= and -) and their limits, the region's name under it, the places found and the "?" of one
## not found yet, the quest tracker moving under it (and back up when it is off), the actions rebindable and in the
## help, and its cost: no allocation in a frame (the kept arrays) and one draw call of its own.

const Fx := preload("res://tests/support/world_ux_fixtures.gd")
const QFx := preload("res://tests/support/quest_fixtures.gd")

var hud: Hud
var p: GiantPlayer


## OPEN1: the mini-map is off by default now; these tests turn it on at the medium size (the size it had by default)
## and put the default back after each.
func before_each() -> void:
	await super()
	Settings.set_value(HudMinimap.SETTING, "medium", false)


func after_each() -> void:
	Settings.set_value(HudMinimap.SETTING, Settings.DEFAULTS[HudMinimap.SETTING], false)
	Settings.set_value(HudMinimap.ROTATE_SETTING, false, false)
	Settings.values.erase(HudMinimap.ZOOM_SETTING)
	await super()


func _setup(at := Vector3(0, 0.05, 140)) -> HudMinimap:
	p = spawn_player(at, 0.0)
	var layer := CanvasLayer.new()
	world.add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	await get_tree().process_frame
	return hud.get_node_or_null("Minimap") as HudMinimap


func _on_level() -> void:
	Fx.install()
	GameSession.level_id = Fx.LEVEL
	GameSession.mode = GameSession.Mode.VALLEY
	p.camera_rig.yaw = 0.0
	await get_tree().process_frame
	await get_tree().process_frame


func test_shown_on_a_level_north_up_with_the_places() -> void:
	var m := await _setup()
	assert_true(m is HudMinimap, "the HUD made the mini-map from the registry")
	assert_false(m.shown(), "hidden where there is no world index (the sandbox)")
	WorldState.set_flag("discovered.test_p27_vista", true)
	await _on_level()
	assert_true(m.shown(), "shown on a level with an index")
	assert_eq(m.radius_px(), HudMinimap.SIZES_PX.medium * 0.5, "the medium size (set by before_each; OPEN1: off by default)")
	assert_eq(m.region_text(), "The South Test", "the region's name under it")
	var north := m.to_minimap(Vector2(0, 40))     # 100 m north of the giant at z 140
	var east := m.to_minimap(Vector2(100, 140))
	assert_true(north.y < -10.0 and absf(north.x) < 0.5, "north is up: a place north of him is above the centre (%s)" % north)
	assert_true(east.x > 10.0 and absf(east.y) < 0.5, "east is right (%s)" % east)
	assert_true(m.mark_count() >= 2, "the places it knows are marked (%d)" % m.mark_count())
	Settings.set_value(HudMinimap.ROTATE_SETTING, true, false)
	p.camera_rig.yaw = -PI / 2.0    # the camera faces east
	await get_tree().process_frame
	var ahead := m.to_minimap(Vector2(100, 140))
	assert_true(ahead.y < -10.0 and absf(ahead.x) < 0.5, "turning with the camera: east, ahead of it, is up (%s)" % ahead)


func test_the_zoom_keys_and_the_size_setting() -> void:
	var m := await _setup()
	await _on_level()
	assert_eq(m.zoom_level(), HudMinimap.DEFAULT_ZOOM, "the default zoom")
	var r0 := m.radius_m()
	for code: Key in [KEY_EQUAL, KEY_EQUAL, KEY_EQUAL]:
		await _key(code)
	assert_eq(m.zoom_level(), 0, "= zooms in, to the nearest view and no farther")
	assert_true(m.radius_m() < r0, "a smaller radius in metres")
	for code: Key in [KEY_MINUS, KEY_MINUS, KEY_MINUS, KEY_MINUS, KEY_MINUS]:
		await _key(code)
	assert_eq(m.zoom_level(), HudMinimap.ZOOM_M.size() - 1, "- zooms out, to the widest and no farther")
	assert_eq(HudMinimap.zoom_radius_m(1, 9), HudMinimap.ZOOM_M[1] * 3.0, "a stage-9 giant sees three times as far")
	assert_true(InputBindings.ACTIONS.has("minimap_zoom_in") and InputBindings.ACTIONS.has("minimap_zoom_out"),
		"the zoom actions are rebindable")
	assert_true(InputBindings.COMBO_ACTIONS.has("minimap_zoom_in"), "on a pad they are LT combos (never a sprint or a lock)")
	var help := "\n".join(hud.help_rows().map(func(r: Array) -> String: return str(r[0])))
	assert_true(help.contains("Mini-map: zoom in / out"), "the help shows the zoom keys")
	var tracker := hud.get_node("QuestTracker")
	var t_on: Rect2 = tracker.call("layout_regions", Vector2(1280, 720)).quest_tracker
	var mm: Rect2 = m.layout_regions(Vector2(1280, 720)).minimap
	assert_true(t_on.position.y >= mm.end.y, "the quest tracker sits under the mini-map (%s, %s)" % [t_on, mm])
	Settings.set_value(HudMinimap.SETTING, "large", false)
	await get_tree().process_frame
	assert_eq(m.radius_px(), HudMinimap.SIZES_PX.large * 0.5, "the large size")
	Settings.set_value(HudMinimap.SETTING, "off", false)
	await get_tree().process_frame
	assert_false(m.shown(), "off: hidden")
	var t_off: Rect2 = tracker.call("layout_regions", Vector2(1280, 720)).quest_tracker
	assert_eq(t_off.position.y, 14.0, "and the tracker goes back up to the corner")


## The zoom is kept like the size and the turning: the next level's HUD (a death, a reload, a door) opens at it.
func test_the_zoom_is_kept_for_the_next_level() -> void:
	var m := await _setup()
	await _on_level()
	assert_eq(m.zoom_level(), HudMinimap.DEFAULT_ZOOM, "the default zoom")
	await _key(KEY_MINUS)
	assert_eq(m.zoom_level(), HudMinimap.DEFAULT_ZOOM + 1, "- zooms out one step")
	assert_eq(HudMinimap.saved_zoom(), HudMinimap.DEFAULT_ZOOM + 1, "kept in Settings")
	hud.get_parent().queue_free()
	await get_tree().process_frame
	var layer := CanvasLayer.new()
	world.add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	await get_tree().process_frame
	var again := hud.get_node_or_null("Minimap") as HudMinimap
	assert_eq(again.zoom_level(), HudMinimap.DEFAULT_ZOOM + 1, "a new level's HUD opens at the kept zoom")
	Settings.set_value(HudMinimap.ZOOM_SETTING, 99.0, false)
	assert_eq(HudMinimap.saved_zoom(), HudMinimap.ZOOM_M.size() - 1, "a kept zoom out of range is held to the widest")
	Settings.set_value(HudMinimap.ZOOM_SETTING, "far", false)
	assert_eq(HudMinimap.saved_zoom(), HudMinimap.DEFAULT_ZOOM, "and one that is not a number is the default")


func test_the_objective_on_the_rim_and_inside() -> void:
	var m := await _setup()
	var marker := LevelMarker.new()
	marker.marker_id = "test.m.far"
	marker.position = Vector3(0, 0, -180)
	world.add_child(marker)
	QFx.install([QFx.quest("quest.test_far", [QFx.stage("go", QFx.flag_cond("test.flag.never"), 0,
		{"objective": "Go north", "marker": "test.m.far"})])])
	QFx.activate(["quest.test_far"], [], "quest.test_far")
	await _on_level()
	Quests.refresh_positions()
	for i in HudMinimap.ENEMY_FRAMES + 2:   # (the objective is gathered every ENEMY_FRAMES frames)
		await get_tree().process_frame
	assert_true(m.objective_on_rim(), "320 m away at the default zoom: held on the rim as an arrow")
	m.set_zoom(HudMinimap.ZOOM_M.size() - 1)
	for i in 2:
		await get_tree().process_frame
	assert_false(m.objective_on_rim(), "zoomed out it lies inside the map: a diamond")


## Its cost: once shown, a frame allocates nothing (the marks are kept arrays; the shader's parameters are set in
## place) - no object is made in 30 frames - and the land, the fog and the rim are one quad with one material.
func test_no_allocation_per_frame() -> void:
	var m := await _setup()
	WorldState.set_flag("discovered.test_p27_vista", true)
	await _on_level()
	for i in 3:
		await get_tree().process_frame
	m.set_process(false)
	m.set("_frame", 1)   # (between two gatherings of the places: those run every REFRESH_FRAMES)
	var before := Performance.get_monitor(Performance.OBJECT_COUNT)
	for i in 30:
		m.call("_process", 1.0 / 60.0)
	var made := Performance.get_monitor(Performance.OBJECT_COUNT) - before
	assert_true(made <= 0, "30 frames of the mini-map made no object (%d)" % made)
	var map := m.get_node("Map") as Control
	assert_true(map.material is ShaderMaterial, "the land, fog and rim: one shader")
	assert_eq(map.get_child_count(), 2, "and two children: the marks (rectangles) and the N")


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
