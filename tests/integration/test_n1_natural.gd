extends IntegrationSuite
## N1 (the owner: "When leveling make a ding noise, at a certain grow size the Giant should be able to eat people for
## small amounts of health make that a permanent toggleable and picking up people toggleable as well, so there is just
## natural Giant abilities as he or she grows"): a level gained rings the bell on the UI bus; from stage 6 a giant
## holding a person eats them (the hand to the mouth, the gulp, an ordinary kill of his, 3.5 % of his health back, a
## 12 s cooldown), never below that stage, never a boss, a story foe, a titan's kind, the unkillable or a creature;
## "Eat" shows beside "Throw" on its rebindable key; the settings "Pick up people" and "Eat people" (on by default,
## saved with the others, two rows above the crush row) turn the prompt and the action off; a carried load is not a
## person; growing to stage 2 and 6 says so on the HUD; the growth track names the two stages.

const WOLF := "res://scenes/enemies/wolf.tscn"
const PROMPT := preload("res://ui/hud/interact_prompt.gd")

var messages: Array[String] = []


func before_each() -> void:
	await super()
	messages.clear()
	FactionState.reset_for_tests()
	FactionState.hub()
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, true, false)
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_PEOPLE, false)
	Settings.reset_bindings()
	Events.hud_message.connect(_on_message)


func after_each() -> void:
	for c: Dictionary in Events.hud_message.get_connections():
		if (c.callable as Callable).get_object() == self:
			Events.hud_message.disconnect(c.callable)
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, true, false)
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_FOOD, false)
	Settings.reset_bindings()
	InputRouter.eat_claims_input = false
	SkinnedRig.reset_for_tests()
	await super()


func _on_message(text: String, _kind: String) -> void:
	messages.append(text)


func _said(start: String, part: String) -> bool:
	for m: String in messages:
		if m.begins_with(start) and m.contains(part):
			return true
	return false


func _giant(stage: int, pos := Vector3(0, 0.05, 0)) -> GiantPlayer:
	var p := spawn_player(pos)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	if stage > 1:
		assert_true((p.growth.debug_set_stage(stage) as Dictionary).ok, "stage %d" % stage)
		await step_ticks(20)
	return p


## A soldier in front of him, within his grab reach.
func _soldier_before(p: GiantPlayer, id: String) -> SoldierEnemy:
	var d := float(p.profile.get("capsule_radius_m", 1.0)) + 1.2
	var s := spawn_soldier(p.global_position + Vector3(0, 0, -d), PI, id)
	await step_ticks(4)
	return s


func _pick_up(p: GiantPlayer) -> bool:
	p.router.inject_edge(&"interact")
	return await TestWait.until(self, func() -> bool: return p.grab.is_holding(), 90)


func _ready_to_act(p: GiantPlayer) -> bool:
	return await TestWait.until(self, func() -> bool:
		return p.controller.action == null and p.controller.state == CombatController.State.LOCOMOTION, 90)


# --------------------------------------------------------------------------- the ding

