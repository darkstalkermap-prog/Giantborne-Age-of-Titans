extends SceneTree
## Play 1: the swing's evidence - the sandbox's giant (stage 1) facing two soldiers (their AI off) within his reach,
## seen from a camera of its own off his left front, swings light, light and heavy at them; a still every
## EVERY frames from the first press to the heavy's settle under <out>/swing_<n>.png. Prints a line a still (the
## swing's action and phase) and PLAY1_SWING {"stills": n} when done.
##
##   xvfb-run -a -s "-screen 0 960x540x24" tools/gd.sh --path . --resolution 960x540 --audio-driver Dummy \
##     --rendering-driver opengl3 --fixed-fps 30 -s res://tools/play1_swing_film.gd -- --no-user-settings \
##     --mode=sandbox --out=<dir> [--close] [--presses=<frame>:<edge>,...] [--frames=<n>]
## Swing 2: --presses gives the presses (a frame of the film and an edge: light, heavy, dodge; default 0:light,
## 16:light,36:heavy) and --frames the film's length (default 80).

const MAIN_SCENE := "res://scenes/main.tscn"
const SOLDIER := "res://scenes/enemies/soldier.tscn"
const EVERY := 2

var _out := ""
var _close := false
var _player: Node3D = null
var _stills := 0
var _presses := [[0, &"light"], [16, &"light"], [36, &"heavy"]]
var _length := 80


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a == "--close":
			_close = true   # the camera close on the soldiers (their hit reactions)
		elif a.begins_with("--presses="):
			_presses = []
			for p: String in a.substr(10).split(","):
				_presses.append([int(p.get_slice(":", 0)), StringName(p.get_slice(":", 1))])
		elif a.begins_with("--frames="):
			_length = int(a.substr(9))
	DirAccess.make_dir_recursive_absolute(_out)
	change_scene_to_file(MAIN_SCENE)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _still(tag: String) -> void:
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/swing_%02d.png" % [_out, _stills])
	var c: Object = _player.get("controller")
	var a: ActionDef = c.get("action")
	print("PLAY1_STILL %02d %s %s %s %.2f" % [_stills, tag, a.id if a != null else "-",
		ActionDef.PHASE_NAMES[int(c.call("phase"))] if a != null else "-", float(c.call("phase_fraction")) if a != null else 0.0])
	var trail: Node = _player.find_child("WeaponTrail", true, false)
	print("PLAY1_TRAIL %s" % ((str(trail.call("sample_count")) + (" shown" if trail.get("visible") else "")) if trail != null else "none"))
	_stills += 1


func _run() -> void:
	for i in 600:
		await process_frame
		var list := get_nodes_in_group("player")
		if not list.is_empty() and bool((list[0] as Node).call("is_on_floor")):
			_player = list[0]
			break
	if _player == null:
		print("PLAY1_SWING {\"error\": \"no giant\"}")
		quit(1)
		return
	await _frames(20)
	var r: Object = _player.get("router")
	r.set("use_injection", true)
	var rig: Object = _player.get("camera_rig")
	rig.set("yaw", 0.0)
	await _frames(10)
	var at := _player.global_position
	var fwd := -_player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	for k in 2:
		var s := (load(SOLDIER) as PackedScene).instantiate() as Node3D
		s.set("entity_id", "play1.film_soldier_%d" % k)
		s.set("ai_enabled", false)
		_player.get_parent().add_child(s)
		s.global_position = at + fwd * 2.9 + side * (0.9 if k == 0 else -0.9)
		s.look_at(at, Vector3.UP)
	var cam := Camera3D.new()
	_player.get_parent().add_child(cam)
	cam.fov = 50.0
	cam.global_position = at + fwd * 6.0 - side * 6.5 + Vector3.UP * 3.2
	cam.look_at(at + fwd * 1.4 + Vector3.UP * 1.6, Vector3.UP)
	if _close:
		cam.global_position = at + fwd * 3.6 - side * 3.4 + Vector3.UP * 1.4
		cam.look_at(at + fwd * 2.9 + Vector3.UP * 1.0, Vector3.UP)
	cam.make_current()
	await _frames(15)
	for f in _length:
		for p: Array in _presses:
			if int(p[0]) == f:
				r.call("inject_edge", p[1])
		if f % EVERY == 0:
			await _still("f%d" % f)
		else:
			await process_frame
	print("PLAY1_SWING " + JSON.stringify({"stills": _stills}))
	quit(0)
