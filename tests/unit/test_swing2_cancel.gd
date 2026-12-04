extends TestSuite
## Swing 2: the player's swings - lights as quick as they were, heavies wound up deeper, and every swing's tail cut short
## from its cancel point (an action's `cancel_point`: the share of its recovery after which the next light, heavy, a dodge
## or a block may take over; CombatController). The cancel never reaches back into the windup or the blow itself, the
## 0.25 s attack buffer fires on the cancel point's tick, the costs are paid, and no enemy's attack has one.

const V := CombatController.Verdict
const S := CombatController.State

## The lights' windup and active ticks before Swing 2 (unchanged by it).
const LIGHT_TICKS := {"ability.axe_great_light_1": [14, 9], "ability.axe_great_light_2": [14, 9],
	"ability.axe_great_light_3": [15, 12], "ability.axe_light_1": [14, 9], "ability.axe_light_2": [14, 9],
	"ability.axe_light_3": [14, 9], "ability.club_great_light_1": [12, 9], "ability.club_great_light_2": [12, 9],
	"ability.club_great_light_3": [15, 12], "ability.fists_light_1": [10, 7], "ability.fists_light_2": [10, 8],
	"ability.fists_light_3": [15, 6], "ability.hammer_great_light_1": [17, 9], "ability.hammer_great_light_2": [17, 9],
	"ability.hammer_light_1": [17, 9], "ability.hammer_light_2": [17, 9], "ability.light_1": [12, 9],
	"ability.light_2": [12, 9], "ability.light_3": [12, 9], "ability.low_stamp": [15, 6], "ability.pine_light_1": [21, 15],
	"ability.pine_light_2": [21, 15], "ability.sword_great_light_1": [10, 7], "ability.sword_great_light_2": [10, 7],
	"ability.sword_great_light_3": [12, 10], "ability.sword_light_1": [10, 7], "ability.sword_light_2": [10, 7],
	"ability.sword_light_3": [10, 7], "ability.tree_light_1": [21, 15], "ability.tree_light_2": [21, 15]}
## The heavies' windup ticks before Swing 2.
const HEAVY_WINDUP_BEFORE := {"ability.axe_great_heavy": 33, "ability.axe_heavy": 33, "ability.club_great_heavy": 30,
	"ability.fists_heavy": 27, "ability.hammer_great_heavy": 39, "ability.hammer_heavy": 39, "ability.heavy_1": 30,
	"ability.low_stomp": 30, "ability.pine_heavy": 42, "ability.quarry_great_smash": 48, "ability.quarry_smash": 45,
	"ability.sword_great_heavy": 24, "ability.sword_heavy": 24, "ability.tree_heavy": 42}

var c: CombatController
var t := 0
var started: Array = []


func before_each() -> void:
	var player := Combatant.from_record("player", GameData.get_record("player.giant"), 3.6576)
	c = CombatController.new("player", player)
	for id: String in GameData.ids_of_type("action"):
		c.add_action(GameData.get_action(id))
	c.loadout = {"light": "ability.light_1", "heavy": "ability.heavy_1", "dodge": "action.dodge",
		"block": "action.block", "jump": "action.jump", "slot_1": "", "ultimate": ""}
	started = []
	c.action_started.connect(func(a: ActionDef, _i: int) -> void: started.append([a.id, t]))
	t = 100
	c.begin_tick(t)


func _advance(n: int) -> void:
	for i in n:
		t += 1
		c.begin_tick(t)


func _players_swings() -> Array:
	var out: Array = []
	for id: String in GameData.ids_of_type("action"):
		var a := GameData.get_action(id)
		if a.kind in ["light", "heavy"]:
			out.append(a)
	return out


func test_light_timing_is_unchanged() -> void:
	var n := 0
	for a: ActionDef in _players_swings():
		if a.kind != "light":
			continue
		n += 1
		assert_true(LIGHT_TICKS.has(a.id), "%s: a light known before Swing 2" % a.id)
		assert_eq([a.windup_ticks, a.active_ticks], LIGHT_TICKS.get(a.id, []), "%s: its windup and active ticks" % a.id)
	assert_eq(n, LIGHT_TICKS.size(), "every light")


