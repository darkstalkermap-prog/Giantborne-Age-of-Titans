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
## Every beard the look offers (assets/giant/parts).
const BEARDS := ["Beard_full", "Beard_forked", "Beard_long_forked", "Beard_short", "Beard_braided",
	"Beard_braided_moustache", "Beard_chin_braid", "Beard_mutton_chops"]

var messages: Array[String] = []


func before_each() -> void:
	await super()
	messages.clear()
	FactionState.reset_for_tests()
	FactionState.hub()
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, true, false)
	Settings.set_value(NaturalAbilities.EAT_SETTING, true, false)
	Settings.reset_bindings()
	Events.hud_message.connect(_on_message)


func after_each() -> void:
	for c: Dictionary in Events.hud_message.get_connections():
		if (c.callable as Callable).get_object() == self:
			Events.hud_message.disconnect(c.callable)
	Settings.set_value(NaturalAbilities.PICKUP_SETTING, true, false)
	Settings.set_value(NaturalAbilities.EAT_SETTING, true, false)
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
	for key: String in [NaturalAbilities.PICKUP_SETTING, NaturalAbilities.EAT_SETTING]:
		assert_true(bool(Settings.DEFAULTS[key]), "%s on by default" % key)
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


## The eat as drawn (the skinned rig, presentation only): the hand comes to the mouth the head bone puts where it is,
## the person turns head first toward it and goes in at his own size (a man is too big for the plain open mouth of a
## stage-6 giant: the jaw gapes, the head tips back and he goes down the swallow's line - no shrinking), and after the
## bite the empty hand comes back down from the mouth (never the self-buff's flung arms).
func test_the_eat_as_drawn_on_the_skinned_rig() -> void:
	SkinnedRig.enable_for_tests()
	PersonRig.enable_for_tests()   # (the held man's skeleton: his legs as he goes in)
	var p := await _giant(6)
	var rig := p.rig as SkinnedRig
	assert_true(rig != null and rig.layers_on(), "the skinned rig")
	var s := await _soldier_before(p, "test.n1_drawn")
	assert_true(await _pick_up(p), "picked up")
	assert_true(await _ready_to_act(p), "the pickup over")
	var vis := s.get_node("Visual") as Node3D
	var mod := rig.modifier()
	var late := {}
	var back: Array = []
	var legs := {"straight": 0, "frames": 0, "last_out": INF, "side": 0.0, "fold": 0.0, "knee": 0.0, "shut_out": 0}
	var gear := {"in_frames": 0, "gone": 0, "side": 0.0, "ahead": 0}
	var on_posed := func() -> void:
		var c := p.controller
		if not p.grab.eating():
			return
		var bt := rig.body.global_transform
		var mouth := bt * mod.eat_mouth
		var palm := bt * (mod.palm.l as Vector3)
		if c.phase() == ActionDef.Phase.WINDUP and c.elapsed >= c.action.windup_ticks - 5 and p.grab.is_holding():
			late.merge({"scale": vis.global_transform.basis.get_scale().y, "palm_mouth": palm.distance_to(mouth),
				"head_dir": vis.global_transform.basis.y.normalized().dot((mouth - palm).normalized()),
				"k": p.grab.body_scale(), "gape": mod.eat_gape, "mouth_gape": mod.mouth_gape, "fit": rig.eat_fit}, true)
		# the legs as he goes in (the tuck): folded at the hip and the knee, never straight out of the mouth; all of him
		# past the lips by the last frames drawn, and nothing wide of the line inside (through a cheek)
		if c.phase() == ActionDef.Phase.WINDUP and p.grab.is_holding() and mod.eat_reach > SkinnedRig.EAT_TUCK.x + 0.04:
			var against := rig.held_against_mouth()
			var knee := _knee_bend(s)
			legs.frames = int(legs.frames) + 1
			if knee < 30.0:
				legs.straight = int(legs.straight) + 1
			legs.knee = maxf(float(legs.knee), knee)
			legs.fold = maxf(float(legs.fold), float(s.rig.get("gulp_shown")))
			if not against.is_empty():
				legs.last_out = float(against.out)
				legs.side = maxf(float(legs.side), float(against.side))
				# (the mouth shutting short of what his feet need while any of him is still before the lips)
				if mod.mouth_open < 0.95 and float(against.out) > 0.0:
					legs.shut_out = int(legs.shut_out) + 1
				_gear_against(rig, against, gear)
		elif c.phase() == ActionDef.Phase.RECOVERY:
			if p.grab.is_holding() and mod.mouth_open < 0.95:
				var after := rig.held_against_mouth()
				if not after.is_empty() and float(after.out) > 0.0:
					legs.shut_out = int(legs.shut_out) + 1
			back.append([c.phase_fraction(), palm.distance_to(mouth) / p.grab.body_scale(), mod.eat_w])
	rig.posed.connect(on_posed)
	p.router.inject_edge(&"eat")
	await TestWait.until(self, func() -> bool: return p.grab.eating(), 40)
	await TestWait.until(self, func() -> bool: return not p.grab.eating(), 120)
	rig.posed.disconnect(on_posed)
	assert_false(s.entity.is_alive(), "eaten")
	assert_false(late.is_empty(), "the last frames before the bite were drawn")
	if not late.is_empty():
		assert_true(float(late.gape) > 0.9, "a man to a stage-6 giant takes the gape (%.2f)" % float(late.gape))
		assert_true(float(late.mouth_gape) > 0.5, "the jaw gapes as the hand comes up (%.2f)" % float(late.mouth_gape))
		assert_true(float(late.scale) > 0.97, "he goes in at his own size (scale %.2f)" % float(late.scale))
		assert_near(float(late.fit), 1.0, 0.02, "the gape fits him whole (eat_fit %.2f)" % float(late.fit))
		assert_true(float(late.head_dir) > 0.7, "head first toward the mouth (%.2f)" % float(late.head_dir))
		assert_true(float(late.palm_mouth) < 0.4 * float(late.k), "the hand at the mouth (%.2f m, k %.2f)" % [
			float(late.palm_mouth), float(late.k)])
	assert_true(int(legs.frames) >= 4, "the tuck drawn (%d frames)" % int(legs.frames))
	assert_eq(int(legs.straight), 0, "his knees bent all through the tuck (%d of %d frames straight)" % [int(legs.straight),
		int(legs.frames)])
	assert_true(float(legs.fold) > 0.8, "his legs folded as he goes in (%.2f)" % float(legs.fold))
	assert_true(float(legs.last_out) < -0.08,
		"all of him (feet, knees, hands) well past the lips by the last frame drawn, behind the lower teeth (%.3f)" %
		float(legs.last_out))
	assert_eq(int(legs.shut_out), 0, "never a part of him before the lips as the mouth shuts")
	_assert_gear_went_in(gear, "his sword")
	assert_true(float(legs.side) < 0.15, "nothing of him wide of the way in, inside the head (%.3f; the head's half width 0.23)" %
		float(legs.side))
	assert_false(s.has_meta(PersonRig.GULP_META), "the fold's note gone with the hold")
	assert_true(back.size() >= 10, "the recovery drawn (%d frames)" % back.size())
	if back.size() >= 10:
		assert_true(float(back[0][1]) < 0.45, "the empty hand still at the mouth after the bite (%.2f)" % float(back[0][1]))
		var steps_ok := true
		for i in range(1, back.size()):
			if float(back[i][2]) > float(back[i - 1][2]) + 1e-4:
				steps_ok = false
		assert_true(steps_ok, "the hand comes away from the mouth steadily (the eat weight only falls)")
		assert_true(float(back[back.size() - 1][2]) < 0.05, "and is the clip's own arm at the end")
	SkinnedRig.reset_for_tests()


