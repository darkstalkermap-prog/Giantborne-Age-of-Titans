extends RefCounted
## Builder (F1; after e4_world.gd in build_scenes' BUILDERS): the Worldbreaker.
##   scenes/enemies/worldbreaker.tscn   WorldbreakerEnemy (enemy.worldbreaker): the Worldbreaker, 80 m (G1-1) - his hurtboxes and
##                                      lock anchors over his own body (the boxes in the Stormcaller's frame carried up
##                                      by K), each following his own kneel (WorldbreakerClips' kneel pose solved on the
##                                      skeleton: the heart comes down into a stage-10 giant's reach), the heart's box
##                                      inside the breaststone's (out of the world until it breaks: WorldbreakerEnemy),
##                                      his capsule; his rig (WorldbreakerRig).
##   scenes/test/worldbreaker_test.tscn the Horns' foot test arena (TitanArenaTest; --titan-stage=N): frost-bitten ground
##                                      in a ring of rock 186 m round, a cliff along its north side, the titan north, the
##                                      giant south, the BossArena and the titan navmesh.

const BB := preload("res://tools/builders/big.gd")
const T := preload("res://tools/builders/titans.gd")

const S_WB := "res://scripts/actors/worldbreaker_enemy.gd"
const S_WB_RIG := "res://scripts/presentation/worldbreaker_rig.gd"
const WORLDBREAKER := "res://scenes/enemies/worldbreaker.tscn"
const WB_TEST := "res://scenes/test/worldbreaker_test.tscn"

const COLORS := {"f1_frost": Color(0.52, 0.53, 0.52), "f1_rock": Color(0.34, 0.34, 0.35), "f1_turf": Color(0.35, 0.37, 0.32)}

## His size over the Stormcaller's frame (whose skeleton carries his body).
## G1 (decision G1-1): 80 m - every box, anchor and kneel position below is carried by K = WorldbreakerModel.SCALE.
const K := WorldbreakerModel.SCALE
const RADIUS := 9.0 * WorldbreakerModel.SIZE
const HEIGHT := WorldbreakerModel.HEIGHT_M
## His hurtboxes in the model's frame (the Stormcaller's 34 m, facing +Z, his left +X): [node, region, centre, size,
## bone it follows into the kneel, anchor name ("" none), anchor point].
const BOXES := [
	["Head", "head", Vector3(0, 32.6, 0.7), Vector3(3.8, 4.2, 3.8), "head", "PlateCrown", Vector3(0, 33.7, 1.9)],
	["ShoulderL", "shoulder_l", Vector3(2.9, 28.9, -0.4), Vector3(3.8, 3.4, 4.2), "spine_03", "PlateMantleL",
		Vector3(3.0, 30.0, 0.4)],
	["ShoulderR", "shoulder_r", Vector3(-2.9, 28.9, -0.4), Vector3(3.8, 3.4, 4.2), "spine_03", "PlateMantleR",
		Vector3(-3.0, 30.0, 0.4)],
	["Chest", "chest", Vector3(0, 25.4, 2.4), Vector3(5.2, 5.0, 2.8), "spine_03", "PlateBreast", Vector3(0, 25.4, 3.9)],
	["Heart", "heart", Vector3(0, 24.9, 2.3), Vector3(2.8, 3.0, 2.4), "spine_03", "PlateHeart", Vector3(0, 24.9, 3.1)],
	["Back", "back", Vector3(0, 25.0, -2.0), Vector3(7.6, 8.0, 3.0), "spine_03", "", Vector3.ZERO],
	["Torso", "torso", Vector3(0, 21.3, 0.2), Vector3(7.0, 5.6, 5.0), "spine_02", "Torso", Vector3(0, 21.9, 2.4)],
	["ArmL", "arm_l", Vector3(6.2, 23.4, 2.0), Vector3(3.4, 9.0, 5.0), "upperarm_l", "", Vector3.ZERO],
	["ArmR", "arm_r", Vector3(-6.2, 23.4, 2.0), Vector3(3.4, 9.0, 5.0), "upperarm_r", "", Vector3.ZERO],
	["Legs", "legs", Vector3(0, 13.4, 0.2), Vector3(8.6, 9.6, 4.6), "pelvis", "", Vector3.ZERO],
	["ShinL", "shin_l", Vector3(3.4, 5.4, 0.4), Vector3(3.3, 7.8, 3.5), "calf_l", "PlateShinL", Vector3(3.4, 5.2, 1.9)],
	["ShinR", "shin_r", Vector3(-3.4, 5.4, 0.4), Vector3(3.3, 7.8, 3.5), "calf_r", "PlateShinR", Vector3(-3.4, 5.2, 1.9)],
]
## The knee anchors (A4's: the lock's fallback low points).
const KNEES := [["KneeL", Vector3(3.0, 10.2, 1.6), "calf_l"], ["KneeR", Vector3(-3.0, 10.2, 1.6), "calf_r"]]

