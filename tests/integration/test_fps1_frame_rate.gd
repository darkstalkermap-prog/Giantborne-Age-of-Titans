extends IntegrationSuite
## FPS1: the setting "Show frame rate" and its readout (FrameRateReadout). The setting is off by default and is saved
## and read back with the others; its row sits on the Settings page right under "Graphics preset" (the focus walks
## to it from there, and the Gameplay rows keep their places); switching it shows or hides the readout at once. Off,
## the readout is hidden and does not process; on, it is shown, processes, counts the real frames (_process's delta)
## and says the frames per second of the last half second and the slowest frame of the last two seconds, coloured by
## the rate. It draws on a canvas layer above every other the game makes, in the bottom-right corner, clear of every
## HUD region, the menus' footer line and the full-screen frames at every supported size; Main makes one on the title.

const MainScript := preload("res://scripts/main.gd")
const TMP := "user://test_tmp_fps1/settings.json"
const Layout := preload("res://tests/slow/test_hud_layout.gd")

var _made: Array[Node] = []


func after_each() -> void:
	Settings.set_value(FrameRateReadout.SETTING, false)
	for n in _made:
		if is_instance_valid(n):
			n.queue_free()
	_made.clear()
	for f in [TMP, TMP + ".bak", TMP + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	if DirAccess.dir_exists_absolute(TMP.get_base_dir()):
		DirAccess.remove_absolute(TMP.get_base_dir())
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	await super()


func _keep(n: Node) -> Node:
	_made.append(n)
	return n


func _readout() -> FrameRateReadout:
	var r := _keep(FrameRateReadout.new()) as FrameRateReadout
	add_child(r)
	return r


## Feeds the readout frames of `delta` seconds (synchronously: no drawn frame comes between them).
static func _frames(r: FrameRateReadout, count: int, delta: float) -> void:
	for i in count:
		r._process(delta)


static func _says(r: FrameRateReadout) -> Array:
	return [r._rate.text, r._slowest_text.text]


## The label of the settings row whose control is (or holds) `c`: the grid's cell before the control's ("" for none).
static func _label_of(c: Node) -> String:
	var cell := c
	while cell != null and not (cell.get_parent() is GridContainer):
		cell = cell.get_parent()
	if cell == null or cell.get_index() == 0:
		return ""
	var l := cell.get_parent().get_child(cell.get_index() - 1) as Label
	return l.text if l != null else ""


func test_the_setting_is_off_by_default_and_saved_with_the_others() -> void:
	assert_true(Settings.DEFAULTS.has(FrameRateReadout.SETTING), "a setting of its own")
	assert_eq(Settings.DEFAULTS[FrameRateReadout.SETTING], false, "off by default (a bool, as the other switches)")
	assert_eq(Settings.get_value(FrameRateReadout.SETTING), false, "off now")
	var kept := Settings.values.duplicate(true)
	Settings.set_value(FrameRateReadout.SETTING, true)
	assert_eq(Settings.get_value(FrameRateReadout.SETTING), true, "switched on")
	# saved as save_settings() writes the values, read back as load_settings() merges them
	var data := Settings.values.duplicate(true)
	data["schema_version"] = Settings.SCHEMA_VERSION
	DirAccess.make_dir_recursive_absolute(TMP.get_base_dir())
	assert_eq(SaveIO.write_json(TMP, data), OK, "written")
	var read := SaveIO.read_json(TMP, Settings.SCHEMA_VERSION)
	assert_true(bool(read.ok), "read back: %s" % read.message)
	assert_eq(read.data.get(FrameRateReadout.SETTING), true, "the file holds it")
	Settings.values = Settings.DEFAULTS.duplicate(true)
	assert_eq(Settings.get_value(FrameRateReadout.SETTING), false, "a fresh start is off")
	Settings._merge(read.data)
	assert_eq(Settings.get_value(FrameRateReadout.SETTING), true, "the saved choice loads")
	Settings._merge({FrameRateReadout.SETTING: "yes"})
	assert_eq(Settings.get_value(FrameRateReadout.SETTING), true, "a value of the wrong kind is ignored")
	Settings._merge({FrameRateReadout.SETTING: false})
	assert_eq(Settings.get_value(FrameRateReadout.SETTING), false, "a saved off loads")
	Settings.values = kept


func test_the_row_sits_under_the_graphics_preset_and_switches_at_once() -> void:
	# GUIDE1: the settings split into Basic and Advanced; the frame rate row is a technical one, on Advanced after
	# the camera and control rows (the graphics quality itself is on Basic).
	var pages := SettingsPages.new()
	var page := _keep(pages.build_settings()) as Control
	add_child(page)
	pages.show_sub_page("Advanced")
	var r := _readout()
	await get_tree().process_frame
	var rows := pages.settings_rows().slice(1)   # (the first row is the Basic / Advanced tab row)
	var labels: Array[String] = []
	for row: Array in rows:
		labels.append(_label_of(row[0]))
	var i := -1
	for k in labels.size():
		if labels[k].begins_with("Show frame rate"):
			i = k
	assert_true(i > 0, "the row is on the Advanced page")
	if i <= 0:
		return
	assert_eq(labels[i], SettingsPages.FRAME_RATE_TEXT, "its label")
	assert_true(labels[i].contains("how smoothly the game is running"), "with its plain explanation")
	assert_eq(labels[i - 1], "Damage numbers", "after the last control row")
	var box := rows[i][0] as CheckBox
	assert_true(box != null, "a check box")
	if box == null:
		return
	var grid := box.get_parent()
	# PERF3: the adaptive quality row follows it (its label and check box), then the sections
	var adaptive := grid.get_child(box.get_index() + 1) as Label
	assert_true(adaptive != null and adaptive.text == AdaptiveQuality.TEXT, "the adaptive quality row follows it")
	var after := grid.get_child(box.get_index() + 3) as Label
	# DESK2: the desktop build's Display section comes between (none on the Web)
	var next_section := "Display" if DisplaySettings.available() else "Saving"
	assert_true(after != null and after.text == next_section, "the %s section follows it" % next_section)
	assert_true(box.tooltip_text.contains("55") and box.tooltip_text.contains("30"), "the tooltip gives the numbers")
	assert_false(box.button_pressed, "off by default")
	assert_eq(box.text, "Off", "and says so")
	assert_false(r.visible, "the readout is hidden")
	box.button_pressed = true   # (as a click, Enter or pad A does)
	assert_eq(Settings.get_value(FrameRateReadout.SETTING), true, "the setting is on")
	assert_eq(box.text, "On", "the row says On")
	assert_true(r.visible and r.is_processing(), "the readout shows at once (no restart, not even a frame)")
	box.button_pressed = false
	assert_eq(Settings.get_value(FrameRateReadout.SETTING), false, "off again")
	assert_false(r.visible or r.is_processing(), "hidden and idle at once")


## The pause menu's focus walks from the graphics preset down to the new row, then on to the Gameplay rows.
func test_the_pause_menus_focus_reaches_it() -> void:
	var layer := _keep(CanvasLayer.new()) as CanvasLayer
	layer.layer = 10
	add_child(layer)
	var stack := ScreenStack.new()
	layer.add_child(stack)
	stack.set_anchors_preset(Control.PRESET_TOP_LEFT)
	stack.size = Vector2(1280, 720)
	var menu := stack.open("pause") as PauseMenu
	assert_true(menu != null, "the pause menu opens")
	if menu == null:
		return
	menu._show_page("Settings")
	menu._settings_pages.show_sub_page("Advanced")   # GUIDE1: the row is on the Advanced sub-page
	await get_tree().process_frame
	var rows: Array = menu.focus_rows()
	var at := -1
	for k in rows.size():
		if _label_of(rows[k][0]) == SettingsPages.FRAME_RATE_TEXT:
			at = k
	assert_true(at > 1, "a focus row of the Settings page")
	if at > 1:
		assert_eq(_label_of(rows[at - 1][0]), "Damage numbers", "the damage numbers row is above (GUIDE1)")
		assert_true(at + 1 < rows.size(), "more rows below")
	stack.close_all()
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)


