extends IntegrationSuite
## W1 (the owner: "should be able to pick up and throw humans"): a person the giant out-sizes three times
## (ability.grab_hold's grab.pickup_height_ratio; stage 2 on for a 1.8 m man) is picked up with E as it is, its
## poise whole; stage 1 still needs the stagger; a villager (a Civilian, no controller) is picked up, held, put down
## (it runs) and thrown (it rides the throw and is set down where it lands); the prompt says "Pick up", then put
## down and throw with their keys; the hotbar's GRAB slot shows READY and HOLD; the first person in reach emits
## pickup_in_reach once.

const VILLAGER := "res://scenes/npcs/villager.tscn"
const PROMPT := preload("res://ui/hud/interact_prompt.gd")

var reached: Array = []


func before_each() -> void:
	await super()
	reached.clear()
	Events.pickup_in_reach.connect(_on_reach)


func after_each() -> void:
	if Events.pickup_in_reach.is_connected(_on_reach):
		Events.pickup_in_reach.disconnect(_on_reach)
	await super()


func _on_reach(_tick: int, _holder: String, target: String) -> void:
	reached.append(target)


static func _profile(stage: int) -> Dictionary:
	for rec: Dictionary in GameData.records_of_type("growth_profile"):
		if int(rec.get("stage", 0)) == stage:
			return rec
	return {}


func _giant(stage: int) -> GiantPlayer:
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	p.set_profile(_profile(stage))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 40)
	await step_ticks(2)
	return p


func _villager(pos: Vector3, id: String) -> Civilian:
	var v := (load(VILLAGER) as PackedScene).instantiate() as Civilian
	v.entity_id = id
	v.ai_enabled = true
	v.faction = ""
	v.position = pos
	world.add_child(v)
	return v


func _hud() -> Hud:
	var layer := CanvasLayer.new()
	world.add_child(layer)
	var hud := Hud.new()
	layer.add_child(hud)
	return hud


func test_the_rule_and_the_data() -> void:
	var a := GameData.get_action(PlayerGrab.GRAB_ID)
	assert_near(PlayerGrab.pickup_ratio_of(a), 3.0, 1e-6, "grab_hold picks people up three times smaller")
	assert_near(PlayerGrab.pickup_ratio_of(GameData.get_action("ability.fists_light_3")), 0.0, 1e-6,
		"the fists' seize keeps the stagger rule")
	assert_eq(str(GameData.get_record("npc.villager").get("grab_attach", "")), "torso_fist", "a villager can be held")
	assert_eq(str(GameData.get_record("npc.elder").get("grab_attach", "")), "none", "a talker cannot")
	assert_true(GameData.get_record("tutorial.pickup").size() > 0, "the pickup tutorial exists")


func test_stage_1_still_needs_a_stagger_stage_2_picks_a_soldier_up() -> void:
	var small := await _giant(1)
	var s := spawn_soldier(Vector3(0, 0.05, -3.0), 0.0, "test.w1_calm")
	await step_ticks(4)
	assert_true(PlayerGrab.is_person(s.entity), "a soldier is a person")
	assert_eq(small.grab.check_target(s.entity, "hold", "", -1.0, small.grab.grab_pickup_ratio()), "not_staggered",
		"a stage-1 giant (2 x a man) still staggers him first")
	assert_eq(str(small.grab.slot_state().state), "stagger", "the GRAB slot says so")
	small.queue_free()
	await step_ticks(2)
	var p := await _giant(2)
	await step_ticks(4)
	assert_eq(p.grab.check_target(s.entity, "hold", "", -1.0, p.grab.grab_pickup_ratio()), "",
		"a stage-2 giant (3 x a man) picks him up as he is")
	assert_eq(p.grab.check_target(s.entity), "not_staggered", "the plain rule is unchanged (the fists, the tutorial)")
	assert_eq(p.interact.current_prompt(), "Pick up %s" % s.entity.display_name(), "the prompt says Pick up")
	assert_eq(reached, [s.entity_id], "pickup_in_reach once for him")
	var hud := _hud()
	await step_ticks(1)
	hud.refresh()
	var slot := hud.slot_state(Hud.GRAB_SLOT)
	assert_eq(str(slot.state), "ready", "the GRAB slot is READY")
	assert_eq(str(slot.key), "E", "on E")
	p.router.inject_edge(&"interact")
	var held: bool = await TestWait.until(self, func() -> bool: return p.grab.is_holding(), 60)
	assert_true(held, "E picks him up")
	assert_eq(s.controller.state, CombatController.State.GRABBED, "GRABBED")
	await step_ticks(4)
	hud.refresh()
	assert_eq(str(hud.slot_state(Hud.GRAB_SLOT).state), "hold", "the slot shows HOLD")
	var text := PROMPT.prompt_for(p, false)
	assert_true(text.begins_with("[E] Put down") and text.contains("Throw"), "put down and throw named: %s" % text)
	assert_eq(reached.size(), 1, "no second pickup_in_reach while he is held")
	# Put down: the release's recovery is not picked up again at once, after it he is.
	p.router.inject_edge(&"interact")
	await step_ticks(2)
	assert_false(p.grab.is_holding(), "E puts him down")
	assert_eq(p.grab.check_target(s.entity, "hold", "", -1.0, p.grab.grab_pickup_ratio()), "not_staggered",
		"not in the release's recovery")
	await step_ticks(45)
	assert_eq(p.grab.check_target(s.entity, "hold", "", -1.0, p.grab.grab_pickup_ratio()), "", "then again")


