extends Node
## F1, F3: stills of the Worldbreaker (WorldbreakerModel: F3's modelled body on the Stormcaller's skeleton, his own clips;
## no actor), one PNG a shot at 1280 x 720 in a cold grey studio light: the turnaround (front, side, back,
## three-quarter), the scale line-up (a man, a cottage, the Hollow Titan, a stage-10 giant and him: orthographic, so the
## heights read true), a stage-10 giant before him seen from behind the giant's shoulder (the giant looks up again),
## close on the head, the hands, the breaststone and the heart bare, the mantles, the fetters and the feet, his clips'
## keys, plates torn off. The evidence for docs/systems/F1.md and the look's own check.
##
##   LP_NUM_THREADS=2 xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 \
##     --resolution 1280x720 --audio-driver Dummy res://tools/f1_stills.tscn -- --out=<dir> [--shots=a,b*,...] \
##     [--film=clip,...]
##
## --film plays the clips through at 30 fps, one PNG a frame under <out>/film/ (a gait walked over a chequered floor at
## its stride's pace, so a sliding foot shows). Prints F1_STILLS {"shots": [paths], "ms"} and quits (a watchdog quits it
## after WATCHDOG_S).

const SIZE := Vector2i(1280, 720)
const WATCHDOG_S := 1200.0
const PREFIX := "F1_STILLS "
const GIANT_MODEL_SCENE := "res://scenes/player/giant_model.tscn"
const STAGE10_H := 42.672
const TITAN_H := WorldbreakerModel.HEIGHT_M
## G1: the close shots' distances were set against F1's 60 m; carried up with him
const Z := WorldbreakerModel.SIZE
const HOUSE := Vector3(9.0, 4.5, 7.0)

var out_dir := ""
var only: PackedStringArray = []
var film: PackedStringArray = []
var _titan: WorldbreakerModel
var _hollow: HollowModel
var _giant: GiantModel
var _man: Node3D
var _house: Node3D
var _cam: Camera3D
var _floor_mat: StandardMaterial3D
var _written := PackedStringArray()


func _ready() -> void:
	get_tree().create_timer(WATCHDOG_S).timeout.connect(func() -> void:
		print(PREFIX + JSON.stringify({"error": "timed out", "shots": Array(_written)}))
		get_tree().quit(3))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--shots="):
			only = arg.substr(8).split(",", false)
		elif arg.begins_with("--film="):
			film = arg.substr(7).split(",", false)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://worldbreaker_stills")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_make_stage()
	await get_tree().process_frame
	_run.call_deferred()


