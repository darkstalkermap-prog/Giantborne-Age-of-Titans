extends SceneTree
## H3: films of the crush and of the cape in a fall - scripted inputs through the giant's InputRouter, in the sandbox
## at a stage, the giant in a long cloak.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --resolution 1280x720 --audio-driver Dummy \
##     --rendering-driver opengl3 --fixed-fps 30 --write-movie <dir>/frame.png -s res://tools/h3_film.gd -- \
##     --no-user-settings --mode=sandbox --film=cape|crush [--film-stage=N] [--target=soldier|wolf|crate]
##
##   cape:  from his side, a standing jump, a sprinting jump, then into the breeze (the camera behind and to his
##          right) for the cape in the world's wind;
##   crush: a sprinting jump measured once with nothing under him; he is put back where he started, the target is
##          put where his right foot came down, and the same jump comes down on it (the film's second half: H3_FILM
##          names the frame it starts at).
## Prints H3_FILM {"film", "stage", "frames", "second_from", "crushed", "target_alive"} and quits.

const MAIN_SCENE := "res://scenes/main.tscn"
const LOOK_PRESET := "appearance_preset.far_traveller"
const TARGETS := {
	"soldier": "res://scenes/enemies/soldier.tscn",
	"wolf": "res://scenes/enemies/wolf.tscn",
	"crate": "res://scenes/world/crate.tscn",
}

var _stage := 1
var _film := "cape"
var _target := "soldier"
var _player: Node = null
var _frames_shot := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film-stage="):
			_stage = int(a.substr(13))
		elif a.begins_with("--film="):
			_film = a.substr(7)
		elif a.begins_with("--target="):
			_target = a.substr(9)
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


func _run() -> void:
	for i in 600:
		await process_frame
		if _p() != null and bool(_p().call("is_on_floor")):
			break
	await _frames(20)
	var p := _p() as Node3D
	if p == null:
		print("H3_FILM {\"error\": \"no giant\"}")
		quit(1)
		return
	var r: Object = p.get("router")
	r.set("use_injection", true)
	if _stage > 1:
		(load("res://scripts/debug/titan_duel.gd") as Script).call("prepare", p, _stage)
		await _frames(40)
	var app: Object = p.get("appearance")
	if app != null:
		var looks: Script = load("res://scripts/progression/appearance.gd")
		app.call("set_record", (looks.call("preset_record", LOOK_PRESET) as Dictionary).duplicate(true))
	var rig: Object = p.get("camera_rig")
	rig.set("yaw", 0.0)
	rig.set("pitch", deg_to_rad(-10.0))
	await _frames(30)
	var out := {"film": _film, "stage": _stage}
	if _film == "crush":
		out.merge(await _crush_film(p, r, rig))
	else:
		await _cape_film(p, r, rig)
	out["frames"] = _frames_shot
	print("H3_FILM " + JSON.stringify(out))
	quit(0)


func _cape_film(_p0: Node3D, r: Object, rig: Object) -> void:
	# from his side: he faces the camera's left
	rig.set("yaw", 0.0)
	await _hold(r, Vector2.ZERO, false, 1.0)
	r.call("inject_edge", &"jump")
	await _frames(int(30 * (1.0 + 0.12 * _stage)))
	await _hold(r, Vector2.ZERO, false, 1.2)
	r.call("set_injected_hold", &"sprint", true)
	r.call("set_injected_move", Vector2(-1.0, 0.0))
	await _frames(40)
	r.call("inject_edge", &"jump")
	await _frames(int(30 * (1.2 + 0.12 * _stage)))
	await _hold(r, Vector2.ZERO, false, 1.5)
	# the breeze, standing, seen from behind and to his right
	rig.set("yaw", deg_to_rad(-35.0))
	await _hold(r, Vector2.ZERO, false, 3.0)


func _crush_film(p: Node3D, r: Object, rig: Object) -> Dictionary:
	rig.set("yaw", deg_to_rad(-90.0))   # the jump runs across the view
	var start := p.global_transform
	var motor: Object = p.get("motor")
	var landing := await _sprint_jump(p, r, motor)
	await _hold(r, Vector2.ZERO, false, 0.6)
	# back to the start; the target where his right foot came down
	(load("res://scripts/core/game_session.gd") as Script).call("place_player", p, start)
	rig.set("yaw", deg_to_rad(-90.0))
	await _hold(r, Vector2.ZERO, false, 0.6)
	var t: Node3D = (load(TARGETS[_target]) as PackedScene).instantiate()
	if "entity_id" in t:
		t.set("entity_id", "film.crush_" + _target)
	if "ai_enabled" in t:
		t.set("ai_enabled", false)
	if t.has_method("crush"):
		t.set("world_id", "film.crush_" + _target)
		if _stage < 10:
			t.scale = Vector3.ONE * 0.5
	t.position = landing + Vector3(0, 0.05, 0)
	t.rotation.y = deg_to_rad(30.0)
	p.get_parent().add_child(t)
	await _hold(r, Vector2.ZERO, false, 1.0)
	var second := _frames_shot
	await _sprint_jump(p, r, motor)
	await _hold(r, Vector2.ZERO, false, 2.5)
	var alive := is_instance_valid(t) and t.is_inside_tree()
	var e: Variant = t.get("entity") if alive else null
	if e != null:
		alive = bool((e as Object).call("is_alive"))
	elif t.has_method("crush"):
		alive = not bool(t.get("destroyed"))
	return {"second_from": second, "target": _target, "crushed": motor.get("last_crushed"), "target_alive": alive,
		"landing": [landing.x, landing.z]}


## A sprinting jump to the camera's right; returns where his right sole's middle came down.
func _sprint_jump(p: Node3D, r: Object, motor: Object) -> Vector3:
	r.call("set_injected_hold", &"sprint", true)
	r.call("set_injected_move", Vector2(1.0, 0.0))
	await _frames(25)
	r.call("inject_edge", &"jump")
	var up := false
	for i in 200:
		await _frames(1)
		var j := bool(motor.get("jumping"))
		if j:
			up = true
			r.call("set_injected_move", Vector2.ZERO)   # no steering: he keeps the speed he left with
		elif up:
			break
	r.call("set_injected_hold", &"sprint", false)
	r.call("set_injected_move", Vector2.ZERO)
	var k := float((p.get("profile") as Dictionary).get("height_m", 3.66)) / 3.6576
	var crush: Script = load("res://scripts/combat/crush_rules.gd")
	var s: PackedVector2Array = crush.call("sole", 1, k)
	var mid := Vector2.ZERO
	for q: Vector2 in s:
		mid += q
	mid /= float(s.size())
	return p.global_transform * Vector3(mid.x, 0.0, mid.y)
