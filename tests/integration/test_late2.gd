extends IntegrationSuite
## LATE2 (docs/systems/LATE2.md): the feats beyond the rim - their places (built only near, hidden far), the warlord's
## hold (Camp Stomp's fourth tier, at the late camps only), the sites that open once a titan falls, the new Wagon Carry
## from the start to the result; and the life on the late roads (RoadLife) - built near and freed far, the folk who
## cheer or step aside (gentle) or run and can be squashed (trample), the HUD's line once a visit, the setting, the
## caravans that roll and halt, the huts that cower while their raiders stand, the raiders' camps' reward (once) and
## their burnt camps, and the few draw calls it all costs.

var _xp: Array = []
var _lines: Array = []


func before_each() -> void:
	await super()
	_xp.clear()
	_lines.clear()
	Events.xp_award_requested.connect(_on_xp)
	Events.hud_message.connect(_on_line)


func after_each() -> void:
	if Events.xp_award_requested.is_connected(_on_xp):
		Events.xp_award_requested.disconnect(_on_xp)
	if Events.hud_message.is_connected(_on_line):
		Events.hud_message.disconnect(_on_line)
	for k: String in [RoadLife.SETTING, GiantFeat.SETTING, CrushRules.GENTLE_SETTING, CrushRules.SETTING]:
		Settings.set_value(k, Settings.DEFAULTS[k], false)
	GiantFeat.active = null
	CrushRules.footfall_mode = -1
	await super()


func _on_xp(amount: int, source: String) -> void:
	_xp.append([amount, source])


func _on_line(text: String, _kind: String) -> void:
	_lines.append(text)


func _late_feat(kind: String, at: Vector3, id := "test.late") -> GiantFeat:
	var f := GiantFeat.new()
	f.site_id = id
	f.kind = kind
	f.display_name = "A late test feat"
	f.late = true
	f.site_stage = 7
	f.spread = 1.0
	if kind == "wagons":
		f.drop_world = at + Vector3(0, 0, -40)
	f.position = at
	world.add_child(f)
	return f


func _life(list: Array) -> RoadLife:
	var r := RoadLife.new()
	r.sites = list
	r._level_id = "test.level"
	world.add_child(r)
	return r


# --------------------------------------------------------------------------- the feats beyond the rim

func test_the_late_feats_and_their_places() -> void:
	var late := 0
	var regions := {}
	for s: Dictionary in GiantFeat.sites_of("level.world"):
		if not bool(s.get("late", false)):
			continue
		late += 1
		var at: Vector3 = s.at
		# FIX2: the pine dell sits at the rim's foot, just south of the Breach line.
		var dell := str(s.kind) == "trees" and int(s.get("wood", 0)) > 0
		assert_true(at.z < -840.0 or (dell and at.z < -780.0), "%s: in the Breach or north of the rim" % s.id)
		assert_true(GiantFeat.site_stage_of(s) >= 7, "%s: for a giant of stage 7 and more" % s.id)
		assert_true(str(s.get("where", "")) != "", "%s: its region named" % s.id)
		regions[str(s.where)] = int(regions.get(str(s.where), 0)) + 1
		# FIX2: no trees grow there by themselves; a late Tree Toppler site plants its own wood.
		assert_false(str(s.kind) == "trees" and not dell, "%s: no trees grow north of the rim" % s.id)
		if str(s.kind) == "wagons":
			assert_true(s.has("drop") and (s.drop as Vector3).distance_to(at) > 60.0, "%s: a ring to carry to" % s.id)
		var req := str(s.get("requires", ""))
		assert_true(req == "" or req.begins_with("boss."), "%s: opens when a titan falls (%s)" % [s.id, req])
	assert_true(late >= 12, "a dozen late feats at least (%d)" % late)
	for r: String in ["the Breach", "the Hoarfell", "the Ashfell", "the Kingsward"]:
		assert_true(int(regions.get(r, 0)) >= 3, "three feats or more in %s (%s)" % [r, str(regions)])
	assert_eq(GiantFeat.camp_tier_for(8, true), GiantFeat.LATE_CAMP_TIER, "the warlord's hold at a late camp")
	assert_eq(GiantFeat.camp_tier_for(10, false), GiantFeat.LATE_CAMP_TIER - 1, "never at the old camps")
	assert_eq(GiantFeat.camp_tier_for(7, true), GiantFeat.LATE_CAMP_TIER - 1, "the war camp below stage 8")
	assert_true(str(GiantFeat.kind_of("wagons").line).ends_with("!"), "Wagon Carry: one plain line")
	var ash: Dictionary = {}
	for s: Dictionary in GiantFeat.sites_of("level.world"):
		if str(s.id) == "world.ash_camp":
			ash = s
	WorldState.flags.erase("boss.cinder.defeated")
	assert_false(GiantFeat.site_open(ash), "the Ashfell's feats wait for the Cinder titan")
	WorldState.set_flag("boss.cinder.defeated", true)
	assert_true(GiantFeat.site_open(ash), "and open once he falls")


