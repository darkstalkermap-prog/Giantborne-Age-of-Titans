extends IntegrationSuite
## N1: the hold and the eat, rendered. A giant (stage 6 unless --stage=N) picks up a soldier and, by --seq, eats him
## (eat, the default), throws him (throw) or puts him down (drop); the probe saves stills through the whole motion. The
## headless runner draws nothing, so run it in a Godot with a display (Xvfb and the Compatibility renderer, as
## tests/gate/test_armour_render.gd does):
##
##   LP_NUM_THREADS=2 xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 \
##     --fixed-fps 60 --audio-driver Dummy res://tests/support/eat_probe.tscn -- --no-user-settings --out=<dir> \
##     [--stage=6] [--walk] [--seq=eat|throw|land|drop|pick] [--fp] [--head] [--beard=<mesh id>|none] [--cams=a,b,...]
##
## --cams= films only the cameras named (from the lists below, "front": square on from before him, on the waist, and
## "wide": from behind and above his off side over the ground before him, where a body thrown lands).
##
## Third person films from four cameras: a three-quarter front one and a side one on the upper body, a close one on
## the face (the mouth), one on the off hand (the hold), one from behind (where the play camera stands) and a close one
## that follows the off fist (the grip), and a close one on the lips (the mouth's inside); --fp films through the giant's own first-person camera
## (its place, field of view and cull mask) instead. It writes <dir>/<seq>_<camera>_<NN>_<moment>.png (480 x 480, or --size=N)
## and one contact sheet a camera (<dir>/<seq>_<camera>_sheet.png, the moments left to right, top to bottom), and
## prints `EAT_PROBE {...}` (the frames written, the head bone and the head's box, the person's scale late in the
## windup, the mouth's opening at the bite).

const SIZE := 480
## The stills' side in pixels (--size=N).
var _size := SIZE
const STAGE := 6
## The moments filmed a sequence, in ticks from its key (negative: before it). The eat: windup 27, active 3, recovery
## 21 at 60 Hz; the throw: windup 18, active 3, recovery 24; the put-down lets go at once.
const MOMENTS := {
	"eat": [["hold", -40], ["hold2", -6], ["w06", 6], ["w14", 14], ["w18", 18], ["w21", 21], ["w23", 23],
		["w25", 25], ["bite", 27], ["back_32", 32], ["back_44", 44], ["after", 60]],
	## (--seq=eat_fine: every third tick from the end of the windup until the mouth has shut, from tick 17 - or
	## --from=<tick> - + --fine=<0..2>: a filmed moment takes two ticks, so three runs make every tick)
	"eat_fine": [],
	"throw": [["hold", -40], ["hold2", -6], ["t02", 2], ["t06", 6], ["t10", 10], ["t14", 14], ["t17", 17],
		["release", 19], ["t22", 22], ["t26", 26], ["t34", 34], ["t48", 48]],
	## (the throw on until he has landed and stood up again)
	"land": [["hold", -40], ["t10", 10], ["release", 19], ["t40", 40], ["t60", 60], ["t80", 80], ["t100", 100],
		["t120", 120], ["t150", 150], ["t180", 180], ["t220", 220], ["t280", 280]],
	"pick": [["p00", 0], ["p04", 4], ["p08", 8], ["p12", 12], ["p16", 16], ["p20", 20], ["p24", 24], ["p30", 30],
		["p40", 40], ["p55", 55], ["p70", 70], ["p90", 90]],
	"drop": [["hold", -40], ["hold2", -6], ["d00", 0], ["d02", 2], ["d04", 4], ["d07", 7], ["d10", 10],
		["d14", 14], ["d20", 20], ["d30", 30], ["d45", 45], ["d70", 70]],
}
## The third-person cameras: [name, direction from the point looked at (giant space: -Z his front, -X his off side),
## distance x k, the point looked at (giant space, x k)].
const CAMERAS := [["threequarter", Vector3(-0.55, 0.05, -1.0), 2.8, Vector3(0, 2.45, -0.2)],
	["side", Vector3(-1.0, 0.02, -0.08), 2.2, Vector3(0, 2.7, -0.2)],
	["face", Vector3(-0.42, 0.06, -1.0), 0.95, Vector3(-0.02, 3.2, -0.3)],
	["hand", Vector3(-0.7, 0.25, -1.0), 1.9, Vector3(-0.45, 2.2, -0.6)],
	["behind", Vector3(-0.3, 0.3, 1.0), 3.2, Vector3(-0.2, 2.4, 0.0)],
	["grip", Vector3(-0.8, 0.35, -1.0), 0.45, Vector3.INF],
	["lips", Vector3(-0.3, 0.12, -1.0), 0.42, Vector3(0.0, 3.235, -0.29)]]

