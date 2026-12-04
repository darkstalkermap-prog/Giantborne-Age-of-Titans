extends IntegrationSuite
## Play 1: the hit's answer - presentation only. A weapon family sounds its weight on the hit (CueRouter.blow_feel)
## and what struck lays a bone or a cut layer under it (blow_layer); a body hit is knocked away from the blow
## (ActorRig.recoil, QuadrupedRig.recoil through HitFeedback) and comes back, a heavy further; a body crushed
## underfoot or stamped to death sounds its own crush (sfx.body.crush), once.

const LIGHT := "ability.light_1"
const HEAVY := "ability.heavy_1"
const STAMP := "ability.low_stamp"


func before_each() -> void:
	await super()
	Audio.enable_for_tests()


func after_each() -> void:
	Audio.enable_for_tests(false)
	await super()


func _chains() -> Array:
	var out: Array = []
	for r: Dictionary in Audio.router.queue:
		out.append(str(r.chain[0]))
	return out


func _hit(attacker: CombatEntity, target: CombatEntity, action_id: String, from: Vector3, killed := false) -> HitResult:
	var ev := HitEvent.new()
	ev.attacker_id = attacker.entity_id
	ev.target_id = target.entity_id
	ev.action_id = action_id
	ev.attacker_position = from
	ev.hit_point = (target.actor as Node3D).global_position + Vector3.UP
	var def := GameData.get_action(action_id)
	if def != null:
		ev.tags = def.tags.duplicate()
	var r := HitResult.new()
	r.event = ev
	r.outcome = HitResult.Outcome.HIT
	r.health_damage = 10
	r.killed = killed
	Events.hit_resolved.emit(Sim.tick, r)
	return r


func test_a_weapon_sounds_its_weight() -> void:
	var ev := HitEvent.new()
	ev.action_id = LIGHT
	var feel_h := CueRouter.blow_feel(ev, _holder("hammer"))
	var feel_f := CueRouter.blow_feel(ev, _holder("fists"))
	assert_true(float(feel_h.pitch) < 1.0 and float(feel_h.volume_db) > 0.0, "a hammer's blow sounds lower and louder (%s)" % feel_h)
	assert_true(float(feel_f.pitch) > 1.0 and float(feel_f.volume_db) < 0.0, "a fist's higher and softer (%s)" % feel_f)
	var axe := CueRouter.blow_feel(ev, _holder("axe"))
	assert_true(is_equal_approx(float(axe.pitch), 1.0) and is_equal_approx(float(axe.volume_db), 0.0), "an axe's as it was")
	ev.action_id = STAMP
	assert_eq(str(CueRouter.blow_feel(ev, _holder("hammer")).family), "", "a stamp is no weapon's blow")


class Holder extends RefCounted:
	var weapon: Dictionary = {}


func _holder(family: String) -> Holder:
	var h := Holder.new()
	h.weapon = {"family": family}
	return h


func test_what_struck_it_sounds_under_the_hit() -> void:
	var light := HitEvent.new()
	light.action_id = LIGHT
	var heavy := HitEvent.new()
	heavy.action_id = HEAVY
	assert_eq(CueRouter.blow_layer(light, "sword", false), "sfx.hit.cut", "a sword's blow on a body slices")
	assert_eq(CueRouter.blow_layer(light, "axe", false), "sfx.hit.cut", "an axe's too")
	assert_eq(CueRouter.blow_layer(light, "sword", true), "", "on armour the blade rings instead (the armour hit)")
	assert_eq(CueRouter.blow_layer(light, "club", false), "", "a club's light blow is the flesh hit alone")
	assert_eq(CueRouter.blow_layer(heavy, "club", false), "sfx.hit.bone", "its heavy cracks bone")
	assert_eq(CueRouter.blow_layer(light, "hammer", false), "sfx.hit.bone", "a hammer cracks bone with a light blow")
	assert_eq(CueRouter.blow_layer(light, "", false), "", "no weapon, no layer")
	assert_true(CueRouter.is_stomp(STAMP) and CueRouter.is_stomp("ability.heavy_footfall"), "a stamp and a stomp are the foot's")
	assert_false(CueRouter.is_stomp(LIGHT), "a swing is not")
	for cue: String in ["sfx.body.crush", "sfx.hit.bone", "sfx.hit.cut"]:
		assert_true(Audio.has_cue(cue), "%s is in the banks" % cue)


