extends SceneTree
## H3: how smoothly the giant and the camera move on screen - the measure behind smooth motion (decision H3-2). In the
## sandbox the giant walks (or sprints) straight on at a steady speed while the frames are paced like a screen's: 60
## Hz, 144 Hz, or the Web's uneven frames (a seeded mix of 8 to 50 ms). Each frame, after the camera has moved, it
## samples where the giant is drawn (his rig's node: MotionSmoothing.drawn_position) and where the camera is, against
## the frame's time. A steady walk should advance both by speed x frame time; what each frame is off from that is
## judder, and the giant's place in the camera's view should not move at all.
##
##   tools/gd.sh --headless --path . -s res://tools/h3_jitter.gd -- --no-user-settings --mode=sandbox \
##     --pacing=60|144|web --smooth=on|off [--stage=N] [--frames=N] [--sprint]
##
## Headless frames run in real time (no --fixed-fps): each is held to its paced length by a delay at its end, so the
## physics steps (60 Hz) fall between frames as they would on a screen. Prints H3_JITTER {...}: per frame, the RMS and
## the largest error of the camera's and the giant's advance (cm), and the RMS and largest frame-to-frame move of the
## giant in the camera's view (cm at his distance); the frames' mean and spread (ms).

const MAIN_SCENE := "res://scenes/main.tscn"

var _pacing := "60"
var _smooth := true
var _stage := 1
var _frames := 360
var _sprint := false
var _perf := false
## --movie: frames as fast as they draw (the movie writer's fixed rate paces them), for a side-by-side film.
var _movie := false
var _rng := RandomNumberGenerator.new()
var _pacer: Node = null


class Pacer:
	extends Node
	var target_us := 16667
	var last_us := 0
	var pick: Callable
	var sample: Callable
	var clock := 0.0

	func _ready() -> void:
		process_priority = 100000   # last in the frame: after the camera and the sampler
		last_us = Time.get_ticks_usec()

	func _process(delta: float) -> void:
		clock += delta   # the engine's time (what its interpolation reads)
		if sample.is_valid():
			sample.call(clock)
		var now := Time.get_ticks_usec()
		var left := target_us - (now - last_us)
		if left > 0:
			OS.delay_usec(left)
		last_us = Time.get_ticks_usec()
		target_us = int(pick.call())


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pacing="):
			_pacing = a.substr(9)
		elif a.begins_with("--smooth="):
			_smooth = a.substr(9) != "off"
		elif a.begins_with("--stage="):
			_stage = int(a.substr(8))
		elif a.begins_with("--frames="):
			_frames = int(a.substr(9))
		elif a == "--sprint":
			_sprint = true
		elif a == "--perf":
			_perf = true
		elif a == "--movie":
			_movie = true
	_rng.seed = 20261202
	Engine.max_fps = 0
	change_scene_to_file(MAIN_SCENE)
	_run.call_deferred()


## The field drawn: a 2 m checker and a post every 8 m beside the walk (something for the eye to judge judder by).
func _paint_field(field: Node3D) -> void:
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, Color(0.42, 0.55, 0.42))
	img.set_pixel(1, 1, Color(0.42, 0.55, 0.42))
	img.set_pixel(1, 0, Color(0.62, 0.72, 0.6))
	img.set_pixel(0, 1, Color(0.62, 0.72, 0.6))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(1000.0, 1000.0, 1.0)
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000.0, 4000.0)
	plane.mesh = pm
	plane.material_override = mat
	plane.position = Vector3(0.0, 1.0, 0.0)
	field.add_child(plane)
	var post := BoxMesh.new()
	post.size = Vector3(0.4, 3.0, 0.4)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.5, 0.35, 0.25)
	for i in 80:
		var m := MeshInstance3D.new()
		m.mesh = post
		m.material_override = pmat
		m.position = Vector3(6.0 if i % 2 == 0 else -6.0, 2.5, -980.0 - 8.0 * float(i))
		field.add_child(m)


