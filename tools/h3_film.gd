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
		if _trace:
			_trace_frame()


var _trace := OS.get_cmdline_user_args().has("--trace")
var _sm: Node = null


## --trace: a line a frame - the motor's phase, his speed, the cape's middle column's tip from hanging (degrees).
func _trace_frame() -> void:
	var p := _p() as Node3D
	if p == null:
		return
	if _sm == null or not is_instance_valid(_sm):
		for n in p.find_children("*", "", true, false):
			if n.get_script() != null and (n.get_script() as Script).get_global_name() == "SecondaryMotion":
				_sm = n
	var ang := -1.0
	if _sm != null and _sm.get("cloth") != null:
		var cl: Object = _sm.get("cloth")
		var xs: PackedVector3Array = cl.get("x")
		var rows: int = cl.get("rows")
		if xs.size() >= 2 * rows:
			ang = rad_to_deg(Vector3.DOWN.angle_to(xs[rows + rows - 1] - xs[rows]))
	var v: Vector3 = (p as CharacterBody3D).velocity
	print("TRACE %d %s v=%.1f,%.1f,%.1f cape=%.0f" % [_frames_shot, p.get("motor").call("jump_phase"), v.x, v.y, v.z, ang])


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
	# a clear field away from the arena's walls (a sprinting jump at stage 10 carries 20 m)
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
	await _hold(r, Vector2.ZERO, false, 1.0)
	rig.set("yaw", 0.0)
	var start := p.global_transform
	var motor: Object = p.get("motor")
	var landing := await _sprint_jump(p, r, motor)
	await _hold(r, Vector2.ZERO, false, 0.6)
	# back to the start; the target where his right foot came down
	(load("res://scripts/core/game_session.gd") as Script).call("place_player", p, start)
	rig.set("yaw", 0.0)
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
	# a still camera beside the landing, square to the run: the foot coming down on the target fills the frame
	var h := float((p.get("profile") as Dictionary).get("height_m", 3.66))
	var run := Vector3(landing.x - start.origin.x, 0.0, landing.z - start.origin.z)
	run = run.normalized() if run.length() > 0.1 else Vector3.FORWARD
	var side := run.cross(Vector3.UP).normalized()
	var cam_rig := rig as Node3D   # held still: its own follow stops (the film only)
	cam_rig.set_process(false)
	var eye := landing - run * h * 0.3 + side * h * 1.5 + Vector3.UP * h * 0.45
	cam_rig.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(
		landing - run * h * 0.3 + Vector3.UP * h * 0.3, Vector3.UP)
	(cam_rig.get("camera") as Node3D).transform = Transform3D.IDENTITY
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


## A sprinting jump straight on (-Z); returns where his right sole's middle came down.
func _sprint_jump(p: Node3D, r: Object, motor: Object) -> Vector3:
	r.call("set_injected_hold", &"sprint", true)
	r.call("set_injected_move", Vector2(0.0, 1.0))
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
