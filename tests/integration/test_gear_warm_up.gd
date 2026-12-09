extends TestSuite
## GEAR1 (docs/PERFORMANCE.md, "The gear's first wear"): three of the ways the giant's gear draws - a worn part of two
## sides (giant_piece), one of one side (giant_piece_one_sided) and an armour set's forged plate (giant_plate) - had
## their programs made in the frame a piece was first put on, in the inventory. GearWarmUp draws one of each behind the
## loading screen (Main.hold_until_drawn: tests/slow/test_loading_warm_up.gd) and the title's warm-up wears the same
## look (GiantPreview.WarmUp). These cases hold every armour piece to the shaders that look warms, and read what the
## warm-ups build. Headless nothing is drawn.

const MODEL := "res://scenes/player/giant_model.tscn"

var _root: Node3D
var _warmed_before := false


func before_each() -> void:
	await super()
	_warmed_before = GearWarmUp.warmed
	GearWarmUp.warmed = false
	PersonRig.enable_for_tests()   # (where the giant draws his model: a display, --skin)


func after_each() -> void:
	PersonRig.reset_for_tests()
	GearWarmUp.warmed = _warmed_before
	if is_instance_valid(_root):
		_root.free()
	_root = null
	await super()


func _index() -> Dictionary:
	if not is_instance_valid(_root):
		_root = (load(MODEL) as PackedScene).instantiate() as Node3D
		add_child(_root)
	var index: Variant = _root.get("index")
	return index if typeof(index) == TYPE_DICTIONARY else {}


## The shaders `look` draws its gear with: each worn part's piece shader, each index mesh's among its garments and
## accessories (paths).
func _gear_shaders(look: Dictionary, index: Dictionary) -> Dictionary:
	var out := {}
	for w: Dictionary in GiantLook.worn_parts(look):
		var res := GiantModel.load_part(str(w.path))
		var mat := GiantLook.piece_material(res.get("mesh") as Mesh) if not res.is_empty() else null
		out[mat.shader.resource_path if mat != null else "(no piece material: %s)" % w.path] = str(w.path)
	var meshes: Dictionary = index.get("meshes", {})
	for id: Variant in look.get("accessories", []):
		var e: Variant = meshes.get(str(id))
		var sh := GiantLook.shader_for(GiantLook.mesh_kind(e)) if typeof(e) == TYPE_DICTIONARY else null
		out[sh.resource_path if sh != null else "(no shader: %s)" % id] = str(id)
	return out


func test_the_warm_look_wears_one_piece_of_each_way_the_gear_draws() -> void:
	var index := _index()
	assert_false(index.is_empty(), "the model carries its index")
	var slots := {}
	for id: String in GearWarmUp.PIECES:
		var rec := Armour.piece(id)
		assert_false(rec.is_empty(), "%s is an armour piece" % id)
		assert_false(slots.has(str(rec.get("slot"))), "%s has a slot of its own (one piece a slot is worn)" % id)
		slots[str(rec.get("slot"))] = id
	var look := GearWarmUp.look()
	var shaders := _gear_shaders(look, index)
	for path: String in [GiantLook.PIECE_SHADER, GiantLook.PIECE_SHADER_ONE_SIDED, GiantLook.PLATE_SHADER.resource_path]:
		assert_true(shaders.has(path), "the warm look draws with %s (%s)" % [path.get_file(), shaders])
	# and it is the default look besides: every garment, the hair and the beard still drawn (the title's warm-up)
	for g: Variant in GiantLook.DEFAULT_LOOK.garments:
		assert_true((look.garments as Array).has(g), "the default look's %s is still worn" % g)
	for key: String in ["hair_mesh", "beard_mesh", "skin_tone"]:
		assert_eq(look[key], GiantLook.DEFAULT_LOOK[key], "and its %s" % key)
	assert_eq(GiantLook.hair_cut(index, look.accessories).size(), 0, "no warm piece cuts the hair (a helm would)")


func test_every_armour_piece_draws_its_gear_with_a_warmed_shader() -> void:
	var index := _index()
	var look := GearWarmUp.look()
	var warm := _gear_shaders(look, index)
	# and the shaders of the look's own garments (the giant draws them as well): the cloth shader, which the charms, the
	# rings and the heart stones draw with
	var meshes: Dictionary = index.get("meshes", {})
	for id: Variant in GiantLook.garment_meshes(index, GiantLook.complete(look)):
		var sh := GiantLook.shader_for(GiantLook.mesh_kind(meshes.get(str(id), {})))
		if sh != null:
			warm[sh.resource_path] = str(id)
	assert_true(warm.has(GiantLook.CLOTH_SHADER.resource_path), "the warm look's garments draw with the cloth shader")
	var rec := Appearance.default_record()
	var seen := 0
	for id: String in GameData.ids_of_type("armour"):
		var worn := Armour.look_of(rec, Armour.equipment_with([id]))
		for path: String in _gear_shaders(worn, index):
			seen += 1
			assert_true(warm.has(path), "%s draws with %s, which the gear's warm-up draws" % [id, path])
	assert_true(seen > 40, "the armour pieces' gear is read (%d)" % seen)


