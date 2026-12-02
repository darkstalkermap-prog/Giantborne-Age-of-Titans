extends SceneTree
## H4: films of "Crush underfoot" and of a thrown body's fall - scripted inputs through the giant's InputRouter in the
## sandbox, on a clear field away from its walls (H3's film's field).
##
##   xvfb-run -a -s "-screen 0 960x540x24" tools/gd.sh --path . --resolution 960x540 --audio-driver Dummy \
##     --rendering-driver opengl3 --fixed-fps 30 --write-movie <dir>/film.avi -s res://tools/h4_film.gd -- \
##     --no-user-settings --mode=sandbox --film=walk|stomp|throw|settings [--crush=on|off] [--target=soldier|wolf]
##     [--throw=high|low]
##
##   walk:     a stage-10 giant walks through four rows of soldiers standing in his way (a still camera beside them);
##   stomp:    a stage-10 giant (level 1) stamps Heavy Footfall with an ogre under his right foot;
##   throw:    a stage-1 giant grabs a staggered soldier or wolf and throws it high (the camera up) or tosses it low;
##   settings: the pause menu's Settings page at its Gameplay section, then the key's toast in play.
## The films' footfalls are on (CrushRules.footfall_mode 1: a --no-user-settings run keeps them off otherwise); --crush
## sets the setting. Prints H4_FILM {...} (what was crushed, who lives, the fall measured) and quits.

const MAIN_SCENE := "res://scenes/main.tscn"
const LOOK_PRESET := "appearance_preset.far_traveller"
const SOLDIER := "res://scenes/enemies/soldier.tscn"
const WOLF := "res://scenes/enemies/wolf.tscn"
const OGRE := "res://scenes/enemies/ogre.tscn"

var _film := "walk"
var _crush := true
var _target := "soldier"
var _high := true
var _player: Node = null
var _frames_shot := 0
var _crushed: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film="):
			_film = a.substr(7)
		elif a.begins_with("--crush="):
			_crush = a.substr(8) != "off"
		elif a.begins_with("--target="):
			_target = a.substr(9)
		elif a.begins_with("--throw="):
			_high = a.substr(8) != "low"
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


func _hold(r: Object, v: Vector2, seconds: float) -> void:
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
		print("H4_FILM {\"error\": \"no giant\"}")
		quit(1)
		return
	var crush: Script = load("res://scripts/combat/crush_rules.gd")
	crush.set("footfall_mode", 1)
	var settings: Node = root.get_node("Settings")
	settings.call("set_value", "crush_underfoot", _crush)
	var events: Node = root.get_node("Events")
	events.connect("giant_crushed", func(_t: int, _by: String, id: String, _at: Vector3, kind: String) -> void:
		_crushed.append([id, kind]))
	var r: Object = p.get("router")
	r.set("use_injection", true)
	var stage := 1 if _film == "throw" or _film == "settings" else 10
	if stage > 1 and _film == "stomp":
		# (his level stays 1: slot 1 keeps Heavy Footfall - at level 20 it has become Shattering Tread, a crack ahead)
		(p.get("growth") as Object).call("debug_set_stage", stage)
		await _frames(40)
	elif stage > 1:
		(load("res://scripts/debug/titan_duel.gd") as Script).call("prepare", p, stage)
		await _frames(40)
	var app: Object = p.get("appearance")
	if app != null:
		var looks: Script = load("res://scripts/progression/appearance.gd")
		app.call("set_record", (looks.call("preset_record", LOOK_PRESET) as Dictionary).duplicate(true))
	var rig: Object = p.get("camera_rig")
	rig.set("yaw", 0.0)
	rig.set("pitch", deg_to_rad(-10.0))
	_field(p)
	(load("res://scripts/core/game_session.gd") as Script).call("place_player", p,
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.1, 1500.0)))
	await _hold(r, Vector2.ZERO, 1.0)
	var out := {"film": _film, "stage": stage, "crush_underfoot": _crush}
	match _film:
		"walk":
			out.merge(await _walk_film(p, r, rig))
		"stomp":
			out.merge(await _stomp_film(p, r, rig))
		"throw":
			out.merge(await _throw_film(p, r, rig))
		"settings":
			out.merge(await _settings_film(p, r))
	out["crushed"] = _crushed
	out["frames"] = _frames_shot
	print("H4_FILM " + JSON.stringify(out))
	quit(0)


func _spawn(path: String, at: Vector3, id: String, yaw := 0.0) -> Node3D:
	var t: Node3D = (load(path) as PackedScene).instantiate()
	t.set("entity_id", id)
	if "ai_enabled" in t:
		t.set("ai_enabled", false)
	t.position = at
	t.rotation.y = yaw
	_p().get_parent().add_child(t)
	return t


func _alive(n: Node3D) -> bool:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return false
	var e: Variant = n.get("entity")
	return e != null and bool((e as Object).call("is_alive"))


## A still camera at `eye` looking at `at` (the follow camera stops: the film only).
func _still(rig: Object, eye: Vector3, at: Vector3) -> void:
	var cam_rig := rig as Node3D
	cam_rig.set_process(false)
	cam_rig.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(at, Vector3.UP)
	(cam_rig.get("camera") as Node3D).transform = Transform3D.IDENTITY


