extends TestSuite
## The titans' look: a titan's own generated body (tools/titans/fit_body.py's file, read by TitanBody) worn on the
## skeleton he already has. The Stormcaller himself wears stormcaller_own.glb under storm_body.gdshader, his plates
## cut out of that skin as meshes of their own (they crack, break off and leave bare skin), what else the body wears
## in itself kept for the rules and not drawn, and his charge reaching the new materials; with
## wear_own_body off he is the modelled Stormcaller as before; the titans built on his model do not wear his body (the
## Cinder Titan wears his own, the Hollow Titan none). Every such body carries the rest coordinate (a second UV set)
## and the vertex colour its shader reads, its skin names only bones the skeleton has, and it moves with the clips.

var _made: Array = []


func after_each() -> void:
	for n: Node in _made:
		if is_instance_valid(n):
			n.free()
	_made.clear()


func _build(m: StormcallerModel, own := true) -> StormcallerModel:
	m.wear_own_body = own
	add_child(m)
	_made.append(m)
	return m


func _has(mesh: Mesh, format: int) -> bool:
	return mesh is ArrayMesh and (mesh as ArrayMesh).get_surface_count() > 0 and ((mesh as ArrayMesh).surface_get_format(0) & format) != 0


func test_titan_body_reads_nothing_from_a_missing_file() -> void:
	var m := _build(StormcallerModel.new(), false)
	assert_eq(TitanBody.read("res://assets/creatures/no_such_titan.glb", m.skeleton), {}, "a missing file reads as nothing")
	assert_eq(TitanBody.read(StormcallerModel.OWN_SCENE, null), {}, "and so does a missing skeleton")
	assert_true(TitanBody.named_skin(null, m.skeleton) == null, "no mesh, no skin")