## The next frame's length (microseconds).
func _next_frame_us() -> int:
	if _perf or _movie:
		return 0   # as fast as it draws
	match _pacing:
		"144":
			return 6944
		"web":
			# a browser's main thread: mostly 16-17 ms, often a short or a long one, now and then a stall
			var r := _rng.randf()
			if r < 0.45:
				return 16667
			if r < 0.6:
				return _rng.randi_range(8000, 12000)
			if r < 0.85:
				return _rng.randi_range(18000, 26000)
			if r < 0.97:
				return _rng.randi_range(28000, 36000)
			return _rng.randi_range(45000, 55000)
		_:
			return 16667


func _run() -> void:
	var p: Node3D = null
	for i in 900:
		await process_frame
		var list := get_nodes_in_group("player")
		if not list.is_empty() and bool(list[0].call("is_on_floor")):
			p = list[0]
			break
	if p == null:
		print("H3_JITTER {\"error\": \"no giant\"}")
		quit(1)
		return
	if not _perf:
		# a clear field away from the arena's walls and posts (a walk there never stops against anything)
		var field := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4000.0, 2.0, 4000.0)
		shape.shape = box
		field.add_child(shape)
		field.position = Vector3(0.0, -1.0, 2500.0)
		p.get_parent().add_child(field)
		_paint_field(field)
		(load("res://scripts/core/game_session.gd") as Script).call("place_player", p,
			Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 1500.0)))
		for i in 30:
			await process_frame
	var ms: Script = load("res://scripts/presentation/motion_smoothing.gd")
	ms.set("forced", _smooth)
	ms.call("apply", self)
	if _stage > 1:
		(load("res://scripts/debug/titan_duel.gd") as Script).call("prepare", p, _stage)
		for i in 40:
			await process_frame
		if not _perf:
			(load("res://scripts/core/game_session.gd") as Script).call("place_player", p,
				Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 1500.0)))
		for i in 30:
			await process_frame
	var r: Object = p.get("router")
	r.set("use_injection", true)
	var rig: Object = p.get("camera_rig")
	rig.set("yaw", 0.0)
	rig.set("pitch", deg_to_rad(-12.0))
	r.call("set_injected_hold", &"sprint", _sprint)
	r.call("set_injected_move", Vector2(0.0, 1.0))
	_pacer = Pacer.new()
	_pacer.pick = _next_frame_us
	_pacer.target_us = _next_frame_us()
	root.add_child(_pacer)
	# up to speed first
	for i in 90:
		await process_frame
	var visual: Node3D = p.get_node("Visual")
	var cam: Camera3D = rig.get("camera")
	var h := float((p.get("profile") as Dictionary).get("height_m", 3.66))
	var times: Array = []   # (Arrays: a lambda shares them; packed arrays it would copy)
	var giant: Array = []
	var camera: Array = []
	var view: Array = []
	var draws: Array = []
	var frame_ms: Array = []
	var last := [Time.get_ticks_usec()]
	_pacer.sample = func(clock: float) -> void:
		var now := Time.get_ticks_usec()
		frame_ms.append(float(now - int(last[0])) / 1000.0)
		last[0] = now
		draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var g: Vector3 = ms.call("drawn_position", visual)
		times.append(clock)
		giant.append(g)
		camera.append(cam.global_position)
		view.append(cam.global_transform.affine_inverse() * (g + Vector3.UP * 0.5 * h))
	while times.size() < _frames:
		await process_frame
	_pacer.sample = Callable()
	if OS.get_cmdline_user_args().has("--dump"):
		for i in mini(40, times.size()):
			print("%.4f %s %s" % [times[i], giant[i], camera[i]])
	var out_perf := {}
	if _perf:
		var fs := PackedFloat64Array(frame_ms.slice(10))
		fs.sort()
		out_perf = {"frame_ms_mean": snappedf(_mean(fs), 0.01), "frame_ms_median": snappedf(fs[fs.size() / 2], 0.01),
			"frame_ms_p95": snappedf(fs[int(fs.size() * 0.95)], 0.01),
			"draw_calls_mean": snappedf(_mean(PackedFloat64Array(draws)), 0.1)}
	var tms := PackedFloat64Array(times)
	var gs := PackedVector3Array(giant)
	var cs := PackedVector3Array(camera)
	var vs := PackedVector3Array(view)
	r.call("set_injected_move", Vector2.ZERO)
	if _perf:
		out_perf.merge({"smooth": _smooth, "stage": _stage, "interpolating": bool(physics_interpolation)})
		print("H3_PERF " + JSON.stringify(out_perf))
		quit(0)
		return
	var out := {"pacing": _pacing, "smooth": _smooth, "stage": _stage, "frames": _frames, "sprint": _sprint,
		"interpolating": bool(physics_interpolation)}
	out.merge(_judder("camera", tms, cs))
	out.merge(_judder("giant", tms, gs))
	out.merge(_steadiness(vs))
	var dts := PackedFloat64Array()
	for i in range(1, tms.size()):
		dts.append((tms[i] - tms[i - 1]) * 1000.0)
	out["frame_ms_mean"] = snappedf(_mean(dts), 0.01)
	out["frame_ms_sd"] = snappedf(_sd(dts), 0.01)
	out["speed_mps"] = snappedf(gs[gs.size() - 1].distance_to(gs[0]) / maxf(tms[tms.size() - 1] - tms[0], 1e-6), 0.01)
	print("H3_JITTER " + JSON.stringify(out))
	quit(0)