func _walk_film(p: Node3D, r: Object, rig: Object) -> Dictionary:
	var start := p.global_position
	var bodies: Array = []
	for row in 4:
		for col in 5:
			var at := start + Vector3(-8.0 + 4.0 * col + (2.0 if row % 2 == 1 else 0.0), 0.05, -26.0 - 8.0 * row)
			bodies.append(_spawn(SOLDIER, at, "film.walk_%d_%d" % [row, col], PI))
	await _frames(10)
	_still(rig, start + Vector3(30.0, 9.0, -36.0), start + Vector3(0.0, 1.0, -40.0))
	await _hold(r, Vector2.ZERO, 0.8)
	await _hold(r, Vector2(0.0, 1.0), 7.0)
	await _hold(r, Vector2.ZERO, 1.5)
	var alive := 0
	for b: Node3D in bodies:
		if _alive(b):
			alive += 1
	var motor: Object = p.get("motor")
	return {"soldiers": bodies.size(), "alive": alive, "footfalls": motor.get("footfalls"),
		"footfall_crushes": motor.get("footfall_crushes"), "walked_m": start.distance_to(p.global_position)}


func _stomp_film(p: Node3D, r: Object, rig: Object) -> Dictionary:
	var k := float((p.get("profile") as Dictionary).get("height_m", 3.66)) / 3.6576
	var crush: Script = load("res://scripts/combat/crush_rules.gd")
	var s: PackedVector2Array = crush.call("sole", 1, k)
	var c: Vector2 = crush.call("_centroid", s)
	var under := p.global_transform * Vector3(c.x, 0.0, c.y)
	# an ogre under his right foot, as one he stepped past stands (each ignores the other's collision)
	var ogre := _spawn(OGRE, under + Vector3(0, 0.05, 0), "film.stomp_ogre", 0.6) as PhysicsBody3D
	(p as PhysicsBody3D).add_collision_exception_with(ogre)
	ogre.add_collision_exception_with(p)
	var ring: Array = []   # (no one round him: the stamp turns toward a target it would pick, and so its foot)
	await _frames(10)
	var h := float((p.get("profile") as Dictionary).get("height_m", 3.66))
	_still(rig, under + Vector3(h * 0.55, h * 0.14, -h * 0.4), under + Vector3(0, h * 0.06, 0))
	await _hold(r, Vector2.ZERO, 1.0)
	r.call("inject_edge", &"slot_1")
	await _hold(r, Vector2.ZERO, 3.0)
	var ring_alive := 0
	for b: Node3D in ring:
		if _alive(b):
			ring_alive += 1
	return {"ogre_alive": _alive(ogre), "ring": ring.size(), "ring_alive": ring_alive,
		"stomp_crushes": (p.get("motor") as Object).get("stomp_crushes")}


func _throw_film(p: Node3D, r: Object, rig: Object) -> Dictionary:
	var start := p.global_position
	var e := _spawn(SOLDIER if _target == "soldier" else WOLF, start + Vector3(0.0, 0.05, -3.0), "film.thrown", PI)
	await _frames(10)
	# (a high throw is a 45-degree lob: it comes down some 40 m on)
	var mid := -24.0 if _high else -8.0
	_still(rig, start + Vector3(46.0 if _high else 22.0, 7.0, mid), start + Vector3(0.0, 5.0 if _high else 2.0, mid))
	await _hold(r, Vector2.ZERO, 0.6)
	(e.get("entity") as Object).call("stagger", 3.0, "film")
	var grab: Object = p.get("grab")
	grab.call("try_grab")
	await _frames(30)
	await _hold(r, Vector2.ZERO, 0.5)
	rig.set("pitch", deg_to_rad(40.0 if _high else -25.0))
	r.call("inject_light_attack")
	await _hold(r, Vector2.ZERO, 6.0 if _high else 4.0)
	var system: Object = (load("res://scripts/world/projectile_system.gd") as Script).call("instance", self)
	return {"target": _target, "throw": "high" if _high else "low", "fall": system.get("last_fall"),
		"target_alive": _alive(e), "held": bool(grab.call("is_holding"))}


func _settings_film(p: Node3D, r: Object) -> Dictionary:
	var stack: Node = get_first_node_in_group("screen_stack")
	var menu: Object = stack.call("open", "pause")
	await _frames(10)
	menu.call("show_page", "Settings")
	await _frames(5)
	var rows: Array = (menu.call("settings_pages") as Object).call("settings_rows")
	var box := rows[rows.size() - 1][0] as Control
	box.grab_focus()
	await _frames(45)
	var shown := box.is_visible_in_tree()
	stack.call("close_all")
	await _frames(15)
	r.call("inject_edge", &"crush_toggle")
	await _frames(40)
	var off := not bool((root.get_node("Settings") as Object).call("get_value", "crush_underfoot"))
	r.call("inject_edge", &"crush_toggle")
	await _frames(40)
	return {"row_shown": shown, "toggled_off": off, "back_on": bool((root.get_node("Settings") as Object).call(
		"get_value", "crush_underfoot")), "giant": p.name}


## The clear field (H3's film's): a 2 m checker far from the sandbox's walls.
func _field(p: Node3D) -> void:
	var field := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4000.0, 2.0, 4000.0)
	shape.shape = box
	field.add_child(shape)
	field.position = Vector3(0.0, -1.0, 2500.0)
	p.get_parent().add_child(field)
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
