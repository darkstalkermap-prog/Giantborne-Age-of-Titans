extends IntegrationSuite
## HOME3 (docs/systems/HOME3.md): the cloud castle made bigger and the trophies made the slain titans' heads.
##   * the castle 1.8 times its old size every way (JackPlaces.CASTLE_SCALE), its hall, plinths, standards and banners
##     with it;
##   * every titan in the roster has a head (or, if his head would not come out cleanly, a statue) cut from his own
##     model and kept under assets/home/heads/;
##   * a slain titan's head stands mounted on his plinth, facing down the nave, his relic small at the plinth's foot;
##     a titan still to hunt shows a dim see-through silhouette of his head and "Still out there";
##   * a head newly mounted flares as he first sees it and comes down onto its collar;
##   * on arriving home, and down the nave, his camera has its room at every stage;
##   * a save made at home still wakes him at home.

const FLOW := "res://scenes/test/flow_test_level.tscn"
## The castle's old plan (HOME2): 150 m long, 72 m wide; its plinths' tops 19.7 m up.
const OLD_LENGTH_M := 150.0
const OLD_TOP_Y := 19.7

var _holder: Node3D = null
var level: Node3D = null
var player: GiantPlayer = null


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()


func after_each() -> void:
	for n: Node in [_holder, level]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_holder = null
	level = null
	player = null
	await get_tree().process_frame
	GameSession.expansion = ExpansionState.defaults()
	await super()


func _site() -> HomeSite:
	_holder = Node3D.new()
	world.add_child(_holder)
	var b := BeanstalkSite.new()
	_holder.add_child(b)
	b.refresh(false)
	var h := HomeSite.new()
	_holder.add_child(h)
	return h


func _slay(titan: String) -> void:
	WorldState.set_flag("boss.%s.defeated" % titan, true)
	TitanTrophy.grant(GameSession.expansion.equipment, "titan." + titan)


func _flares(h: HomeSite) -> int:
	var n := 0
	for c: Node in h.hall.get_children():
		if c.name.begins_with("Flare") and not c.name.begins_with("FlareRing") and not c.is_queued_for_deletion():
			n += 1
	return n


static func _head_of(holder: Node3D) -> MeshInstance3D:
	return holder.get_node_or_null("Head") as MeshInstance3D if holder != null else null


# --------------------------------------------------------------------------- the castle grown

func test_the_castle_and_its_hall_are_bigger() -> void:
	assert_true(JackPlaces.CASTLE_SCALE >= 1.6 and JackPlaces.CASTLE_SCALE <= 2.0, "1.6 to 2 times as big")
	var castle := CloudCastle.new()
	add_child(castle)
	var box := castle.stone_mesh.mesh.get_aabb()
	assert_true(box.size.x > OLD_LENGTH_M * 1.6, "the hall is longer (%.0f m)" % box.size.x)
	# (the plan scales about its west gate's middle: the gate stays where the stalk meets the castle)
	var gate := JackPlaces.castle_point(Vector3(JackPlaces.CASTLE_ANCHOR.x, 0.0, JackPlaces.CASTLE_ANCHOR.y))
	assert_true(gate.is_equal_approx(JackPlaces.ROOT + Vector3(JackPlaces.CASTLE_ANCHOR.x, JackStory.CASTLE_RISE_M,
		JackPlaces.CASTLE_ANCHOR.y)), "the gate where it was")
	var far := JackPlaces.castle_point(Vector3(JackPlaces.CASTLE_MAX.x, 0, JackPlaces.CASTLE_MAX.y))
	assert_near(far.x - gate.x, (JackPlaces.CASTLE_MAX.x - JackPlaces.CASTLE_ANCHOR.x) * JackPlaces.CASTLE_SCALE, 0.01,
		"the plan scaled")
	assert_true(JackPlaces.castle_plan(far).is_equal_approx(Vector3(JackPlaces.CASTLE_MAX.x, 0, JackPlaces.CASTLE_MAX.y)),
		"and back")
	castle.queue_free()
	assert_true(HomeHall.TOP_Y > OLD_TOP_Y * 1.4, "the plinths taller (%.1f m)" % HomeHall.TOP_Y)
	assert_true(HomeHall.POLE_H > 44.0 * 1.6, "the standards taller")


# --------------------------------------------------------------------------- the heads