func test_a_level_gained_rings_the_bell_on_the_ui_bus() -> void:
	Audio.enable_for_tests()
	var p := await _giant(1)
	var cue := Audio.resolve_chain([CueRouter.LEVEL_DING])
	assert_eq(str(cue.get("id", "")), "sfx.ui.level_up", "the bell resolves to itself")
	assert_eq(str(cue.get("bus", "")), "UI", "on the UI bus (heard however low the music is)")
	assert_false(bool(cue.get("spatial", true)), "not placed in the world")
	Audio.router.queue.clear()
	var r: Dictionary = p.progression.add_xp(Progression.xp_for_level(3), "test")
	assert_true(int(r.new_level) > int(r.old_level), "a level gained (%d -> %d)" % [int(r.old_level), int(r.new_level)])
	var rang := 0
	for q: Dictionary in Audio.router.queue:
		if (q.chain as Array).has(CueRouter.LEVEL_DING):
			rang += 1
	assert_eq(rang, 1, "the bell rings at once for the first level")
	assert_true(int(r.new_level) - int(r.old_level) >= 2, "the award gives two levels")
	var later: Array = Audio.router.scheduled().filter(func(q: Dictionary) -> bool:
		return (q.chain as Array).has(CueRouter.LEVEL_DING))
	var gained := int(r.new_level) - int(r.old_level)
	assert_eq(later.size(), mini(gained, CueRouter.LEVEL_DING_MAX) - 1, "and once more for each other level (%d gained)" % gained)
	for i in later.size():
		assert_near(float((later[i] as Dictionary).due_s) - float(Audio.clock_s), CueRouter.LEVEL_DING_STAGGER_S * (i + 1),
			1e-3, "bell %d follows %.2f s after the one before" % [i + 2, CueRouter.LEVEL_DING_STAGGER_S])
	# a big award rings at most three
	Audio.router.queue.clear()
	Events.level_changed.emit(Sim.tick, 4, 9)
	var bells := Audio.router.scheduled().filter(func(q: Dictionary) -> bool:
		return (q.chain as Array).has(CueRouter.LEVEL_DING)).size()
	for q: Dictionary in Audio.router.queue:
		if (q.chain as Array).has(CueRouter.LEVEL_DING):
			bells += 1
	assert_eq(bells, mini(gained, CueRouter.LEVEL_DING_MAX) - 1 + CueRouter.LEVEL_DING_MAX, "five levels at once: three bells")
	assert_true(Audio.music.stingers.has("mus.stinger.level_up"), "beside the music's stinger")
	Audio.router.queue.clear()
	p.progression.add_xp(1, "test")
	for q: Dictionary in Audio.router.queue:
		assert_false((q.chain as Array).has(CueRouter.LEVEL_DING), "no bell without a level")
	var gulp := Audio.resolve_chain([CueRouter.GULP])
	assert_eq(str(gulp.get("id", "")), CueRouter.GULP, "the gulp resolves")
	assert_eq(str(gulp.get("bus", "")), "SFX", "on the effects bus")
	Audio.enable_for_tests(false)


# --------------------------------------------------------------------------- the rule

func test_the_stages_the_numbers_and_the_data() -> void:
	var two := GameData.get_record("growth.02")
	var one := GameData.get_record("growth.01")
	var ratio := PlayerGrab.pickup_ratio_of(GameData.get_action(PlayerGrab.GRAB_ID))
	assert_true(float(two.height_m) >= ratio * 1.8 and float(one.height_m) < ratio * 1.8,
		"stage %d is the first that picks a 1.8 m man up as he is" % NaturalAbilities.PICKUP_STAGE)
	assert_eq(NaturalAbilities.PICKUP_STAGE, 2, "pick up from stage 2")
	assert_eq(NaturalAbilities.EAT_STAGE, 6, "eat from stage 6")
	var six := GameData.get_record("growth.06")
	assert_true(1.8 <= 0.108 * float(six.height_m), "at stage 6 a man is no longer than the giant's palm")
	assert_false(NaturalAbilities.eat_unlocked(5), "not at stage 5")
	assert_true(NaturalAbilities.eat_unlocked(6) and NaturalAbilities.eat_unlocked(10), "from 6 on")
	assert_near(NaturalAbilities.heal_amount(1000.0), 35.0, 1e-6, "3.5 % of his health")
	var a := GameData.get_action(NaturalAbilities.EAT_ID)
	assert_true(a != null, "the eat action exists")
	assert_near(a.cooldown_s, 12.0, 1e-6, "a 12 s cooldown")
	assert_true(a.stamina_cost == 0.0 and a.essence_cost == 0.0, "it costs nothing")
	assert_true(bool(Settings.DEFAULTS[NaturalAbilities.PICKUP_SETTING]), "picking up on by default")
	# HUNT1: the giant eats sheep and food by default; people only when the player chooses it
	assert_eq(str(Settings.DEFAULTS[NaturalAbilities.DIET_SETTING]), NaturalAbilities.DIET_FOOD, "sheep and food by default")
	assert_eq(GameData.errors.size(), 0, "no data errors")