func test_heavy_windups_are_a_little_longer() -> void:
	var n := 0
	for a: ActionDef in _players_swings():
		if a.kind != "heavy":
			continue
		n += 1
		var d := a.windup_ticks - int(HEAVY_WINDUP_BEFORE.get(a.id, 9999))
		assert_true(d >= 4 and d <= 8, "%s: windup +%d ticks (+%.3f s; 0.06-0.14 s)" % [a.id, d, d / 60.0])
	assert_eq(n, HEAVY_WINDUP_BEFORE.size(), "every heavy")
	var club := GameData.get_action("ability.heavy_1").windup_ticks - 30
	assert_true(GameData.get_action("ability.sword_heavy").windup_ticks - 24 <= club
		and club <= GameData.get_action("ability.tree_heavy").windup_ticks - 42, "a lighter family adds less, a tree more")


func test_every_swing_has_a_cancel_point_in_its_recovery() -> void:
	for a: ActionDef in _players_swings():
		if a.hit_shape == "grab":
			assert_true(a.cancel_point < 0.0, "%s: a grab has none (its hold takes over)" % a.id)
			continue
		var share := 0.5 if a.kind == "light" else 0.55
		assert_near(a.cancel_point, share, 1e-9, "%s: the tail's last %d %% cut short" % [a.id, roundi(100 * (1.0 - share))])
		assert_eq(a.cancel_point_ticks(a.recovery_ticks), ceili(share * a.recovery_ticks - 1e-9), "%s: in whole ticks" % a.id)


## Before the cancel point (the windup, the blow, the first of the recovery) a light waits; from it, it starts.
func test_a_heavy_is_cancelled_only_from_its_cancel_point() -> void:
	var h := GameData.get_action("ability.heavy_1")
	assert_eq(c.request(&"heavy"), V.ACCEPT, "the heavy starts")
	var cp := h.windup_ticks + h.active_ticks + h.cancel_point_ticks(h.recovery_ticks)
	for i in cp - 1:
		_advance(1)
		assert_eq(c.preview_reason(&"light"), "busy", "tick %d (%s): a light waits" % [i + 1, ActionDef.PHASE_NAMES[c.phase()]])
		assert_eq(c.preview_reason(&"heavy"), "busy", "tick %d: so does a heavy" % (i + 1))
		if c.phase() != ActionDef.Phase.RECOVERY:
			assert_eq(c.preview_reason(&"dodge"), "busy", "tick %d: and a dodge in the windup and the blow" % (i + 1))
	_advance(1)
	assert_eq(c.phase(), ActionDef.Phase.RECOVERY, "the cancel point is in the recovery")
	for kind: StringName in [&"light", &"dodge", &"block"]:
		assert_eq(c.preview_reason(kind), "", "%s at the cancel point (tick %d)" % [kind, cp])
	assert_eq(c.preview_reason(&"heavy"), "busy", "a heavy does not cut a heavy's tail: it waits the recovery out")
	assert_eq(c.preview_reason(&"jump"), "busy", "a jump is not a cancel")
	var stamina := c.combatant.pools.stamina
	assert_eq(c.request(&"light"), V.ACCEPT, "the light cuts the tail")
	assert_eq(c.action_id(), "ability.light_1", "and begins its own windup")
	assert_near(c.combatant.pools.stamina, stamina - 8.0, 1e-6, "paying its stamina")


## Every light and heavy: no cancel into an attack before the active window has ended.
func test_no_swing_cancels_into_an_attack_before_its_blow_has_ended() -> void:
	for a: ActionDef in _players_swings():
		for tick in a.windup_ticks + a.active_ticks:
			var ph := ActionDef.Phase.WINDUP if tick < a.windup_ticks else ActionDef.Phase.ACTIVE
			var in_phase := tick if ph == ActionDef.Phase.WINDUP else tick - a.windup_ticks
			for into: String in ["light", "heavy", "block"]:
				assert_false(a.allows_cancel(into, ph, in_phase, a.recovery_ticks),
					"%s: no %s at tick %d (%s)" % [a.id, into, tick, ActionDef.PHASE_NAMES[ph]])


