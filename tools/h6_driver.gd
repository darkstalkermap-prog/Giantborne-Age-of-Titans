extends Node
## H6: the driver of tools/h6_stills.gd (see there for the command line and the shots). It stages one scene through
## the game's own rules and saves <shot>_<tag>.png at 1280 x 720. Staged, never played.

const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES := 20
const PREFIX := "H6_STILLS "
## The Hoar Crags' scree: its foot, its head and the trolls' shelf (world.json hoar_crags_scree / _shelf).
const SCREE_FOOT := Vector3(-290.0, 0.0, -1304.0)
const SCREE_HEAD := Vector3(-353.0, 0.0, -1394.0)
const SHELF := Vector3(-362.0, 222.0, -1406.0)
## The Ancestral Circle's middle (drowned_steps.json world.drowned.ancestral_circle).
const CIRCLE := Vector3(40.0, 0.0, -90.0)
## Open ground on the causeway's island side for the quake shots (flat, away from towns).
const QUAKE_AT := Vector3(-120.0, 0.0, 120.0)
const OGRE_SCENE := "res://scenes/enemies/ogre.tscn"
const SOLDIER_SCENE := "res://scenes/enemies/soldier.tscn"
## Reeve Tamsin at Millford (the H5 stills' giver).
const MILLFORD_REEVE := Vector3(-386.0, 8.1, 655.0)

var out_dir := ""
var tag := "after"
var shot := "scree"
var _written := PackedStringArray()
var _info := {}
var _p: GiantPlayer
var _stack: ScreenStack
var _w: WorldRoot
var _crushed: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--h6-out="):
			out_dir = arg.substr(9)
		elif arg.begins_with("--h6-tag="):
			tag = arg.substr(9)
		elif arg.begins_with("--h6-shot="):
			shot = arg.substr(10)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://h6_stills")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	_p = get_tree().get_first_node_in_group("player") as GiantPlayer
	_stack = get_tree().get_first_node_in_group(ScreenStack.GROUP) as ScreenStack
	var roots := get_tree().root.find_children("*", "WorldRoot", true, false)
	_w = roots[0] as WorldRoot if not roots.is_empty() else null
	await _frames(120)   # the world's first ring and the loading screen
	_p.entity.apply_status("status.debug_invulnerable", NAN, -1.0, "h6_stills")
	_p.router.use_injection = true
	match shot:
		"scree":
			await _scree()
		"circle":
			await _circle()
		"quake":
			await _quake()
		"towns":
			await _towns()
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
	Events.growth_changed.emit(Sim.tick, _p.entity.entity_id, old, stage)


func _ground(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 900.0, at.z), Vector3(at.x, -100.0, at.z))
	q.collision_mask = HitQueryAdapter.LAYER_WORLD
	var hit := _p.get_world_3d().direct_space_state.intersect_ray(q)
	return float((hit.position as Vector3).y) if not hit.is_empty() else at.y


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
	await _frames(5)   # the loaded chunks' bodies into the physics space before the ground is looked for
	var yaw := TargetingRules.yaw_of(facing) if facing.length_squared() > 0.0 else 0.0
	GameSession.place_player(_p, Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, _ground(at) + 0.2, at.z)))
	await _frames(10)


func _calm() -> void:
	for n in get_tree().get_nodes_in_group("enemies"):
		if "ai_enabled" in n:
			n.set("ai_enabled", false)


func _face(dir: Vector3) -> void:
	_p.camera_rig.yaw = TargetingRules.yaw_of(Vector3(dir.x, 0.0, dir.z))


func _hud(on: bool) -> void:
	for n in get_tree().root.find_children("*", "", true, false):
		if n is Hud:
			(n as Hud).visible = on
			if n.get_parent() is CanvasLayer:
				(n.get_parent() as CanvasLayer).visible = on


## A free camera of its own at `from` looking at `to`, the HUD hidden; the giant's camera again after.
func _view(item: String, from: Vector3, to: Vector3, settle := 30) -> void:
	_hud(false)
	var cam := Camera3D.new()
	cam.far = 4000.0
	cam.fov = 60.0
	_p.get_parent().add_child(cam)
	cam.global_transform = Transform3D(Basis.looking_at(to - from, Vector3.UP), from)
	cam.make_current()
	await _shot(item, settle)
	cam.clear_current()
	cam.queue_free()
	_p.camera_rig.camera.make_current()
	_hud(true)


func _on_ground(x: float, z: float, up: float) -> Vector3:
	return Vector3(x, _ground(Vector3(x, 0, z)) + up, z)


