extends Node
## ARM1: the giant's skin through his armour, rendered (docs/systems/ARM1.md). tests/gate/test_armour_skin.gd runs this
## scene in a child Godot under Xvfb (the Compatibility renderer; any --rendering-driver works):
##
##   LP_NUM_THREADS=2 xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##     --resolution 256x256 --audio-driver Dummy res://tests/support/armour_skin_probe.tscn -- [options]
##
## For every armour piece (or creator garment), build, pose and camera it draws three frames of the giant's model with
## GiantLook's materials (the giant shaders drawn with the probe's copies, _patched):
##   * the piece alone, its outer side glowing magenta, the body and the look's clothes hidden: its silhouette;
##   * the whole look, the piece magenta and the body's skin pure green - only the skin of the body regions the piece's
##     slot could cover (SLOT_REGIONS), the rest of the body black - with the clothes in their own colours;
##   * the same with the skin moved BAND_M away from the camera.
## Skin green in the second frame but not in the third, where the piece alone is magenta, is less than BAND_M in front
## of the piece's surface where it should be covered: skin through the armour. (Skin further in front is outside the
## piece - a knee over a greave's rim in front of its far wall's inside; the giant's other leg or arm is left out by
## drawing a pair's slot one half of the giant at a time, SPLIT.) One line `ARMOUR_SKIN {...}`:
##   pieces {id: {"slot", "area" (silhouette pixels summed), "skin" (skin-through pixels summed), "bare" (all the skin
##          of the slot's regions in sight, summed), "worst": [skin px, pose, build, camera]}}, "frames", "adapter",
##          "renderer", "hiding" (SkinCover on).
## Options: --pieces=a,b (ids; default every set's pieces), --garments (the creator's garments instead: an entry per
## garment of set_garment, worn on the default record), --poses=idle,walk_a,... (POSES' names), --builds=0:0,1:1
## (brawn:girth), --yaws=0,90 (degrees round the giant; 0 faces him), --stage=N, --shots=<dir> (each piece's worst
## frames saved as PNG, and that combination in the look's own colours), --no-hide (GiantLook.skin_hiding off: the
## before), --under (the second measure, _under), --stills=<dir> (no measure: pictures, _stills), --sinks (each
## piece's sinking vertices per body mesh and the time they took).

const MODEL := "res://scenes/player/giant_model.tscn"
const CLEAR := Color(0.18, 0.2, 0.24)
const WATCHDOG_S := 3000.0
const BODY := ["Body_Head", "Body_Torso", "Body_Limbs", "Eyes"]
const SKIN := ["Body_Head", "Body_Torso", "Body_Limbs"]
## Pose name -> [clip, seconds into it] (the stand, both steps of the walk and the run, the jump's crouch - the land clip
## at its deepest, as SkinnedRig.CROUCH_DEEPEST seeks it - the stomp's raised knee, the jump in the air).
const POSES := {"idle": ["idle", 0.5], "walk_a": ["walk", 0.27], "walk_b": ["walk", 0.8], "run_a": ["run", 0.27],
	"run_b": ["run", 0.8], "crouch": ["land", 0.08], "stomp": ["stomp_r", 0.45], "jump": ["airborne", 0.0]}
## The body regions (GiantModel index's `regions`) whose skin a piece of the slot could cover. The other regions stay
## black: an arm in front of a cuirass seen from the side covers it, which is no skin through it.
const SLOT_REGIONS := {"legs": [12, 13, 14], "shins": [12, 13, 14], "feet": [13, 14], "arms": [9, 10],
	"chest": [2, 3, 4, 5, 6, 7], "armour": [2, 3, 4, 5, 6, 7], "waist": [4, 6, 7], "shoulders": [2, 3, 5],
	"head": [0, 1, 2], "trinket": [2, 3, 4], "cape": [5, 6]}
## A slot's camera: the height looked at (stage-1 model metres) and the distance.
const SLOT_FRAME := {"legs": [0.55, 3.4], "shins": [0.55, 3.4], "feet": [0.3, 2.6], "arms": [1.9, 4.6],
	"chest": [2.55, 3.8], "armour": [2.55, 3.8], "waist": [1.9, 3.6], "shoulders": [2.9, 3.4], "head": [3.3, 2.4],
	"trinket": [2.4, 4.4], "cape": [2.4, 4.4]}

