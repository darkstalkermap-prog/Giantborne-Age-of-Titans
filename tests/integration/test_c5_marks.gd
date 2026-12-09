extends IntegrationSuite
## C5 fix-up (docs/systems/C5.md §1.7) on the stub level of tests/support/world_ux_fixtures.gd: the pinned recipe's
## missing materials marked at their nearest known place on the compass, the mini-map and the world map (with the
## distance in the tracker and on the map), gone when enough is held or the pin is taken off; and a fallen titan's
## remains - the heap set down where he fell, its glint while ready, its prompt ("[E] Harvest Stoneback's remains",
## or when it will be ready, without a key), its mark on the mini-map and the map, the harvest, and the one-time tip.

const Fx := preload("res://tests/support/world_ux_fixtures.gd")
const PROMPT := preload("res://ui/hud/interact_prompt.gd")

var hud: Hud
var stack: ScreenStack


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()
	# OPEN1: the marks are read on the mini-map and the tracker's pinned line - the full HUD with the map on (the
	# clean HUD and an off map are the defaults now)
	Settings.set_value(Hud.HUD_STYLE, "full", false)
	Settings.set_value(HudMinimap.SETTING, "medium", false)


func after_each() -> void:
	Settings.set_value(Hud.HUD_STYLE, Settings.DEFAULTS[Hud.HUD_STYLE], false)
	Settings.set_value(HudMinimap.SETTING, Settings.DEFAULTS[HudMinimap.SETTING], false)
	if is_instance_valid(stack):
		stack.close_all()
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()
	await super()


## The stub level with Rimkin giants walking its north (their farm drop is rimestone).
func _level(at: Vector3) -> GiantPlayer:
	Fx.install()
	TestFixtures.record_override("wander.test_c5", {"schema_version": 1, "id": "wander.test_c5",
		"type": "wander_table", "region": Fx.NORTH, "entries": [{"id": "rimkin", "weight": 1, "min_stage": 1,
		"max_stage": 10, "template": "encounter.tpl_hoarfell_rimkin", "farm": {"enemy.rimkin_giant": "loot.farm_rimkin"}}]})
	var p := spawn_player(at, 0.0)
	GameSession.level_id = Fx.LEVEL
	GameSession.mode = GameSession.Mode.VALLEY
	var layer := CanvasLayer.new()
	world.add_child(layer)
	hud = Hud.new()
	layer.add_child(hud)
	stack = ScreenStack.new()
	layer.add_child(stack)
	await _frames(3)
	return p


func _frames(n: int) -> void:
	for k in n:
		await get_tree().process_frame


func _widget(type: String) -> Node:
	for c in hud.get_children():
		var sc := c.get_script() as Script
		if sc != null and (sc.get_global_name() == type or sc.resource_path.get_file() == type):
			return c
	return null


func _compass_kinds(c: HudCompass, kind: String) -> Array:
	return c.markers_now().filter(func(m: Dictionary) -> bool: return str(m.kind) == kind)


func test_the_pins_materials_are_marked_where_they_are_found() -> void:
	var p := await _level(Vector3(0, 0.05, 40))
	var compass := _widget("HudCompass") as HudCompass
	var mini := _widget("HudMinimap") as HudMinimap
	var tracker := _widget("quest_tracker.gd")
	assert_true(compass != null and mini != null, "the compass and the mini-map")
	CraftGuide.pin("recipe.charm_frost")
	await _frames(maxi(HudCompass.QUEST_FRAMES, HudMinimap.REFRESH_FRAMES) + 2)
	var mats: Array = CraftMarks.now().materials
	assert_eq(mats.size(), 1, "rimestone is found on this level (the hide is not): %s" % [mats])
	var m: Dictionary = mats[0]
	assert_eq(str(m.item), "item.rimestone", "the rimestone")
	assert_eq(str(m.text), "Rimkin giants in the North Test", "where: the forge's words")
	assert_true((m.position as Vector3).is_equal_approx(Vector3(0, 0, -100)), "the north's middle: %s" % m.position)
	assert_near(float(m.distance), 140.0, 0.5, "and how far")
	assert_eq(_compass_kinds(compass, "material").size(), 1, "the compass marks it (ahead: north)")
	assert_eq(str(_compass_kinds(compass, "material")[0].id), "item.rimestone", "by its item")
	assert_eq((mini.craft_marks().materials as Array).size(), 1, "the mini-map marks it")
	var lines := CraftGuide.pin_lines(mats)
	assert_true(str(lines.text).contains("2 Rimestone (Rimkin giants in the North Test, 140 m)"),
		"the tracker says where and how far: %s" % lines.text)
	assert_true(str(lines.text).contains("2 Wolf Hide (Wolves"), "a material not on this level: where the forge says")
	if tracker != null:
		assert_true(str(tracker.call("visible_text")).contains("140 m"), "shown: %s" % tracker.call("visible_text"))
	# the world map: the material's place, its panel
	var map := PlayerScreen.open_page(stack, "map", {"level": Fx.LEVEL}) as MapScreen
	await _frames(2)
	var e := map.entry("material:item.rimestone")
	assert_false(e.is_empty(), "the map marks it")
	assert_true(map.select("material:item.rimestone"), "the focus can go to it")
	assert_true(map.panel_text().contains("You still need 2 Rimestone") and map.panel_text().contains("140 m away"),
		"the panel says what and how far: %s" % map.panel_text())
	assert_true(map.panel_text().contains("For the Frost Charm you pinned"), "and for what: %s" % map.panel_text())
	assert_true(map.label_layout().any(func(l: Dictionary) -> bool: return str(l.id) == "material:item.rimestone"),
		"labelled on the map")
	stack.close_all()
	# standing in its region: "here", no compass mark
	p.global_position = Vector3(0, 0.05, -40)
	await _frames(HudCompass.QUEST_FRAMES + 2)
	assert_true(bool((CraftMarks.now().materials[0] as Dictionary).here), "here")
	assert_eq(_compass_kinds(compass, "material").size(), 0, "no compass mark where he stands in its region")
	assert_true(str(CraftGuide.pin_lines(CraftMarks.now().materials).text).contains("North Test, here)"), "the tracker says here")
	# enough held: its mark goes; the pin taken off: every mark goes
	WorldState.add_item("item.rimestone", 2, "test")
	await _frames(HudCompass.QUEST_FRAMES + 2)
	assert_eq(CraftMarks.now().materials, [], "enough rimestone: no mark")
	WorldState.remove_item("item.rimestone", 1, "test")
	p.global_position = Vector3(0, 0.05, 40)
	await _frames(HudCompass.QUEST_FRAMES + HudMinimap.REFRESH_FRAMES + 2)
	assert_eq(CraftMarks.now().materials.size(), 1, "one short again: marked again")
	CraftGuide.unpin()
	await _frames(HudCompass.QUEST_FRAMES + HudMinimap.REFRESH_FRAMES + 2)
	assert_eq(CraftMarks.now().materials, [], "unpinned: no mark")
	assert_eq(_compass_kinds(compass, "material").size(), 0, "none on the compass")
	assert_eq((mini.craft_marks().materials as Array).size(), 0, "none on the mini-map")