func test_a_buffered_press_fires_on_the_cancel_point() -> void:
	var h := GameData.get_action("ability.heavy_1")
	c.request(&"heavy")
	var cp := h.windup_ticks + h.active_ticks + h.cancel_point_ticks(h.recovery_ticks)
	_advance(cp - 10)
	assert_eq(c.request(&"light"), V.RETRY, "pressed 10 ticks before the cancel point: buffered")
	_advance(9)
	assert_eq(c.action_id(), "ability.heavy_1", "the heavy's tail runs on to the cancel point")
	_advance(1)
	assert_eq(c.action_id(), "ability.light_1", "the light starts on the cancel point's tick")
	assert_eq(started.back(), ["ability.light_1", 100 + cp], "at tick %d of the heavy" % cp)
	# the chain's last light: its tail is cut by the next light (a new chain) from its cancel point
	before_each()
	c.request(&"light")
	var l1 := GameData.get_action("ability.light_1")
	_advance(l1.windup_ticks + l1.active_ticks)
	assert_eq(c.request(&"light"), V.ACCEPT, "light 2 from light 1's recovery (as before)")
	var l2 := GameData.get_action("ability.light_2")
	_advance(l2.windup_ticks + l2.active_ticks)
	assert_eq(c.request(&"light"), V.ACCEPT, "light 3 from light 2's recovery (as before)")
	var l3 := GameData.get_action("ability.light_3")
	_advance(l3.windup_ticks + l3.active_ticks)
	assert_eq(c.request(&"light"), V.RETRY, "light 3 ends the chain: its recovery's start waits")
	_advance(l3.cancel_point_ticks(l3.recovery_ticks) - 1)
	assert_eq(c.action_id(), "ability.light_3", "one tick before its cancel point")
	_advance(1)
	assert_eq(c.action_id(), "ability.light_1", "the next chain from the cancel point (%d of its %d recovery ticks)"
		% [l3.cancel_point_ticks(l3.recovery_ticks), l3.recovery_ticks])


func test_a_dodge_or_a_block_cuts_a_heavys_tail() -> void:
	var h := GameData.get_action("ability.heavy_1")
	c.request(&"heavy")
	_advance(h.windup_ticks + h.active_ticks + h.cancel_point_ticks(h.recovery_ticks))
	var stamina := c.combatant.pools.stamina
	assert_eq(c.request(&"dodge"), V.ACCEPT, "a dodge from the cancel point")
	assert_eq(c.state, S.DODGING, "dodging")
	assert_near(c.combatant.pools.stamina, stamina - 18.0, 1e-6, "paying the dodge's stamina")
	before_each()
	c.request(&"heavy")
	_advance(h.windup_ticks + h.active_ticks + 1)
	assert_eq(c.preview_reason(&"block"), "busy", "no block at the recovery's start")
	_advance(h.cancel_point_ticks(h.recovery_ticks) - 1)
	assert_eq(c.request(&"block"), V.ACCEPT, "a block from the cancel point")
	assert_eq(c.state, S.BLOCKING, "blocking")


func test_dexterity_moves_the_cancel_point_with_the_recovery() -> void:
	c.recovery_scale = 0.85
	var h := GameData.get_action("ability.heavy_1")
	c.request(&"heavy")
	var rec := roundi(h.recovery_ticks * 0.85)
	var cp := h.windup_ticks + h.active_ticks + h.cancel_point_ticks(rec)
	_advance(cp - 1)
	assert_eq(c.preview_reason(&"light"), "busy", "one tick before the shortened recovery's cancel point")
	_advance(1)
	assert_eq(c.preview_reason(&"light"), "", "at it")


func test_enemies_have_no_cancel_point() -> void:
	for id: String in GameData.ids_of_type("action"):
		var a := GameData.get_action(id)
		if not (a.kind in ["light", "heavy"]):
			assert_true(a.cancel_point < 0.0, "%s (%s): no cancel point" % [id, a.kind])
	# an enemy's attack given one by hand is not cut short by it
	var d := (GameData.get_record("ability.light_1") as Dictionary).duplicate(true)
	d["id"] = "ability.test_enemy_swing"
	d["kind"] = "enemy_attack"
	d["cancels"] = []
	d["cancel_point"] = 0.1
	var e := ActionDef.from_dict(d)
	assert_false(e.allows_cancel("light", ActionDef.Phase.RECOVERY, e.recovery_ticks - 1, e.recovery_ticks),
		"an enemy_attack ignores a cancel point")
	var out := DataValidator.validate_record(d, "test.json")
	assert_true(str(out.get("errors", [])).contains("cancel_point"), "and the schema refuses it: %s" % str(out.get("errors", [])))
