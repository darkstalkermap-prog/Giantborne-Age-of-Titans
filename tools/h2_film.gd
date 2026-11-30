extends SceneTree
## H2: the jump and the cape on film - scripted inputs through the giant's InputRouter (as a player's hands), in the
## sandbox at a stage, the giant in a look with a long cloak. Runs on any build (it reads nothing H2 added unless it
## is there), so the same film is shot before and after a change.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --resolution 1280x720 --audio-driver Dummy \
##     --rendering-driver opengl3 --fixed-fps 30 --write-movie <dir>/frame.png -s res://tools/h2_film.gd -- \
##     --no-user-settings --mode=sandbox --film=cape|jump [--film-stage=N]
##
##   cape: idle in the breeze, a walk, a sprint seen from the side, the stop, a turn about, a running jump, a light
##         combo and a heavy, a dodge each way;
##   jump: from the side, a standing jump, then a sprinting one.
## Prints H2_FILM {"film", "stage", "frames", "jumps"} and quits when the film is done.

const MAIN_SCENE := "res://scenes/main.tscn"
const LOOK_PRESET := "appearance_preset.far_traveller"

var _stage := 1
var _film := "cape"
var _player: Node = null
var _frames_shot := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film-stage="):
			_stage = int(a.substr(13))
		elif a.begins_with("--film="):
			_film = a.substr(7)
	change_scene_to_file(MAIN_SCENE)
	_run.call_deferred()


func _p() -> Node:
	if _player == null or not is_instance_valid(_player):
		var list := get_nodes_in_group("player")
		_player = list[0] if not list.is_empty() else null
	return _player


func _frames(n: int) -> void:
	for i in n:
		await process_frame
		_frames_shot += 1


func _hold(r: Object, v: Vector2, sprint: bool, seconds: float) -> void:
	r.call("set_injected_hold", &"sprint", sprint)
	r.call("set_injected_move", v)
	await _frames(int(seconds * 30.0))


func _wear(p: Node) -> void:
	var app: Object = p.get("appearance")
	if app == null:
		return
	var looks: Script = load("res://scripts/progression/appearance.gd")   # (no class names here: -s compiles first)
	# the far traveller: a long cloak to the knees, long braided hair
	var rec: Dictionary = (looks.call("preset_record", LOOK_PRESET) as Dictionary).duplicate(true)
	app.call("set_record", rec)


func _run() -> void:
	for i in 600:
		await process_frame
		if _p() != null and bool(_p().call("is_on_floor")):
			break
	await _frames(20)
	var p := _p()
	if p == null:
		print("H2_FILM {\"error\": \"no giant\"}")
		quit(1)
		return
	var r: Object = p.get("router")
	r.set("use_injection", true)
	if _stage > 1:
		var duel: Script = load("res://scripts/debug/titan_duel.gd")
		duel.call("prepare", p, _stage)
		await _frames(40)
	_wear(p)
	var rig: Object = p.get("camera_rig")
	rig.set("yaw", 0.0)
	rig.set("pitch", deg_to_rad(-10.0))
	await _frames(30)
	if _film == "jump":
		await _jump_film(p, r, rig)
	else:
		await _cape_film(p, r, rig)
	var motor: Object = p.get("motor")
	var jumps: Variant = motor.get("jumps") if motor != null else null
	print("H2_FILM " + JSON.stringify({"film": _film, "stage": _stage, "frames": _frames_shot,
		"jumps": jumps if jumps != null else -1}))
	quit(0)


func _cape_film(p: Node, r: Object, rig: Object) -> void:
	# the breeze: standing, seen from behind and to his right
	rig.set("yaw", deg_to_rad(-35.0))
	await _frames(90)
	# a walk away from the camera
	await _hold(r, Vector2(0.0, 0.5), false, 2.0)
	# a sprint across the view (to the camera's left: his right side shows)
	await _hold(r, Vector2(-1.0, 0.0), true, 2.4)
	# the stop, and the cape settling
	await _hold(r, Vector2.ZERO, false, 1.6)
	# a turn about and back
	await _hold(r, Vector2(1.0, 0.0), false, 1.0)
	await _hold(r, Vector2(-1.0, 0.0), false, 1.0)
	await _hold(r, Vector2.ZERO, false, 0.6)
	# a running jump
	r.call("set_injected_hold", &"sprint", true)
	r.call("set_injected_move", Vector2(-1.0, 0.0))
	await _frames(30)
	r.call("inject_edge", &"jump")
	await _frames(45)
	await _hold(r, Vector2.ZERO, false, 1.2)
	# a light combo and a heavy
	for k in 3:
		r.call("inject_edge", &"light")
		await _frames(8)
	await _frames(30)
	r.call("inject_edge", &"heavy")
	await _frames(60)
	# a dodge each way
	r.call("set_injected_move", Vector2(1.0, 0.0))
	r.call("inject_edge", &"dodge")
	await _frames(30)
	r.call("set_injected_move", Vector2(-1.0, 0.0))
	r.call("inject_edge", &"dodge")
	await _frames(30)
	await _hold(r, Vector2.ZERO, false, 1.5)


func _jump_film(p: Node, r: Object, rig: Object) -> void:
	# seen from his side: he faces the camera's left
	rig.set("yaw", 0.0)
	await _hold(r, Vector2(-1.0, 0.0), false, 0.5)
	await _hold(r, Vector2.ZERO, false, 1.0)
	r.call("inject_edge", &"jump")
	await _frames(int(30 * (1.0 + 0.12 * _stage)))
	await _hold(r, Vector2.ZERO, false, 1.0)
	r.call("set_injected_hold", &"sprint", true)
	r.call("set_injected_move", Vector2(-1.0, 0.0))
	await _frames(40)
	r.call("inject_edge", &"jump")
	await _frames(int(30 * (1.2 + 0.12 * _stage)))
	await _hold(r, Vector2.ZERO, false, 1.2)
