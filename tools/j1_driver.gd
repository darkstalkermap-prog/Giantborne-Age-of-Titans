extends Node
## J1: the driver of tools/j1_stills.gd (see there for the command line and the shots). It stages the beanstalk story
## through its own flags (JackStory.errand_flags, the dialogue's outcomes, the titans' flags) and the quests' own
## evaluation, puts the site in step (BeanstalkSite.refresh) and saves <shot>.png at 1280 x 720. Staged, never played.

const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES := 20
const PREFIX := "J1_STILLS "

var out_dir := ""
var shot := "all"
var _written := PackedStringArray()
var _p: GiantPlayer
var _w: WorldRoot
var _site: BeanstalkSite
var _stack: ScreenStack


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--j1-out="):
			out_dir = arg.substr(9)
		elif arg.begins_with("--j1-shot="):
			shot = arg.substr(10)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://j1_stills")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	_p = get_tree().get_first_node_in_group("player") as GiantPlayer
	var roots := get_tree().root.find_children("*", "WorldRoot", true, false)
	_w = roots[0] as WorldRoot if not roots.is_empty() else null
	_stack = get_tree().get_first_node_in_group(ScreenStack.GROUP) as ScreenStack
	await _frames(120)
	var sites := get_tree().root.find_children("BeanstalkSite", "", true, false)
	_site = sites[0] as BeanstalkSite if not sites.is_empty() else null
	if _site == null:
		print(PREFIX + "{\"error\": \"no BeanstalkSite\"}")
		get_tree().quit(2)
		return
	_p.entity.apply_status("status.debug_invulnerable", NAN, -1.0, "j1_stills")
	_p.router.use_injection = true
	var shots: Array = ["stages", "jack", "goose", "pond", "chapters", "castle", "ending"] if shot == "all" else shot.split(",")
	for s: Variant in shots:
		if has_method("_shot_" + s):
			await call("_shot_" + s)
	print(PREFIX + JSON.stringify({"shots": Array(_written)}))
	get_tree().quit(0)


# --------------------------------------------------------------------------- the story's state

## Plays chapters 1..n-1 to the end and starts chapter n at its first errand (n 10: all nine done).
func _story_at(n: int, start := true) -> void:
	for k in range(1, mini(n, 10)):
		_play_chapter(k, true)
	if n <= 9 and start:
		WorldState.set_flag(QuestConditions.outcome_flag("dialogue.jack", "start_%d" % n), true)
		Quests.evaluate_now()
	_site.refresh(false)


func _play_chapter(k: int, finish: bool) -> void:
	if JackStory.chapter_done(WorldState.flags, k):
		return
	WorldState.set_flag(QuestConditions.outcome_flag("dialogue.jack", "start_%d" % k), true)
	Quests.evaluate_now()
	if k == 2:
		for id: String in JackStory.FENCES:
			WorldState.record_destroyed(id, 1)
	var fl := JackStory.errand_flags(k)
	for f: String in fl:
		WorldState.set_flag(f, fl[f])
	Quests.evaluate_now()
	if k == 9:
		WorldState.set_flag(str(JackStory.chapter(9).flag), true)
		Quests.evaluate_now()
		if finish:
			WorldState.set_flag(JackStory.ENDING, JackStory.ENDING_STANDING)
			Quests.evaluate_now()
		return
	WorldState.set_flag(QuestConditions.outcome_flag("dialogue.jack", "told_%d" % k), true)
	Quests.evaluate_now()
	if finish:
		WorldState.set_flag(str(JackStory.chapter(k).flag), true)
		Quests.evaluate_now()


# --------------------------------------------------------------------------- shots

## The giant's growth stage when the stalk reaches each of its stages (the stage he has when its titan falls).
const GIANT_AT_STALK := [3, 3, 4, 5, 5, 6, 7, 8, 9, 10]


func _set_stage(stage: int) -> void:
	var old := _p.current_growth_stage()
	_p.set_profile(PlayerGrowth.find_profile(GameData.records_of_type("growth_profile"), stage))
	GameSession.character["growth_stage"] = stage
	Events.growth_changed.emit(Sim.tick, _p.entity.entity_id, old, stage)


## --j1-stages=a,b: only those stages (the iteration's shortcut); --j1-tag=x: a suffix on every file name.
func _stage_list() -> Array:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--j1-stages="):
			return Array(arg.substr(12).split(",")).map(func(s: String) -> int: return int(s))
	return range(0, 10)


