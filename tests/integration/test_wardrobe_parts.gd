extends TestSuite
## The gear pilot: garments that are pieces of their own (a `part`: a glTF under assets/wardrobe/, made outside the
## kit and fitted to the giant's bones, with its own painted material). Each is flagged armour or npc (never offered by the
## creator or Randomize), names no index mesh, and its file holds one skinned mesh bound to bones the giant has; a
## record that wears one keeps it through sanitize, to_look hands its path and slot on, GiantLook.apply draws it on
## the skeleton once and takes it off again; its covered regions are its data's, with or without the index; and the
## schema refuses a part outside assets/wardrobe/ or a garment that is both an index mesh and a piece. A top's sleeves
## are a second file drawn with the limbs. Every vertex of a piece carries the skin's build weights, region and normal
## (colour and tangent), by which the build sliders move a worn piece's mesh as they move the skin under it; and with
## the model's materials built a piece draws with the piece shader, which RigPaint reaches.

const MODEL := "res://scenes/player/giant_model.tscn"
const PIECES := 27   # cloth 4, leather 5, bone 6, forged armour 5; Orrik's own (npc) 7
const SLEEVED := 6   # the tops whose faces over the arms are a file of their own (part_limbs)

var _root: Node3D


func after_each() -> void:
	if is_instance_valid(_root):
		_root.free()
	_root = null


## The garment options that are pieces of their own, as the set lists them.
static func part_options() -> Array:
	var out: Array = []
	for o: Variant in Appearance.set_record("garment").get("options", []):
		if typeof(o) == TYPE_DICTIONARY and str((o as Dictionary).get("part", "")) != "":
			out.append(o)
	return out


