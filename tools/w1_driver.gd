extends Node
## W1: the driver of tools/w1_stills.gd (see there for the command line and the shots). It stages one scene through
## the game's own rules and saves <shot>_<tag>.png at 1280 x 720. Staged, never played.

const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES := 20
const PREFIX := "W1_STILLS "
## The Drowned Steps' water: a shallow shelf and a deep channel (the chunks' water rects over the ground).
const SHALLOWS := Vector3(48.0, 0.0, 352.0)
const DEEP := Vector3(40.0, 0.0, 8.0)
## The Greywood: the densest stand of trunk solids in the world's chunks.
const GREYWOOD := Vector3(-340.0, 0.0, 220.0)
const GREYWOOD_B := Vector3(-660.0, 0.0, -140.0)
## Reeve Tamsin at Millford (the H5 stills' giver): townsfolk round her.
const MILLFORD_REEVE := Vector3(-386.0, 8.1, 655.0)

var out_dir := ""
var tag := "after"
var shot := "prints"
var _written := PackedStringArray()
var _info := {}
var _p: GiantPlayer
var _w: WorldRoot


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--w1-out="):
			out_dir = arg.substr(9)
		elif arg.begins_with("--w1-tag="):
			tag = arg.substr(9)
		elif arg.begins_with("--w1-shot="):
			shot = arg.substr(10)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://w1_stills")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	_p = get_tree().get_first_node_in_group("player") as GiantPlayer
	var roots := get_tree().root.find_children("*", "WorldRoot", true, false)
	_w = roots[0] as WorldRoot if not roots.is_empty() else null
	_note("start")
	await _frames(120)   # the world's first ring and the loading screen
	_note("ready")
	_p.entity.apply_status("status.debug_invulnerable", NAN, -1.0, "w1_stills")
	_p.router.use_injection = true
	match shot:
		"prints":
			await _prints()
		"wade":
			await _wade()
		"grab":
			await _grab()
		"trees":
			await _trees()
	_done()


func _done() -> void:
	_info["shots"] = Array(_written)
	print(PREFIX + JSON.stringify(_info))
	get_tree().quit(0)


## `n` frames with the 3D drawing off (the software renderer draws a frame in about half a second).
func _frames(n: int) -> void:
	get_viewport().disable_3d = true
	for i in n:
		await get_tree().process_frame
	get_viewport().disable_3d = false


func _shot(item: String, settle := SETTLE_FRAMES) -> void:
	await _frames(settle)
	await get_tree().process_frame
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
	get_viewport().disable_3d = true
	while not _w.streamer.ring_ready(at) and guard < 1200:
		_w.streamer.load_ring_slice(at)
		await get_tree().process_frame
		guard += 1
	get_viewport().disable_3d = false


func _put(at: Vector3, facing: Vector3) -> void:
	await _load_at(at)
	await _frames(5)
	var yaw := TargetingRules.yaw_of(facing) if facing.length_squared() > 0.0 else 0.0
	GameSession.place_player(_p, Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, _ground(at) + 0.2, at.z)))
	_face(facing)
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


## A free camera at `from` looking at `to`, the HUD hidden; the giant's camera again after.
func _view(item: String, from: Vector3, to: Vector3, settle := 30, fov := 60.0) -> void:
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


## Walks him `ticks` simulation ticks along `dir` with the 3D drawing off (the software renderer is slow; the rig and
## the trail still run: they are in _process).
func _walk(dir: Vector3, ticks: int, sprint := false) -> void:
	_p.router.set_injected_hold(&"sprint", sprint)
	_p.router.set_injected_move(Vector2(0, 1))
	get_viewport().disable_3d = true
	for i in ticks:
		_face(dir)
		_calm()
		await get_tree().physics_frame
	get_viewport().disable_3d = false
	_p.router.set_injected_move(Vector2.ZERO)
	_p.router.set_injected_hold(&"sprint", false)


## Lets `ticks` simulation ticks pass with the 3D drawing off.
func _idle(ticks: int) -> void:
	get_viewport().disable_3d = true
	for i in ticks:
		_calm()
		await get_tree().physics_frame
	get_viewport().disable_3d = false