# --------------------------------------------------------------------------- eating

func test_a_stage_6_giant_eats_the_person_he_holds() -> void:
	var p := await _giant(6)
	var s := await _soldier_before(p, "test.n1_meal")
	assert_true(await _pick_up(p), "picked up as he is")
	await step_ticks(4)
	assert_true(p.grab.eat_available(), "a person in his hand at stage 6: he may eat them")
	assert_true(InputRouter.eat_claims_input, "the eat key is his while he holds them")
	var text := PROMPT.prompt_for(p, false)
	assert_true(text.contains("[Mouse Left] Throw") and text.ends_with("[Q] Eat"), "Eat beside Throw: %s" % text)
	assert_true(PROMPT.prompt_for(p, true).ends_with("[Y] Eat"), "the pad's: %s" % PROMPT.prompt_for(p, true))
	var pools := p.entity.combatant.pools
	pools.health = pools.health_max * 0.5
	var before := pools.health
	var xp0: int = p.progression.xp
	# his loot is the player's, as for any kill: straight to the inventory, nothing left in the world to fetch
	s.loot_table = "loot.wolf_hide"
	var hides0 := WorldState.count_of("item.hide")
	var awards: Array = []
	var on_loot := func(_t: int, world_id: String, item: String, count: int, recipient: String) -> void:
		awards.append([world_id, item, count, recipient])
	Events.loot_awarded.connect(on_loot)
	p.router.inject_edge(&"eat")
	var started_eating: bool = await TestWait.until(self, func() -> bool: return p.grab.eating(), 40)
	assert_true(started_eating, "the eat key starts the action (after the pickup's recovery)")
	assert_false(p.grab.eat_offered(), "no second Eat while eating")
	var mid: Vector3 = p.grab.socket_local()
	await step_ticks(int(0.45 * 60) - 6)
	var near: Vector3 = p.grab.socket_local()
	var k: float = p.grab.body_scale()
	assert_true(near.distance_to(PlayerGrab.MOUTH * k) < mid.distance_to(PlayerGrab.MOUTH * k),
		"the hand comes up to the mouth")
	assert_true(s.entity.is_alive(), "not yet: the hand is on its way")
	var gone: bool = await TestWait.until(self, func() -> bool: return not s.entity.is_alive(), 30)
	assert_true(gone, "eaten")
	await step_ticks(2)
	assert_false(p.grab.is_holding(), "the hand is empty")
	assert_false(s.visible, "the body is gone")
	assert_true(s.has_meta(NaturalAbilities.EATEN_META), "marked eaten (no death cry, no fall)")
	assert_true(deaths.has("test.n1_meal"), "a death")
	var eats := hits_on("test.n1_meal").filter(func(h: HitResult) -> bool:
		return h.event.action_id == NaturalAbilities.ACTION_ID)
	assert_true(eats.size() == 1 and (eats[0] as HitResult).killed and (eats[0] as HitResult).event.attacker_id == "player",
		"one ordinary hit of the player's killed him")
	assert_true(p.progression.xp > xp0, "his XP, as any kill (%d -> %d)" % [xp0, p.progression.xp])
	assert_near(pools.health - before, NaturalAbilities.heal_amount(pools.health_max), 0.5,
		"%.1f health back (%.1f %% of %.0f)" % [pools.health - before, 100.0 * NaturalAbilities.EAT_HEAL_FRACTION,
		pools.health_max])
	assert_eq(p.grab.eaten, 1, "one mouthful")
	Events.loot_awarded.disconnect(on_loot)
	assert_true(awards.has(["test.n1_meal", "item.hide", 1, "player"]), "his loot given to the player (%s)" % [awards])
	assert_eq(WorldState.count_of("item.hide"), hides0 + 1, "and in the inventory")
	assert_true(world.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is ItemPickup).is_empty(),
		"no pickup left in the world")
	# the cooldown: a second person cannot be eaten at once
	assert_true(await _ready_to_act(p), "the eat action over")
	var s2 := await _soldier_before(p, "test.n1_second")
	assert_true(await _pick_up(p), "a second picked up")
	await step_ticks(2)
	assert_true(p.grab.eat_offered(), "Eat is offered (the cooldown is the action's)")
	messages.clear()
	var h := pools.health
	assert_eq(p.grab.try_eat(), CombatController.Verdict.REJECT, "refused: still full")
	await step_ticks(1)
	assert_true(messages.has(PlayerGrab.EAT_COOLDOWN_TEXT), "the HUD says so (%s)" % [messages])
	assert_true(s2.entity.is_alive() and p.grab.is_holding(), "he still holds the second")
	assert_near(pools.health, h, 1e-6, "no health from a refusal")
	p.grab.drop()   # (a hold lets go by itself after 5 s; the cooldown is 12)
	var ready: bool = await TestWait.until(self, func() -> bool:
		return p.controller.cooldowns.is_ready(NaturalAbilities.EAT_ID, p.controller.now), 12 * 60)
	assert_true(ready, "the cooldown ends")
	await step_ticks(60)
	assert_true(await _ready_to_act(p) and await _pick_up(p), "picked up again")
	p.router.inject_edge(&"eat")
	var second: bool = await TestWait.until(self, func() -> bool: return not s2.entity.is_alive(), 90)
	assert_true(second, "after 12 s he eats again")


