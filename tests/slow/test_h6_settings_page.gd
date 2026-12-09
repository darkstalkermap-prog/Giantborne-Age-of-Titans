extends IntegrationSuite
## H6 (the H4 weak point "the settings page scrolls sideways for its long labels"): the Settings page's label column
## is SettingsPages.LABEL_W wide and its long labels wrap onto a second line, so in the pause menu at 1280 x 720 the
## page fits its width - no sideways scroll bar - with every label whole and every row's control beside it.

var stack: ScreenStack


func before_each() -> void:
	await super()
	var layer := CanvasLayer.new()
	layer.layer = 10
	world.add_child(layer)
	stack = ScreenStack.new()
	stack.name = "ScreenStack"
	layer.add_child(stack)
	stack.set_anchors_preset(Control.PRESET_TOP_LEFT)
	stack.size = Vector2(1280, 720)


func after_each() -> void:
	if is_instance_valid(stack):
		stack.close_all()
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	await super()


func test_the_settings_page_fits_its_width_and_wraps_its_long_labels() -> void:
	var menu := stack.open("pause") as PauseMenu
	assert_true(menu != null, "the pause menu opens")
	if menu == null:
		return
	menu._show_page("Settings")
	menu.settings_pages().show_sub_page("Advanced")   # GUIDE1: the long labels are on the Advanced sub-page
	for i in 6:
		await get_tree().process_frame
	var page := (menu._pages["Settings"] as Node).get_node("Advanced") as ScrollContainer
	assert_true(page != null and page.is_visible_in_tree(), "the Settings page shows")
	if page == null:
		return
	var grid := page.get_child(0) as GridContainer
	assert_true(grid.size.x <= page.size.x + 0.5, "the rows fit the page's width (%.0f of %.0f)" % [grid.size.x, page.size.x])
	assert_false(page.get_h_scroll_bar().visible, "no sideways scroll bar")
	var wrapped := PackedStringArray()
	var bad := PackedStringArray()
	for k in range(0, grid.get_child_count(), 2):
		var l := grid.get_child(k) as Label
		var right := grid.get_child(k + 1) as Control if k + 1 < grid.get_child_count() else null
		if l == null or l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			continue   # a section's title
		if l.get_line_count() > 1:
			wrapped.append(l.text)
		if l.get_visible_line_count() < l.get_line_count():
			bad.append("'%s' is cut (%d of %d lines)" % [l.text, l.get_visible_line_count(), l.get_line_count()])
		if l.size.x > SettingsPages.LABEL_W + 1.0:
			bad.append("'%s' is wider than the column (%.0f)" % [l.text, l.size.x])
		if right != null and right.get_global_rect().end.x > page.get_global_rect().end.x + 0.5:
			bad.append("'%s''s control runs past the page's edge" % l.text)
	assert_eq(bad, PackedStringArray(), "every label whole, in its column, its control beside it")
	assert_true(wrapped.has("Smooth motion (draw movement between the game's ticks)"),
		"the long labels wrap (%s)" % [wrapped])


## A slider moved with keys, the pad or the wheel (no drag) writes the settings file a moment after its last step,
## while the menu stays open (the title screen is never closed; a browser tab can be closed with the menu open).
func test_a_slider_change_is_saved_without_closing_the_menu() -> void:
	var menu := stack.open("pause") as PauseMenu
	assert_true(menu != null, "the pause menu opens")
	if menu == null:
		return
	menu._show_page("Settings")
	await get_tree().process_frame
	var page := menu._pages["Settings"] as Control   # GUIDE1: Basic and Advanced sub-pages under it
	var sliders := page.find_children("*", "HSlider", true, false)
	assert_true(sliders.size() >= 5, "the volume sliders and the others (%d)" % sliders.size())
	var s := sliders[0] as HSlider
	var save := s.get_node_or_null("Save") as Timer
	assert_true(save != null, "the slider's save timer")
	if save == null:
		return
	var was := s.value
	s.value = 0.5 if absf(was - 0.5) > 0.01 else 0.25
	assert_true(Settings._unsaved, "the change is applied, not yet written")
	assert_false(save.is_stopped(), "the save is due")
	await _frames_until(func() -> bool: return not Settings._unsaved, 120)
	assert_false(Settings._unsaved, "written a moment after the last step, with the menu still open")
	assert_true(stack.is_open("pause"), "the menu is still open")
	s.value = was
	await _frames_until(func() -> bool: return not Settings._unsaved, 120)


## (the pause menu pauses the game, so this waits on drawn frames, not the game's ticks)
func _frames_until(cond: Callable, max_frames: int) -> void:
	for i in max_frames:
		if cond.call():
			return
		await get_tree().process_frame
