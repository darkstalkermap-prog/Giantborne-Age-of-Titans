extends Node
## H5: the driver of tools/h5_stills.gd (see there for the command line and the shots). It stages one scene through
## the game's own rules and saves <shot>_<tag>[_NN].png at 1280 x 720. Staged, never played.

const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES := 20
const PREFIX := "H5_STILLS "
const STONES := Vector3(-300.0, 0.0, -600.0)
const CRAGS_FOOT := Vector3(-285.0, 0.0, -1298.0)
const CRAG_TROLL := Vector3(-352.0, 222.0, -1403.0)

var out_dir := ""
var tag := "after"
var shot := "hud"
var _written := PackedStringArray()
var _info := {}
var _p: GiantPlayer
var _stack: ScreenStack
var _w: WorldRoot


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--h5-out="):
			out_dir = arg.substr(9)
		elif arg.begins_with("--h5-tag="):
			tag = arg.substr(9)
		elif arg.begins_with("--h5-shot="):
			shot = arg.substr(10)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://h5_stills")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	_p = get_tree().get_first_node_in_group("player") as GiantPlayer
	_stack = get_tree().get_first_node_in_group(ScreenStack.GROUP) as ScreenStack
	var roots := get_tree().root.find_children("*", "WorldRoot", true, false)
	_w = roots[0] as WorldRoot if not roots.is_empty() else null
	await _frames(120)   # the world's first ring and the loading screen
	_p.entity.apply_status("status.debug_invulnerable", NAN, -1.0, "h5_stills")
	_p.router.use_injection = true
	match shot:
		"stones":
			await _stones()
		"trolls":
			await _trolls()
		"hud":
			await _hud_loot()
		"talents":
			await _talents()
		"marks":
			await _marks()
	_done()


func _done() -> void:
	_info["shots"] = Array(_written)
	print(PREFIX + JSON.stringify(_info))
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(item: String, settle := SETTLE_FRAMES) -> void:
	await _frames(settle)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_size() != SIZE:
		img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
	var path := out_dir.path_join("%s_%s.png" % [item, tag])
	img.save_png(path)
	_written.append(path)


func _profile(stage: int) -> Dictionary:
	return PlayerGrowth.find_profile(GameData.records_of_type("growth_profile"), stage)


func _set_stage(stage: int) -> void:
	var old := _p.current_growth_stage()
	_p.set_profile(_profile(stage))
	GameSession.character["growth_stage"] = stage
	Events.growth_changed.emit(Sim.tick, _p.entity.entity_id, old, stage)   # the HUD's stage line


func _ground(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 900.0, at.z), Vector3(at.x, -100.0, at.z))
	q.collision_mask = HitQueryAdapter.LAYER_WORLD
	var hit := _p.get_world_3d().direct_space_state.intersect_ray(q)
	return float((hit.position as Vector3).y) if not hit.is_empty() else at.y


## Holds the world's streaming on `at` until its ring is loaded, the giant parked there.
func _load_at(at: Vector3) -> void:
	if _w == null:
		return
	var guard := 0
	while not _w.streamer.ring_ready(at) and guard < 1200:
		_w.streamer.load_ring_slice(at)
		await get_tree().process_frame
		guard += 1


func _put(at: Vector3, facing: Vector3) -> void:
	await _load_at(at)
	var yaw := TargetingRules.yaw_of(facing) if facing.length_squared() > 0.0 else 0.0
	GameSession.place_player(_p, Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, _ground(at) + 0.2, at.z)))
	await _frames(10)


func _calm() -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		if "ai_enabled" in n:
			n.set("ai_enabled", false)


func _face(dir: Vector3) -> void:
	_p.camera_rig.yaw = TargetingRules.yaw_of(Vector3(dir.x, 0.0, dir.z))


# --------------------------------------------------------------------------- the Standing Stones

func _stones() -> void:
	await _load_at(STONES)
	await _frames(30)
	_set_stage(9)
	GameSession.place_player(_p, GameSession.respawn_transform("world.shrine.stones"))
	await _frames(30)
	var dir := Vector3(0, 0, 1)   # the shrine's front: out through the ring, bearing 90 (+z)
	_face(dir)
	var start := _p.global_position
	var track: Array = []
	for k in 7:
		var d := Vector2(_p.global_position.x - STONES.x, _p.global_position.z - STONES.z).length()
		track.append(snappedf(d, 0.1))
		await _shot("stones_%02d" % k, 2)
		_p.router.set_injected_move(Vector2(0, 1))
		for i in 60:   # a second of the simulation (physics ticks: the stills' frame rate is low)
			_face(dir)
			await get_tree().physics_frame
	_p.router.set_injected_move(Vector2.ZERO)
	_info["stones"] = {"stage": 9, "start": str(start), "end": str(_p.global_position), "from_middle_m": track}


# --------------------------------------------------------------------------- the Hoar Crags' trolls

