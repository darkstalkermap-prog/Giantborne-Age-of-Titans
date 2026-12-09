extends TestSuite
## WORLD1: the world's natural look (docs/systems/WORLD1.md) - its pure parts. The nature shaders' copy of the scenery
## fade's constants are SceneryFade's; the sky records LevelLight carries are build_nature.py's sky.json; the grass
## field's copy of the Valley mask's rectangle is the builder's; every output of the nature build is in the
## provenance with a CC0 Poly Haven source, a URL and a hash; the meshes, the mask, the tree variants, the boulders and
## the grass cells are the same on every build (seeded); the trees' far LOD and the near/far visibility ranges are set
## in the Valley's districts; the shared world trees are as tall as the blockout ones they replaced.

const NATURE := "res://assets/world/nature/"
const SOURCES := "res://tools/world/NATURE_SOURCES.json"
const PROVENANCE := "res://assets/world/PROVENANCE.md"
const COMMON := "res://assets/shaders/nature_common.gdshaderinc"
const VN := preload("res://tools/world/valley_nature.gd")
const NM := preload("res://tools/world/nature_meshes.gd")
const NATURE_BUILDER := preload("res://tools/builders/nature.gd")
const VALLEY_LAYOUT := "res://tools/data/valley_layout.json"
const DISTRICTS := ["barrow", "forest", "hills", "hollow", "kingsfall", "quarry", "ruins", "village"]


static func _json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


## The `const float NAME = value;` lines of a shader source.
static func _shader_consts(src: String) -> Dictionary:
	var out := {}
	var re := RegEx.create_from_string("const\\s+float\\s+(\\w+)\\s*=\\s*([-0-9.]+)\\s*;")
	for m in re.search_all(src):
		out[m.get_string(1)] = float(m.get_string(2))
	return out


func test_the_nature_shaders_fade_by_the_scenery_fades_rule() -> void:
	var consts := _shader_consts(FileAccess.get_file_as_string(COMMON))
	var fade_consts := (load("res://scripts/presentation/scenery_fade.gd") as Script).get_script_constant_map()
	for k: String in ["CONE_FADE", "CONE_APEX_M", "CONE_EDGE", "EDGE_M", "FOCUS_REACH_RADII", "TARGET_REACH_RADII",
			"NEAR_CORE", "SAME_CAMERA_M"]:
		assert_true(consts.has(k), "nature_common declares %s" % k)
		assert_near(float(consts.get(k, -1.0)), float(fade_consts.get(k, -2.0)), 0.0001, "%s is SceneryFade's" % k)
	var src := FileAccess.get_file_as_string(COMMON)
	for g: String in ["scenery_fade_camera", "scenery_fade_focus", "scenery_fade_target"]:
		assert_true(src.contains("global uniform vec4 %s;" % g), "the fade's global %s" % g)
	for sh: String in ["nature_foliage", "nature_bark", "nature_crown"]:
		var s := FileAccess.get_file_as_string("res://assets/shaders/%s.gdshader" % sh)
		assert_true(s.contains("scenery_fade_on && n_faded("), "%s fades (and FallingTrees can switch it off)" % sh)
	assert_true(ProjectSettings.has_setting("shader_globals/nature_detail"), "nature_detail is a declared global")