## The slots measured a half of the giant at a time (SPLIT_SIDES: his left, then his right): a pair of pieces, where
## one leg's or arm's skin may lie in front of the other's piece.
const SPLIT := ["legs", "shins", "feet", "arms", "shoulders", "trinket"]
const SPLIT_SIDES := [1.0, -1.0]
## How far in front of a piece's surface (stage-1 model metres; the giant stands 3.7) skin counts as through it.
const BAND_M := 0.04

var _model: GiantModel
var _cam: Camera3D
var _player: AnimationPlayer
var _args := {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	get_tree().create_timer(float(_args.get("watchdog", WATCHDOG_S))).timeout.connect(func() -> void:
		print("ARMOUR_SKIN {\"error\": \"the probe timed out\"}")
		get_tree().quit(3))
	RenderingServer.set_default_clear_color(CLEAR)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = CLEAR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.58, 0.62)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 150, 0)
	add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	add_child(_cam)
	_cam.make_current()
	_model = (load(MODEL) as PackedScene).instantiate() as GiantModel
	add_child(_model)
	GiantLook.build_materials(_model, _model.index, "web")
	if _args.has("no-hide"):
		GiantLook.skin_hiding = false
	var sk := _model.skeleton()
	_player = AnimationPlayer.new()
	_model.add_child(_player)
	_player.root_node = _player.get_path_to(sk.get_parent().get_parent())
	_player.add_animation_library(SkinnedRig.LIBRARY, SkinnedRig.clip_library())
	_probe_skin()
	await get_tree().process_frame
	_run.call_deferred()


## The body's materials draw with the probe's copy of the skin shader (_patched).
func _probe_skin() -> void:
	for id: String in SKIN:
		var mat := _model.mesh(id).material_override as ShaderMaterial
		if mat != null:
			mat.shader = _patched(mat.shader, true)


var _patched_shaders := {}


## The probe's copy of a giant shader (its includes inlined): the glow (`flash`) lights only the regions in
## probe_regions (the skin) or only the front faces (a piece: the inside of a boot's far wall, seen over its rim, is
## behind the leg in it), and with probe_side 1 or -1 only the giant's left or right half draws (a leg's skin in front
## of the other leg's greave is no skin through it).
func _patched(sh: Shader, skin: bool) -> Shader:
	if sh == null or _patched_shaders.values().has(sh):
		return sh
	if not _patched_shaders.has(sh):
		var code := sh.code
		var inc := "#include \"res://assets/shaders/giant_piece.gdshaderinc\""
		if code.contains(inc):
			code = code.replace(inc, (load("res://assets/shaders/giant_piece.gdshaderinc") as ShaderInclude).code)
		if skin:
			code = code.replace("EMISSION = flash +", "EMISSION = flash * (probe_inner_width > 0 ? step(0.5, v_probe_inner) " \
				+ ": float((probe_regions >> v_region) & 1)) +")
			code = code.replace("void vertex() {", "void vertex() {\n\tv_probe_inner = probe_inner_width > 0 ? texelFetch(probe_inner, " \
				+ "ivec2(VERTEX_ID % probe_inner_width, VERTEX_ID / probe_inner_width), 0).r : 0.0;")
			code = code.replace("uniform vec3 flash = vec3(0.0);", "uniform vec3 flash = vec3(0.0);\nuniform sampler2D probe_inner : " \
				+ "hint_default_black, filter_nearest;\nuniform int probe_inner_width = 0;\nvarying float v_probe_inner;")
		else:
			code = code.replace("EMISSION = flash", "EMISSION = flash * float(FRONT_FACING)")
		var at := code.find(";", code.find("render_mode")) + 1
		code = code.substr(0, at) + "\nuniform int probe_regions = 65535;\nuniform float probe_side = 0.0;\nuniform float probe_back = 0.0;\nvarying float v_probe_x;\n" \
			+ code.substr(at)
		code = code.replace("void vertex() {", "void vertex() {\n\tv_probe_x = VERTEX.x;\n\tVERTEX += normalize(VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz) * probe_back;")
		code = code.replace("void fragment() {", "void fragment() {\n\tif (probe_side * v_probe_x < 0.0) { discard; }")
		var out := Shader.new()
		out.code = code
		_patched_shaders[sh] = out
	return _patched_shaders[sh]