## From stage 8 a man goes in through the plain open mouth (no gape): his boots are well in before the bite there too,
## and his sword goes in with him.
func test_at_stage_8_his_boots_are_in_before_the_bite() -> void:
	SkinnedRig.enable_for_tests()
	PersonRig.enable_for_tests()
	var p := await _giant(8)
	var rig := p.rig as SkinnedRig
	var mod := rig.modifier()
	var s := await _soldier_before(p, "test.n1_stage8")
	assert_true(await _pick_up(p) and await _ready_to_act(p), "picked up")
	var seen := {"last_out": INF, "gape": 1.0}
	var gear := {"in_frames": 0, "gone": 0, "side": 0.0, "ahead": 0}
	var on_posed := func() -> void:
		if not p.grab.eating() or not p.grab.is_holding() or p.controller.phase() != ActionDef.Phase.WINDUP:
			return
		seen.gape = mod.eat_gape
		var against := rig.held_against_mouth()
		if not against.is_empty() and mod.eat_reach > SkinnedRig.EAT_TUCK.x:
			seen.last_out = float(against.out)
			_gear_against(rig, against, gear)
	rig.posed.connect(on_posed)
	p.router.inject_edge(&"eat")
	await TestWait.until(self, func() -> bool: return p.grab.eating(), 40)
	await TestWait.until(self, func() -> bool: return not p.grab.eating(), 120)
	rig.posed.disconnect(on_posed)
	assert_false(s.entity.is_alive(), "eaten")
	assert_true(float(seen.gape) < 0.05, "no gape at stage 8 (%.2f)" % float(seen.gape))
	assert_true(float(seen.last_out) < -0.08, "all of him well past the lips by the last frame drawn (%.3f)" %
		float(seen.last_out))
	_assert_gear_went_in(gear, "his sword at stage 8")
	SkinnedRig.reset_for_tests()


## The held man's gear against the mouth for a frame of the tuck (`against`: SkinnedRig.held_against_mouth): once his
## head is at the lips, his gear drawn (never switched off), not wide of the way in (across the lips, through a cheek)
## and not standing out before the lips farther than he does.
func _gear_against(rig: SkinnedRig, against: Dictionary, gear: Dictionary) -> void:
	if float(against.head_out) > 0.0:
		return
	gear.in_frames = int(gear.in_frames) + 1
	var g := rig.held_gear_against_mouth()
	if g.is_empty():
		gear.gone = int(gear.gone) + 1
		return
	gear.side = maxf(float(gear.side), float(g.side))
	if float(g.out) > maxf(float(against.out), 0.0) + 0.01:
		gear.ahead = int(gear.ahead) + 1


func _assert_gear_went_in(gear: Dictionary, what: String) -> void:
	assert_true(int(gear.in_frames) >= 3, "%s: frames with his head past the lips (%d)" % [what, int(gear.in_frames)])
	assert_eq(int(gear.gone), 0, "%s drawn all the way in, never switched off" % what)
	assert_true(float(gear.side) < GEAR_SIDE_MAX, "%s never wide of the way in at the lips or past them (%.3f)" % [what,
		float(gear.side)])
	assert_eq(int(gear.ahead), 0, "%s never standing out before the lips farther than he does" % what)


## (Body space, stage-1 metres: about the gaping opening's half height; the head's half width is 0.23)
const GEAR_SIDE_MAX := 0.14


## Each role's gear goes in with him (a third-person eat at stage 6): a sword, a shield, a quiver; his long gear - a
## pike, a bow, a staff, a bannerman's pole and flag (the scene's own, not the look's gear) - is let go of as the hand
## brings him up and faded out before his head is at the lips (PersonRig.LONG_GEAR_M).
func test_every_roles_gear_goes_in_with_him() -> void:
	SkinnedRig.enable_for_tests()
	PersonRig.enable_for_tests()
	var p := await _giant(6)
	var rig := p.rig as SkinnedRig
	var mod := rig.modifier()
	var d := float(p.profile.get("capsule_radius_m", 1.0)) + 1.2
	for who: String in ["shieldman", "pikeman", "archer", "mage", "bannerman"]:
		var s := (load("res://scenes/enemies/%s.tscn" % who) as PackedScene).instantiate() as Node3D
		s.set("entity_id", "test.n1_" + who)
		s.set("ai_enabled", false)
		s.position = p.global_position + Vector3(0, 0, -d)
		s.rotation.y = PI
		world.add_child(s)
		await step_ticks(4)
		assert_true(await _pick_up(p) and await _ready_to_act(p), "%s picked up" % who)
		var long := _long_gear(s)
		assert_eq(long.is_empty(), who == "shieldman", "%s: his long gear (a shieldman has none)" % who)
		var gear := {"in_frames": 0, "gone": 0, "side": 0.0, "ahead": 0, "long_in": 0}
		var stowed := {"min": 1.0}
		var on_posed := func() -> void:
			var c := p.controller
			if not p.grab.eating() or not p.grab.is_holding() or c.phase() != ActionDef.Phase.WINDUP:
				return
			if mod.eat_reach >= SkinnedRig.EAT_STOW.y:
				stowed.min = minf(float(stowed.min), float(s.get_meta(PersonRig.STOW_META, 0.0)))
			var against := rig.held_against_mouth()
			if not against.is_empty():
				_gear_against(rig, against, gear)
				if float(against.head_out) <= 0.0:
					for mi: MeshInstance3D in long:
						if mi.is_visible_in_tree():
							gear.long_in = int(gear.long_in) + 1
		rig.posed.connect(on_posed)
		p.router.inject_edge(&"eat")
		await TestWait.until(self, func() -> bool: return p.grab.eating(), 40)
		await TestWait.until(self, func() -> bool: return not p.grab.eating(), 120)
		rig.posed.disconnect(on_posed)
		assert_false((s.get("entity") as CombatEntity).is_alive(), "%s eaten" % who)
		assert_true(float(stowed.min) > 0.99, "%s: his gear stowed before the turn head first is done (%.2f)" % [who,
			float(stowed.min)])
		assert_false(s.has_meta(PersonRig.STOW_META), "%s: the stow's note gone with the hold" % who)
		assert_eq(int(gear.long_in), 0, "%s: his long gear faded out before his head is at the lips" % who)
		if who in ["pikeman", "mage"]:
			assert_true(int(gear.in_frames) >= 3, "%s: frames with his head past the lips (%d)" % [who, int(gear.in_frames)])
			assert_eq(int(gear.gone), int(gear.in_frames), "%s: nothing of his gear left to go in" % who)
		else:
			_assert_gear_went_in(gear, who)
		await _ready_to_act(p)
		p.controller.cooldowns.clear()   # (the cooldown has its own test; it is not waited out for every role)
		await step_ticks(2)
	SkinnedRig.reset_for_tests()


