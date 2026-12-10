extends IntegrationSuite
## BUG2 (the owner: "I want the option of putting permanent toggles to the right of my bar or going up the right side
## for throws, walking over people, and eating"): the HUD's quick toggles (HudQuickToggles) - THROW, TRAMPLE, EAT -
## are the settings themselves (throws, gentle_townsfolk inverted, giant_diet off / the kept diet), switched by a click
## or a tap on a tile and by their keys (X, Z, N); the Settings rows follow them; "Quick toggles" puts them next to the
## bar (the default), up the right side or nowhere, clear of every other HUD region on a desktop's and a phone's screen.

const VIEWS := [Vector2(1280, 720), Vector2(1920, 1080), Vector2(1366, 768), Vector2(2560, 1440),
	Vector2(1558, 720), Vector2(1280, 2770)]   # (the last two: a phone held sideways and upright - the canvas keeps 720 x 1280)
const KEYS := ["quick_toggles", "throws", "gentle_townsfolk", "giant_diet", "giant_diet_kept", "minimap", "hud_style"]

var messages: Array = []


func before_each() -> void:
	await super()
	messages.clear()
	Events.hud_message.connect(_on_message)


func after_each() -> void:
	if Events.hud_message.is_connected(_on_message):
		Events.hud_message.disconnect(_on_message)
	for key: String in KEYS:
		Settings.set_value(key, Settings.DEFAULTS[key], false)
	await super()


func _on_message(text: String, _kind: String) -> void:
	messages.append(text)


func _hud() -> Hud:
	var layer := CanvasLayer.new()
	world.add_child(layer)
	var hud := Hud.new()
	layer.add_child(hud)
	return hud


func _toggles(hud: Hud) -> HudQuickToggles:
	return hud.get_node("QuickToggles") as HudQuickToggles


func test_the_defaults_and_the_keys() -> void:
	assert_eq(Settings.DEFAULTS.quick_toggles, "bar", "the toggles sit next to the bar by default")
	assert_true(bool(Settings.DEFAULTS.throws), "throwing is on by default")
	var hud := _hud()
	await get_tree().process_frame
	var qt := _toggles(hud)
	assert_true(qt != null, "the HUD has the quick toggles")
	var st := qt.tile_states()
	assert_eq([st.throws.on, st.trample.on, st.eat.on], [true, false, true],
		"THROW on, TRAMPLE off (townsfolk step aside), EAT on (sheep and food)")
	assert_eq([st.throws.state, st.trample.state, st.eat.state], ["ON", "OFF", "ON"], "each says ON or OFF")
	for id: String in HudQuickToggles.IDS:
		assert_true(bool(st[id].shown), "%s shows" % id)
		assert_true(str(st[id].tooltip) != "", "%s explains itself" % id)
	# the keys: X, Z, N, used by nothing else
	var defaults: Dictionary = GameData.get_record("input.default").get("actions", {})
	var want := {"toggle_throws": "X", "toggle_trample": "Z", "toggle_eating": "N"}
	for action: String in want:
		assert_true(InputBindings.ACTIONS.has(action) and InputBindings.LABELS.has(action), "%s is a bindable action" % action)
		assert_eq(defaults.get(action), [{"key": want[action]}], "%s is %s by default" % [action, want[action]])
		for other: String in defaults:
			if other == action:
				continue
			for ev: Dictionary in defaults[other]:
				assert_false(str(ev.get("key", "")) == want[action], "%s's key is not also %s's" % [action, other])
	assert_eq([st.throws.key, st.trample.key, st.eat.key], ["X", "Z", "N"], "each tile names its key")


func test_a_click_and_a_key_switch_them_and_the_settings_follow() -> void:
	var hud := _hud()
	await get_tree().process_frame
	var qt := _toggles(hud)
	# a click on the THROW tile
	var t := qt.tile("throws")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = t.get_global_rect().get_center()
	assert_true(HudQuickToggles.claims(click, get_tree()), "Main leaves a click on a tile to the tile (no mouse capture)")
	var away := click.duplicate() as InputEventMouseButton
	away.position = Vector2(640, 360)
	assert_false(HudQuickToggles.claims(away, get_tree()), "a click on the game view is not a tile's")
	t.call("_gui_input", click)
	assert_false(bool(Settings.get_value("throws")), "the click switched throwing off")
	assert_false(bool(qt.tile_states().throws.on), "the tile shows OFF")
	assert_true(messages.has("Throwing: OFF"), "and the HUD says so (%s)" % [messages])
	# the keys (as the router's InputMap actions)
	for pair: Array in [["toggle_trample", "trample"], ["toggle_eating", "eat"], ["toggle_throws", "throws"]]:
		var before := HudQuickToggles.is_on(str(pair[1]))
		var ev := InputEventAction.new()
		ev.action = str(pair[0])
		ev.pressed = true
		qt._unhandled_input(ev)
		assert_eq(HudQuickToggles.is_on(str(pair[1])), not before, "%s switches %s" % [pair[0], pair[1]])
	assert_false(CrushRules.gentle_on(), "TRAMPLE on: Gentle with townsfolk is off")
	assert_eq(NaturalAbilities.diet(), NaturalAbilities.DIET_OFF, "EAT off: the giant eats nothing")
	assert_true(PlayerGrab.throws_on(), "THROW back on")
	# a Settings row follows a switch made on the HUD
	var grid := GridContainer.new()
	world.add_child(grid)
	var gentle := SettingsPages.check_row(grid, "Gentle", CrushRules.GENTLE_SETTING)
	var diet := SettingsPages.option_row(grid, "Diet", NaturalAbilities.DIET_SETTING,
		[NaturalAbilities.DIET_FOOD, NaturalAbilities.DIET_PEOPLE, NaturalAbilities.DIET_OFF])
	qt.toggle("trample")
	assert_true(gentle.button_pressed, "the Gentle row turned on with TRAMPLE off")
	qt.toggle("eat")
	assert_eq(diet.selected, 0, "the diet row shows Sheep and food again")
	# and the tile follows a Settings row
	gentle.button_pressed = false
	await get_tree().process_frame
	assert_true(bool(qt.tile_states().trample.on), "TRAMPLE shows ON once the row turns Gentle off")
	grid.queue_free()