## The Horns' foot test arena.
const WB_ID := "test.horns.worldbreaker"
const ENGAGE_ID := "test.area.horns_engage"
## (G1: carried up with him, 4/3 of F1's ring: the room round him what it was against his size)
const ARENA_RADIUS := 186.0
const PLAYER_AT := Vector3(0, 0.05, 120)
const TITAN_AT := Vector3(0, 0.05, -80)
const STONES := [
	["Cliff", Vector3(293, 80, 27), Vector3(0, 0, -170), 0.0],
	["CragW", Vector3(35, 27, 24), Vector3(-147, 0, -80), 30.0],
	["CragE", Vector3(29, 21, 21), Vector3(149, 0, -53), -25.0],
	["Boulder", Vector3(12, 8, 10), Vector3(115, 0, 93), 25.0],
]


static func build_all(kit: SceneKit) -> void:
	for c: String in COLORS:
		if not kit.mats.has(c):
			var m := StandardMaterial3D.new()
			m.albedo_color = COLORS[c]
			m.roughness = 0.95
			kit.mats[c] = m
	kit.save(build_worldbreaker(kit), WORLDBREAKER)
	var level := build_test(kit)
	if level != null:
		kit.save(level, WB_TEST)


## Model space (+Z his front) to the actor's (-Z his front), carried up to his size.
static func actor_point(model_p: Vector3) -> Vector3:
	return T._snapv(Vector3(-model_p.x, model_p.y, -model_p.z) * K)


static func _kneel_frames() -> Dictionary:
	var e := StormcallerModel.entry()
	if e.is_empty() or not ResourceLoader.exists(str(e.get("scene", ""))):
		return {}
	var inst := (load(str(e.scene)) as PackedScene).instantiate()
	var sk: Skeleton3D = null
	for n in inst.find_children("*", "Skeleton3D", true, false):
		sk = n as Skeleton3D
		break
	var out := {}
	if sk != null:
		var solver := WorldbreakerClips.new(sk)
		var knelt := solver.solve_global(WorldbreakerClips.kneel_pose())
		for b: String in WorldbreakerClips.BONES:
			var i := sk.find_bone(b)
			if i >= 0 and knelt.has(b):
				out[b] = (knelt[b] as Transform3D) * sk.get_bone_global_rest(i).affine_inverse()
	inst.free()
	return out


## A node's kneeling place (its `kneel_position` meta): its model point carried by its bone's motion into his kneel.
static func _kneel(n: Node3D, model_p: Vector3, bone: String, frames: Dictionary) -> void:
	if not frames.has(bone):
		return
	var q := (frames[bone] as Transform3D) * model_p
	n.set_meta(TitanEnemy.KNEEL_META, actor_point(q))