func _shot_stages() -> void:
	var root := JackPlaces.on_ground(JackPlaces.ROOT)
	await _put(root + Vector3(30, 0, 40), Vector3(-1, 0, -1))
	for n: int in _stage_list():
		_reset_story()
		if n > 0:
			_story_at(n + 1, false)
		else:
			_story_at(1)
		_site.refresh(false)
		_set_stage(GIANT_AT_STALK[n])
		var h := maxf(BeanstalkModel.height(n), 1.0)
		var g := BeanstalkModel.girth(n)
		# the giant of the matching stage beside it, for scale
		var gh := float(_p.profile.get("height_m", 4.0))
		# beside the stalk across the camera's view (the camera looks in from +x +z), facing it
		var side := root + Vector3(0.66, 0, -0.75) * (g * 0.5 + gh * 0.45 + 4.0)
		await _put(side, root - side)
		var d := h * 0.95 + gh * 2.0 + 6.0
		await _view("stage_%d_near" % n, root + Vector3(d * 0.75, maxf(h * 0.22, 2.0), d * 0.66), root + Vector3(0, h * 0.47, 0), 30, 60.0)
		var bd := g * 2.6 + gh * 1.6 + 5.0
		await _view("stage_%d_base" % n, root + Vector3(bd * 0.7, gh * 0.5 + 1.0, bd * 0.72), root + Vector3(0, gh * 0.45, 0), 30, 60.0)
		if n >= 3:
			# from Millford's east road, 700 m off: the far LOD
			await _view("stage_%d_far" % n, root + Vector3(640, 90, -260), root + Vector3(0, 170, 0), 30, 50.0)
	_reset_story()
	_set_stage(3)


func _shot_jack() -> void:
	_reset_story()
	_site.refresh(false)
	var jack := JackPlaces.JACK
	await _put(jack + Vector3(14, 0, -12), Vector3(-1, 0, 1))
	await _frames(60)
	var g := JackPlaces.on_ground(jack)
	var e := Sim.get_entity(BeanstalkSite.JACK_ID)
	if e != null and e.get_parent() is Node3D:
		g = (e.get_parent() as Node3D).global_position
	# he faces the way into Millford (east): the camera in front of him, a little to his side
	await _view("jack_close", g + Vector3(2.2, 1.25, -0.8), g + Vector3(0, 1.0, 0), 40, 45.0)
	await _view("jack_patch", g + Vector3(10, 6, -14), JackPlaces.on_ground(JackPlaces.ROOT), 30, 55.0)
	await _view("jack_back", g + Vector3(-1.6, 1.4, 1.9), g + Vector3(0, 1.0, 0), 20, 45.0)
	await _view("jack_side", g + Vector3(0.4, 1.2, 2.4), g + Vector3(0, 0.95, 0), 20, 45.0)
	_stack.close_all()
	_hud(true)
	await _shot("jack_giant")
	# a chapter waiting on its titan: the quiet mark over Jack, the tracker's and the journal's line
	_story_at(2)
	_play_chapter(2, false)
	Quests.track("quest.jack_2")
	await _put(jack + Vector3(26, 0, -20), Vector3(-1, 0, 1))
	await _frames(40)
	_stack.close_all()
	_hud(true)
	await _shot("jack_waiting", 40)
	var ps := _stack.open("player", {"player": _p, "tab": "Journal"}) as PlayerScreen
	await _frames(40)
	var j := ps.page("Journal") as JournalScreen
	if j != null:
		j.select("quest.jack_2")
	await _shot("jack_waiting_journal", 10)
	_stack.close_all()
	ps = _stack.open("player", {"player": _p, "tab": "Map"}) as PlayerScreen
	await _shot("jack_waiting_map", 40)
	_stack.close_all()
	_reset_story()


func _shot_goose() -> void:
	_reset_story()
	_story_at(4)
	Quests.track("quest.jack_4")
	var goose := JackPlaces.on_ground(JackPlaces.GOOSE)
	await _put(goose + Vector3(9, 0, 9), Vector3(-1, 0, -1))
	await _frames(30)
	_p.visible = false
	await _view("goose_field", goose + Vector3(7, 3.5, 6), goose + Vector3(0, 1.4, 0), 30, 50.0)
	await _frames(70)
	await _view("goose_field_2", goose + Vector3(-6, 3.0, 7), goose + Vector3(0, 1.4, 0), 10, 50.0)
	_p.visible = true
	_stack.close_all()
	_hud(true)
	await _shot("goose_cue", 30)
	_site._take_goose(_p)
	await _frames(30)
	await _shot("goose_carried", 30)
	var nest := JackPlaces.on_ground(JackPlaces.NEST)
	await _put(nest + Vector3(40, 0, 30), (nest - (nest + Vector3(40, 0, 30))))
	await _frames(30)
	await _shot("goose_carried_to_nest", 30)
	await _put(nest + Vector3(8, 0, 6), Vector3(-1, 0, -0.75))
	await _frames(30)
	await _shot("goose_home", 30)
	_reset_story()