## [{id, slot, eq (Armour equipment), rec}] of what is measured.
func _subjects() -> Array:
	var out: Array = []
	var rec := Appearance.default_record()
	if _args.has("garments"):
		var set_rec: Dictionary = GameData.get_record("appearance_set.garment")
		for o: Dictionary in set_rec.get("options", []):
			if bool(o.get("npc", false)):
				continue
			var r := rec.duplicate(true)
			var slot := str(o.slot)
			r.slots[slot] = {"item": "garment." + str(o.key), "dye": ""}
			out.append({"id": "garment." + str(o.key), "slot": slot, "eq": Armour.empty(), "rec": r,
				"base": rec})
		return _only(out)
	for sid: String in Armour.set_ids():
		for id: Variant in Armour.set_pieces(sid):
			out.append({"id": str(id), "slot": str(Armour.piece(str(id)).slot), "eq": Armour.equipment_with([str(id)]),
				"rec": rec, "base": rec})
	return _only(out)


func _only(list: Array) -> Array:
	if not _args.has("pieces"):
		return list
	var want := str(_args.pieces).split(",")
	return list.filter(func(s: Dictionary) -> bool: return want.has(s.id))


func _list(key: String, fallback: Array) -> Array:
	return Array(str(_args[key]).split(",")) if _args.has(key) else fallback


func _run() -> void:
	var subjects := _subjects()
	var poses := _list("poses", POSES.keys())
	var builds: Array = []
	for b: String in _list("builds", ["0:0", "1:1", "-1:-1", "1:-1"]):
		var p := b.split(":")
		builds.append(Vector2(float(p[0]), float(p[1])))
	var yaws := _list("yaws", ["0", "60", "120", "180", "240", "300"])
	var stage := int(_args.get("stage", "1"))
	var k := GiantPreview.stage_scale(GiantPreview.stage_profile(stage))
	_model.scale = Vector3.ONE * k
	var shots := str(_args.get("shots", ""))
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	var out := {"pieces": {}, "frames": 0, "adapter": RenderingServer.get_video_adapter_name(),
		"renderer": str(ProjectSettings.get_setting_with_override("rendering/renderer/rendering_method")),
		"hiding": GiantLook.skin_hiding}
	# every subject's parts loaded once before anything is measured (a part's first frame may not draw it whole)
	for s: Dictionary in subjects:
		_apply(s, Vector2.ZERO, true)
		await _shot()
	if _args.has("sinks"):   # each subject's sinking vertices per body mesh, and its covering meshes
		for s: Dictionary in subjects:
			_apply(s, Vector2.ZERO, true)
			var covers := SkinCover.covers_of(_model, _model.index, GiantLook.garment_meshes(_model.index,
				_look(s, Vector2.ZERO, false)).keys() + Armour.look_meshes(s.eq))
			var counts := {}
			SkinCover.forget(s == subjects[0])
			var t0 := Time.get_ticks_usec()
			var sinks := SkinCover.sinks_of(_model, _model.index, covers)
			counts["ms"] = (Time.get_ticks_usec() - t0) / 1000
			for id: String in sinks:
				var n := 0
				for v: float in sinks[id]:
					n += 1 if v > 0.0 else 0
				counts[id] = n
			print("ARMOUR_SKIN_SINKS %s %s %s" % [s.id, str(counts), str(covers.map(func(c: MeshInstance3D) -> String: return c.name))])
		get_tree().quit(0)
		return
	if _args.has("under"):
		await _under(subjects, poses, builds, yaws, k, out)
		print("ARMOUR_SKIN " + JSON.stringify(out))
		get_tree().quit(0)
		return
	if _args.has("stills"):
		await _stills(subjects, poses, builds, yaws, k)
		get_tree().quit(0)
		return
	for s: Dictionary in subjects:
		var row := {"slot": s.slot, "area": 0, "skin": 0, "bare": 0, "worst": [0, "", "", ""]}
		var regions: Array = SLOT_REGIONS.get(s.slot, [])
		var mask := 0
		for r: int in regions:
			mask |= 1 << r
		var frame: Array = SLOT_FRAME.get(s.slot, [2.0, 5.0])
		var worst_imgs: Array = []
		for build: Vector2 in builds:
			# the look put on once a build; the frames only show and hide meshes and switch the glows
			_apply(s, build, true)
			var own_mats := _own_materials(s)
			if own_mats.is_empty():
				row["error"] = "nothing marked"
			var others := _others(s)
			for pose: String in poses:
				_pose(str(POSES[pose][0]), float(POSES[pose][1]))
				for yaw: String in yaws:
					_aim(k, float(frame[0]), float(frame[1]), float(yaw))
					for side: float in (SPLIT_SIDES if SPLIT.has(s.slot) else [0.0]):
						_glow(own_mats, true, side)
						for mi: MeshInstance3D in others:
							mi.visible = false
						var alone := await _shot()
						for mi: MeshInstance3D in others:
							mi.visible = true
						_skin(true, mask, side)
						var whole := await _shot()
						_skin(true, mask, side, BAND_M)
						var back := await _shot()
						_skin(false, mask)
						_glow(own_mats, false)
						var n := _count(alone, whole, back)
						out.frames = int(out.frames) + 3
						row.area = int(row.area) + n.x
						row.skin = int(row.skin) + n.y
						row.bare = int(row.bare) + n.z
						if n.y > int(row.worst[0]) or worst_imgs.is_empty():
							row.worst = [n.y, pose, "%s:%s" % [build.x, build.y], yaw]
							worst_imgs = [alone, whole, back]
		if shots != "" and not worst_imgs.is_empty():
			var base := shots.path_join(str(s.id).replace(".", "_"))
			(worst_imgs[0] as Image).save_png(base + "_alone.png")
			(worst_imgs[1] as Image).save_png(base + "_whole.png")
			(worst_imgs[2] as Image).save_png(base + "_back.png")
			# the same combination in the look's own colours
			_pose(str(POSES[row.worst[1]][0]), float(POSES[row.worst[1]][1]))
			var bp := str(row.worst[2]).split(":")
			_aim(k, float(frame[0]), float(frame[1]), float(row.worst[3]))
			_apply(s, Vector2(float(bp[0]), float(bp[1])), true)
			(await _shot()).save_png(base + "_look.png")
		out.pieces[s.id] = row
		print("ARMOUR_SKIN_ROW %s %s" % [s.id, JSON.stringify(row)])
	print("ARMOUR_SKIN " + JSON.stringify(out))
	get_tree().quit(0)


