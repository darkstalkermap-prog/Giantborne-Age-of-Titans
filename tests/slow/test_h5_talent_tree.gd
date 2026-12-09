extends IntegrationSuite
## H5 (the owner: "talent tree needs to be cleaned up and look like a simple tree"): the Talents tab (talents_tab.gd)
## in a 1280 x 720 window, at the shrine and on the player screen's Talents page (the same trees, read-only):
##   - one lane per tree, side by side, none overlapping; every talent a node of one size inside its lane, in five
##     tiers whose rows line up across the lanes, two columns over tiers 1-4 and the crown centred under them;
##   - no two nodes, headers or labels overlap, and every node's name fits its node untrimmed;
##   - straight connectors: one vertical line from each talent of tiers 1-3 to the one below it, and from each
##     tier-4 talent down, across and down into the crown (segments level or plumb);
##   - three states told apart by fill, frame and text: learned, ready to learn and locked (a hairline frame);
##   - the talent points shown once, at the top; one detail box (the focused talent's);
##   - the pad (the tab's focus rows), the keyboard's arrows and the mouse still move the focus and the detail.

const SHRINE := "res://scenes/world/shrine.tscn"
const VIEW := Vector2(1280, 720)

var stack: ScreenStack
var frame: Control


func before_each() -> void:
	await super()
	InputBindings.reset_device()
	var layer := CanvasLayer.new()
	layer.layer = 10
	world.add_child(layer)
	frame = Control.new()
	frame.size = VIEW
	layer.add_child(frame)
	stack = ScreenStack.new()
	frame.add_child(stack)
	await get_tree().process_frame


func after_each() -> void:
	if is_instance_valid(stack):
		stack.close_all()
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	InputBindings.reset_device()
	await super()


func _player(level: int) -> GiantPlayer:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(1)
	var st := CharacterState.world_start(Progression.record(), GameData.get_record("player.giant"))
	st["level"] = level
	st["xp"] = Progression.xp_for_level(level)
	st["talent_points"] = Talents.points_at_level(level)
	p.apply_character_state(CharacterState.normalize(st))
	WorldState.set_flag(Talents.WORLD_FLAG, true)
	return p


func _shrine_tab(p: GiantPlayer) -> ShrineTab:
	var s: Shrine = (load(SHRINE) as PackedScene).instantiate()
	s.world_id = "test.h5_tree_shrine"
	s.shrine_id = "shrine.world_greywood"
	s.position = Vector3(0, 0, -10)
	world.add_child(s)
	await step_ticks(1)
	var screen := stack.open("shrine", {"shrine": s, "player": p, "tab": "Talents"}) as ShrineScreen
	await get_tree().process_frame
	await get_tree().process_frame
	return screen.current_tab()


func _player_tab(p: GiantPlayer) -> ShrineTab:
	var ps := stack.open("player", {"player": p}) as PlayerScreen
	await get_tree().process_frame
	ps.show_tab_named("Talents")
	await get_tree().process_frame
	await get_tree().process_frame
	for n: Node in ps.find_children("*", "", true, false):
		if n is ShrineTab and (n as ShrineTab).tab_title() == "Talents":
			return n as ShrineTab
	return null


## The rect of `c` in the window.
func _rect(c: Control) -> Rect2:
	return Rect2(c.get_global_rect().position - frame.get_global_rect().position, c.size)


