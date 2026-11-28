class_name CaptureF1
extends CaptureKeep
## F1: the Worldbreaker's capture tour - --scenario=capture_f1 in the real world films the finale at the foot of the
## Sundered Horns and saves a still at each moment the beats name (f1_NN_<moment>.png under user://captures or
## --capture-dir=): the place (the Hornstone, the cleft, him crouched at the cliff's foot like an outcrop of it), him
## beside a stage-10 giant and seen from behind the giant's shoulder (the giant looks up at him), his wake, each blow with
## its warning and its strike (Hammerfall's line, the Backhand's cone, the Stamp's ring, the Heave's circle and its
## boulder lying, the boulder hurled back, the Last Chain's line, the chain round the giant's legs and the haul, the
## heave that pulls him down onto his knee, the Grasp's circle, his wrath and Rupture's bursts, a fetter broken), the
## Sundering (his heart bare) and the Horns' fall, his fall, the finale's end screen and the world after it.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 --fixed-fps 30 \
##     [--write-movie <out>/f1_fight.avi] -- --no-user-settings --mode=world --start=world.cp.breach_top \
##     --scenario=capture_f1 --skin --capture-dir=<out> [--f1-beats=a,b,...] [--f1-film]
##
## --f1-film plays the fight as one film (about 80 s: the wake, the blows, the chain and the heave, the Sundering, his
## fall and the end screen) with the same moments. As CaptureKeep's tour: his AI is off, each beat forces his move, the
## giant is healed every tick.

const SHOT_PREFIX_F1 := "f1"
const WB_ID := "world.horns.worldbreaker"
const WB_HOME := Vector3(-292, 176.1, -1622)
const HORNSTONE := Vector3(-376, 174.0, -1634)
const WB_WAIT := Vector3(-250, 182.0, -1520)

var _flags_set := false
var film := false
var _front := Vector3(0, 0, 1)


func _init(autopilot: Node) -> void:
	film = OS.get_cmdline_user_args().has("--f1-film")
	super(autopilot)


func _titan_id() -> String:
	return WB_ID


func _wait_at() -> Vector3:
	return WB_WAIT


func _shot_name(n: int, moment: String) -> String:
	return "%s_%02d_%s.png" % [SHOT_PREFIX_F1, n, moment]


func step(player: GiantPlayer, dt: float) -> bool:
	if not _flags_set:
		_flags_set = true
		for f: String in ["act.two.begun", "boss.frostbound.defeated", "boss.stormcaller.defeated", "boss.orrik.defeated",
				"world.moot.settled", "boss.cinder.defeated", "world.ashfell.cooled", "lead.hollow.heard",
				"boss.hollow.defeated", "world.kingsward.at_rest", "lead.worldbreaker.heard", "world.horns.last_chain_broken",
				"lead.worldbreaker.awake"]:
			WorldState.set_flag(f, true)
		WorldState.flags["campaign.completed"] = true
		WorldState.set_flag("boss.hollow.outcome", "slain")
		GameSession.expansion["act"] = 2
	return super(player, dt)


func _setup() -> void:
	super()
	TitanDuel.prepare(_p, CaptureKeep.capture_stage(10))
	_t.ai_enabled = false
	Settings.set_value("damage_numbers", false, false)
	var f := -_t.global_transform.basis.z
	f.y = 0.0
	_front = f.normalized() if f.length() > 0.1 else Vector3(0, 0, 1)
	_tear_the_chain()


func _wb() -> WorldbreakerEnemy:
	return _t as WorldbreakerEnemy


## His place at the cliff's foot, the giant `d` m before him, `az` round him (+: his right).
func _face_off(d: float, az := 0.0) -> void:
	var home := _floor(WB_HOME.x, WB_HOME.z)
	var turned := _front.rotated(Vector3.UP, deg_to_rad(-az))
	var at := _floor(home.x + turned.x * d, home.z + turned.z * d)
	_stage(home, home + _front * 10.0, at)


func _ui_on(on: bool) -> void:
	if _ui_layer != null:
		_ui_layer.visible = on


func _make_beats() -> Array:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--f1-beats="):
			only = arg.substr(11)
	var all := _tour_beats()
	if film:
		var keep := ["wake", "hammer", "backhand", "heave", "hurl", "cast", "grasp", "wrath", "fetter", "sunder", "death",
			"finale", "after"]
		return all.filter(func(b: Array) -> bool: return str(b[0]) in keep or str(b[0]) == "end")
	if only == "":
		return all
	return all.filter(func(b: Array) -> bool: return str(b[0]) in only.split(",", false))