func test_every_titan_has_a_head_from_his_own_model() -> void:
	var roster := ExpansionState.roster()
	assert_eq(roster.size(), 10, "ten titans")
	for t: Dictionary in roster:
		var id := str(t.id)
		assert_true(HomeHeads.SOURCES.has(id), "%s: where his head comes from" % id)
		var src: Dictionary = HomeHeads.SOURCES.get(id, {})
		assert_true(ResourceLoader.exists(str(src.get("scene", ""))), "%s: his own model's file" % id)
		var m := HomeHeads.mesh_of(id)
		assert_true(m != null, "%s: his head's file" % id)
		if m == null:
			continue
		assert_eq(str(m.get_meta("titan", "")), id, "%s: the file is his" % id)
		assert_true(HomeHeads.kind_of(id) in ["head", "statue"], "%s: a head or a statue" % id)
		assert_true(m.get_aabb().size.y > 9.0, "%s: big (%.1f m)" % [id, m.get_aabb().size.y])
		assert_true(m.get_surface_count() >= 1 and m.get_surface_count() <= 8, "%s: a few surfaces" % id)
		# (a head's crown stands its display height over the cut; a statue's whole height)
		var tall := m.get_aabb().end.y if HomeHeads.kind_of(id) == "head" else m.get_aabb().size.y
		assert_near(tall, HomeHeads.height_m(id, HomeHeads.kind_of(id)), 0.05, "%s: its display height" % id)


func test_a_slain_titans_head_is_mounted_and_one_still_to_hunt_is_a_silhouette() -> void:
	_slay("stoneback")
	_slay("frostbound")
	var h := _site()
	await step_ticks(2)
	var hall := h.hall
	assert_eq(hall.shown_count(), 2, "two heads mounted")
	assert_eq(hall.ghost_count(), 8, "eight silhouettes")
	assert_eq(hall.relic_count(), 2, "and the two relics at their plinths' feet")
	var trophy: Node3D = hall.plinths[0].trophy
	var head := _head_of(trophy)
	assert_true(head != null and head.mesh == HomeHeads.mesh_of("titan.stoneback"), "Stoneback's own head")
	var mat := head.get_surface_override_material(0) as ShaderMaterial if head != null else null
	assert_true(mat != null and mat.shader.resource_path == HomeHeads.SHADER, "in the trophy's light")
	var at: Vector3 = hall.plinths[0].at
	assert_true(trophy.global_position.y - at.y > HomeHall.TOP_Y + 4.0, "standing over his plinth")
	var facing := trophy.global_transform.basis.z.normalized()
	assert_true(facing.dot(HomeHall._aisle(0)) > 0.6, "facing the nave")
	assert_true(facing.x < -0.1, "turned toward the gate he comes in by")
	assert_eq((hall.plinths[0].plaque as Label3D).text, "STONEBACK", "his name")
	assert_eq((hall.plinths[0].sub as Label3D).text, "%s\n%s" % [HomeHall.SLAIN, str(TitanTrophy.of("titan.stoneback").name)],
		"slain, and his relic")
	# still to hunt: the dim silhouette of his head
	var ghost: Node3D = hall.plinths[1].ghost
	assert_true(hall.plinths[1].trophy == null and ghost != null, "the Ogre King still out there")
	var g := _head_of(ghost)
	assert_true(g != null and g.mesh == HomeHeads.mesh_of("titan.ogre_king"), "his head's shape")
	var gm := g.material_override as StandardMaterial3D if g != null else null
	assert_true(gm != null and gm.albedo_color.a < 1.0 and gm.albedo_color.v < 0.7, "dim and see-through")
	assert_eq((hall.plinths[1].sub as Label3D).text, HomeHall.STILL_OUT, "still out there")
	# the relic worn: it leaves the plinth's foot, the head stays, the plaque says so
	assert_true(TitanTrophy.equip(GameSession.expansion.equipment, "titan.stoneback"), "worn")
	h.tick()
	assert_eq(hall.relic_count(), 1, "the relic on him")
	assert_true(hall.plinths[0].trophy == trophy, "his head stays")
	assert_eq((hall.plinths[0].sub as Label3D).text, HomeHall.WORN, "the plaque says he wears it")
	# heads are still: no per-frame work for them while he is away, and none of theirs at home
	assert_false(hall.is_processing(), "the hall is still while he is away")