static func _text_width(l: Control) -> float:
	var font := l.get_theme_font("font")
	var size := l.get_theme_font_size("font_size")
	return font.get_string_size(str(l.get("text")), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Everything the tree draws must keep: returns the problems found ([] when none).
func _check_tree(tab: ShrineTab, where: String) -> PackedStringArray:
	var bad := PackedStringArray()
	var buttons: Dictionary = tab.get("buttons")
	var lanes: Dictionary = tab.get("lanes")
	if buttons.size() != 27 or lanes.size() != 3:
		bad.append("%s: %d nodes in %d lanes" % [where, buttons.size(), lanes.size()])
		return bad
	var room := Rect2(Vector2.ZERO, VIEW)
	var node_size := Vector2.ZERO
	var rects := {}
	for id: String in buttons:
		var b: Button = buttons[id]
		var r := _rect(b)
		rects[id] = r
		if node_size == Vector2.ZERO:
			node_size = r.size
		if not r.size.is_equal_approx(node_size):
			bad.append("%s: %s is %s, not %s" % [where, id, r.size, node_size])
		if not room.encloses(r):
			bad.append("%s: %s off the window %s" % [where, id, r])
		var inner := r.size.x - b.get_theme_stylebox("normal").get_minimum_size().x
		if _text_width(b) > inner + 0.5:
			bad.append("%s: %s's name %.0f px in a %.0f px node" % [where, id, _text_width(b), inner])
		var lane := lanes[Talents.tree_of(id)] as Control
		if not _rect(lane).encloses(r):
			bad.append("%s: %s outside its lane" % [where, id])
	var ids: Array = buttons.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			if (rects[ids[i]] as Rect2).intersects(rects[ids[j]]):
				bad.append("%s: %s overlaps %s" % [where, ids[i], ids[j]])
	var trees: Array = lanes.keys()
	for i in trees.size():
		for j in range(i + 1, trees.size()):
			if _rect(lanes[trees[i]]).intersects(_rect(lanes[trees[j]])):
				bad.append("%s: the %s and %s lanes overlap" % [where, trees[i], trees[j]])
		var lane: Control = lanes[trees[i]]
		for l: Label in [lane.get("header"), lane.get("sub")]:
			var lr := _rect(l)
			if _text_width(l) > lr.size.x + 0.5:
				bad.append("%s: %s's '%s' wider than its lane" % [where, trees[i], l.text])
			for id: String in buttons:
				if lr.intersects(rects[id]):
					bad.append("%s: '%s' overlaps %s" % [where, l.text, id])
		# the tiers: rows level across the lanes, two columns, the crown centred
		var tiers: Array = lane.get("tiers")
		for t in tiers.size():
			var row: Array = tiers[t]
			var y0 := _rect(tiers[t][0]).position.y
			var y_first := _rect((lanes[trees[0]].get("tiers") as Array)[t][0]).position.y
			if absf(y0 - y_first) > 0.5:
				bad.append("%s: tier %d of %s not level with %s's" % [where, t + 1, trees[i], trees[0]])
			if t + 1 < Talents.TIER_COUNT and row.size() != 2:
				bad.append("%s: tier %d of %s has %d nodes" % [where, t + 1, trees[i], row.size()])
			if row.size() == 1:
				var lr := _rect(lane)
				if absf(_rect(row[0]).get_center().x - lr.get_center().x) > 1.0:
					bad.append("%s: %s's crown off centre" % [where, trees[i]])
		# the connectors: 6 column links + 3 segments into the crown from each tier-4 talent
		var links: Array = tab.call("links_of", lane)
		if links.size() != 12:
			bad.append("%s: %s has %d connector segments" % [where, trees[i], links.size()])
		for link: Array in links:
			var a: Vector2 = link[0]
			var b: Vector2 = link[1]
			if absf(a.x - b.x) > 0.5 and absf(a.y - b.y) > 0.5:
				bad.append("%s: a slanted connector in %s (%s - %s)" % [where, trees[i], a, b])
	# the points once, at the top
	var points := 0
	for n: Node in tab.find_children("*", "Label", true, false):
		if str((n as Label).text).contains("Talent points"):
			points += 1
	if points != 1:
		bad.append("%s: the points shown %d times" % [where, points])
	return bad


func test_the_tree_is_simple_and_clear_at_the_shrine_and_on_the_player_screen() -> void:
	var p := await _player(12)
	var prog: PlayerProgression = p.progression
	for id: String in ["talent.destroyer_heavy_hands", "talent.destroyer_iron_grip", "talent.guardian_stone_hide"]:
		assert_true(bool(prog.learn_talent(id).ok), "learned %s" % id)
	var tab := await _shrine_tab(p)
	assert_true(tab != null and tab.tab_title() == "Talents", "the shrine's Talents tab")
	assert_eq(_check_tree(tab, "shrine"), PackedStringArray(), "the shrine's tree at 1280 x 720")
	# three states, three looks
	var looks := {}
	var buttons: Dictionary = tab.get("buttons")
	for id: String in ["talent.destroyer_heavy_hands", "talent.destroyer_shoulder_charge", "talent.destroyer_titans_wrath"]:
		var b: Button = buttons[id]
		var box := b.get_theme_stylebox("normal") as StyleBoxFlat
		looks[str(b.get_meta("talent_state", ""))] = [box.bg_color, box.border_width_top, b.get_theme_color("font_color")]
	assert_eq(looks.keys(), ["learned", "available", "locked"], "learned, ready and locked (%s)" % [looks.keys()])
	if looks.size() == 3:
		assert_true(looks.learned[0] != looks.available[0] and looks.available[0] != looks.locked[0]
			and looks.learned[0] != looks.locked[0], "three fills")
		assert_true(int(looks.locked[1]) < int(looks.learned[1]) and int(looks.locked[1]) < int(looks.available[1]),
			"a full frame when learned or ready, a hairline when locked")
		assert_true(looks.learned[2] != looks.locked[2] and looks.available[2] != looks.locked[2], "and their texts differ")
	# the focus: the pad's rows, the keyboard's arrows and the mouse
	var rows := UiNav.link_rows(tab.focus_rows())
	var first: Button = buttons["talent.destroyer_shoulder_charge"]
	first.grab_focus()
	await get_tree().process_frame
	assert_true(str(tab.call("detail_text")).begins_with("Shoulder Charge"), "the detail follows the focus")
	for pair: Array in [["ui_right", "talent.destroyer_bone_breaker"], ["ui_down", "talent.destroyer_juggernaut"],
			["ui_up", "talent.destroyer_bone_breaker"], ["ui_left", "talent.destroyer_shoulder_charge"]]:
		await _key(str(pair[0]))
		assert_eq(get_viewport().gui_get_focus_owner(), buttons[str(pair[1])], "%s: %s" % pair)
	var crown: Button = buttons["talent.guardian_mountains_heart"]
	await _click(crown)
	assert_eq(get_viewport().gui_get_focus_owner(), crown, "a click on Mountain's Heart focuses it")
	assert_true(str(tab.call("detail_text")).begins_with("Mountain's Heart"), "and shows it in the detail (%s)" % tab.call("detail_text"))
	assert_true(rows.size() > 0, "the focus rows link")
	stack.close_all()
	await get_tree().process_frame
	# the player screen's page: the same tree (GROW1: learned there too, anywhere)
	var page := await _player_tab(p)
	assert_true(page != null, "the player screen's Talents page")
	if page != null:
		assert_false(page.read_only, "talents are learned there (GROW1)")
		assert_eq(_check_tree(page, "player screen"), PackedStringArray(), "the player screen's tree at 1280 x 720")


func _pos(c: Control) -> Vector2:
	var r := c.get_global_rect()
	return get_viewport().get_final_transform() * (r.position + r.size * 0.5)


func _click(c: Control) -> void:
	var pos := _pos(c)
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	Input.parse_input_event(mm)
	Input.flush_buffered_events()
	await get_tree().process_frame
	for pressed: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = pos
		e.global_position = pos
		if pressed:
			e.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame
	await get_tree().process_frame


func _key(action: String) -> void:
	for pressed: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = pressed
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	await get_tree().process_frame
