extends IntegrationSuite
## H5 (the owner: "Shrine of the Standing Stone the Giant gets stuck at Stage 9"): the Standing Stones' twelve
## stones stood evenly round a 34 m ring, 12.6 m apart - narrower than a stage-9 giant (13.8 m across) or a
## stage-10 one (16.7 m) - and the shrine, its spawn point and its pad stand inside the ring: a stage-9 or -10
## giant who woke there (a respawn, a fast travel, a load) or came in at stage 8 could not leave in any
## direction (he walked 24-29 m from the middle and stopped on the stones). The ring now stands as six close-set
## trilithons (`pair_deg` 10) with six 23 m openings between them, turned (`turn_deg` -15) so that the shrine's
## front and the Ironway's side are openings.
##   * the Standing Stones: a giant of every stage 1-10 wakes there clear of every solid; stages 8, 9 and 10
##     walk out of the ring towards each of twelve bearings (through the nearest opening) and in from six;
##   * every shrine, waystone and checkpoint of the world (its index), at every stage 7-10 that may arrive
##     there: the giant put where a respawn puts him overlaps no solid and walks three of his own widths away
##     in some direction.

const SCENE := "res://scenes/world/world.tscn"
const STONES := "world.shrine.stones"
const STONES_AT := Vector2(-300, -600)
const RING_R := 34.0
## The six openings' bearings (degrees from +x toward +z): between the trilithons at 0, 60, ..., 300.
const OPENINGS := [30.0, 90.0, 150.0, 210.0, 270.0, 330.0]

var w: WorldRoot = null
var _stage_saved := 1


func after_each() -> void:
	GameSession.character["growth_stage"] = _stage_saved
	w = null
	await super()


static func _profile_of_stage(stage: int) -> Dictionary:
	for rec: Dictionary in GameData.records_of_type("growth_profile"):
		if int(rec.get("stage", 0)) == stage:
			return rec
	return {}


func _world() -> GiantPlayer:
	_stage_saved = int(GameSession.character.get("growth_stage", 1))
	w = (load(SCENE) as PackedScene).instantiate() as WorldRoot
	world.add_child(w)
	w.streamer.deterministic = true
	TestSpawn.disable_all_ai(w)
	for d in w.find_children("*", "EncounterDirector", true, false):
		(d as EncounterDirector).max_active_enemies = 0
	var p := w.player()
	p.router.use_injection = true
	p.entity.apply_status("status.debug_invulnerable", NAN, -1.0, "test")
	return p


func _load_at(at: Vector3) -> void:
	var p := w.player()
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.global_position = Vector3(at.x, 400.0, at.z)
	var guard := 0
	while not w.streamer.ring_ready(at) and guard < 900:
		w.streamer.load_ring_slice(at)
		await step_ticks(1)
		guard += 1
	await step_ticks(10)


## Puts the giant of `stage` where a respawn at `id` puts him (GameSession.respawn_transform: the marker's
## spawn transform, out of a shrine's stone for a broad giant), lets him settle; the overlap ("" when clear).
func _respawn(p: GiantPlayer, id: String, stage: int) -> String:
	p.set_profile(_profile_of_stage(stage))
	GameSession.character["growth_stage"] = stage
	var t := GameSession.respawn_transform(id)
	if not t.origin.is_finite():
		return "no respawn transform"
	GameSession.place_player(p, t)
	p.process_mode = Node.PROCESS_MODE_INHERIT
	await step_ticks(20)
	var r: Dictionary = p.growth.check_clearance(p.profile)
	return "" if bool(r.ok) else "overlaps %s" % r.get("blocker", r.get("reason", ""))


## Walks the giant towards `to` (horizontally) with the stick until he is within `tol` of it; false when he
## stops making progress (under 0.5 m in two seconds) or runs out of `max_s`.
func _walk_to(p: GiantPlayer, to: Vector3, tol: float, max_s: float) -> bool:
	var last := p.global_position
	for t in int(max_s * 60.0):
		var d := to - p.global_position
		d.y = 0.0
		if d.length() <= tol:
			p.router.set_injected_move(Vector2.ZERO)
			return true
		p.camera_rig.yaw = TargetingRules.yaw_of(d)
		p.router.set_injected_move(Vector2(0, 1))
		await step_ticks(1)
		if t % 120 == 119:
			if p.global_position.distance_to(last) < 0.5:
				break
			last = p.global_position
	p.router.set_injected_move(Vector2.ZERO)
	return false


## True when the giant, from where he stands, walks three of his own widths away in some direction (his
## facing first, then twelve bearings); he is put back where he stood after every try.
func _walks_away(p: GiantPlayer) -> bool:
	var start := p.global_position
	var r := float(p.profile.get("capsule_radius_m", 0.85))
	var need := 6.0 * r
	var dirs: Array = [-p.global_transform.basis.z]
	for k in 12:
		dirs.append(Vector3(cos(TAU * k / 12.0), 0.0, sin(TAU * k / 12.0)))
	var speed := float(p.profile.get("walk_speed_mps", 5.0))
	for dv: Vector3 in dirs:
		var dir := Vector3(dv.x, 0.0, dv.z).normalized()
		GameSession.place_player(p, Transform3D(Basis(), start))
		await step_ticks(2)
		await _walk_to(p, start + dir * (need + 1.0), 1.0, need / speed + 3.0)
		var moved := Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length()
		if moved >= need:
			GameSession.place_player(p, Transform3D(Basis(), start))
			return true
	GameSession.place_player(p, Transform3D(Basis(), start))
	return false


