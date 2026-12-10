extends IntegrationSuite
## The titans' first sight (docs/PERFORMANCE.md, "A titan's first sight"): a titan's first frame in view made his
## shaders' programs, 1.6-8.3 s on a software GPU without a shader cache, 6.8 s and 5.6 s on the Web build - and
## again each time a titan was built after the last one using a shader was freed, as the Shader went with its last
## material (TitanBody.kept_shader keeps them: tests/integration/test_titan_bodies.gd). TitanWarmUp makes them first:
## behind the loading screen (Main.hold_until_drawn, beside PeopleWarmUp: tests/slow/test_loading_warm_up.gd) the
## titans the level can show near the giant, and in the streamed world each other one as his chunk starts streaming in.
## Headless nothing is drawn; these cases read what is built, where, and what is warmed.

const ENEMIES := "res://scenes/enemies"

var _warmed_before := {}


func before_each() -> void:
	await super()
	_warmed_before = TitanWarmUp.warmed
	TitanWarmUp.warmed = {}
	PersonRig.enable_for_tests()   # (where the titans' rigs draw their models: a display, --skin)


func after_each() -> void:
	PersonRig.reset_for_tests()
	TitanWarmUp.warmed = _warmed_before
	await super()


## The rig script a scene's root uses (its *_rig.gd ext_resource), "" when none.
static func _rig_of(scene: String) -> String:
	var text := FileAccess.get_file_as_string(scene)
	var re := RegEx.create_from_string("path=\"(res://scripts/presentation/[a-z_]+_rig\\.gd)\"")
	var m := re.search(text)
	return m.get_string(1) if m != null else ""


## True when rig source `src` builds model class `cls`: new, or (POL2) the warm-up's parked model when it kept one.
func _builds(src: String, cls: String) -> bool:
	return src.contains("%s.new()" % cls) or src.contains("TitanWarmUp.take_model(%s)" % cls)


func test_each_titan_names_the_model_his_rig_builds() -> void:
	var classes := {}   # model class name -> its script
	for scene: String in TitanWarmUp.MODELS:
		var path := str(TitanWarmUp.MODELS[scene])
		assert_true(ResourceLoader.exists(scene), "%s exists" % scene)
		var script := load(path) as Script
		assert_true(script != null and script.get_global_name() != "", "%s is a model class" % path)
		if script == null:
			continue
		classes[str(script.get_global_name())] = path
		var rig := _rig_of(scene)
		assert_true(_builds(FileAccess.get_file_as_string(rig), str(script.get_global_name())),
			"%s's rig (%s) builds %s" % [scene.get_file(), rig.get_file(), script.get_global_name()])
	# and every enemy whose rig builds one of those models is a titan here
	for f in DirAccess.get_files_at(ENEMIES):
		if not f.ends_with(".tscn"):
			continue
		var scene := ENEMIES.path_join(f)
		var src := FileAccess.get_file_as_string(_rig_of(scene)) if _rig_of(scene) != "" else ""
		for cls: String in classes:
			if _builds(src, cls):
				assert_eq(str(TitanWarmUp.MODELS.get(scene, "")), str(classes[cls]), "%s draws %s: warmed" % [f, cls])
	# and those are the models whose shaders are kept (test_titan_bodies.gd)
	var kept: Array = (load("res://tests/integration/test_titan_bodies.gd") as GDScript).get("MODEL_SCRIPTS")
	var models: Array = TitanWarmUp.MODELS.values()
	kept = kept.duplicate()
	kept.sort()
	models.sort()
	assert_eq(models, kept, "the warmed models are the ones whose shaders are kept for the session")


## The titans a level can show (EncounterDirector.showable_spawns): its encounters' titans not cleared, whose flags
## allow them now.
func test_the_titans_a_level_can_show() -> void:
	var valley := _titans_of("level.valley")
	assert_eq(valley, ["ogre_king"], "the Valley: the Ogre King")
	WorldState.set_flag("world.ogre_king.defeated", true)
	assert_eq(_titans_of("level.valley"), [], "none once he has fallen")
	var world_titans := _titans_of("level.world")
	assert_eq(world_titans, ["bastion", "cinder", "frostbound", "hollow", "rootwarden", "stoneback"],
		"the world at the start: the six that wait (the Stormcaller from act two, the Worldbreaker once he wakes)")
	WorldState.set_flag("act.two.begun", true)
	WorldState.set_flag("lead.worldbreaker.awake", true)
	WorldState.set_flag("boss.cinder.outcome", "slain")
	assert_eq(_titans_of("level.world"), ["bastion", "frostbound", "hollow", "rootwarden", "stoneback", "stormcaller",
		"worldbreaker"], "act two and the Worldbreaker awake bring theirs; a titan fought is not warmed")