## --head: cameras close round the head instead (the mouth from both sides, the far cheek, under the chin, behind the
## head and the neck, and behind on the weapon side): nothing of the person may show through the face as he goes in.
const HEAD_CAMERAS := [["mouth_l", Vector3(-0.45, 0.1, -1.0), 0.5, Vector3(0.0, 3.25, -0.28)],
	["mouth_r", Vector3(0.55, 0.1, -1.0), 0.5, Vector3(0.0, 3.25, -0.28)],
	["cheek_r", Vector3(1.0, 0.05, -0.15), 0.55, Vector3(0.0, 3.25, -0.15)],
	["under", Vector3(-0.15, -1.0, -0.55), 0.55, Vector3(0.0, 3.2, -0.15)],
	["back", Vector3(-0.2, 0.15, 1.0), 0.65, Vector3(0.0, 3.25, -0.05)],
	["back_r", Vector3(0.7, 0.2, 1.0), 0.7, Vector3(0.0, 3.2, -0.05)]]
var _head := false
## Cameras filmed only when named with --cams= (EXTRA_CAMERAS' entries can be named too).
const EXTRA_CAMERAS := [["front", Vector3(0.0, 0.08, -1.0), 2.8, Vector3(0, 2.2, -0.2)],
	["front_low", Vector3(0.0, -0.05, -1.0), 2.4, Vector3(0, 1.9, -0.2)],
	["wide", Vector3(-0.6, 0.35, 1.0), 7.0, Vector3(0, 1.2, -3.0)]]
var _only: PackedStringArray = []
## --who=<name>: the person eaten is scenes/enemies/<name>.tscn (a shieldman, a pikeman, a mage...) instead of the
## soldier, for the gear each role carries.
var _who := ""
var _t0 := 0
var _fine := 0
var _from := 17

var _views: Array[SubViewport] = []
var _cams: Array[Camera3D] = []
var _names: PackedStringArray = []
var _out := ""
var _seq := "eat"
var _fp := false
## --pitch=<deg>: the first-person camera's pitch (negative looks down), held through the film.
var _pitch := INF
var _p: GiantPlayer = null
var _report := {"frames": 0, "scale_at_w23": -1.0}


