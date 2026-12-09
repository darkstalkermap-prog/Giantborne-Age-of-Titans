extends IntegrationSuite
## H6 (decisions H6-1, H6-2): Earthquake and Shattering Tread crush under the planted right foot as Heavy Footfall does
## (with "Crush underfoot" on; never off), and nothing along their crack; a faction's townsfolk are crushable by a
## footfall, by walking into them, by a stomp and by a landing, each crush an offence as a direct blow is (warned, then
## hostile); a protected talker and an ally are still spared.

const OGRE := "res://scenes/enemies/ogre.tscn"
const VILLAGER := "res://scenes/npcs/villager.tscn"

var crushed: Array = []
var messages: Array[String] = []


func before_each() -> void:
	await super()
	crushed.clear()
	messages.clear()
	FactionState.reset_for_tests()
	FactionState.hub()
	Settings.set_value(CrushRules.SETTING, true, false)
	# HUNT1: "Gentle with townsfolk" (on by default) spares townsfolk from his feet; these tests hold H6's rule, the
	# setting off (test_hunt1_gentle holds the setting on)
	Settings.set_value(CrushRules.GENTLE_SETTING, false, false)
	CrushRules.footfall_mode = 1
	Events.giant_crushed.connect(_on_crushed)
	Events.hud_message.connect(_on_message)


func after_each() -> void:
	for sig: Signal in [Events.giant_crushed, Events.hud_message]:
		for c: Dictionary in sig.get_connections():
			if (c.callable as Callable).get_object() == self:
				sig.disconnect(c.callable)
	CrushRules.footfall_mode = -1
	Settings.set_value(CrushRules.SETTING, true, false)
	Settings.set_value(CrushRules.GENTLE_SETTING, true, false)
	await super()


func _on_crushed(_t: int, _by: String, id: String, _at: Vector3, kind: String) -> void:
	crushed.append([id, kind])


func _on_message(text: String, _kind: String) -> void:
	messages.append(text)


func _place(path: String, pos: Vector3, id: String) -> Node3D:
	var n := (load(path) as PackedScene).instantiate() as Node3D
	if "entity_id" in n:
		n.set("entity_id", id)
	if "ai_enabled" in n:
		n.set("ai_enabled", false)
	n.position = pos
	world.add_child(n)
	return n


func _giant(stage: int, pos := Vector3(0, 0.05, 0), level := 1) -> GiantPlayer:
	var p := spawn_player(pos)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var guard := 0
	while int(p.progression.level) < level and guard < 40:
		p.progression.add_xp(CombatRules.xp_to_next_level(int(p.progression.level)), "test")
		guard += 1
	if level > 1:
		p.controller.level = level
	if stage > 1:
		assert_true((p.growth.debug_set_stage(stage) as Dictionary).ok, "stage %d" % stage)
		await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
		await step_ticks(5)
	return p


static func _sole_middle(p: GiantPlayer, s: PackedVector2Array) -> Vector3:
	var c := CrushRules._centroid(s)
	var w := p.global_transform * Vector3(c.x, 0.0, c.y)
	return Vector3(w.x, 0.05, w.z)


static func _overlap_ok(p: GiantPlayer, body: PhysicsBody3D) -> void:
	p.add_collision_exception_with(body)
	body.add_collision_exception_with(p)


func _crush_hits(id: String) -> int:
	var n := 0
	for h: HitResult in hits_on(id):
		if h.event.action_id == CrushRules.ACTION_ID:
			n += 1
	return n


# --------------------------------------------------------------------------- Earthquake, Shattering Tread