func test_the_standing_stones_let_every_stage_out() -> void:
	var p := _world()
	var mid := Vector3(STONES_AT.x, 0.0, STONES_AT.y)
	await _load_at(mid)
	assert_true(GameSession.find_checkpoint(STONES) != null, "the Standing Stones' shrine is loaded")
	for stage in range(1, 11):
		var why := await _respawn(p, STONES, stage)
		assert_eq(why, "", "a stage-%d giant wakes at the Standing Stones clear of every solid" % stage)
	var stuck := PackedStringArray()
	for stage: int in [8, 9, 10]:
		var r := float(_profile_of_stage(stage).get("capsule_radius_m", 1.0))
		# out: from where he wakes, towards twelve bearings 90 m from the middle, through the nearest opening
		for k in 12:
			var bearing := 30.0 * k
			await _respawn(p, STONES, stage)
			var best: float = OPENINGS[0]
			for o: float in OPENINGS:
				if absf(angle_difference(deg_to_rad(o), deg_to_rad(bearing))) < absf(angle_difference(deg_to_rad(best), deg_to_rad(bearing))):
					best = o
			var route: Array = []
			if best > 180.0:   # the openings behind the shrine's stone: round it first, on the near side
				route.append(_on_ring(mid, 0.0 if best > 270.0 or best == 270.0 else 180.0, 20.0))
			route.append(_on_ring(mid, best, RING_R - r - 2.0))
			route.append(_on_ring(mid, best, RING_R + r + 4.0))
			route.append(_on_ring(mid, best, 70.0))
			route.append(_on_ring(mid, bearing, 90.0))
			var ok := true
			for to: Vector3 in route:
				if ok:
					ok = await _walk_to(p, to, 2.5, 20.0)
			if not ok:
				stuck.append("stage %d out towards %d deg: stopped at %s" % [stage, bearing, p.global_position])
		# in: from 80 m out on each opening's bearing to the shrine's reach (its activation radius, 14 m)
		for o: float in OPENINGS:
			var from := mid + Vector3(cos(deg_to_rad(o)), 0, sin(deg_to_rad(o))) * 80.0
			p.set_profile(_profile_of_stage(stage))
			GameSession.place_player(p, Transform3D(Basis(), Vector3(from.x, _ground_y(from) + 0.1, from.z)))
			await step_ticks(10)
			var ok: bool = await _walk_to(p, mid + Vector3(cos(deg_to_rad(o)), 0, sin(deg_to_rad(o))) * 12.0, 2.0, 25.0)
			if not ok:
				stuck.append("stage %d in from %d deg: stopped at %s" % [stage, o, p.global_position])
	p.process_mode = Node.PROCESS_MODE_DISABLED
	assert_eq(stuck, PackedStringArray(), "stages 8-10 walk out of the Standing Stones towards every bearing and in from every opening")


static func _on_ring(mid: Vector3, bearing_deg: float, radius: float) -> Vector3:
	return mid + Vector3(cos(deg_to_rad(bearing_deg)), 0.0, sin(deg_to_rad(bearing_deg))) * radius


func _ground_y(at: Vector3) -> float:
	var space := (w as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 600.0, at.z), Vector3(at.x, -100.0, at.z))
	q.collision_mask = HitQueryAdapter.LAYER_WORLD
	var hit := space.intersect_ray(q)
	return float((hit.position as Vector3).y) if not hit.is_empty() else at.y


func test_every_respawn_point_lets_a_great_giant_go() -> void:
	var p := _world()
	var idx := WorldIndex.for_level("level.world")
	var ids := idx.checkpoint_ids()
	assert_true(ids.size() >= 29, "the world's shrines, waystones and checkpoints (%d)" % ids.size())
	var bad := PackedStringArray()
	var tried := 0
	for id in ids:
		await _load_at(idx.position_of(id))
		if GameSession.find_checkpoint(id) == null:
			bad.append("%s: not loaded" % id)
			continue
		for stage in range(7, 11):
			if idx.max_stage_of(id) < stage:
				continue
			tried += 1
			var why := await _respawn(p, id, stage)
			if why != "":
				bad.append("%s stage %d: %s" % [id, stage, why])
			elif not await _walks_away(p):
				bad.append("%s stage %d: cannot walk three widths away from %s" % [id, stage, p.global_position])
			p.process_mode = Node.PROCESS_MODE_DISABLED
	print("    test_h5_shrine_sweep: %d checkpoints, %d stage arrivals tried" % [ids.size(), tried])
	assert_true(tried >= 100, "every checkpoint was tried at the stages that may arrive there (%d)" % tried)
	assert_eq(bad, PackedStringArray(), "every shrine, waystone and checkpoint lets a stage 7-10 giant wake clear and walk away")