func test_a_new_head_flares_and_settles_on_its_mount() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	_slay("cinder")
	_slay("stormcaller")
	var h := _site()
	await step_ticks(2)
	var rest := {}
	for i: int in [6, 7]:
		var trophy: Node3D = h.hall.plinths[i].trophy
		assert_true(trophy != null, "plinth %d: his head" % i)
		rest[i] = trophy.position
	assert_eq(h.go_home(p), "", "home")
	assert_eq(_flares(h), 1, "the first flares as he first sees it")
	assert_true((h.hall.plinths[6].trophy as Node3D).position.y > float(rest[6].y) + 1.0, "coming down onto its collar")
	await get_tree().create_timer(HomeSite.FLARE_GAP_S + 0.2).timeout
	assert_eq(_flares(h), 2, "then the next")
	assert_true((h.hall.plinths[7].trophy as Node3D).position.y > float(rest[7].y) + 0.5, "it too comes down")
	await get_tree().create_timer(HomeHall.FLARE_S + 0.4).timeout
	assert_eq(_flares(h), 0, "the flares are over")
	for i: int in [6, 7]:
		var trophy: Node3D = h.hall.plinths[i].trophy
		assert_true(trophy.position.is_equal_approx(rest[i]) and trophy.scale.is_equal_approx(Vector3.ONE),
			"plinth %d: settled on its mount (%s, not %s)" % [i, trophy.position, rest[i]])
	h.go_down(p)
	h.go_home(p)
	assert_eq(_flares(h), 0, "once")
	h.go_down(p)
	p.queue_free()
	await step_ticks(2)


# --------------------------------------------------------------------------- the camera has its room

func _camera_clear(p: GiantPlayer, where: String) -> void:
	var rig: CameraRig = p.camera_rig
	assert_false(rig.head_hidden, "%s, stage %d: his head in view" % [where, p.growth.stage()])
	assert_true(rig.current_distance > rig.desired_distance * 0.7,
		"%s, stage %d: the camera's arm not squeezed (%.1f of %.1f m)" % [where, p.growth.stage(), rig.current_distance,
		rig.desired_distance])


func test_the_camera_is_clear_on_arriving_and_in_the_nave_at_every_stage() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	_slay("stoneback")
	var h := _site()
	await step_ticks(2)
	var nave := Transform3D(Basis(Vector3.UP, -PI * 0.5), JackPlaces.castle_point(Vector3(80.0, 0.0, -4.0)) + Vector3(0, 0.3, 0))
	for stage: int in [1, 4, 7, 10]:
		if h.at_home(p):
			h.go_down(p)
			await step_ticks(10)
		if p.growth.stage() != stage:
			assert_true(p.growth.debug_set_stage(stage).ok, "stage %d" % stage)
		await step_ticks(30)
		assert_eq(h.go_home(p), "", "home at stage %d" % stage)
		await step_ticks(120)
		assert_true(h.at_home(p), "at home")
		_camera_clear(p, "arriving")
		GameSession.place_player(p, nave)
		await step_ticks(120)
		assert_true(h.at_home(p), "in the nave, at home")
		_camera_clear(p, "in the nave")
	h.go_down(p)
	p.queue_free()
	await step_ticks(2)


# --------------------------------------------------------------------------- a save made at home

func _load_level() -> void:
	level = (load(FLOW) as PackedScene).instantiate() as Node3D
	var b := BeanstalkSite.new()
	b.name = "BeanstalkSite"
	level.add_child(b)
	level.add_child(HomeSite.new())
	world.add_child(level)
	player = level.get_node("Player") as GiantPlayer
	player.router.use_injection = true
	GameSession.on_level_ready(level, player)


func test_a_save_made_in_the_bigger_hall_wakes_him_there() -> void:
	GameSession.test_checkpoints = true
	_load_level()
	await step_ticks(2)
	_slay("stoneback")
	var h := HomeSite.instance
	h.tick()
	await TestWait.until(self, func() -> bool: return player.is_on_floor(), 60)
	assert_eq(h.go_home(player), "", "home")
	await step_ticks(2)
	assert_true(bool(GameSession.take_checkpoint("test").ok), "saved at home")
	assert_true(bool(GameSession.checkpoint_doc.checkpoint.get("home", false)), "the save says he was home")
	GameSession.reload_checkpoint("debug")
	level.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_load_level()
	await step_ticks(2)
	h = HomeSite.instance
	assert_true(h.at_home(player), "he wakes at home (%s)" % player.global_position)
	assert_true(h.hall.plinths[0].trophy != null, "with Stoneback's head on its plinth")
	assert_eq(h.go_down(player), "", "and goes back down")
