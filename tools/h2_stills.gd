extends Node
## H2: stills of the giant's shoulder - where the upper arm meets the chest (the owner's Character-Creations fix,
## decision H2-3) - as the game draws it (GiantPreview, ArmourStills' dressing), before and after a body rebuild. For
## the bare giant and each armour family: the shoulder from the front, three-quarter and back; the arms raised, mid
## swing and in a guard (the arm bones aimed by hand); and the whole giant at stages 1, 5 and 10 (Game view, the
## model at its scale) with the arms raised.
##
##   LP_NUM_THREADS=2 xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 \
##     --resolution 1280x720 --audio-driver Dummy res://tools/h2_stills.tscn -- --out=<dir> [--suffix=_before]
##
## Prints H2_STILLS {"shots": [paths], "ms"} and quits.

const SIZE := Vector2i(960, 720)
const PREFIX := "H2_STILLS "
const FRAMES := 4
const SETS := ["quarry", "iron", "hide", "kingsfall", "warden", "frostbound", "stormcaller"]
## Arm aims in the skeleton's space (+X his left, +Y up, +Z his front): bone -> the way to its child.
const POSES := {
	"raised": {"upperarm_l": Vector3(0.45, 0.89, 0.05), "lowerarm_l": Vector3(0.15, 1.0, 0.15),
		"upperarm_r": Vector3(-0.45, 0.89, 0.05), "lowerarm_r": Vector3(-0.15, 1.0, 0.15)},
	"swing": {"upperarm_r": Vector3(-0.15, 0.25, 1.0), "lowerarm_r": Vector3(0.25, 0.2, 1.0),
		"upperarm_l": Vector3(0.35, -0.75, -0.45), "lowerarm_l": Vector3(0.2, -0.8, 0.3)},
	"block": {"upperarm_l": Vector3(0.3, -0.25, 0.9), "lowerarm_l": Vector3(-0.55, 0.75, 0.35),
		"upperarm_r": Vector3(-0.3, -0.25, 0.9), "lowerarm_r": Vector3(0.55, 0.75, 0.35)},
}
const CHILD := {"upperarm_l": "lowerarm_l", "lowerarm_l": "hand_l", "upperarm_r": "lowerarm_r", "lowerarm_r": "hand_r"}

const ArmourStillsTool := preload("res://tools/armour_stills.gd")

var out_dir := ""
var suffix := ""
var only: PackedStringArray = []
var _preview: GiantPreview
var _written := PackedStringArray()


func _ready() -> void:
	get_tree().create_timer(1800.0).timeout.connect(func() -> void:
		print(PREFIX + JSON.stringify({"error": "timed out", "shots": Array(_written)}))
		get_tree().quit(3))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--suffix="):
			suffix = arg.substr(9)
		elif arg.begins_with("--shots="):
			only = arg.substr(8).split(",", false)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://h2_stills")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_preview = GiantPreview.new()
	_preview.still = true
	_preview.stretch = false
	_preview.world_light = false
	add_child(_preview)
	await get_tree().process_frame
	_run.call_deferred()


static func shots() -> Array:
	var out: Array = []
	var looks := {"bare": []}
	for key: String in SETS:
		looks[key] = Armour.set_pieces("armour_set.%s" % key)
	for key: String in looks:
		out.append({"name": "arm_%s_front" % key, "pieces": looks[key], "framing": "chest", "turn": -12.0})
		out.append({"name": "arm_%s_threequarter" % key, "pieces": looks[key], "framing": "shoulders", "turn": 25.0})
		out.append({"name": "arm_%s_back" % key, "pieces": looks[key], "framing": "back_design", "turn": 10.0})
		for pose: String in POSES:
			out.append({"name": "arm_%s_%s" % [key, pose], "pieces": looks[key], "framing": "upper", "turn": -28.0,
				"pose": pose})
	# the first-person view's arms (the fp_rest clip, as the game holds them) bare and in each set
	for key: String in looks:
		out.append({"name": "arm_%s_firstperson" % key, "pieces": looks[key], "framing": GiantPreview.FIRST_PERSON,
			"clip": "fp_rest"})
	for st: int in [1, 5, 10]:
		for key: String in ["bare", "quarry", "kingsfall"]:
			out.append({"name": "arm_stage%d_%s_raised" % [st, key], "pieces": looks[key], "framing": "full",
				"turn": -30.0, "stage": st, "pose": "raised", "zoom": 3.0})
	return out


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	_preview.custom_minimum_size = Vector2(SIZE)
	_preview.size = Vector2(SIZE)
	_preview.viewport.size = SIZE
	for shot: Dictionary in shots():
		if not only.is_empty() and not str(shot.name) in only:
			continue
		await _render(shot)
	print(PREFIX + JSON.stringify({"shots": _written.size(), "ms": Time.get_ticks_msec() - t0}))
	get_tree().quit(0)


func _render(shot: Dictionary) -> void:
	var record: Dictionary = Appearance.default_record()
	var eq := Armour.equipment_with(shot.get("pieces", []) as Array, [])
	var p := _preview
	p.set_game_profile(GiantPreview.stage_profile(int(shot.get("stage", 1))))
	p.apply_look(Armour.look_of(record, eq, ""))
	p.frame(str(shot.get("framing", "full")))
	if float(shot.get("turn", 0.0)) != 0.0:
		p.turn(float(shot.turn))
	if float(shot.get("zoom", 0.0)) != 0.0:
		p.zoom(float(shot.zoom))
	var sk := p.model.skeleton()
	if sk != null:
		if shot.has("clip"):
			ArmourStillsTool._pose(p, str(shot.clip), 0.0)
		else:
			p.model.pose_rest()
			p.model.pose_relaxed()
		var pose: Dictionary = POSES.get(str(shot.get("pose", "")), {})
		for bone: String in ["upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r"]:
			if pose.has(bone):
				_aim(sk, bone, str(CHILD[bone]), pose[bone])
	p.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in FRAMES:
		await RenderingServer.frame_post_draw
	var img := p.viewport.get_texture().get_image()
	var path := out_dir.path_join("%s%s.png" % [str(shot.name), suffix])
	if img.save_png(path) == OK:
		_written.append(path)


## Turns `bone` (least turn) so its child lies along `dir` (skeleton space).
static func _aim(sk: Skeleton3D, bone: String, child: String, dir: Vector3) -> void:
	var b := sk.find_bone(bone)
	var c := sk.find_bone(child)
	if b < 0 or c < 0:
		return
	var gp := sk.get_bone_global_pose(b)
	var cur := sk.get_bone_global_pose(c).origin - gp.origin
	if cur.length_squared() < 1e-10:
		return
	var q := Quaternion(cur.normalized(), dir.normalized())
	gp.basis = Basis(q) * gp.basis
	sk.set_bone_global_pose(b, gp)