## --under: the second measure. The skin a piece covers at least SkinCover.FADE_M in from its edge in the rest pose
## (SkinCover.inner_of: skin that must never show) glows green, everything else as it is, and every green pixel in the
## frame is that skin come out through the piece in this pose: pieces {id: {"slot", "under" (green pixels summed),
## "inner" (the vertices measured), "worst": [px, pose, build, camera]}}. No silhouette and no band: a belly folded
## out over a belt by a hand's width counts as much as a calf through a greave by a finger's.
func _under(subjects: Array, poses: Array, builds: Array, yaws: Array, k: float, out: Dictionary) -> void:
	var shots := str(_args.get("shots", ""))
	for s: Dictionary in subjects:
		var row := {"slot": s.slot, "under": 0, "inner": 0, "worst": [0, "", "", ""]}
		var frame: Array = SLOT_FRAME.get(s.slot, [2.0, 5.0])
		var worst: Image = null
		for build: Vector2 in builds:
			_apply(s, build, true)
			var covers: Array = []
			var own := _own(s)
			var parts := _own_parts(s)
			for id: String in own:
				var mi := _model.mesh(id)
				if mi != null and mi.visible and mi.mesh != null:
					covers.append(mi)
			for mi: MeshInstance3D in GiantLook.worn_nodes(_model):
				if parts.has(str(mi.get_meta(GiantLook.PART_WORN))):
					covers.append(mi)
			var inner := SkinCover.inner_of(_model, _model.index, covers)
			row.inner = 0
			for id: String in SKIN:
				var mat := _model.mesh(id).material_override as ShaderMaterial
				var b: PackedByteArray = inner.get(id, PackedByteArray())
				var rows := maxi(1, ceili(float(b.size()) / 256.0))
				var bytes := PackedByteArray()
				bytes.resize(256 * rows)
				for v in b.size():
					bytes[v] = 255 * b[v]
					row.inner = int(row.inner) + b[v]
				mat.set_shader_parameter("probe_inner", ImageTexture.create_from_image(Image.create_from_data(256, rows, false,
					Image.FORMAT_R8, bytes)))
				mat.set_shader_parameter("probe_inner_width", 256)
			_skin(true, 0)
			for pose: String in poses:
				_pose(str(POSES[pose][0]), float(POSES[pose][1]))
				for yaw: String in yaws:
					_aim(k, float(frame[0]), float(frame[1]), float(yaw))
					var img := await _shot()
					var n := _green(img)
					out.frames = int(out.frames) + 1
					row.under = int(row.under) + n
					if n > int(row.worst[0]) or worst == null:
						row.worst = [n, pose, "%s:%s" % [build.x, build.y], yaw]
						worst = img
			_skin(false, 0)
			for id: String in SKIN:
				(_model.mesh(id).material_override as ShaderMaterial).set_shader_parameter("probe_inner_width", 0)
		if shots != "" and worst != null:
			DirAccess.make_dir_recursive_absolute(shots)
			worst.save_png(shots.path_join(str(s.id).replace(".", "_") + "_under.png"))
		out.pieces[s.id] = row
		print("ARMOUR_SKIN_ROW %s %s" % [s.id, JSON.stringify(row)])