# --------------------------------------------------------------------------- the scree

func _scree() -> void:
	var along := (SCREE_HEAD - SCREE_FOOT)
	along.y = 0.0
	along = along.normalized()
	var across := Vector3(-along.z, 0.0, along.x)   # to the scree's right going up
	var mid := (SCREE_FOOT + SCREE_HEAD) * 0.5
	# 1. from its foot, a stage-8 giant looking up it
	_set_stage(8)
	var foot := SCREE_FOOT - along * 34.0
	await _put(foot, along)
	for i in 90:
		_calm()
		_face(along)
		await get_tree().process_frame
	await _shot("scree_foot")
	# 2. from the barrows far off (a stage-6 giant's eye, 230 m out across its foot)
	_set_stage(6)
	var far := mid - along * 150.0 - across * 170.0
	await _put(far, mid - far)
	for i in 60:
		_calm()
		_face(mid - far)
		await get_tree().process_frame
	await _shot("scree_far")
	# 3. across from the east side, a free camera 110 m off and 40 m up
	var east := mid + across * 120.0
	await _put(east, mid - east)
	await _view("scree_side", _on_ground(east.x, east.z, 40.0), _on_ground(mid.x, mid.z, 0.0))
	# 4. the flank close by, low (a free camera 45 m off its middle, 8 m over the ground)
	var flank := mid + across * 55.0 - along * 15.0
	await _view("scree_flank", _on_ground(flank.x, flank.z, 12.0), _on_ground(mid.x, mid.z, -2.0))
	# 5. down it from the shelf, a stage-10 giant
	_set_stage(10)
	await _put(SHELF, SCREE_FOOT - SHELF)
	for i in 90:
		_calm()
		_face(SCREE_FOOT - SHELF)
		await get_tree().process_frame
	await _shot("scree_down")
	# 6. high over the shelf's far side, the whole slope and its spill (free camera)
	var over := SHELF + Vector3(0, 0, 0) - along * 40.0 + across * 60.0
	await _view("scree_over", Vector3(over.x, SHELF.y + 70.0, over.z), _on_ground(mid.x, mid.z, 0.0))
	_info["scree"] = {"foot": str(foot), "far": str(far), "east": str(east)}


# --------------------------------------------------------------------------- the Ancestral Circle

func _circle() -> void:
	_set_stage(10)
	var south := CIRCLE + Vector3(0, 0, 70)   # bearing 90 (+z): the causeway's side
	await _put(south, CIRCLE - south)
	for i in 90:
		_calm()
		_face(CIRCLE - south)
		await get_tree().process_frame
	await _shot("circle_outside")
	await _view("circle_high", CIRCLE + Vector3(70, _ground(CIRCLE) + 55.0, 70), _on_ground(CIRCLE.x, CIRCLE.z, 0.0))
	# in from the south to the middle, then out to the west (bearing 162; the cairn stands 2 m off the middle)
	var out_dir_v := Vector3(cos(deg_to_rad(162.0)), 0, sin(deg_to_rad(162.0)))
	var route := [CIRCLE + Vector3(0, 0, 6), CIRCLE + out_dir_v * 70.0]
	var track: Array = []
	var n := 0
	for to: Vector3 in route:
		var last := _p.global_position
		for t in 60 * 25:
			_calm()
			var d := to - _p.global_position
			d.y = 0.0
			if d.length() < 3.0:
				break
			_face(d)
			_p.router.set_injected_move(Vector2(0, 1))
			await get_tree().physics_frame
			if t % 120 == 119:
				var moved := _p.global_position.distance_to(last)
				last = _p.global_position
				track.append(snappedf(Vector2(_p.global_position.x - CIRCLE.x, _p.global_position.z - CIRCLE.z).length(), 0.1))
				if n < 8 and t % 240 == 239:
					await _shot("circle_walk_%02d" % n, 1)
					n += 1
				if moved < 0.5:
					break
		_p.router.set_injected_move(Vector2.ZERO)
	await _shot("circle_walk_%02d" % n)
	_info["circle"] = {"stage": 10, "from_middle_m": track, "end": str(_p.global_position)}


# --------------------------------------------------------------------------- Earthquake, Shattering Tread