## The nearest known place wins over a nearer one never entered; with none known, the nearest of all.
func test_the_nearest_known_place() -> void:
	var a := {"kind": "wander", "text": "A", "position": Vector3(0, 0, 100), "region": "r.a", "titan": "", "known": false}
	var b := {"kind": "wander", "text": "B", "position": Vector3(0, 0, 400), "region": "r.b", "titan": "", "known": true}
	assert_eq(str(CraftMarks.nearest([a, b], Vector3.ZERO).text), "A", "the nearest of all")
	assert_eq(str(CraftMarks.nearest([b, a], Vector3.ZERO, "r.b").text), "B", "inside one: it, here")
	assert_true(bool(CraftMarks.nearest([b], Vector3.ZERO, "r.b").here), "here")
	assert_eq(float(CraftMarks.nearest([a], Vector3.INF).distance), INF, "no giant: no distance")
	assert_eq(CraftMarks.distance_text(INF), "", "and no words for it")
	assert_eq(CraftMarks.distance_text(0.0), "here", "here")
	assert_eq(CraftMarks.distance_text(637.0), "640 m", "to the next ten metres")
	Fx.install()
	TestFixtures.record_override("wander.test_c5", {"schema_version": 1, "id": "wander.test_c5",
		"type": "wander_table", "region": Fx.NORTH, "entries": [{"id": "rimkin", "weight": 1, "min_stage": 1,
		"max_stage": 10, "template": "encounter.tpl_hoarfell_rimkin", "farm": {"enemy.rimkin_giant": "loot.farm_rimkin"}}]})
	TestFixtures.record_override("wander.test_c5_south", {"schema_version": 1, "id": "wander.test_c5_south",
		"type": "wander_table", "region": Fx.SOUTH, "entries": [{"id": "rimkin", "weight": 1, "min_stage": 1,
		"max_stage": 10, "template": "encounter.tpl_hoarfell_rimkin", "farm": {"enemy.rimkin_giant": "loot.farm_rimkin"}}]})
	CraftGuide.pin("recipe.charm_frost")
	var near_north := Vector3(0, 0, -10)
	assert_eq(str((CraftMarks.material_marks(Fx.LEVEL, near_north)[0] as Dictionary).text),
		"Rimkin giants in the North Test", "none entered: the nearest (he stands in the north)")
	WorldState.set_flag(Discovery.region_flag(Fx.SOUTH), true)
	assert_eq(str((CraftMarks.material_marks(Fx.LEVEL, near_north)[0] as Dictionary).text),
		"Rimkin giants in the South Test", "the south entered, the north not: the known one")
	assert_eq(CraftMarks.material_marks("level.nowhere", near_north), [], "another level: none")


