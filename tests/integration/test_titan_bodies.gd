extends TestSuite
## The titans' look: a titan's own generated body (tools/titans/fit_body.py's file, read by TitanBody) worn on the
## skeleton he already has. The Stormcaller himself wears stormcaller_own.glb under storm_body.gdshader, his plates
## cut out of that skin as meshes of their own (they crack, break off and leave bare skin), what else the body wears
## in itself kept for the rules and not drawn, and his charge reaching the new materials; with
## wear_own_body off he is the modelled Stormcaller as before; the titans built on his model do not wear his body (the
## Cinder Titan wears his own, the Hollow Titan none: he is an empty harness, and wears his own generated HARNESS,
## cut into the rigid pieces the model made in code). The Bastion Titan, the Frostbound Titan, the Rootwarden and the
## Ogre King (his trophies cut from the skin), Stoneback and the Worldbreaker (on his 53 bones, his heart under his own
## breaststone) wear their own on their own skeletons, the Stormcaller's way. Every such
## body carries the rest coordinate (a second UV set)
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


## The Cinder Titan's plates are cut out of his own skin too (tools/titans/plates.py): his six slabs from the body and
## the crown's horns from his head, each drawn in place of the modelled piece - so it cracks open onto his fire, and is
## hidden when the fight breaks it, and the rig drops a copy of it - with the bare crust that was under it waiting unseen.
func test_the_cinder_titans_plates_are_cut_out_of_his_skin() -> void:
	if not ResourceLoader.exists(CinderModel.BODY_SCENE):
		assert_true(true, "the Cinder Titan's own body is not in this checkout")
		return
	var m := _build(CinderModel.new()) as CinderModel
	assert_eq(m.cut_plates.size(), CinderModel.SLABS.size() + 1, "his six slabs and the horns are cut out of his skin")
	var plate_shader: Shader = load(CinderModel.BODY_PLATE_SHADER)
	assert_true(plate_shader.code.contains("cull_disabled"), "a plate's shell is drawn on both faces")
	m.set_heat(0.5)
	for n: String in m.cut_plates:
		var mi := m.piece(n)
		assert_true(n in m.plate_names(), "%s is one of his plates" % n)
		assert_true(mi != null and mi.layers != 0, "%s is drawn" % n)
		if mi == null:
			continue
		assert_true(_has(mi.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "%s carries the rest coordinate (its cracks lie in it)" % n)
		assert_true(_has(mi.mesh, Mesh.ARRAY_FORMAT_BONES), "%s is skinned" % n)
		assert_eq(mi.skeleton, NodePath(".."), "%s is on his skeleton" % n)
		var mat := m.plate_materials.get(n) as ShaderMaterial
		assert_true(mat != null and mat.shader == plate_shader and mi.material_override == mat, "%s draws with the plate shader, a material of its own" % n)
		if mat == null:
			continue
		assert_near(float(mat.get_shader_parameter(&"heat")), 0.5, 1e-6, "%s takes his heat" % n)
		m.set_plate_crack(n, StormcallerModel.CRACKED)
		assert_near(float(mat.get_shader_parameter(&"crack")), StormcallerModel.CRACKED, 1e-6, "%s shows its crack" % n)
		m.set_plate_crack(n, 0.0)
		var under := m.unders.get(n) as MeshInstance3D
		assert_true(under != null, "%s has crust under it" % n)
		if under == null:
			continue
		assert_false(under.visible, "which is unseen while %s holds" % n)
		assert_true(under.material_override == m.bare_material, "and is drawn as bare crust")
		assert_eq(under.skeleton, NodePath(".."), "and is on his skeleton")
		m.set_plate_visible(n, false)
		assert_true(not mi.visible and under.visible, "%s broken: gone, the crust shown" % n)
		m.set_plate_visible(n, true)
		assert_true(mi.visible and not under.visible, "%s back: whole again" % n)
	assert_near(float(m.bare_material.get_shader_parameter(&"bare")), 1.0, 1e-6, "the bare crust is the hot, freshly cracked one")
	assert_near(float(m.bare_material.get_shader_parameter(&"heat")), 0.5, 1e-6, "and takes his heat")
	# the horns are his own head's, not slag made in code, and fall from where his head is
	assert_false(m.attachments.has("horns"), "no slag horns are made over his own")
	if m.cut_plates.has("horns"):
		var head := m.bone_position("head")
		assert_true(m.piece_centre("horns").y > head.y, "the horns fall from above his head")
		assert_true(m.plate_materials["horns"].get_shader_parameter(&"albedo_tex") == m.head_material.get_shader_parameter(&"albedo_tex"), "and wear the head's picture")


## The Hollow Titan's own harness: the suit of armour generated from the owner's sheet, cut into the very pieces the
## model makes in code (tools/titans/pieces.py), each a rigid mesh in that piece's node - so every plate still
## cracks, breaks off and falls, and the death throws them all - in the suit's painted picture; the helm, cut from a
## bust of its own, in that bust's. All of it or none: wear_own_body off and he is the harness made in code.
func test_the_hollow_titan_wears_his_own_harness() -> void:
	if not ResourceLoader.exists(HollowModel.HARNESS_SCENE):
		assert_true(true, "the Hollow Titan's own harness is not in this checkout: he wears the one made in code")
		return
	var made := _build(HollowModel.new(), false) as HollowModel
	var m := _build(HollowModel.new()) as HollowModel
	assert_false(made.own_harness, "wear_own_body off: the harness made in code")
	assert_true(made.harness_material == null and made.mantle_material == null, "which has none of the new materials")
	assert_true(m.own_harness, "he wears his own harness")
	assert_false(m.own_body, "it is no body of skin")
	assert_false(m.body.visible, "and there is nothing inside it")
	assert_eq(m.pieces.keys(), made.pieces.keys(), "the same pieces by name, in the same order")
	assert_eq(Array(m.plate_names()), Array(made.plate_names()), "and the same plates that break")
	assert_eq(m.mail.keys(), made.mail.keys(), "the same mail under them")
	assert_true(m.triangle_count > 20000 and m.triangle_count < 60000, "his triangles (%d)" % m.triangle_count)
	var shader: Shader = load(HollowModel.HARNESS_SHADER)
	var paint: Texture2D = load(HollowModel.HARNESS_ALBEDO)
	m.pose("idle", 0.0)
	made.pose("idle", 0.0)
	for n: String in made.pieces:
		var old := made.piece(n)
		var mi := m.piece(n)
		assert_true(mi != null and mi.mesh != null, "%s is his" % n)
		if mi == null or mi.mesh == null:
			continue
		if n in HollowModel.HARNESS_KEPT:
			assert_true(mi.material_override != m.harness_material, "%s is made in code whatever he wears" % n)
			continue
		assert_true(_has(mi.mesh, Mesh.ARRAY_FORMAT_TEX_UV), "%s has the picture's layout" % n)
		assert_true(mi.skin == null, "%s is rigid: it rides its node, no skin bends it" % n)
		assert_eq(m.gear_bone(n), made.gear_bone(n), "%s rides the same bone" % n)
		if n in HollowModel.HARNESS_ON_BONE:
			assert_true(mi.get_parent() is BoneAttachment3D, "%s rides its bone, not the joint's follower" % n)
		else:
			assert_eq(mi.get_parent() is BoneAttachment3D, old.get_parent() is BoneAttachment3D, "%s hangs as the made one does" % n)
		# it stands where the made piece stands: the same part of him (a wrong transform throws it far off)
		var apart := (m.piece_centre(n) - m.global_position).distance_to(made.piece_centre(n) - made.global_position)
		# (his own mantle hangs to his ankles, the made one to his knees: its middle is lower)
		assert_true(apart < (12.0 if n == "mantle" else 7.0), "%s is where that piece belongs (%.1f m from the made one's middle)" % [n, apart])
		var mat := mi.material_override as ShaderMaterial
		assert_true(mat != null, "%s has a shader material" % n)
		if mat == null:
			continue
		if n == "mantle":
			assert_true(mat == m.mantle_material and mat.shader == load(HollowModel.HARNESS_CLOTH_SHADER), "the mantle is cloth")
			assert_true(float(mat.get_shader_parameter(&"top_y")) > float(mat.get_shader_parameter(&"hem_y")) + 5.0, "hung from its own top to its own hem")
			var sway := mi.get_node_or_null("MantleSway") as MantleSway
			assert_true(sway == null or sway.material == mat, "and swung by the same MantleSway")
			continue
		assert_true(mat.shader == shader, "%s draws with the harness shader" % n)
		if n in HollowModel.PLATE_PIECES:
			assert_true(mat != m.harness_material and m.plate_materials.get(n) == mat, "%s, a plate, has a material of its own" % n)
			m.set_plate_crack(n, 0.6)
			assert_near(float(mat.get_shader_parameter(&"crack")), 0.6, 1e-6, "%s shows its crack" % n)
			var shared: Variant = m.harness_material.get_shader_parameter(&"crack")
			assert_true(shared == null or float(shared) == 0.0, "and the rest of the harness does not")
			m.set_plate_crack(n, 0.0)
			m.set_plate_visible(n, false)
			assert_false(mi.visible, "%s breaks off" % n)
			m.set_plate_visible(n, true)
			assert_true(mi.visible, "and comes back")
		else:
			assert_true(mat == m.harness_material, "%s shares the harness's material" % n)
		var wears: Texture2D = mat.get_shader_parameter(&"albedo_tex")
		if n == "helm" and ResourceLoader.exists(HollowModel.HARNESS_HELM_ALBEDO):
			assert_true(wears == load(HollowModel.HARNESS_HELM_ALBEDO), "the helm wears its own bust's picture")
		else:
			assert_true(wears == paint, "%s wears the suit's picture" % n)
	# his echo and his life reach the new materials, the plates' too
	m.set_resonance(0.7)
	m.set_life(0.4)
	assert_near(float(m.harness_material.get_shader_parameter(&"resonance")), 0.7, 1e-6, "the harness takes his echo")
	assert_near(float((m.plate_materials["helm"] as ShaderMaterial).get_shader_parameter(&"life")), 0.4, 1e-6, "a plate takes his life")
	# and he moves with his clips as before
	m.pose("walk", 0.4 * m.clip_length("walk"))
	assert_eq(m.clip, "walk", "he walks")
	assert_eq(m.clips().size(), made.clips().size(), "the same clips")


## The Bastion Titan's own body: generated from the owner's sheet and worn on his own skeleton as the Stormcaller
## wears his - under the same shader, dry - with his stone and iron cut out of the skin as his plates (the battlement,
## the portcullis, the tower-cap, the harness over his old wound, the shin plates). His wall-shield and the gate's
## bar stay the modelled ones, in his hands; the shield comes with the body's file, moved off his broader body.
func test_the_bastion_titan_wears_his_own_body() -> void:
	if not ResourceLoader.exists(BastionModel.OWN_SCENE):
		assert_true(true, "the Bastion Titan's own body is not in this checkout: he wears the modelled one")
		return
	var made := BastionModel.new()
	made.wear_own_body = false
	add_child(made)
	_made.append(made)
	assert_false(made.own_body, "wear_own_body off: the modelled body")
	assert_true(made.body_material.shader == load(PersonModel.PERSON_SHADER), "under the person shader")
	assert_true(made.cut_plates.is_empty() and made.unders.is_empty() and made.own_head == null, "nothing of the generated body")
	for n: String in BastionModel.WORN_IN_OWN_BODY:
		assert_true(made.piece(n) != null and made.piece(n).layers != 0, "the modelled %s is drawn" % n)
	var m := BastionModel.new()
	add_child(m)
	_made.append(m)
	assert_true(m.own_body, "he wears his own body")
	assert_true(m.body_material != null and m.body_material.shader == load(BastionModel.OWN_SHADER), "under the titans' body shader")
	assert_true(m.body.material_override == m.body_material, "the body draws with it")
	assert_near(float(m.body_material.get_shader_parameter(&"storm_light")), 0.0, 1e-6, "nothing of him is the storm's")
	assert_near(float(m.body_material.get_shader_parameter(&"wet")), 0.0, 1e-6, "and he is dry")
	for format: int in [Mesh.ARRAY_FORMAT_TEX_UV2, Mesh.ARRAY_FORMAT_COLOR, Mesh.ARRAY_FORMAT_BONES]:
		assert_true(_has(m.body.mesh, format), "the body carries what the shader and the skeleton need (%d)" % format)
	assert_eq(m.body.skeleton, NodePath(".."), "on his skeleton")
	for i in m.body.skin.get_bind_count():
		assert_true(m.skeleton.find_bone(str(m.body.skin.get_bind_name(i))) >= 0, "bind %d names a bone he has" % i)
	assert_eq(Array(m.plate_names()), Array(made.plate_names()), "his plates are the same seven")
	# what the body wears in itself is cut out of its skin and drawn, or kept for the rules and not drawn
	for n: String in BastionModel.WORN_IN_OWN_BODY:
		var mi := m.piece(n)
		assert_true(mi != null and mi.visible, "%s is still his, whole for the rules" % n)
		if mi != null:
			assert_eq(mi.layers != 0, m.cut_plates.has(n), "%s is drawn only if it is cut out of his skin" % n)
	# every plate but the shield is cut out of the skin (the tower-cap with his head: only when the file has one)
	var plate_shader: Shader = load(BastionModel.OWN_PLATE_SHADER)
	for n: String in BastionModel.PLATES:
		if n == "shield" or (n == "helm" and m.own_head == null):
			continue
		assert_true(m.cut_plates.has(n), "%s is cut out of his skin" % n)
		if not m.cut_plates.has(n):
			continue
		var mi := m.piece(n)
		assert_true(_has(mi.mesh, Mesh.ARRAY_FORMAT_TEX_UV2) and _has(mi.mesh, Mesh.ARRAY_FORMAT_BONES), "%s: the rest coordinate, a skin" % n)
		assert_eq(mi.skeleton, NodePath(".."), "%s is on his skeleton" % n)
		var mat := m.plate_materials.get(n) as ShaderMaterial
		assert_true(mat != null and mat.shader == plate_shader and mi.material_override == mat, "%s: the plate shader, a material of its own" % n)
		m.set_plate_crack(n, BastionModel.CRACKED)
		assert_near(float(mat.get_shader_parameter(&"crack")), BastionModel.CRACKED, 1e-6, "%s shows its crack" % n)
		m.set_plate_crack(n, 0.0)
		var under := m.unders.get(n) as MeshInstance3D
		assert_true(under != null and not under.visible, "%s has skin under it, unseen while it holds" % n)
		if under == null:
			continue
		assert_eq(under.skeleton, NodePath(".."), "which is on his skeleton")
		m.set_plate_visible(n, false)
		assert_true(not mi.visible and under.visible and not m.plate_visible(n), "%s broken: gone, the skin shown" % n)
		m.set_plate_visible(n, true)
		assert_true(mi.visible and not under.visible, "%s back: whole again" % n)
		assert_true(mi.mesh.get_aabb().size.length() > 0.5, "%s has a body to fall" % n)
	# the shield and the bar are the modelled ones, drawn, in the stone's and the oak's materials
	for n: String in ["shield", "bar"]:
		assert_true(m.piece(n) != null and m.piece(n).layers != 0 and m.piece(n).visible, "his %s is drawn" % n)
		assert_true(_has(m.piece(n).mesh, Mesh.ARRAY_FORMAT_BONES), "and skinned")
	assert_false(m.cut_plates.has("shield"), "the shield is no part of his skin")
	assert_true(m.piece("shield").material_override == m.plate_materials["shield"], "it keeps its stone and its cracks")
	assert_true((m.plate_materials["shield"] as ShaderMaterial).shader == load(BastionModel.SHADER), "under the stone shader")
	# (the body's file brings the shield moved off his broader body: no nearer his middle than the modelled one)
	var out_new := (m.piece("shield").mesh.get_aabb().get_center() * Vector3(1, 0, 1)).length()
	var out_old := (made.piece("shield").mesh.get_aabb().get_center() * Vector3(1, 0, 1)).length()
	assert_true(out_new >= out_old - 0.01, "the shield stands off him (%.2f against %.2f m)" % [out_new, out_old])
	if m.own_head != null:
		assert_true(m.head_material != null and m.own_head.material_override == m.head_material, "his own head has its material")
		assert_eq(m.own_head.skeleton, NodePath(".."), "the head is on his skeleton")
		assert_true(_has(m.own_head.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "the head carries the rest coordinate")
		assert_near(float(m.head_material.get_shader_parameter(&"storm_light")), 0.0, 1e-6, "no storm in his eyes")
	# and he moves with his own clips
	m.pose("walk", 0.4 * m.clip_length("walk"))
	assert_eq(m.clip, "walk", "he walks")
	assert_eq(m.clips().size(), made.clips().size(), "the same clips")


## The Frostbound Titan's own body: generated from the owner's sheet and worn on his own skeleton as the Stormcaller
## wears his - under the same shader, its rain's sheen his ice's - with all his ice cut out of the skin as his plates:
## the shoulders' ice, the serac on his back, the heart-ice (lit, pulsing), the wrapped shins, the cairn-crown (from
## his head's mesh) and the ice fist - the sheet's ice over forearm and fist, one block on the forearm, with a bare
## arm and the rig's hand under it.
func test_the_frostbound_titan_wears_his_own_body() -> void:
	if not ResourceLoader.exists(FrostboundModel.OWN_SCENE):
		assert_true(true, "the Frostbound Titan's own body is not in this checkout: he wears the modelled one")
		return
	var made := FrostboundModel.new()
	made.wear_own_body = false
	add_child(made)
	_made.append(made)
	assert_false(made.own_body, "wear_own_body off: the modelled body")
	assert_true(made.cut_plates.is_empty() and made.unders.is_empty() and made.own_head == null and not made.own_fist, "nothing of the generated body")
	for n: String in FrostboundModel.WORN_IN_OWN_BODY:
		assert_true(made.piece(n) != null and made.piece(n).layers != 0, "the modelled %s is drawn" % n)
	assert_true(made.piece("gauntlet").material_override == made.plate_materials["gauntlet"], "the modelled fist in the ice's material")
	assert_true((made.plate_materials["gauntlet"] as ShaderMaterial).shader == load(FrostboundModel.SHADER), "under the ice shader")
	var m := FrostboundModel.new()
	add_child(m)
	_made.append(m)
	assert_true(m.own_body, "he wears his own body")
	assert_true(m.body_material != null and m.body_material.shader == load(FrostboundModel.OWN_SHADER), "under the titans' body shader")
	assert_true(m.body.material_override == m.body_material, "the body draws with it")
	assert_near(float(m.body_material.get_shader_parameter(&"storm_light")), 0.0, 1e-6, "nothing of his skin is lit")
	assert_true(float(m.body_material.get_shader_parameter(&"wet")) > 0.5, "the sheen of ice is on him")
	for format: int in [Mesh.ARRAY_FORMAT_TEX_UV2, Mesh.ARRAY_FORMAT_COLOR, Mesh.ARRAY_FORMAT_BONES]:
		assert_true(_has(m.body.mesh, format), "the body carries what the shader and the skeleton need (%d)" % format)
	assert_eq(m.body.skeleton, NodePath(".."), "on his skeleton")
	for i in m.body.skin.get_bind_count():
		assert_true(m.skeleton.find_bone(str(m.body.skin.get_bind_name(i))) >= 0, "bind %d names a bone he has" % i)
	assert_eq(Array(m.plate_names()), Array(made.plate_names()), "his plates are the same eight")
	# what the body wears in itself is cut out of its skin and drawn, or kept for the rules and not drawn
	for n: String in FrostboundModel.WORN_IN_OWN_BODY:
		var mi := m.piece(n)
		assert_true(mi != null and mi.visible, "%s is still his, whole for the rules" % n)
		if mi != null:
			assert_eq(mi.layers != 0, m.cut_plates.has(n), "%s is drawn only if it is cut out of his skin" % n)
	# every plate is cut out of the skin (the cairn-crown with his head: only when the file has one)
	var plate_shader: Shader = load(FrostboundModel.OWN_PLATE_SHADER)
	for n: String in FrostboundModel.PLATES:
		if n == "crown" and m.own_head == null:
			continue
		assert_true(m.cut_plates.has(n), "%s is cut out of his skin" % n)
		if not m.cut_plates.has(n):
			continue
		var mi := m.piece(n)
		assert_true(mi.layers != 0 and mi.visible, "%s is drawn" % n)
		assert_true(_has(mi.mesh, Mesh.ARRAY_FORMAT_TEX_UV2) and _has(mi.mesh, Mesh.ARRAY_FORMAT_BONES), "%s: the rest coordinate, a skin" % n)
		assert_eq(mi.skeleton, NodePath(".."), "%s is on his skeleton" % n)
		var mat := m.plate_materials.get(n) as ShaderMaterial
		assert_true(mat != null and mat.shader == plate_shader and mi.material_override == mat, "%s: the plate shader, a material of its own" % n)
		m.set_plate_crack(n, FrostboundModel.CRACKED)
		assert_near(float(mat.get_shader_parameter(&"crack")), FrostboundModel.CRACKED, 1e-6, "%s shows its crack" % n)
		m.set_plate_crack(n, 0.0)
		var under := m.unders.get(n) as MeshInstance3D
		assert_true(under != null and not under.visible, "%s has skin under it, unseen while it holds" % n)
		if under == null:
			continue
		assert_eq(under.skeleton, NodePath(".."), "which is on his skeleton")
		m.set_plate_visible(n, false)
		assert_true(not mi.visible and under.visible and not m.plate_visible(n), "%s broken: gone, the skin shown" % n)
		m.set_plate_visible(n, true)
		assert_true(mi.visible and not under.visible, "%s back: whole again" % n)
		assert_true(mi.mesh.get_aabb().size.length() > 0.5, "%s has a body to fall" % n)
	# the heart-ice is lit, and brighter with his pulse
	var heart := m.plate_materials.get("heart") as ShaderMaterial
	if heart != null and m.cut_plates.has("heart"):
		assert_near(float(heart.get_shader_parameter(&"plate_light")), 1.0, 1e-6, "the heart-ice is lit through")
		m.set_heart_pulse(0.7)
		assert_near(float(heart.get_shader_parameter(&"charge")), 0.7, 1e-6, "and pulses")
		m.set_heart_pulse(0.0)
	# the ice fist is the sheet's: one block on his forearm, its middle past the wrist, a bare hand under it
	if m.cut_plates.has("gauntlet"):
		assert_true(m.own_fist, "his own fist is found")
		m.pose("idle", 0.0)
		var wrist := m.bone_position("hand_r")
		var elbow := m.bone_position("lowerarm_r")
		var c := m.fist_centre()
		assert_true((c - elbow).length() > (wrist - elbow).length(), "the fist is past his wrist")
		assert_true((c - wrist).length() < 5.0, "and at his hand (%.1f m from the wrist)" % (c - wrist).length())
		# (it rides the forearm: where the forearm has not moved, a turn of the wrist does not move it)
		var fore := m.skeleton.find_bone("lowerarm_r")
		var hand := m.skeleton.find_bone("hand_r")
		var before := m.skeleton.get_bone_global_pose(fore)
		m.skeleton.set_bone_pose_rotation(hand, m.skeleton.get_bone_pose_rotation(hand) * Quaternion(Vector3.RIGHT, 0.6))
		assert_true(m.skeleton.get_bone_global_pose(fore).is_equal_approx(before), "(the forearm is where it was)")
		assert_true(m.fist_centre().is_equal_approx(c), "the block does not bend at the wrist")
		m.pose("idle", 0.0)
		var bare := m.unders.get("gauntlet") as MeshInstance3D
		assert_true(bare != null and bare.mesh.get_aabb().size.length() > 3.0, "a bare arm and hand wait under it")
	if m.own_head != null:
		assert_true(m.head_material != null and m.own_head.material_override == m.head_material, "his own head has its material")
		assert_eq(m.own_head.skeleton, NodePath(".."), "the head is on his skeleton")
		assert_true(_has(m.own_head.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "the head carries the rest coordinate")
		assert_near(float(m.head_material.get_shader_parameter(&"paint_glow")), 1.0, 1e-6, "his eyes burn cold")
	# and he moves with his own clips
	m.pose("walk", 0.4 * m.clip_length("walk"))
	assert_eq(m.clip, "walk", "he walks")
	assert_eq(m.clips().size(), made.clips().size(), "the same clips")


## The Rootwarden's own body: generated from the owner's sheet and worn on his own skeleton under the same shader, dry.
## His left arm is the sheet's bundle of roots, carried by his left hand (the modelled roots and antlers are not drawn);
## his seven bark plates are cut out of the skin, and the bare skin under each is put in the plate's sapwood node and
## drawn as sapwood - glowing, charring when seared - while a plate regrows over its wound as before.
func test_the_rootwarden_wears_his_own_body() -> void:
	if not ResourceLoader.exists(RootwardenModel.OWN_SCENE):
		assert_true(true, "the Rootwarden's own body is not in this checkout: he wears the modelled one")
		return
	var made := RootwardenModel.new()
	made.wear_own_body = false
	add_child(made)
	_made.append(made)
	assert_false(made.own_body, "wear_own_body off: the modelled body")
	assert_true(made.cut_plates.is_empty() and made.own_head == null, "nothing of the generated body")
	for n: String in RootwardenModel.WORN_IN_OWN_BODY:
		assert_true(made.piece(n) == null or made.piece(n).layers != 0, "the modelled %s is drawn" % n)
	var m := RootwardenModel.new()
	add_child(m)
	_made.append(m)
	assert_true(m.own_body, "he wears his own body")
	assert_true(m.body_material != null and m.body_material.shader == load(RootwardenModel.OWN_SHADER), "under the titans' body shader")
	assert_true(m.body.material_override == m.body_material, "the body draws with it")
	assert_near(float(m.body_material.get_shader_parameter(&"storm_light")), 0.0, 1e-6, "nothing of his skin is the storm's")
	var body_sap: Variant = m.body_material.get_shader_parameter(&"sap")
	assert_true(body_sap == null or is_zero_approx(float(body_sap)), "his bark is not sapwood (the shader's default)")
	for format: int in [Mesh.ARRAY_FORMAT_TEX_UV2, Mesh.ARRAY_FORMAT_COLOR, Mesh.ARRAY_FORMAT_BONES]:
		assert_true(_has(m.body.mesh, format), "the body carries what the shader and the skeleton need (%d)" % format)
	assert_eq(m.body.skeleton, NodePath(".."), "on his skeleton")
	var bound := {}
	for i in m.body.skin.get_bind_count():
		bound[str(m.body.skin.get_bind_name(i))] = true
		assert_true(m.skeleton.find_bone(str(m.body.skin.get_bind_name(i))) >= 0, "bind %d names a bone he has" % i)
	assert_true(bound.has("hand_l"), "his left hand carries the root-arm")
	assert_eq(Array(m.plate_names()), Array(made.plate_names()), "his plates are the same seven")
	for n: String in RootwardenModel.WORN_IN_OWN_BODY:
		var mi := m.piece(n)
		if mi == null:
			continue
		assert_true(mi.visible, "%s is still his, whole for the rules" % n)
		assert_eq(mi.layers != 0, m.cut_plates.has(n), "%s is drawn only if it is cut out of his skin" % n)
	var plate_shader: Shader = load(RootwardenModel.OWN_PLATE_SHADER)
	for n: String in RootwardenModel.PLATES:
		assert_true(m.cut_plates.has(n), "%s is cut out of his skin" % n)
		if not m.cut_plates.has(n):
			continue
		var mi := m.piece(n)
		assert_true(mi.layers != 0 and mi.visible, "%s is drawn" % n)
		assert_true(_has(mi.mesh, Mesh.ARRAY_FORMAT_TEX_UV2) and _has(mi.mesh, Mesh.ARRAY_FORMAT_BONES), "%s: the rest coordinate, a skin" % n)
		assert_eq(mi.skeleton, NodePath(".."), "%s is on his skeleton" % n)
		var mat := m.plate_materials.get(n) as ShaderMaterial
		assert_true(mat != null and mat.shader == plate_shader and mi.material_override == mat, "%s: the plate shader, a material of its own" % n)
		m.set_plate_crack(n, RootwardenModel.CRACKED)
		assert_near(float(mat.get_shader_parameter(&"crack")), RootwardenModel.CRACKED, 1e-6, "%s shows its crack" % n)
		m.set_plate_crack(n, 0.0)
		m.set_plate_grow(n, 0.4)
		assert_near(float(mat.get_shader_parameter(&"grow")), 0.4, 1e-6, "%s regrows" % n)
		m.set_plate_grow(n, 1.0)
		var sap := m.piece("sap_" + n)
		assert_true(sap != null and not sap.visible and sap.layers != 0, "%s has its sapwood under it, unseen while it holds" % n)
		if sap == null:
			continue
		assert_eq(sap.skeleton, NodePath(".."), "which is on his skeleton")
		assert_true(_has(sap.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "the bare skin under %s is his own" % n)
		var wood := m.sap_materials.get("sap_" + n) as ShaderMaterial
		assert_true(wood != null and sap.material_override == wood, "the sapwood has a material of its own")
		assert_near(float(wood.get_shader_parameter(&"sap")), 1.0, 1e-6, "drawn as sapwood")
		m.set_plate_visible(n, false)
		assert_true(not mi.visible and sap.visible and m.sap_visible(n), "%s broken: gone, the sapwood shown" % n)
		m.set_sap_char(n, 1.0)
		assert_near(float(wood.get_shader_parameter(&"charred")), 1.0, 1e-6, "%s's sapwood chars" % n)
		m.set_sap_char(n, 0.0)
		m.set_plate_visible(n, true)
		assert_true(mi.visible and not sap.visible, "%s back: whole again" % n)
		assert_true(mi.mesh.get_aabb().size.length() > 0.5, "%s has a body to fall" % n)
	if m.own_head != null:
		assert_true(m.head_material != null and m.own_head.material_override == m.head_material, "his own head has its material")
		assert_eq(m.own_head.skeleton, NodePath(".."), "the head is on his skeleton")
		assert_true(_has(m.own_head.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "the head carries the rest coordinate")
	# and he moves with his own clips
	m.pose("lash", 0.5 * m.clip_length("lash"))
	assert_eq(m.clip, "lash", "he lashes")
	assert_eq(m.clips().size(), made.clips().size(), "the same clips")


## The Ogre King's own body: generated from the owner's sheet and worn on his own skeleton under the titans' body
## shader. His five trophies are cut out of the skin under their own names - they crack with the plate shader's
## cracks, and once broken the bare skin under each shows; the chain belt is not drawn on it; the ram stays his.
func test_the_ogre_king_wears_his_own_body() -> void:
	if not ResourceLoader.exists(OgreKingModel.OWN_SCENE):
		assert_true(true, "the Ogre King's own body is not in this checkout: he wears the modelled one")
		return
	var made := OgreKingModel.new()
	made.wear_own_body = false
	add_child(made)
	_made.append(made)
	assert_false(made.own_body, "wear_own_body off: the modelled body")
	assert_true(made.cut_trophies.is_empty() and made.own_head == null, "nothing of the generated body")
	for n: String in OgreKingModel.WORN_IN_OWN_BODY:
		assert_true(made.piece(n) == null or made.piece(n).layers != 0, "the modelled %s is drawn" % n)
	var m := OgreKingModel.new()
	add_child(m)
	_made.append(m)
	assert_true(m.own_body, "he wears his own body")
	assert_true(m.body_material != null and m.body_material.shader == load(OgreKingModel.OWN_SHADER), "under the titans' body shader")
	assert_true(m.body.material_override == m.body_material, "the body draws with it")
	assert_near(float(m.body_material.get_shader_parameter(&"storm_light")), 0.0, 1e-6, "nothing of his skin is the storm's")
	for format: int in [Mesh.ARRAY_FORMAT_TEX_UV2, Mesh.ARRAY_FORMAT_COLOR, Mesh.ARRAY_FORMAT_BONES]:
		assert_true(_has(m.body.mesh, format), "the body carries what the shader and the skeleton need (%d)" % format)
	assert_eq(m.body.skeleton, NodePath(".."), "on his skeleton")
	for i in m.body.skin.get_bind_count():
		assert_true(m.skeleton.find_bone(str(m.body.skin.get_bind_name(i))) >= 0, "bind %d names a bone he has" % i)
	assert_eq(Array(m.trophy_names()), Array(made.trophy_names()), "his trophies are the same five")
	for n: String in OgreKingModel.WORN_IN_OWN_BODY:
		var mi := m.piece(n)
		if mi != null:
			assert_true(mi.visible and mi.layers == 0, "%s is still his for the rules, not drawn" % n)
	var ram := m.piece("ram")
	assert_true(ram != null and ram.visible and ram.layers != 0, "the ram is his own and drawn")
	var plate_shader: Shader = load(OgreKingModel.OWN_PLATE_SHADER)
	for n: String in OgreKingModel.TROPHIES:
		assert_true(m.cut_trophies.has(n), "%s is cut out of his skin" % n)
		if not m.cut_trophies.has(n):
			continue
		var mi := m.piece(n)
		assert_true(mi.layers != 0 and mi.visible, "%s is drawn" % n)
		assert_true(_has(mi.mesh, Mesh.ARRAY_FORMAT_TEX_UV2) and _has(mi.mesh, Mesh.ARRAY_FORMAT_BONES), "%s: the rest coordinate, a skin" % n)
		assert_eq(mi.skeleton, NodePath(".."), "%s is on his skeleton" % n)
		var mat := m.trophy_materials.get(n) as ShaderMaterial
		assert_true(mat != null and mat.shader == plate_shader and mi.material_override == mat, "%s: the plate shader, a material of its own" % n)
		m.set_trophy_crack(n, OgreKingModel.CRACKED)
		assert_near(float(mat.get_shader_parameter(&"crack")), OgreKingModel.CRACKED, 1e-6, "%s shows its crack" % n)
		m.set_trophy_crack(n, 0.0)
		var under := m.unders.get(n) as MeshInstance3D
		assert_true(under != null and not under.visible, "%s has skin under it, unseen while it holds" % n)
		if under == null:
			continue
		assert_eq(under.skeleton, NodePath(".."), "which is on his skeleton")
		m.set_trophy_visible(n, false)
		assert_true(not mi.visible and under.visible and not m.trophy_visible(n), "%s broken: gone, the skin shown" % n)
		m.set_trophy_visible(n, true)
		assert_true(mi.visible and not under.visible, "%s back: whole again" % n)
		assert_true(mi.mesh.get_aabb().size.length() > 0.3, "%s has a body to fall" % n)
	if m.own_head != null:
		assert_true(m.head_material != null and m.own_head.material_override == m.head_material, "his own head has its material")
		assert_eq(m.own_head.skeleton, NodePath(".."), "the head is on his skeleton")
		assert_true(_has(m.own_head.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "the head carries the rest coordinate")
	# and he moves with his own clips
	m.pose("walk", 0.4 * m.clip_length("walk"))
	assert_eq(m.clip, "walk", "he walks")
	assert_eq(m.clips().size(), made.clips().size(), "the same clips")


func test_stoneback_wears_his_own_body() -> void:
	if not ResourceLoader.exists(StonebackRig.OWN_SCENE):
		assert_true(true, "Stoneback's own body is not in this checkout: he wears the modelled one")
		return
	var made := StonebackRig.new()
	made.wear_own_body = false
	add_child(made)
	_made.append(made)
	assert_false(made.own_body, "wear_own_body off: the modelled body")
	assert_true(made.cut_plates.is_empty() and made.own_head == null, "nothing of the generated body")
	for n: String in StonebackRig.WORN_IN_OWN_BODY:
		assert_true(made.piece(n) == null or made.piece(n).layers != 0, "the modelled %s is drawn" % n)
	var m := StonebackRig.new()
	add_child(m)
	_made.append(m)
	assert_true(m.own_body, "he wears his own body")
	assert_true(m.body_material != null and m.body_material.shader == load(StonebackRig.OWN_SHADER), "under the titans' body shader")
	assert_true(m.body.material_override == m.body_material, "the body draws with it")
	assert_near(float(m.body_material.get_shader_parameter(&"storm_light")), 0.0, 1e-6, "nothing of his skin is the storm's")
	for format: int in [Mesh.ARRAY_FORMAT_TEX_UV2, Mesh.ARRAY_FORMAT_COLOR, Mesh.ARRAY_FORMAT_BONES]:
		assert_true(_has(m.body.mesh, format), "the body carries what the shader and the skeleton need (%d)" % format)
	assert_eq(m.body.skeleton, NodePath(".."), "on his skeleton")
	for i in m.body.skin.get_bind_count():
		assert_true(m.skeleton.find_bone(str(m.body.skin.get_bind_name(i))) >= 0, "bind %d names a bone he has" % i)
	# (his height with his own head on: 17.7 m within 5 %)
	var top := m.body.mesh.get_aabb().end.y
	if m.own_head != null:
		top = maxf(top, m.own_head.mesh.get_aabb().end.y)
	assert_true(absf(top - 17.7) <= 17.7 * 0.05, "his own body stands %.2f m (17.7 m within 5 %%)" % top)
	assert_eq(Array(m.plate_names()), Array(made.plate_names()), "his plates are the same eight")
	for n: String in StonebackRig.WORN_IN_OWN_BODY:
		var mi := m.piece(n)
		if mi != null:
			assert_true(mi.visible and mi.layers == 0, "%s is still his for the rules, not drawn" % n)
	for n: String in ["club", "boulder"]:
		assert_true(m.piece(n) != null and m.piece(n).layers != 0, "the %s is the game's and drawn" % n)
	var plate_shader: Shader = load(StonebackRig.OWN_PLATE_SHADER)
	for n: String in m.plate_names():
		assert_true(m.cut_plates.has(n), "%s is cut out of his skin" % n)
		if not m.cut_plates.has(n):
			continue
		var mi := m.piece(n)
		assert_true(mi.layers != 0 and mi.visible, "%s is drawn" % n)
		assert_true(_has(mi.mesh, Mesh.ARRAY_FORMAT_TEX_UV2) and _has(mi.mesh, Mesh.ARRAY_FORMAT_BONES), "%s: the rest coordinate, a skin" % n)
		assert_eq(mi.skeleton, NodePath(".."), "%s is on his skeleton" % n)
		var mat := m.plate_materials.get(n) as ShaderMaterial
		assert_true(mat != null and mat.shader == plate_shader and mi.material_override == mat, "%s: the plate shader, a material of its own" % n)
		m.set_plate_crack(n, StonebackRig.CRACKED)
		assert_near(float(mat.get_shader_parameter(&"crack")), StonebackRig.CRACKED, 1e-6, "%s shows its crack" % n)
		m.set_plate_crack(n, 0.0)
		var under := m.unders.get(n) as MeshInstance3D
		assert_true(under != null and not under.visible, "%s has skin under it, unseen while it holds" % n)
		if under == null:
			continue
		assert_eq(under.skeleton, NodePath(".."), "which is on his skeleton")
		m.set_plate_visible(n, false)
		assert_true(not mi.visible and under.visible and not m.plate_visible(n), "%s broken: gone, the skin shown" % n)
		m.set_plate_visible(n, true)
		assert_true(mi.visible and not under.visible, "%s back: whole again" % n)
		assert_true(mi.mesh.get_aabb().size.length() > 0.3, "%s has a body to fall" % n)
	if m.own_head != null:
		assert_true(m.head_material != null and m.own_head.material_override == m.head_material, "his own head has its material")
		assert_eq(m.own_head.skeleton, NodePath(".."), "the head is on his skeleton")
		assert_true(_has(m.own_head.mesh, Mesh.ARRAY_FORMAT_TEX_UV2), "the head carries the rest coordinate")
	m.pose("walk", 0.4 * m.clip_length("walk"))
	assert_eq(m.clip, "walk", "he walks")
	assert_eq(m.clips().size(), made.clips().size(), "the same clips")


## The Worldbreaker's own body: in the hide's place on his 53 bones (the fingers still close: his hands are the
## modelled ones, re-skinned), his plates cut from it, the bare skin under the breaststone lying where his heart is,
## his wrath and his life reaching the new materials.
func test_the_worldbreaker_wears_his_own_body() -> void:
	if not ResourceLoader.exists(WorldbreakerModel.WB_OWN_SCENE):
		assert_true(true, "the Worldbreaker's own body is not in this checkout: he wears the modelled one")
		return
	var made := WorldbreakerModel.new()
	made.wear_own_body = false
	add_child(made)
	_made.append(made)
	assert_false(made.own_body, "wear_own_body off: the modelled body")
	assert_true(made.cut_plates.is_empty() and made.own_head == null, "nothing of the generated body")
	var m := WorldbreakerModel.new()
	add_child(m)
	_made.append(m)
	assert_true(m.own_body, "he wears his own body")
	assert_true(m.hide == m.body and m.hide.material_override == m.hide_material, "in the hide's place, with its material")
	assert_true(m.hide_material.shader == load(StormcallerModel.OWN_SHADER), "under the titans' body shader")
	assert_true(m.hide.mesh.get_surface_count() == 1 and m.hide.skin != null, "one skinned surface")
	for format: int in [Mesh.ARRAY_FORMAT_TEX_UV2, Mesh.ARRAY_FORMAT_COLOR, Mesh.ARRAY_FORMAT_BONES]:
		assert_true(_has(m.hide.mesh, format), "the body carries what the shader and the skeleton need (%d)" % format)
	var fingers := 0
	for i in m.hide.skin.get_bind_count():
		var bn := str(m.hide.skin.get_bind_name(i))
		assert_true(m.skeleton.find_bone(bn) >= 0, "bind %d names a bone he has" % i)
		if bn.begins_with("index_") or bn.begins_with("thumb_"):
			fingers += 1
	assert_true(fingers > 0, "his fingers carry skin: they close round what he holds (%d binds)" % fingers)
	var top := m.hide.mesh.get_aabb().end.y
	if m.own_head != null:
		top = maxf(top, m.own_head.mesh.get_aabb().end.y)
	var was := made.hide.mesh.get_aabb().end.y
	assert_true(absf(top - was) <= was * 0.08, "his own body stands %.2f (the modelled %.2f, within 8 %%)" % [top, was])
	for n: String in WorldbreakerModel.WB_WORN_IN_OWN_BODY:
		var mi := m.piece(n)
		if mi != null:
			assert_true(not mi.visible and mi.layers == 0, "the modelled %s is not drawn" % n)
	var plate_shader: Shader = load(StormcallerModel.OWN_PLATE_SHADER)
	assert_eq(Array(m.plate_names()), Array(made.plate_names()), "his plates are the record's")
	for n: String in m.plate_names():
		assert_true(m.cut_plates.has(n), "%s is cut out of his skin" % n)
		if not m.cut_plates.has(n):
			continue
		var mi := m.piece(n)
		assert_true(mi.layers != 0 and mi.visible, "%s is drawn" % n)
		var mat := m.plate_materials.get(n) as ShaderMaterial
		assert_true(mat != null and mat.shader == plate_shader and mi.material_override == mat, "%s: the plate shader, a material of its own" % n)
		var under := m.unders.get(n) as MeshInstance3D
		assert_true(under != null and not under.visible, "%s has skin under it, unseen while it holds" % n)
		if under == null:
			continue
		m.set_plate_visible(n, false)
		assert_true(not mi.visible and under.visible, "%s broken: gone, the skin shown" % n)
		m.set_plate_visible(n, true)
	# (his heart: under the cut breaststone, which covers it as the modelled one did)
	var slab := m.piece("breaststone").mesh.get_aabb()
	var h := m.heart_at
	assert_true(absf(h.x - slab.get_center().x) < slab.size.x * 0.25 and h.y > slab.position.y and h.y < slab.end.y
		and slab.end.z > h.z + 0.5, "the breaststone covers his heart (%s over %s)" % [slab, h])
	var floor_z := WorldbreakerModel._skin_before(m.unders.get("breaststone") as MeshInstance3D, h, WorldbreakerModel.WB_OWN_HEART_REACH)
	assert_eq(h, made.heart_at, "his heart where the modelled body had it: in the fight's heart hurtbox")
	assert_true(floor_z < h.z + 0.5 and floor_z > h.z - 0.5, "the skin under the breaststone sinks to it: a socket (skin at %.2f, heart at %.2f)" % [floor_z, h.z])
	m.set_wrath(0.8)
	for mat: ShaderMaterial in [m.hide_material, m.plate_materials["breaststone"], m.head_material]:
		if mat != null:
			assert_near(float(mat.get_shader_parameter(&"wrath")), 0.8, 1e-6, "his wrath reaches %s" % mat)
	assert_true(float(m.hide_material.get_shader_parameter(&"wrath_glow")) > 0.0, "and burns in his seams")
	m.set_life(0.0)
	assert_near(float(m.hide_material.get_shader_parameter(&"life")), 0.0, 1e-6, "his light goes out at his fall")
	assert_true(m.triangle_count > 20000 and m.triangle_count <= 45000, "his triangles on the budget (%d)" % m.triangle_count)
	m.pose("walk", 0.4 * m.clip_length("walk"))
	assert_eq(m.clip, "walk", "he walks")
	assert_eq(m.clips().size(), WorldbreakerClips.clips().size(), "his own clips")


func test_the_shaders_lay_their_patterns_in_the_rest_coordinate() -> void:
	# (a skinned mesh's VERTEX is already posed in this renderer: a pattern laid in it slides over a moving limb)
	# (the Stormcaller's body and his cut plates share one include: the code is there)
	var shared := StormcallerModel.OWN_SHADER.replace(".gdshader", ".gdshaderinc")
	for path: String in [StormcallerModel.OWN_SHADER, StormcallerModel.OWN_PLATE_SHADER]:
		assert_true((load(path) as Shader).code.contains(shared.get_file()), "%s is the shared storm body" % path.get_file())
	assert_true((load(StormcallerModel.OWN_PLATE_SHADER) as Shader).code.contains("cull_disabled"), "a plate's shell is drawn on both faces")
	# (the Cinder Titan's body and his cut plates share one include too)
	var cinder_shared := CinderModel.BODY_SHADER.replace(".gdshader", ".gdshaderinc")
	for path: String in [CinderModel.BODY_SHADER, CinderModel.BODY_PLATE_SHADER]:
		assert_true((load(path) as Shader).code.contains(cinder_shared.get_file()), "%s is the shared cinder body" % path.get_file())
	for path: String in [cinder_shared, shared]:
		var res: Resource = load(path)
		var code: String = (res as ShaderInclude).code if res is ShaderInclude else (res as Shader).code
		assert_true(code.contains("UV2"), "%s reads the rest coordinate" % path.get_file())
		assert_false(code.contains("= VERTEX"), "%s keeps nothing of VERTEX as a rest position" % path.get_file())


## Every titan's model (each titan's rig builds one; tests/slow/test_titan_warm_up.gd keeps TitanWarmUp.MODELS whole).
const MODEL_SCRIPTS := [
	"res://scripts/presentation/stoneback_rig.gd",
	"res://scripts/presentation/ogre_king_model.gd",
	"res://scripts/presentation/rootwarden_model.gd",
	"res://scripts/presentation/bastion_model.gd",
	"res://scripts/presentation/frostbound_model.gd",
	"res://scripts/presentation/stormcaller_model.gd",
	"res://scripts/presentation/cinder_model.gd",
	"res://scripts/presentation/hollow_model.gd",
	"res://scripts/presentation/worldbreaker_model.gd",
]


## A titan built after the last one was freed draws with the very Shader objects of the first (TitanBody.kept_shader):
## a Shader went with its last material, and the new one made its GL programs again in his first frame in view
## (1.7-3.6 s each time on a software GPU without a shader cache; docs/PERFORMANCE.md, "A titan's first sight").
func test_a_titan_built_again_draws_with_the_same_shaders() -> void:
	for path: String in MODEL_SCRIPTS:
		var script := load(path) as Script
		var first := script.new() as Node3D
		add_child(first)
		var a := shaders_of(first)
		first.free()
		await get_tree().process_frame
		var second := script.new() as Node3D
		add_child(second)
		var b := shaders_of(second)
		second.free()
		assert_true(not a.is_empty(), "%s draws with shaders" % path.get_file())
		assert_eq(b, a, "%s built again: the same Shader objects (kept for the session), so no program is made again"
			% path.get_file())


## Every Shader a model draws with (material overrides, surface overrides, the meshes' own materials, next passes):
## path (or instance id) -> instance id.
static func shaders_of(root: Node) -> Dictionary:
	var out := {}
	for gi: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		var mats: Array = [gi.material_override, gi.material_overlay]
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			for si in (gi as MeshInstance3D).mesh.get_surface_count():
				mats.append((gi as MeshInstance3D).get_active_material(si))
		for mt: Variant in mats:
			var mat := mt as Material
			while mat != null:
				if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
					var sh := (mat as ShaderMaterial).shader
					out[sh.resource_path if sh.resource_path != "" else str(sh.get_instance_id())] = sh.get_instance_id()
				mat = mat.next_pass
	return out