func _shot_pond() -> void:
	_reset_story()
	_story_at(2)
	Quests.track("quest.jack_2")
	var pond := JackPlaces.on_ground(JackPlaces.POND)
	await _put(pond + Vector3(30, 0, -22), (pond - (pond + Vector3(30, 0, -22))))
	await _frames(30)
	_p.visible = false
	await _view("pond_view", pond + Vector3(26, 9, -20), pond, 30, 55.0)
	await _view("pond_low", pond + Vector3(-14, 2.5, 12), pond, 20, 60.0)
	_p.visible = true
	_hud(true)
	await _shot("pond_cue", 30)
	await _put(pond + Vector3(2, 0, 1), Vector3(-1, 0, 0))
	await _frames(20)
	await _frames(40)
	await _shot("pond_wading", 10)
	_reset_story()


func _shot_chapters() -> void:
	var places := {1: JackPlaces.ROOT, 2: JackPlaces.POND, 3: JackPlaces.WOODCUTTERS, 4: JackPlaces.GOOSE,
		5: JackPlaces.HEARTH, 6: JackPlaces.ROOT, 7: JackPlaces.ROOT, 8: JackPlaces.ROOT, 9: JackPlaces.ROOT}
	for n in range(1, 10):
		_reset_story()
		_story_at(n)
		Quests.track("quest.jack_%d" % n)
		var at: Vector3 = places[n]
		var g := BeanstalkModel.girth(JackStory.stalk_stage(WorldState.flags))
		await _put(JackPlaces.on_ground(at + Vector3(g * 0.5 + 16, 0, 18)), (at - (at + Vector3(16, 0, 18))))
		await _frames(30)
		_stack.close_all()
		_hud(true)
		await _shot("hud_%d" % n, 40)
		var ps := _stack.open("player", {"player": _p, "tab": "Journal"}) as PlayerScreen
		await _frames(40)
		var j := ps.page("Journal") as JournalScreen
		if j != null:
			j.select("quest.jack_%d" % n)
		await _shot("journal_%d" % n, 10)
		_stack.close_all()
		await _frames(5)
	_reset_story()


func _shot_castle() -> void:
	_reset_story()
	_story_at(9)
	var root := JackPlaces.on_ground(JackPlaces.ROOT)
	await _put(root + Vector3(14, 0, 6), Vector3(-1, 0, 0))
	await _frames(30)
	_stack.close_all()
	_hud(true)
	await _shot("castle_climb_prompt")
	var cp := func(x: float, y: float, z: float) -> Vector3: return JackPlaces.castle_point(Vector3(x, 0, z)) + Vector3(0, y, 0)
	_p.visible = false
	await _view("castle_from_ground", root + Vector3(330, 30, 260), cp.call(70, 10, -4), 40, 50.0)
	await _view("castle_from_ground_near", root + Vector3(120, 8, 90), cp.call(60, 0, -4), 30, 60.0)
	await _view("castle_exterior_close", cp.call(-90, 30, 150), cp.call(70, 10, -4), 30, 55.0)
	await _view("castle_exterior_below", cp.call(-60, -70, 40), cp.call(60, 0, -4), 30, 60.0)
	_p.visible = true
	_hud(false)
	_site.climb_up(_p)
	for i in 4:
		await _shot("climb_%d" % (i + 1), 12)
	while _site._busy:
		await _frames(5)
	_hud(true)
	await _shot("castle_arrive")
	_p.visible = false
	await _view("castle_hall", cp.call(30, 20, 2), cp.call(110, 12, -4), 30, 65.0)
	await _view("castle_hall_back", cp.call(140, 30, 20), cp.call(20, 14, -6), 30, 65.0)
	await _view("castle_gate", cp.call(60, 10, -10), cp.call(20, 26, -4), 30, 65.0)
	await _view("castle_table", cp.call(84, 16, 10), cp.call(112, 13, -4), 30, 55.0)
	await _view("castle_harp", cp.call(110, 14, -18), cp.call(128, 10, -30), 30, 55.0)
	await _view("castle_nest", cp.call(70, 10, 6), cp.call(52, 1, 22), 30, 55.0)
	await _view("castle_carving", cp.call(100, 20, -4), cp.call(148, 20, -4), 30, 55.0)
	await _view("castle_columns", cp.call(40, 4, -10), cp.call(120, 30, -30), 30, 65.0)
	_p.visible = true
	GameSession.place_player(_p, Transform3D(Basis(Vector3.UP, -PI * 0.5), cp.call(98, 0.3, -4)))
	_face(Vector3(1, 0, 0))
	await _frames(30)
	await _shot("castle_gift_prompt")
	GameSession.place_player(_p, Transform3D(Basis(Vector3.UP, -PI * 0.5), cp.call(128, 0.3, -4)))
	_face(Vector3(1, 0, 0))
	await _frames(30)
	await _shot("castle_carving_prompt")
	_site.climb_down()
	await _frames(240)
	_reset_story()