static func _green(img: Image) -> int:
	var d := img.get_data()
	var step := 4 if img.get_format() == Image.FORMAT_RGBA8 else 3
	var n := 0
	var i := 0
	while i + 2 < d.size():
		if d[i + 1] > 200 and d[i] < 120 and d[i + 2] < 120:
			n += 1
		i += step
	return n


## --stills=<dir>: no measuring, each subject in its look's own colours, `<id>_<pose>_<build>_<yaw>.png` (--dist=<m>
## frames from further away, as the game's camera does: the meshes' LODs as the game picks them; --bare hides the
## piece itself: the skin as it lies under it).
func _stills(subjects: Array, poses: Array, builds: Array, yaws: Array, k: float) -> void:
	var dir := str(_args.stills)
	DirAccess.make_dir_recursive_absolute(dir)
	for s: Dictionary in subjects:
		var frame: Array = SLOT_FRAME.get(s.slot, [2.0, 5.0])
		var dist := float(_args.get("dist", frame[1]))
		for build: Vector2 in builds:
			for pose: String in poses:
				_pose(str(POSES[pose][0]), float(POSES[pose][1]))
				for yaw: String in yaws:
					_aim(k, float(frame[0]), dist, float(yaw))
					_apply(s, build, true)
					if _args.has("bare"):   # the body as it is under the piece, the piece hidden
						_hide_own(s)
					var img := await _shot()
					img.save_png(dir.path_join("%s_%s_%d%d_%s.png" % [str(s.id).trim_prefix("armour.").trim_prefix("garment."),
						pose, int(build.x), int(build.y), yaw]))


## Magenta pixels of `alone` (the silhouette), and among them those green in `whole` but not in `back` (the skin moved
## BAND_M away from the camera): skin in front of the piece by less than BAND_M, through its surface. Skin further in
## front is outside it (a knee over a greave's rim in front of its far wall's inside).
static func _count(alone: Image, whole: Image, back: Image) -> Vector3i:
	var a := alone.get_data()
	var w := whole.get_data()
	var b := back.get_data()
	var step := 4 if alone.get_format() == Image.FORMAT_RGBA8 else 3
	var area := 0
	var skin := 0
	var bare := 0
	var i := 0
	while i + 2 < a.size() and i + 2 < w.size() and i + 2 < b.size():
		if w[i + 1] > 200 and w[i] < 120 and w[i + 2] < 120:
			bare += 1
		if a[i] > 200 and a[i + 2] > 200 and a[i + 1] < 140:
			area += 1
			if w[i + 1] > 200 and w[i] < 120 and w[i + 2] < 120 and not (b[i + 1] > 200 and b[i] < 120 and b[i + 2] < 120):
				skin += 1
		i += step
	return Vector3i(area, skin, bare)


## The materials of the subject's own meshes (index meshes and worn parts), drawn with the probe's copies of their
## shaders (_patched: their glow on their outer side only).
func _own_materials(s: Dictionary) -> Array[ShaderMaterial]:
	var mats: Array[ShaderMaterial] = []
	for id: String in _own(s):
		var mi := _model.mesh(id)
		if mi != null and mi.visible and mi.material_override is ShaderMaterial:
			mats.append(mi.material_override)
	var parts := _own_parts(s)
	for mi: MeshInstance3D in GiantLook.worn_nodes(_model):
		if parts.has(str(mi.get_meta(GiantLook.PART_WORN))) and mi.material_override is ShaderMaterial:
			mats.append(mi.material_override)
	for mat: ShaderMaterial in mats:
		mat.shader = _patched(mat.shader, false)
	return mats


## The subject's own meshes glow magenta (the shaders' `flash`), or stop; `side` keeps one half of the giant.
func _glow(mats: Array[ShaderMaterial], on: bool, side := 0.0) -> void:
	for mat: ShaderMaterial in mats:
		mat.set_shader_parameter("flash", Vector3(3.0, 0.0, 3.0) if on else Vector3.ZERO)
		mat.set_shader_parameter("probe_side", side)