func _ready() -> void:
	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		print("EAT_PROBE {\"error\": \"the probe timed out\"}")
		get_tree().quit(3))
	var stage := STAGE
	var walk := false
	var beard := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--stage="):
			stage = int(a.trim_prefix("--stage="))
		elif a.begins_with("--seq="):
			_seq = a.trim_prefix("--seq=")
		elif a == "--walk":
			walk = true
		elif a == "--fp":
			_fp = true
		elif a.begins_with("--pitch="):
			_pitch = deg_to_rad(float(a.trim_prefix("--pitch=")))
		elif a.begins_with("--size="):
			_size = clampi(int(a.trim_prefix("--size=")), 240, 2048)
		elif a.begins_with("--beard="):
			beard = a.trim_prefix("--beard=")
		elif a == "--head":
			_head = true
		elif a.begins_with("--cams="):
			_only = a.trim_prefix("--cams=").split(",", false)
		elif a.begins_with("--fine="):
			_fine = clampi(int(a.trim_prefix("--fine=")), 0, 2)
		elif a.begins_with("--from="):
			_from = clampi(int(a.trim_prefix("--from=")), 0, 40)
		elif a.begins_with("--who="):
			_who = a.trim_prefix("--who=")
	if _out == "" or not MOMENTS.has(_seq):
		print("EAT_PROBE {\"error\": \"no --out=<dir> or an unknown --seq\"}")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	await before_each()
	_scene()
	var moments: Array = MOMENTS[_seq]
	if _seq == "eat_fine":
		moments = [["hold", -40]]
		for t in range(_from + _fine, 42, 3):
			moments.append(["t%02d" % t, t])
	_p = spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return _p.is_on_floor(), 30)
	if stage > 1:
		_p.growth.debug_set_stage(stage)
	if beard != "" and _p.rig is SkinnedRig:
		var look := GiantLook.complete({})
		look["beard_mesh"] = "" if beard == "none" else beard
		(_p.rig as SkinnedRig).apply_look(look)
	if _fp and _p.camera_rig != null:
		_p.camera_rig.set_mode(CameraRig.Mode.FIRST_PERSON, false)
		if _pitch != INF:
			_p.camera_rig.pitch = _pitch
	await step_ticks(30)
	var d := float(_p.profile.get("capsule_radius_m", 1.0)) + 1.2
	if _who == "":
		spawn_soldier(_p.global_position + Vector3(0, 0, -d), PI, "probe.meal")
	else:
		var who := (load("res://scenes/enemies/%s.tscn" % _who) as PackedScene).instantiate() as Node3D
		who.set("entity_id", "probe.meal")
		who.set("ai_enabled", false)
		who.position = _p.global_position + Vector3(0, 0, -d)
		who.rotation.y = PI
		world.add_child(who)
	await step_ticks(4)
	if _seq != "pick":
		_p.router.inject_edge(&"interact")
		await TestWait.until(self, func() -> bool: return _p.grab.is_holding(), 90)
		await TestWait.until(self, func() -> bool:
			return _p.controller.action == null and _p.controller.state == CombatController.State.LOCOMOTION, 90)
	if walk:
		_p.router.set_injected_move(Vector2(0, -0.6))
	var sheets: Array[Image] = []
	for c in _names:
		sheets.append(Image.create(_size * 4, _size * ((moments.size() + 3) / 4), false, Image.FORMAT_RGB8))
	var t0 := Sim.tick - int(moments[0][1])
	var started := false
	for shot in moments.size():
		var at: int = moments[shot][1]
		if at >= 0 and not started:
			started = true
			if Sim.tick < t0:
				await step_ticks(t0 - Sim.tick)
			t0 = await _start()
			_t0 = t0
		var target := t0 + at
		if Sim.tick < target:
			await step_ticks(target - Sim.tick)
		await _film(shot, moments, sheets)
	for i in _names.size():
		sheets[i].save_png(_out.path_join("%s_%s_sheet.png" % [_seq, _names[i]]))
	_report["first_tick"] = t0
	print("EAT_PROBE " + JSON.stringify(_report))
	get_tree().quit(0)


## Presses the sequence's key; returns the tick its moments count from.
func _start() -> int:
	match _seq:
		"eat", "eat_fine":
			_p.router.inject_edge(&"eat")
			await TestWait.until(self, func() -> bool: return _p.grab.eating(), 60)
			return Sim.tick - _p.controller.elapsed
		"throw", "land":
			_p.router.inject_light_attack()
			await TestWait.until(self, func() -> bool:
				return _p.controller.action != null and PlayerGrab.is_throw(_p.controller.action), 60)
			return Sim.tick - _p.controller.elapsed
	if _seq == "pick":
		_p.router.inject_edge(&"interact")
		return Sim.tick
	_p.grab.drop()
	return Sim.tick


## The light, the sky's colour and the cameras' views (each a SubViewport on this world).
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
	var ground := MeshInstance3D.new()   # (a drawn ground under the scene's own, for the eye: the view's floor)
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.42, 0.5, 0.33)
	plane.material = mat
	ground.mesh = plane
	ground.position.y = 0.001
	world.add_child(ground)
	var names: Array = ["fp"] if _fp else _cameras().map(func(c: Array) -> String: return str(c[0]))
	for n: String in names:
		var v := SubViewport.new()
		v.size = Vector2i(_size, _size)
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var cam := Camera3D.new()
		cam.fov = 40.0
		v.add_child(cam)
		add_child(v)
		_views.append(v)
		_cams.append(cam)
		_names.append(n)


func _cameras() -> Array:
	var all: Array = HEAD_CAMERAS if _head else CAMERAS
	if _only.is_empty():
		return all
	return (all + EXTRA_CAMERAS).filter(func(c: Array) -> bool: return _only.has(str(c[0])))