func _shot_ending() -> void:
	_reset_story()
	_story_at(10)
	_site.refresh(false)
	var root := JackPlaces.on_ground(JackPlaces.ROOT)
	await _put(root + Vector3(40, 0, 40), Vector3(-1, 0, -1))
	_p.visible = false
	await _view("ending_standing", root + Vector3(70, 22, 60), root + Vector3(0, 30, 0), 40, 60.0)
	_p.visible = true
	var ps := _stack.open("player", {"player": _p, "tab": "Journal"}) as PlayerScreen
	await _frames(40)
	var j := ps.page("Journal") as JournalScreen
	if j != null:
		j.select("quest.jack_9")
	await _shot("ending_standing_journal", 10)
	_stack.close_all()
	WorldState.set_flag(JackStory.ENDING, JackStory.ENDING_FELLED)
	_site.refresh(false)
	_p.visible = false
	await _view("ending_felled", root + Vector3(40, 14, 34), root + Vector3(0, 2, 0), 40, 60.0)
	_p.visible = true
	ps = _stack.open("player", {"player": _p, "tab": "Journal"}) as PlayerScreen
	await _frames(40)
	j = ps.page("Journal") as JournalScreen
	if j != null:
		j.select("quest.jack_9")
	await _shot("ending_felled_journal", 10)
	_stack.close_all()


func _reset_story() -> void:
	for k: String in WorldState.flags.keys():
		if k.begins_with("jack.") or k.begins_with("quest.jack_") or k.begins_with("dialogue.jack.") \
				or k.begins_with("dialogue.woodcutter_boss."):
			WorldState.flags.erase(k)
	for id: String in JackStory.FENCES:
		WorldState.deltas.erase(id)
	for t: Dictionary in JackStory.CHAPTERS:
		if str(t.flag) != "world.ogre_king.defeated":
			WorldState.flags.erase(str(t.flag))
	_site.in_castle = false
	_site.refresh(false)


# --------------------------------------------------------------------------- the camera and the frames

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(item: String, settle := SETTLE_FRAMES) -> void:
	await _frames(settle)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_size() != SIZE:
		img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
	var path := out_dir.path_join("%s.png" % item)
	img.save_png(path)
	_written.append(path)


func _ground_or_nan(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 900.0, at.z), Vector3(at.x, -100.0, at.z))
	q.collision_mask = HitQueryAdapter.LAYER_WORLD
	var hit := _p.get_world_3d().direct_space_state.intersect_ray(q)
	return float((hit.position as Vector3).y) if not hit.is_empty() else NAN


func _put(at: Vector3, facing: Vector3) -> void:
	var wait := 0
	while _w != null and is_nan(_w.height_at(at)) and wait < 1800:
		GameSession.place_player(_p, Transform3D(Basis(), Vector3(at.x, 400.0, at.z)))
		_w.streamer.load_ring_slice(at)
		await get_tree().process_frame
		wait += 1
	var y := JackPlaces.ground_y(at.x, at.z, at.y)
	var yaw := TargetingRules.yaw_of(facing) if facing.length_squared() > 0.0 else 0.0
	GameSession.place_player(_p, Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, y + 0.3, at.z)))
	_face(facing)
	await _frames(20)


func _face(dir: Vector3) -> void:
	_p.camera_rig.yaw = TargetingRules.yaw_of(Vector3(dir.x, 0.0, dir.z))


func _hud(on: bool) -> void:
	for n in get_tree().root.find_children("*", "", true, false):
		if n is Hud:
			(n as Hud).visible = on
			if n.get_parent() is CanvasLayer:
				(n.get_parent() as CanvasLayer).visible = on


func _view(item: String, from: Vector3, to: Vector3, settle := 30, fov := 60.0) -> void:
	_stack.close_all()
	_hud(false)
	var cam := Camera3D.new()
	cam.far = 4000.0
	cam.fov = fov
	_p.get_parent().add_child(cam)
	cam.global_transform = Transform3D(Basis.looking_at(to - from, Vector3.UP), from)
	cam.make_current()
	await _shot(item, settle)
	cam.clear_current()
	cam.queue_free()
	_p.camera_rig.camera.make_current()
	_hud(true)
