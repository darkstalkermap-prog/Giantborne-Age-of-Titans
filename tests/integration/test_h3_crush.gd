extends IntegrationSuite
## H3 (decision H3-1): a jump's landing crushes what lies under a foot that covers its whole body. The foot is the
## giant model's own sole at his stage, the body its collision footprint, so which stage crushes what follows from
## the measures (the table below, pinned); a covered soldier dies by an ordinary hit (the player's, through the hit
## queue: XP, loot, death as a weapon's kill), a smaller giant's landing leaves him standing as before, and the
## exclusions hold: a protected talker (H6: a plain townsman is crushable now, test_h6_crush), a boss or story foe,
## an unkillable foe, an indestructible prop are never crushed; a covered crate breaks (its loot, a melee break).

const SCENES := {
	"soldier": "res://scenes/enemies/soldier.tscn",
	"shieldman": "res://scenes/enemies/shieldman.tscn",
	"wolf": "res://scenes/enemies/wolf.tscn",
	"dire_wolf": "res://scenes/enemies/dire_wolf.tscn",
	"troll_whelp": "res://scenes/enemies/troll_whelp.tscn",
	"ogre": "res://scenes/enemies/ogre.tscn",
	"cavalry": "res://scenes/enemies/cavalry.tscn",
	"troll": "res://scenes/enemies/troll.tscn",
	"villager": "res://scenes/npcs/villager.tscn",
	"crate": "res://scenes/world/crate.tscn",
	"fence": "res://scenes/world/fence_wood.tscn",
}
## The first stage whose foot covers each body (0: none up to stage 10) - from the measures, pinned.
const FIRST_STAGE := {
	"soldier": 5, "shieldman": 5, "wolf": 6, "dire_wolf": 8, "troll_whelp": 9, "ogre": 9, "cavalry": 9,
	"troll": 0, "villager": 5, "crate": 8, "fence": 0,
}

var crushed: Array = []


func before_each() -> void:
	await super()
	crushed.clear()
	FactionState.reset_for_tests()
	FactionState.hub()
	Events.giant_crushed.connect(_on_crushed)


func after_each() -> void:
	if Events.giant_crushed.is_connected(_on_crushed):
		Events.giant_crushed.disconnect(_on_crushed)
	await super()


func _on_crushed(_t: int, _by: String, id: String, _at: Vector3, kind: String) -> void:
	crushed.append([id, kind])


func _place(path: String, pos: Vector3, id: String) -> Node3D:
	var n := (load(path) as PackedScene).instantiate() as Node3D
	if n is BreakableProp:
		(n as BreakableProp).world_id = id
	elif "entity_id" in n:
		n.set("entity_id", id)
	if "ai_enabled" in n:
		n.set("ai_enabled", false)
	n.position = pos
	world.add_child(n)
	return n


## Which stages' soles cover each body (the size rule alone), by the bodies' own scenes.
func test_the_crush_table_follows_the_foot_and_the_body() -> void:
	var lines: Array[String] = []
	var x := -40.0
	var nodes := {}
	for key: String in SCENES:
		nodes[key] = _place(SCENES[key], Vector3(x, 0.0, -30.0), "test.table_" + key)
		x += 8.0
	await step_ticks(2)
	for key: String in SCENES:
		var fp := CrushRules.footprint(nodes[key])
		assert_false(fp.is_empty(), "%s has a footprint" % key)
		var first := 0
		for stage in range(1, 11):
			var k := float(GameData.get_record("growth.%02d" % stage).height_m) / CombatRules.REFERENCE_HEIGHT_M
			if CrushRules.covers(CrushRules.sole(1, k), fp):
				first = stage
				break
		lines.append("%s %.2fx%.2f m -> %s" % [key, (fp.size as Vector2).x, (fp.size as Vector2).y,
			("stage %d" % first) if first > 0 else "never"])
		assert_eq(first, int(FIRST_STAGE[key]), "%s: the first stage whose foot covers it" % key)
	print("[h3] crush table: ", " | ".join(PackedStringArray(lines)))
	var cover := PackedStringArray()
	for stage in [1, 5, 6, 8, 10]:
		var k := float(GameData.get_record("growth.%02d" % stage).height_m) / CombatRules.REFERENCE_HEIGHT_M
		cover.append("s%d %.2f m" % [stage, CrushRules.sole_cover_diameter(k)])
	print("[h3] the widest body a sole covers: ", ", ".join(cover))