func test_off_it_is_hidden_and_idle_on_it_counts_the_real_frames() -> void:
	var r := _readout()
	await get_tree().process_frame
	assert_eq(r.layer, FrameRateReadout.LAYER, "its own canvas layer")
	assert_eq(r.process_mode, Node.PROCESS_MODE_ALWAYS, "it counts while the game is paused (the menus)")
	assert_false(r.visible, "off: hidden")
	assert_false(r.is_processing(), "off: no _process at all")
	for i in 10:
		await get_tree().process_frame
	assert_eq(r._frames, 0, "off: nothing counted in 10 frames")
	Settings.set_value(FrameRateReadout.SETTING, true)
	assert_true(r.visible and r.is_processing(), "on: shown and processing")
	assert_eq(_says(r), [FrameRateReadout.WAITING, ""], "it waits for its first half second")
	for i in 40:
		await get_tree().process_frame
	# the tests run at --fixed-fps 60: each drawn frame's delta is 1/60 s
	assert_eq(_says(r), ["60 FPS", "slowest 17 ms"], "the drawn frames: 60 a second, 16.7 ms each")
	assert_eq(r._rate.get_theme_color("font_color"), UiKit.TEXT, "white")
	# the window, fed by hand within one frame (exact binary fractions: 1/64 s frames, 32 to a half second)
	Settings.set_value(FrameRateReadout.SETTING, false)
	Settings.set_value(FrameRateReadout.SETTING, true)   # (a fresh count)
	_frames(r, 24, 1.0 / 64.0)
	assert_eq(_says(r), [FrameRateReadout.WAITING, ""], "no text before the half second is up (no work per frame)")
	_frames(r, 1, 0.125)   # a hitch ends the half second: 25 frames in 0.5 s
	assert_eq(_says(r), ["50 FPS", "slowest 125 ms"], "the half second with the hitch")
	assert_eq(r._rate.get_theme_color("font_color"), FrameRateReadout.YELLOW, "yellow below 55")
	assert_eq(r._slowest_text.get_theme_color("font_color"), FrameRateReadout.YELLOW, "both texts")
	var seen: Array = []
	for half in 4:
		_frames(r, 32, 1.0 / 64.0)
		seen.append(_says(r))
	assert_eq(seen, [["64 FPS", "slowest 125 ms"], ["64 FPS", "slowest 125 ms"], ["64 FPS", "slowest 125 ms"],
		["64 FPS", "slowest 16 ms"]], "the hitch stays two seconds (four half seconds), then leaves")
	assert_eq(r._rate.get_theme_color("font_color"), UiKit.TEXT, "white again")
	_frames(r, 8, 1.0 / 16.0)
	assert_eq(_says(r), ["16 FPS", "slowest 63 ms"], "a slow half second")
	assert_eq(r._rate.get_theme_color("font_color"), UiKit.BAD, "red below 30")
	Settings.set_value(FrameRateReadout.SETTING, false)
	assert_false(r.visible or r.is_processing(), "off: hidden and idle again")