func _trolls() -> void:
	_set_stage(8)
	await _put(CRAGS_FOOT, CRAG_TROLL - CRAGS_FOOT)
	_face(CRAG_TROLL - CRAGS_FOOT)
	for i in 120:
		_calm()
		await get_tree().process_frame
	await _shot("trolls_00")
	var idx := WorldIndex.for_level("level.world")
	var route := BotRoute.new(idx, _w)
	route.stage = 8
	route.layers = PlayerGrowth.nav_query_mask_for_stage(8)
	route.plan(_p.global_position, CRAG_TROLL)
	var reach := float(_p.profile.get("melee_reach_m", 10.0)) * 0.6
	var n := 1
	var reached := false
	for t in 60 * 40:
		_calm()
		var hd := Vector2(CRAG_TROLL.x - _p.global_position.x, CRAG_TROLL.z - _p.global_position.z).length()
		if hd <= reach and absf(CRAG_TROLL.y - _p.global_position.y) < 8.0:
			reached = true
			break
		var to := route.steer(_p.global_position, t, _w) - _p.global_position
		to.y = 0.0
		if to.length() > 0.1:
			_face(to)
		_p.router.set_injected_move(Vector2(0, 1))
		await get_tree().physics_frame
		if t % 300 == 299 and n < 9:
			await _shot("trolls_%02d" % n, 1)
			n += 1
	_p.router.set_injected_move(Vector2.ZERO)
	_face(CRAG_TROLL - _p.global_position)
	await _shot("trolls_%02d" % n)
	_info["trolls"] = {"stage": 8, "reached": reached, "end": str(_p.global_position), "troll": str(CRAG_TROLL)}


# --------------------------------------------------------------------------- the HUD after loot

func _hud_loot() -> void:
	await _frames(30)
	for pair: Array in [["item.iron_ingot", 3], ["item.titan_iron", 2], ["item.wood_scrap", 12], ["item.hide", 4],
			["item.ogre_tusk", 1], ["item.kings_annals", 1]]:
		Loot.give("h5_stills.loot", [{"item": str(pair[0]), "count": int(pair[1])}], "player")
		await _frames(1)
	await _shot("hud_loot", 1)   # soon: the "+N item" lines live a few seconds, a few frames at the stills' rate
	_info["inventory"] = WorldState.inventory.duplicate()


# --------------------------------------------------------------------------- the talents

func _talents() -> void:
	var prog: PlayerProgression = _p.progression
	var guard := 0
	while prog.level < 12 and guard < 40:
		prog.add_xp(maxi(1, prog.xp_needed() - prog.xp_into_level()), "h5_stills")
		guard += 1
	for id: String in [str(Talents.at_tier("destroyer", 1)[0]), str(Talents.at_tier("destroyer", 1)[1]),
			str(Talents.at_tier("destroyer", 2)[0]), str(Talents.at_tier("guardian", 1)[0])]:
		prog.learn_talent(id)
	await _frames(10)
	var shrine := _nearest_shrine()
	_stack.close_all()
	await _frames(2)
	if shrine != null:
		_stack.open("shrine", {"shrine": shrine, "player": _p, "tab": "Talents"})
		await _frames(40)
		await _shot("talents_shrine")
		_stack.close_all()
		await _frames(4)
	var ps := _stack.open("player", {"player": _p}) as PlayerScreen
	await _frames(20)
	ps.show_tab_named("Talents")
	await _frames(20)
	await _shot("talents_player")
	_stack.close_all()
	_info["talents"] = {"level": prog.level, "points": prog.talent_points, "learned": prog.talents}


func _nearest_shrine() -> Node:
	var best: Node3D = null
	var d := INF
	for n in get_tree().get_nodes_in_group(Shrine.GROUP):
		var s := n as Node3D
		if s != null and s.global_position.distance_to(_p.global_position) < d:
			d = s.global_position.distance_to(_p.global_position)
			best = s
	return best


# --------------------------------------------------------------------------- the quest marks

func _marks() -> void:
	var turn_in := OS.get_cmdline_user_args().has("--h5-turn-in")
	var place := "brannock" if turn_in else "millford"
	var npc := Vector3(56.0, 10.0, 496.0) if turn_in else Vector3(-386.0, 8.1, 655.0)
	if turn_in:
		Quests.start_quest("quest.oath_march")
	var widget: Node = null
	for n in get_tree().root.find_children("*", "HudQuestGiverMarks", true, false):
		widget = n
	for s: Array in [[1, 16.0, 0.0], [10, 70.0, 0.32]]:
		var stage := int(s[0])
		_set_stage(stage)
		# from the north-east, the camera turned a little left so the giant's own body does not hide the speaker
		var from := npc + Vector3(float(s[1]) * 0.45, 0.0, -float(s[1]) * 0.9)
		await _put(from, npc - from)
		var dir := (npc - from).rotated(Vector3.UP, float(s[2]))
		for i in 90:
			_calm()
			_face(dir)
			await get_tree().process_frame
		await _shot("marks_%s_s%d" % [place, stage])
		var key := "marks_%s_s%d" % [place, stage]
		_info[key] = widget.call("shown") if widget != null else []
		var why := []
		for t: Node in get_tree().get_nodes_in_group(NpcTalker.TALKER_GROUP):
			var talker := t as NpcTalker
			if talker.global_position.distance_to(npc) < 120.0:
				var e := QuestMarks.explain(talker.dialogue_record(), Quests.condition_context(), QuestMarks.quest_view())
				if str(e.mark) != "":
					why.append([talker.resolved_npc_id(), e])
		_info[key + "_why"] = why
