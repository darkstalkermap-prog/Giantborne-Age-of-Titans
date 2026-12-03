extends IntegrationSuite
## H6 (the owner: weak points "make sure they work"): every ring of stones in the world lets a great giant in and
## out. H5 opened the Standing Stones; the Ancestral Circle (ten stones evenly round a 28 m ring, 13.3 m apart) still
## shut out a stage-9 or -10 giant (13.8 m and 16.7 m across) with its cairn, its cache and its bell inside, and
## stopped one who came in smaller. It now stands as five close-set trilithons with ~24 m openings (decision H6-5).
##   * every ring the world's data builds (every `stone_circle` element and every ring of `column` pieces in
##     tools/data/world/*.json) is listed here, so a new ring is checked too;
##   * at every stage 7-10, through every opening the ring's own layout leaves wide enough for him (worked out
##     from the element as its builder lays it out), the giant walks from outside towards the middle until all of
##     him is inside the stones' line, and back out the same way until all of him is outside it (stepping
##     round a bell or a cairn standing just inside; where he goes once inside is the open ground's business);
##   * a ring with something inside it (a talker, a cache, a bell, a shrine, a throne) has at least one such opening
##     at every stage 7-10; a ring too small for him has nothing inside it to go to.

const SCENE := "res://scenes/world/world.tscn"
const DATA_DIR := "res://tools/data/world"
## ring id -> what stands inside it (world x, z) that a giant may want to reach; [] when nothing.
const RINGS := {
	"world.drowned.ancestral_circle": [[40, -92], [54, -78], [55, -95]],
	"world.drowned.bellframe": [],
	"world.stonehold.standing_stones": [[-300, -600]],
	"world.stonehold.moot_ring": [[0, -800], [0, -745]],
	"world.stonehold.cairnlands": [[130, -590]],
}
const STAGES := [7, 8, 9, 10]
## Room to spare in an opening beyond the giant's width.
const SPARE_M := 0.5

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


## Every ring element of the world's data: id -> the element.
static func ring_elements() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(DATA_DIR):
		if not f.ends_with(".json"):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_DIR.path_join(f)))
		if typeof(d) != TYPE_DICTIONARY or typeof(d.get("elements")) != TYPE_ARRAY:
			continue
		for el: Variant in d.elements:
			if typeof(el) != TYPE_DICTIONARY:
				continue
			var kind := str(el.get("kind", ""))
			if kind == "stone_circle" or (kind == "column" and not el.has("points") and el.has("radius")):
				out[str(el.get("id", ""))] = el
	return out


## The openings a ring element leaves: [[bearing (rad), clear width (m)]], as its builder lays it out
## (tools/world/kinds/stone_circle.gd; a ring of columns: its solids only stand a fifth of a stack high, below a
## stage-7 giant's step, so every bearing is open - eight are walked).
static func openings(el: Dictionary) -> Array:
	var r := float(el.get("radius", 30.0))
	if str(el.get("kind", "")) == "column":
		var all: Array = []
		for k in 8:
			all.append([TAU * k / 8.0, 2.0 * r])
		return all
	if str(el.get("style", "")) == "ring_wall":
		var gates: Array = []
		for g: Variant in el.get("gates", []):
			gates.append([deg_to_rad(float(g)), float(el.get("gate_m", 16.0))])
		return gates
	var n := int(el.get("count", 12))
	var sw := float((el.get("size", [4, 12, 2]) as Array)[0])
	var pair := deg_to_rad(float(el.get("pair_deg", 0.0))) if str(el.get("style", "")) == "trilithon" else 0.0
	var turn := deg_to_rad(float(el.get("turn_deg", 0.0)))
	var stones: Array = []
	for k in n:
		var a := TAU * k / n + turn
		if pair > 0.0:
			a = TAU * (k - k % 2 + 0.5) / n + turn + (pair * 0.5 if k % 2 else -pair * 0.5)
		stones.append(fposmod(a, TAU))
	stones.sort()
	var out: Array = []
	for i in stones.size():
		var a0: float = stones[i]
		var a1: float = stones[(i + 1) % stones.size()] + (TAU if i == stones.size() - 1 else 0.0)
		var gap := a1 - a0
		out.append([fposmod(a0 + gap * 0.5, TAU), 2.0 * r * sin(gap * 0.5) - sw])
	return out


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


func _ground_y(at: Vector3) -> float:
	var space := (w as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 600.0, at.z), Vector3(at.x, -100.0, at.z))
	q.collision_mask = HitQueryAdapter.LAYER_WORLD
	var hit := space.intersect_ray(q)
	return float((hit.position as Vector3).y) if not hit.is_empty() else at.y


