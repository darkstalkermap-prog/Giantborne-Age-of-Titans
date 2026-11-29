extends IntegrationSuite
## F1 (decision F1-3): the Worldbreaker's rules without his AI - his heart (out of the world while the breaststone holds;
## bare, blows there land heart_mult times as hard and the lock frames it when it is within reach), his chain (a heave by
## a stage-10 giant while he hauls on it pulls him down onto his knee; a heave while he is not leaning on it, or a
## stage-9 giant's, only rocks him), his boulders (one lies where his own throw lands; a stage-10 giant hurls it back
## and it strikes the breaststone as the giant's blow; a stage-9 giant cannot lift it; the oldest goes past
## boulder_max) and the Sundering (his last phase's entry: the breaststone torn off).

const WB := "res://scenes/enemies/worldbreaker.tscn"


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()


func after_each() -> void:
	GameSession.expansion = ExpansionState.defaults()
	WorldState.clear()
	await super()


func _player(stage := 10, at := Vector3(0, 0.05, 0)) -> GiantPlayer:
	var p := spawn_player(at, 0.0)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	TitanDuel.prepare(p, stage)
	p.router.use_injection = true
	await step_ticks(2)
	return p


func _titan(at: Vector3) -> WorldbreakerEnemy:
	var t := (load(WB) as PackedScene).instantiate() as WorldbreakerEnemy
	t.entity_id = "test.f1.worldbreaker"
	t.position = at
	t.ai_enabled = false
	world.add_child(t)
	await step_ticks(2)
	t.dormant = false
	return t


func _ids(t: WorldbreakerEnemy, h: float) -> Array:
	var out := []
	for c: Dictionary in t.lock_candidates(h):
		out.append(str(c.id))
	return out


func test_the_record_and_the_scene() -> void:
	var rec := GameData.get_record("enemy.worldbreaker")
	assert_false(rec.is_empty(), "his record")
	# G1 (decision G1-1): 80 m (262 ft), 1.87 x the stage-10 giant: its head comes to his hip
	assert_eq(float(rec.height_m), WorldbreakerModel.HEIGHT_M, "he stands over a stage-10 giant (42.67 m)")
	assert_eq(float(rec.height_m), 80.0, "80 m")
	assert_true(float(rec.height_m) > 42.672 * 1.8, "far bigger than the stage-10 giant")
	assert_eq(int(rec.growth_stage), 10, "he tramples as a 140 ft giant does")
	var t := await _titan(Vector3(0, 0.05, -20))
	assert_true(t is HeirEnemy, "his chain is HeirEnemy's (the cast, the haul, the Grasp)")
	assert_eq(t.heart_region(), "heart", "his heart")
	assert_eq(t.heart_cover(), "breaststone", "under the breaststone")
	assert_false(t.heart_open, "covered at first")
	assert_eq(int(t._heart_boxes[0].collision_layer), 0, "the heart's box out of the world")
	for p: Dictionary in rec.plates:
		if bool(p.get("breakable", false)):
			assert_true(t.get_node_or_null("Anchors/" + str(p.anchor)) != null, "%s's anchor" % str(p.id))


func test_the_heart_is_bare_only_without_the_breaststone() -> void:
	var p := await _player(10, Vector3(0, 0.05, 30))
	var t := await _titan(Vector3(0, 0.05, -10))
	assert_false(_ids(t, p.entity.combatant.height_m).has("heart"), "the lock cannot frame it while covered")
	assert_true(t.break_plate("breaststone"), "the breaststone broken")
	await step_ticks(2)
	assert_true(t.heart_open, "the heart bare")
	assert_eq(int(t._heart_boxes[0].collision_layer), HitQueryAdapter.LAYER_HURTBOX, "its box in the world")
	assert_eq(int(t._cover_boxes[0].collision_layer), 0, "the breaststone's box out of it")
	var e := HitEvent.new()
	e.region = "heart"
	e.power = 10.0
	t.entity.plates.prepare(e)
	assert_near(e.region_damage_mult, float(t.wb.heart_mult), 0.001, "a blow there: heart_mult")
	# G1: standing, it is far over a stage-10 giant's head - out of its reach, and the lock's; down on his knee it comes
	# into a square swing
	var standing_y := t.heart_point().y - t.global_position.y
	var reach := p.entity.combatant.height_m * TitanEnemy.LOCK_REACH_SHARE + TitanEnemy.LOCK_REACH_SLACK_M
	assert_true(standing_y > reach + 8.0, "standing, his heart is out of a stage-10 giant's reach (%.1f m)" % standing_y)
	assert_false(_ids(t, p.entity.combatant.height_m).has("heart"), "standing: the lock cannot frame it")
	var low := []
	for c: Dictionary in t.lock_candidates(p.entity.combatant.height_m):
		low.append(str(c.id))
	for id: String in ["breaststone", "crown", "mantle_l", "mantle_r"]:
		assert_false(low.has(id), "standing: his %s is out of reach" % id)
	assert_true(low.has("shackle_l") and low.has("shackle_r"), "standing: his fetters are in reach (%s)" % str(low))
	assert_true(t.knock_down("shackle_l"), "a fetter's topple brings him down")
	await step_ticks(90)
	var down_y := t.heart_point().y - t.global_position.y
	assert_true(down_y < p.entity.combatant.height_m * TitanEnemy.LOCK_COMFORT_SHARE,
		"down on his knee his heart is within it (%.1f m)" % down_y)
	assert_true(_ids(t, p.entity.combatant.height_m).has("heart"), "the lock frames it")