## The last chain as the giant left it at the Hornstone: torn out (its prop destroyed, as a save keeps it).
func _tear_the_chain() -> void:
	for n in _p.get_tree().get_nodes_in_group("breakables"):
		var b := n as BreakableProp
		if b != null and b.world_id == "world.horns.last_chain" and not b.destroyed:
			b.on_entity_died(_p.entity.entity_id)


## The giant beside his lying boulder, facing him.
func _to_boulder() -> String:
	var w := _wb()
	var ids := w.boulder_ids()
	if ids.is_empty():
		notes.append("no boulder lying")
		return ""
	var at: Vector3 = w.boulders[ids[0]].p
	var away := (at - w.global_position) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else _front
	_p.global_position = _floor(at.x + away.x * 8.0, at.z + away.z * 8.0) + Vector3.UP * 0.3
	_face(_p, w.global_position)
	return ids[0]


func _tour_beats() -> Array:
	var wide := {"az": 35.0, "dist": 150.0, "h": 40.0, "look": 30.0, "on": "mid"}
	var side := {"az": 80.0, "dist": 140.0, "h": 34.0, "look": 28.0, "on": "mid"}
	var high := {"az": 25.0, "dist": 170.0, "h": 110.0, "look": 10.0, "on": "mid"}
	var close := {"az": 60.0, "dist": 95.0, "h": 40.0, "look": 40.0, "on": "titan"}
	var behind := {"az": 180.0, "dist": 34.0, "h": 40.0, "look": 44.0, "on": "player"}
	return [
		["place", 5.0, func() -> void:
			_ui_on(false)
			_go(WB_WAIT + Vector3(120, 0, 60))
			_tear_the_chain()
			_t.dormant = true,
			{"at": Vector3(-200, 236, -1470), "look": Vector3(-330, 196, -1630), "fov": 52.0},
			[[4.2, "the_foot_of_the_sundered_horns_he_crouches_at_the_cliff_like_an_outcrop"]]],
		["crouched", 3.0, func() -> void: _go(WB_HOME + _front * 120.0),
			{"at": WB_HOME + _front * 70.0 + Vector3(40, 30, 0), "look": WB_HOME + Vector3(0, 18, 0), "fov": 48.0},
			[[2.5, "the_first_titan_crouched_where_he_came_up_out_of_the_cleft"]]],
		["beside10", 3.5, func() -> void:
			_t.dormant = false
			_face_off(40.0, 90.0),
			{}, [[3.0, "the_worldbreaker_beside_a_stage_10_giant_heights_true"]],
			func(_t2: float) -> void:
				# orthographic, square to the line between them: the heights true
				var mid := (_t.global_position + _p.global_position) * 0.5
				var across := (_p.global_position - _t.global_position) * Vector3(1, 0, 1)
				var perp := across.normalized().cross(Vector3.UP)
				if perp.dot(_front) < 0.0:
					perp = -perp
				_view = {"at": mid + perp * 300.0 + Vector3.UP * 34.0, "look": mid + Vector3.UP * 34.0, "ortho": 100.0}],
		["look_up", 3.0, func() -> void: _face_off(34.0),
			behind, [[2.5, "a_140_ft_giant_looks_up_again"]],
			func(_t2: float) -> void:
				var aside := _front.cross(Vector3.UP).normalized()
				_view = {"at": _p.global_position + _front * 22.0 + aside * 10.0 + Vector3.UP * 36.0,
					"look": _t.global_position + Vector3.UP * 50.0, "fov": 62.0}],
		["wake", 6.0, func() -> void:
			_face_off(80.0)
			_t.dormant = true
			_t.dormant = false
			_attack("ability.worldbreaker_wake"),
			close, [[0.4, "he_stirs"], [1.6, "he_lifts_his_head"], [3.0, "he_rises"], [4.2, "he_roars"]]],
		["hammer", 4.6, func() -> void:
			_halt()
			_hale()
			_face_off(42.0)
			_attack("ability.worldbreaker_hammer"),
			side, [[_running("ability.worldbreaker_hammer", ActionDef.Phase.WINDUP, 0.6), "hammerfall_both_hands_raised_the_line_warning"],
				[_running("ability.worldbreaker_hammer", ActionDef.Phase.ACTIVE, 0.4), "hammerfall_strikes_along_the_line"]],
			func(t: float) -> void:
				if t > 1.4 and t < 1.44:
					_dodge(Vector2(1, 0))],
		["backhand", 4.0, func() -> void:
			_halt()
			_face_off(30.0, 40.0)
			_attack("ability.worldbreaker_backhand"),
			wide, [[_running("ability.worldbreaker_backhand", ActionDef.Phase.WINDUP, 0.6), "backhand_wound_across_his_body_the_cone_warning"],
				[_running("ability.worldbreaker_backhand", ActionDef.Phase.ACTIVE, 0.6), "the_backhand_sweeps_round"]]],
		["stomp", 3.6, func() -> void:
			_halt()
			_face_off(16.0, 20.0)
			_attack("ability.worldbreaker_stomp"),
			wide, [[_running("ability.worldbreaker_stomp", ActionDef.Phase.WINDUP, 0.7), "the_stamp_his_knee_lifted_the_ring_warning"],
				[_running("ability.worldbreaker_stomp", ActionDef.Phase.ACTIVE, 0.5), "the_stamp"]]],
		["heave", 6.5, func() -> void:
			_halt()
			_face_off(75.0, -10.0)
			_attack("ability.worldbreaker_heave"),
			{"az": -60.0, "dist": 170.0, "h": 50.0, "look": 24.0, "on": "mid"},
			[[_running("ability.worldbreaker_heave", ActionDef.Phase.WINDUP, 0.45), "the_heave_he_tears_a_boulder_out_of_the_ground"],
				[_running("ability.worldbreaker_heave", ActionDef.Phase.WINDUP, 0.92), "over_his_shoulder_the_circle_where_it_will_fall"],
				[func() -> bool: return not _wb().boulders.is_empty(), "the_boulder_lands_and_lies"]],
			func(t: float) -> void:
				if t > 1.9 and t < 1.94:
					_dodge(Vector2(1, 0))],
		["hurl", 4.0, func() -> void:
			_halt()
			_to_boulder(),
			{"az": -50.0, "dist": 130.0, "h": 34.0, "look": 30.0, "on": "mid"},
			[[0.9, "the_giant_heaves_his_boulder_up"], [1.5, "and_hurls_it_back_into_his_breast"]],
			func(t: float) -> void:
				if t > 0.6 and t < 0.63:
					var ids := _wb().boulder_ids()
					if not ids.is_empty() and not _wb().hurl_boulder(ids[0], _p):
						notes.append("the boulder was not hurled")],
		["cast", 8.0, func() -> void:
			_halt()
			_hale()
			_face_off(70.0)
			_attack("ability.worldbreaker_cast"),
			{"az": 55.0, "dist": 150.0, "h": 40.0, "look": 26.0, "on": "mid"},
			[[_running("ability.worldbreaker_cast", ActionDef.Phase.WINDUP, 0.7), "the_last_chain_swung_over_his_head_the_aim_line"],
				[func() -> bool: return _p.fetter != null and _p.fetter.holds(WB_ID), "the_chain_wraps_the_giants_legs"],
				[_running("ability.worldbreaker_haul", ActionDef.Phase.ACTIVE, 0.4), "he_hauls_the_giant_in_hand_over_hand"],
				[func() -> bool: return _t.is_down(), "the_giant_heaves_and_pulls_the_first_titan_off_his_feet"],
				[func() -> bool: return _t.is_down() and _t.down_elapsed_s() > 1.4, "down_on_his_knee_his_breast_within_reach", close]],
			func(t: float) -> void:
				if _t.controller.action_id() == "ability.worldbreaker_haul" and _t.controller.phase() == ActionDef.Phase.ACTIVE \
						and _t.controller.phase_fraction() > 0.5 and _p.fetter.holds(WB_ID):
					_swing()],
		["grasp", 6.0, func() -> void:
			_halt()
			_hale()
			_face_off(26.0, 10.0)
			if _p.fetter != null and not _p.fetter.holds(WB_ID):
				_p.fetter.bind(WB_ID, "hook")
			_wb()._haul_due = false
			_attack("ability.worldbreaker_grasp"),
			wide, [[_running("ability.worldbreaker_grasp", ActionDef.Phase.WINDUP, 0.5), "the_grasp_he_reaches_for_the_chained_giant_the_circle"],
				[_running("ability.worldbreaker_grasp", ActionDef.Phase.ACTIVE, 0.5), "the_grasp_closes_and_slams_down"]]],
		["wrath", 5.0, func() -> void:
			_halt()
			if _p.fetter != null:
				_p.fetter.release_all("death")
			_face_off(60.0)
			_t.brain.update_boss_phase(0.55, Sim.tick)
			_t.ai_enabled = false
			_attack("ability.worldbreaker_wrath"),
			close, [[1.5, "his_wrath_the_cold_light_rises_in_his_seams"]]],
		["rupture", 5.0, func() -> void:
			_halt()
			_face_off(70.0, 10.0)
			_attack("ability.worldbreaker_rupture"),
			high, [[_running("ability.worldbreaker_rupture", ActionDef.Phase.WINDUP, 0.7), "rupture_his_fist_raised"],
				[_running("ability.worldbreaker_rupture", ActionDef.Phase.RECOVERY, 0.3), "the_ground_splits_toward_the_giant_circles_warning"],
				[3.6, "the_bursts_of_rock"]]],
		["fetter", 5.0, func() -> void:
			_halt()
			_hale()
			_face_off(28.0, 25.0),
			close, [[0.8, "a_fetter_and_its_stone_cracking"], [2.6, "broken_he_goes_down_on_his_knee", close]],
			func(t: float) -> void:
				if t > 0.2 and t < 0.23:
					_t.entity.plates.health["shackle_l"] = float(_t.entity.plates.plate("shackle_l").health) * 0.25
				if t > 1.2 and t < 1.23:
					_t.break_plate("shackle_l")],
		["sunder", 7.0, func() -> void:
			_halt()
			_hale()
			_face_off(60.0)
			_t.brain.update_boss_phase(0.25, Sim.tick)
			_t.ai_enabled = true
			_attack("ability.worldbreaker_sunder"),
			close, [[1.2, "the_sundering_his_hands_in_the_rock_on_his_breast"], [2.2, "the_breaststone_torn_off_his_heart_bare"],
				[5.5, "the_horns_shake_stones_down", high]],
			func(t: float) -> void:
				if t > 6.6:
					_t.ai_enabled = false],
		["death", 7.5, func() -> void:
			_halt()
			_t.ai_enabled = false
			_face_off(60.0)
			_t.entity.combatant.pools.health = 60.0,
			{"az": 65.0, "dist": 150.0, "h": 40.0, "look": 22.0, "on": "titan"},
			[[1.4, "his_heart_struck_his_knees_go"], [3.6, "down_onto_his_hands"], [6.8, "still_as_the_stone_he_came_out_of"]],
			func(t: float) -> void:
				if t > 0.3 and t < 0.33 and _t.entity.is_alive():
					_blow("heart", 9000.0)],
		["finale", 4.0, func() -> void: _ui_on(true),
			{"az": 65.0, "dist": 150.0, "h": 40.0, "look": 22.0, "on": "titan"},
			[[func() -> bool: return GameSession.finale_requested and _end_screen() != null, "the_finale_the_worldbreaker"]]],
		["after", 5.0, func() -> void:
			var s := _end_screen()
			if s != null:
				s.press_continue()
			_ui_on(false)
			_go(WB_HOME + _front * 90.0 + Vector3(30, 0, 0))
			_face(_p, WB_HOME),
			{"at": WB_HOME + _front * 150.0 + Vector3(70, 40, 0), "look": WB_HOME + Vector3(0, 10, 0), "fov": 50.0},
			[[4.5, "the_world_after_him_free_to_roam"]]],
		["end", 1.0, func() -> void: pass, {}, [], func(_t2: float) -> void: pass],
	]


func _end_screen() -> EndScreen:
	if _p == null or not is_instance_valid(_p):
		return null
	for n in _p.get_tree().root.find_children("*", "EndScreen", true, false):
		return n as EndScreen
	var stack := _p.get_tree().get_first_node_in_group(ScreenStack.GROUP)
	if stack != null:
		for n in stack.find_children("*", "", true, false):
			if n is EndScreen:
				return n as EndScreen
	return null