## Each of the line's later evolutions in slot 1 at stage 10: an ogre under the right foot is crushed with the
## setting on (one crush hit) and not with it off; a soldier on the crack 20 m ahead takes the crack's hit, never a
## crush. The legs play the stomp (SkinnedRig's stomp source).
func test_earthquake_and_shattering_tread_crush_under_their_planted_foot() -> void:
	for c: Array in [["ability.earthquake", true], ["ability.earthquake", false], ["ability.shattering_tread", true],
			["ability.shattering_tread", false]]:
		var id_a: String = c[0]
		var on: bool = c[1]
		crushed.clear()
		Settings.set_value(CrushRules.SETTING, on, false)
		var x := 0.0 if on else 40.0
		var z := 0.0 if id_a == "ability.earthquake" else 40.0
		var p := await _giant(10, Vector3(x, 0.05, z), 15)
		for learn: String in ["ability.titan_stomp", "ability.earthquake", "ability.shattering_tread"]:
			p.progression.learn_ability(learn, "test")
			if learn == id_a:
				break
		p.ensure_action(id_a)
		p.controller.loadout["slot_1"] = id_a
		var k := PlayerGrowth.body_scale_for(p.profile)
		var at := _sole_middle(p, CrushRules.sole(1, k))
		var tag := "%s_%s" % [id_a.get_slice(".", 1), "on" if on else "off"]
		var ogre_id := "test.quake_ogre_" + tag
		var ogre := _place(OGRE, at, ogre_id) as PhysicsBody3D
		_overlap_ok(p, ogre)
		var ahead_id := "test.quake_ahead_" + tag
		spawn_soldier(p.global_position + Vector3(0, 0, -20.0), 0.0, ahead_id)
		await step_ticks(2)
		p.router.inject_edge(&"slot_1")
		await TestWait.until(self, func() -> bool: return started.has("player:" + id_a), 30)
		assert_true(started.has("player:" + id_a), "%s: started" % tag)
		await step_ticks(90)
		if on:
			assert_eq(crushed, [[ogre_id, "body"]], "%s: the ogre under his planted foot is crushed" % tag)
			assert_eq(_crush_hits(ogre_id), 1, "%s: by one crush hit" % tag)
			assert_true(deaths.has(ogre_id), "%s: dead" % tag)
			assert_eq(p.motor.stomp_crushes, 1, "%s: one stomp crush" % tag)
		else:
			assert_eq(crushed, [], "%s: nothing crushed" % tag)
			assert_eq(_crush_hits(ogre_id), 0, "%s: no crush hit" % tag)
		assert_true(hits_on(ahead_id).size() >= 1, "%s: the crack reaches the soldier 20 m ahead" % tag)
		assert_eq(_crush_hits(ahead_id), 0, "%s: the crack is no crush" % tag)
		p.queue_free()
		if is_instance_valid(ogre):
			ogre.queue_free()
		await step_ticks(2)


## The legs' source: a weaponless line pulse stomps (the giant's Earthquake); the rival giants' axe chop (with a
## weapon) does not.
func test_the_quake_legs_play_the_stomp() -> void:
	var quake := ActionDef.from_dict(GameData.get_record("ability.earthquake"))
	var chop := ActionDef.from_dict(GameData.get_record("ability.giant_axe_chop"))
	assert_false(quake.uses_weapon, "Earthquake has no weapon")
	assert_true(chop.uses_weapon, "the axe chop has one")
	assert_true(CrushRules.STOMP_ACTIONS.has("ability.earthquake") and CrushRules.STOMP_ACTIONS.has("ability.shattering_tread"),
		"both in the stomps")


# --------------------------------------------------------------------------- townsfolk

## A stage-10 giant walks into a villager in his way: with the setting on she is stepped on (a crush, dead) and the
## village is warned - the offence a direct blow makes (FactionState); a second within 30 s turns it hostile. Off: she
## stops him and lives, no offence.
func test_a_townsperson_in_his_way_is_crushed_and_offends_the_town() -> void:
	var p := await _giant(10)
	var r := float(p.profile.get("capsule_radius_m", 0.85))
	var v1 := _place(VILLAGER, Vector3(0, 0.05, -(r + 6.0)), "test.towns_1")
	await step_ticks(2)
	var ent := v1.get("entity") as CombatEntity
	assert_eq(ent.team, CombatEntity.Team.NEUTRAL, "a villager is neutral")
	assert_true(ent.faction != "", "of a faction (%s)" % ent.faction)
	assert_true(CrushRules.townsfolk(ent), "townsfolk")
	assert_eq(CrushRules.refusal(p.entity, ent), "", "no longer spared")
	p.router.set_injected_move(Vector2(0, 1))
	await step_ticks(150)
	p.router.set_injected_move(Vector2.ZERO)
	await step_ticks(3)
	assert_eq(crushed, [["test.towns_1", "body"]], "stepped on")
	assert_true(deaths.has("test.towns_1"), "dead")
	var h := hits_on("test.towns_1")
	assert_true(h.size() == 1 and not h[0].event.area_effect, "one crush hit, a deliberate one (not an area effect)")
	var hist: Array = FactionState.hub().history
	assert_eq(hist.size(), 1, "one offence")
	assert_eq(str(hist[0].faction), ent.faction, "against her faction")
	assert_eq(str(hist[0].result), "warned", "the town is warned")
	assert_true(FactionState.is_warned(ent.faction), "warned flag")
	assert_true(messages.has(FactionState.text_for(ent.faction, "warned")), "the warning shows: %s" % str(messages))
	# a second, within the window: hostile
	var v2 := _place(VILLAGER, p.global_position + Vector3(0, 0, -(r + 6.0)), "test.towns_2")
	await step_ticks(2)
	p.router.set_injected_move(Vector2(0, 1))
	await step_ticks(150)
	p.router.set_injected_move(Vector2.ZERO)
	await step_ticks(3)
	assert_true(deaths.has("test.towns_2"), "the second is crushed")
	assert_true(FactionState.is_hostile(ent.faction), "two within 30 s: the town turns hostile")
	if is_instance_valid(v2):
		v2.queue_free()
	p.queue_free()
	await step_ticks(2)
	# off: she stops him
	FactionState.reset_for_tests()
	WorldState.clear()
	FactionState.hub()
	crushed.clear()
	Settings.set_value(CrushRules.SETTING, false, false)
	var q := await _giant(10, Vector3(40, 0.05, 0))
	var v3 := _place(VILLAGER, Vector3(40, 0.05, -(r + 6.0)), "test.towns_off")
	await step_ticks(2)
	q.router.set_injected_move(Vector2(0, 1))
	await step_ticks(120)
	q.router.set_injected_move(Vector2.ZERO)
	await step_ticks(3)
	assert_eq(crushed, [], "off: not crushed")
	assert_false(deaths.has("test.towns_off"), "off: alive")
	assert_eq(FactionState.hub().history.size(), 0, "off: no offence")
	if is_instance_valid(v3):
		v3.queue_free()
	q.queue_free()
	await step_ticks(2)