func test_the_sky_records_are_the_builds() -> void:
	var sky := _json(NATURE + "sky.json")
	assert_false(sky.is_empty(), "sky.json reads")
	for name: String in ["day", "dusk"]:
		var built: Dictionary = sky.get(name, {})
		var carried: Dictionary = LevelLight.PANORAMAS.get(name, {})
		for k: String in ["energy", "sun_azimuth_deg", "sun_elevation_deg"]:
			assert_near(float(carried.get(k, -1.0)), float(built.get(k, -2.0)), 0.0001, "%s %s" % [name, k])
		assert_eq(carried.get("horizon_rgb"), built.get("horizon_rgb"), "%s horizon" % name)
		assert_true(ResourceLoader.exists(NATURE + "sky_%s.jpg" % name), "the %s scan is imported" % name)
		assert_false(LevelLight.panorama_info(name).is_empty(), "LevelLight knows the %s sky" % name)
	assert_true(LevelLight.panorama_info("none").is_empty(), "an unknown sky is none")
	# the sky turns so its sun stands where the level's sun shines from
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	var info := LevelLight.panorama_info("day")
	var yaw := LevelLight.panorama_yaw(info, sun)
	var to_sun := Basis(Vector3.UP, -yaw) * sun.transform.basis.z
	var u := atan2(to_sun.x, -to_sun.z) / TAU + 0.5
	assert_near(wrapf(u * 360.0 - float(info.sun_azimuth_deg), -180.0, 180.0), 0.0, 0.01, "the scan's sun behind the sun")
	sun.free()


func test_every_output_is_in_the_provenance() -> void:
	var src := _json(SOURCES)
	assert_true(str(src.get("licence", "")).begins_with("CC0"), "the sources are CC0")
	var downloads: Dictionary = src.get("downloads", {})
	assert_true(downloads.size() >= 20, "the downloads are listed (%d)" % downloads.size())
	var prov := FileAccess.get_file_as_string(PROVENANCE)
	var assets := {}
	for k: String in downloads:
		var d: Dictionary = downloads[k]
		assert_true(str(d.get("url", "")).begins_with("https://dl.polyhaven.org/"), "%s comes from Poly Haven" % k)
		assert_eq(str(d.get("sha256", "")).length(), 64, "%s has its hash" % k)
		assets[k.get_slice("/", 0)] = true
		assert_true(prov.contains(str(d.url)), "PROVENANCE.md lists %s" % d.url)
	for a: String in assets:
		assert_true(prov.contains("https://polyhaven.com/a/%s" % a), "PROVENANCE.md links %s" % a)
	var outputs: Dictionary = src.get("outputs", {})
	var dir := DirAccess.open(NATURE)
	var shipped := 0
	for f in dir.get_files():
		if f.get_extension() in ["webp", "jpg", "json"]:
			shipped += 1
			assert_true(outputs.has(f), "%s is a recorded output" % f)
			var sha := FileAccess.get_sha256(NATURE + f)
			assert_eq(sha, str(outputs.get(f, "")), "%s is the build's (sha256)" % f)
	assert_eq(shipped, outputs.size(), "every recorded output is shipped")
	assert_true(FileAccess.get_file_as_string("res://CREDITS.md").contains("assets/world/PROVENANCE.md"), "CREDITS points to it")


func test_the_grass_reads_the_builders_mask() -> void:
	assert_eq(GrassField.MASK_RECT, VN.MASK_RECT, "the mask's rectangle")
	assert_eq(GrassField.MASK_PX_M, VN.MASK_PX_M, "its texel")
	assert_eq(GrassField.MASK_PATH, VN.MASK_PATH, "its file")
	var img := load(VN.MASK_PATH) as Image
	assert_true(img != null and img.get_width() == int(VN.MASK_RECT.size.x), "the mask is built (%s)" % img)
	if img == null:
		return
	# the hollow's trail is road, the hollow's meadow grass, the barrow's ground dirt, the forest's floor forest
	var layout := _json(VALLEY_LAYOUT)
	var trail: Array = (layout.roads as Array)[0].points
	var on_road := GrassField.mask_at(img, float(trail[0][0]), float(trail[0][1]))
	assert_true(on_road.r > 0.9, "the trail's start is road (%s)" % on_road)
	assert_true(GrassField.mask_at(img, -185.0, 170.0).r < 0.05 and GrassField.mask_at(img, -185.0, 170.0).g < 0.2,
		"the hollow's meadow is grass")
	assert_true(GrassField.mask_at(img, -90.0, -150.0).g > 0.9, "the barrow's ground is dirt")
	assert_true(GrassField.mask_at(img, -150.0, 0.0).b > 0.9 or GrassField.mask_at(img, -150.0, 0.0).r > 0.5,
		"the Old Wood's floor (or its road)")
	assert_eq(VN.mask_image(layout).get_data(), img.get_data(), "the mask is the layout's, the same every build")