func _bind(p: GiantPlayer, t: WorldbreakerEnemy) -> void:
	p.fetter.bind(t.entity_id, "hook")
	await step_ticks(1)


func test_a_heave_while_he_hauls_pulls_him_down() -> void:
	var p := await _player(10, Vector3(0, 0.05, 40))
	var t := await _titan(Vector3(0, 0.05, -10))
	await _bind(p, t)
	assert_true(p.fetter.holds(t.entity_id), "his chain round the giant's legs")
	await step_ticks(30)
	assert_eq(t.controller.action_id(), "ability.worldbreaker_haul", "the haul follows the bite at once")
	assert_true(t.leaning_on_chain(), "hauling: his weight on the chain")
	p.router.inject_edge(&"heavy")
	await TestWait.until(self, func() -> bool: return not p.fetter.holds(t.entity_id), 30)
	await step_ticks(2)
	assert_false(p.fetter.holds(t.entity_id), "the heave tore the chain out of his hands")
	assert_true(t.is_down(), "pulled off his feet onto his knee")
	assert_eq(t.pulled_down, 1, "counted")
	assert_eq(t.down_plate, "chain", "a down of his own chain")
	assert_near(t.down_total_s(), float(t.wb.heave_down_s) + float(t.topple.kneel_s) + float(t.topple.rise_s), 0.2,
		"heave_down_s with the kneel and the rise")


func test_a_heave_while_he_is_not_leaning_only_rocks_him() -> void:
	var p := await _player(10, Vector3(0, 0.05, 40))
	var t := await _titan(Vector3(0, 0.05, -10))
	t._haul_due = false   # (the haul that follows a bite held back: he stands)
	p.fetter.bind(t.entity_id, "hook")
	t._haul_due = false
	await step_ticks(1)
	assert_false(t.leaning_on_chain(), "standing idle")
	p.router.inject_edge(&"heavy")
	await TestWait.until(self, func() -> bool: return not p.fetter.holds(t.entity_id), 30)
	await step_ticks(2)
	assert_false(t.is_down(), "not down")
	assert_eq(t.rocked, 1, "rocked")
	assert_eq(t.controller.state, CombatController.State.STAGGERED, "he reels")


func test_a_stage_nine_giant_cannot_pull_him_down() -> void:
	var p := await _player(9, Vector3(0, 0.05, 40))
	var t := await _titan(Vector3(0, 0.05, -10))
	await _bind(p, t)
	await step_ticks(30)
	p.router.inject_edge(&"heavy")
	await TestWait.until(self, func() -> bool: return not p.fetter.holds(t.entity_id), 30)
	await step_ticks(2)
	assert_false(t.is_down(), "a 116 ft giant tears the chain but cannot pull him over")
	assert_eq(t.pulled_down, 0, "no pull-down")
	assert_eq(t.rocked, 1, "he rocks")


func test_his_boulders_lie_and_are_hurled_back() -> void:
	var p := await _player(10, Vector3(0, 0.05, 40))
	var t := await _titan(Vector3(0, 0.05, -10))
	var id := t.land_boulder(Vector3(0, 0.05, 48))
	await step_ticks(1)
	assert_true(t.boulders.has(id), "it lies where it landed")
	var node := t.boulders[id].node as WorldbreakerBoulder
	assert_true(node != null and node.requires_stage == 10, "its interact: a stage-10 giant's")
	assert_true(node.can_interact(p), "offered")
	var before := t.entity.plates.health_frac("breaststone")
	assert_true(t.hurl_boulder(id, p), "hurled back")
	assert_false(t.boulders.has(id), "gone from the ground")
	await step_ticks(ActionDef.seconds_to_ticks(float(t.wb.boulder_flight_s)) + 3)
	assert_true(t.entity.plates.health_frac("breaststone") < before, "it struck the breaststone")
	assert_eq(t.boulders_hurled, 1, "counted")
	# the oldest goes when boulder_max lie
	var ids: Array = []
	for i in int(t.wb.boulder_max) + 1:
		ids.append(t.land_boulder(Vector3(10.0 * i, 0.05, 60)))
	assert_eq(t.boulders.size(), int(t.wb.boulder_max), "at most boulder_max lie")
	assert_false(t.boulders.has(str(ids[0])), "the oldest went")


func test_a_stage_nine_giant_cannot_lift_a_boulder() -> void:
	var p := await _player(9, Vector3(0, 0.05, 40))
	var t := await _titan(Vector3(0, 0.05, -10))
	var id := t.land_boulder(Vector3(0, 0.05, 46))
	await step_ticks(1)
	assert_false(t.hurl_boulder(id, p), "too heavy for a 116 ft giant")
	assert_true(t.boulders.has(id), "still lying")
	var node := t.boulders[id].node as WorldbreakerBoulder
	assert_true(node.stage_reason(p.current_growth_stage()) != "", "the interact refuses with a stage message")


func test_the_sundering_tears_the_breaststone_off() -> void:
	var _p := await _player(10, Vector3(0, 0.05, 60))
	var t := await _titan(Vector3(0, 0.05, -10))
	t.controller.force_action(GameData.get_action("ability.worldbreaker_sunder"))
	await TestWait.until(self, func() -> bool: return t.sundered, 300)
	await step_ticks(2)
	assert_true(t.sundered, "the Sundering")
	assert_true(t.entity.plates.is_broken("breaststone"), "the breaststone off")
	assert_true(t.heart_open, "his heart bare")
	assert_false(t.sunder(), "once")