func test_a_hit_sounds_its_weapon_and_a_stamp_kill_its_crush() -> void:
	var p := spawn_player(Vector3.ZERO)
	var s := spawn_soldier(Vector3(0, 0, -4), 0.0, "test.feel_soldier")
	await step_ticks(2)
	p.weapon = p.weapon.duplicate()
	p.weapon["family"] = "hammer"
	Audio.router.queue.clear()
	_hit(p.entity, s.entity, LIGHT, p.global_position)
	var chains := _chains()
	assert_true(chains.has("sfx.hit.flesh.light") and chains.has("sfx.hit.bone"), "the flesh hit and the bone under it (%s)" % [chains])
	var hit_req: Dictionary = {}
	for r: Dictionary in Audio.router.queue:
		if str(r.chain[0]) == "sfx.hit.flesh.light":
			hit_req = r
	assert_true(float((hit_req.get("opts", {}) as Dictionary).get("pitch", 1.0)) < 1.0, "pitched for the hammer's weight (%s)" % [hit_req])
	Audio.router.queue.clear()
	_hit(p.entity, s.entity, STAMP, p.global_position, true)
	assert_true(_chains().has("sfx.body.crush"), "a stamp that kills crushes (%s)" % [_chains()])
	Audio.router.queue.clear()
	Events.giant_crushed.emit(Sim.tick, p.entity.entity_id, "test.feel_soldier", Vector3(0, 0, -4), "body")
	assert_false(_chains().has("sfx.body.crush"), "and the crush under the same foot does not sound it twice")
	Audio.router.queue.clear()
	Events.giant_crushed.emit(Sim.tick, p.entity.entity_id, "test.other", Vector3(2, 0, -4), "body")
	assert_true(_chains().has("sfx.body.crush") and _chains().has("sfx.body.fall.small"),
		"a body crushed underfoot: its crunch and thud, and its fall (%s)" % [_chains()])
	assert_false(_chains().has("sfx.grab.crush"), "(no longer the grip's squeeze)")


func test_a_body_recoils_away_from_the_blow_and_comes_back() -> void:
	var fb := HitFeedback.new()
	world.add_child(fb)
	var p := spawn_player(Vector3(0, 0, 3))   # (off the origin: HitEvent reads a zero attacker_position as unset)
	# the soldier 4 m in front of the giant (-Z), turned to face him (+Z): the blow comes from his front
	var s := spawn_soldier(Vector3(0, 0, -1), PI, "test.recoil_soldier")
	await step_ticks(3)
	var rig := s.rig
	assert_true(rig != null, "the soldier has its rig")
	_hit(p.entity, s.entity, LIGHT, p.global_position)
	var light := rig.recoil_now()
	assert_true(light.y > 0.3 and absf(light.x) < 0.1, "a blow from his front knocks him back (+Z in his frame: %s)" % light)
	await step_ticks(6)
	assert_true(rig.body.rotation.x > deg_to_rad(2.0), "his body tips back (%.1f deg)" % rad_to_deg(rig.body.rotation.x))
	await step_ticks(70)
	assert_true(rig.recoil_now().length() < 0.02 and absf(rig.body.rotation.x) < deg_to_rad(0.5),
		"and stands again within a second and a half (%s, %.2f deg)" % [rig.recoil_now(), rad_to_deg(rig.body.rotation.x)])
	_hit(p.entity, s.entity, HEAVY, p.global_position)
	assert_true(rig.recoil_now().length() > light.length() * 1.4, "a heavy knocks him further (%.2f vs %.2f)" % [
		rig.recoil_now().length(), light.length()])
	# a wolf (four legs) to the giant's right, knocked away from him
	var w := (load("res://scenes/enemies/wolf.tscn") as PackedScene).instantiate() as Node3D
	w.set("entity_id", "test.recoil_wolf")
	w.set("ai_enabled", false)
	w.position = Vector3(4, 0, 3)
	world.add_child(w)
	await step_ticks(3)
	var quad := w.get_node("Visual") as QuadrupedRig
	_hit(p.entity, (w as EnemyActor).entity, LIGHT, p.global_position)
	var away := quad.recoil_now()
	var local := w.global_transform.basis.orthonormalized().inverse() * (p.global_position - w.global_position)
	var want := -Vector2(local.x, local.z).normalized()
	assert_true(away.length() > 0.3 and away.normalized().dot(want) > 0.99, "the wolf is knocked away from the giant (%s, %s)" % [
		away, want])