func test_eating_off_and_on_keeps_the_chosen_diet() -> void:
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_PEOPLE, false)
	assert_false(HudQuickToggles.set_on("eat", false, false), "eating off")
	assert_eq(NaturalAbilities.diet(), NaturalAbilities.DIET_OFF, "the diet is Nothing")
	assert_true(HudQuickToggles.set_on("eat", true, false), "eating on")
	assert_eq(NaturalAbilities.diet(), NaturalAbilities.DIET_PEOPLE, "the diet chosen before comes back (people)")
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_OFF, false)
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_FOOD, false)
	HudQuickToggles.set_on("eat", false, false)
	HudQuickToggles.set_on("eat", true, false)
	assert_eq(NaturalAbilities.diet(), NaturalAbilities.DIET_FOOD, "a diet picked in Settings is the one kept")


func test_both_layouts_keep_clear_of_the_rest_of_the_hud() -> void:
	var hud := _hud()
	await get_tree().process_frame
	var qt := _toggles(hud)
	for layout: String in ["bar", "side"]:
		Settings.set_value(HudQuickToggles.SETTING, layout, false)
		for map: String in ["off", "medium", "large"]:
			Settings.set_value(HudMinimap.SETTING, map, false)
			for style: String in ["clean", "full"]:
				Settings.set_value(Hud.HUD_STYLE, style, false)
				await get_tree().process_frame
				for view: Vector2 in VIEWS:
					var regions := hud.layout_regions(view)
					assert_true(regions.has("quick_toggles"), "%s: a region" % layout)
					var mine: Rect2 = regions.quick_toggles
					var where := "%s, map %s, %s HUD, %dx%d" % [layout, map, style, int(view.x), int(view.y)]
					assert_true(Rect2(Vector2.ZERO, view).encloses(mine), "%s: on the screen (%s)" % [where, mine])
					assert_true(mine.end.y <= view.y - 29.0, "%s: above the frame-rate readout's corner" % where)
					var hit := PackedStringArray()
					for key: String in regions:
						if key != "quick_toggles" and (regions[key] as Rect2).intersects(mine):
							hit.append("%s %s" % [key, regions[key]])
					assert_eq(hit, PackedStringArray(), "%s: touches no other region (%s)" % [where, mine])
				# the tiles are drawn where the region says (at the test's real screen size)
				var drawn := HudWidget.anchored_rect(qt.layout_controls().quick_toggles, hud.size)
				for id: String in HudQuickToggles.IDS:
					assert_true(drawn.grow(0.5).encloses(qt.tile(id).get_global_rect()), "%s: %s inside its region" % [layout, id])
	var bar: Rect2 = hud.layout_regions(Vector2(1280, 720)).hotbar
	Settings.set_value(HudQuickToggles.SETTING, "bar", false)
	await get_tree().process_frame
	var row: Rect2 = hud.layout_regions(Vector2(1280, 720)).quick_toggles
	assert_true(row.position.x > bar.end.x and absf(row.get_center().y - (bar.get_center().y)) < 30.0,
		"next to the bar: a row right of the hotbar (%s, bar %s)" % [row, bar])
	Settings.set_value(HudQuickToggles.SETTING, "side", false)
	await get_tree().process_frame
	var col: Rect2 = hud.layout_regions(Vector2(1280, 720)).quick_toggles
	assert_true(col.size.y > col.size.x * 2.0 and col.end.x >= 1280.0 - 20.0, "right side: a column at the right edge (%s)" % col)
	Settings.set_value(HudQuickToggles.SETTING, "off", false)
	await get_tree().process_frame
	assert_false(hud.layout_regions(Vector2(1280, 720)).has("quick_toggles"), "off: no region")
	assert_false(bool(qt.tile_states().throws.shown), "off: nothing shown")
	assert_eq(HudKit.batch_breakers(hud), PackedStringArray(), "the tiles keep the HUD's batching rules")


func test_throwing_off_keeps_what_he_holds() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 40)
	var s := spawn_soldier(Vector3(0, 0.05, -3.0), 0.0, "test.bug2_held")
	await step_ticks(1)
	s.entity.stagger(3.0, "test")
	assert_eq(p.grab.try_grab(), CombatController.Verdict.ACCEPT, "the grab starts")
	assert_true(await TestWait.until(self, func() -> bool: return p.grab.is_holding(), 40), "he holds the soldier")
	await TestWait.until(self, func() -> bool:
		return p.controller.state == CombatController.State.LOCOMOTION and p.controller.action == null, 90)
	HudQuickToggles.set_on("throws", false, false)
	p.router.inject_light_attack()
	await step_ticks(30)
	assert_true(p.grab.is_holding(), "throwing off: a light attack keeps him in the hand")
	assert_true(messages.any(func(m: String) -> bool: return m.begins_with("Throwing is off")), "and says why (%s)" % [messages])
	HudQuickToggles.set_on("throws", true, false)
	p.router.inject_light_attack()
	var gone: bool = await TestWait.until(self, func() -> bool: return not p.grab.is_holding(), 40)
	assert_true(gone, "throwing on: the light attack throws him")