## A held person's long gear (a bannerman's pole and flag, a pike) never passes through the giant's head, chest or
## carrying arm while he is carried - held, walking, a throw's windup - upright in the fist at stage 6 and tucked under the arm at
## stage 2, and is back in his hand as it was after he is put down (PersonRig.CARRY_META).
func test_long_gear_clear_of_the_giant_while_carried() -> void:
	SkinnedRig.enable_for_tests()
	PersonRig.enable_for_tests()
	var p := await _giant(6)
	await _carried_clear(p, "bannerman", 6)   # (a pike held up is carried as his pole is: the tuck below takes both)
	SkinnedRig.reset_for_tests()


func test_long_gear_clear_of_the_giant_under_the_arm() -> void:
	SkinnedRig.enable_for_tests()
	PersonRig.enable_for_tests()
	var p := await _giant(2)
	await _carried_clear(p, "bannerman", 2)
	await _carried_clear(p, "pikeman", 2)
	SkinnedRig.reset_for_tests()


func _carried_clear(p: GiantPlayer, who: String, stage: int) -> void:
	var rig := p.rig as SkinnedRig
	var d := float(p.profile.get("capsule_radius_m", 1.0)) + 1.2
	var s := (load("res://scenes/enemies/%s.tscn" % who) as PackedScene).instantiate() as Node3D
	s.set("entity_id", "test.n1_carry_%s_%d" % [who, stage])
	s.set("ai_enabled", false)
	s.position = p.global_position + p.global_transform.basis * Vector3(0, 0, -d)
	s.rotation.y = p.rotation.y + PI
	world.add_child(s)
	await step_ticks(4)
	var long := _long_gear(s)
	assert_false(long.is_empty(), "%s: long gear" % who)
	var what := "%s at stage %d" % [who, stage]
	var seen := {"frames": 0, "inside": 0, "where": ""}
	var on_posed := func() -> void:
		if not p.grab.is_holding():
			return
		seen.frames = int(seen.frames) + 1
		var hit := _gear_in_giant(p, long)
		if hit != "":
			seen.inside = int(seen.inside) + 1
			seen.where = "%s, %s" % [hit, p.controller.action.id if p.controller.action != null else "held"]
	assert_true(await _pick_up(p) and await _ready_to_act(p), "%s picked up" % what)
	rig.posed.connect(on_posed)   # (from the pickup's end: eased into the carry as well)
	await step_ticks(6)
	p.router.set_injected_move(Vector2(0, -0.6))
	await step_ticks(20)
	p.router.set_injected_move(Vector2.ZERO)
	p.router.inject_light_attack()
	await TestWait.until(self, func() -> bool:
		return p.controller.action != null and PlayerGrab.is_throw(p.controller.action), 30)
	await TestWait.until(self, func() -> bool: return p.controller.phase() != ActionDef.Phase.WINDUP, 60)
	rig.posed.disconnect(on_posed)
	assert_true(int(seen.frames) >= 30, "%s: carried frames (%d)" % [what, int(seen.frames)])
	assert_eq(int(seen.inside), 0, "%s: his long gear never inside the giant's head, chest or carrying arm (%s)" % [what, seen.where])
	await TestWait.until(self, func() -> bool: return not p.grab.is_holding(), 60)
	s.queue_free()
	await _ready_to_act(p)
	p.controller.cooldowns.clear()   # (the next role picked up straight away)
	await step_ticks(2)


## A put-down: the gear eased back to his hand as it was.
func test_long_gear_back_in_his_hand_after_a_put_down() -> void:
	SkinnedRig.enable_for_tests()
	PersonRig.enable_for_tests()
	var p := await _giant(6)
	var d := float(p.profile.get("capsule_radius_m", 1.0)) + 1.2
	var s := (load("res://scenes/enemies/bannerman.tscn") as PackedScene).instantiate() as Node3D
	s.set("entity_id", "test.n1_put_down")
	s.set("ai_enabled", false)
	s.position = p.global_position + Vector3(0, 0, -d)
	s.rotation.y = PI
	world.add_child(s)
	await step_ticks(4)
	var r := s.get("rig") as PersonRig
	var rest := {}
	for n: String in PersonRig.STOW_PROPS:
		rest[n] = (s.get_node("Visual/Body/" + n) as Node3D).transform
	var mats := {}
	for mi: MeshInstance3D in _long_gear(s):
		mats[mi] = mi.material_override
	assert_true(await _pick_up(p) and await _ready_to_act(p), "picked up")
	await step_ticks(15)
	assert_eq(float(r.get("_carry_w")), 1.0, "carried")
	var pole := s.get_node("Visual/Body/Pole") as Node3D
	assert_false(pole.transform.is_equal_approx(rest.Pole), "his pole carried out from the giant")
	assert_true(p.grab.drop(), "put down")
	var w: Array = []
	var on_posed := func() -> void:
		w.append(float(r.get("_carry_w")))
	(p.rig as SkinnedRig).posed.connect(on_posed)
	await step_ticks(20)
	(p.rig as SkinnedRig).posed.disconnect(on_posed)
	var eased := true
	var between := 0
	for i in w.size():
		if i > 0:
			eased = eased and float(w[i]) <= float(w[i - 1])
		if float(w[i]) > 0.0 and float(w[i]) < 1.0:
			between += 1
	assert_true(eased and between >= 4, "eased back into his hand, never popped (%s)" % str(w.slice(0, 6)))
	assert_eq(float(r.get("_carry_w")), 0.0, "back in his hand")
	for n: String in rest:
		assert_true((s.get_node("Visual/Body/" + n) as Node3D).transform.is_equal_approx(rest[n]), "%s as it was" % n)
	for mi: MeshInstance3D in mats:
		assert_true(mi.visible and mi.material_override == mats[mi], "%s drawn as it was" % mi.name)
	SkinnedRig.reset_for_tests()


