extends Node
## Play 1: stills of the giant's gaits for the run's evidence - the model (GiantModel with SkinnedRig's clip library)
## posed by the walk, run and sprint clips at PHASES of their cycle, seen from the side (orthographic, so lengths are
## honest) over a ground marked every half metre, one PNG a frame under <out>/<clip>_<n>.png; the frames of a clip
## side by side tell its stride, its foot roll and its lift. A line a frame: the feet's heights and pitches.
##
##   xvfb-run -a -s "-screen 0 640x720x24" tools/gd.sh --path . --rendering-driver opengl3 --resolution 640x720 \
##     --audio-driver Dummy res://tools/play1_stills.tscn -- --out=<dir> [--clips=walk,run,sprint]
##
## Prints PLAY1_STILLS {"frames": n} and quits.

const GIANT_MODEL_SCENE := "res://scenes/player/giant_model.tscn"
const PHASES := 8
const SIZE := Vector2i(640, 720)

var _out := ""
var _clips: PackedStringArray = ["walk", "run", "sprint"]
var _model: GiantModel
var _player: AnimationPlayer
var _cam: Camera3D
var _queue: Array = []
var _wait := 0
var _frames := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--clips="):
			_clips = a.substr(8).split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	var root := Node3D.new()
	add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.78, 0.8, 0.82)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.62)
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 50, 0)
	root.add_child(sun)
	# the ground, a dark line every half metre along the walk (z) so the planted foot's place reads
	for i in range(-12, 13):
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(4.0, 0.02, 0.025 if i % 2 != 0 else 0.05)
		m.mesh = b
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.25, 0.25, 0.25) if i % 2 == 0 else Color(0.5, 0.5, 0.5)
		m.material_override = mat
		m.position = Vector3(0, -0.01, i * 0.5)
		root.add_child(m)
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4, 14)
	floor_mesh.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.62, 0.6, 0.55)
	floor_mesh.material_override = fm
	floor_mesh.position.y = -0.02
	root.add_child(floor_mesh)
	_model = (load(GIANT_MODEL_SCENE) as PackedScene).instantiate() as GiantModel
	root.add_child(_model)
	_model.apply_defaults()
	var sk := _model.skeleton()
	_player = AnimationPlayer.new()
	_model.add_child(_player)
	_player.root_node = _player.get_path_to(sk.get_parent().get_parent())
	_player.add_animation_library(SkinnedRig.LIBRARY, SkinnedRig.clip_library())
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = 4.6
	_cam.position = Vector3(8.0, 1.9, 0.0)
	_cam.rotation_degrees = Vector3(0, 90, 0)
	root.add_child(_cam)
	_cam.make_current()
	for c in _clips:
		for i in PHASES:
			_queue.append([c, i])
	_wait = 10


func _process(_delta: float) -> void:
	if _wait > 0:
		_wait -= 1
		return
	if _queue.is_empty():
		print("PLAY1_STILLS " + JSON.stringify({"frames": _frames}))
		get_tree().quit()
		return
	var job: Array = _queue[0]
	if _wait == 0 and not job.has("posed"):
		var clip := String(SkinnedRig.LIBRARY) + "/" + str(job[0])
		var length := _player.get_animation(clip).length
		_player.play(clip)
		_player.seek(length * float(job[1]) / PHASES, true)
		_player.pause()
		job.append("posed")
		_wait = 2
		return
	_queue.pop_front()
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s_%d.png" % [_out, job[0], job[1]])
	var sk := _model.skeleton()
	var line := "%s %d/%d" % [job[0], job[1], PHASES]
	for side in ["l", "r"]:
		var foot := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_" + side))
		var ball := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_" + side))
		line += "  %s: ankle %.2f m, ball %.2f m, ball ahead of ankle %.2f m" % [side, foot.origin.y, ball.origin.y,
			foot.origin.z - ball.origin.z]
	print("PLAY1_FOOT " + line)
	_frames += 1