## The sole is the model's: its outline holds the body mesh's sole vertices (within 1 cm) and keeps most of its area.
func test_the_sole_is_the_models_own() -> void:
	var m: Node3D = (load("res://scenes/player/giant_model.tscn") as PackedScene).instantiate()
	world.add_child(m)
	await step_ticks(1)
	var pts := PackedVector2Array()
	for mi: MeshInstance3D in m.find_children("Body_*", "MeshInstance3D", true, false):
		var xf := mi.global_transform
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var w := xf * v
				if w.y < CrushRules.SOLE_HEIGHT_M and w.x > 0.0:
					pts.append(Vector2(w.x, w.z))
	assert_true(pts.size() > 100, "the right sole's vertices (%d)" % pts.size())
	var s := CrushRules.sole(1, 1.0)
	var outside := 0
	for p: Vector2 in pts:
		if not Geometry2D.is_point_in_polygon(p, s) and CrushRules._inside_distance(p, s) > 0.01:
			outside += 1
	assert_true(outside <= pts.size() / 50, "the outline holds the sole (%d of %d outside by over 1 cm)" % [outside, pts.size()])
	var hull := Geometry2D.convex_hull(pts)
	var area_model := _area(hull)
	assert_near(_area(s), area_model, area_model * 0.03, "the outline's area is the sole's")
	var left := CrushRules.sole(-1, 2.0)
	assert_near(left[0].x, -s[s.size() - 1].x * 2.0, 1e-5, "the left sole is the right's mirror, scaled")
	m.queue_free()


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a) * 0.5


## The giant at `stage`, standing at `pos` facing -Z.
func _giant(stage: int, pos := Vector3.ZERO) -> GiantPlayer:
	var p := spawn_player(pos)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	if stage > 1:
		assert_true((p.growth.debug_set_stage(stage) as Dictionary).ok, "stage %d" % stage)
		await step_ticks(20)
	return p


## Where his right sole's middle lies (world), standing as he is.
static func right_sole_middle(p: GiantPlayer) -> Vector3:
	var k := PlayerGrowth.body_scale_for(p.profile)
	var s := CrushRules.sole(1, k)
	var c := CrushRules._centroid(s)
	return p.global_transform * Vector3(c.x, 0.0, c.y)


## A standing jump; returns once he is down (at most `max_ticks`). With `onto` (a point on the ground), he is carried
## over it at the top of the leap (a teleport in the air, before he comes down) so his right sole lands on it.
func _jump(p: GiantPlayer, onto := Vector3.INF, max_ticks := 240) -> void:
	p.router.inject_edge(&"jump")
	var left := false
	var moved := false
	for i in max_ticks:
		await step_ticks(1)
		if p.motor.jumping:
			left = true
			if onto != Vector3.INF and not moved and p.velocity.y <= 0.0:
				moved = true
				var off := right_sole_middle(p) - p.global_position
				p.global_position = Vector3(onto.x - off.x, p.global_position.y, onto.z - off.z)
		elif left:
			break
	await step_ticks(3)


func test_a_stage_10_landing_kills_a_soldier_under_his_foot_as_a_kill() -> void:
	var p := await _giant(10)
	var xp0: int = p.progression.xp if p.progression != null else 0
	var spot := Vector3(0, 0.05, -40)
	var s := spawn_soldier(spot, 0.0, "test.crush_soldier")
	await step_ticks(2)
	await _jump(p, spot)
	assert_eq(crushed, [["test.crush_soldier", "body"]], "one crush, the soldier")
	assert_true(deaths.has("test.crush_soldier"), "the soldier died")
	var h := hits_on("test.crush_soldier")
	assert_true(h.size() == 1 and h[0].event.action_id == CrushRules.ACTION_ID and h[0].killed
		and h[0].event.attacker_id == p.entity.entity_id, "by one crush hit, the player's, a kill")
	assert_eq(p.motor.last_crushed, [["test.crush_soldier", "body"]], "the motor's record")
	if p.progression != null:
		assert_true(p.progression.xp > xp0, "the kill's XP (%d -> %d)" % [xp0, p.progression.xp])
	assert_false(is_instance_valid(s) and s.entity.is_alive(), "not alive")


func test_a_stage_3_landing_leaves_him_standing_as_before() -> void:
	var p := await _giant(3)
	var spot := Vector3(0, 0.05, -12)
	var s := spawn_soldier(spot, 0.0, "test.small_soldier")
	await step_ticks(2)
	var k := PlayerGrowth.body_scale_for(p.profile)
	var fp := CrushRules.footprint(s)
	assert_false(CrushRules.covers(CrushRules.sole(1, k), fp), "a stage-3 sole is too small to cover him")
	var seen := [false]
	var check := func(_t: int, _id: String, _pt: Vector3, _i: float) -> void:
		seen[0] = CrushRules.under(CrushRules.soles_world(p.global_transform, k)[1], CrushRules.footprint(s))
	Events.giant_landed.connect(check)
	await _jump(p, spot)
	Events.giant_landed.disconnect(check)
	assert_true(seen[0], "he came down with his right sole on him")
	assert_eq(crushed, [], "no crush: the foot does not cover him")
	assert_false(deaths.has("test.small_soldier"), "alive")
	for r: HitResult in hits_on("test.small_soldier"):
		assert_true(r.event.action_id != CrushRules.ACTION_ID, "no crush hit")


