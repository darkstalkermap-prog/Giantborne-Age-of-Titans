extends IntegrationSuite
## N1: the eat, rendered. A stage-6 giant picks up a soldier and eats him; the probe saves stills through the whole
## motion from a three-quarter front camera and a side camera. The headless runner draws nothing, so run it in a
## Godot with a display (Xvfb and the Compatibility renderer, as tests/gate/test_armour_render.gd does):
##
##   LP_NUM_THREADS=2 xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 \
##     --fixed-fps 60 --audio-driver Dummy res://tests/support/eat_probe.tscn -- --no-user-settings --out=<dir> \
##     [--stage=6] [--walk]
##
## It writes <dir>/eat_<camera>_<NN>_<moment>.png (480 x 480) and one contact sheet a camera
## (<dir>/eat_<camera>_sheet.png, the moments left to right, top to bottom), and prints `EAT_PROBE {...}` (the
## frames written, the head bone and the head's box, the person's scale late in the windup).

const SIZE := 480
const STAGE := 6
## The moments filmed, in ticks of the eat action from its first tick (windup 27, active 3, recovery 21 at 60 Hz).
const MOMENTS := [["hold", -6], ["w06", 6], ["w10", 10], ["w14", 14], ["w18", 18], ["w21", 21], ["w23", 23],
	["w25", 25], ["bite", 27], ["back_30", 36], ["back_70", 44], ["after", 60]]
## The cameras: [name, direction from the giant's head (giant space: -Z his front, -X his off side), distance x k,
## how far below the head it looks x k].
const CAMERAS := [["threequarter", Vector3(-0.55, 0.05, -1.0), 2.8, 0.45], ["side", Vector3(-1.0, 0.02, -0.08), 2.2, 0.2]]

var _views: Array[SubViewport] = []
var _cams: Array[Camera3D] = []
var _out := ""
var _p: GiantPlayer = null
var _report := {"frames": 0, "scale_at_w23": -1.0}


func _ready() -> void:
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("EAT_PROBE {\"error\": \"the probe timed out\"}")
		get_tree().quit(3))
	var stage := STAGE
	var walk := false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--stage="):
			stage = int(a.trim_prefix("--stage="))
		elif a == "--walk":
			walk = true
	if _out == "":
		print("EAT_PROBE {\"error\": \"no --out=<dir>\"}")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await before_each()
	_scene()
	_p = spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return _p.is_on_floor(), 30)
	if stage > 1:
		_p.growth.debug_set_stage(stage)
	await step_ticks(30)
	var d := float(_p.profile.get("capsule_radius_m", 1.0)) + 1.2
	spawn_soldier(_p.global_position + Vector3(0, 0, -d), PI, "probe.meal")
	await step_ticks(4)
	_p.router.inject_edge(&"interact")
	await TestWait.until(self, func() -> bool: return _p.grab.is_holding(), 90)
	await TestWait.until(self, func() -> bool:
		return _p.controller.action == null and _p.controller.state == CombatController.State.LOCOMOTION, 90)
	if walk:
		_p.router.set_injected_move(Vector2(0, -0.6))
	await step_ticks(30)
	var first := -1
	var sheets: Array[Image] = []
	for c in CAMERAS:
		var sheet := Image.create(SIZE * 4, SIZE * 3, false, Image.FORMAT_RGB8)
		sheets.append(sheet)
	var shot := 0
	var started := false
	var t0 := 0
	# the "hold" moment is filmed before the key is pressed
	while shot < MOMENTS.size():
		var at: int = MOMENTS[shot][1]
		if at < 0 and not started:
			await _film(shot, sheets)
			shot += 1
			_p.router.inject_edge(&"eat")
			await TestWait.until(self, func() -> bool: return _p.grab.eating(), 60)
			started = true
			t0 = Sim.tick - _p.controller.elapsed
			first = t0
			continue
		var target := t0 + at
		if Sim.tick < target:
			await step_ticks(target - Sim.tick)
		await _film(shot, sheets)
		shot += 1
	for i in CAMERAS.size():
		sheets[i].save_png(_out.path_join("eat_%s_sheet.png" % CAMERAS[i][0]))
	_report["first_tick"] = first
	print("EAT_PROBE " + JSON.stringify(_report))
	get_tree().quit(0)


## The light, the sky's colour and the two cameras' views (each a SubViewport on this world).
func _scene() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.66, 0.78)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.62, 0.66)
	env.environment.ambient_light_energy = 0.7
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -150, 0)
	world.add_child(sun)
	for c in CAMERAS:
		var v := SubViewport.new()
		v.size = Vector2i(SIZE, SIZE)
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var cam := Camera3D.new()
		cam.fov = 40.0
		v.add_child(cam)
		add_child(v)
		_views.append(v)
		_cams.append(cam)


## Aims both cameras at the giant's head and saves their frames for moment `i`.
func _film(i: int, sheets: Array[Image]) -> void:
	var k: float = _p.grab.body_scale()
	var head := _p.to_global(Vector3(0, 2.9, -0.2) * k)
	for j in CAMERAS.size():
		var dir: Vector3 = (_p.global_transform.basis * (CAMERAS[j][1] as Vector3)).normalized()
		_cams[j].global_position = head + dir * float(CAMERAS[j][2]) * k
		_cams[j].look_at(head - Vector3(0, float(CAMERAS[j][3]) * k, 0), Vector3.UP)
		_cams[j].make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var name: String = MOMENTS[i][0]
	for j in CAMERAS.size():
		var img := _views[j].get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png(_out.path_join("eat_%s_%02d_%s.png" % [CAMERAS[j][0], i, name]))
		sheets[j].blit_rect(img, Rect2i(0, 0, SIZE, SIZE), Vector2i((i % 4) * SIZE, (i / 4) * SIZE))
		_report.frames = int(_report.frames) + 1
	if i == 0:
		_report["head"] = _head_report()
	if name == "w23" and _p.grab.is_holding():
		var t: CombatEntity = _p.grab.held_entity()
		if t != null and t.actor != null:
			var vis := (t.actor as Node3D).get_node_or_null("Visual") as Node3D
			if vis != null:
				_report.scale_at_w23 = vis.global_transform.basis.get_scale().x


## The head bone and the head mesh's box in the giant's own space at stage 1 (metres / k): where the mouth is.
func _head_report() -> Dictionary:
	var rig := _p.rig as SkinnedRig
	if rig == null or rig.skeleton() == null:
		return {}
	var k: float = _p.grab.body_scale()
	var sk := rig.skeleton()
	var out := {}
	for b: String in ["neck_01", "head"]:
		var i := sk.find_bone(b)
		if i >= 0:
			var at := _p.to_local(sk.global_transform * sk.get_bone_global_pose(i).origin) / k
			out[b] = [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)]
	var mi := rig.model().mesh("Body_Head")
	if mi != null:
		var a := mi.get_aabb()
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for c in 8:
			var w := _p.to_local(mi.global_transform * a.get_endpoint(c)) / k
			lo = lo.min(w)
			hi = hi.max(w)
		out["head_box"] = [[snappedf(lo.x, 0.001), snappedf(lo.y, 0.001), snappedf(lo.z, 0.001)],
			[snappedf(hi.x, 0.001), snappedf(hi.y, 0.001), snappedf(hi.z, 0.001)]]
	var bones := PackedStringArray()
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n.contains("jaw") or n.contains("head") or n.contains("neck") or n.contains("eye"):
			bones.append(n)
	out["bones"] = bones
	return out
