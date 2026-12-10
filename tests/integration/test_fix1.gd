extends IntegrationSuite
## FIX1: the small left-overs of the play packages.
##   * the region banner in the map's plain words ("Too big for you yet", nothing when he is big enough), and no
##     growth-stage number in what the player reads (TextUtil.plain_growth, the size names);
##   * Story difficulty: an enemy's and a titan's attack windups run 30 % longer (CombatController.windup_scale), the
##     shared action records untouched;
##   * a death in a boss or titan fight wakes the giant just outside the fight (ArenaWake), not at the far checkpoint;
##   * the world map marks the shrine GrowGuide points to.

const SLASH := "ability.soldier_slash"
const BOSS := "test.fix1.boss"
const Banner := preload("res://ui/hud/region_banner.gd")


func after_each() -> void:
	Settings.values = Settings.DEFAULTS.duplicate(true)
	Difficulty.reset()
	GameSession.wake_spot = {}
	await super()


# --------------------------------------------------------------------------- words

func test_the_region_banner_uses_the_maps_plain_words() -> void:
	var small := Banner.banner_lines("region.greywood", 1)
	assert_eq([small.subtitle, small.warn], ["Too big for you yet", true], "too small: the map's words, in the warning colour")
	assert_eq(Banner.TOO_BIG, MapScreen.TOO_BIG, "the same words as the map")
	var big := Banner.banner_lines("region.greywood", 10)
	assert_eq([big.subtitle, big.warn], ["", false], "big enough: nothing under the name")
	for rec: Dictionary in GameData.records_of_type("region"):
		for stage in range(1, 11):
			var l := Banner.banner_lines(str(rec.id), stage)
			assert_false(str(l.get("subtitle", "")).to_lower().contains("stage"), "%s at %d: no stage number" % [rec.id, stage])


func test_no_stage_numbers_in_what_the_player_reads() -> void:
	var cases := [["Too deep to wade. Grow to stage 4, or cross at Brannock Bridge.", "Too deep to wade. Grow bigger, or cross at Brannock Bridge."],
		["Only a colossus strides up them: grow to stage 7 at the Rimstone.", "Only a colossus strides up them: grow bigger at the Rimstone."],
		["Too small to uproot this oak (stage 3).", "Too small to uproot this oak."],
		["Too narrow. You have outgrown the Needle: it fits a giant of stage 4 or less. The north ridge's rockfall opens to a giant of stage 5.",
			"Too narrow. You have outgrown the Needle: it fits a smaller giant. The north ridge's rockfall opens to a bigger giant."],
		["SEALED — STAGE 4", "SEALED"],
		["A quiet road.", "A quiet road."]]
	for c: Array in cases:
		assert_eq(TextUtil.plain_growth(str(c[0])), str(c[1]), "plain: %s" % c[0])
	assert_eq(PlayerGrowth.size_name(4), "Great Giant", "a stage by its name")
	assert_false(Hud.mode_line(false, 3, false).contains("Stage"), "the mode line names the size: %s" % Hud.mode_line(false, 3, false))
	assert_eq(Hud.reason_text("locked", GameData.get_action("ability.boulder_hurl")), "Grow first", "a locked slot")
	# every shipped record's player text: a stage number only where plain_growth takes it out
	var fields := ["locked_message", "locked_text", "objective", "waiting_text", "stage_message", "journal_note"]
	var left := PackedStringArray()
	for type: String in ["prop", "quest", "dialogue", "region", "settlement"]:
		for rec: Dictionary in GameData.records_of_type(type):
			_collect_stage_words(rec, fields, str(rec.get("id", "")), left)
	assert_eq(left, PackedStringArray(), "no shipped line names a growth stage")


func _collect_stage_words(v: Variant, fields: Array, where: String, out: PackedStringArray) -> void:
	var rx := RegEx.create_from_string("(?i)\\bstages? \\d")
	if typeof(v) == TYPE_DICTIONARY:
		for k: Variant in (v as Dictionary):
			var x: Variant = v[k]
			if typeof(x) == TYPE_STRING and (fields.has(str(k)) or (str(k) == "text" and where != "")):
				if rx.search(TextUtil.plain_growth(str(x))) != null:
					out.append("%s.%s: %s" % [where, k, x])
			else:
				_collect_stage_words(x, fields, where, out)
	elif typeof(v) == TYPE_ARRAY:
		for x: Variant in v:
			_collect_stage_words(x, fields, where, out)


# --------------------------------------------------------------------------- Story's windups

