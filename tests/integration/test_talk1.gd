extends IntegrationSuite
## TALK1 (the owner: "If in settings the pick up people is on I cannot talk to quest givers give an option for
## both"): with "Pick up people" on, a person in reach beside something else E uses (a quest giver's "Talk") no
## longer takes E from it: a tap of E talks, holding E picks the person up, and the prompt names both. With nothing
## else in reach E picks up at once, as before.

const PROMPT := preload("res://ui/hud/interact_prompt.gd")


class Talker extends Interactable:
	var used := 0

	func interact(_player: GiantPlayer) -> void:
		used += 1


func before_each() -> void:
	await super()
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, true, false)
	Settings.reset_bindings()


func after_each() -> void:
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, true, false)
	Settings.reset_bindings()
	SkinnedRig.reset_for_tests()
	await super()


func _giant() -> GiantPlayer:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	assert_true((p.growth.debug_set_stage(3) as Dictionary).ok, "stage 3")
	await step_ticks(20)
	return p


func _soldier_before(p: GiantPlayer, id: String) -> SoldierEnemy:
	var d := float(p.profile.get("capsule_radius_m", 1.0)) + 1.2
	var s := spawn_soldier(p.global_position + Vector3(0, 0, -d), PI, id)
	await step_ticks(4)
	return s


func _talker_at(p: GiantPlayer, pos: Vector3) -> Talker:
	var t := Talker.new()
	t.prompt = "Talk"
	t.interact_id = "test.talk1"
	p.get_parent().add_child(t)
	t.global_position = pos
	await step_ticks(8)
	return t


func test_a_tap_talks_and_a_hold_picks_up_beside_a_quest_giver() -> void:
	var p := await _giant()
	var s := await _soldier_before(p, "test.talk1_person")
	var t := await _talker_at(p, s.global_position)
	p.interact.refresh()
	assert_eq(p.interact.current_prompt(), "Talk", "the prompt is the talk")
	var text := PROMPT.prompt_for(p, false)
	assert_true(text.begins_with("[E] Talk"), "tap E talks: %s" % text)
	assert_true(text.contains("Hold [E] Pick up"), "hold E picks up: %s" % text)
	# a tap: E down and up at once
	p.router.set_injected_hold(&"interact", false)
	p.router.inject_edge(&"interact")
	await step_ticks(6)
	assert_eq(t.used, 1, "a tap talks")
	assert_false(p.grab.is_holding(), "a tap picks nobody up")
	await step_ticks(20)
	# a hold: E kept down
	p.router.set_injected_hold(&"interact", true)
	p.router.inject_edge(&"interact")
	await step_ticks(int(PlayerGrab.TAP_HOLD_TICKS / 2))
	assert_true(p.grab.tap_pending(), "still waiting to learn a tap from a hold")
	var held := await TestWait.until(self, func() -> bool: return p.grab.is_holding(), 120)
	assert_true(held, "a hold picks him up")
	assert_eq(t.used, 1, "a hold does not talk")
	p.router.set_injected_hold(&"interact", false)


func test_with_nothing_else_in_reach_e_picks_up_at_once() -> void:
	var p := await _giant()
	await _soldier_before(p, "test.talk1_alone")
	await step_ticks(PlayerGrab.CACHE_TICKS + 2)   # (the grab's cached candidate feeds the prompt)
	p.interact.refresh()
	assert_true(p.interact.current_prompt().begins_with("Pick up"), "the prompt is the pickup")
	assert_false(PROMPT.prompt_for(p, false).contains("Hold ["), "no hold line")
	p.router.inject_edge(&"interact")
	await step_ticks(1)
	assert_false(p.grab.tap_pending(), "nothing waits for a hold")
	assert_true(await TestWait.until(self, func() -> bool: return p.grab.is_holding(), 90), "E picks him up")


func test_pick_up_people_off_still_just_talks() -> void:
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, false, false)
	var p := await _giant()
	var s := await _soldier_before(p, "test.talk1_off")
	var t := await _talker_at(p, s.global_position)
	p.interact.refresh()
	assert_false(PROMPT.prompt_for(p, false).contains("Hold ["), "no hold line when picking up is off")
	p.router.inject_edge(&"interact")
	await step_ticks(4)
	assert_eq(t.used, 1, "E talks at once")
	assert_false(p.grab.is_holding(), "and picks nobody up")
