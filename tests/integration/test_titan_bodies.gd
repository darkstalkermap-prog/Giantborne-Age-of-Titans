extends TestSuite
## The titans' look: a titan's own generated body (tools/titans/fit_body.py's file, read by TitanBody) worn on the
## skeleton he already has. The Stormcaller himself wears stormcaller_own.glb under storm_body.gdshader, with the
## plates the body wears in itself kept for the rules and not drawn, and his charge reaching the new materials; with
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
	# what the body wears in itself stays for the rules and is not drawn; the rod is
	for n: String in StormcallerModel.WORN_IN_OWN_BODY:
		var mi := m.piece(n)
		assert_true(mi != null, "%s is still his" % n)
		if mi != null:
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
	for path: String in [CinderModel.BODY_SHADER, StormcallerModel.OWN_SHADER]:
		var code := (load(path) as Shader).code
		assert_true(code.contains("UV2"), "%s reads the rest coordinate" % path.get_file())
		assert_false(code.contains("= VERTEX"), "%s keeps nothing of VERTEX as a rest position" % path.get_file())