static func build_worldbreaker(kit: SceneKit) -> Node:
	var root := CharacterBody3D.new()
	root.name = "Worldbreaker"
	kit.scripted(root, S_WB, {"entity_id": "worldbreaker_01"})
	root.collision_layer = SceneKit.L_ACTORS
	root.collision_mask = SceneKit.ACTOR_MASK
	var cs := CollisionShape3D.new()
	cs.name = "BodyShape"
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = HEIGHT
	cs.shape = cap
	cs.position = Vector3(0, HEIGHT * 0.5, 0)
	root.add_child(cs)
	root.add_child(kit.combat_entity("worldbreaker_01", "enemy.worldbreaker", 2))
	var frames := _kneel_frames()
	var anchors := kit.n3("Anchors")
	var hb := kit.n3("Hurtboxes")
	for spec: Array in BOXES:
		var size: Vector3 = spec[3]
		var box: Node3D = kit.hurtbox(str(spec[0]), str(spec[1]), kit.box_shape(T._snapv(size * K)), actor_point(spec[2]))
		_kneel(box, spec[2], str(spec[4]), frames)
		hb.add_child(box)
		if str(spec[5]) != "":
			var m: Node3D = kit.marker(str(spec[5]), actor_point(spec[6]))
			_kneel(m, spec[6], str(spec[4]), frames)
			anchors.add_child(m)
	for k: Array in KNEES:
		var m: Node3D = kit.marker(str(k[0]), actor_point(k[1]))
		_kneel(m, k[1], str(k[2]), frames)
		anchors.add_child(m)
	root.add_child(anchors)
	root.add_child(hb)
	var agent := NavigationAgent3D.new()
	agent.name = "NavAgent"
	root.add_child(agent)
	var visual := kit.n3("Visual")
	kit.scripted(visual, S_WB_RIG, {"body_path": NodePath("Body"), "stride_length_m": 17.0 * K * 0.5})
	visual.add_child(kit.n3("Body"))
	visual.add_child(kit.lod_proxy(Vector3(16.0 * WorldbreakerModel.SIZE, HEIGHT, 9.0 * WorldbreakerModel.SIZE), Vector3(0, HEIGHT * 0.5, 0), "f1_rock"))
	root.add_child(visual)
	return root


## The Horns' foot test arena: frost-bitten turf in a ring of rock under a cliff.
static func build_test(kit: SceneKit) -> Node:
	var player: Node3D = kit.instance(T.GIANT)
	var titan: Node3D = kit.instance(WORLDBREAKER)
	if player == null or titan == null:
		push_error("f1_titans: build the player scene first")
		for n: Node in [player, titan]:
			if n != null:
				n.free()
		return null
	var root := Node3D.new()
	root.name = "HornsTest"
	kit.scripted(root, T.S_LEVEL, {})
	T._environment(root)
	var floor_size := Vector3(680, 1, 680)
	var solids := BB.ring_solids(ARENA_RADIUS, 48.0, 68, floor_size, [[90.0, 26.0]])
	for sd: Dictionary in solids:
		sd["mat"] = "f1_rock" if str(sd.name) != "Floor" else "f1_turf"
	for spec: Array in STONES:
		var size: Vector3 = spec[1]
		solids.append({"name": str(spec[0]), "shape": "box",
			"xform": Transform3D(Basis(Vector3.UP, deg_to_rad(float(spec[3]))), (spec[2] as Vector3) + Vector3.UP * size.y * 0.5),
			"size": size, "mat": "f1_rock", "nav": "obstacle"})
	BB._add_solids(kit, root, solids, floor_size)
	var floor_mesh := root.get_node_or_null("Geometry/Floor/Mesh") as MeshInstance3D
	if floor_mesh != null:
		floor_mesh.material_override = kit.mats["f1_turf"]
	BB._add_nav(kit, root, solids, [BB.NAV_TITAN])
	root.add_child(BB._engage_trigger(kit, ENGAGE_ID, Vector3(0, 0, ARENA_RADIUS - 16.0), Vector3(40, 40, 8)))
	var arena := kit.n3("BossArena")
	kit.scripted(arena, T.S_ARENA, {"boss_id": WB_ID, "encounter_id": "", "engage_area_id": ENGAGE_ID,
		"gate_path": NodePath(""), "pillars_path": NodePath(""), "inner_radius_m": ARENA_RADIUS,
		"defeated_flag": "test.horns.defeated"})
	root.add_child(arena)
	root.add_child(kit.scripted(kit.n3("DebrisPool"), T.S_DEBRIS))
	titan.name = "Worldbreaker"
	titan.set("entity_id", WB_ID)
	titan.position = TITAN_AT
	titan.rotation.y = PI
	root.add_child(titan)
	BB._place_player(kit, root, player, PLAYER_AT, 0.0)
	BB._sign(kit, root, "HORNS TEST: the Worldbreaker (--titan-stage=N; default 10)", PLAYER_AT + Vector3(0, 12, -8))
	return root