func _note(what: String) -> void:
	print("%s{\"at\": \"%s\", \"pos\": \"%s\", \"surface\": \"%s\", \"fps\": %d, \"s\": %d}" % [PREFIX, what,
		_p.global_position, _w.surface_at(_p.global_position) if _w != null else "", Engine.get_frames_per_second(),
		Time.get_ticks_msec() / 1000])


func _draw_calls() -> int:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)


## The trail's draw calls: the frame with it drawn less the frame without.
func _trail_cost() -> Dictionary:
	var with_trail := await _draw_calls()
	_p.trail.visible = false
	var without := await _draw_calls()
	_p.trail.visible = true
	return {"with": with_trail, "without": without, "trail": with_trail - without}


# --------------------------------------------------------------------------- the prints

func _prints() -> void:
	var home := _p.global_position
	var runs := [[3, home + Vector3(125, 0, -30), 300], [7, home + Vector3(120, 0, 15), 300]]
	var made := {}
	for r: Array in runs:
		var stage := int(r[0])
		var found: Array = await _find_soft(r[1], float(_profile(stage).height_m) * 4.0)
		_note("found %s" % [found])
		if found.is_empty():
			made["s%d" % stage] = "no soft ground near %s" % [r[1]]
			continue
		var at: Vector3 = found[0]
		var dir: Vector3 = found[1]
		_set_stage(stage)
		await _put(at, dir)
		var h := float(_p.profile.height_m)
		var start := _p.global_position
		await _walk(dir, int(r[2]))
		await _frames(10)
		_note("prints_s%d" % stage)
		var here := _p.global_position
		var side := dir.cross(Vector3.UP)
		await _shot("prints_s%d_0_play" % stage)
		# turned round: the trail behind him
		_p.camera_rig.yaw += PI
		await _shot("prints_s%d_1_back" % stage, 40)
		_face(dir)
		var mid := start.lerp(here, 0.55)
		mid.y = _ground(mid)
		await _view("prints_s%d_2_over" % stage, mid + side * h * 1.1 - dir * h * 0.4 + Vector3.UP * h * 1.2, mid, 30)
		var last := here - dir * h * 0.7
		last.y = _ground(last)
		await _view("prints_s%d_3_close" % stage, last - dir * h * 0.9 + side * h * 0.35 + Vector3.UP * h * 0.45, last, 20, 50.0)
		made["s%d" % stage] = {"prints": _p.trail.prints_made, "skipped": _p.trail.prints_skipped,
			"footfalls": _p.rig.footfalls, "surface": str(Audio.surface_at(here)), "cost": await _trail_cost()}
	_info["prints"] = made


## Level soft open ground near `around` with `run` m of it along some direction: [spot, direction], else [].
func _find_soft(around: Vector3, run: float) -> Array:
	await _load_at(around)
	await _frames(5)
	for ring in range(0, 121, 8):
		for k in 16:
			var p := around + Vector3(sin(k * TAU / 16.0), 0, cos(k * TAU / 16.0)) * float(ring)
			for d in 8:
				var dir := Vector3(sin(d * PI / 4.0), 0, cos(d * PI / 4.0))
				var ok := true
				var y0 := _w.height_at(p)
				for st in range(0, 9):
					var q := p + dir * run * st / 8.0
					if _w.surface_at(q) != "soft" or not is_nan(_w.water_at(q)) or absf(_w.height_at(q) - y0) > run * 0.08 \
							or absf(_ground(q) - _w.height_at(q)) > 0.3:
						ok = false
						break
				if ok:
					return [p, dir]
	return []


# --------------------------------------------------------------------------- wading

## A spot near `around` where the water stands `depth` m (within a quarter) and stays within half that for `run` m
## along some direction: [spot, direction], else [].
func _find_water(around: Vector3, depth: float, run: float) -> Array:
	await _put(around, Vector3.FORWARD)
	await _frames(30)
	var best: Array = []
	var best_err := INF
	for dx in range(-80, 81, 6):
		for dz in range(-80, 81, 6):
			var p := around + Vector3(dx, 0, dz)
			var d := _depth(p)
			var err := absf(d - depth)
			if err > depth * 0.25 or err >= best_err:
				continue
			for k in 8:
				var dir := Vector3(sin(k * PI / 4.0), 0, cos(k * PI / 4.0))
				var ok := true
				for s in range(1, 5):
					var q := p + dir * run * s / 4.0
					if absf(_depth(q) - depth) > depth * 0.5:
						ok = false
						break
				if ok:
					best = [p, dir]
					best_err = err
					break
	return best