func test_below_stage_6_there_is_no_eating() -> void:
	var p := await _giant(5)
	var s := await _soldier_before(p, "test.n1_small")
	assert_true(await _pick_up(p), "a stage-5 giant picks him up")
	await step_ticks(4)
	assert_false(p.grab.eat_available(), "but may not eat him")
	assert_false(InputRouter.eat_claims_input, "the key is not his (pad Y still opens the Character menu)")
	assert_false(PROMPT.prompt_for(p, false).contains("Eat"), "no Eat on the prompt")
	p.router.inject_edge(&"eat")
	await step_ticks(40)
	assert_true(s.entity.is_alive() and p.grab.is_holding(), "the key does nothing")
	assert_eq(p.grab.try_eat(), CombatController.Verdict.REJECT, "and the action is refused")


func test_bosses_story_foes_the_unkillable_and_creatures_are_not_eaten() -> void:
	var p := await _giant(6)
	var cases := ["boss", "titan_kind", "unkillable"]
	for c: String in cases:
		var s := await _soldier_before(p, "test.n1_" + c)
		match c:
			"boss":
				var rec := (s.get("record") as Dictionary).duplicate(true)
				rec["boss_outcome"] = {"flag": "test.flag"}
				s.set("record", rec)
			"titan_kind":
				var rec := (s.get("record") as Dictionary).duplicate(true)
				rec["archetype"] = "titan"
				s.set("record", rec)
			"unkillable":
				s.entity.combatant.unkillable = true
		assert_true(NaturalAbilities.eat_refusal(p.entity, s.entity) != "", "%s: refused (%s)" % [c,
			NaturalAbilities.eat_refusal(p.entity, s.entity)])
		s.entity.stagger(3.0, "test")
		assert_true(await _ready_to_act(p), "%s: ready" % c)
		var held: bool = p.grab.try_grab() == CombatController.Verdict.ACCEPT \
				and await TestWait.until(self, func() -> bool: return p.grab.is_holding(), 60)
		assert_true(held, "%s: in his hand" % c)
		if held:
			await step_ticks(2)
			assert_false(p.grab.eat_available(), "%s: held, but not edible" % c)
			assert_false(PROMPT.prompt_for(p, false).contains("Eat"), "%s: no Eat on the prompt" % c)
			p.router.inject_edge(&"eat")
			await step_ticks(40)
			assert_true(s.entity.is_alive(), "%s: alive" % c)
			p.grab.drop()
		s.queue_free()
		await step_ticks(30)
	var w := (load(WOLF) as PackedScene).instantiate() as EnemyActor
	w.entity_id = "test.n1_wolf"
	w.ai_enabled = false
	w.position = p.global_position + Vector3(0, 0, -5.0)
	world.add_child(w)
	await step_ticks(2)
	assert_eq(NaturalAbilities.eat_refusal(p.entity, w.entity), "not_person", "a wolf is not a person")
	# a titan is never in the hand at all: twice a man's half-height rule, its plates, Grab immunity
	assert_eq(NaturalAbilities.eat_refusal(p.entity, null), "not_person", "nothing to eat")