func test_the_grass_field_is_seeded_by_its_cells() -> void:
	var a := GrassField.new()
	a.everywhere = true
	a.density = 1.0
	var b := GrassField.new()
	b.everywhere = true
	b.density = 1.0
	var ca: Dictionary = a.cell_instances(Vector2i(3, -7))
	var cb: Dictionary = b.cell_instances(Vector2i(3, -7))
	var total := 0
	for k: String in GrassField.KINDS:
		assert_eq(ca[k], cb[k], "%s: the same cell, the same grass" % k)
		total += (ca[k] as PackedFloat32Array).size() / 12
	assert_true(total > 10, "a cell grows grass (%d)" % total)
	assert_true(a.cell_instances(Vector2i(4, -7)).grass != ca.grass, "another cell, other grass")
	a.density = 0.0
	var none := 0
	for k: String in GrassField.KINDS:
		none += ((a.cell_instances(Vector2i(3, -7)) as Dictionary)[k] as PackedFloat32Array).size()
	assert_eq(none, 0, "density 0: none")
	a.free()
	b.free()


func test_the_meshes_are_seeded() -> void:
	var mats := {"mat_bark": StandardMaterial3D.new(), "mat_needles": StandardMaterial3D.new(),
		"mat_leaves": StandardMaterial3D.new(), "mat_crown_needles": StandardMaterial3D.new(),
		"mat_crown_leaves": StandardMaterial3D.new(), "mat_plants": StandardMaterial3D.new(),
		"mat_grass": StandardMaterial3D.new(), "mat_stone": StandardMaterial3D.new(), "mat_cliff": StandardMaterial3D.new()}
	for key: String in ["fir_a", "broad_a", "fern", "grass", "boulder_b"]:
		var m1 := NATURE_BUILDER.mesh(key, mats)
		var m2 := NATURE_BUILDER.mesh(key, mats)
		assert_eq(m1.get_faces(), m2.get_faces(), "%s: the same seed, the same mesh" % key)
	var boxes := [AABB(Vector3(0, 0, 0), Vector3(20, 15, 10)), AABB(Vector3(20, 0, 0), Vector3(10, 25, 10))]
	assert_eq(NM.cliffs(boxes, 7, null).get_faces(), NM.cliffs(boxes, 7, null).get_faces(), "the cliffs: seeded")
	assert_eq(VN.boulders(boxes, 3), VN.boulders(boxes, 3), "the boulders: seeded")
	assert_eq(VN.tree_kind(12, -150.0, 20.0), VN.tree_kind(12, -150.0, 20.0), "a tree's variant: seeded")
	# the far LOD is light: an opaque hull of a few hundred triangles at most
	for key: String in ["fir_a", "fir_b", "fir_c", "broad_a", "broad_b"]:
		var far := load("res://assets/world/nature/meshes/%s_far.res" % key) as Mesh
		var near := load("res://assets/world/nature/meshes/%s.res" % key) as Mesh
		assert_true(far != null and near != null, "%s has its far LOD" % key)
		if far != null and near != null:
			assert_true(far.get_faces().size() < near.get_faces().size(), "%s's far LOD is lighter" % key)
			assert_true(absf(far.get_aabb().end.y - near.get_aabb().end.y) < near.get_aabb().end.y * 0.12,
				"%s's far LOD stands as tall" % key)