func test_a_villager_is_picked_up_put_down_and_thrown() -> void:
	var p := await _giant(2)
	var v := _villager(Vector3(0, 0.05, -3.5), "test.w1_villager")
	await step_ticks(4)
	assert_true(PlayerGrab.is_person(v.entity), "a villager is a person")
	assert_eq(p.grab.check_target(v.entity, "hold", "", -1.0, p.grab.grab_pickup_ratio()), "", "a villager can be picked up")
	p.router.inject_edge(&"interact")
	var held: bool = await TestWait.until(self, func() -> bool: return p.grab.is_holding(), 60)
	assert_true(held, "E picks the villager up")
	assert_true(v.is_held(), "held")
	assert_eq(v.process_mode, Node.PROCESS_MODE_DISABLED, "out of the simulation")
	await step_ticks(10)
	var hand := p.to_global(p.grab.socket_local())
	assert_true(v.to_global(v.grab_anchor_local()).distance_to(hand) < 0.05, "in the hand")
	# the held villager struggles (the skinned rig's overlay; a rig without a skeleton has none to move)
	if v.rig is PersonRig and v.rig.has_method("skeleton") and v.rig.call("skeleton") != null:
		await step_ticks(20)
		assert_true(float(v.rig.get("_struggle_w")) > 0.5, "the held villager struggles (%.2f)" % float(v.rig.get("_struggle_w")))
	p.router.inject_edge(&"interact")
	await step_ticks(2)
	assert_false(v.is_held(), "put down")
	assert_eq(v.process_mode, Node.PROCESS_MODE_INHERIT, "back in the simulation")
	assert_eq(v.brain.state, CivilianBrain.State.FLEE, "and running for shelter")
	assert_true(v.entity.is_alive(), "unhurt")
	# Throw: picked up again (a civilian has no recovery), light throws it; it rides the throw and comes down.
	v.brain.state = CivilianBrain.State.IDLE
	v.ai_enabled = false
	await step_ticks(1)
	v.global_position = Vector3(0, 0.05, -3.5)
	await step_ticks(4)
	p.router.inject_edge(&"interact")
	held = await TestWait.until(self, func() -> bool: return p.grab.is_holding(), 60)
	assert_true(held, "picked up again")
	var from := v.global_position
	p.router.inject_light_attack()
	var flew: bool = await TestWait.until(self, func() -> bool: return not p.grab.is_holding(), 60)
	assert_true(flew, "light throws it")
	var landed: bool = await TestWait.until(self, func() -> bool: return not v.is_held(), 240)
	assert_true(landed, "it lands and is let go")
	var flat := Vector2(v.global_position.x - from.x, v.global_position.z - from.z).length()
	assert_true(flat > 3.0, "thrown away from the hand (%.1f m)" % flat)