## Puts the giant at `at` (on the ground); "" when he overlaps nothing there.
func _put(p: GiantPlayer, at: Vector3) -> String:
	GameSession.place_player(p, Transform3D(Basis(), Vector3(at.x, _ground_y(at) + 0.1, at.z)))
	p.process_mode = Node.PROCESS_MODE_INHERIT
	await step_ticks(8)
	var r: Dictionary = p.growth.check_clearance(p.profile)
	return "" if bool(r.ok) else str(r.get("blocker", r.get("reason", "blocked")))


## Walks towards `to` until his whole body is past the ring's line - within `inner` of the middle `c` when going in
## (inner > 0), beyond -inner when going out (inner < 0); false when he stops making progress first.
func _cross(p: GiantPlayer, c: Vector3, to: Vector3, inner: float, max_s: float) -> bool:
	var last := p.global_position
	for t in int(max_s * 60.0):
		var from_c := Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length()
		if (inner > 0.0 and from_c <= inner) or (inner < 0.0 and from_c >= -inner):
			p.router.set_injected_move(Vector2.ZERO)
			return true
		var d := to - p.global_position
		d.y = 0.0
		p.camera_rig.yaw = TargetingRules.yaw_of(d)
		p.router.set_injected_move(Vector2(0, 1))
		await step_ticks(1)
		if t % 120 == 119:
			if p.global_position.distance_to(last) < 0.5:
				break
			last = p.global_position
	p.router.set_injected_move(Vector2.ZERO)
	return false


static func _at(c: Vector3, bearing: float, radius: float) -> Vector3:
	return c + Vector3(cos(bearing), 0.0, sin(bearing)) * radius


func test_every_ring_of_the_world_is_checked() -> void:
	var els := ring_elements()
	assert_true(els.size() >= 5, "the world's rings of stones (%d)" % els.size())
	for id: String in els:
		assert_true(RINGS.has(id), "the ring %s is checked here" % id)
	for id: String in RINGS:
		assert_true(els.has(id), "the ring %s is in the world's data" % id)
	# the Ancestral Circle at the owner's stages: five openings, each wider than a stage-10 giant
	var wide := 0
	for o: Array in openings(els.get("world.drowned.ancestral_circle", {})):
		if float(o[1]) >= 2.0 * 8.36 + SPARE_M:
			wide += 1
	assert_eq(wide, 5, "the Ancestral Circle leaves five openings a stage-10 giant fits through")


func test_great_giants_walk_in_and_out_of_every_ring() -> void:
	var p := _world()
	var els := ring_elements()
	var bad := PackedStringArray()
	var walks := 0
	for id: String in RINGS:
		var el: Dictionary = els.get(id, {})
		if el.is_empty():
			continue
		var pos: Array = el.pos
		var c := Vector3(float(pos[0]), 0.0, float(pos[1]))
		var r := float(el.get("radius", 30.0))
		var inside: Array = RINGS[id]
		await _load_at(c)
		for stage: int in STAGES:
			p.set_profile(_profile_of_stage(stage))
			GameSession.character["growth_stage"] = stage
			var cap := float(_profile_of_stage(stage).get("capsule_radius_m", 1.0))
			var fit: Array = []
			for o: Array in openings(el):
				if float(o[1]) >= 2.0 * cap + SPARE_M:
					fit.append(o)
			if fit.is_empty():
				if not inside.is_empty():
					bad.append("%s stage %d: no opening wide enough, and something inside" % [id, stage])
				continue
			if inside.is_empty() and r - cap - 1.0 < cap:
				continue   # room for him in the opening, none inside the ring: nothing to walk in to
			for o: Array in fit:
				var b := float(o[0])
				var p_out := _at(c, b, r + cap + 10.0)
				walks += 1
				await _put(p, p_out)
				# in: towards the middle until all of him is inside the stones' line (round what stands in his way); out
				# again the same way
				var went_in: bool = await _cross(p, c, c, r - cap - 1.0, 20.0)
				for turn: float in [0.45, -0.45]:   # something inside in his way (a bell, a cairn): step round it
					if not went_in:
						went_in = await _cross(p, c, _at(c, b + turn, r * 0.4), r - cap - 1.0, 12.0)
				if not went_in:
					bad.append("%s stage %d: in at %d deg stopped at %s" % [id, stage, roundi(rad_to_deg(b)), p.global_position])
				elif not await _cross(p, c, p_out, -(r + cap + 1.0), 20.0):
					bad.append("%s stage %d: out at %d deg stopped at %s" % [id, stage, roundi(rad_to_deg(b)), p.global_position])
			p.process_mode = Node.PROCESS_MODE_DISABLED
	print("    test_h6_ring_sweep: %d rings, %d openings walked in and out" % [RINGS.size(), walks])
	assert_true(walks >= 60, "the rings' openings were walked at stages 7-10 (%d)" % walks)
	assert_eq(bad, PackedStringArray(), "a stage 7-10 giant walks in and out of every ring through every opening he fits")