func test_the_world_trees_keep_their_heights() -> void:
	# PlayerTrees reads a tree's height from its mesh: the textured trees are as tall as the blockout's
	for pair: Array in [["tree_pine", 18.0], ["tree_broadleaf", 11.6], ["sapling", 3.2], ["bush", 2.2]]:
		var m := load("res://assets/world/shared/%s.res" % pair[0]) as Mesh
		assert_near(m.get_aabb().end.y, float(pair[1]), float(pair[1]) * 0.08, "%s stands %.1f m" % pair)


func test_the_valley_draws_its_trees_near_and_far() -> void:
	var near := 0
	var far := 0
	var cliffs := 0
	var shadows := 0
	for d: String in DISTRICTS:
		var root := (load("res://scenes/world/valley/%s.tscn" % d) as PackedScene).instantiate()
		for mmi: MultiMeshInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
			var path := mmi.multimesh.mesh.resource_path if mmi.multimesh.mesh != null else ""
			if not path.contains("/nature/meshes/") or mmi.get_parent().name != "Scenery":
				continue
			if mmi.is_in_group(LevelRoot.TREE_SHADOW_GROUP):
				shadows += 1
				assert_true(path.ends_with("_far.res"), "%s/%s: the hulls cast the low preset's shadow" % [d, mmi.name])
				assert_eq(mmi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "%s/%s: only a shadow" % [d, mmi.name])
				assert_false(mmi.visible, "%s/%s: hidden until a preset asks for it" % [d, mmi.name])
				assert_near(mmi.visibility_range_end, VN.NEAR_END_M, 0.01, "%s/%s: as far as the near trees" % [d, mmi.name])
				var twin := mmi.get_parent().get_node_or_null(NodePath(str(mmi.name).trim_suffix("Shadow"))) as MultiMeshInstance3D
				assert_true(twin != null and twin.is_in_group(LevelRoot.TREE_NEAR_GROUP)
					and twin.multimesh.buffer == mmi.multimesh.buffer, "%s/%s: the near trees' own places" % [d, mmi.name])
				continue
			if path.ends_with("_far.res"):
				far += 1
				assert_near(mmi.visibility_range_begin, VN.NEAR_END_M, 0.01, "%s/%s: from the near trees' end" % [d, mmi.name])
				assert_true(mmi.is_in_group("valley_scenery"), "%s/%s: the presets' scenery distance" % [d, mmi.name])
				assert_eq(mmi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s/%s: no shadow" % [d, mmi.name])
			else:
				near += 1
				assert_near(mmi.visibility_range_end, VN.NEAR_END_M, 0.01, "%s/%s: near trees end" % [d, mmi.name])
				assert_false(mmi.is_in_group("valley_scenery"), "%s/%s: not stretched by the presets" % [d, mmi.name])
		for mi: MeshInstance3D in root.find_children("Cliff*", "MeshInstance3D", true, false):
			cliffs += 1
			assert_true(mi.mesh != null and mi.mesh.resource_path.begins_with(VN.OUT_DIR), "%s/%s: a rock mesh" % [d, mi.name])
		root.free()
	assert_true(near >= 5 and near == far, "every near tree MultiMesh has its far twin (%d, %d)" % [near, far])
	assert_eq(shadows, near, "and its shadow twin")
	assert_true(cliffs >= 5, "the districts' cliffs are rock meshes (%d)" % cliffs)


func test_the_warm_up_draws_a_piece_of_each_program() -> void:
	var before := NatureWarmUp.warmed
	NatureWarmUp.warmed = false
	var level := Node3D.new()
	add_child(level)
	var cam := Camera3D.new()
	level.add_child(cam)
	cam.position = Vector3(3, 2, 1)
	var w := NatureWarmUp.place(cam, level)
	assert_true(w != null, "placed behind the loading screen")
	if w != null:
		assert_eq(w.get_child_count(), NatureWarmUp.PIECES.size() + 1, "every piece and the ground")
		assert_true(w.global_position.distance_to(cam.global_position) < 2.0, "just in front of the camera")
		assert_true(w.global_transform.basis.get_scale().x < 0.01, "a few millimetres")
	NatureWarmUp.remove(w)
	assert_true(NatureWarmUp.warmed, "once a process")
	assert_true(NatureWarmUp.place(cam, level) == null, "not again")
	level.free()
	NatureWarmUp.warmed = before


func test_the_presets_name_the_sky_and_the_nature_detail() -> void:
	for id: String in ["level.valley", "level.world"]:
		var render: Dictionary = GameData.get_record(id).get("render", {})
		for q: String in ["low", "medium"]:
			var preset: Dictionary = render.get(q, {})
			assert_eq(str((preset.get("light", {}) as Dictionary).get("panorama", "")), "day", "%s %s: the day sky" % [id, q])
			var nat: Dictionary = preset.get("nature", {})
			var full := 1.0 if q == "medium" else 0.0
			assert_near(float(nat.get("detail", -1.0)), full, 0.0001, "%s %s: the ground's detail" % [id, q])
			assert_near(float(nat.get("grass", -1.0)), full, 0.0001, "%s %s: the grass (none on low)" % [id, q])
		var low_shadow := str((render.get("low", {}) as Dictionary).get("nature", {}).get("tree_shadow", "cards"))
		assert_eq(low_shadow, "hulls" if id == "level.valley" else "cards", "%s low: the near trees' shadow" % id)
	# the preset swaps the near trees' shadow for their hulls' and back
	var holder := Node3D.new()
	var near_mmi := MultiMeshInstance3D.new()
	near_mmi.add_to_group(LevelRoot.TREE_NEAR_GROUP)
	var hull := MultiMeshInstance3D.new()
	hull.visible = false
	hull.add_to_group(LevelRoot.TREE_SHADOW_GROUP)
	holder.add_child(near_mmi)
	holder.add_child(hull)
	add_child(holder)
	LevelRoot.apply_tree_shadow(get_tree(), true)
	assert_eq(near_mmi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "hulls: the cards cast none")
	assert_true(hull.visible, "the hulls do")
	LevelRoot.apply_tree_shadow(get_tree(), false)
	assert_eq(near_mmi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "cards: the cards cast it")
	assert_false(hull.visible, "the hulls hide")
	var lr := LevelRoot.new()
	var out := {}
	lr._apply_nature({"nature": {"detail": 0, "grass": 0, "tree_shadow": "hulls"}}, out)
	assert_eq(str((out.nature as Dictionary).tree_shadow), "hulls", "the preset's choice reported")
	RenderingServer.global_shader_parameter_set(&"nature_detail", 1.0)
	lr.free()
	holder.free()
	# the photographed sky draws behind the world, turned, the haze over it thin; and comes back off
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.fog_light_color = Color(0.5, 0.6, 0.7)
	env.fog_sky_affect = 1.0
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	var light := {"ambient": 0.8, "tonemap": "filmic", "panorama": "day"}
	LevelLight.apply(env, sun, light)
	LevelLight.apply(env, sun, light)
	assert_eq(env.background_mode, Environment.BG_SKY, "the sky behind the world")
	assert_true(env.sky != null and env.sky.sky_material is PanoramaSkyMaterial, "the scan")
	assert_near(env.sky_rotation.y, LevelLight.panorama_yaw(LevelLight.panorama_info("day"), sun), 0.0001, "turned to the sun")
	assert_true(env.fog_sky_affect < 0.5, "the haze veils it only a little")
	LevelLight.apply(env, sun, {"ambient": 0.8, "tonemap": "filmic"})
	assert_eq(env.background_mode, Environment.BG_COLOR, "a block without a panorama: the level's own background")
	LevelLight.apply(env, sun, {})
	assert_eq(env.background_mode, Environment.BG_COLOR, "no block: the level's own")
	assert_near(env.fog_sky_affect, 1.0, 0.0001, "and its haze")
	assert_eq(env.fog_light_color, Color(0.5, 0.6, 0.7), "and its colour")
	sun.free()