func _titans_of(level_id: String) -> Array:
	var lr := LevelRoot.new()
	lr.level_id = level_id
	var d := EncounterDirector.new()
	d.level = lr
	d.reload_encounters()
	var out := []
	for s: Dictionary in d.showable_spawns(TitanWarmUp.MODELS):
		var t := str(s.scene).get_file().get_basename()
		if bool(s.allowed) and not out.has(t):
			out.append(t)
	out.sort()
	d.free()
	lr.free()
	return out


func test_a_titan_is_warmed_inside_the_giant_once() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = Vector3(0, 6, 9)
	var level := Node3D.new()
	level.name = "WarmLevel"
	world.add_child(level)
	var lr := LevelRoot.new()
	lr.level_id = "level.valley"
	var d := EncounterDirector.new()
	d.name = "EncounterDirector"
	level.add_child(d)
	Sim.remove_hooks(d)   # (no update: the Ogre King's encounter is not run here)
	d.level = lr
	d.reload_encounters()
	PersonRig.reset_for_tests()
	assert_eq(TitanWarmUp.place(cam, level), null, "where the titans' rigs draw no model (headless, --no-skin): none")
	PersonRig.enable_for_tests()
	var w := TitanWarmUp.place(cam, level)
	assert_true(w != null, "a level with a titan to show: a warm-up")
	if w == null:
		lr.free()
		return
	assert_eq(w.drawing.keys(), ["res://scenes/enemies/ogre_king.tscn"], "the Valley's titan built at once")
	var m := w.drawing.values()[0] as Node3D
	assert_true(m != null and m.get("model") != null, "his model, built as his rig builds it")
	assert_true(m.scale.is_equal_approx(Vector3.ONE * TitanWarmUp.SHRINK), "shrunk to a few centimetres")
	var mid := (p.body_shape as Node3D).global_position
	assert_true(w.global_position.distance_to(mid) < 0.01, "inside the giant's body (the middle of his capsule)")
	var cap := (p.body_shape as CollisionShape3D).shape as CapsuleShape3D
	var box := AABB()
	for gi: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
		box = box.merge(gi.global_transform * gi.get_aabb()) if box.has_volume() else gi.global_transform * gi.get_aabb()
	assert_true(box.size.length() < cap.radius, "all of him well within the giant (%.3f m)" % box.size.length())
	assert_false(w.watching(), "the Valley is not streamed: nothing to watch for in play")
	TitanWarmUp.loaded(w)
	assert_true(TitanWarmUp.warmed.has("res://scenes/enemies/ogre_king.tscn"), "once drawn, he is warm")
	await get_tree().process_frame
	assert_false(is_instance_valid(w), "and the warm-up is gone")
	assert_eq(TitanWarmUp.place(cam, level), null, "a second load warms nothing again")
	# POL2: his warm model is kept (parked hidden and still under the level) for his first spawn; nothing else is left
	var pool := level.get_node_or_null(TitanWarmUp.POOL_NODE) as Node3D
	assert_true(pool != null and not pool.visible and pool.process_mode == Node.PROCESS_MODE_DISABLED,
		"his warm model parked hidden and still")
	var left := 0
	for gi: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		if pool == null or not pool.is_ancestor_of(gi):
			left += 1
	assert_eq(left, 0, "nothing is left drawing")
	assert_true(TitanWarmUp.pooled().has("res://scripts/presentation/ogre_king_model.gd"), "kept for his rig")
	lr.free()


## In the streamed world a titan is warmed as the giant comes within the load ring of the chunk his encounter stands
## in: as that chunk starts streaming in, so before his encounter can run.
func test_the_world_warms_a_titan_as_the_giant_nears_his_ground() -> void:
	assert_eq(TitanWarmUp.AHEAD_RINGS, 0, "as his chunk starts streaming in")
	assert_true(TitanWarmUp.due(Vector2i(5, -1), Vector2i(6, -1), 1), "the next chunk (the load ring): due")
	assert_false(TitanWarmUp.due(Vector2i(4, -1), Vector2i(6, -1), 1), "two chunks off: not yet")
	assert_true(TitanWarmUp.due(Vector2i(7, 0), Vector2i(6, -1), 1), "on any side")
	assert_false(TitanWarmUp.due(Vector2i(6, 1), Vector2i(6, -1), 1), "but not further")