## A person's long gear: the look's weapon longer than PersonRig.LONG_GEAR_M and a bannerman's pole, tip and flag.
func _long_gear(s: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var h := float((s.get("rig") as PersonRig).look.get("height_scale", 1.0))
	for n in s.get_node("Visual").find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		if PersonRig.STOW_PROPS.has(str(mi.name)) or PersonRig.STOW_PROPS.has(str(mi.get_parent().name)):
			out.append(mi)
		elif mi.name.begins_with("Gear_") and (mi.transform * mi.mesh.get_aabb()).size.y > PersonRig.LONG_GEAR_M * h:
			out.append(mi)
	return out


## Where `gear` is inside the giant's head, chest or carrying arm ("" if nowhere): points through each piece's box, in
## the giant's own space at stage-1 metres, against the head's box (Body_Head's), the chest's (from the hip to the
## neck, the shoulders' width less the arms, the chest's depth) and the carrying arm's two capsules.
func _gear_in_giant(p: GiantPlayer, gear: Array[MeshInstance3D]) -> String:
	var rig := p.rig as SkinnedRig
	var sk := rig.skeleton()
	var k: float = p.grab.body_scale()
	var to_giant := p.global_transform.affine_inverse()
	var bone := func(b: String) -> Vector3:
		return to_giant * (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b)).origin) / k
	var head_mi := rig.model().mesh("Body_Head")
	var head := (to_giant * head_mi.global_transform) * head_mi.get_aabb()
	head = AABB(head.position / k, head.size / k)
	var hip: Vector3 = bone.call("pelvis")
	var neck: Vector3 = bone.call("neck_01")
	var chest_at: Vector3 = bone.call("spine_03")
	var half := absf((bone.call("upperarm_l") as Vector3).x - (bone.call("upperarm_r") as Vector3).x) * 0.5 * CHEST_SHARE
	var chest := AABB(Vector3(chest_at.x - half, hip.y, chest_at.z - CHEST_DEPTH * 0.5), Vector3(half * 2.0,
		neck.y - hip.y, CHEST_DEPTH))
	var shoulder: Vector3 = bone.call("upperarm_l")
	var elbow: Vector3 = bone.call("lowerarm_l")
	var wrist := elbow.lerp(bone.call("hand_l") as Vector3, FOREARM_SHARE)
	for mi: MeshInstance3D in gear:
		if not mi.is_visible_in_tree():
			continue
		var a := mi.get_aabb()
		var xf := to_giant * mi.global_transform
		var n := Vector3i(_steps(a.size.x), _steps(a.size.y), _steps(a.size.z))
		for i in n.x:
			for j in n.y:
				for l in n.z:
					var q: Vector3 = xf * (a.position + a.size * Vector3(float(i) / (n.x - 1), float(j) / (n.y - 1),
						float(l) / (n.z - 1))) / k
					if head.has_point(q):
						return "%s in the head at %s" % [mi.name, q]
					if chest.has_point(q):
						return "%s in the chest at %s" % [mi.name, q]
					if q.distance_to(Geometry3D.get_closest_point_to_segment(q, shoulder, elbow)) < UPPER_ARM_R \
							or q.distance_to(Geometry3D.get_closest_point_to_segment(q, elbow, wrist)) < FOREARM_R:
						return "%s in the carrying arm at %s" % [mi.name, q]
	return ""


## (the chest box: this share of the shoulders' width, this deep, stage-1 metres; the carrying arm: the upper arm and
## the forearm short of the fist that holds him, as round as this)
const CHEST_SHARE := 0.8
const CHEST_DEPTH := 0.45
const UPPER_ARM_R := 0.1
const FOREARM_R := 0.08
const FOREARM_SHARE := 0.7


static func _steps(size: float) -> int:
	return clampi(int(ceil(size / 0.15)) + 1, 2, 24)


## The held person's knee bend as drawn (degrees, the lesser of the two legs: 0 straight).
func _knee_bend(s: Node) -> float:
	var r := s.get("rig") as PersonRig
	if r == null or r.model() == null:
		return -1.0
	var sk := r.model().skeleton()
	var least := INF
	for side: String in ["l", "r"]:
		var hip := sk.get_bone_global_pose(sk.find_bone("thigh_" + side)).origin
		var knee := sk.get_bone_global_pose(sk.find_bone("calf_" + side)).origin
		var foot := sk.get_bone_global_pose(sk.find_bone("foot_" + side)).origin
		least = minf(least, rad_to_deg((knee - hip).angle_to(foot - knee)))
	return least