static func shots() -> Array:
	var out: Array = []
	for v: String in ["front", "side", "back"]:
		out.append({"name": "turn_%s" % v, "view": v, "ortho": true})
	out.append({"name": "turn_three_quarter", "view": "three_quarter"})
	out.append({"name": "turn_back_quarter", "view": "back_quarter"})
	out.append({"name": "lineup_front", "view": "front", "ortho": true, "lineup": true})
	out.append({"name": "lineup_side", "view": "side", "ortho": true, "lineup": true})
	out.append({"name": "scale_look_up", "scale": true})
	out.append({"name": "scale_three_quarter", "scale": true, "scale_view": "wide"})
	out.append({"name": "close_head", "focus": "head", "dir": Vector3(0.35, 0.05, 1.0), "dist": 22.0, "lift": 1.5})
	out.append({"name": "close_head_side", "focus": "head", "dir": Vector3(-1.0, 0.1, 0.3), "dist": 22.0, "lift": 1.5})
	out.append({"name": "close_breast", "focus": "breaststone", "dir": Vector3(0.25, 0.1, 1.0), "dist": 26.0})
	out.append({"name": "close_heart_bare", "focus": "breaststone", "dir": Vector3(0.25, 0.08, 1.0), "dist": 24.0,
		"hidden": ["breaststone"], "bare": true})
	out.append({"name": "close_mantle", "focus": "mantle_l", "dir": Vector3(1.0, 0.4, 0.6), "dist": 24.0})
	out.append({"name": "close_hand", "focus": "hand_r", "dir": Vector3(-0.6, 0.1, 1.0), "dist": 16.0})
	# F2: the hands closed - a fist in Hammerfall, round the boulder in the Heave, round the chain in the haul
	out.append({"name": "close_fist", "focus": "hand_r", "dir": Vector3(-0.8, 0.3, 0.9), "dist": 16.0, "clip": "hammer",
		"t": 1.0})
	out.append({"name": "close_hand_boulder", "focus": "hand_r", "dir": Vector3(-0.5, 0.2, 1.0), "dist": 18.0,
		"clip": "heave", "t": 1.6})
	out.append({"name": "close_hand_chain", "focus": "hand_l", "dir": Vector3(0.7, 0.2, 1.0), "dist": 18.0,
		"clip": "haul", "t": 1.0})
	out.append({"name": "close_fetters", "focus": "shackle_r", "dir": Vector3(-0.35, 0.15, 1.0), "dist": 24.0})
	out.append({"name": "close_feet", "focus": "foot_r", "dir": Vector3(0.6, 0.35, 1.0), "dist": 20.0})
	out.append({"name": "close_back", "focus": "spine_03", "dir": Vector3(0.4, 0.2, -1.0), "dist": 40.0})
	# G1: the face close and square, the hide on the thigh and the back, the spine's crags, the shoulders under both
	# arms raised (Hammerfall), the hands on the boulder and the chain from the palm's side
	out.append({"name": "close_face", "focus": "head", "dir": Vector3(0.12, 0.02, 1.0), "dist": 13.0, "lift": 0.6})
	out.append({"name": "close_face_low", "focus": "head", "dir": Vector3(0.45, -0.35, 1.0), "dist": 15.0, "lift": 0.2})
	out.append({"name": "close_thigh", "focus": "thigh_l", "dir": Vector3(1.0, 0.05, 0.7), "dist": 20.0, "lift": -4.0})
	out.append({"name": "close_back_hide", "focus": "spine_02", "dir": Vector3(-0.3, 0.1, -1.0), "dist": 24.0})
	out.append({"name": "close_spine_crags", "focus": "spine_03", "dir": Vector3(0.9, 0.5, -0.8), "dist": 22.0, "lift": 1.0})
	out.append({"name": "close_shoulders_raised", "focus": "spine_03", "dir": Vector3(0.5, 0.2, 1.0), "dist": 40.0,
		"lift": 4.0, "clip": "hammer", "t": 1.5})
	out.append({"name": "close_shoulders_raised_back", "focus": "spine_03", "dir": Vector3(-0.4, 0.25, -1.0), "dist": 40.0,
		"lift": 4.0, "clip": "hammer", "t": 1.5})
	out.append({"name": "close_boulder_grip", "focus": "hand_l", "dir": Vector3(0.9, 0.1, 0.6), "dist": 20.0,
		"clip": "heave", "t": 1.6, "boulder": true})
	out.append({"name": "close_boulder_grip_front", "focus": "hand_r", "dir": Vector3(-0.3, 0.35, 1.0), "dist": 26.0,
		"clip": "heave", "t": 1.3, "boulder": true})
	out.append({"name": "close_chain_grip", "focus": "hand_l", "dir": Vector3(0.9, 0.3, 0.5), "dist": 14.0,
		"clip": "haul", "t": 1.0, "chain": true})
	out.append({"name": "plates_torn", "view": "three_quarter", "hidden": ["crown", "mantle_l", "breaststone",
		"shackle_r"], "bare": true})
	out.append({"name": "wrath", "view": "three_quarter", "wrath": 1.0, "bare": true, "hidden": ["breaststone"]})
	out.append({"name": "cracked", "focus": "breaststone", "dir": Vector3(0.3, 0.1, 1.0), "dist": 28.0,
		"cracks": {"breaststone": StormcallerModel.BADLY_CRACKED, "mantle_l": StormcallerModel.CRACKED}})
	for c: Array in [["idle", 0.0], ["idle", 1.4], ["dormant", 0.0], ["wake", 1.3], ["wake", 2.0], ["wake", 2.9],
			["wake", 3.6], ["wake", 4.05], ["walk", 0.0], ["walk", 0.65], ["walk", 1.3], ["walk", 1.95], ["run", 0.0],
			["run", 0.4], ["hammer", 0.55], ["hammer", 1.5], ["hammer", 1.95], ["hammer", 2.6], ["backhand", 1.1],
			["backhand", 0.6], ["backhand", 1.45], ["backhand", 1.8], ["stomp", 1.0], ["stomp", 1.25], ["heave", 0.8], ["heave", 1.6],
			["heave", 2.1], ["heave", 2.35], ["heave", 2.7], ["cast", 0.8], ["cast", 1.2], ["cast", 1.5], ["haul", 0.85],
			["haul", 1.3], ["grasp", 0.9], ["grasp", 2.0], ["grasp", 2.4], ["rupture", 1.2], ["rupture", 1.5],
			["roar", 0.95], ["roar", 1.4], ["sunder", 0.8], ["sunder", 1.6], ["reel", 0.24], ["reel", 0.65],
			["kneel", 0.9], ["rise", 0.55], ["death", 1.1], ["death", 2.2], ["death", 3.5], ["death", 4.5]]:
		out.append({"name": "clip_%s_%02d" % [str(c[0]), int(round(float(c[1]) * 10.0))], "clip": c[0], "t": c[1],
			"view": "clip"})
	return out


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	if not film.is_empty():
		await _film()
		print(PREFIX + JSON.stringify({"frames": _written.size(), "ms": Time.get_ticks_msec() - t0}))
		get_tree().quit(0)
		return
	for shot: Dictionary in shots():
		if not only.is_empty() and not str(shot.name) in only and not _prefixed(str(shot.name)):
			continue
		await _render(shot)
	print(PREFIX + JSON.stringify({"shots": Array(_written), "ms": Time.get_ticks_msec() - t0,
		"triangles": _titan.triangle_count}))
	get_tree().quit(0)