## A stage-10 giant (level 15) on the open causeway ground with "Crush underfoot" on: an ogre under his right foot,
## two soldiers ahead on the crack's line. Earthquake, then (the giant moved on) Shattering Tread: before, the
## moment the foot comes down, and after (the ogre crushed, the soldiers on the crack hit, never crushed).
func _quake() -> void:
	CrushRules.footfall_mode = 1
	Settings.set_value(CrushRules.SETTING, true, false)
	Events.giant_crushed.connect(func(_t: int, _by: String, id: String, _at: Vector3, kind: String) -> void:
		_crushed.append([id, kind]))
	var prog: PlayerProgression = _p.progression
	var guard := 0
	while prog.level < 15 and guard < 40:
		prog.add_xp(maxi(1, prog.xp_needed() - prog.xp_into_level()), "h6_stills")
		guard += 1
	_set_stage(10)
	var spots := {"ability.earthquake": QUAKE_AT, "ability.shattering_tread": QUAKE_AT + Vector3(140.0, 0.0, 0.0)}
	for id_a: String in spots:
		for learn: String in ["ability.titan_stomp", "ability.earthquake", "ability.shattering_tread"]:
			prog.learn_ability(learn, "h6_stills")
			if learn == id_a:
				break
		_p.ensure_action(id_a)
		_p.controller.loadout["slot_1"] = id_a
		var at: Vector3 = spots[id_a]
		var facing := Vector3(0, 0, -1)
		await _put(at, facing)
		for i in 30:
			_calm()
			_face(facing)
			await get_tree().process_frame
		var k := PlayerGrowth.body_scale_for(_p.profile)
		var c := CrushRules._centroid(CrushRules.sole(1, k))
		var sole := _p.global_transform * Vector3(c.x, 0.0, c.y)
		var tag := id_a.get_slice(".", 1)
		var ogre := _spawn(OGRE_SCENE, Vector3(sole.x, _ground(sole) + 0.05, sole.z), "h6.quake_ogre_" + tag) as PhysicsBody3D
		_p.add_collision_exception_with(ogre)
		ogre.add_collision_exception_with(_p)
		var ahead := _p.global_position - _p.global_transform.basis.z * 22.0
		for j in 2:
			var sp := ahead + _p.global_transform.basis.x * (4.0 * j - 2.0)
			_spawn(SOLDIER_SCENE, Vector3(sp.x, _ground(sp) + 0.05, sp.z), "h6.quake_soldier_%s_%d" % [tag, j])
		for i in 20:
			_calm()
			_face(facing)
			await get_tree().process_frame
		var cam_from := _p.global_position + _p.global_transform.basis.x * 70.0 + Vector3(0, 30, 0) + _p.global_transform.basis.z * 20.0
		var cam_to := _p.global_position - _p.global_transform.basis.z * 8.0 + Vector3(0, 4, 0)
		await _view("quake_%s_0_before" % tag, cam_from, cam_to)
		_crushed.clear()
		_p.router.inject_edge(&"slot_1")
		var shot_at_crush := false
		for i in 240:
			_calm()
			_face(facing)
			await get_tree().physics_frame
			if not shot_at_crush and not _crushed.is_empty():
				shot_at_crush = true
				await _view("quake_%s_1_foot_down" % tag, cam_from, cam_to, 2)
		await _view("quake_%s_2_after" % tag, cam_from, cam_to)
		await _shot("quake_%s_3_hud" % tag, 5)
		var soldier_hits := []
		for j in 2:
			var e := Sim.get_entity("h6.quake_soldier_%s_%d" % [tag, j])
			soldier_hits.append(e.is_alive() if e != null else "gone")
		_info["quake_" + tag] = {"crushed": _crushed.duplicate(), "ogre_alive": is_instance_valid(ogre)
			and (ogre.get("entity") as CombatEntity).is_alive(), "soldiers_alive": soldier_hits,
			"stomp_crushes": _p.motor.stomp_crushes}


func _spawn(path: String, pos: Vector3, id: String) -> Node3D:
	var n := (load(path) as PackedScene).instantiate() as Node3D
	if "entity_id" in n:
		n.set("entity_id", id)
	if "ai_enabled" in n:
		n.set("ai_enabled", false)
	_p.get_parent().add_child(n)
	n.global_position = pos
	return n


# --------------------------------------------------------------------------- townsfolk