func test_a_late_feat_is_built_only_near_and_hidden_far() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var f := _late_feat("camp", Vector3(0, 0, -GiantFeat.BUILD_M - 60.0))
	await step_ticks(32)
	assert_false(f._props_built, "not built while he is far")
	assert_true(f.visible, "its stone shows (a mark to walk to)")
	f.position = Vector3(0, 0, -30)
	await step_ticks(32)
	assert_true(f._props_built, "built once he comes near")
	var meshes := 0
	for t: Dictionary in f._targets:
		meshes += (t.pivot as Node3D).find_children("*", "MeshInstance3D", true, false).size()
	assert_true(meshes <= f._targets.size(), "each piece one mesh, one draw call (%d meshes, %d pieces)"
		% [meshes, f._targets.size()])
	assert_true(f.blocked_reason(p).contains("Grow"), "a giant of stage 7 and more: %s" % f.blocked_reason(p))
	f.position = Vector3(0, 0, -GiantFeat.HIDE_M - 40.0)
	await step_ticks(32)
	assert_true(f._far, "hidden and idle far away")
	f.requires_flag = "test.late.open"
	assert_false(f.is_open() and f.offered(p), "a site that waits for a flag is not offered")
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_wagon_carry_from_start_to_result() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	assert_true(p.growth.debug_set_stage(7).ok, "stage 7")
	var f := _late_feat("wagons", Vector3(0, 0, -12), "test.wagons")
	await step_ticks(32)
	assert_eq(f.blocked_reason(p), "", "it may start")
	assert_true(f.start(p), "E starts it")
	await step_ticks(2)
	assert_eq(f.pieces_total(), 3, "three wagons")
	assert_eq(f.counter_text(), "Carried 0 of 3", "the counter")
	assert_true(f._ring.visible, "the gold ring shows where to carry them")
	assert_true(f.lift(0, p), "he lifts the first wagon")
	assert_true(f.carrying(p) and p.haul.is_carrying(), "in his arms")
	assert_false(f.lift(1, p), "one at a time")
	# set down outside the ring: it goes back to the others
	p.haul.put_back("dropped")
	await step_ticks(2)
	assert_true(f.wagon_waiting(0), "dropped, it is back with the others")
	for i in 3:
		assert_true(f.lift(i, p), "lift %d" % i)
		assert_true(f.set_down(p), "set down %d in the ring" % i)
	assert_false(f.running, "all three carried: it ends")
	var r := GiantFeat.last_result
	assert_true(bool(r.counted) and bool(r.new_best), "a score and a first best: %s" % str(r))
	assert_true(str(r.score_text).ends_with("s"), "a time: %s" % str(r.score_text))
	assert_true(not _xp.is_empty() and int(_xp[-1][0]) > 0, "XP given")
	assert_false(p.haul.is_carrying(), "his arms are free")
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_a_late_roar_draws_its_raiders_in_one_batch() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var f := _late_feat("roar", Vector3(0, 0, -20), "test.roar")
	await step_ticks(64)
	assert_true(f._props_built and f._folk != null, "the raiders are one batch")
	var figures := 0
	for t: Dictionary in f._targets:
		for fig: Node3D in t.figures:
			figures += 1
			assert_eq(fig.get_child_count(), 0, "a raider is only a place (drawn as a crowd instance)")
	assert_true(figures >= 12, "a dozen raiders or so (%d)" % figures)
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_the_feats_page_names_the_lands_beyond_the_rim() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(2)
	WorldState.flags.erase("boss.cinder.defeated")
	var page := FeatsPage.new()
	page.setup(null, p)
	add_child(page)
	page.refresh()
	var text := "\n".join(page.lines())
	assert_true(text.contains(GiantFeat.title_of("wagons")), "Wagon Carry listed")
	assert_true(text.contains("(the Breach)") and text.contains("(the Hoarfell)"), "the lands named: %s" % text)
	assert_true(text.contains("Opens later"), "the Ashfell's feats wait for its titan")
	assert_true(text.contains("Grow bigger first"), "a small giant is told to grow")
	page.queue_free()
	p.queue_free()
	await step_ticks(2)