func _prefixed(name: String) -> bool:
	for o: String in only:
		if o.ends_with("*") and name.begins_with(o.trim_suffix("*")):
			return true
	return false


func _make_stage() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.44, 0.47, 0.51)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.64, 0.68)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 32, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(600, 600)
	ground.mesh = plane
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.albedo_color = Color(0.46, 0.45, 0.43)
	_floor_mat.roughness = 0.95
	ground.material_override = _floor_mat
	add_child(ground)
	_titan = WorldbreakerModel.new()
	_titan.name = "Worldbreaker"
	add_child(_titan)
	_titan.scale = Vector3.ONE * WorldbreakerModel.SCALE
	_hollow = HollowModel.new()
	add_child(_hollow)
	_hollow.scale = Vector3.ONE * HollowModel.SCALE
	_hollow.visible = false
	_giant = (load(GIANT_MODEL_SCENE) as PackedScene).instantiate() as GiantModel
	add_child(_giant)
	GiantLook.build_materials(_giant, _giant.index, "auto")
	_giant.apply_defaults()
	_giant.pose_relaxed()
	_giant.scale = Vector3.ONE * (STAGE10_H / GiantPreview.STAGE1_HEIGHT_M)
	_giant.visible = false
	_man = _make_box_figure()
	add_child(_man)
	_house = _make_house()
	add_child(_house)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.near = 0.1
	_cam.far = 1200.0
	add_child(_cam)
	_cam.current = true


## G1: the boulder in his hands and the last chain in his left, drawn as the rig draws them (WorldbreakerModel's
## held_boulder and chain_grip), so a still shows whether his fingers close round them or pass into them.
var _boulder: MeshInstance3D
var _chain: Array[MeshInstance3D] = []