## The shown meshes that are not the subject's own: the body, the eyes, the hair and the look's other clothes.
func _others(s: Dictionary) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var own := _own(s)
	for id: String in _model.index.meshes:
		var mi := _model.mesh(id)
		if mi != null and mi.visible and not own.has(id):
			out.append(mi)
	var parts := _own_parts(s)
	for mi: MeshInstance3D in GiantLook.worn_nodes(_model):
		if mi.visible and not parts.has(str(mi.get_meta(GiantLook.PART_WORN))):
			out.append(mi)
	return out


## The skin pure green in the regions of `mask` (black elsewhere), or as it is.
func _skin(on: bool, mask: int, side := 0.0, back := 0.0) -> void:
	for id: String in SKIN:
		var mat := _model.mesh(id).material_override as ShaderMaterial
		if mat == null:
			continue
		mat.set_shader_parameter("flash", Vector3(0.0, 4.0, 0.0) if on else Vector3.ZERO)
		mat.set_shader_parameter("tint", Vector4(0.0, 0.0, 0.0, 1.0) if on else Vector4(1.0, 1.0, 1.0, 0.0))
		mat.set_shader_parameter("probe_regions", mask if on else 65535)
		mat.set_shader_parameter("probe_side", side)
		mat.set_shader_parameter("probe_back", back)


func _look(s: Dictionary, build: Vector2, base: bool) -> Dictionary:
	var rec: Dictionary = (s.base if base else s.rec).duplicate(true)
	rec.build = {"brawn": build.x, "girth": build.y}
	return Armour.look_of(rec, Armour.empty() if base else s.eq, "")


## The worn parts (their paths) the subject adds to the default look.
func _own_parts(s: Dictionary) -> Dictionary:
	var own := {}
	var plain := {}
	for w: Dictionary in GiantLook.worn_parts(_look(s, Vector2.ZERO, true)):
		plain[str(w.path)] = true
	for w: Dictionary in GiantLook.worn_parts(_look(s, Vector2.ZERO, false)):
		if not plain.has(str(w.path)):
			own[str(w.path)] = true
	return own


## The index meshes the subject adds to the default look.
func _own(s: Dictionary) -> Dictionary:
	var own := {}
	var mine := GiantLook.garment_meshes(_model.index, _look(s, Vector2.ZERO, false))
	var plain := GiantLook.garment_meshes(_model.index, _look(s, Vector2.ZERO, true))
	for m: Variant in mine:
		if not plain.has(m) or (mine[m] as Dictionary).get("dye") != (plain[m] as Dictionary).get("dye"):
			own[str(m)] = true
	for m: Variant in Armour.look_meshes(s.eq):
		own[str(m)] = true
	return own


func _apply(s: Dictionary, build: Vector2, body: bool) -> void:
	GiantLook.apply(_model, _model.index, _look(s, build, false))
	if body:
		for id: String in BODY:
			_model.mesh(id).visible = true
		for mi: MeshInstance3D in GiantLook.worn_nodes(_model):
			mi.visible = true
		return
	var own := _own(s)
	for id: String in _model.index.meshes:
		var mi := _model.mesh(id)
		if mi != null and mi.visible and not own.has(id):
			mi.visible = false
	var parts := _own_parts(s)
	for mi: MeshInstance3D in GiantLook.worn_nodes(_model):
		mi.visible = parts.has(str(mi.get_meta(GiantLook.PART_WORN)))


func _hide_own(s: Dictionary) -> void:
	for id: String in _own(s):
		if _model.mesh(id) != null:
			_model.mesh(id).visible = false
	var parts := _own_parts(s)
	for mi: MeshInstance3D in GiantLook.worn_nodes(_model):
		if parts.has(str(mi.get_meta(GiantLook.PART_WORN))):
			mi.visible = false


func _pose(clip: String, t: float) -> void:
	_player.play(String(SkinnedRig.LIBRARY) + "/" + clip)
	_player.seek(t, true)
	_player.pause()


## The camera `dist` (stage-1 metres) from the point `height` up the giant, `yaw` degrees round him (0: in front;
## he faces -Z), a little above it.
func _aim(k: float, height: float, dist: float, yaw: float) -> void:
	var target := Vector3(0.0, height * k, 0.0)
	var dir := Vector3(0.0, 0.18, -1.0).normalized().rotated(Vector3.UP, deg_to_rad(yaw))
	_cam.position = target + dir * dist * k
	_cam.look_at(target, Vector3.UP)
	_cam.near = 0.05 * k
	_cam.far = 60.0 * k


func _shot() -> Image:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()