func test_behind_the_loading_screen_it_stands_in_the_giant_once_a_process() -> void:
	var level := Node3D.new()
	add_child(level)
	var cam := Camera3D.new()
	level.add_child(cam)
	cam.position = Vector3(3, 2, 8)
	var w := GearWarmUp.place(cam, level)
	assert_true(w != null, "placed the first time")
	if w == null:
		level.free()
		return
	assert_true(w.get_parent() == level, "under the level, in its lights and fog")
	var ahead := cam.global_position - cam.global_transform.basis.z * GearWarmUp.AHEAD_M
	assert_true(w.global_position.distance_to(ahead) < 0.01, "with no giant: before the camera")
	assert_true(w.model != null and w.model.scale.is_equal_approx(Vector3.ONE * GearWarmUp.SHRINK), "the model shrunk")
	var index: Dictionary = w.model.get("index")
	var worn := GiantLook.worn_nodes(w.model)
	assert_eq(worn.size(), 2, "the two worn parts on its skeleton")
	for mi: MeshInstance3D in worn:
		assert_true(mi.get_active_material(0) is ShaderMaterial, "%s draws with a piece material" % mi.name)
	var plate := GiantLook.mesh_node(w.model, index, "Armour_iron_greaves")
	assert_true(plate != null and plate.visible and plate.mesh != null, "the forged plate shown")
	assert_false(GiantLook.materials(w.model).is_empty(), "the materials built as the player's are")
	GearWarmUp.remove(w)
	assert_true(GearWarmUp.warmed, "the process is warmed")
	assert_true(GearWarmUp.place(cam, level) == null, "and the next load places none")
	level.free()


func test_none_without_a_model_drawn() -> void:
	PersonRig.reset_for_tests()
	var level := Node3D.new()
	add_child(level)
	var cam := Camera3D.new()
	level.add_child(cam)
	if not PersonRig.layers_enabled():
		assert_true(GearWarmUp.place(cam, level) == null, "headless with no rig models: none")
	assert_true(GearWarmUp.place(null, level) == null, "no camera: none")
	assert_true(GearWarmUp.place(cam, null) == null, "no level: none")
	level.free()


func test_the_titles_warm_up_wears_the_gear_too() -> void:
	var warm := GiantPreview.WarmUp.new()
	add_child(warm)
	assert_eq(GiantLook.worn_nodes(warm.model).size(), 2, "the title's warm model wears the two parts")
	var plate := GiantLook.mesh_node(warm.model, warm.model.index, "Armour_iron_greaves")
	assert_true(plate != null and plate.visible, "and the forged plate")
	warm.free()


## The renderer makes a preview's programs for its MSAA: natively the first preview after a warm-up without it made
## its every shader again (a first frame of 2.6 s on a software GPU). The warm-up draws its first studio frame as the
## preview does, its second as the creator's thumbnails do (no MSAA), and the level's light as the preview again.
func test_the_titles_warm_up_draws_with_the_previews_msaa_and_the_thumbnails() -> void:
	var preview := GiantPreview.new()
	assert_eq(preview.viewport.msaa_3d, GiantPreview.viewport_msaa(), "the preview's MSAA")
	assert_eq(GiantPreview.viewport_msaa(), Viewport.MSAA_DISABLED if OS.has_feature("web") else Viewport.MSAA_2X,
		"2x, none on the Web")
	preview.free()
	var warm := GiantPreview.WarmUp.new()
	assert_eq(warm.msaa_3d, GiantPreview.viewport_msaa(), "the warm-up's first frame: the preview's")
	warm.call("_on_drawn")
	assert_eq(warm.msaa_3d, Viewport.MSAA_DISABLED, "its second: the thumbnails' (ThumbnailCache draws without)")
	assert_true(FileAccess.get_file_as_string("res://ui/screens/creator/thumbnail_cache.gd").contains(
		"preview.viewport.msaa_3d = Viewport.MSAA_DISABLED"), "as the thumbnails' preview is set")
	for i in GiantPreview.WarmUp.FRAMES_EACH - 1:
		warm.call("_on_drawn")
	assert_eq(warm.msaa_3d, GiantPreview.viewport_msaa(), "the level's light: the preview's again (the creator's Game view)")
	assert_true(warm.sun.visible and not warm.key.visible, "in the level's light")
	warm.free()