func _model() -> Dictionary:
	_root = (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child(_root)
	var index: Variant = _root.get("index")
	return index if typeof(index) == TYPE_DICTIONARY else {}


func _worn(sk: Skeleton3D) -> Array:
	var out: Array = []
	for c in sk.get_children():
		if c.has_meta(GiantLook.PART_WORN):
			out.append(c)
	return out


func _wearing(items: Dictionary) -> Dictionary:
	var r := Appearance.default_record()
	r.outfit.slots = Appearance.empty_slots()
	for slot: String in items:
		r.outfit.slots[slot]["item"] = str(items[slot])
	return r


func test_every_piece_is_armour_only_and_its_file_is_a_mesh_on_the_giants_bones() -> void:
	var index := _model()
	assert_false(index.is_empty(), "the model carries its index")
	var sk := _root.call("skeleton") as Skeleton3D
	assert_true(sk != null, "the model has its skeleton")
	var parts := part_options()
	assert_eq(parts.size(), PIECES, "the four generated sets' pieces and Orrik's")
	var offered := Appearance.option_ids("garment")
	var seen := {}
	var sleeved := 0
	for g: Dictionary in parts:
		var id := "garment." + str(g.key)
		assert_true(Appearance.is_npc(g), "%s is worn as gear or by its owner only (armour or npc: true)" % id)
		assert_false(offered.has(id), "%s is not offered by the creator" % id)
		assert_eq(str(g.get("mesh", "?")), "", "%s names no index mesh" % id)
		assert_eq(str(g.material), "painted", "%s keeps its own paint (no dye)" % id)
		assert_false((index.get("garments", {}) as Dictionary).has(str(g.key)), "%s is not an index garment" % id)
		var files := [str(g.part)]
		if str(g.get("part_limbs", "")) != "":
			sleeved += 1
			assert_true(str(g.slot) in ["chest", "armour"], "%s: only a top has sleeves" % id)
			files.append(str(g.part_limbs))
		for file: String in files:
			assert_false(seen.has(file), "%s: %s is its own file" % [id, file])
			seen[file] = true
			assert_true(ResourceLoader.exists(file), "%s: %s exists" % [id, file])
			var res := GiantModel.load_part(file)
			assert_true(res.get("mesh") is Mesh and res.get("skin") is Skin, "%s: one skinned mesh" % file)
			if not (res.get("skin") is Skin) or sk == null:
				continue
			var skin := res.skin as Skin
			assert_true(skin.get_bind_count() > 0, "%s is bound to bones" % file)
			var strangers := PackedStringArray()
			for i in skin.get_bind_count():
				var bone := str(skin.get_bind_name(i))
				if bone == "" or sk.find_bone(bone) < 0:
					strangers.append(bone if bone != "" else "#%d" % i)
			assert_eq(strangers, PackedStringArray(), "%s: every bone it is bound to is the giant's" % file)
			_check_build_data(res.mesh as ArrayMesh, skin, file, file != str(g.part))
	assert_eq(sleeved, SLEEVED, "the tops with sleeves of their own")


## A piece's vertices carry the skin's data under them: colour (r the body region, g and b the build weights, 0.5 none)
## and, as the tangent, the skin's normal - a unit line pointing out of his body: away from the bones the vertex hangs
## on (their origins from the skin's bind poses, mixed by the vertex's weights). Not "the piece's own outward side":
## a generated cloth with a lining or deep folds (the hood) has many faces turned toward him, yet its lines are right.
## Sleeves lie over the arms (regions 8 to 10 for most of their vertices).
func _check_build_data(mesh: ArrayMesh, skin: Skin, file: String, sleeves: bool) -> void:
	assert_true(mesh != null, "%s is an imported mesh" % file)
	if mesh == null:
		return
	var fmt: int = mesh.surface_get_format(0)
	assert_true((fmt & Mesh.ARRAY_FORMAT_COLOR) != 0 and (fmt & Mesh.ARRAY_FORMAT_TANGENT) != 0, "%s has colours and tangents" % file)
	assert_true(mesh.surface_get_material(0) is BaseMaterial3D and (mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture != null,
		"%s has its picture" % file)
	if (fmt & Mesh.ARRAY_FORMAT_COLOR) == 0 or (fmt & Mesh.ARRAY_FORMAT_TANGENT) == 0:
		return
	var arr := mesh.surface_get_arrays(0)
	var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var tan: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / maxi(pos.size(), 1)
	var origin: Array[Vector3] = []
	for b in skin.get_bind_count():
		origin.append(skin.get_bind_pose(b).affine_inverse().origin)
	var arms := 0
	var outward := 0
	var bent := 0
	var pushed := 0
	for i in col.size():
		var region := clampi(int(col[i].r * 16.0), 0, 15)
		if region >= 8 and region <= 10:
			arms += 1
		if absf(col[i].g - 0.5) > 0.02 or absf(col[i].b - 0.5) > 0.02:
			pushed += 1
		var t := Vector3(tan[i * 4], tan[i * 4 + 1], tan[i * 4 + 2])
		if absf(t.length() - 1.0) > 0.02:
			bent += 1
		var q := Vector3()
		var ws := 0.0
		for j in per:
			var w := wts[i * per + j]
			var b := bones[i * per + j]
			if w > 0.0 and b >= 0 and b < origin.size():
				q += origin[b] * w
				ws += w
		if ws > 0.0 and t.dot(pos[i] - q / ws) > 0.0:
			outward += 1
	assert_eq(bent, 0, "%s: every push line is a unit vector" % file)
	# (measured 2026-12-07: 91.8 % at the least, on a boot's toe cap; lines at random would give half, flipped ones none)
	assert_true(outward * 100 > col.size() * 85, "%s: the push lines are the skin's normals (%d of %d point away from his bones)" % [file, outward, col.size()])
	if sleeves:
		assert_true(arms * 10 > col.size() * 7, "%s lies over the arms (%d of %d vertices)" % [file, arms, col.size()])
		assert_true(pushed > 0, "%s follows the build" % file)


func test_a_worn_piece_is_drawn_on_the_skeleton_once_and_taken_off_again() -> void:
	var index := _model()
	var sk := _root.call("skeleton") as Skeleton3D
	var r := _wearing({"head": "garment.cloth_hood", "chest": "garment.cloth_tunic", "waist": "garment.belt"})
	var clean: Dictionary = Appearance.sanitize(r).record
	assert_eq([str(clean.outfit.slots.head.item), str(clean.outfit.slots.chest.item)],
		["garment.cloth_hood", "garment.cloth_tunic"], "a record keeps the pieces it wears")
	var look := Appearance.to_look(clean, "")
	var entries := (look.garments as Array).filter(func(g: Dictionary) -> bool: return g.has("part"))
	assert_eq(entries.size(), 2, "the look names both pieces")
	assert_eq([str(entries[0].slot), str(entries[1].slot)], ["head", "chest"], "each with its slot")
	assert_eq(GiantLook.worn_parts(look), [
		{"path": "res://assets/wardrobe/cloth_hood.glb", "layer": 3, "over": 2},
		{"path": "res://assets/wardrobe/cloth_tunic.glb", "layer": 2, "over": 0},
		{"path": "res://assets/wardrobe/cloth_tunic_limbs.glb", "layer": 1, "over": 0}],
		"the pieces to draw, on their slots' layers, the tunic's sleeves with the limbs, the hood over other pieces")
	GiantLook.apply(_root, index, look)
	assert_eq(GiantLook.validate(_root, index, look), PackedStringArray(), "the look applies cleanly")
	var nodes := _worn(sk)
	assert_eq(nodes.size(), 3, "one node a piece under the skeleton")
	assert_eq(GiantLook.worn_nodes(_root).size(), 3, "worn_nodes lists them")
	for n: MeshInstance3D in nodes:
		assert_true(n.mesh != null and n.skin != null, "%s has its mesh and skin" % n.name)
		assert_eq(n.skeleton, NodePath(".."), "%s follows the giant's skeleton" % n.name)
		assert_true(n.mesh.surface_get_material(0) != null and n.material_override == null,
			"%s keeps its file's material while the model's materials are not built" % n.name)
	assert_eq((nodes[0] as MeshInstance3D).layers, 4, "the hood on the head's layer")
	assert_eq((nodes[1] as MeshInstance3D).layers, 2, "the tunic on the torso's")
	assert_eq((nodes[2] as MeshInstance3D).layers, 1, "its sleeves on the limbs'")
	assert_true(GiantLook.mesh_node(_root, index, str(index.garments["belt"][0])).visible, "the kit's belt is worn with them")
	GiantLook.apply(_root, index, look)
	assert_eq(_worn(sk), nodes, "applied again: the same nodes")
	var bare := Appearance.to_look(_wearing({"chest": "garment.cloth_tunic"}), "")
	GiantLook.apply(_root, index, bare)
	var left := _worn(sk)
	assert_eq(left.size(), 2, "the hood is taken off")
	assert_eq(str((left[0] as Node).get_meta(GiantLook.PART_WORN)), "res://assets/wardrobe/cloth_tunic.glb", "the tunic stays")
	GiantLook.apply(_root, index, Appearance.to_look(Appearance.default_record(), ""))
	assert_eq(_worn(sk).size(), 0, "the default look wears none")
	assert_eq(GiantLook.worn_parts(Appearance.to_look(Appearance.default_record(), "")), [], "nor names any")


## With the model's materials built a worn piece draws with the piece shader on its own picture: one material a node,
## one-sided where its file's is (plate), kept through a change of build, and it is among the materials RigPaint
## paints. Taken off, its material goes with it.
func test_a_worn_piece_draws_with_the_piece_shader() -> void:
	var index := _model()
	GiantLook.build_materials(_root, index, "web")
	var own := GiantLook.materials(_root).size()
	var r := _wearing({"chest": "garment.cloth_tunic", "armour": "garment.forged_cuirass", "feet": "garment.forged_boots"})
	var look := Appearance.to_look(r, "")
	GiantLook.apply(_root, index, look)
	var nodes := GiantLook.worn_nodes(_root)
	assert_eq(nodes.size(), 5, "tunic and sleeves, cuirass and its shoulders, boots")
	var seen := {}
	for n in nodes:
		var mat := n.material_override as ShaderMaterial
		assert_true(mat != null, "%s has its piece material" % n.name)
		if mat == null:
			continue
		assert_false(seen.has(mat), "%s: a material of its own" % n.name)
		seen[mat] = true
		var plate := str(n.name).contains("forged")
		assert_eq(mat.shader.resource_path, GiantLook.PIECE_SHADER_ONE_SIDED if plate else GiantLook.PIECE_SHADER,
			"%s: %s" % [n.name, "one-sided plate" if plate else "cloth drawn on both sides"])
		assert_eq(mat.get_shader_parameter("albedo_tex"), (n.mesh.surface_get_material(0) as BaseMaterial3D).albedo_texture,
			"%s draws its file's picture" % n.name)
		assert_true(GiantLook.materials(_root).has(mat), "%s is painted with the giant (tint, flash)" % n.name)
		var declared := {}
		for u: Dictionary in mat.shader.get_shader_uniform_list():
			declared[str(u.name)] = true
		for u: String in GiantLook.PAINT_UNIFORMS + ["albedo_tex", "roughness"]:
			assert_true(declared.has(u), "%s: the piece shader declares %s" % [n.name, u])
	assert_eq(GiantLook.materials(_root).size(), own + 5, "the index meshes' materials and the five pieces'")
	var first := nodes[0].material_override
	r.build = {"brawn": 0.5, "girth": -1.0}
	GiantLook.apply(_root, index, Appearance.to_look(r, ""))
	assert_eq(GiantLook.worn_nodes(_root), nodes, "another build: the same nodes")
	assert_true(is_same(nodes[0].material_override, first), "and the same material on the built mesh")
	GiantLook.apply(_root, index, Appearance.to_look(Appearance.default_record(), ""))
	assert_eq(GiantLook.materials(_root).size(), own, "taken off: only the index meshes' materials")


## Pieces put on after the giant wore none draw with the very Shaders of before (kept for the session), so their first
## frame makes no program again (a Shader went with its last material: 0.7-1.5 s each time on a software GPU).
func test_pieces_put_on_again_draw_with_the_same_shaders() -> void:
	var index := _model()
	GiantLook.build_materials(_root, index, "web")
	var first := _piece_shaders_worn(index)
	assert_eq(first.size(), 2, "cloth and plate: the piece shader and its one-sided twin")
	assert_eq(GiantLook.worn_nodes(_root).size(), 0, "then all taken off")
	assert_eq(_piece_shaders_worn(index), first, "put on again: the same two Shader objects")


## Wears a tunic and a cuirass, reads their shaders (path -> instance id), and takes them off again.
func _piece_shaders_worn(index: Dictionary) -> Dictionary:
	GiantLook.apply(_root, index, Appearance.to_look(_wearing({"chest": "garment.cloth_tunic",
		"armour": "garment.forged_cuirass"}), ""))
	var out := {}
	for n in GiantLook.worn_nodes(_root):
		var sh := (n.material_override as ShaderMaterial).shader
		out[sh.resource_path] = sh.get_instance_id()
	GiantLook.apply(_root, index, Appearance.to_look(Appearance.default_record(), ""))
	return out


## The build sliders move a worn piece as they move the skin under it: at no build a piece draws its file's own mesh;
## at a build a copy whose every vertex stands along its push line (the tangent array) by its build weights (colour g
## and b) times the sliders times the index's build_max_m - and a piece of a slot that lies over other pieces (the
## boots, over trousers) a share of that further out, whichever way the build pushes - nothing else of the mesh
## changed and the file's mesh left as it was; the same build again makes no new mesh, and no build gives the file's
## mesh back.
func test_a_worn_piece_follows_the_build() -> void:
	var index := _model()
	var build_max := float(index.get("build_max_m", 0.0))
	assert_true(build_max > 0.0, "the index gives the build's largest push")
	var r := _wearing({"chest": "garment.cloth_tunic", "feet": "garment.forged_boots"})
	GiantLook.apply(_root, index, Appearance.to_look(r, ""))
	var nodes := GiantLook.worn_nodes(_root)
	assert_eq(nodes.size(), 3, "tunic, its sleeves, boots")
	var files: Array[ArrayMesh] = []
	var rest: Array[PackedVector3Array] = []
	for n in nodes:
		var file := GiantModel.load_part(str(n.get_meta(GiantLook.PART_WORN))).mesh as ArrayMesh
		assert_true(is_same(n.mesh, file), "%s: at no build its file's own mesh" % n.name)
		files.append(file)
		rest.append(file.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	r.build = {"brawn": 0.5, "girth": -1.0}
	GiantLook.apply(_root, index, Appearance.to_look(r, ""))
	var push := Vector2(0.5, -1.0) * build_max
	var lifts: Array[float] = [0.0, 0.0, GiantLook.PART_OVER_LIFT * float(int(GiantLook.PART_OVER["feet"]))]
	assert_true(lifts[2] > 0.0, "boots lie over other pieces")
	var built: Array[Mesh] = []
	for i in nodes.size():
		var n := nodes[i]
		built.append(n.mesh)
		assert_false(is_same(n.mesh, files[i]), "%s: at a build a mesh of its own" % n.name)
		var a := files[i].surface_get_arrays(0)
		var b := n.mesh.surface_get_arrays(0)
		assert_eq(a[Mesh.ARRAY_VERTEX], rest[i], "%s: the file's mesh is left as it was" % n.name)
		var now: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var tan: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		assert_eq(now.size(), rest[i].size(), "%s: as many vertices" % n.name)
		if now.size() != rest[i].size():
			continue
		var off := 0
		var moved := 0
		for v in now.size():
			var amount := (Vector2(col[v].g, col[v].b) * 2.0 - Vector2.ONE).dot(push)
			amount += lifts[i] * absf(amount)
			if now[v].distance_to(rest[i][v] + Vector3(tan[v * 4], tan[v * 4 + 1], tan[v * 4 + 2]) * amount) > 0.00002:
				off += 1
			if now[v].distance_to(rest[i][v]) > 0.002:
				moved += 1
		assert_eq(off, 0, "%s: every vertex stands along its push line by its build weights" % n.name)
		assert_true(moved * 10 > now.size(), "%s: the build moves it (%d of %d vertices by over 2 mm)" % [n.name, moved, now.size()])
		for what: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
			assert_eq(b[what], a[what], "%s: array %d is the file's" % [n.name, what])
		assert_true(is_same(n.mesh.surface_get_material(0), files[i].surface_get_material(0)), "%s: the file's material" % n.name)
	GiantLook.apply(_root, index, Appearance.to_look(r, ""))
	for i in nodes.size():
		assert_true(is_same(nodes[i].mesh, built[i]), "%s: the same build again makes no new mesh" % nodes[i].name)
	r.build = {"brawn": 0.0, "girth": 0.0}
	GiantLook.apply(_root, index, Appearance.to_look(r, ""))
	for i in nodes.size():
		assert_true(is_same(nodes[i].mesh, files[i]), "%s: no build gives its file's mesh back" % nodes[i].name)


func test_a_pieces_covered_regions_are_its_datas_with_or_without_the_index() -> void:
	var index := _model()
	for g: Dictionary in part_options():
		var r := _wearing({str(g.slot): "garment." + str(g.key)})
		var want := PackedStringArray()
		for region: String in Appearance.DESIGN_REGIONS:
			if (g.get("covers", []) as Array).has(region):
				want.append(region)
		assert_eq(Appearance.covered_regions(r), want, "%s: its data's regions" % g.key)
		assert_eq(Appearance.covered_regions(r, index), want, "%s: the same with the index" % g.key)
	var both := _wearing({"chest": "garment.cloth_tunic", "cape": "garment.cape"})
	assert_eq(Appearance.covered_regions(both, index), Appearance.covered_regions(both), "a piece worn with a kit garment")


func test_the_schema_holds_a_piece_to_the_wardrobe_folder() -> void:
	var rec: Dictionary = GameData.get_record("appearance_set.garment").duplicate(true)
	assert_eq("\n".join(DataValidator.validate_record(rec, "test.json").errors), "", "the shipped set passes")
	var at := -1
	for i in (rec.options as Array).size():
		if str(rec.options[i].get("key", "")) == "cloth_tunic":
			at = i
	assert_true(at >= 0, "the tunic is in the set")
	var out: Dictionary = rec.duplicate(true)
	out.options[at]["part"] = "res://assets/giant/cloth_tunic.glb"
	assert_true("\n".join(DataValidator.validate_record(out, "test.json").errors).contains("assets/wardrobe"),
		"a piece outside assets/wardrobe/ is refused")
	var two: Dictionary = rec.duplicate(true)
	two.options[at]["mesh"] = "tunic"
	assert_true("\n".join(DataValidator.validate_record(two, "test.json").errors).contains("not both"),
		"an index mesh and a piece at once is refused")
	var none: Dictionary = rec.duplicate(true)
	(none.options[at] as Dictionary).erase("part")
	assert_true("\n".join(DataValidator.validate_record(none, "test.json").errors).contains("names its giant index mesh"),
		"without its piece an empty mesh is refused as before")
