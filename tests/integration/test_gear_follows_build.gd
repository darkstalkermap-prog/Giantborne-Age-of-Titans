extends TestSuite
## The build sliders move the kit's rings and plate armour as they move the skin under them (2026-12-07). Their push
## runs along the skin's rest normal stored on each vertex (a ring's tangents, a plate's UV2), which the vertex shader of a
## skinned mesh cannot draw under the Compatibility renderer (VERTEX arrives posed; TANGENT as one constant for the
## whole mesh), so GiantLook.apply moves a copy of the mesh on the CPU and the shader pushes nothing: every vertex of a
## plate stands along its decoded UV2 normal by its build weights times the push (and the lift over a skirt for the
## tassets), every vertex of a ring along its tangent by that and its layering push; the file's mesh is left as it was,
## the same push again makes no new mesh, no push gives the file's mesh back, and a part let go is kept as its file's.

const MODEL := "res://scenes/player/giant_model.tscn"
const PLATES := ["Armour_iron_breastplate", "Armour_hollow_vambraces", "Armour_cinder_greaves", "Armour_bastion_tassets"]
const RINGS := ["Accessory_iron_arm_ring", "Armour_frost_heart"]
const TOLERANCE := 0.00002

var _root: Node3D


func after_each() -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = null


func _model() -> Dictionary:
	_root = (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child(_root)
	var index: Dictionary = _root.get("index")
	GiantLook.build_materials(_root, index, "web")
	return index


func _look(build: Vector2) -> Dictionary:
	var l: Dictionary = GiantLook.DEFAULT_LOOK.duplicate(true)
	l.garments = [{"mesh": "tunic", "dye": Color(0.4, 0.3, 0.2), "kind": "cloth"}]   # (a skirt: the tassets stand off it)
	l.accessories = PLATES + RINGS
	l.build = build
	return l


func _file(index: Dictionary, id: String) -> ArrayMesh:
	return GiantModel.load_part(str(index.meshes[id].part_path)).mesh as ArrayMesh


func test_plates_and_rings_are_moved_on_the_cpu_and_their_shaders_push_nothing() -> void:
	var index := _model()
	var build_max := float(index.get("build_max_m", 0.0))
	assert_true(build_max > 0.0, "the index gives the build's largest push")
	for id: String in PLATES + RINGS:
		assert_true(index.meshes.has(id), "%s is in the index" % id)
	assert_true(bool(index.meshes["Accessory_iron_arm_ring"].get("push_tangent", false)), "the arm ring pushes along its tangents")
	GiantLook.apply(_root, index, _look(Vector2.ZERO))
	var files := {}
	var rest := {}
	for id: String in PLATES + RINGS:
		var mi := GiantLook.mesh_node(_root, index, id)
		assert_true(mi != null and mi.visible, "%s shows" % id)
		files[id] = _file(index, id)
		rest[id] = (files[id] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		assert_true(is_same(GiantLook.gear_base(mi), files[id]), "%s: its node knows its file's mesh" % id)
		if id in PLATES and id != "Armour_bastion_tassets":
			assert_true(is_same(mi.mesh, files[id]), "%s: at no build its file's own mesh" % id)
	# over the tunic the tassets stand off it and the rings are pushed out at any build
	for id: String in RINGS + ["Armour_bastion_tassets"]:
		assert_false(is_same(GiantLook.mesh_node(_root, index, id).mesh, files[id]), "%s over a tunic draws a moved copy" % id)

	var build := Vector2(0.5, -1.0)
	var l := _look(build)
	GiantLook.apply(_root, index, l)
	var push := build * build_max
	var shown := GiantLook._with(GiantLook.garment_meshes(index, GiantLook.complete(l)), l.accessories)
	var pushes := GiantLook.garment_push_m(index, shown)
	assert_true(pushes.has("Accessory_iron_arm_ring"), "the arm ring is pushed out over the tunic (%s)" % [pushes.keys()])
	var knots := GiantLook._push_knots(index)
	var y_norm := GiantLook._push_y_norm(index)
	var built := {}
	for id: String in PLATES + RINGS:
		var mi := GiantLook.mesh_node(_root, index, id)
		var plate := id in PLATES
		var file: ArrayMesh = files[id]
		built[id] = mi.mesh
		assert_false(is_same(mi.mesh, file), "%s: at a build a mesh of its own" % id)
		assert_true(is_same(GiantLook.gear_base(mi), file), "%s: its node knows its file's mesh" % id)
		var a := file.surface_get_arrays(0)
		var b := mi.mesh.surface_get_arrays(0)
		assert_eq(a[Mesh.ARRAY_VERTEX], rest[id], "%s: the file's mesh is left as it was" % id)
		var was: PackedVector3Array = rest[id]
		var now: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
		assert_eq(now.size(), was.size(), "%s: as many vertices" % id)
		if now.size() != was.size():
			continue
		var lift := GiantLook.PLATE_SKIRT_LIFT_M if id == "Armour_bastion_tassets" else 0.0
		var ring_push := PackedFloat32Array(pushes.get(id, GiantLook.ZERO_PUSH))
		var uv2: Variant = a[Mesh.ARRAY_TEX_UV2]
		var tan: Variant = a[Mesh.ARRAY_TANGENT]
		var off := 0
		var moved := 0
		for v in now.size():
			var line: Vector3
			var amount := (Vector2(col[v].g, col[v].b) * 2.0 - Vector2.ONE).dot(push)
			if plate:
				var e := Vector2((uv2 as PackedVector2Array)[v].x, 1.0 - (uv2 as PackedVector2Array)[v].y) * 2.0 - Vector2.ONE
				line = GiantLook._octa_decode(e)
				amount += lift
			else:
				var t: PackedFloat32Array = tan
				line = Vector3(t[v * 4], t[v * 4 + 1], t[v * 4 + 2])
				var y := (uv2 as PackedVector2Array)[v].x * y_norm if uv2 != null else 0.0
				amount += col[v].a * GiantLook._knot_push(ring_push, knots, y)
			if now[v].distance_to(was[v] + line * amount) > TOLERANCE:
				off += 1
			if now[v].distance_to(was[v]) > 0.002:
				moved += 1
		assert_eq(off, 0, "%s: every vertex stands along the skin's rest normal by its push" % id)
		assert_true(moved * 10 > now.size(), "%s: the build moves it (%d of %d vertices by over 2 mm)" % [id, moved, now.size()])
		for what: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2,
				Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
			assert_eq(b[what], a[what], "%s: array %d is the file's" % [id, what])
		assert_true(is_same(mi.mesh.surface_get_material(0), file.surface_get_material(0)), "%s: the file's material" % id)
		var mat := mi.material_override as ShaderMaterial
		assert_true(mat != null, "%s draws with its own material" % id)
		if mat != null:
			assert_eq(mat.get_shader_parameter("build"), Vector2.ZERO, "%s: its shader pushes no build" % id)
			if plate:
				assert_eq(float(mat.get_shader_parameter("lift_m")), 0.0, "%s: nor a lift" % id)
			else:
				assert_false(bool(mat.get_shader_parameter("pushed")), "%s: nor a layering push" % id)
	# the skin and a plain garment still push in their shaders
	assert_eq(GiantLook.mesh_node(_root, index, "Body_Torso").material_override.get_shader_parameter("build"), build,
		"the skin's shader takes the build")
	GiantLook.apply(_root, index, l)
	for id: String in PLATES + RINGS:
		assert_true(is_same(GiantLook.mesh_node(_root, index, id).mesh, built[id]), "%s: the same build again makes no new mesh" % id)
	var bare := _look(Vector2.ZERO)
	bare.garments = []
	GiantLook.apply(_root, index, bare)
	for id: String in PLATES + RINGS:
		assert_true(is_same(GiantLook.mesh_node(_root, index, id).mesh, files[id]),
			"%s: no build and nothing under it gives its file's mesh back" % id)


func test_a_moved_part_let_go_is_kept_as_its_files_mesh() -> void:
	var index := _model()
	GiantLook.apply(_root, index, _look(Vector2(-1.0, 1.0)))
	var mi := GiantLook.mesh_node(_root, index, "Armour_iron_breastplate")
	var file := _file(index, "Armour_iron_breastplate")
	assert_false(is_same(mi.mesh, file), "at a build the breastplate draws a moved copy")
	var l := _look(Vector2(-1.0, 1.0))
	l.accessories = []
	GiantLook.apply(_root, index, l)
	assert_true(mi.mesh == null, "taken off, the part's mesh is let go")
	assert_false(mi.has_meta(GiantLook.GEAR_BUILT), "and the moved copy forgotten")
	assert_true(is_same(GiantModel.load_part(str(index.meshes["Armour_iron_breastplate"].part_path)).mesh, file),
		"the part's file's mesh is what the model keeps")
	GiantLook.apply(_root, index, _look(Vector2(-1.0, 1.0)))
	assert_false(is_same(mi.mesh, file), "put on again at the build, a moved copy again")
	assert_true(is_same(GiantLook.gear_base(mi), file), "of the file's mesh")
