extends IntegrationSuite
## H5 (the owner: "Hard to get to the trolls on top of the rock towards the end make it to where I can walk up"):
## the Hoar Crags' four frost trolls (encounter.hoarfell_frost_trolls, Last Hearth's deed "Drive the trolls off the
## Hoar Crags") stood on the crags' 55-degree east flank at 212-237 m; a giant of stage 7 or 10 walking from the
## nearest road got no higher than 191-194 m, 22-44 m short of them. A shelf at 222 m under the crest
## (world.json hoar_crags_shelf) and a scree slope up to it from the barrows' side (hoar_crags_scree, about 23
## degrees, 30 m wide) now take him there, and the trolls den on the shelf.
## On the real world (deterministic streaming, AI and spawns off): a giant at the stages each group is met walks
## with the stick from the road node nearest the group (the bot's road and titan-navmesh route) into melee range
## of every troll in turn - within 0.6 of his melee reach across the ground, his feet within a quarter of his
## height of the troll's. The Rimeglass's serac trolls and the Cairnlands' trolls (the other late placed troll
## groups) are checked the same way.

const SCENE := "res://scenes/world/world.tscn"
## encounter -> the stages it is met at (its region's stages, the largest giant included). H6: the frost trolls'
## scree (now a talus, decision H6-4) at every stage from 6 to 10.
const GROUPS := {
	"encounter.hoarfell_frost_trolls": [6, 7, 8, 9, 10],
	"encounter.hoarfell_serac_trolls": [7, 10],
	"encounter.stonehold_cairn_trolls": [5, 10],
}
const LEG_S := 50.0

var w: WorldRoot = null


func after_each() -> void:
	w = null
	await super()


static func _profile_of_stage(stage: int) -> Dictionary:
	for rec: Dictionary in GameData.records_of_type("growth_profile"):
		if int(rec.get("stage", 0)) == stage:
			return rec
	return {}


func _ground_y(at: Vector3) -> float:
	var space := (w as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 900.0, at.z), Vector3(at.x, -100.0, at.z))
	q.collision_mask = HitQueryAdapter.LAYER_WORLD
	var hit := space.intersect_ray(q)
	return float((hit.position as Vector3).y) if not hit.is_empty() else at.y


## Walks the giant with the stick along a BotRoute to `at` until he is in melee range of it; "" when he got
## there, else why not.
func _walk_into_reach(p: GiantPlayer, idx: WorldIndex, at: Vector3, stage: int) -> String:
	var route := BotRoute.new(idx, w)
	route.stage = stage
	route.layers = PlayerGrowth.nav_query_mask_for_stage(stage)
	route.plan(p.global_position, at)
	var reach := float(p.profile.get("melee_reach_m", 5.0)) * 0.6
	var tall := float(p.profile.get("height_m", 3.66)) * 0.25
	var last := p.global_position
	var stalls := 0
	var closest := INF
	for t in int(LEG_S * 60.0):
		var hd := Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length()
		var dy := absf(at.y - p.global_position.y)
		closest = minf(closest, hd)
		if hd <= reach and dy <= tall:
			p.router.set_injected_move(Vector2.ZERO)
			return ""
		var to := route.steer(p.global_position, t, w) - p.global_position
		to.y = 0.0
		if to.length() > 0.1:
			p.camera_rig.yaw = TargetingRules.yaw_of(to)
		p.router.set_injected_move(Vector2(0, 1))
		await step_ticks(1)
		if t % 180 == 179:
			stalls = stalls + 1 if p.global_position.distance_to(last) < 1.0 else 0
			last = p.global_position
			if stalls >= 3:
				break
	p.router.set_injected_move(Vector2.ZERO)
	return "stopped at %s, %.1f m across and %.1f m below at best/now (reach %.1f, height band %.1f)" % [
		p.global_position, closest, at.y - p.global_position.y, reach, tall]


func test_a_giant_walks_from_the_road_to_every_late_troll() -> void:
	w = (load(SCENE) as PackedScene).instantiate() as WorldRoot
	world.add_child(w)
	w.streamer.deterministic = true
	TestSpawn.disable_all_ai(w)
	for d in w.find_children("*", "EncounterDirector", true, false):
		(d as EncounterDirector).max_active_enemies = 0
	var p := w.player()
	p.router.use_injection = true
	p.entity.apply_status("status.debug_invulnerable", NAN, -1.0, "test")
	var idx := WorldIndex.for_level("level.world")
	var failed := PackedStringArray()
	var reached := 0
	for enc: String in GROUPS:
		var rec := GameData.get_record(enc)
		var c: Array = rec.center_m
		var centre := Vector3(float(c[0]), float(c[1]), float(c[2]))
		p.process_mode = Node.PROCESS_MODE_DISABLED
		p.global_position = Vector3(centre.x, 600.0, centre.z)
		var guard := 0
		while not w.streamer.ring_ready(centre) and guard < 900:
			w.streamer.load_ring_slice(centre)
			await step_ticks(1)
			guard += 1
		await step_ticks(10)
		for s: Dictionary in rec.spawns:
			var at := Vector3(float(s.position_m[0]), float(s.position_m[1]), float(s.position_m[2]))
			assert_near(at.y, _ground_y(at), 1.0, "%s stands on the ground (%.1f)" % [s.entity_id, _ground_y(at)])
		for stage: int in GROUPS[enc]:
			p.set_profile(_profile_of_stage(stage))
			var node := idx.road_nodes()[BotRoute.nearest_leavable_node(idx, centre, stage)]
			GameSession.place_player(p, Transform3D(Basis(), Vector3(node.x, _ground_y(node) + 0.2, node.z)))
			p.process_mode = Node.PROCESS_MODE_INHERIT
			await step_ticks(10)
			for s: Dictionary in rec.spawns:
				var at := Vector3(float(s.position_m[0]), float(s.position_m[1]), float(s.position_m[2]))
				var why := await _walk_into_reach(p, idx, at, stage)
				if why == "":
					reached += 1
				else:
					failed.append("stage %d to %s: %s" % [stage, s.entity_id, why])
			p.process_mode = Node.PROCESS_MODE_DISABLED
	print("    test_h5_troll_reach: %d troll approaches reached" % reached)
	assert_eq(failed, PackedStringArray(), "a giant walks from the nearest road into melee range of every late troll at the stages it is met")
