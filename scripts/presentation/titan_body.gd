class_name TitanBody
extends RefCounted
## A titan's own body (the titans' look, 2026-12): the meshes of a file made by tools/titans/fit_body.py - a generated
## body, its head, and the titan's own plates moved out onto the broader body - read so that a model can put them on
## the skeleton it already has. The file carries the same bones by name and no clips: every mesh is bound to the
## model's skeleton by those names, so his clips, his plates' rules and his hit shapes stay as they were.
## CinderModel and StormcallerModel wear theirs through this.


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