# --------------------------------------------------------------------------- the switches

func test_eat_people_off_takes_the_prompt_and_the_action_away() -> void:
	var p := await _giant(6)
	var s := await _soldier_before(p, "test.n1_off")
	assert_true(await _pick_up(p), "picked up")
	await step_ticks(4)
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_OFF, false)
	await step_ticks(2)
	assert_false(p.grab.eat_available(), "eating off")
	assert_false(InputRouter.eat_claims_input, "the key is free")
	assert_false(PROMPT.prompt_for(p, false).contains("Eat"), "no Eat: %s" % PROMPT.prompt_for(p, false))
	p.router.inject_edge(&"eat")
	await step_ticks(45)
	assert_true(s.entity.is_alive() and p.grab.is_holding(), "the key does nothing")
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_PEOPLE, false)
	await step_ticks(2)
	assert_true(PROMPT.prompt_for(p, false).ends_with("Eat"), "on again: Eat is back")


func test_pick_up_people_off_takes_every_grab_of_a_person_away_but_not_a_load() -> void:
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, false, false)
	var p := await _giant(3)
	var s := await _soldier_before(p, "test.n1_nopick")
	await step_ticks(4)
	assert_eq(p.interact.current_prompt(), "", "no \"Pick up\" prompt")
	assert_eq(str(p.grab.slot_state().state), "", "the GRAB slot is empty")
	assert_eq(p.grab.check_target(s.entity, "hold", "", -1.0, p.grab.grab_pickup_ratio()), "people_off",
		"a person is no candidate")
	p.router.inject_edge(&"interact")
	await step_ticks(30)
	assert_false(p.grab.is_holding(), "E does nothing to him")
	s.entity.stagger(3.0, "test")
	await step_ticks(1)
	assert_eq(str(p.grab.find_candidate("hold").reason), "nothing_in_reach", "a staggered soldier is not lifted either")
	# a load is not a person: the king-stone is still taken up, carried and set down with E
	assert_true(p.haul.take_up("king_stone", "test.n1_source", "king-stone"), "a load is taken up")
	assert_true(p.haul.is_carrying(), "and carried")
	p.router.inject_edge(&"interact")
	await step_ticks(4)
	assert_false(p.haul.is_carrying(), "E sets it down")
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, true, false)
	await step_ticks(60)
	assert_eq(p.grab.check_target(s.entity, "hold", "", -1.0, p.grab.grab_pickup_ratio()), "",
		"on again: he may pick him up")