# --------------------------------------------------------------------------- life on the roads

func test_the_road_sites_are_sound() -> void:
	var ids := {}
	var kinds := {}
	for s: Dictionary in RoadLife.SITES["level.world"]:
		assert_false(ids.has(s.id), "%s: one per id" % s.id)
		ids[s.id] = true
		kinds[str(s.kind)] = true
		assert_true(["caravan", "shepherd", "huts", "watch", "raiders"].has(str(s.kind)), "%s: a known kind" % s.id)
		var enc := str(s.get("encounter", ""))
		if enc != "":
			assert_true(GameData.has_record(enc), "%s: its raiders (%s)" % [s.id, enc])
			var rec := GameData.get_record(enc)
			var c: Array = rec.center_m
			var at: Vector2 = s.at
			assert_true(Vector2(float(c[0]), float(c[2])).distance_to(at) < 5.0, "%s: the raiders at their camp" % s.id)
			assert_true((rec.spawns as Array).size() >= 6, "%s: a handful of raiders" % s.id)
		for flag: Variant in s.get("requires", []):
			var fs := str(flag)
			if fs.ends_with(".cleared"):
				var e := "encounter." + fs.trim_prefix("encounter.").trim_suffix(".cleared")
				assert_true(GameData.has_record(e), "%s: requires a real encounter (%s)" % [s.id, e])
		if str(s.kind) == "caravan":
			assert_true((s.route as Array).size() >= 3 and not (s.get("requires", []) as Array).is_empty(),
				"%s: a road, and it comes once the road is safe" % s.id)
	for k: String in ["caravan", "shepherd", "huts", "watch", "raiders"]:
		assert_true(kinds.has(k), "a %s" % k)
	assert_true(bool(Settings.DEFAULTS[RoadLife.SETTING]), "road life is on by default")