## Millford with "Crush underfoot" on: a stage-6 giant walks into one of its villagers (a townsperson, not a protected
## talker); she is crushed and the town is warned - the HUD's warning line, as any blow on a townsperson. Shots as he
## meets her, as she is crushed, and the HUD after.
func _towns() -> void:
	CrushRules.footfall_mode = 1
	Settings.set_value(CrushRules.SETTING, true, false)
	Events.giant_crushed.connect(func(_t: int, _by: String, id: String, _at: Vector3, kind: String) -> void:
		_crushed.append([id, kind]))
	var lines: Array = []
	Events.hud_message.connect(func(text: String, kind: String) -> void: lines.append([text, kind]))
	_set_stage(6)
	await _put(MILLFORD_REEVE + Vector3(0, 0, 40), Vector3(0, 0, -1))
	await _frames(60)
	var victim: Node3D = null
	var best := INF
	for n in get_tree().get_nodes_in_group("civilians"):
		var a := n as Node3D
		var e: Variant = a.get("entity")
		if not (e is CombatEntity) or CrushRules.refusal(_p.entity, e) != "" or not CrushRules.townsfolk(e):
			continue
		var d := a.global_position.distance_to(MILLFORD_REEVE)
		if d < best:
			best = d
			victim = a
	if victim == null:
		_info["towns"] = "no townsperson found"
		return
	var ve := victim.get("entity") as CombatEntity
	victim.set("ai_enabled", false)
	var r := float(_p.profile.get("capsule_radius_m", 0.85))
	var to := Vector3(1, 0, 0.3).normalized()
	var start := victim.global_position - to * (r + 9.0)
	await _put(start, to)
	victim.global_position = Vector3(victim.global_position.x, _ground(victim.global_position) + 0.05, victim.global_position.z)
	for i in 30:
		_calm()
		_face(to)
		await get_tree().process_frame
	await _shot("towns_0_before")
	_crushed.clear()
	_p.router.set_injected_move(Vector2(0, 1))
	var crushed_shot := false
	for i in 300:
		_face(to)
		await get_tree().physics_frame
		if not crushed_shot and not _crushed.is_empty():
			crushed_shot = true
			_p.router.set_injected_move(Vector2.ZERO)
			await _shot("towns_1_crushed", 2)
			break
	_p.router.set_injected_move(Vector2.ZERO)
	await _shot("towns_2_warning", 10)
	_info["towns"] = {"victim": ve.entity_id, "faction": ve.faction, "crushed": _crushed.duplicate(),
		"alive": ve.is_alive(), "warned": FactionState.is_warned(ve.faction), "hud_lines": lines}


# --------------------------------------------------------------------------- the marks

## Millford's two givers from a stage-1 giant (the HUD's marks, the compass's glyphs), the map round Millford, and
## the Shepherd's Watch beacon wearing a "?" while its quest waits on it.
func _marks() -> void:
	_set_stage(1)
	var npc := MILLFORD_REEVE
	var from := npc + Vector3(16.0 * 0.45, 0.0, -16.0 * 0.9)
	await _put(from, npc - from)
	var dir := (npc - from).rotated(Vector3.UP, 0.25)
	for i in 120:
		_calm()
		_face(dir)
		await get_tree().process_frame
	await _shot("marks_millford_hud")
	# turned away: the compass still points to them
	for i in 60:
		_calm()
		_face((npc - from).rotated(Vector3.UP, 1.1))
		await get_tree().process_frame
	await _shot("marks_millford_compass")
	_info["compass"] = []
	for n in get_tree().root.find_children("*", "HudCompass", true, false):
		for m: Dictionary in (n as HudCompass).markers_now():
			if str(m.kind) == "quest":
				_info["compass"].append([m.id, m.mark, snappedf(float(m.x), 0.1)])
	# the map
	var map := PlayerScreen.open_page(_stack, "map", {"level": GameSession.WORLD_LEVEL_ID}) as MapScreen
	await _frames(20)
	if map != null:
		map.set_zoom(2)
		map.select("poi.millford")
		await _frames(20)
		await _shot("marks_map")
		_info["map"] = map.quest_points()
		_stack.close_all()
		await _frames(10)
	# the Shepherd's Watch: its squatters gone, its quest running
	WorldState.set_flag("encounter.crownmarch_watch_squatters.cleared", true)
	Quests.start_quest("quest.watch_beacon")
	_set_stage(4)
	var beacon := WorldIndex.for_level("level.world").position_of("world.crownmarch.watch_beacon_fire")
	_info["beacon_at"] = str(beacon)
	var bfrom := beacon + Vector3(-30.0, 0.0, -34.0)
	await _put(bfrom, beacon - bfrom)
	for i in 120:
		_calm()
		_face(beacon - bfrom)
		await get_tree().process_frame
	_info["beacon_from"] = [str(bfrom), _ground(bfrom), str(_p.global_position)]
	await _shot("marks_beacon")
	for n in get_tree().root.find_children("*", "HudQuestGiverMarks", true, false):
		_info["beacon_marks"] = (n as HudQuestGiverMarks).shown()