func test_the_switches_are_saved_and_have_their_rows_above_the_crush_row() -> void:
	for key: String in [NaturalAbilities.PICKUP_SETTING]:
		assert_true(Settings.values.has(key), "%s is kept in the settings file's values" % key)
		Settings._merge({key: false})
		assert_false(bool(Settings.get_value(key)), "%s: a saved 'off' is read back" % key)
		Settings._merge({key: "no"})
		assert_false(bool(Settings.get_value(key)), "%s: a wrong type is ignored" % key)
		Settings._merge({key: true})
		assert_true(bool(Settings.get_value(key)), "%s: a saved 'on' is read back" % key)
	# the settings page: the rows above the crush row (which stays the last). HUNT1: the Eat box is the diet's choice
	# ("What your giant eats": Sheep and food / People / Nothing), then HUNT1's two boxes
	var pages := SettingsPages.new()
	var page := pages.build_settings()
	add_child(page)
	var rows := pages.settings_rows()
	var pick := rows[rows.size() - 5][0] as CheckBox
	var eat := rows[rows.size() - 4][0] as OptionButton
	assert_true(pick != null and pick.button_pressed and eat != null, "the Pick up box, on, and the diet's choice")
	eat.select(2)
	eat.item_selected.emit(2)
	assert_false(NaturalAbilities.eat_on(), "Nothing switches eating off")
	pick.button_pressed = false
	assert_false(NaturalAbilities.pickup_on(), "the Pick up box switches picking up off")
	eat.select(1)
	eat.item_selected.emit(1)
	pick.button_pressed = true
	assert_true(NaturalAbilities.eat_on() and NaturalAbilities.pickup_on(), "and on")
	var last := rows[rows.size() - 1][0] as CheckBox
	assert_true(last != null, "the crush row is still the last")
	page.queue_free()
	# the key: Q and pad Y, rebindable; the help overlay and the launcher name it
	var defaults: Dictionary = GameData.get_record("input.default").get("actions", {})
	assert_eq(defaults.get("eat"), [{"key": "Q"}, {"joy_button": "y"}], "Q and pad Y by default")
	assert_true(InputBindings.ACTIONS.has("eat") and InputBindings.LABELS.has("eat"), "a rebindable action")
	var used := {}
	for a: String in defaults:
		if a == "eat":
			continue
		for ev: Dictionary in defaults[a]:
			if ev.has("key"):
				used[str(ev.key)] = a
	assert_false(used.has("Q"), "Q was free in play (%s)" % str(used.get("Q", "")))
	Settings.set_action_binding("eat", false, {"key": "K"})
	assert_eq(InputBindings.describe_action("eat", false), "K", "rebound")
	Settings.reset_bindings()
	var help := ""
	for r: Array in Hud.help_rows_for({}):
		help += "%s: %s\n" % [r[0], r[1]]
	assert_true(help.contains("Eat the person you hold"), "the help overlay lists it")
	assert_true(FileAccess.get_file_as_string("res://web/launcher.html").contains("Eat the person you hold"),
		"the launcher's controls list it")


# --------------------------------------------------------------------------- growing

func test_growing_says_what_the_giant_can_now_do() -> void:
	var p := await _giant(1)
	messages.clear()
	assert_true((p.growth.debug_set_stage(2) as Dictionary).ok, "stage 2")
	await step_ticks(2)
	assert_true(_said("You are big enough to pick people up.", "press E"), "stage 2: pick people up, with its key (%s)" % [messages])
	messages.clear()
	assert_true((p.growth.debug_set_stage(6) as Dictionary).ok, "stage 6")
	await step_ticks(2)
	assert_true(_said("You are big enough to eat people.", "press Q"), "stage 6: eat people, with its key (%s)" % [messages])
	messages.clear()
	assert_true((p.growth.debug_set_stage(7) as Dictionary).ok, "stage 7")
	await step_ticks(2)
	assert_false(_said("You are big enough", ""), "nothing new at 7")
	# HUNT1: with people on the diet but picking up off, it says where to turn it on; with the diet off or on
	# sheep and food (the default) it never mentions eating people
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, false, false)
	var off := NaturalAbilities.unlock_notices(5, 6)
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, true, false)
	assert_true(off.size() == 1 and off[0].contains("Settings"), "switched off, it says where to turn it on: %s" % [off])
	for d: String in [NaturalAbilities.DIET_OFF, NaturalAbilities.DIET_FOOD]:
		Settings.set_value(NaturalAbilities.DIET_SETTING, d, false)
		assert_eq(NaturalAbilities.unlock_notices(5, 6), PackedStringArray(), "diet %s: no word of eating people" % d)
	# the Character menu's growth track names the stages; the growth's summary lists them
	var track := CharacterScreen.growth_track(p)
	assert_eq(str((track[1] as Dictionary).get("natural", "")), "pick people up", "stage 2 on the track")
	assert_eq(str((track[5] as Dictionary).get("natural", "")), "eat people", "stage 6 on the track")
	assert_eq(str((track[3] as Dictionary).get("natural", "")), "", "nothing at stage 4")
	var s := PlayerGrowth.change_summary(GameData.get_record("growth.05"), GameData.get_record("growth.06"), {}, {}, [], {})
	assert_true("\n".join(s.lines).contains("New: you can eat people"), "the Grow tab's summary says so")