func test_the_kill_is_the_same_as_a_weapons() -> void:
	# the soldier's XP from a crush and from an ordinary blow of the same giant
	var gains: Array = []
	for how: String in ["crush", "blow"]:
		var p := await _giant(10, Vector3(0 if how == "crush" else 30, 0.05, 0))
		var xp0: int = p.progression.xp
		var id := "test.same_" + how
		var at := p.global_position + Vector3(0, 0.05, -40)
		spawn_soldier(at, 0.0, id)
		await step_ticks(2)
		if how == "crush":
			await _jump(p, at)
		else:
			queue_hit(p.entity.entity_id, id, p.global_position, 99999.0)
			await step_ticks(3)
		assert_true(deaths.has(id), "%s: died" % how)
		gains.append(p.progression.xp - xp0)
		p.queue_free()
		await step_ticks(2)
	assert_eq(gains[0], gains[1], "the same XP for a crush as for a blow")
	assert_true(int(gains[0]) > 0, "and some")


func test_the_spared_are_never_crushed() -> void:
	var p := await _giant(10)
	var at := Vector3(0, 0.05, -40)
	var cases := ["talker", "boss", "unkillable"]
	for c: String in cases:
		crushed.clear()
		var id := "test.spared_" + c
		var n: Node3D
		if c == "talker":
			n = _place(SCENES.villager, at, id)
		else:
			n = spawn_soldier(at, 0.0, id)
		await step_ticks(2)
		if c == "talker":
			var trec := (n.get("record") as Dictionary).duplicate(true)
			trec["protected"] = true
			n.set("record", trec)
		elif c == "boss":
			var rec := (n.get("record") as Dictionary).duplicate(true)   # (the record is GameData's: a copy)
			rec["boss_outcome"] = {"flag": "test.flag"}
			n.set("record", rec)
		elif c == "unkillable":
			(n.get("entity") as CombatEntity).combatant.unkillable = true
		var e: CombatEntity = n.get("entity")
		assert_true(e != null and e.is_alive(), "%s: alive before" % c)
		var reason := CrushRules.refusal(p.entity, e)
		assert_true(reason != "", "%s: refused (%s)" % [c, reason])
		await _jump(p, at)
		assert_eq(crushed, [], "%s: not crushed" % c)
		assert_true(e.is_alive(), "%s: alive after the landing" % c)
		for r: HitResult in hits_on(id):
			assert_true(r.event.action_id != CrushRules.ACTION_ID, "%s: no crush hit" % c)
		n.queue_free()
		await step_ticks(2)
	assert_eq(FactionState.hub().history.size(), 0, "no offence: nothing was harmed")


func test_a_covered_prop_breaks_and_an_indestructible_one_stands() -> void:
	var p := await _giant(10)
	# a small crate-sized prop: the crate's scene, scaled down to fit under the foot
	var spot := Vector3(0, 0, -40)
	var crate := _place(SCENES.crate, spot, "test.crush_crate") as BreakableProp
	crate.scale = Vector3.ONE * 0.5
	await step_ticks(2)
	var fp := CrushRules.footprint(crate)
	assert_true(CrushRules.covers(CrushRules.sole(1, PlayerGrowth.body_scale_for(p.profile)), fp),
		"the half crate fits under a stage-10 foot (%.2f x %.2f m)" % [(fp.size as Vector2).x, (fp.size as Vector2).y])
	await _jump(p, spot)
	assert_eq(crushed, [["test.crush_crate", "prop"]], "crushed")
	assert_true(crate.destroyed and destroyed.has("test.crush_crate"), "it broke through the hit queue")
	var h := hits_on("test.crush_crate")
	assert_true(h.size() == 1 and h[0].event.action_id == CrushRules.ACTION_ID and h[0].event.category == "melee",
		"one crush hit, a melee one")
	crushed.clear()
	var spot2 := Vector3(0, 0, -80)
	var crate2 := _place(SCENES.crate, spot2, "test.crush_crate_kept") as BreakableProp
	crate2.scale = Vector3.ONE * 0.5
	crate2.indestructible = true
	await step_ticks(2)
	await _jump(p, spot2)
	assert_eq(crushed, [], "an indestructible prop is not crushed")
	assert_false(crate2.destroyed, "it stands")


func test_walking_over_people_crushes_nothing() -> void:
	# the owner's rule is the landing's; a walk keeps P26's trample (props of a trample stage) and nothing more
	var p := await _giant(10)
	spawn_soldier(Vector3(0, 0.05, -12), 0.0, "test.walk_soldier")
	await step_ticks(2)
	p.router.set_injected_move(Vector2(0, 1))
	await step_ticks(120)
	p.router.set_injected_move(Vector2.ZERO)
	assert_true(p.global_position.z < -1.0, "he walked into him (z %.1f)" % p.global_position.z)
	assert_eq(crushed, [], "no crush")
	assert_eq(p.motor.crushes, 0, "none counted")
	assert_false(deaths.has("test.walk_soldier"), "the soldier lives")