func _depth(p: Vector3) -> float:
	var w := _w.water_at(p) if _w != null else NAN
	var g := _w.height_at(p) if _w != null else NAN
	return w - g if not is_nan(w) and not is_nan(g) else 0.0


func _wade() -> void:
	var runs := [[4, SHALLOWS, 0.5, "ankle"], [5, DEEP, 3.5, "knee"], [7, DEEP, 9.5, "thigh"]]
	var made := {}
	for r: Array in runs:
		var stage := int(r[0])
		_set_stage(stage)
		var h := float(_profile(stage).height_m)
		var found: Array = await _find_water(r[1], float(r[2]), h * 2.5)
		_note("water %s" % [found])
		if found.is_empty():
			made[r[3]] = "no water %.1f m deep near %s" % [r[2], r[1]]
			continue
		var at: Vector3 = found[0]
		var dir: Vector3 = found[1]
		await _put(at, dir)
		await _idle(150)   # standing: slow rings
		var side := dir.cross(Vector3.UP)
		await _view("wade_%s_s%d_0_still" % [r[3], stage], _p.global_position + dir * h * 1.4 + side * h * 0.9 + Vector3.UP * h * 1.1,
			_p.global_position + Vector3.UP * h * 0.15, 2)
		var still_rings := _p.trail.rings_made
		await _walk(dir, 110)
		_p.router.set_injected_move(Vector2(0, 1))
		await _shot("wade_%s_s%d_1_walk" % [r[3], stage], 2)
		await _view("wade_%s_s%d_2_side" % [r[3], stage], _p.global_position + dir * h * 0.8 + side * h * 1.6 + Vector3.UP * h * 0.95,
			_p.global_position + Vector3.UP * h * 0.15, 1)
		await _walk(dir, 30, true)
		_p.router.set_injected_hold(&"sprint", true)
		_p.router.set_injected_move(Vector2(0, 1))
		await _view("wade_%s_s%d_3_sprint" % [r[3], stage], _p.global_position + dir * h * 1.2 + side * h * 1.2 + Vector3.UP * h * 0.6,
			_p.global_position + Vector3.UP * h * 0.15, 8)
		_p.router.set_injected_move(Vector2.ZERO)
		_p.router.set_injected_hold(&"sprint", false)
		made[r[3]] = {"stage": stage, "depth": _p.trail.leg_depth.duplicate(), "still_rings": still_rings,
			"rings": _p.trail.rings_made, "splashes": _p.trail.splashes, "prints": _p.trail.prints_made,
			"cost": await _trail_cost()}
		await _idle(120)
	_info["wade"] = made


# --------------------------------------------------------------------------- picking up

func _grab() -> void:
	_set_stage(2)
	await _put(MILLFORD_REEVE + Vector3(0, 0, 30), Vector3(0, 0, -1))
	await _frames(60)
	var victim: Civilian = null
	var best := INF
	for n in get_tree().get_nodes_in_group("civilians"):
		var c := n as Civilian
		if c == null or not c.can_be_grabbed() or not PlayerGrab.is_person(c.entity):
			continue
		var d := c.global_position.distance_to(MILLFORD_REEVE)
		if d < best:
			best = d
			victim = c
	if victim == null:
		_info["grab"] = "no villager to pick up"
		return
	victim.ai_enabled = false
	var to := Vector3(1, 0, 0.35).normalized()
	var spot := victim.global_position - to * 2.2
	await _put(spot, to)
	victim.global_position = Vector3(victim.global_position.x, _ground(victim.global_position) + 0.05, victim.global_position.z)
	for i in 40:
		_face(to)
		await get_tree().process_frame
	await _shot("grab_0_prompt")
	var prompt := _p.interact.current_prompt() if _p.interact != null else ""
	_p.router.inject_edge(&"interact")
	for i in 90:
		await get_tree().process_frame
		if _p.grab.is_holding():
			break
	await _shot("grab_1_held", 15)
	var h := float(_p.profile.height_m)
	var side := to.cross(Vector3.UP)
	var hand := _p.to_global(_p.grab.socket_local())
	var eye := hand + to * h * 0.55 - side * h * 0.35 + Vector3.UP * h * 0.12
	eye.y = maxf(eye.y, _ground(eye) + 1.0)
	await _view("grab_2_hand", eye, hand, 4, 45.0)
	var eye2 := hand + to * h * 0.45 + side * h * 0.4 + Vector3.UP * h * 0.05
	eye2.y = maxf(eye2.y, _ground(eye2) + 1.0)
	for k in 2:   # a few frames apart: the struggle
		await _view("grab_2_hand_b%d" % k, eye2, hand, 2 + k, 40.0)
	var throw_to := Vector3(0.2, 0, 1).normalized()
	_face(throw_to)
	await _frames(12)   # (the hand lets go by itself after PlayerGrab.HOLD_TIMEOUT_S)
	await _shot("grab_3_aim", 2)
	var tside := throw_to.cross(Vector3.UP)
	var from := _p.global_position - throw_to * h * 0.6 + tside * h * 2.2 + Vector3.UP * h * 1.3
	from.y = maxf(from.y, _ground(from) + h * 0.8)
	var look := _p.global_position + throw_to * h * 1.6 + Vector3.UP * h * 0.4
	var victim_id := victim.entity_id
	_p.router.inject_light_attack()
	var shots := 0
	for i in 40:
		await get_tree().process_frame
		if i in [3, 6]:
			await _shot("grab_4_throw_%d" % shots, 0)
			shots += 1
		elif i in [9, 13]:
			await _view("grab_4_throw_%d" % shots, from, look, 0, 60.0)
			shots += 1
	_info["grab"] = {"victim": victim_id, "prompt": prompt, "held_then": _p.grab.is_holding()}