func test_road_life_is_built_near_and_freed_far() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var r := _life([
		{"id": "w", "kind": "watch", "name": "A watch", "at": Vector2(0, -50), "yaw": 0.0},
		{"id": "s", "kind": "shepherd", "name": "A shepherd", "at": Vector2(40, -40), "yaw": 0.0},
		{"id": "h", "kind": "huts", "name": "Huts", "at": Vector2(-40, -40), "yaw": 0.0},
		{"id": "far", "kind": "watch", "name": "Far", "at": Vector2(0, -RoadLife.BUILD_M - 100.0), "yaw": 0.0},
	])
	await step_ticks(RoadLife.CHECK_FRAMES * 4 + 2)
	assert_true(r.built.has("w") and r.built.has("s") and r.built.has("h"), "the near sites built: %s" % str(r.built.keys()))
	assert_false(r.built.has("far"), "not the far one")
	assert_true(r.stats.static > 30, "their things drawn (%d parts)" % r.stats.static)
	assert_true(r.draw_calls() <= 16, "in a few draw calls (%d)" % r.draw_calls())
	var flock := (r.built["s"] as Dictionary).get("flock") as FoodSource
	assert_true(flock != null and flock.is_inside_tree(), "the shepherd's flock grazes (HUNT1's sheep)")
	p.global_position = Vector3(0, 0.05, RoadLife.FREE_M + 120.0)
	await step_ticks(RoadLife.CHECK_FRAMES + 2)
	assert_true(r.built.is_empty(), "all freed once he has gone: %s" % str(r.built.keys()))
	await step_ticks(2)
	assert_false(is_instance_valid(flock) and flock.is_inside_tree(), "the flock with them")
	assert_eq(r.draw_calls(), 0, "nothing drawn")
	r.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_gentle_folk_cheer_and_step_aside() -> void:
	Settings.set_value(CrushRules.GENTLE_SETTING, true, false)
	var p := spawn_player(Vector3(0, 0.05, 30))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var r := _life([{"id": "w", "kind": "watch", "name": "A watch", "at": Vector2(0, 0), "yaw": 0.0}])
	await step_ticks(RoadLife.CHECK_FRAMES + 2)
	assert_true(r.built.has("w"), "built")
	var foot: Dictionary = ((r.built["w"] as Dictionary).folk as Array)[2]
	p.global_position = Vector3(foot.pos.x, 0.05, foot.pos.z + 12.0)
	await step_ticks(24)
	assert_eq(int(foot.state), RoadLife.S.CHEER, "he cheers the giant")
	assert_true(float(foot.lean) > 0.05, "and leans back to look up at him")
	assert_eq(_lines.count(str(RoadLife.LINES.watch[0])), 1, "the HUD says it: %s" % str(_lines))
	p.global_position = Vector3(foot.pos.x + 0.4, 0.05, foot.pos.z)
	await step_ticks(12)
	assert_true(int(foot.state) == RoadLife.S.ASIDE or int(foot.state) == RoadLife.S.LOOK, "he steps aside")
	await step_ticks(30)
	assert_true(RoadLife._flat(foot.pos, p.global_position) > 0.6, "out from under his feet")
	assert_false(int(foot.state) == RoadLife.S.SQUASHED or int(foot.state) == RoadLife.S.GONE, "never squashed")
	p.global_position = Vector3(foot.pos.x, 0.05, foot.pos.z + 20.0)
	await step_ticks(30)
	assert_eq(_lines.count(str(RoadLife.LINES.watch[0])), 1, "once a visit")
	r.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_trampling_folk_run_and_can_be_squashed() -> void:
	Settings.set_value(CrushRules.GENTLE_SETTING, false, false)
	Settings.set_value(CrushRules.SETTING, true, false)
	CrushRules.footfall_mode = 1   # (footfalls crush in a test run too)
	var p := spawn_player(Vector3(0, 0.05, 30))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var r := _life([{"id": "h", "kind": "huts", "name": "Huts", "at": Vector2(0, 0), "yaw": 0.0}])
	await step_ticks(RoadLife.CHECK_FRAMES + 2)
	var folk: Array = (r.built["h"] as Dictionary).folk
	var one: Dictionary = folk[0]
	var start: Vector3 = one.pos
	p.global_position = Vector3(start.x, 0.05, start.z + 8.0)
	await step_ticks(40)
	assert_eq(int(one.state), RoadLife.S.FLEE, "they run from him")
	assert_true(RoadLife._flat(one.pos, p.global_position) > 9.0, "away from him")
	assert_true(_lines.has(str(RoadLife.LINES.huts[1])), "the HUD says it: %s" % str(_lines))
	var two: Dictionary = folk[1]
	p.global_position = Vector3(two.pos.x, 0.05, two.pos.z)
	await step_ticks(12)
	assert_true(int(two.state) == RoadLife.S.SQUASHED or int(two.state) == RoadLife.S.GONE,
		"one under his foot is squashed (trample and crush on): %d" % int(two.state))
	await step_ticks(int(RoadLife.SQUASH_S * 60.0) + 10)
	assert_eq(int(two.state), RoadLife.S.GONE, "and gone")
	r.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_the_setting_hides_the_friendly_life_but_not_the_raiders() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var r := _life([
		{"id": "w", "kind": "watch", "name": "A watch", "at": Vector2(0, -40), "yaw": 0.0},
		{"id": "c", "kind": "raiders", "name": "A camp", "at": Vector2(30, -30), "yaw": 0.0,
			"encounter": "encounter.test_late2_camp"},
	])
	await step_ticks(RoadLife.CHECK_FRAMES * 2 + 2)
	assert_true(r.built.has("w") and r.built.has("c"), "both built")
	Settings.set_value(RoadLife.SETTING, false, false)
	await step_ticks(RoadLife.CHECK_FRAMES + 2)
	assert_false(r.built.has("w"), "the watch hidden")
	assert_true(r.built.has("c"), "the raiders' camp stays (its raiders are there either way)")
	r.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_a_cleared_raider_camp_burns_and_rewards_once() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var enc := "encounter.test_late2_camp"
	var r := _life([
		{"id": "c", "kind": "raiders", "name": "A camp", "at": Vector2(0, -30), "yaw": 0.0, "encounter": enc},
		{"id": "h", "kind": "huts", "name": "Huts", "at": Vector2(-150, -10), "yaw": 0.0, "threat": enc},
		{"id": "t", "kind": "caravan", "name": "Traders", "units": 2, "requires": [EncounterDirector.cleared_flag(enc)],
			"route": [Vector2(20, -120), Vector2(20, -200), Vector2(60, -260)]},
	])
	await step_ticks(RoadLife.CHECK_FRAMES * 3 + 2)
	assert_true(r.built.has("c") and not bool((r.built["c"] as Dictionary).burnt), "the camp stands")
	assert_false(r.built.has("t"), "no traders while the raiders hold the road")
	var hut: Dictionary = ((r.built["h"] as Dictionary).folk as Array)[0]
	assert_eq(int(hut.state), RoadLife.S.AFRAID, "the herders keep to their doors")
	assert_true(p.growth.debug_set_stage(7).ok, "stage 7")
	WorldState.set_flag(EncounterDirector.cleared_flag(enc), true)
	Events.encounter_cleared.emit(Sim.tick, enc)
	assert_eq(_xp.size(), 1, "XP once")
	assert_eq(int(_xp[0][0]), int(RoadLife.CAMP_REWARD.xp) + int(RoadLife.CAMP_REWARD.xp_per_stage) * 7, "by his stage")
	assert_true(int(WorldState.inventory.get("item.iron_ingot", 0)) >= 2, "and materials")
	assert_true(_lines.any(func(l: Variant) -> bool: return str(l).begins_with("Raider camp cleared!")), "the HUD says it")
	Events.encounter_cleared.emit(Sim.tick, enc)
	assert_eq(_xp.size(), 1, "only once")
	await step_ticks(RoadLife.CHECK_FRAMES * 4 + 2)
	assert_true(r.built.has("c") and bool((r.built["c"] as Dictionary).burnt), "the camp lies burnt")
	assert_true(r.built.has("t"), "the traders come back")
	await step_ticks(200)
	assert_true(int(hut.state) != RoadLife.S.AFRAID, "the herders come out")
	r.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_a_caravan_rolls_and_halts_for_the_giant() -> void:
	var p := spawn_player(Vector3(0, 0.05, 50))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var r := _life([{"id": "t", "kind": "caravan", "name": "Traders", "units": 2,
		"route": [Vector2(-40, -60), Vector2(-40, -140), Vector2(0, -200)]}])
	await step_ticks(RoadLife.CHECK_FRAMES + 2)
	assert_true(r.built.has("t"), "built")
	var b: Dictionary = r.built["t"]
	var s0 := float(b.s)
	await step_ticks(120)
	assert_true(float(b.s) - s0 > 1.0, "it rolls along its road (%.1f -> %.1f)" % [s0, float(b.s)])
	assert_eq(int(r.stats.moving), 4, "its two wagons and two pairs of oxen, one mesh each")
	assert_eq((b.folk as Array).size(), 4, "two guards and two merchants")
	p.global_position = Vector3(b.anchor.x + 12.0, 0.05, b.anchor.z)
	await step_ticks(30)
	var s1 := float(b.s)
	await step_ticks(60)
	assert_true(bool(b.halted) and absf(float(b.s) - s1) < 0.01, "it halts while he is near")
	p.global_position = Vector3(0, 0.05, 50)
	await step_ticks(int(RoadLife.CALM_S * 60.0) + 90)
	assert_true(float(b.s) - s1 > 0.5, "and rolls on once he has gone (%.1f -> %.1f)" % [s1, float(b.s)])
	# at the road's end it rests and turns about: its last wagon leads it back
	b.s = float(b.length) - 0.1
	r._place_caravan(b, true)
	await step_ticks(4)
	assert_true(float(b.dir) < 0.0 and float(b.pause) > 0.0, "it turns about at the end")
	r.queue_free()
	p.queue_free()
	await step_ticks(2)