## The mouth as drawn (GiantJaw): the head and the beard carry the "mouth_open" shape (the head also its dark inside in
## UV2.x, the beard none), shut at rest, open at the bite, shut again early in the recovery (the swallow); the teeth
## and the tongue behind the lips are drawn only while it stands open.
func test_the_mouth_opens_for_the_bite_and_shuts_for_the_swallow() -> void:
	SkinnedRig.enable_for_tests()
	var p := await _giant(6)
	var rig := p.rig as SkinnedRig
	assert_true(rig != null and rig.layers_on(), "the skinned rig")
	var head := rig.model().mesh("Body_Head")
	assert_true(head != null and GiantJaw.has_shape(head.mesh), "the head has the mouth's shape")
	var beards := rig.skeleton().get_children().filter(func(c: Node) -> bool:
		return c is MeshInstance3D and (c as MeshInstance3D).visible and str(c.name).begins_with("Beard"))
	assert_false(beards.is_empty(), "the default look wears a beard")
	for b: MeshInstance3D in beards:
		assert_true(GiantJaw.has_shape(b.mesh), "%s opens with the jaw" % b.name)
		assert_true(GiantJaw.has_shape(b.mesh, GiantJaw.SHAPE_GAPE), "%s gapes with it" % b.name)
	assert_true(head != null and GiantJaw.has_shape(head.mesh, GiantJaw.SHAPE_GAPE), "the head has the gape")
	var inside := func(m: Mesh) -> float:
		var a := m.surface_get_arrays(0)
		var uv2: Variant = a[Mesh.ARRAY_TEX_UV2]
		var most := 0.0
		if uv2 is PackedVector2Array:
			for v: Vector2 in uv2:
				most = maxf(most, v.x)
		return most
	if head != null:
		assert_true(float(inside.call(head.mesh)) > 0.9, "the head's mouth is dark inside (UV2.x)")
	for b: MeshInstance3D in beards:
		assert_true(float(inside.call(b.mesh)) == 0.0, "%s has no inside" % b.name)
	var open_of := func() -> float:
		var i := head.find_blend_shape_by_name(GiantJaw.SHAPE)
		return head.get_blend_shape_value(i) if i >= 0 else -1.0
	var gape_of := func() -> float:
		var i := head.find_blend_shape_by_name(GiantJaw.SHAPE_GAPE)
		return head.get_blend_shape_value(i) if i >= 0 else -1.0
	var s := await _soldier_before(p, "test.n1_mouth")
	assert_true(await _pick_up(p), "picked up")
	assert_true(await _ready_to_act(p), "the pickup over")
	await step_ticks(2)
	assert_eq(float(open_of.call()), 0.0, "shut while he holds them")
	assert_eq(float(gape_of.call()), 0.0, "and no gape")
	# the teeth and the tongue: built behind the lips, skinned as the head, carrying the jaw's shape, drawn only open
	var mouth_in := rig.skeleton().get_node_or_null(GiantJaw.INSIDE_NAME) as MeshInstance3D
	assert_true(mouth_in != null and mouth_in.mesh != null, "the mouth has its inside (teeth and a tongue)")
	if mouth_in != null:
		assert_false(mouth_in.visible, "not drawn while the mouth is shut")
		assert_eq(mouth_in.mesh.get_surface_count(), 2, "teeth and a tongue")
		assert_true(GiantJaw.has_shape(mouth_in.mesh), "the lower teeth and the tongue open with the jaw")
		assert_true(mouth_in.skin == head.skin and mouth_in.skeleton == NodePath(".."), "skinned as the head is")
		var a := mouth_in.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var box := AABB(v[0], Vector3.ZERO)
		for q in v:
			box = box.expand(q)
		assert_true(box.position.z > 0.15 and box.end.z < GiantJaw.INSIDE_BOX_MAX.z and absf(box.get_center().x) < 0.01,
			"behind the lips, in the mouth's middle (%s)" % box)
	var seen := {"bite": -1.0, "late": -1.0, "windup_early": -1.0, "inside_bite": false, "inside_late": true,
		"inside_layers": true}
	var on_posed := func() -> void:
		var c := p.controller
		if c.action == null or c.action.id != NaturalAbilities.EAT_ID:
			return
		if c.phase() == ActionDef.Phase.WINDUP and c.phase_fraction() < 0.3:
			seen.windup_early = maxf(float(seen.windup_early), float(open_of.call()))
		elif c.phase() == ActionDef.Phase.ACTIVE:
			seen.bite = maxf(float(seen.bite), float(open_of.call()))
			seen.gape = maxf(float(seen.get("gape", 0.0)), float(gape_of.call()))
			if mouth_in != null:
				seen.inside_bite = mouth_in.visible
				seen.inside_layers = mouth_in.layers == head.layers
		elif c.phase() == ActionDef.Phase.RECOVERY and c.phase_fraction() > 0.5:
			seen.late = maxf(float(seen.late), float(open_of.call()))
			if mouth_in != null:
				seen.inside_late = seen.inside_late and not mouth_in.visible
	rig.posed.connect(on_posed)
	p.router.inject_edge(&"eat")
	await TestWait.until(self, func() -> bool: return p.grab.eating(), 40)
	await TestWait.until(self, func() -> bool: return not p.grab.eating(), 120)
	await step_ticks(2)
	rig.posed.disconnect(on_posed)
	assert_false(s.entity.is_alive(), "eaten")
	assert_eq(float(seen.windup_early), 0.0, "still shut as the hand starts up")
	assert_true(float(seen.bite) > 0.95, "wide open at the bite (%.2f)" % float(seen.bite))
	assert_true(float(seen.get("gape", 0.0)) > 0.9, "a man to a stage-6 giant: the gape at the bite (%.2f)" % float(seen.get("gape", 0.0)))
	assert_eq(float(seen.late), 0.0, "shut again by the second half of the recovery (the swallow)")
	assert_true(bool(seen.inside_bite) and bool(seen.inside_layers), "the teeth and the tongue drawn at the bite, on the head's layer")
	assert_true(bool(seen.inside_late), "and hidden again once the mouth is shut")
	assert_eq(float(open_of.call()), 0.0, "shut after")
	assert_eq(float(gape_of.call()), 0.0, "no gape after")
	SkinnedRig.reset_for_tests()