## The streamed world: the giant at the Breach-top waystone (where E2's Cinder Road save wakes him), two chunks from
## the Cinder Titan's - nothing behind the loading screen; then, in play, each titan as his chunk starts streaming in,
## one a look - the node stays while titans are left to warm. And a giant waking beside a titan's chunk warms him at
## once, behind the loading screen.
func test_in_the_world_each_titan_is_warmed_as_his_chunk_starts_streaming_in() -> void:
	add_box(Vector3(40, 1, 40), Vector3(168, -0.5, -1262))
	add_box(Vector3(40, 1, 40), Vector3(300, -0.5, -1262))
	add_box(Vector3(40, 1, 40), Vector3(-440, -0.5, -1300))
	var p := spawn_player(Vector3(168, 0.05, -1262))
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = p.global_position + Vector3(0, 6, 9)
	var level := _streamed_level()
	world.add_child(level)
	var s := ChunkStreamer.new()
	s.configure(GameData.get_record("level.world").get("world", {}) as Dictionary, level)
	level.set("streamer", s)
	var lr := LevelRoot.new()
	lr.level_id = "level.world"
	var d := EncounterDirector.new()
	d.name = "EncounterDirector"
	level.add_child(d)
	Sim.remove_hooks(d)   # (no update: no encounter is run here)
	d.level = lr
	d.reload_encounters()
	var w := TitanWarmUp.place(cam, level)
	assert_true(w != null, "a streamed level with titans to show: a warm-up")
	if w != null:
		assert_eq(w.drawing.size(), 0, "at the Breach-top no titan's chunk loads with the level: none behind the screen")
		assert_true(w.watching(), "they are left to warm in play")
		TitanWarmUp.loaded(w)
		await get_tree().process_frame
		assert_true(is_instance_valid(w), "the node stays")
		# the giant goes east along the Chain Road: the Ember Hollow's chunk starts streaming in
		p.global_position = Vector3(300, 0.05, -1262)
		var guard := 0
		var shown := []   # each frame he is drawn: how many of his shaders' parts are shown
		var all_keys := 0
		while TitanWarmUp.warmed.is_empty() and guard < 240:
			guard += 1
			await get_tree().process_frame
			for m: Node3D in w.drawing.values():
				var keys := {}
				var on := {}
				for gi: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
					keys[TitanWarmUp.shader_key(gi)] = true
					if gi.layers != 0:
						on[TitanWarmUp.shader_key(gi)] = true
				all_keys = keys.size()
				shown.append(on.size())
		assert_eq(_names(TitanWarmUp.warmed), ["cinder"], "the Cinder Titan warmed as his chunk starts streaming in")
		var steps := shown.size() > 0 and int(shown[0]) == 1
		for i in range(1, shown.size()):
			steps = steps and int(shown[i]) - int(shown[i - 1]) in [0, 1]
		assert_true(all_keys > 1 and steps, "shown a shader at a time, one more a frame (%s of %d)" % [shown, all_keys])
		assert_true(shown.size() >= all_keys + TitanWarmUp.FRAMES - 1 and int(shown[-1]) == all_keys,
			"all of him drawn FRAMES frames before he is freed (%s)" % [shown])
		# then west toward the Kingsward, where the Hollow waits (-700, -1460) and - once he wakes - the Worldbreaker
		# (-300, -1600): both their chunks start streaming in at once
		WorldState.set_flag("lead.worldbreaker.awake", true)
		p.global_position = Vector3(-440, 0.05, -1300)
		guard = 0
		var most := 0
		while TitanWarmUp.warmed.size() < 3 and guard < 480:
			guard += 1
			await get_tree().process_frame
			most = maxi(most, w.drawing.size())
		assert_eq(_names(TitanWarmUp.warmed), ["cinder", "hollow", "worldbreaker"],
			"the Hollow and the Worldbreaker warmed in play as their chunks start streaming in, nobody else")
		assert_eq(most, 1, "one titan a look in play: no frame makes two titans' programs")
		assert_true(is_instance_valid(w) and w.drawing.is_empty() and w.watching(), "drawn and freed; still watching")
		w.queue_free()
		await get_tree().process_frame
	# a giant waking beside the Ember Hollow's chunk: the Cinder Titan behind the loading screen
	TitanWarmUp.warmed = {}
	p.global_position = Vector3(300, 0.05, -1262)
	var w2 := TitanWarmUp.place(cam, level)
	assert_true(w2 != null and _names(w2.drawing) == ["cinder"], "his chunk loads with the level: he is warmed at once")
	if w2 != null:
		w2.free()
	s.nav_maps.free_all()
	s.free()
	lr.free()
	await get_tree().process_frame


## A level that answers `streamer` as WorldRoot does.
static func _streamed_level() -> Node3D:
	var gd := GDScript.new()
	gd.source_code = "extends Node3D\nvar streamer: ChunkStreamer = null\n"
	gd.reload()
	var lv := Node3D.new()
	lv.set_script(gd)
	lv.name = "WorldLevel"
	return lv


static func _names(d: Dictionary) -> Array:
	var out := []
	for k: Variant in d:
		out.append(str(k).get_file().get_basename())
	out.sort()
	return out
