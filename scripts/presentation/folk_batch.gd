class_name FolkBatch
extends Node3D
## LATE2 (docs/systems/LATE2.md): people drawn as crowd instances without being actors - the folk on the late roads
## (RoadLife) and a late Roar Rout's raiders (GiantFeat). One MultiMesh per person role and pose (P59's crowd-pose
## meshes and the role's crowd material, as CrowdRenderer draws a formation) and one per piece of gear and pose, so
## a road's merchants, herders and watchmen cost a few draw calls however many stand there. Each frame its owner calls
## begin(), add() for every person shown and commit(). Presentation only; nothing here is read by the simulation.
## Headless (PersonRig.layers_enabled() off) nothing is instanced: add() only counts.

## Instances added at the last commit (all poses, the bodies only), and per pose (tests, the frame probe).
var count := 0
var pose_counts := {}

var _sets := {}       # set key -> MultiMeshInstance3D
var _batches := {}    # set key -> {"mesh", "material", "n", "xforms", "custom", "gear"}
var _drawn := false
static var _roles := {}   # person role -> {"poses": {pose: Mesh}, "role": asset role, "material", "gear_material", "factions"}
static var _hooked := false


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_drawn = PersonRig.layers_enabled()


## True when people are drawn at all (not headless).
func drawing() -> bool:
	return _drawn


func begin() -> void:
	count = 0
	pose_counts.clear()
	for k: Variant in _batches:
		(_batches[k] as Dictionary).n = 0


## One person of `person_role` ("person_role.villager") in `pose` (hold, advance, flee, brace, corpse) standing at
## `xf` (global, its feet; -Z its front), `height_m` tall, palette row `row`, its band of `faction`, with `gear`.
func add(person_role: String, pose: String, xf: Transform3D, row := 0, height_m := 1.8, faction := "default",
		gear: Array = []) -> void:
	count += 1
	pose_counts[pose] = int(pose_counts.get(pose, 0)) + 1
	if not _drawn:
		return
	var spec := _role(person_role)
	if spec.is_empty():
		return
	var mesh: Mesh = (spec.poses as Dictionary).get(pose)
	if mesh == null:
		return
	var body := xf * Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * (height_m / PersonModel.HEIGHT_M)), Vector3.ZERO)
	var frow := maxi(0, (spec.factions as Array).find(faction))
	var custom := Color(float(row % PersonLook.PALETTE_ROWS), 0.0, float(frow), 0.0)
	_batch("%s|%s|" % [person_role, pose], mesh, spec.material, body, custom, false)
	if pose == "flee" or pose == "corpse":
		return
	for g: Variant in gear:
		var piece := str(g)
		var gmesh := PersonModel.gear_mesh(piece)
		var gxf := CrowdRenderer.gear_transform(str(spec.role), pose, piece)
		if gmesh != null and gxf != Transform3D():
			_batch("%s|%s|%s" % [person_role, pose, piece], gmesh, spec.gear_material, body * gxf, custom, true)


func commit() -> void:
	if not _drawn:
		return
	for key: Variant in _sets:
		if not _batches.has(key) or int((_batches[key] as Dictionary).n) == 0:
			var old: MultiMeshInstance3D = _sets[key]
			old.multimesh.visible_instance_count = 0
			old.visible = false
	for key: Variant in _batches:
		var b: Dictionary = _batches[key]
		var n := int(b.n)
		if n == 0:
			continue
		var mmi: MultiMeshInstance3D = _sets.get(key)
		if mmi == null:
			mmi = _make_set(b.mesh, b.material, bool(b.gear))
			_sets[key] = mmi
		var mm := mmi.multimesh
		if mm.instance_count < n:
			mm.instance_count = maxi(n, 8)
		var xforms: Array = b.xforms
		var custom: Array = b.custom
		for i in n:
			mm.set_instance_transform(i, xforms[i])
			mm.set_instance_custom_data(i, custom[i])
			mm.set_instance_color(i, Color.WHITE)
		mm.visible_instance_count = n
		mmi.visible = true


## Draw calls now (one per set with an instance shown).
func draw_sets() -> int:
	var n := 0
	for s: Variant in _sets.values():
		if (s as MultiMeshInstance3D).visible:
			n += 1
	return n


func _batch(key: String, mesh: Mesh, mat: Material, xf: Transform3D, custom: Color, gear: bool) -> void:
	var b: Dictionary
	if _batches.has(key):
		b = _batches[key]
	else:
		b = {"mesh": mesh, "material": mat, "n": 0, "xforms": [], "custom": [], "gear": gear}
		_batches[key] = b
	var i := int(b.n)
	var xforms: Array = b.xforms
	if i < xforms.size():
		xforms[i] = xf
		(b.custom as Array)[i] = custom
	else:
		xforms.append(xf)
		(b.custom as Array).append(custom)
	b.n = i + 1


func _make_set(mesh: Mesh, material: Material, gear: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 8
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if gear else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mmi)
	return mmi


## The role's pose meshes and materials, looked up once a process ({} when the people's data is missing).
static func _role(person_role: String) -> Dictionary:
	if _roles.has(person_role):
		return _roles[person_role]
	if not _hooked:   # (the cache goes with the tree, as PersonModel's does)
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.root != null:
			_hooked = true
			tree.root.tree_exiting.connect(FolkBatch.drop_caches)
	var ar := PersonLook.asset_role(person_role)
	var r := PersonModel.role_data(ar)
	var out := {}
	if not r.is_empty():
		out = {"poses": r.poses, "role": ar, "material": PersonModel.crowd_material(person_role),
			"gear_material": PersonModel.crowd_material(person_role, true), "factions": PersonLook.factions_of(person_role)}
	_roles[person_role] = out
	return out


static func drop_caches() -> void:
	_roles.clear()
	_hooked = false