## Per frame, how far `pos` advanced against a steady move over the frame's time (the speed and the way from a
## straight line through the frames about it, WINDOW_S each side: a walk that slows or turns is not judder): the RMS
## and the largest error of a frame's step (cm).
const WINDOW_S := 0.15


static func _judder(name: String, times: PackedFloat64Array, pos: PackedVector3Array) -> Dictionary:
	var n := pos.size()
	var errs := PackedFloat64Array()
	var a := 0
	var b := 0
	for i in range(1, n):
		while a < i - 1 and times[a + 1] < times[i] - WINDOW_S:
			a += 1
		while b < n - 1 and times[b] < times[i] + WINDOW_S:
			b += 1
		if a >= i - 1 or b <= i or times[b] - times[a] < 1e-6:
			continue
		var vel := (pos[b] - pos[a]) / (times[b] - times[a])
		var step := pos[i] - pos[i - 1]
		errs.append((step - vel * (times[i] - times[i - 1])).length() * 100.0)
	return {name + "_step_rms_cm": snappedf(_rms(errs), 0.01), name + "_step_max_cm": snappedf(_max_abs(errs), 0.01)}


## The giant's chest in the camera's view: its frame-to-frame move (cm; zero when the camera keeps him still).
static func _steadiness(view: PackedVector3Array) -> Dictionary:
	var moves := PackedFloat64Array()
	for i in range(1, view.size()):
		moves.append(Vector2(view[i].x - view[i - 1].x, view[i].y - view[i - 1].y).length() * 100.0)
	return {"in_view_move_rms_cm": snappedf(_rms(moves), 0.01), "in_view_move_max_cm": snappedf(_max_abs(moves), 0.01)}


static func _mean(a: PackedFloat64Array) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(a.size(), 1)


static func _sd(a: PackedFloat64Array) -> float:
	var m := _mean(a)
	var s := 0.0
	for v in a:
		s += (v - m) * (v - m)
	return sqrt(s / maxf(a.size(), 1))


static func _rms(a: PackedFloat64Array) -> float:
	var s := 0.0
	for v in a:
		s += v * v
	return sqrt(s / maxf(a.size(), 1))


static func _max_abs(a: PackedFloat64Array) -> float:
	var m := 0.0
	for v in a:
		m = maxf(m, absf(v))
	return m