## A beard parts round the gaping mouth (GiantJaw's cards): with the jaw at its full gape, next to none of any beard's
## hair is left across the opening (between the lips, about the middle), where much of it hangs at rest - the open
## mouth, the teeth and the person going in show with every beard. Nothing moves at rest (the shapes' weights are 0).
func test_every_beard_parts_round_the_gaping_mouth() -> void:
	var low := GiantJaw.moved(Vector3(0.0, GiantJaw.SLIT_Y, 0.29), 1.0, false, GiantJaw.GAPE_DEG)
	var y0 := low.y + 0.012
	var opening := AABB(Vector3(-0.03, y0, 0.2), Vector3(0.06, GiantJaw.SLIT_Y - 0.004 - y0, 0.16))
	# (and out to the lips' corners: the short beard, one sheet, once sagged and stretched over them)
	var wide := AABB(Vector3(-0.045, y0, 0.2), Vector3(0.09, GiantJaw.SLIT_Y - 0.004 - y0, 0.16))
	for id: String in BEARDS:
		var inst := (load("res://assets/giant/parts/%s.glb" % id) as PackedScene).instantiate()
		var found := inst.find_children("*", "MeshInstance3D", true, false)
		assert_false(found.is_empty(), "%s has its mesh" % id)
		if found.is_empty():
			inst.free()
			continue
		var m := GiantJaw.mouthed((found[0] as MeshInstance3D).mesh, false) as ArrayMesh
		assert_true(GiantJaw.has_shape(m) and GiantJaw.has_shape(m, GiantJaw.SHAPE_GAPE), "%s: the open and the gape" % id)
		var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var sh: Array = m.surface_get_blend_shape_arrays(0)
		var o: PackedVector3Array = sh[m.get_blend_shape_count() - 2][Mesh.ARRAY_VERTEX]
		var g: PackedVector3Array = sh[m.get_blend_shape_count() - 1][Mesh.ARRAY_VERTEX]
		var rel := m.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
		var at_rest := 0
		var gaping := 0
		var corners := 0
		var base: PackedVector3Array = (found[0] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var same := base.size() == v.size()
		for i in v.size():
			if opening.has_point(v[i]):
				at_rest += 1
			var at := (v[i] + o[i] + g[i]) if rel else (o[i] + g[i] - v[i])
			if opening.has_point(at):
				gaping += 1
			if wide.has_point(at):
				corners += 1
			if same and not base[i].is_equal_approx(v[i]):
				same = false
		# (the base face pass's narrower nose leaves the mutton chops' moustache over less of the opening: 26 points on
		# its build, 59 before; it still covers the mouth at rest and parts as the others do)
		var least := 20 if id == "Beard_mutton_chops" else 30
		assert_true(at_rest >= least and gaping <= 10,
			"%s: hair across the opening %d at rest, %d at the gape" % [id, at_rest, gaping])
		if id == "Beard_short":
			assert_true(corners <= 6, "%s: next to no hair over the opening's corners at the gape (%d)" % [id, corners])
		assert_true(same, "%s: the beard at rest is its own mesh, vertex for vertex" % id)
		inst.free()


## The hold as drawn: a person is carried in the closed off fist (the part held - the waist, or a big body's trunk -
## on the fist's grip axis where the fingers close round it), upright before the belly when he is small beside the
## giant and tucked flat under the arm at the hip when big (carry_big), through the walk and a throw's windup; the fingers wrap the
## body as wide as it is (open further for a wide one, none of them into it). The simulation's socket is the gameplay
## one throughout.
func test_the_person_rides_in_the_fist_at_stage_2() -> void:
	await _rides_in_the_fist(2)


func test_the_person_rides_in_the_fist_at_stage_6() -> void:
	await _rides_in_the_fist(6)


func _rides_in_the_fist(stage: int) -> void:
	SkinnedRig.enable_for_tests()
	PersonRig.enable_for_tests()   # (the held man's skeleton: his limbs hang in the tuck)
	var p := await _giant(stage)
	var rig := p.rig as SkinnedRig
	var mod := rig.modifier()
	var s := await _soldier_before(p, "test.n1_fist_%d" % stage)
	var vis := s.get_node("Visual") as Node3D
	var base_inv := vis.transform.affine_inverse()   # (the held body's own frame as drawn: its visual's less its own place)
	assert_true(await _pick_up(p), "stage %d: picked up" % stage)
	assert_true(await _ready_to_act(p), "the pickup over")
	var k: float = p.grab.body_scale()
	var worst := {"gap": 0.0, "frames": 0, "into": 0.0, "upright": 1.0}
	var on_posed := func() -> void:
		if not p.grab.is_holding() or not mod.in_fist:
			return
		var drawn := MotionSmoothing.drawn_transform(vis) * base_inv
		var held_at := drawn * rig.held_grip_local(s)
		var centre := MotionSmoothing.drawn_transform(rig.body) * mod.held_centre
		worst.gap = maxf(float(worst.gap), held_at.distance_to(centre) / k)
		worst.frames = int(worst.frames) + 1
		for f: String in mod.finger_clear:
			if float(mod.finger_clear[f]) < float(worst.into):
				worst.into = float(mod.finger_clear[f])
				worst.finger = "%s (curl %.2f, %s)" % [f, float(mod.finger_curl.get(f, -1.0)),
					"in an action" if p.controller.action != null else "carried"]
		if p.controller.action == null:
			var up := drawn.basis.y.normalized().dot(Vector3.UP)
			worst.upright = minf(float(worst.upright), up)
			worst.lying = maxf(float(worst.get("lying", 0.0)), absf(up))
			var fwd := (MotionSmoothing.drawn_transform(rig.body).basis * Vector3.FORWARD).normalized()
			worst.head_fwd = minf(float(worst.get("head_fwd", 1.0)), drawn.basis.y.normalized().dot(fwd))
			var out := (MotionSmoothing.drawn_transform(rig.body).basis * Vector3.LEFT).normalized()
			worst.head_out = minf(float(worst.get("head_out", 1.0)), drawn.basis.y.normalized().dot(out))
			worst.head_up = minf(float(worst.get("head_up", 1.0)), up)
			worst.hang = minf(float(worst.get("hang", 1.0)), float(s.rig.get("hang_shown")))
			# (his head before the giant's belly, in the giant's own frame x k: seen past his front)
			var head_at := rig.body.to_local(drawn * Vector3(0.0, float(rig.held_grip_local(s).y) * 1.9, 0.0))
			worst.head_z = maxf(float(worst.get("head_z", -INF)), head_at.z)
	rig.posed.connect(on_posed)
	await step_ticks(10)
	assert_near(mod.carry_w, 1.0, 1e-6, "stage %d: the carry's pose" % stage)
	if stage == 2:
		assert_true(mod.carry_big > 0.9, "a man to a stage-2 giant is carried at his side (%.2f)" % mod.carry_big)
	else:
		assert_true(mod.carry_big < 0.05, "a man to a stage-6 giant is carried before the belly (%.2f)" % mod.carry_big)
	assert_true(mod.held_gap.length() > 0.3, "the fist carries the body away from the gameplay socket (%.2f)" % mod.held_gap.length())
	assert_eq(mod.finger_curl.size(), 5, "stage %d: the four fingers and the thumb shaped to the body" % stage)
	if stage == 6:
		assert_true(mod.held_r > 0.02, "a man's waist is wider than the grip's haft at stage 6 (%.3f)" % mod.held_r)
		assert_true(float(mod.finger_curl.get("index", 1.0)) < 0.95,
			"so the fingers stand open round it (index %.2f)" % float(mod.finger_curl.get("index", 1.0)))
	var sock: Vector3 = p.grab.socket_local()
	assert_true(sock.distance_to((PlayerGrab.SOCKETS.torso_fist[0] as Vector3) * k) < 1e-4,
		"the simulation's socket is the gameplay one (%s)" % sock)
	var from := p.global_position
	p.router.set_injected_move(Vector2(0, -0.6))
	await step_ticks(40)
	p.router.set_injected_move(Vector2.ZERO)
	assert_true(p.global_position.distance_to(from) > 0.5, "he walked with the body")
	assert_true(p.grab.is_holding() and mod.in_fist, "still in the fist after the walk")
	p.router.inject_light_attack()
	await TestWait.until(self, func() -> bool:
		return p.controller.action != null and PlayerGrab.is_throw(p.controller.action), 60)
	await TestWait.until(self, func() -> bool: return not p.grab.is_holding(), 60)
	rig.posed.disconnect(on_posed)
	assert_true(int(worst.frames) > 30, "stage %d: the hold drawn (%d frames)" % [stage, int(worst.frames)])
	assert_true(float(worst.gap) < 0.02,
		"stage %d: the part held on the fist's grip through the hold, the walk and the throw's windup (%.3f)" % [
		stage, float(worst.gap)])
	assert_true(float(worst.into) > -0.004, "stage %d: no finger sinks into the body (%.4f: %s)" % [stage, float(worst.into),
		str(worst.get("finger", ""))])
	if stage == 2:
		assert_true(float(worst.lying) < 0.5, "stage 2: the body lies along his side under the arm (%.2f)" % float(worst.lying))
		assert_true(float(worst.head_fwd) > 0.8, "his head toward the giant's front (%.2f)" % float(worst.head_fwd))
		assert_true(float(worst.head_up) > 0.2, "a little head up, not hanging head down (%.2f)" % float(worst.head_up))
		assert_true(float(worst.head_out) > 0.15, "and turned out from the giant's side (%.2f)" % float(worst.head_out))
		assert_true(float(worst.head_z) < -0.3, "his head stands out before the giant's belly (%.2f)" % float(worst.head_z))
		assert_true(float(worst.hang) > 0.5, "his limbs hang toward the ground (%.2f)" % float(worst.hang))
		assert_true(float(worst.into) > -0.004, "the hand round him still (%.4f)" % float(worst.into))
	else:
		assert_true(float(worst.upright) > 0.8, "stage %d: the body upright in the carry (%.2f)" % [stage, float(worst.upright)])
	assert_eq(rig.fp_carry_arm, 0.0, "stage %d: third person leaves the first-person fade alone" % stage)
	SkinnedRig.reset_for_tests()


## A put-down eases the body out of the hand (SkinnedRig.LET_GO_S) rather than it jumping to where it is put; while
## held, a point on the body (a hit number's) maps to where it is drawn (SkinnedRig.drawn_point).
func test_a_put_down_eases_the_body_out_of_the_fist() -> void:
	SkinnedRig.enable_for_tests()
	var p2 := await _giant(6)
	var rig2 := p2.rig as SkinnedRig
	var s2 := await _soldier_before(p2, "test.n1_put_down")
	var vis := s2.get_node("Visual") as Node3D
	var base_inv := vis.transform.affine_inverse()
	assert_true(await _pick_up(p2) and await _ready_to_act(p2), "picked up")
	await step_ticks(4)
	# a hit number on the held body (HitFeedback: a crush's) is put on it where it is drawn, not where it is simulated
	var sim_at := s2.entity.anchor_position()
	var drawn_at := MotionSmoothing.drawn_transform(vis) * base_inv * (s2.global_transform.affine_inverse() * sim_at)
	var shown_at := SkinnedRig.drawn_point(s2, sim_at)
	assert_true(shown_at.distance_to(drawn_at) < 0.05 and shown_at.distance_to(sim_at) > 1.0,
		"the held body's point as drawn (%.2f m from the drawn torso, %.2f m from the simulated one)"
		% [shown_at.distance_to(drawn_at), shown_at.distance_to(sim_at)])
	p2.grab.drop()
	await step_ticks(1)
	assert_true(rig2.letting_go() == s2, "the put-down eases the body out of the fist")
	await step_ticks(30)
	assert_true(rig2.letting_go() == null, "and is done in a moment")
	var at := s2.entity.anchor_position()
	assert_true(SkinnedRig.drawn_point(s2, at) == at and not s2.has_meta(SkinnedRig.DRAWN_META),
		"set down, it is drawn where it is")
	SkinnedRig.reset_for_tests()


## The sounds of a held person come from where he is drawn (in the fist, metres from the gameplay socket that is his
## simulated place at stage 6), and follow him there while they play (the walk); the gulp comes from the drawn mouth.
func test_a_held_persons_sounds_come_from_where_he_is_drawn() -> void:
	Audio.enable_for_tests()
	SkinnedRig.enable_for_tests()
	var p := await _giant(6)
	var rig := p.rig as SkinnedRig
	var s := await _soldier_before(p, "test.n1_sound")
	assert_true(await _pick_up(p) and await _ready_to_act(p), "picked up")
	await step_ticks(4)
	var sim_chest := s.global_position + Vector3.UP * s.entity.combatant.height_m * 0.6
	var drawn_chest := SkinnedRig.drawn_point(s, sim_chest)
	var k: float = p.grab.body_scale()
	assert_true(drawn_chest.distance_to(sim_chest) > 0.3 * k, "drawn away from the socket (%.2f m)" % drawn_chest.distance_to(sim_chest))
	var opts := CueRouter.following(s.entity, sim_chest, {})
	assert_true(opts.has("follow"), "a held body's sound follows him")
	assert_false(CueRouter.following(p.entity, p.global_position, {}).has("follow"), "a body on its own feet does not")
	# a cry (CueRouter's own voice call): started where he is drawn
	Audio.clear_log()
	Audio.router.call("_voice", s.entity, "hurt", "test.n1_cry")
	await get_tree().process_frame
	await get_tree().process_frame
	var cries := Audio.cue_log().filter(func(e: Dictionary) -> bool: return str(e.get("reason", "")) == "test.n1_cry")
	assert_eq(cries.size(), 1, "the cry plays")
	if cries.size() == 1:
		var at: Vector3 = (cries[0] as Dictionary).pos
		assert_true(at.distance_to(SkinnedRig.drawn_point(s, sim_chest)) < 0.15 * k,
			"from the person as drawn (%.2f m off; the socket %.2f m)" % [at.distance_to(drawn_chest), at.distance_to(sim_chest)])
	# a voice that follows him: walking, the voice goes along with the fist
	var follow: Callable = opts.follow
	var v := Audio.play_request(["sfx.w1.shout." + CueRouter.shout_voice(s.entity)], sim_chest, opts.merged({"reason": "test.n1_follow"}))
	assert_true(v >= 0, "a cry with a long tail plays")
	var node := Audio.pool.voice_node(v) as Node3D
	var moves := Audio.pool.follow_moves
	var start_at := node.global_position if node != null else Vector3.INF
	p.router.set_injected_move(Vector2(0, -0.6))
	await step_ticks(12)
	p.router.set_injected_move(Vector2.ZERO)
	assert_true(Audio.pool.follow_moves > moves, "the pool moved its following voices")
	if node != null and Audio.pool.voice_node(v) == node:
		var now_at: Vector3 = follow.call()
		assert_true(node.global_position.distance_to(now_at) < 0.15 * k and node.global_position.distance_to(start_at) > 0.3,
			"the voice went with him (%.2f m off him, %.2f m moved)" % [node.global_position.distance_to(now_at),
			node.global_position.distance_to(start_at)])
	# the gulp: at the mouth as drawn at the bite
	var mouth := {"at": Vector3.INF}
	var on_posed := func() -> void:
		if p.controller.action != null and p.controller.action.id == NaturalAbilities.EAT_ID \
				and p.controller.phase() == ActionDef.Phase.ACTIVE and rig.modifier().eat_mouth_live:
			mouth.at = MotionSmoothing.drawn_transform(rig.body) * rig.modifier().eat_mouth
	rig.posed.connect(on_posed)
	Audio.clear_log()
	p.router.inject_edge(&"eat")
	await TestWait.until(self, func() -> bool: return not s.entity.is_alive(), 90)
	await step_ticks(3)
	rig.posed.disconnect(on_posed)
	var gulps := Audio.cue_log().filter(func(e: Dictionary) -> bool: return str(e.get("cue", "")) == CueRouter.GULP)
	assert_eq(gulps.size(), 1, "the gulp plays")
	if gulps.size() == 1 and mouth.at != Vector3.INF:
		var at: Vector3 = (gulps[0] as Dictionary).pos
		assert_true(at.distance_to(mouth.at) < 0.1 * k, "from the mouth as drawn (%.2f m off)" % at.distance_to(mouth.at))
	SkinnedRig.reset_for_tests()


## First person: carried, the person stands in the fist in the view's lower off-side corner, clear of its middle.
## The eat in first person: the hand brings the person up to just under the view's centre, facing the camera, and they
## then go down out of the view's bottom edge toward the mouth; never nearer the camera than its near plane allows, and
## the giant's own head and torso are not drawn (the first-person cull mask).
func test_the_eat_in_first_person() -> void:
	SkinnedRig.enable_for_tests()
	var p := await _giant(6)
	var rig := p.rig as SkinnedRig
	p.camera_rig.set_mode(CameraRig.Mode.FIRST_PERSON, false)
	var s := await _soldier_before(p, "test.n1_fp")
	var vis := s.get_node("Visual") as Node3D
	var base_inv := vis.transform.affine_inverse()   # (the held body's own frame from its visual's: +Y its head, -Z its face)
	assert_true(await _pick_up(p) and await _ready_to_act(p), "picked up")
	var cam: Camera3D = p.camera_rig.camera
	# the carry: the person in the fist in the view's lower part, on the off side, clear of its middle (the crosshair)
	await step_ticks(30)
	var carried := vis.global_transform * base_inv
	for pt: Array in [["chest", Vector3(0, 1.1, 0)], ["head", Vector3(0, 1.7, 0)], ["feet", Vector3(0, 0.1, 0)]]:
		var to_c := cam.global_transform.affine_inverse() * (carried * (pt[1] as Vector3))
		var below_c := rad_to_deg(atan2(-to_c.y, -to_c.z))
		var side_c := rad_to_deg(atan2(-to_c.x, -to_c.z))
		assert_true(to_c.z < -cam.near * 20.0 and below_c > 4.0 and below_c < cam.fov * 0.5 + 12.0 and side_c > 4.0,
			"carried in the view's lower off-side corner: the %s %.1f deg below, %.1f left, %.2f m out"
			% [str(pt[0]), below_c, side_c, -to_c.z])
	# and the arm under them out of the first-person shoulder fade (its forearm and hand solid)
	var limbs := rig.model().mesh("Body_Limbs")
	assert_true(rig.fp_carry_arm > 0.99 and is_equal_approx(float(limbs.get_instance_shader_parameter(SkinnedRig.FP_CARRY_ARM_PARAM)),
		rig.fp_carry_arm), "the carrying arm spared the shoulder fade (%.2f)" % rig.fp_carry_arm)
	var shown: Array = []
	var last := {}
	var on_posed := func() -> void:
		var c := p.controller
		if c.action == null or c.action.id != NaturalAbilities.EAT_ID or c.phase() != ActionDef.Phase.WINDUP:
			return
		if not p.grab.is_holding():
			return
		var ct := cam.global_transform
		var fwd := -ct.basis.z.normalized()
		var body_t := vis.global_transform * base_inv
		var at := body_t * Vector3(0, 1.1, 0)   # (the person's chest as drawn)
		var to := at - ct.origin
		var below := rad_to_deg(asin(clampf(-to.normalized().dot(ct.basis.y.normalized()), -1.0, 1.0)))
		var off := rad_to_deg(to.normalized().angle_to(fwd))
		var f := c.phase_fraction()
		if f > PoseBrainModifier.FP_SHOWN_AT and f < SkinnedRig.EAT_TUCK.x:
			shown.append([below, off, (-body_t.basis.z).normalized().dot(-fwd)])
		last.merge({"below": below, "dist": to.length(), "f": f}, true)
	rig.posed.connect(on_posed)
	p.router.inject_edge(&"eat")
	await TestWait.until(self, func() -> bool: return p.grab.eating(), 40)
	await TestWait.until(self, func() -> bool: return not p.grab.eating(), 120)
	rig.posed.disconnect(on_posed)
	assert_false(s.entity.is_alive(), "eaten")
	assert_true(shown.size() >= 3, "the person shown before the tuck (%d frames)" % shown.size())
	for v: Array in shown:
		assert_true(float(v[0]) > 0.0 and float(v[0]) < 15.0 and float(v[1]) < 15.0,
			"just under the view's centre (%.1f deg below, %.1f off)" % [float(v[0]), float(v[1])])
		assert_true(float(v[2]) > 0.7, "facing the camera (%.2f)" % float(v[2]))
	assert_false(last.is_empty(), "the windup drawn")
	if not last.is_empty():
		assert_true(float(last.below) > cam.fov * 0.5, "gone down out of the view by the bite (%.1f deg below)" % float(last.below))
		assert_true(float(last.dist) > cam.near * 10.0, "never at the camera (%.2f m)" % float(last.dist))
	await step_ticks(30)
	assert_eq(rig.fp_carry_arm, 0.0, "the hand empty and down: the fade back as it was")
	var hidden := (1 << (CameraRig.TORSO_LAYER - 1)) | (1 << (CameraRig.HEAD_LAYER - 1))
	assert_eq(cam.cull_mask & hidden, 0, "the giant's torso and head not drawn")
	SkinnedRig.reset_for_tests()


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
	Settings.set_value(NaturalAbilities.EAT_SETTING, false, false)
	await step_ticks(2)
	assert_false(p.grab.eat_available(), "eating off")
	assert_false(InputRouter.eat_claims_input, "the key is free")
	assert_false(PROMPT.prompt_for(p, false).contains("Eat"), "no Eat: %s" % PROMPT.prompt_for(p, false))
	p.router.inject_edge(&"eat")
	await step_ticks(45)
	assert_true(s.entity.is_alive() and p.grab.is_holding(), "the key does nothing")
	Settings.set_value(NaturalAbilities.EAT_SETTING, true, false)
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
	for key: String in [NaturalAbilities.PICKUP_SETTING, NaturalAbilities.EAT_SETTING]:
		assert_true(Settings.values.has(key), "%s is kept in the settings file's values" % key)
		Settings._merge({key: false})
		assert_false(bool(Settings.get_value(key)), "%s: a saved 'off' is read back" % key)
		Settings._merge({key: "no"})
		assert_false(bool(Settings.get_value(key)), "%s: a wrong type is ignored" % key)
		Settings._merge({key: true})
		assert_true(bool(Settings.get_value(key)), "%s: a saved 'on' is read back" % key)
	# the settings page: the two rows just above the crush row (which stays the last)
	var pages := SettingsPages.new()
	var page := pages.build_settings()
	add_child(page)
	var rows := pages.settings_rows()
	var pick := rows[rows.size() - 3][0] as CheckBox
	var eat := rows[rows.size() - 2][0] as CheckBox
	assert_true(pick != null and pick.button_pressed and eat != null and eat.button_pressed, "two check boxes, on")
	eat.button_pressed = false
	assert_false(NaturalAbilities.eat_on(), "the Eat box switches eating off")
	pick.button_pressed = false
	assert_false(NaturalAbilities.pickup_on(), "the Pick up box switches picking up off")
	eat.button_pressed = true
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
	Settings.set_value(NaturalAbilities.EAT_SETTING, false, false)
	var off := NaturalAbilities.unlock_notices(5, 6)
	assert_true(off.size() == 1 and off[0].contains("Settings"), "switched off, it says where to turn it on: %s" % [off])
	# the Character menu's growth track names the stages; the growth's summary lists them
	var track := CharacterScreen.growth_track(p)
	assert_eq(str((track[1] as Dictionary).get("natural", "")), "pick people up", "stage 2 on the track")
	assert_eq(str((track[5] as Dictionary).get("natural", "")), "eat people", "stage 6 on the track")
	assert_eq(str((track[3] as Dictionary).get("natural", "")), "", "nothing at stage 4")
	var s := PlayerGrowth.change_summary(GameData.get_record("growth.05"), GameData.get_record("growth.06"), {}, {}, [], {})
	assert_true("\n".join(s.lines).contains("New: you can eat people"), "the Grow tab's summary says so")