## HUNT1 "Gentle with townsfolk" on (the default): a villager in his way steps aside and lives, no offence; one under
## a stomp's foot steps aside too. The refusal is "gentle" only for townsfolk (a wolf or a soldier is not spared).
func test_gentle_townsfolk_step_aside_and_never_offend() -> void:
	Settings.set_value(CrushRules.GENTLE_SETTING, true, false)
	var p := await _giant(10)
	var r := float(p.profile.get("capsule_radius_m", 0.85))
	var v := _place(VILLAGER, Vector3(0, 0.05, -(r + 6.0)), "test.gentle_1")
	await step_ticks(2)
	var ent := v.get("entity") as CombatEntity
	assert_eq(CrushRules.underfoot_refusal(p.entity, ent), "gentle", "gentle: spared from his feet")
	assert_eq(CrushRules.refusal(p.entity, ent), "", "a deliberate blow still reaches her")
	var start := v.global_position
	p.router.set_injected_move(Vector2(0, 1))
	await step_ticks(150)
	p.router.set_injected_move(Vector2.ZERO)
	await step_ticks(30)
	assert_eq(crushed, [], "not crushed")
	assert_false(deaths.has("test.gentle_1"), "alive")
	assert_eq(FactionState.hub().history.size(), 0, "no offence")
	assert_true(is_instance_valid(v) and v.global_position.distance_to(start) > 0.5, "she stepped aside")
	# under a stomp's planted foot
	var k := PlayerGrowth.body_scale_for(p.profile)
	var st := _place(VILLAGER, _sole_middle(p, CrushRules.sole(1, k)), "test.gentle_stomp")
	_overlap_ok(p, st as PhysicsBody3D)
	await step_ticks(2)
	assert_eq(p.motor.crush_stomp(), [], "a stomp spares her")
	await step_ticks(30)
	assert_false(deaths.has("test.gentle_stomp"), "alive")
	assert_eq(FactionState.hub().history.size(), 0, "still no offence")
	var a := CrushRules.aside_point(Vector3(0, 0, -1), Vector3.ZERO, 2.0, Vector2(0, -1))
	assert_true(Vector2(a.x, a.z).length() > 2.0, "the step leaves his body (%s)" % str(a))
	for n: Node3D in [v, st]:
		if is_instance_valid(n):
			n.queue_free()
	p.queue_free()
	await step_ticks(2)


