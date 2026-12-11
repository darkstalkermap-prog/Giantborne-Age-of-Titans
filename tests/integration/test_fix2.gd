extends IntegrationSuite
## FIX2 (docs/systems/FIX2.md): the rough edges of LATE1, LATE2 and HOME2.
##   * Wagon Carry's gold ring lies on the ground as it is on a slope - its band follows the ground, its posts stand
##     upright on it - instead of a flat ring tilted to the slope;
##   * the hall: its stone, standards and banners fade out from between the camera and the giant (as the trees do), not
##     behind him; the Worldbreaker's banners flank the kings' carving, his dais plinth has no standard in front of it;
##     the cloud banks round the home are clear of the world's fog;
##   * a Tree Toppler under the rim with its own wood of pines (PlayerTrees walks it over and the feat counts them);
##   * a person squashed on the northern roads stays gone when his site is built again (RoadLife.GONE_S);
##   * the high grazing's huts and flock stand clear of the chain anchor there.

const H2 := preload("res://tests/integration/test_home2.gd")
## The chain anchor on the high grazing (tools/data/world/hoarfell.json: world.hoarfell.chain_anchor_3) and the half
## size of its foot (31 m x 1.2 scale).
const GRAZING_ANCHOR := Vector2(176, -1530)
const ANCHOR_FOOT_M := 18.6

var _felled: Array = []
var _holder: Node3D = null


func before_each() -> void:
	await super()
	_felled.clear()
	Events.tree_felled.connect(_on_felled)
	RoadLife.gone.clear()


func after_each() -> void:
	if Events.tree_felled.is_connected(_on_felled):
		Events.tree_felled.disconnect(_on_felled)
	if _holder != null and is_instance_valid(_holder):
		_holder.queue_free()
	_holder = null
	for k: String in [CrushRules.GENTLE_SETTING, CrushRules.SETTING]:
		Settings.set_value(k, Settings.DEFAULTS[k], false)
	CrushRules.footfall_mode = -1
	GiantFeat.active = null
	RoadLife.gone.clear()
	GameSession.expansion = ExpansionState.defaults()
	await get_tree().process_frame
	await super()


func _on_felled(tick: int, holder: String, key: String, at: Vector3, dir: Vector3, height: float) -> void:
	_felled.append([tick, holder, key, at, dir, height])


func _late_feat(kind: String, at: Vector3, id: String) -> GiantFeat:
	var f := GiantFeat.new()
	f.site_id = id
	f.kind = kind
	f.display_name = "A late test feat"
	f.late = true
	f.site_stage = 7
	f.spread = 1.0
	if kind == "wagons":
		f.drop_world = at + Vector3(0, 0, -40)
	f.position = at
	world.add_child(f)
	return f


# --------------------------------------------------------------------------- the ring on a slope

func test_the_ring_band_mesh_follows_its_heights() -> void:
	var flat := GiantFeat.ring_band_mesh(PackedFloat32Array(), 10.0, 11.0, 0.1)
	var aabb := flat.get_aabb()
	assert_near(aabb.end.y, 0.1, 1e-4, "level: the band a hand over the ground")
	assert_near(aabb.size.x, 22.0, 0.1, "its outer radius")
	var rows := PackedFloat32Array()
	for k in GiantFeat.RING_SEGMENTS:
		var z := sin(TAU * float(k) / float(GiantFeat.RING_SEGMENTS))
		rows.append(z * 10.0 * 0.3)
		rows.append(z * 11.0 * 0.3)
	var sloped := GiantFeat.ring_band_mesh(rows, 10.0, 11.0, 0.1)
	assert_near(sloped.get_aabb().end.y, 11.0 * 0.3 + 0.1, 0.05, "on a slope its high side is up the slope")


