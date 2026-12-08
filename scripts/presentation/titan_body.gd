class_name TitanBody
extends RefCounted
## A titan's own body (the titans' look, 2026-12): the meshes of a file made by tools/titans/fit_body.py - a generated
## body, its head, and the titan's own plates, either cut out of the generated skin (tools/titans/plates.py: each with
## an `under_<plate>` mesh, the bare skin seen once it breaks; `under_<plate>_of_head` when it was cut from the head's
## mesh) or the modelled ones moved out onto the broader body - read so that a model can put them on the skeleton it
## already has. The file carries the same bones by name and no clips: every mesh is bound to the
## model's skeleton by those names, so his clips, his plates' rules and his hit shapes stay as they were.
## CinderModel and StormcallerModel wear theirs through this.

## The titans' shaders, kept for the session (kept_shader). A Shader is freed with the last material that drew with
## it, so a titan built after the last one was freed - the next of his kind, or the same one met again - loaded it
## anew: a new Shader is new GL programs, made again in his first frame in view (1.7-3.6 s each time on a software GPU
## without a shader cache; on the Web, which keeps no program binaries, a fresh compile). Kept here, each is made once
## a session (TitanWarmUp makes them before he is seen); the look is the same.
static var _kept_shaders := {}


## The shader at `path`, loaded once a session and kept (see _kept_shaders).
static func kept_shader(path: String) -> Shader:
	var s := _kept_shaders.get(path) as Shader
	if s == null:
		s = load(path) as Shader
		if s != null:
			_kept_shaders[path] = s
	return s


## The meshes of `scene_path` for `skeleton`: {"meshes": {node name: [Mesh, Skin]}, "head_shift": Vector3 (how far
## the new head sits from the old one, model space, the rest pose; zero without one)}. Empty - with a warning when it
## is the file's fault - when the file is missing or a mesh names a bone the skeleton lacks.
static func read(scene_path: String, skeleton: Skeleton3D) -> Dictionary:
	if skeleton == null or not ResourceLoader.exists(scene_path):
		return {}
	var packed := load(scene_path) as PackedScene
	if packed == null:
		return {}
	var scene := packed.instantiate()
	var meshes := {}
	var head_shift := Vector3.ZERO
	var shift_node := scene.find_child("head_shift", true, false) as Node3D
	if shift_node != null:
		head_shift = shift_node.position
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var skin := named_skin(mi, skeleton, scene_path)
		if skin == null:
			scene.free()
			return {}
		meshes[str(mi.name)] = [mi.mesh, skin]
	scene.free()
	return {"meshes": meshes, "head_shift": head_shift}


## A mesh's skin with its binds named for `skeleton`'s bones; null (and a warning naming `label`) if it has no skin
## or names a bone the skeleton lacks.
static func named_skin(src: MeshInstance3D, skeleton: Skeleton3D, label := "") -> Skin:
	if src == null or src.skin == null or src.mesh == null or skeleton == null:
		return null
	var from := src.get_node_or_null(src.skeleton) as Skeleton3D
	var skin := Skin.new()
	for i in src.skin.get_bind_count():
		var bone := str(src.skin.get_bind_name(i))
		if bone == "" and from != null and src.skin.get_bind_bone(i) >= 0:
			bone = from.get_bone_name(src.skin.get_bind_bone(i))
		if skeleton.find_bone(bone) < 0:
			push_warning("TitanBody: %s has a bone this skeleton lacks (%s)" % [label, bone])
			return null
		skin.add_named_bind(bone, src.skin.get_bind_pose(i))
	return skin


## True when one of read()'s meshes is cut out of the generated skin (tools/titans/plates.py) and not a modelled plate
## moved out onto it: only the generated skin carries the rest coordinate (a second UV set).
static func is_cut(pair: Array) -> bool:
	var mesh := pair[0] as ArrayMesh if pair.size() > 0 else null
	return mesh != null and mesh.get_surface_count() > 0 and (mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2) != 0


## Puts one of read()'s meshes on `target`, a MeshInstance3D under `skeleton`; with no target a new one named
## `node_name` is added to the skeleton. Returns the node.
static func put(skeleton: Skeleton3D, target: MeshInstance3D, pair: Array, node_name := "") -> MeshInstance3D:
	if target == null:
		target = MeshInstance3D.new()
		target.name = node_name
		skeleton.add_child(target)
	target.mesh = pair[0]
	target.skin = pair[1]
	# (a MeshInstance3D made in code has no skeleton path: it would stand still in the rest pose while the body moves)
	target.skeleton = NodePath("..")
	return target