func test_a_fallen_titans_remains_glint_prompt_and_harvest() -> void:
	var p := await _level(Vector3(20, 0.05, -14))
	TestFixtures.record_override("encounter.crownmarch_stoneback", {"level": Fx.LEVEL, "center_m": [20, 0, -20]})
	var t := CraftGuide.titan("titan.stoneback")
	assert_eq(TitanSalvage.site(t), {"level": Fx.LEVEL, "at": Vector3(20, 0, -20)}, "his remains lie on this level")
	var salvage := TitanSalvage.new()
	salvage.level_id = Fx.LEVEL
	world.add_child(salvage)
	salvage.check(Vector3(20, 0, -14), 1000.0)
	assert_true(salvage.remains.is_empty(), "standing: no remains")
	WorldState.set_flag(str(t.defeated_flag), true)
	salvage.check(Vector3(20, 0, -14), 1000.0)
	var r: TitanRemains = salvage.remains.get("titan.stoneback")
	assert_true(r != null and r.is_inside_tree(), "fallen: his remains set down")
	assert_true(r.global_position.is_equal_approx(Vector3(20, 0, -20)), "where he fell: %s" % r.global_position)
	assert_true(r.get_node("Visual/Heap").get_child_count() >= 6, "a heap of his pieces")
	var now := [1000.0]
	r.clock = func() -> float: return now[0]
	r.refresh()
	assert_false(r.glinting(), "just fallen (his own loot just taken): no glint")
	assert_false(r.can_interact(p), "nothing to take yet")
	assert_true(r.note_only(p), "a note, nothing to press")
	assert_eq(r.prompt_text(p), "Ready again in about 5 minutes", "it says when")
	var marks := CraftMarks.remains_marks(Fx.LEVEL, 1100.0)
	assert_eq(marks.size(), 1, "one heap on this level")
	assert_eq([bool(marks[0].ready), str(marks[0].text)], [false, "Ready again in about 4 minutes"], "in plain words")
	assert_false(QuestConditions.truthy(WorldState.get_flag(TitanSalvage.NOTICED_FLAG)), "no tip yet")
	# ready
	now[0] = 1000.0 + TitanSalvage.EVERY_S
	r.refresh()
	assert_true(r.glinting(), "ready: it glints")
	assert_false(r.note_only(p), "something to press")
	assert_eq(r.prompt_text(p), "Harvest Stoneback's remains", "the prompt")
	await step_ticks(PlayerInteract.REFRESH_TICKS + 1)
	p.interact.refresh()
	assert_eq(p.interact.current_prompt(), "Harvest Stoneback's remains", "the giant beside it gets the prompt")
	assert_eq(PROMPT.prompt_for(p, false), "[E] Harvest Stoneback's remains", "with its key")
	salvage.check(Vector3(20, 0, 400), now[0])
	assert_false(QuestConditions.truthy(WorldState.get_flag(TitanSalvage.NOTICED_FLAG)), "far away: no tip")
	salvage.check(Vector3(20, 0, -14), now[0])
	assert_true(QuestConditions.truthy(WorldState.get_flag(TitanSalvage.NOTICED_FLAG)), "near and ready: the tip's flag")
	var tip := GameData.get_record("tutorial.titan_remains")
	assert_eq(str((tip.trigger as Dictionary).flag), TitanSalvage.NOTICED_FLAG, "the one-time tip waits on it")
	assert_true(bool(tip.get("once", false)), "once")
	assert_true(str(tip.text).contains("{interact}"), "naming the key")
	# the map and the mini-map: ready (on the game's own clock)
	WorldState.set_flag(TitanSalvage.last_flag("titan.stoneback"), WanderDirector.clock_s() - TitanSalvage.EVERY_S)
	await _frames(HudMinimap.REFRESH_FRAMES + 2)
	var mini := _widget("HudMinimap") as HudMinimap
	assert_eq(mini.craft_marks().remains, [{"pos": Vector2(20, -20), "ready": true}], "the mini-map: a heap, ready")
	var map := PlayerScreen.open_page(stack, "map", {"level": Fx.LEVEL}) as MapScreen
	await _frames(2)
	WorldState.set_flag(Discovery.seen_flag("c2_1"), true)
	map.show_level(Fx.LEVEL)
	var e := map.entry("remains:titan.stoneback")
	assert_false(e.is_empty(), "the map marks his remains")
	assert_true(map.select("remains:titan.stoneback") and map.panel_text().contains("Ready to harvest"),
		"ready: %s" % map.panel_text())
	stack.close_all()
	# harvested: the items, no glint, when again
	assert_eq(WorldState.count_of("item.stoneback_slab"), 0, "nothing yet")
	p.interact.use_candidate(p.interact.current_candidate())
	assert_eq(WorldState.count_of("item.stoneback_slab"), 2, "two slabs")
	assert_eq(WorldState.count_of("item.stoneback_heart_stone"), 0, "never his heart")
	assert_false(r.glinting(), "harvested: the glint stops")
	assert_eq(r.prompt_text(p), "Ready again in about 5 minutes", "and it says when it is ready again")
	assert_eq(salvage.log.size(), 1, "logged")
	p.interact.refresh()
	assert_eq(PROMPT.prompt_for(p, false), "Ready again in about 5 minutes", "no key while there is nothing")
	now[0] += 60.0
	var mm := CraftMarks.remains_marks(Fx.LEVEL, now[0])
	assert_eq(str(mm[0].text), "Ready again in about 4 minutes", "the clock runs")