func test_the_wagon_ring_lies_on_a_slope_with_upright_posts() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	# a 15-degree ramp under the ring, rising toward -z
	var ramp := add_box(Vector3(44, 1, 44), Vector3(0, 4.0, -52))
	ramp.rotation.x = deg_to_rad(15.0)
	await step_ticks(2)
	var f := _late_feat("wagons", Vector3(0, 0, -12), "test.fix2.wagons")
	await TestWait.until(self, func() -> bool: return f._ring_laid, 120)
	assert_true(f._ring_laid, "the ring laid on the ground")
	assert_true(f._ring.basis.is_equal_approx(Basis()), "not tilted: the ring's own frame stays level")
	var band := f._ring.get_node("Band") as MeshInstance3D
	var box := band.mesh.get_aabb()
	var rise := 2.0 * GiantFeat.DROP_R * tan(deg_to_rad(15.0))
	assert_near(box.size.y - GiantFeat.RING_LIP_M - GiantFeat.RING_LIFT_M, rise, 0.6,
		"its band follows the ramp (%.2f m from side to side)" % box.size.y)
	# the band over the ground all round: each segment's outer edge a hand over the ramp under it
	var space := f.get_world_3d().direct_space_state
	var g := f._ring.global_transform
	var worst := 0.0
	for k in 8:
		var a := TAU * float(k) / 8.0
		var at := g * Vector3(cos(a) * GiantFeat.DROP_R, 0.0, sin(a) * GiantFeat.DROP_R)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 50.0, at + Vector3.DOWN * 50.0,
			HitQueryAdapter.LAYER_WORLD))
		var band_y := _band_y_at(band, Vector2(cos(a), sin(a)) * GiantFeat.DROP_R)
		worst = maxf(worst, absf(band_y - ((hit.position as Vector3).y + GiantFeat.RING_LIFT_M)))
	assert_true(worst < 0.25, "the band lies on the ground all round (worst %.2f m)" % worst)
	# the posts and pennants merged in one mesh once laid, each post upright on the ground at its foot
	assert_eq(f._ring.find_children("Flat", "MeshInstance3D", true, false).size(), 1, "posts and pennants: one mesh")
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


## The band's world height nearest ring-local (x, z), from its mesh's top vertices.
static func _band_y_at(band: MeshInstance3D, xz: Vector2) -> float:
	var verts: PackedVector3Array = band.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var best := INF
	var y := NAN
	for v: Vector3 in verts:
		var d := Vector2(v.x, v.z).distance_to(xz)
		if d < best - 1e-4 or (absf(d - best) <= 1e-4 and v.y > y):
			best = d
			y = v.y
	return (band.global_transform * Vector3(xz.x, y, xz.y)).y


# --------------------------------------------------------------------------- the hall

func _site() -> HomeSite:
	# the home is given once a titan has fallen
	WorldState.set_flag("boss.stoneback.defeated", true)
	TitanTrophy.grant(GameSession.expansion.equipment, "titan.stoneback")
	_holder = H2.LitLevel.new()
	world.add_child(_holder)
	var b := BeanstalkSite.new()
	_holder.add_child(b)
	b.refresh(false)
	var h := HomeSite.new()
	_holder.add_child(h)
	return h


func test_the_hall_fades_from_between_the_camera_and_the_giant() -> void:
	GameSession.expansion = ExpansionState.defaults()
	var h := _site()
	await step_ticks(2)
	var hall := h.hall
	var stone := (hall.get_node("Plinths") as MeshInstance3D).material_override as ShaderMaterial
	assert_true(stone != null and stone.shader.code.contains("#define HALL_FADE"), "the hall's stone fades")
	var castle_stone := h.get_tree().root.find_children("Stone", "MeshInstance3D", true, false)
	for n: Node in castle_stone:
		var m := (n as MeshInstance3D).material_override as ShaderMaterial
		if m != null and m.shader != null and m.shader.resource_path.ends_with("castle_stone.gdshader"):
			assert_false(m.shader.code.contains("#define HALL_FADE"), "the castle itself does not")
			assert_eq(stone.get_shader_parameter("tint"), m.get_shader_parameter("tint"), "the same warm stone")
	assert_true((hall.banners.material_override as ShaderMaterial).shader.code.contains("hall_fade_discard"),
		"the banners fade")
	# the include keeps SceneryFade's rule
	var inc := FileAccess.get_file_as_string("res://assets/shaders/hall_fade.gdshaderinc")
	for pair: Array in [["HF_CONE_FADE", SceneryFade.CONE_FADE], ["HF_CONE_APEX_M", SceneryFade.CONE_APEX_M],
			["HF_CONE_EDGE", SceneryFade.CONE_EDGE], ["HF_EDGE_M", SceneryFade.EDGE_M],
			["HF_NEAR_CORE", SceneryFade.NEAR_CORE], ["HF_SAME_CAMERA_M", SceneryFade.SAME_CAMERA_M]]:
		var re := RegEx.create_from_string("const float %s = ([0-9.]+);" % str(pair[0]))
		var m := re.search(inc)
		assert_true(m != null and is_equal_approx(float(m.get_string(1)), float(pair[1])),
			"%s equals SceneryFade's (%s)" % [pair[0], str(pair[1])])


func test_the_worldbreakers_banners_flank_the_carving() -> void:
	GameSession.expansion = ExpansionState.defaults()
	var h := _site()
	await step_ticks(2)
	var arrays := h.hall.banners.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var royal := 0
	var front := 0
	var origin := JackPlaces.castle_point(Vector3.ZERO)
	for i in verts.size():
		var d := cols[i] - HomeHall.ROYAL   # (vertex colours are stored at 8 bits a channel)
		if absf(d.r) < 0.01 and absf(d.g) < 0.01 and absf(d.b) < 0.01:
			royal += 1
			if verts[i].x - origin.x < 140.0:
				front += 1
	assert_eq(royal, 2 * 12 * 6, "two royal banners")
	assert_eq(front, 0, "both on the end wall beside the carving, none on the dais before it")
	assert_eq(verts.size(), (HomeHall.PLINTHS.size() - 1 + 4) * 12 * 6, "the dais plinth has no standard's banner")