# --------------------------------------------------------------------------- trees

func _trees() -> void:
	var made := {}
	for r: Array in [[5, GREYWOOD, Vector3(0, 0, -1), 600], [7, GREYWOOD_B, Vector3(1, 0, 0.2).normalized(), 600]]:
		var stage := int(r[0])
		_set_stage(stage)
		var dir: Vector3 = r[2]
		var h := float(_profile(stage).height_m)
		await _put((r[1] as Vector3) - dir * 60.0, dir)
		var start := _p.global_position
		var felled0: int = _p.trees.felled_count
		var mid_fall := false
		_p.router.set_injected_move(Vector2(0, 1))
		var i := 0
		get_viewport().disable_3d = true
		while i < int(r[3]):
			_face(dir)
			_calm()
			await get_tree().physics_frame
			i += 1
			if not mid_fall and _p.trees.falling != null and _p.trees.falling.started > 0:
				# the first tree to go: a few frames on, it is leaning; then falling
				var f: FallingTrees = _p.trees.falling
				var started := f.started
				get_viewport().disable_3d = false
				await _frames(2)
				_p.router.set_injected_move(Vector2.ZERO)
				await _shot("trees_s%d_0_lean" % stage, 0)
				var last: Dictionary = _p.trees.last_felled
				var at: Vector3 = last.get("base", _p.global_position)
				var fdir: Vector3 = last.get("dir", dir)
				var side := fdir.cross(Vector3.UP)
				var from := at + side * h * 1.6 - fdir * h * 0.2 + Vector3.UP * h * 0.45
				await _view("trees_s%d_1_fall" % stage, from, at + fdir * h * 0.35 + Vector3.UP * h * 0.3, 14)
				await _view("trees_s%d_2_down" % stage, from, at + fdir * h * 0.45 + Vector3.UP * h * 0.1, 60)
				mid_fall = started > 0
				_p.router.set_injected_move(Vector2(0, 1))
				get_viewport().disable_3d = true
		get_viewport().disable_3d = false
		_p.router.set_injected_move(Vector2.ZERO)
		await _idle(120)
		var here := _p.global_position
		var side := dir.cross(Vector3.UP)
		var mid := (start + here) * 0.5
		await _view("trees_s%d_3_path" % stage, here + dir * h * 0.8 + side * h * 1.2 + Vector3.UP * h * 1.6,
			Vector3(mid.x, _ground(mid), mid.z), 30)
		await _shot("trees_s%d_4_play" % stage)
		made["s%d" % stage] = {"felled": _p.trees.felled_count - felled0, "blocked": _p.trees.blocked_count,
			"walked_m": start.distance_to(here), "lying": _p.trees.falling.busy() if _p.trees.falling != null else -1}
	_info["trees"] = made