func test_story_windups_are_longer_for_enemies_only() -> void:
	var rec := GameData.get_action(SLASH)
	var base := rec.windup_ticks
	assert_eq(Difficulty.windup_scale(), 1.0, "Normal: the records' windups")
	Settings.set_value(Difficulty.SETTING, Difficulty.STORY, false)
	assert_near(Difficulty.windup_scale(), 1.3, 1e-6, "Story: 30 % longer")
	var s := spawn_soldier(Vector3(0, 0.05, -6), 0.0, "test.fix1.soldier")
	await step_ticks(2)
	assert_near(s.controller.windup_scale, 1.3, 1e-6, "the enemy takes Story's scale each tick")
	s.controller.force_action(rec)
	var running := s.controller.action
	assert_eq(running.id, SLASH, "the slash runs")
	assert_eq(running.windup_ticks, roundi(base * 1.3), "its windup %d -> %d ticks" % [base, roundi(base * 1.3)])
	assert_eq([running.active_ticks, running.recovery_ticks], [rec.active_ticks, rec.recovery_ticks], "the blow and the recovery as recorded")
	assert_eq(rec.windup_ticks, base, "the shared record is untouched")
	assert_eq(s.controller.phase(), ActionDef.Phase.WINDUP, "winding up")
	var p := spawn_player(Vector3(0, 0.05, 4))
	await step_ticks(2)
	assert_near(p.controller.windup_scale, 1.0, 1e-6, "the giant's own swings keep their timing")
	Settings.set_value(Difficulty.SETTING, Difficulty.NORMAL, false)
	Difficulty.story_fight = "boss:" + BOSS
	assert_near(Difficulty.windup_scale(), 1.3, 1e-6, "a fight made easier: longer windups too")
	Difficulty.story_fight = ""
	await step_ticks(1)
	assert_near(s.controller.windup_scale, 1.0, 1e-6, "Normal again")
	var c := CombatController.new("x", s.entity.combatant)
	c.windup_scale = 1.3
	assert_true(c.timed_def(rec) == c.timed_def(rec), "one copy per action, kept")
	assert_true(c.timed_def(GameData.get_action("action.dodge")) == GameData.get_action("action.dodge"), "a dodge is no attack")


# --------------------------------------------------------------------------- waking by the fight

func _arena(at: Vector3, radius := 40.0) -> BossArena:
	var a := BossArena.new()
	a.boss_id = BOSS
	a.encounter_id = ""
	a.engage_area_id = ""
	a.gate_path = NodePath("")
	a.pillars_path = NodePath("")
	a.inner_radius_m = radius
	a.defeated_flag = "test.fix1.defeated"
	a.position = at
	world.add_child(a)
	return a


func test_the_wake_point_lies_just_outside_the_fight_toward_home() -> void:
	add_box(Vector3(700, 1, 700), Vector3(0, -0.6, 0))
	var arena := _arena(Vector3.ZERO)
	var p := spawn_player(Vector3(0, 0.05, 10))
	await step_ticks(2)
	var s := ArenaWake.spot(arena, p, Vector3(0, 0, 300))
	assert_false(s.is_empty(), "a wake point")
	var t: Transform3D = s.transform
	var d := Vector2(t.origin.x, t.origin.z).length()
	assert_true(d > arena.inner_radius_m + 10.0 and d < arena.inner_radius_m + 50.0, "just outside the ring (%.1f m)" % d)
	assert_true(t.origin.z > 0.0 and absf(t.origin.x) < 1.0, "on the way home (%s)" % t.origin)
	assert_near(t.origin.y, 0.0, 0.2, "on the ground")
	assert_true((-t.basis.z).dot(Vector3(0, 0, -1)) > 0.99, "facing the fight")
	# a size gate's wall where the first point would be: another heading
	var wall := add_box(Vector3(30, 12, 30), Vector3(0, 6, d), SizeGate.layer_for_stage(6))
	var s2 := ArenaWake.spot(arena, p, Vector3(0, 0, 300))
	assert_false(s2.is_empty(), "still a point")
	var o2: Vector3 = (s2.transform as Transform3D).origin
	assert_true(absf(o2.x) > 15.0 or o2.z > d + 15.0, "clear of the wall (%s)" % o2)
	wall.queue_free()
	await step_ticks(1)
	# an enemy standing there: not there
	var guard := spawn_soldier(Vector3(0, 0.05, d), 0.0, "test.fix1.guard")
	await step_ticks(1)
	var s3 := ArenaWake.spot(arena, p, Vector3(0, 0, 300))
	assert_true(s3.is_empty() or ((s3.transform as Transform3D).origin - guard.global_position).length() > ArenaWake.ENEMY_CLEAR_M,
		"never beside a living enemy")
	guard.queue_free()
	await step_ticks(1)
	# the checkpoint as near the fight: no point (the checkpoint, as before)
	assert_true(ArenaWake.spot(arena, p, Vector3(0, 0, 60)).is_empty(), "no gain over a checkpoint 60 m away")
	# no ground (beyond the floor): none
	var far_arena := _arena(Vector3(2000, 0, 0))
	assert_true(ArenaWake.spot(far_arena, p, Vector3(2000, 0, 600)).is_empty(), "no ground: no point")