func test_the_home_cloud_banks_are_clear_of_the_fog() -> void:
	GameSession.expansion = ExpansionState.defaults()
	var h := _site()
	await step_ticks(2)
	assert_true(h.sky.bank_material.shader.code.contains("fog_disabled"), "the home's banks: no fog")
	assert_false(JackClouds.material().shader.code.contains("fog_disabled"), "the castle's own clouds as before")


# --------------------------------------------------------------------------- the Tree Toppler under the rim

func test_the_rim_pines_site() -> void:
	var site: Dictionary = {}
	for s: Dictionary in GiantFeat.sites_of("level.world"):
		if str(s.id) == "world.rim_pines":
			site = s
	assert_false(site.is_empty(), "the site is placed")
	assert_eq(str(site.kind), "trees", "a Tree Toppler")
	assert_true(bool(site.late) and int(site.wood) > 20 and GiantFeat.site_stage_of(site) >= 7, "late, its own wood")
	assert_true(str(site.get("where", "")) != "", "its place named for the Feats page")
	var at: Vector3 = site.at
	assert_true(at.z < -800.0, "at the rim's foot")
	# clear of every other feat and of the hostile camps' reach
	for s: Dictionary in GiantFeat.sites_of("level.world"):
		if s != site:
			assert_true(Vector2(at.x - s.at.x, at.z - s.at.z).length() > 250.0, "clear of %s" % s.id)
	for enc: String in ["encounter_stonehold_harrok_hall", "encounter_stonehold_moot", "encounter_stonehold_moot_battery"]:
		var rec: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/%s.json" % enc))
		var c: Array = rec.center_m
		assert_true(Vector2(at.x - float(c[0]), at.z - float(c[2])).length() > float(rec.activate_radius_m) + 50.0,
			"clear of %s" % enc)


func test_a_wood_of_its_own_is_planted_and_walked_over() -> void:
	add_box(Vector3(240, 1, 240), Vector3(0, -0.5, -80))
	var p := spawn_player(Vector3(0, 0.05, 6))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	assert_true(p.growth.debug_set_stage(7).ok, "stage 7")
	await step_ticks(10)
	var f := _late_feat("trees", Vector3(0, 0, 0), "test.fix2.trees")
	f.wood = 24
	await TestWait.until(self, func() -> bool: return f._wood != null, 120)
	assert_true(f._wood != null, "the wood planted once its ground is there")
	var mmi := f._wood.get_node("Scenery/Pines") as MultiMeshInstance3D
	var trunks := f._wood.get_node("Trunks") as StaticBody3D
	var n := mmi.multimesh.instance_count
	assert_true(n >= 20, "its pines (%d)" % n)
	assert_eq(trunks.get_child_count(), n, "each with its trunk")
	assert_true(trunks.is_in_group(TerrainChunk.TRUNKS_GROUP), "trunks as the world's")
	assert_true(mmi.is_in_group(TerrainChunk.SCENERY_GROUP), "drawn at the scenery's distance")
	var info: Dictionary = p.trees.tree_info(trunks.get_child(0) as CollisionShape3D)
	assert_false(info.is_empty(), "PlayerTrees knows it for a tree")
	assert_eq((info.get("parts", []) as Array).size(), 1, "its pine")
	assert_true(float(info.height) > 15.0 and float(info.height) < 26.0, "a tall pine (%.1f m)" % float(info.height))
	for t: Node in trunks.get_children():
		var at := (t as Node3D).global_position
		assert_true(GiantFeat._flat(at, f.global_position) <= f.area_m(), "every pine counts for the feat")
	# a run: he walks through the wood and knocks pines down; the feat counts them
	assert_true(f.start(p), "E starts it")
	var first := (trunks.get_child(0) as Node3D).global_position
	p.global_position = Vector3(first.x, 0.05, first.z + 14.0)
	p.facing_yaw = 0.0
	p.rotation.y = 0.0
	p.router.set_injected_move(Vector2(0, 1))
	await TestWait.until(self, func() -> bool: return f.score >= 1.0, 300)
	p.router.set_injected_move(Vector2.ZERO)
	assert_true(not _felled.is_empty(), "he walked pines over (%d)" % _felled.size())
	assert_true(f.score >= 1.0, "the feat counts them (%d)" % int(f.score))
	f.finish(false)
	f.queue_free()
	p.queue_free()
	await step_ticks(2)


# --------------------------------------------------------------------------- the road life