func test_the_stormcaller_wears_his_own_body() -> void:
	if not ResourceLoader.exists(StormcallerModel.OWN_SCENE):
		assert_true(true, "the Stormcaller's own body is not in this checkout: he wears the modelled one")
		return
	var m := _build(StormcallerModel.new())
	assert_true(m.own_body, "he wears his own body")
	assert_true(m.body_material != null and m.body_material.shader == load(StormcallerModel.OWN_SHADER), "under storm_body")
	assert_true(m.body.material_override == m.body_material, "the body draws with it")
	assert_true(_has(m.body.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "the body carries the rest coordinate (UV2)")
	assert_true(_has(m.body.mesh, Mesh.ARRAY_FORMAT_COLOR), "and the vertex colour the shader reads")
	assert_true(_has(m.body.mesh, Mesh.ARRAY_FORMAT_BONES), "and it is skinned")
	assert_eq(m.body.skeleton, NodePath(".."), "on his skeleton")
	for i in m.body.skin.get_bind_count():
		assert_true(m.skeleton.find_bone(str(m.body.skin.get_bind_name(i))) >= 0, "bind %d names a bone he has" % i)
	# what the body wears in itself stays for the rules and is not drawn - unless it is cut out of the skin as a
	# mesh of its own (the test below); the rod is
	for n: String in StormcallerModel.WORN_IN_OWN_BODY:
		var mi := m.piece(n)
		assert_true(mi != null, "%s is still his" % n)
		if mi != null:
			if m.cut_plates.has(n):
				assert_true(mi.layers != 0, "%s, cut out of his skin, is drawn" % n)
			else:
				assert_eq(mi.layers, 0, "%s is not drawn" % n)
			assert_true(mi.visible, "%s is still whole for the rules" % n)
	assert_true(m.piece("rod") != null and m.piece("rod").layers != 0, "the storm-rod is drawn")
	assert_eq(Array(m.plate_names()), StormcallerModel.PLATES, "his plates are the same eight")
	# the charge reaches the new materials
	m.set_charge(0.75)
	assert_near(float(m.body_material.get_shader_parameter(&"charge")), 0.75, 1e-6, "the body takes his charge")
	if m.own_head != null:
		assert_true(m.head_material != null and m.own_head.material_override == m.head_material, "his own head has its material")
		assert_near(float(m.head_material.get_shader_parameter(&"charge")), 0.75, 1e-6, "the head takes his charge")
		assert_eq(m.own_head.skeleton, NodePath(".."), "the head is on his skeleton")
		assert_true(_has(m.own_head.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "the head carries the rest coordinate")
		assert_true(_has(m.own_head.mesh, Mesh.ARRAY_FORMAT_COLOR), "and the vertex colour that says where its paint may burn (eyes, crown)")
		assert_near(float(m.head_material.get_shader_parameter(&"paint_glow")), 1.0, 1e-6, "the head's paint is lit there")
		for i in m.own_head.skin.get_bind_count():
			assert_true(m.skeleton.find_bone(str(m.own_head.skin.get_bind_name(i))) >= 0, "the head's bind %d names a bone he has" % i)
	# and it moves with the clips: the skeleton is the one the clips pose
	m.pose("walk", 0.4 * m.clip_length("walk"))
	assert_eq(m.clip, "walk", "he walks")
	assert_eq(m.clips().size(), 17, "his seventeen clips")


## His plates are cut out of the generated skin (tools/titans/plates.py): each a mesh of its own in the modelled
## plate's place - so it cracks, and is hidden when the fight breaks it, and the rig drops a copy of it - with the
## bare skin that was under it waiting unseen.
func test_his_plates_are_cut_out_of_his_skin() -> void:
	if not ResourceLoader.exists(StormcallerModel.OWN_SCENE):
		assert_true(true, "the Stormcaller's own body is not in this checkout")
		return
	var m := _build(StormcallerModel.new())
	assert_eq(m.cut_plates.size(), StormcallerModel.PLATES.size(), "all eight of his plates are cut out of the skin")
	var plate_shader: Shader = load(StormcallerModel.OWN_PLATE_SHADER)
	m.set_charge(0.5)
	for n: String in m.cut_plates:
		var mi := m.piece(n)
		assert_true(n in StormcallerModel.PLATES, "%s is one of his plates" % n)
		assert_true(_has(mi.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "%s carries the rest coordinate (its cracks lie in it)" % n)
		assert_true(_has(mi.mesh, Mesh.ARRAY_FORMAT_BONES), "%s is skinned" % n)
		assert_eq(mi.skeleton, NodePath(".."), "%s is on his skeleton" % n)
		var mat := m.plate_materials.get(n) as ShaderMaterial
		assert_true(mat != null and mat.shader == plate_shader and mi.material_override == mat, "%s draws with the plate shader, a material of its own" % n)
		assert_near(float(mat.get_shader_parameter(&"charge")), 0.5, 1e-6, "%s takes his charge" % n)
		# it cracks
		m.set_plate_crack(n, StormcallerModel.CRACKED)
		assert_near(float(mat.get_shader_parameter(&"crack")), StormcallerModel.CRACKED, 1e-6, "%s shows its crack" % n)
		m.set_plate_crack(n, 0.0)
		# and breaks: the plate goes, the skin under it shows
		var under := m.unders.get(n) as MeshInstance3D
		assert_true(under != null, "%s has skin under it" % n)
		if under == null:
			continue
		assert_false(under.visible, "which is unseen while %s holds" % n)
		assert_true(under.material_override == m.body_material, "and is painted as his bare skin")
		assert_eq(under.skeleton, NodePath(".."), "and is on his skeleton")
		assert_true(_has(under.mesh, Mesh.ARRAY_FORMAT_COLOR), "its tint is on its vertices")
		m.set_plate_visible(n, false)
		assert_true(not mi.visible and under.visible, "%s broken: gone, the skin shown" % n)
		assert_false(m.plate_visible(n), "and the model says so")
		m.set_plate_visible(n, true)
		assert_true(mi.visible and not under.visible, "%s back: whole again" % n)
	# the crown is cut from the head's mesh: it wears the head's picture and lights as the head does
	if m.cut_plates.has("crown") and m.head_material != null:
		var crown := m.plate_materials["crown"] as ShaderMaterial
		assert_true(crown.get_shader_parameter(&"albedo_tex") == m.head_material.get_shader_parameter(&"albedo_tex"), "the crown wears the head's picture")
		assert_near(float(crown.get_shader_parameter(&"paint_glow")), 1.0, 1e-6, "and its points burn as the eyes do")
	# a fallen plate is a copy of the piece's mesh under the piece's material (StormcallerRig._drop): both are there
	for n: String in m.cut_plates:
		assert_true(m.piece(n).mesh != null and m.piece(n).mesh.get_aabb().size.length() > 0.5, "%s has a body to fall" % n)


func test_the_modelled_stormcaller_is_kept_when_asked() -> void:
	var m := _build(StormcallerModel.new(), false)
	assert_false(m.own_body, "wear_own_body off: the modelled body")
	assert_true(m.body_material != null and m.body_material.shader == load(PersonModel.PERSON_SHADER), "under the person shader")
	assert_true(m.own_head == null and m.head_material == null, "no head of his own")
	for n: String in StormcallerModel.PLATES + StormcallerModel.GEAR:
		assert_true(m.piece(n) != null and m.piece(n).layers != 0, "%s is drawn" % n)


func test_the_titans_built_on_him_keep_their_own_bodies() -> void:
	var cinder := _build(CinderModel.new()) as CinderModel
	if ResourceLoader.exists(CinderModel.BODY_SCENE):
		assert_true(cinder.own_body, "the Cinder Titan wears his own body")
		assert_true(cinder.body_material.shader == load(CinderModel.BODY_SHADER), "under cinder_body, not storm_body")
		assert_true(_has(cinder.body.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "his body carries the rest coordinate (the cracks' net lies in it)")
		assert_true(cinder.own_head == null or _has(cinder.own_head.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "and so does his head")
	else:
		assert_false(cinder.own_body, "without his file he is the burned Stormcaller")
	var hollow := _build(HollowModel.new()) as HollowModel
	assert_false(hollow.own_body, "the Hollow Titan does not wear the Stormcaller's body")
	assert_false(hollow.body.visible, "there is nothing inside the armour")
	assert_true(hollow.body_material == null or hollow.body_material.shader != load(StormcallerModel.OWN_SHADER), "nor his shader")


func test_the_shaders_lay_their_patterns_in_the_rest_coordinate() -> void:
	# (a skinned mesh's VERTEX is already posed in this renderer: a pattern laid in it slides over a moving limb)
	# (the Stormcaller's body and his cut plates share one include: the code is there)
	var shared := StormcallerModel.OWN_SHADER.replace(".gdshader", ".gdshaderinc")
	for path: String in [StormcallerModel.OWN_SHADER, StormcallerModel.OWN_PLATE_SHADER]:
		assert_true((load(path) as Shader).code.contains(shared.get_file()), "%s is the shared storm body" % path.get_file())
	assert_true((load(StormcallerModel.OWN_PLATE_SHADER) as Shader).code.contains("cull_disabled"), "a plate's shell is drawn on both faces")
	for path: String in [CinderModel.BODY_SHADER, shared]:
		var res: Resource = load(path)
		var code: String = (res as ShaderInclude).code if res is ShaderInclude else (res as Shader).code
		assert_true(code.contains("UV2"), "%s reads the rest coordinate" % path.get_file())
		assert_false(code.contains("= VERTEX"), "%s keeps nothing of VERTEX as a rest position" % path.get_file())