func _props(shot: Dictionary) -> void:
	if _boulder == null:
		var bb := WorldbreakerBody.new(false)
		bb.crag(Vector3.ZERO, Basis().scaled(Vector3(1.0, 0.8, 0.9)), 909, {}, 0.45, 16)
		_boulder = MeshInstance3D.new()
		_boulder.mesh = bb.mesh()
		_boulder.material_override = _titan.skin_material
		add_child(_boulder)
	_boulder.visible = bool(shot.get("boulder", false))
	for n in _chain:
		n.queue_free()
	_chain.clear()
	if _boulder.visible:
		var hb := _titan.held_boulder()
		_boulder.global_position = hb.at
		_boulder.scale = Vector3.ONE * float(hb.r)
	if bool(shot.get("chain", false)):
		# the run toward a giant 60 m before him at its knee's height (FetterChains' run), through his fist when it holds
		var from := _titan.chain_eye()
		var grip := _titan.chain_grip()
		var to := _titan.global_position + Vector3(0.0, 14.0, 60.0 * Z)
		var pts := PackedVector3Array([from])
		if grip.is_finite():
			pts.append(grip)
		pts.append(to)
		var link := 2.9 * Z
		var lb := WorldbreakerBody.new(false)
		lb.link_at(Vector3.ZERO, Vector3.BACK, Vector3.RIGHT, link, link * 0.12)
		var mesh := lb.mesh()
		var total := 0.0
		for i in pts.size() - 1:
			total += pts[i].distance_to(pts[i + 1])
		var count := int(total / (link * 0.78))
		for j in count:
			var d := (float(j) + 0.5) * link * 0.78
			var at := WorldbreakerBody._along(pts, d)
			var ahead := WorldbreakerBody._along(pts, minf(d + 0.5, total)) - WorldbreakerBody._along(pts, maxf(d - 0.5, 0.0))
			var dir := ahead.normalized()
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = _titan.skin_material
			add_child(mi)
			mi.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
				.rotated(dir, PI * 0.5 * float(j % 2)), at)
			_chain.append(mi)


func _make_box_figure() -> Node3D:
	var n := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.26, 0.20)
	for spec: Array in [[Vector3(0.0, 0.45, 0.0), Vector3(0.36, 0.9, 0.24)], [Vector3(0.0, 1.22, 0.0),
			Vector3(0.46, 0.64, 0.26)], [Vector3(0.0, 1.66, 0.0), Vector3(0.22, 0.26, 0.24)]]:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = spec[1]
		mi.mesh = b
		mi.position = spec[0]
		mi.material_override = mat
		n.add_child(mi)
	n.visible = false
	return n


func _make_house() -> Node3D:
	var n := Node3D.new()
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.62, 0.58, 0.52)
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.45, 0.36, 0.22)
	var w := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = HOUSE
	w.mesh = b
	w.position = Vector3(0.0, HOUSE.y * 0.5, 0.0)
	w.material_override = wall
	n.add_child(w)
	var r := MeshInstance3D.new()
	var p := PrismMesh.new()
	p.size = Vector3(HOUSE.x + 1.0, 3.5, HOUSE.z + 1.0)
	r.mesh = p
	r.position = Vector3(0.0, HOUSE.y + 1.75, 0.0)
	r.material_override = roof
	n.add_child(r)
	n.visible = false
	return n


func _film() -> void:
	var dir := out_dir.path_join("film")
	DirAccess.make_dir_recursive_absolute(dir)
	var img_tex := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var on := ((x / 32) + (y / 32)) % 2 == 0
			img_tex.set_pixel(x, y, Color(0.5, 0.49, 0.47) if on else Color(0.4, 0.39, 0.37))
	_floor_mat.albedo_texture = ImageTexture.create_from_image(img_tex)
	_floor_mat.uv1_scale = Vector3(60, 60, 1)
	var n := 0
	for clip: String in film:
		var length := _titan.clip_length(clip)
		var gait := WorldbreakerClips.GAITS.has(clip)
		var total := length * (2.0 if gait else 1.0) + 0.5
		var frames := int(total * 30.0)
		for f in frames:
			var t := float(f) / 30.0
			var ct := fposmod(t, length) if gait else minf(t, length)
			_titan.pose(clip, ct)
			var travel := WorldbreakerClips.stride(clip) * WorldbreakerModel.SCALE * t / length if gait else 0.0
			_titan.position = Vector3(0, 0, travel)
			var look := Vector3(0.0, TITAN_H * 0.45, travel)
			_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			_cam.global_position = look + Vector3(0.85, 0.12, 0.6).normalized() * TITAN_H * 2.3
			_cam.look_at(look, Vector3.UP)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var path := dir.path_join("%05d.png" % n)
			if img.save_png(path) == OK:
				_written.append(path)
			n += 1
	_titan.position = Vector3.ZERO