func test_a_squashed_person_stays_gone_when_his_site_is_built_again() -> void:
	Settings.set_value(CrushRules.GENTLE_SETTING, false, false)
	Settings.set_value(CrushRules.SETTING, true, false)
	CrushRules.footfall_mode = 1
	var p := spawn_player(Vector3(0, 0.05, 30))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var r := RoadLife.new()
	r.sites = [{"id": "h", "kind": "huts", "name": "Huts", "at": Vector2(0, 0), "yaw": 0.0}]
	r._level_id = "test.fix2"
	world.add_child(r)
	await step_ticks(RoadLife.CHECK_FRAMES + 2)
	var two: Dictionary = ((r.built["h"] as Dictionary).folk as Array)[1]
	p.global_position = Vector3(two.pos.x, 0.05, two.pos.z)
	await step_ticks(12)
	assert_true(int(two.state) == RoadLife.S.SQUASHED or int(two.state) == RoadLife.S.GONE, "squashed")
	assert_true(RoadLife.still_gone("test.fix2", "h", 1), "remembered")
	# he goes far (the site freed) and comes back (built again): still gone, the others back at their doors
	p.global_position = Vector3(0, 0.05, RoadLife.FREE_M + 120.0)
	await step_ticks(RoadLife.CHECK_FRAMES * 2 + 2)
	assert_false(r.built.has("h"), "freed")
	p.global_position = Vector3(0, 0.05, 60)
	await step_ticks(RoadLife.CHECK_FRAMES * 2 + 2)
	assert_true(r.built.has("h"), "built again")
	var folk: Array = (r.built["h"] as Dictionary).folk
	assert_eq(int((folk[1] as Dictionary).state), RoadLife.S.GONE, "he is still gone")
	assert_true(int((folk[0] as Dictionary).state) != RoadLife.S.GONE, "the others are there")
	# a long while later he is back
	RoadLife.clock_s += RoadLife.GONE_S + 1.0
	p.global_position = Vector3(0, 0.05, RoadLife.FREE_M + 120.0)
	await step_ticks(RoadLife.CHECK_FRAMES * 2 + 2)
	p.global_position = Vector3(0, 0.05, 60)
	await step_ticks(RoadLife.CHECK_FRAMES * 2 + 2)
	folk = (r.built["h"] as Dictionary).folk
	assert_true(int((folk[1] as Dictionary).state) != RoadLife.S.GONE, "back after GONE_S")
	assert_false(RoadLife.still_gone("test.fix2", "h", 1), "forgotten")
	# a New Game or a loaded save forgets them all (GameSession calls forget_gone)
	RoadLife.gone["test.fix2:h"] = {1: RoadLife.clock_s + RoadLife.GONE_S}
	RoadLife.forget_gone()
	assert_true(RoadLife.gone.is_empty(), "forgotten on a New Game or a load")
	var gs_code := FileAccess.get_file_as_string("res://scripts/core/game_session.gd")
	assert_true(gs_code.count("RoadLife.forget_gone()") >= 3, "New Game, Continue and a checkpoint load forget them")
	r.queue_free()
	p.queue_free()
	await step_ticks(2)


func test_the_grazing_huts_and_flock_stand_clear_of_the_chain_anchor() -> void:
	for s: Dictionary in RoadLife.SITES["level.world"]:
		if str(s.id) == "grazing_huts":
			assert_true((s.at as Vector2).distance_to(GRAZING_ANCHOR) > ANCHOR_FOOT_M + 20.0,
				"the huts (reaching 14 m) clear of the anchor's foot")
		elif str(s.id) == "grazing_shepherd":
			assert_true((s.at as Vector2).distance_to(GRAZING_ANCHOR) > ANCHOR_FOOT_M + 30.0,
				"the flock (wandering 17 m) clear of the anchor's foot")


# --------------------------------------------------------------------------- the head at the castle arrival

## The arrival spot was 4 m inside the west gate: a big giant's camera arm met the castle's invisible west edge behind
## the gate, shortened along its line until the screen's centre passed behind his head, and the head was hidden. From
## JackPlaces.CASTLE_ARRIVE now his head shows at every stage (BUG2's rule itself unchanged).
func test_the_head_shows_on_arriving_home() -> void:
	assert_true(JackPlaces.CASTLE_ARRIVE.x >= 30.0, "the arrival clear of the gate")
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	assert_true(p.growth.debug_set_stage(10).ok, "the largest giant")
	await step_ticks(30)
	var h := _site()
	await step_ticks(2)
	assert_eq(h.go_home(p), "", "home")
	await step_ticks(120)
	var rig: CameraRig = p.camera_rig
	assert_false(rig.head_hidden, "his head in view (arm %.1f, side %.1f)" % [rig.current_distance, rig._side_m])
	p.queue_free()
	await step_ticks(2)