## Aims the cameras and saves their frames for moment `i`.
func _film(i: int, moments: Array, sheets: Array[Image]) -> void:
	var k: float = _p.grab.body_scale()
	if _fp:
		var src: Camera3D = _p.camera_rig.camera
		_cams[0].global_transform = src.global_transform
		_cams[0].fov = src.fov
		_cams[0].near = src.near
		_cams[0].cull_mask = src.cull_mask
	else:
		var rig1 := _p.rig as SkinnedRig
		for j in _cameras().size():
			var at: Vector3 = _cameras()[j][3]
			var look := _p.to_global(at * k)
			if at == Vector3.INF:
				# (the grip camera follows the off fist as drawn)
				look = _p.to_global(Vector3(-0.45, 2.2, -0.6) * k)
				if rig1 != null and rig1.modifier() != null:
					look = rig1.body.global_transform * rig1.modifier().fist_l
			var dir: Vector3 = (_p.global_transform.basis * (_cameras()[j][1] as Vector3)).normalized()
			_cams[j].global_position = look + dir * float(_cameras()[j][2]) * k
			_cams[j].look_at(look, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD)
	var name: String = moments[i][0]
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_report["tick_" + name] = Sim.tick - _t0   # (the tick drawn: a moment's film is a tick after its key)
	for j in _names.size():
		var img := _views[j].get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png(_out.path_join("%s_%s_%02d_%s.png" % [_seq, _names[j], i, name]))
		sheets[j].blit_rect(img, Rect2i(0, 0, _size, _size), Vector2i((i % 4) * _size, (i / 4) * _size))
		_report.frames = int(_report.frames) + 1
	if i == 0:
		_report["head"] = _head_report()
	if name == "w23" and _p.grab.is_holding():
		var t: CombatEntity = _p.grab.held_entity()
		if t != null and t.actor != null:
			var vis := (t.actor as Node3D).get_node_or_null("Visual") as Node3D
			if vis != null:
				_report.scale_at_w23 = vis.global_transform.basis.get_scale().y   # (along his height: the squeeze draws him in across)
	var rig0 := _p.rig as SkinnedRig
	if rig0 != null and rig0.modifier() != null and "carry_w" in rig0.modifier():
		var m: PoseBrainModifier = rig0.modifier()
		var st := rig0.rig_state()
		_report[name] = [str(st.get("grab_phase", "")), str(st.get("holding", "")), int(st.get("phase", -1)),
			snappedf(float(m.get("carry_w")), 0.01), bool(m.get("in_fist")), snappedf(m.held_gap.length(), 0.01), snappedf(m.held_r, 0.001), snappedf(float(m.stats.get("held_haft", -1)), 0.001),
			(m.finger_curl as Dictionary).values().map(func(v: float) -> float: return snappedf(v, 0.01))]
	if name == "hold" and rig0 != null and rig0.skeleton() != null:
		# (the off arm's joints in the skeleton's own space - the mesh's, where the first-person shoulder fade's box is)
		var sk := rig0.skeleton()
		var arm := {}
		for bn: String in ["upperarm_l", "lowerarm_l", "hand_l"]:
			var bi := sk.find_bone(bn)
			if bi >= 0:
				var o := sk.get_bone_global_pose(bi).origin
				arm[bn] = [snappedf(o.x, 0.01), snappedf(o.y, 0.01), snappedf(o.z, 0.01)]
		var fl: Vector3 = rig0.modifier().fist_l
		arm["fist_body"] = [snappedf(fl.x, 0.01), snappedf(fl.y, 0.01), snappedf(fl.z, 0.01)]
		_report["arm_at_hold"] = arm
	if rig0 != null and _seq.begins_with("eat"):
		var against := rig0.held_against_mouth()
		if not against.is_empty():
			_report["mouth_" + name] = [snappedf(float(against.out), 0.001), snappedf(float(against.side), 0.001)]
		var gear: Dictionary = rig0.call("held_gear_against_mouth") if rig0.has_method("held_gear_against_mouth") else {}
		if not gear.is_empty():
			_report["gear_" + name] = [snappedf(float(gear.out), 0.001), snappedf(float(gear.side), 0.001)]
		if rig0.modifier() != null and "mouth_open" in rig0.modifier():
			_report["open_" + name] = snappedf(float(rig0.modifier().get("mouth_open")), 0.01)
	if name == "bite":
		var rig := _p.rig as SkinnedRig
		if rig != null and rig.modifier() != null and "mouth_open" in rig.modifier():
			_report["mouth_at_bite"] = snappedf(float(rig.modifier().get("mouth_open")), 0.01)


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
	return out