func _render(shot: Dictionary) -> void:
	var clip := str(shot.get("clip", "idle"))
	_titan.pose(clip, float(shot.get("t", 0.0)))
	_titan.set_plates(true)
	_titan.set_wrath(float(shot.get("wrath", 0.0)))
	_titan.set_heart_bare(bool(shot.get("bare", false)))
	for n: String in _titan.plate_names():
		_titan.set_plate_crack(n, float((shot.get("cracks", {}) as Dictionary).get(n, 0.0)))
	for n: Variant in shot.get("hidden", []):
		_titan.set_plate_visible(str(n), false)
	_props(shot)
	var lineup := bool(shot.get("lineup", false))
	var scale_shot := bool(shot.get("scale", false))
	var view := str(shot.get("view", "close"))
	_giant.visible = lineup or scale_shot
	_hollow.visible = lineup
	_man.visible = lineup
	_house.visible = lineup
	_titan.position = Vector3.ZERO
	_titan.rotation.y = 0.0
	_giant.rotation.y = 0.0
	if lineup:
		_hollow.pose("idle", 0.0)
		var xs := [-74.0, -66.0, -46.0, -14.0, 26.0]
		var nodes: Array[Node3D] = [_man, _house, _hollow, _giant, _titan]
		for i in nodes.size():
			nodes[i].position = Vector3(xs[i], 0.0, 0.0)
		_giant.rotation.y = PI   # (its model faces -Z: turned to the camera)
	if scale_shot:
		# the stage-10 giant facing him 70 m off, as the fight would start
		_giant.position = Vector3(8.0, 0.0, 34.0)
	var dir := Vector3(0.0, 0.0, 1.0)
	match view:
		"front":
			dir = Vector3(0.0, 0.0, 1.0)
		"side":
			dir = Vector3(1.0, 0.0, 0.0)
		"back":
			dir = Vector3(0.0, 0.0, -1.0)
		"three_quarter":
			dir = Vector3(0.75, 0.16, 0.7)
		"back_quarter":
			dir = Vector3(-0.7, 0.2, -0.75)
		"clip":
			dir = Vector3(0.85, 0.12, 0.6)
	var ortho := bool(shot.get("ortho", false))
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL if ortho else Camera3D.PROJECTION_PERSPECTIVE
	_cam.fov = 40.0
	if ortho:
		_cam.size = 76.0 * Z   # (G1: his 80 m in the frame)
		var look := Vector3(0.0, 33.0 * Z, 0.0)
		if lineup:
			_cam.size = 92.0
			look = Vector3(-14.0, 43.0, 0.0)
		_cam.global_position = look + dir * 200.0
		_cam.look_at(look, Vector3.UP)
	elif scale_shot:
		if str(shot.get("scale_view", "")) == "wide":
			_cam.fov = 50.0
			_cam.global_position = Vector3(150.0, 20.0, 110.0)
			_cam.look_at(Vector3(4.0, 28.0, 17.0), Vector3.UP)
		else:
			# behind and above the giant's right shoulder, as the game's camera sits: he fills the frame above it
			_cam.fov = 62.0
			_cam.global_position = _giant.position + Vector3(-9.0, 34.0, 26.0)
			_cam.look_at(Vector3(0.0, 50.0, 0.0), Vector3.UP)
	else:
		var look := Vector3(0.0, TITAN_H * 0.5, 0.0)
		var dist := TITAN_H * 1.9
		if shot.has("focus"):
			var f := str(shot.focus)
			look = _titan.piece_centre(f) if _titan.piece(f) != null else _titan.bone_position(f)
			look += Vector3(0.0, float(shot.get("lift", 0.0)) * Z, 0.0)
			dir = shot.get("dir", dir)
			dist = float(shot.get("dist", 6.0)) * Z
		elif view == "clip":
			var pel := _titan.bone_position("pelvis")
			look = Vector3(pel.x, TITAN_H * 0.42, pel.z)
			dist = TITAN_H * 2.2
		_cam.global_position = look + dir.normalized() * dist
		_cam.look_at(look, Vector3.UP)
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join("%s.png" % str(shot.name))
	if img.save_png(path) == OK:
		_written.append(path)