## A footfall, Heavy Footfall's stamp and a jump's landing each crush a villager under the foot; a protected talker
## under it is spared; an ally (the player's team) is spared.
func test_footfall_stomp_and_landing_crush_townsfolk_but_not_the_protected() -> void:
	var p := await _giant(10)
	var k := PlayerGrowth.body_scale_for(p.profile)
	# a footfall
	var ff := _place(VILLAGER, _sole_middle(p, CrushRules.sole_ahead(1, k, CrushRules.LEAD_WALK_M)), "test.ff_v")
	_overlap_ok(p, ff as PhysicsBody3D)
	await step_ticks(2)
	assert_eq(p.motor.footfall(1), [["test.ff_v", "body"]], "a footfall crushes a villager")
	await step_ticks(3)
	assert_true(deaths.has("test.ff_v"), "dead")
	# the landing (the soles where he stands)
	var ld := _place(VILLAGER, _sole_middle(p, CrushRules.sole(-1, k)), "test.land_v")
	_overlap_ok(p, ld as PhysicsBody3D)
	await step_ticks(2)
	assert_eq(p.motor.crush_under_feet(), [["test.land_v", "body"]], "a landing crushes a villager")
	await step_ticks(3)
	assert_true(deaths.has("test.land_v"), "dead")
	# the stomp's planted foot
	var st := _place(VILLAGER, _sole_middle(p, CrushRules.sole(1, k)), "test.stomp_v")
	_overlap_ok(p, st as PhysicsBody3D)
	await step_ticks(2)
	assert_eq(p.motor.crush_stomp(), [["test.stomp_v", "body"]], "a stomp crushes a villager")
	await step_ticks(3)
	assert_true(deaths.has("test.stomp_v"), "dead")
	# a protected talker and an ally under the same foot: spared
	for c: String in ["talker", "ally"]:
		var id := "test.spared_" + c
		var n := _place(VILLAGER, _sole_middle(p, CrushRules.sole(1, k)), id)
		_overlap_ok(p, n as PhysicsBody3D)
		await step_ticks(2)
		var e := n.get("entity") as CombatEntity
		if c == "talker":
			var rec := (n.get("record") as Dictionary).duplicate(true)
			rec["protected"] = true
			n.set("record", rec)
		else:
			e.team = CombatEntity.Team.PLAYER
		assert_false(CrushRules.townsfolk(e) and c == "ally", "an ally is no townsperson")
		assert_true(CrushRules.refusal(p.entity, e) != "", "%s: refused (%s)" % [c, CrushRules.refusal(p.entity, e)])
		assert_eq(p.motor.crush_stomp(), [], "%s: not crushed" % c)
		await step_ticks(2)
		assert_true(e.is_alive(), "%s: alive" % c)
		n.queue_free()
		await step_ticks(2)
	# the offences: three blows in a row (warned, then hostile; the third finds it hostile already)
	var hist: Array = FactionState.hub().history
	assert_true(hist.size() >= 2, "each crush an offence (%d)" % hist.size())
	assert_eq(str(hist[0].result), "warned", "the first warns")
	assert_eq(str(hist[1].result), "hostile", "the second turns the town")
	p.queue_free()
	await step_ticks(2)


# --------------------------------------------------------------------------- the walking crush's timing (H4 weak point)

## A body in his way no longer dies the tick his capsule meets it (at stage 10 some 8 m ahead of any foot): it goes
## under him and dies on the tick of his next footfall, by then within his capsule.
func test_a_body_in_his_way_dies_when_the_next_foot_comes_down() -> void:
	var p := await _giant(10)
	var r := float(p.profile.get("capsule_radius_m", 0.85))
	var v := _place(VILLAGER, Vector3(0, 0.05, -(r + 4.0)), "test.timed_1")
	await step_ticks(2)
	var met_tick := -1
	var met_dist := 0.0
	var died_tick := -1
	var died_dist := 0.0
	var falls_at_met := 0
	var falls_at_death := 0
	p.router.set_injected_move(Vector2(0, 1))
	for t in 240:
		await step_ticks(1)
		if met_tick < 0 and p.motor._underfoot.has("test.timed_1"):
			met_tick = Sim.tick
			met_dist = Vector2(v.global_position.x - p.global_position.x, v.global_position.z - p.global_position.z).length()
			falls_at_met = p.motor.footfalls
		if met_tick >= 0 and died_tick < 0 and crushed.has(["test.timed_1", "body"]):
			died_tick = Sim.tick
			if is_instance_valid(v):
				died_dist = Vector2(v.global_position.x - p.global_position.x, v.global_position.z - p.global_position.z).length()
			falls_at_death = p.motor.footfalls
			break
	p.router.set_injected_move(Vector2.ZERO)
	assert_true(met_tick >= 0, "he walked into her and she went under him")
	assert_true(died_tick > met_tick, "she did not die the tick he met her (met %d, died %d)" % [met_tick, died_tick])
	assert_eq(falls_at_death, falls_at_met + 1, "she died with his next footfall")
	assert_true(died_dist < met_dist, "nearer his middle when she died (%.1f m) than when he met her (%.1f m)" % [died_dist, met_dist])
	assert_true(died_dist <= r, "under him when she died (%.1f m, his capsule %.1f m)" % [died_dist, r])