func test_it_draws_above_every_screen_in_the_free_corner() -> void:
	var r := _readout()
	Settings.set_value(FrameRateReadout.SETTING, true)
	# above every canvas layer the game's scripts make (Main's UI at 10, the beanstalk's fade at 90)
	var numbers := RegEx.create_from_string("\\blayer\\s*=\\s*(\\d+)")
	var under: Array = []
	for dir: String in ["res://scripts", "res://ui"]:
		for path in _scripts(dir):
			for m in numbers.search_all(FileAccess.get_file_as_string(path)):
				under.append(int(m.get_string(1)))
				assert_true(int(m.get_string(1)) < FrameRateReadout.LAYER, "%s's layer %s is under it" % [path, m.get_string(1)])
	assert_true(under.has(10) and under.has(90), "Main's UI layer and the fade's were found (%s)" % [under])
	# the widest it says, in the bottom-right corner of the smallest screen (1280 x 720: the window's logical size,
	# stretched; a bigger screen only has more room)
	r._rate.text = "999 FPS"
	r._slowest_text.text = "slowest 9999 ms"
	await get_tree().process_frame
	await get_tree().process_frame
	var view0 := get_viewport().get_visible_rect().size
	var drawn := r._box.get_global_rect()
	assert_near(drawn.end.x, view0.x - FrameRateReadout.RIGHT, 0.5, "against the right edge")
	assert_near(drawn.end.y, view0.y - FrameRateReadout.BOTTOM, 0.5, "and the bottom edge")
	assert_true(drawn.size.y <= PlayerScreen.BOTTOM - FrameRateReadout.BOTTOM - 2.0, "low enough (%.0f px)" % drawn.size.y)
	var from_corner := view0 - drawn.position
	# what it must leave clear: every HUD region, the stack's footer line, the full-screen frames
	var hud := Hud.new()
	var hud_layer := _keep(CanvasLayer.new()) as CanvasLayer
	add_child(hud_layer)
	hud_layer.add_child(hud)
	var stack := ScreenStack.new()
	hud_layer.add_child(stack)
	await get_tree().process_frame
	var hint := stack._hint as Control
	for view: Vector2 in Layout.SIZES:
		var rect := Rect2(view - from_corner, drawn.size)
		var size := "%dx%d" % [int(view.x), int(view.y)]
		assert_true(Rect2(Vector2.ZERO, view).encloses(rect), "on the %s screen: %s" % [size, rect])
		var regions := hud.layout_regions(view)
		var hit := PackedStringArray()
		for key: String in regions:
			if (regions[key] as Rect2).intersects(rect):
				hit.append(key)
		assert_eq(hit, PackedStringArray(), "%s: clear of every HUD region (%s)" % [size, rect])
		assert_false(HudWidget.anchored_rect(hint, view).intersects(rect), "%s: clear of the menus' footer line" % size)
		assert_true(rect.position.y >= view.y - PlayerScreen.BOTTOM, "%s: under the full-screen frames" % size)
		assert_true(rect.position.y >= view.y - MapScreen.MARGIN - 20.0, "%s: under the map's panel" % size)


func test_main_puts_one_on_the_title() -> void:
	Settings.set_value(FrameRateReadout.SETTING, true)
	GameSession.mode = GameSession.Mode.TITLE
	var main := _keep(MainScript.new())
	add_child(main)
	await get_tree().process_frame
	var found: Array = main.get_children().filter(func(n: Node) -> bool: return n is FrameRateReadout)
	assert_eq(found.size(), 1, "Main makes one")
	if found.size() != 1:
		return
	var r := found[0] as FrameRateReadout
	var ui := main.get("_layer") as CanvasLayer
	assert_true(r.layer > ui.layer, "over Main's UI layer (the title, the HUD, every screen)")
	assert_true(r.visible and r.is_processing(), "shown over the title while the setting is on")
	Settings.set_value(FrameRateReadout.SETTING, false)
	assert_false(r.visible or r.is_processing(), "and gone at once when it is switched off")


static func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out