func test_a_titans_point_is_out_of_his_sight() -> void:
	var t := TitanTerritory.new()
	t.territory_m = 110.0
	t.inner_radius_m = 60.0
	assert_eq(ArenaWake.edge_m(t, Vector2(0, 1)), 110.0, "a titan's ground ends where his sight does")
	t.free()
	var r := BossArena.new()
	r.inner_radius_m = 40.0
	r.floor_rect = Rect2(-90, -75, 180, 150)
	assert_near(ArenaWake.edge_m(r, Vector2(1, 0)), 90.0, 1e-3, "an enclosure: its floor's side")
	assert_near(ArenaWake.edge_m(r, Vector2(0, -1)), 75.0, 1e-3, "and its end")
	r.floor_rect = Rect2()
	assert_eq(ArenaWake.edge_m(r, Vector2(0, 1)), 40.0, "a ring: its radius")
	r.free()


func test_a_death_in_a_boss_fight_wakes_him_by_the_fight() -> void:
	add_box(Vector3(700, 1, 700), Vector3(0, -0.6, 0))
	GameSession.start_world_for_tests("world.cp.hollowmere")
	GameSession.level_id = "level.world"
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	GameSession.on_level_ready(world, p)
	await step_ticks(2)
	var home := GameSession.respawn_transform(GameSession.respawn_id).origin
	assert_true(home.is_finite() and Vector2(home.x, home.z).length() > 300.0, "the checkpoint is far (%s)" % home)
	var arena := _arena(Vector3.ZERO)
	p.global_position = Vector3(0, 0.05, 10)
	arena.state = BossArena.State.ENGAGED
	assert_eq(GameSession.engaged_fights(), PackedStringArray([BOSS]), "the fight is engaged")
	Events.entity_died.emit(Sim.tick, p.entity.entity_id, "")
	assert_false(GameSession.wake_spot.is_empty(), "a wake point is found as he falls")
	var spot: Transform3D = GameSession.wake_spot.transform
	var way := Vector2(home.x, home.z).normalized()
	assert_true(Vector2(spot.origin.x, spot.origin.z).normalized().dot(way) > 0.6, "on the side of the way home")
	GameSession.reload_checkpoint("death")
	GameSession.on_level_ready(world, p)
	assert_true(p.global_position.distance_to(spot.origin) < 0.5, "he wakes there (%s, not %s)" % [p.global_position, home])
	assert_true(GameSession.last_load_message.contains(ArenaWake.MESSAGE), "and is told: %s" % GameSession.last_load_message)
	# the setting off: the checkpoint, as before
	Settings.set_value(ArenaWake.SETTING, false, false)
	Events.entity_died.emit(Sim.tick, p.entity.entity_id, "")
	assert_true(GameSession.wake_spot.is_empty(), "off: no wake point")
	GameSession.reload_checkpoint("death")
	GameSession.on_level_ready(world, p)
	assert_true(Vector2(p.global_position.x - home.x, p.global_position.z - home.z).length() < 20.0, "off: the checkpoint")
	# not in a fight: the checkpoint
	Settings.set_value(ArenaWake.SETTING, true, false)
	arena.state = BossArena.State.WAITING
	Events.entity_died.emit(Sim.tick, p.entity.entity_id, "")
	assert_true(GameSession.wake_spot.is_empty(), "no fight: no wake point")
	# a reload that is no death never uses one
	arena.state = BossArena.State.ENGAGED
	Events.entity_died.emit(Sim.tick, p.entity.entity_id, "")
	assert_false(GameSession.wake_spot.is_empty(), "a point again")
	GameSession.reload_checkpoint("menu")
	GameSession.on_level_ready(world, p)
	assert_true(Vector2(p.global_position.x - home.x, p.global_position.z - home.z).length() < 20.0, "a plain load: the checkpoint")
	arena.state = BossArena.State.WAITING


# --------------------------------------------------------------------------- the map's growth mark

func test_the_map_marks_the_shrine_that_can_grow_him() -> void:
	assert_true(MapScreen.LEGEND.any(func(r: Array) -> bool: return str(r[0]) == "grow"), "the legend names the mark")
	var map := MapScreen.new()
	assert_eq(map.grow_point(), Vector2.INF, "no level shown: no mark")
	map.free()
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(2)
	var idx := WorldIndex.new()
	idx.checkpoints = {"valley.shrine.grove": {"position": Vector3(120, 0, -80), "kind": "shrine", "display_name": "Grove"},
		"valley.cp.forest_road": {"position": Vector3(10, 0, 10), "kind": "waystone", "display_name": "Road"}}
	var best := GrowGuide.best(p, idx)
	assert_false(best.is_empty(), "the Grove can grow a stage-1 giant")
	assert_eq(MapScreen.grow_point_for(p, idx, Vector3.ZERO), Vector2(120, -80), "the mark stands on the shrine the guide names")
	assert_eq(MapScreen.grow_point_for(p, idx, Vector3(5, 0, 7)), Vector2(120, -80), "in the map's own frame")
	Settings.set_value(GrowGuide.SETTING, false, false)
	map = MapScreen.new()
	assert_eq(map.grow_point(), Vector2.INF, "the guide off: no mark")
	map.free()
	Settings.set_value(GrowGuide.SETTING, true, false)
	p.growth_stage = 2   # (the Grove grows a giant to stage 2 at most)
	assert_eq(MapScreen.grow_point_for(p, idx, Vector3.ZERO), Vector2.INF, "the Grove grows no further: no mark")
