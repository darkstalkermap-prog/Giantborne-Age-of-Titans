class_name BotCombat
extends RefCounted
## The Valley bot's fighting (plan §5.1, decision 30): picking a target, closing in, attacking with
## the light chain, heavies, grabs and throws, the abilities by rule, and defending according to
## the skill profile. Everything goes through the giant's input router (edges, holds and the stick)
## and its camera, exactly as a player's input would, never by editing combat state. One instance
## per level (ValleyBot makes it); what must outlive a reload is in RunMetrics.
##
## Skill profiles:
##   novice (balance targets) - perceives only telegraph_started aimed at the giant and the windup
##     start (ability_started) of enemies on screen within NOVICE_SCREEN_M; reacts NOVICE_LATENCY
##     ticks (250 ms) later, timing its answer from what it saw (the telegraph fills over the
##     windup), never from controller phases. A blockable blow: a timed parry attempt half the time
##     (with timing noise, so some become plain blocks or come late), otherwise a late block or
##     nothing. An unblockable or dashing blow (and arrows and bolts): a dodge 70 % of the time, a
##     tenth of those the wrong way. Abilities are decided at most once a second.
##   expert (the skill ceiling) - reads the controller phase and ticks-to-active of every enemy
##     attacking it: parries EXPERT_PARRY_LEAD ticks before a blockable blow lands, always dodges
##     dashes, charges, slams and shots, decides abilities every 6 ticks.
## Random choices use the bot's RNG (Sim.rng_for("bot"), seeded by --bot-seed).

const NOVICE := "novice"
const EXPERT := "expert"
const NOVICE_LATENCY_TICKS := 15
const NOVICE_SCREEN_M := 8.0
const NOVICE_PARRY_P := 0.5
const NOVICE_LATE_BLOCK_P := 0.5
const NOVICE_DODGE_P := 0.7
const NOVICE_WRONG_WAY_P := 0.1
const NOVICE_TIMING_NOISE_TICKS := 9
const NOVICE_ABILITY_EVERY_TICKS := 60
const EXPERT_ABILITY_EVERY_TICKS := 6
const EXPERT_PARRY_LEAD_MIN := 6
const EXPERT_PARRY_LEAD_MAX := 10
const PARRY_LEAD_TICKS := 6
const DODGE_LEAD_TICKS := 10
const BLOCK_HOLD_TICKS := 16
const EXPERT_WATCH_M := 12.0
## P17b: a heavy commits the giant until 0.25 s into its recovery (its dodge cancel), about 57 ticks;
## no heavy starts when a planned dodge against a blow from within HEAVY_COMMIT_RANGE_M (a slam, a
## combo, a charge, a lunge) falls inside that: the dodge would come too late. A shot from farther
## off does not hold the heavy back (the heavy lands, the arrow is taken): with every planned dodge
## counted, archers and mages kept the bot from breaking a guard for whole fights.
const HEAVY_COMMIT_TICKS := 60
const HEAVY_COMMIT_RANGE_M := 10.0
## P39 (plan M6-M9 §3.23; the toll fort's expert runs): from stage 4 the expert answers only the blows that
## can land on it, and an arrow holds no blow off. P17a's rule - every blow aimed at it within
## EXPERT_WATCH_M, every shot at any range, no attack while an answer is due within 20 ticks - was set for
## the Valley's handfuls of enemies; before the toll fort's pikes with archers on its tower an answer was
## always due, and the expert swung 68 and 56 lights in runs where the novice swung 213-253 (and died there
## 6 and 5 times where the novice did not). Now: a blow whose attacker stands farther from the giant's capsule
## than the blow reaches (its telegraph, line, radius or AI range, plus EXPERT_REACH_SLACK_M) is not answered;
## and a light shot (an arrow: a projectile under EXPERT_LIGHT_SHOT_POWER and no spell) holds no blow off and
## is dodged only when no blow of the giant's own is under way as it arrives (a mage's slowing bolt, a ballista
## bolt, a catapult stone, a boulder or a thrown whelp are answered as before - iteration 1 took every
## projectile under 30 for a light shot, and the peaceful experts, slowed by the Raiders' Hollow's mage while
## they struck, died there). Iterations 1-2 also ended any hold after one second (the giant then struck
## through the answer due): the three peaceful experts died six times each at the Raiders' Hollow in both,
## caught mid-blow by the raiders' soldiers, ogre and archers, so iteration 3 dropped that rule. The Valley
## (stages 1-3) keeps P17a's rules, so its matrix stays comparable.
const EXPERT_REACH_SLACK_M := 1.5
const EXPERT_LIGHT_SHOT_POWER := 20.0
## P39 (plan M6-M9 §6.4: every slotted ability used at least once a run, none over 40 % of the ability
## damage): from stage 4 a slotted ability the rules below have not used for ROTATION_IDLE_TICKS is used on
## the fight's target whenever nothing refuses it (its range, its grab, its cost), the longest unused
## first - as a player works through a hotbar. Of the first world matrix's 18 runs, 14 never used Boulder
## Hurl when it was ready, 12 Sweeping Blow, 8 Crag Hurl and 7 Titan Stomp, and one run's Titan Stomp took
## 65 % of its ability damage: the rules below want a locked archer beyond 10 m for the hurls and use Heavy
## Footfall's slot before Sweeping Blow's. The two area blows now take turns (the one used longer ago
## first). Only the heal keeps its own rule alone (iteration 2: Stone Skin and Titan Surge take their turns
## too - their own rules want a boss or three enemies, so iteration 1's runs never used them in 5 of 18). The
## rotation acts in the world at any stage (iteration 2: the world's opening at stage 3 slotted Boulder Hurl
## and never used it) and from stage 4 anywhere; the Valley keeps P17a's rules.
const ROTATION_IDLE_TICKS := 1200
## M9 gate: the hit shapes of the area blows the rotation uses only at a foe within reach.
const AREA_SHAPES := ["cylinder_pulse", "sector_pulse", "line_pulse"]
## Hostile, aware enemies this far (by stage) pull the bot into a fight.
const ENGAGE_RADIUS_M := [16.0, 22.0, 28.0]
## P38 (plan M6-M9 §6.1): from stage 4 the engage radius follows the profile - ENGAGE_REACH_MULT x its
## melee reach, never under stage 3's (the Valley's stages 1-3 keep the table above, so its runs are
## unchanged).
const ENGAGE_REACH_MULT := 2.5
## A target this much higher than the giant's feet is out of melee reach (an archer on a wall).
const ELEVATED_M := 2.5
## P38: the elevation share of the giant's height from stage 4 (elevated_m).
const ELEVATED_HEIGHT_SHARE := 0.45
## Targets narrower than this get the reach band (BotCombat.reach_band); larger ones the reach.
const SMALL_TARGET_RADIUS_M := 0.8
## Where the bot stands against a man-sized target: the plan's "approach to 0.8 x reach" (§5.1) from
## the giant's centre plus half the target's radius, kept inside the light's band (P17b: 3.0 / 4.0 /
## 5.4 m by stage against a soldier; P17a stood 0.45 into the band, about 2.9 m at stage 2 when the
## fixed tilt stopped the band at 4 m; 0.8 into the aimed band put it on the brace counter's 4.2 m).
const STANDOFF_REACH := 0.8
const BOSS_ID := "valley.arena.ogre_king"
const RUNIC_BOLT := "ability.runic_bolt"
const BOULDER_HURL := "ability.boulder_hurl"
const MEND := "ability.ancestral_mend"
const STONE_SKIN := "ability.stone_skin"
const FOOTFALL := "ability.heavy_footfall"
const SWEEP := "ability.sweeping_blow"
const ROAR := "ability.thunder_roar"
const GRIP := "ability.crushing_grip"
const SURGE := "ability.titan_surge"

var bot = null                  ## ValleyBot (movement helpers, rng, metrics)
var player: GiantPlayer
var skill := NOVICE
var rng: RandomNumberGenerator
var target: EnemyActor = null
var boss_engaged := false

var _reactions: Array = []      ## {"at", "kind": block|dodge, "dir": Vector3, "actor", "why"}
var _seen: Dictionary = {}      ## actor id -> instance/tick already reacted to
var _block_until := -1
var _dodge_hold_until := -1
var _dodge_dir := Vector3.ZERO
var _next_ability_tick := 0
var _stone_skin_done := false
var _lock_wait_until := -1
var _hold_started := -1
var _last_light_tick := -100
var _connected := false
var _ability_log: Array = []
var _bands: Dictionary = {}     ## reach_band cache
var _last_used: Dictionary = {} ## P39: slot key -> the tick its ability was last used (the rotation)
var _reserve_tick := -1         ## M9 gate: reserve_needed's tick and answer (asked for every slot)
var _reserve_cached := true


func setup(p_bot: Variant, p_player: GiantPlayer, p_skill: String, p_rng: RandomNumberGenerator) -> void:
	bot = p_bot
	player = p_player
	if player != null and player.attack != null:
		player.attack.bot_controls()   # C3: the bots aim and buffer as they were tuned (no cursor)
	skill = p_skill if p_skill in [NOVICE, EXPERT] else NOVICE
	rng = p_rng
	if not _connected:
		_connected = true
		Events.telegraph_started.connect(_on_telegraph_started)
		Events.ability_started.connect(_on_ability_started)


func teardown() -> void:
	if _connected:
		_connected = false
		if Events.telegraph_started.is_connected(_on_telegraph_started):
			Events.telegraph_started.disconnect(_on_telegraph_started)
		if Events.ability_started.is_connected(_on_ability_started):
			Events.ability_started.disconnect(_on_ability_started)
	player = null
	target = null


func _alive_player() -> bool:
	return player != null and is_instance_valid(player) and player.is_inside_tree() and player.entity.is_alive()


# --------------------------------------------------------------------------- perception

## Novice: a telegraph aimed at the giant (always perceived, however far: the decal shows).
func _on_telegraph_started(tick: int, actor_id: String, action_id: String, target_id: String,
		_shape: String, _origin: Vector3, _yaw: float, _radius: float, _length: float, _duration_s: float) -> void:
	if skill != NOVICE or not _alive_player() or target_id != player.entity.entity_id:
		return
	_perceive(tick, actor_id, action_id, "telegraph")


## Novice: the windup start of an enemy on screen within NOVICE_SCREEN_M (its swing begins).
func _on_ability_started(tick: int, actor_id: String, action_id: String, _instance_id: int) -> void:
	if skill != NOVICE or not _alive_player() or actor_id == player.entity.entity_id:
		return
	var e := Sim.get_entity(actor_id)
	if e == null or e.team != CombatEntity.Team.ENEMY or e.actor == null:
		return
	var a := e.actor as EnemyActor
	if a == null or a.brain == null or a.brain.target_id != player.entity.entity_id:
		return
	if (e.actor as Node3D).global_position.distance_to(player.global_position) > NOVICE_SCREEN_M:
		return
	if bot != null and bot.metrics != null and not bot.metrics.on_camera(e):
		return
	_perceive(tick, actor_id, action_id, "windup")


func _perceive(tick: int, actor_id: String, action_id: String, why: String) -> void:
	if int(_seen.get(actor_id, -1000)) == tick:
		return   # the telegraph and the windup of one swing arrive together
	_seen[actor_id] = tick
	var a := GameData.get_action(action_id)
	if a == null or not a.is_attack():
		return
	var e := Sim.get_entity(actor_id)
	if e == null or e.actor == null:
		return
	var eta := tick + _impact_ticks(a, e.actor as Node3D, 0)
	_plan_reaction(tick + NOVICE_LATENCY_TICKS, eta, a, e.actor as Node3D, why)


## Ticks from the windup's start (elapsed ticks already in it) until the blow lands: the rest of
## the windup, plus the flight of a projectile or the run of a dash or charge.
func _impact_ticks(a: ActionDef, actor: Node3D, elapsed: int) -> int:
	var t := maxi(0, a.windup_ticks - elapsed)
	if not _alive_player():
		return t
	var dist := actor.global_position.distance_to(player.global_position)
	var proj: Variant = a.params.get("projectile")
	if typeof(proj) == TYPE_DICTIONARY:
		t += int(dist / maxf(1.0, float(proj.get("speed_mps", 20.0))) * 60.0)
	var motion: Variant = a.params.get("motion")
	if typeof(motion) == TYPE_DICTIONARY:
		var reach := maxf(0.0, dist - 2.0)
		var cap := float(motion.get("max_distance_m", reach))
		t += int(minf(reach, cap) / maxf(1.0, float(motion.get("speed_mps", 9.0))) * 60.0)
	return t


## Whether a blow should be dodged rather than blocked: unblockable, a dash or charge, an area
## slam, or a projectile.
static func dodge_worthy(a: ActionDef) -> bool:
	return a.has_tag("Unblockable") or a.has_tag("Charge") or a.has_tag("AoE") \
		or a.hit_shape == "projectile" or typeof(a.params.get("motion")) == TYPE_DICTIONARY


func _plan_reaction(decide_tick: int, eta: int, a: ActionDef, actor: Node3D, why: String) -> void:
	var dodge := dodge_worthy(a)
	if skill == EXPERT:
		if dodge:
			_add_reaction(eta - DODGE_LEAD_TICKS, "dodge", actor, why)
			if _world_expert() and a.hit_shape == "projectile" and a.power < EXPERT_LIGHT_SHOT_POWER and not a.has_tag("Magic"):
				_reactions[-1]["light_shot"] = true   # P39: it holds no blow off (see the constants)
		else:
			_add_reaction(eta - rng.randi_range(EXPERT_PARRY_LEAD_MIN, EXPERT_PARRY_LEAD_MAX), "block", actor, why)
		return
	if dodge:
		if rng.randf() < NOVICE_DODGE_P:
			var wrong := rng.randf() < NOVICE_WRONG_WAY_P
			var at := maxi(decide_tick, eta - DODGE_LEAD_TICKS + rng.randi_range(-NOVICE_TIMING_NOISE_TICKS, NOVICE_TIMING_NOISE_TICKS))
			_add_reaction(at, "dodge_wrong" if wrong else "dodge", actor, why)
		return
	var roll := rng.randf()
	if roll < NOVICE_PARRY_P:
		var at := eta - PARRY_LEAD_TICKS + rng.randi_range(-NOVICE_TIMING_NOISE_TICKS, NOVICE_TIMING_NOISE_TICKS)
		_add_reaction(maxi(decide_tick, at), "block", actor, why)
	elif roll < NOVICE_PARRY_P + (1.0 - NOVICE_PARRY_P) * NOVICE_LATE_BLOCK_P:
		_add_reaction(maxi(decide_tick, eta + rng.randi_range(0, 6)), "block", actor, why + ":late")


func _add_reaction(at: int, kind: String, actor: Node3D, why: String) -> void:
	_reactions.append({"at": at, "kind": kind, "actor": weakref(actor), "why": why})


## Expert perception: every enemy within EXPERT_WATCH_M (or any distance for shots and charges)
## winding up an attack at the giant gets a reaction once per swing, from its controller phase.
func _expert_watch(tick: int) -> void:
	var tree := player.get_tree()
	# The Hollow's sparring post is not an "enemy" (it never dies) but swings at the giant all the same.
	for n in tree.get_nodes_in_group("enemies") + tree.get_nodes_in_group(SparringPost.GROUP):
		var e := n as EnemyActor
		if e == null or not e.is_inside_tree() or e.entity == null or not e.entity.is_alive() or e.controller == null:
			continue
		if (e.entity.team != CombatEntity.Team.ENEMY and not (e is SparringPost)) or e.brain == null \
				or e.brain.target_id != player.entity.entity_id:
			continue
		var c := e.controller
		if c.action == null or c.phase() != ActionDef.Phase.WINDUP or not c.action.is_attack():
			continue
		var far_ok := c.action.hit_shape == "projectile" or typeof(c.action.params.get("motion")) == TYPE_DICTIONARY
		if not far_ok and e.global_position.distance_to(player.global_position) > EXPERT_WATCH_M:
			continue
		if not far_ok and _world_expert() and not blow_can_land(c.action, e):
			continue   # P39: not marked seen - should the attacker close in during its windup, it is answered then
		if int(_seen.get(e.entity_id, -1)) == c.instance_id:
			continue
		_seen[e.entity_id] = c.instance_id
		_plan_reaction(tick, tick + _impact_ticks(c.action, e, c.elapsed), c.action, e, "phase")


# --------------------------------------------------------------------------- defence (every tick)

## Runs every tick (fighting or not): perception for the expert, then the reactions that are due,
## then the block release. Returns true while a defensive move is under way (no attack then).
func defend(tick: int) -> bool:
	if not _alive_player():
		_reactions.clear()
		return false
	if skill == EXPERT:
		_expert_watch(tick)
	var r := player.router
	var busy := false
	var keep: Array = []
	for re: Dictionary in _reactions:
		var at := int(re.at)
		if at > tick:
			keep.append(re)
			if at - tick <= 20 and not bool(re.get("light_shot", false)):
				busy = true
			continue
		if tick - at > 6:
			continue   # too stale to act on
		var actor: Node3D = (re.actor as WeakRef).get_ref() as Node3D
		match str(re.kind):
			"block":
				_press_block(tick, actor)
			"dodge", "dodge_wrong":
				if bool(re.get("light_shot", false)) and player.controller.state == CombatController.State.ATTACKING:
					continue   # P39: an arrow is taken rather than a blow of the giant's own given up
				_press_dodge(tick, actor, str(re.kind) == "dodge_wrong")
		busy = true
	_reactions = keep
	if _block_until >= 0 and tick >= _block_until:
		_block_until = -1
		r.set_injected_hold(&"block", false)
		r.inject_edge(&"block_release")
	if _block_until >= 0 or tick < _dodge_hold_until:
		busy = true
	return busy


## P39: true from stage 4 or in the world (its opening is at stage 3): the rotation's rules (the Valley keeps P17a's).
func _world_rules() -> bool:
	if not _alive_player():
		return false
	if player.current_growth_stage() >= 4:
		return true
	return bot != null and is_instance_valid(bot) and bot.has_method("_in_world") and bool(bot.call("_in_world"))


## P39: true for the expert from stage 4 (the world's rules of its answers; the Valley keeps P17a's).
func _world_expert() -> bool:
	return skill == EXPERT and _alive_player() and player.current_growth_stage() >= 4


## P39: how far a blow reaches from its attacker's centre: the longest of its telegraph, its line, its
## radius and its AI range, else the attacker's arm (its record's arm_length_m, or 1.5 m) and 1.5 m of weapon.
static func blow_reach_m(a: ActionDef, e: EnemyActor) -> float:
	var r := maxf(0.0, a.radius_m)
	var tel: Variant = a.params.get("telegraph")
	if typeof(tel) == TYPE_DICTIONARY:
		r = maxf(r, maxf(float(tel.get("length_m", 0.0)), float(tel.get("radius_m", 0.0))))
	var line: Variant = a.params.get("line")
	if typeof(line) == TYPE_DICTIONARY:
		r = maxf(r, float(line.get("start_m", 0.0)) + float(line.get("length_m", 0.0)))
	r = maxf(r, float(a.params.get("ai_max_range_m", 0.0)))
	if r <= 0.0:
		var arm := 1.5
		if e != null and e.entity != null and e.entity.combatant != null:
			arm = float(e.entity.combatant.base_record.get("arm_length_m", arm))
		r = arm + 1.5
	return r


## P39: whether `a`, wound up by `e`, can land on the giant: its attacker within the blow's reach (plus
## EXPERT_REACH_SLACK_M) of the giant's capsule, measured from the attacker's body.
func blow_can_land(a: ActionDef, e: EnemyActor) -> bool:
	if not _alive_player() or e == null or not is_instance_valid(e):
		return false
	var gap := _flat(e.global_position - player.global_position).length() \
		- EnemyActor.entity_radius(player.entity) - (EnemyActor.entity_radius(e.entity) if e.entity != null else 0.5)
	return gap <= blow_reach_m(a, e) + EXPERT_REACH_SLACK_M


func _press_block(tick: int, actor: Node3D) -> void:
	var r := player.router
	if player.controller.state == CombatController.State.BLOCKING:
		_block_until = maxi(_block_until, tick + BLOCK_HOLD_TICKS)
		return
	# Raise the guard toward the attacker when nothing is locked (the guard faces the aim).
	if actor != null and is_instance_valid(actor) and player.targeting.locked_entity() == null:
		player.camera_rig.yaw = TargetingRules.yaw_of(_flat(actor.global_position - player.global_position))
	r.set_injected_hold(&"block", true)
	r.inject_edge(&"block_press")
	_block_until = tick + BLOCK_HOLD_TICKS


func _press_dodge(tick: int, actor: Node3D, wrong: bool) -> void:
	var away := Vector3.BACK
	if actor != null and is_instance_valid(actor):
		var to := _flat(player.global_position - actor.global_position)
		if to.length_squared() > 1e-4:
			away = to.normalized()
	var side := away.cross(Vector3.UP).normalized()
	if rng.randf() < 0.5:
		side = -side
	var dir := (side * 0.8 + away * 0.6).normalized()
	if wrong:
		dir = -away
	if _block_until >= 0:
		_block_until = -1
		player.router.set_injected_hold(&"block", false)
		player.router.inject_edge(&"block_release")
	_dodge_dir = dir
	_dodge_hold_until = tick + 3
	if bot != null:
		bot.steer_world(dir, false)
	player.router.inject_edge(&"dodge")


## The tick until which a dodge holds its stick (ValleyBot leaves movement alone until then).
func dodge_steer_until() -> int:
	return _dodge_hold_until


## Forgets every planned reaction (the tutorial's dodge lesson wants a roll, not a block).
func clear_reactions() -> void:
	_reactions.clear()


# --------------------------------------------------------------------------- targets

## Hostile enemies (team ENEMY, alive) within `radius` that are aware of the giant, not fleeing or
## routed, nearest first. Elevated ones (archers on walls) are included only with include_elevated.
func threats(radius: float, include_elevated := true) -> Array[EnemyActor]:
	var out: Array[EnemyActor] = []
	if not _alive_player():
		return out
	var pos := player.global_position
	for n in player.get_tree().get_nodes_in_group("enemies"):
		var e := n as EnemyActor
		if not is_threat(e):
			continue
		if _flat(e.global_position - pos).length() > radius:
			continue
		if not include_elevated and is_elevated(e):
			continue
		out.append(e)
	out.sort_custom(func(a: EnemyActor, b: EnemyActor) -> bool:
		return a.global_position.distance_squared_to(pos) < b.global_position.distance_squared_to(pos))
	return out


## A hostile enemy (team ENEMY, alive, targetable) engaged with the giant (aware of it or after it)
## and not fleeing, routed or walking home.
func is_threat(e: EnemyActor) -> bool:
	if e == null or not is_instance_valid(e) or not e.is_inside_tree() or e.entity == null or not e.entity.is_alive():
		return false
	if e.entity.team != CombatEntity.Team.ENEMY or e.brain == null or not TargetingRules.player_may_target(e.entity):
		return false
	if e.brain.state in [EnemyBrain.AIState.FLEE, EnemyBrain.AIState.ROUTED, EnemyBrain.AIState.RETURN]:
		return false
	return e.brain.aware or e.brain.target_id == player.entity.entity_id


func is_elevated(e: Node3D) -> bool:
	return e.global_position.y - player.global_position.y > elevated_m()


## P39: a boss (Harrok, the Matriarch, Corvane, the Ogre King) or a large body (a troll, a rival giant).
func big_foe(t: EnemyActor) -> bool:
	if t == null or not is_instance_valid(t) or t.entity == null or t.entity.combatant == null:
		return false
	return t.is_in_group(OgreBoss.GROUP) or str(t.entity.combatant.base_record.get("mass_class", "")) == "large"


## How much higher than the giant's feet a target is out of melee reach: ELEVATED_M at stages 1-3
## (the Valley), ELEVATED_HEIGHT_SHARE of the giant's height from stage 4 (P38: an 11-19 m giant's
## blows reach a soldier on a bank its stage-3 self could not; an archer on a 16 m bastion stays out).
func elevated_m() -> float:
	if player.current_growth_stage() <= 3:
		return ELEVATED_M
	return maxf(ELEVATED_M, ELEVATED_HEIGHT_SHARE * float(player.entity.combatant.height_m))


func engage_radius() -> float:
	var stage := player.current_growth_stage()
	if stage <= 3:
		return float(ENGAGE_RADIUS_M[clampi(stage, 1, 3) - 1])
	# P38: stage-generic (2.5 x the profile's melee reach), never under stage 3's radius.
	var reach := float(player.profile.get("melee_reach_m", 3.5))
	return maxf(float(ENGAGE_RADIUS_M[2]), ENGAGE_REACH_MULT * reach)


## The target to fight: `preferred` (an objective's kill target) when it is alive and near, else
## the boss when engaged, else the nearest reachable threat; an elevated one only when a ranged
## ability can reach it now.
func pick_target(preferred: Node3D = null) -> EnemyActor:
	if preferred is EnemyActor and _fightable(preferred as EnemyActor):
		return preferred as EnemyActor
	var near := threats(engage_radius())
	for e in near:
		if e.is_in_group(OgreBoss.GROUP):
			return e
	for e in near:
		if not is_elevated(e):
			return e
	for e in near:
		if is_elevated(e) and (ready_slot(RUNIC_BOLT) != "" or ready_slot(BOULDER_HURL) != ""):
			return e
	return null


func _fightable(e: EnemyActor) -> bool:
	return e != null and is_instance_valid(e) and e.is_inside_tree() and e.entity != null and e.entity.is_alive() \
		and TargetingRules.player_may_target(e.entity)


# --------------------------------------------------------------------------- slots

## The slot key ("slot_1".."slot_8", "ultimate") holding `action_id`, or "". P38: when the base
## ability is not slotted, the slot of the evolution that replaced it (plan M6-M9 §2.11: an evolution
## takes its base's slot - Titan Stomp for Heavy Footfall, Formation Sweep for Sweeping Blow, Crag Hurl
## for Boulder Hurl, Titan Roar for Thunder Roar, Earthquake and Rampart Grip after them), so the
## rules below keep their ability at stages 4-6. The Valley has no evolutions: nothing changes there.
func slot_of(action_id: String) -> String:
	for key: String in GiantPlayer.SLOT_KEYS:
		if str(player.controller.loadout.get(key, "")) == action_id:
			return key
	for key: String in GiantPlayer.SLOT_KEYS:
		var id := str(player.controller.loadout.get(key, ""))
		if id != "" and evolves_from_chain(id, action_id):
			return key
	return ""


## True when `id` is an evolution of `base` (its evolves_from chain reaches it).
static func evolves_from_chain(id: String, base: String) -> bool:
	var cur := id
	for i in 6:
		var from := str(GameData.get_record(cur).get("evolves_from", ""))
		if from == "":
			return false
		if from == base:
			return true
		cur = from
	return false


## The slot holding `action_id` when it could be used now (nothing refuses it), else "".
func ready_slot(action_id: String) -> String:
	var key := slot_of(action_id)
	if key == "":
		return ""
	# P38: the slotted action (an evolution of action_id at stages 4-6) is the one afforded
	var slotted := str(player.controller.loadout.get(key, action_id))
	if not affordable(GameData.get_action(slotted)) or not keeps_floor(GameData.get_action(slotted)):
		return ""   # P17b: the expert's dodge reserve (A4: and the titan duel's stamina floor)
	return key if slot_reason(key) == "" else ""


## P17b: the stamina a dodge costs (the loadout's dodge), which the expert keeps in reserve.
func dodge_reserve() -> float:
	var d := _loadout_action(&"dodge")
	return d.stamina_cost if d != null else 0.0


## P17b: whether spending `a`'s stamina leaves enough for a dodge (the expert's stamina reserve).
## The expert keeps it: the bot's attacks used to spend the stamina its planned dodges needed -
## replaying the expert's six deaths at the Ogre King, ten of eleven slam dodges were refused for
## "stamina" with 0 left, so the skill ceiling was not one. The novice spends its stamina as it
## likes (a reserve made it wait out whole ogre fights between blows): running dry and finding the
## dodge refused is a novice's mistake. Actions that cost no stamina are always affordable.
func affordable(a: ActionDef) -> bool:
	if skill != EXPERT or a == null or a.stamina_cost <= 0.0:
		return true
	var reserve := dodge_reserve() if reserve_needed(Sim.tick) else 0.0
	return player.entity.combatant.pools.stamina - a.stamina_cost >= reserve


## M9 gate (FOLLOWUPS "From the M9 confirmation": the peaceful experts died at the toll fort): from stage 4
## the expert keeps its dodge reserve only while it may need the dodge - a dodge planned against a blow (an
## arrow's aside: it holds nothing off), or a foe whose blows it dodges within EXPERT_WATCH_M: a boss, or a
## body of mass class medium or large (an ogre, a rider, a whelp, a troll, a rival giant). Before the toll
## fort's pikes (a formation's brace is blocked) under its tower's archers (light shots) the reserve kept the
## expert from every blow: it came in from a sprint with no stamina, its blocks of the brace and its casts
## held the regeneration back, and its stamina stayed between 0 and 24 - under the dodge's 18 and a light's
## 8 - for whole fights (traced: 70 % of the fight standing in the pikes' brace band without a blow, the
## chase given up three times, six deaths and the run stopped there). The Valley (stages 1-3) keeps P17b's
## reserve. Cached per tick (affordable() is asked for every slot).
func reserve_needed(tick: int) -> bool:
	if not _world_expert():
		return true
	if tick == _reserve_tick:
		return _reserve_cached
	_reserve_tick = tick
	_reserve_cached = false
	for re: Dictionary in _reactions:
		if str(re.kind).begins_with("dodge") and not bool(re.get("light_shot", false)):
			_reserve_cached = true
			return true
	for e in threats(EXPERT_WATCH_M):
		if big_foe(e) or str(e.entity.combatant.base_record.get("mass_class", "")) == "medium":
			_reserve_cached = true
			break
	return _reserve_cached


## P17b: true when a dodge planned against a blow from within HEAVY_COMMIT_RANGE_M falls within
## `ticks` from now.
func dodge_planned_within(tick: int, ticks: int) -> bool:
	for re: Dictionary in _reactions:
		if not str(re.kind).begins_with("dodge") or int(re.at) - tick > ticks:
			continue
		var actor := (re.actor as WeakRef).get_ref() as Node3D
		if actor == null or not is_instance_valid(actor) \
				or _flat(actor.global_position - player.global_position).length() <= HEAVY_COMMIT_RANGE_M:
			return true
	return false


## Why the slot's request would be refused now ("" = it would be accepted), with the components'
## own prechecks (range, grab), as the HUD asks.
func slot_reason(key: String) -> String:
	var c := player.controller
	var why := ""
	if key == "ultimate":
		why = c.preview_reason(&"ultimate")
	else:
		why = c.preview_reason(&"slot", {"slot": int(key.substr(5))})
	if why != "":
		return why
	var def: ActionDef = c.library.get(str(c.loadout.get(key, "")))
	if def == null:
		return "empty_slot"
	if player.attack != null and player.attack.has_method("range_reason"):
		why = str(player.attack.range_reason(def))
		if why != "":
			return why
	# M9 gate: Rampart Grip (grab.mode "rampart") asks the grab for a body or an engine in reach as
	# Crushing Grip does - without it the slot read as ready whenever its cooldown and stamina allowed, so
	# the "used when ready" windows counted a grip with nothing to seize (unused in 12 of the confirmation
	# matrix's 18 runs) and the rotation pressed it on nothing.
	if player.grab != null and (PlayerGrab.is_crush(def) or PlayerGrab.is_rampart(def) or def.id == PlayerGrab.HURL_ID \
			or player.grab.is_holding()):
		why = str(player.grab.ability_reason(def, true))
	return why


## Readiness of every slotted ability (RunMetrics' "used when ready" ratio).
func readiness() -> Dictionary:
	var out := {}
	for key: String in GiantPlayer.SLOT_KEYS:
		var id := str(player.controller.loadout.get(key, ""))
		if id == "":
			continue
		out[id] = slot_reason(key) == ""
	return out


func use_slot(key: String, why: String) -> void:
	player.router.inject_edge(StringName(key))
	_ability_log.append([Sim.tick, key, why])
	_last_used[key] = Sim.tick


# --------------------------------------------------------------------------- fighting

## One tick of fighting `t`: keep the lock, close in, then attack or use an ability. The bot moves
## the giant through ValleyBot.steer_toward (paths when far).
## C2: the heavy before the light whenever both land (TitanDuelBot sets it before a titan's raised shield, whose guard
## heavies break; false for every other bot: their fights are as they were).
var prefer_heavy := false


func fight(tick: int, t: EnemyActor) -> void:
	target = t
	if not _alive_player() or t == null:
		return
	var r := player.router
	var c := player.controller
	var holding: bool = player.grab != null and player.grab.is_holding()
	if holding:
		_throw(tick)
		return
	# The giant's blows go where the lock points: a different threat already locked and close is
	# the one fought (a throw locks the next enemy, for one).
	t = _ensure_lock(tick, t)
	target = t
	var to := _flat(t.global_position - player.global_position)
	var dist := to.length()
	if bot != null and bot.metrics != null:
		bot.metrics.note_engagement(dist)
	var reach := float(player.profile.get("melee_reach_m", 3.5))
	var t_radius := EnemyActor.entity_radius(t.entity) if t.entity != null else 0.5
	var t_height := t.entity.combatant.height_m if t.entity != null and t.entity.combatant != null else 1.8
	# A man-sized target (soldiers, archers, mages, wolves): stand at the plan's 0.8 x reach where the
	# swings land (the light's band: the weapon's arc at this stage, with this weapon, on this
	# target's size, over the tilts its vertical aim may take), and back off when near the band's
	# inner edge. A large one (ogres, the King: hurtboxes high on a broad body): by the reach.
	var small := t_radius < SMALL_TARGET_RADIUS_M
	var light_band := reach_band(_loadout_action(&"light"), t_radius, t_height) if small else Vector2.ZERO
	var heavy_band := reach_band(_loadout_action(&"heavy"), t_radius, t_height) if small else Vector2.ZERO
	var want := maxf(1.0, reach * 0.8 + t_radius * 0.5)
	if t.is_in_group(OgreBoss.GROUP):
		want = reach * 0.9 + t_radius * 0.5
	var too_close := 0.0
	if light_band != Vector2.ZERO:
		want = clampf(reach * STANDOFF_REACH + t_radius * 0.5, light_band.x + 0.25, light_band.y)
		too_close = light_band.x + 0.25
	var busy := defend_busy(tick)
	if not busy and _abilities(tick, t, dist):
		return
	if is_elevated(t):
		# Out of melee reach: ranged abilities only (above); otherwise stand off.
		if bot != null:
			bot.stop_moving()
		return
	if _boss_positioning(tick, t):
		return
	if dist > want:
		if bot != null:
			bot.steer_toward(t.global_position, dist > 10.0)
		return
	if too_close > 1.0 and dist < too_close and not busy and c.state == CombatController.State.LOCOMOTION:
		if bot != null:
			bot.steer_world(-to.normalized(), false)   # step back into the swing's reach
		return
	if bot != null:
		bot.stop_moving()
	if busy:
		return
	if c.state == CombatController.State.BLOCKING:
		return
	if c.state != CombatController.State.LOCOMOTION and not _chain_window(c):
		return
	# Grab a staggered target that can be grabbed (a throw follows); Crushing Grip on a small one.
	if player.grab != null and t.entity != null and t.controller != null \
			and t.controller.state == CombatController.State.STAGGERED:
		var grip := ready_slot(GRIP)
		if grip != "" and player.grab.check_target(t.entity, "crush", "small") == "":
			use_slot(grip, "grip a staggered target")
			return
		if player.grab.check_target(t.entity, "hold") == "" and threats(25.0).size() >= 2:
			r.inject_edge(&"interact")
			_hold_started = tick
			return
	var heavy := prefer_heavy or t.is_guarding() or (t.controller != null and t.controller.state == CombatController.State.STAGGERED) \
		or (t.controller != null and t.controller.phase() == ActionDef.Phase.RECOVERY and t.is_in_group(OgreBoss.GROUP))
	var light_lands := _in_band(light_band, dist)
	var heavy_lands := _in_band(heavy_band, dist)
	# P17b: the expert keeps a dodge's stamina; neither starts a heavy a planned dodge would wait for.
	var heavy_ok := affordable(_loadout_action(&"heavy")) and not dodge_planned_within(tick, HEAVY_COMMIT_TICKS)
	var light_ok := affordable(_loadout_action(&"light"))
	if heavy_lands and heavy_ok and (heavy or not light_lands) and c.preview_reason(&"heavy") == "":
		r.inject_edge(&"heavy")
		return
	if light_lands and light_ok and c.preview_reason(&"light") in ["", "busy"]:
		r.inject_edge(&"light")
		_last_light_tick = tick


## The loadout's action for `kind` (light: the chain's first; heavy).
func _loadout_action(kind: StringName) -> ActionDef:
	var c := player.controller
	return c.library.get(str(c.loadout.get(String(kind), ""))) as ActionDef


## True when `dist` is within `band` (with 0.3 m of slack), or when the band is unknown.
static func _in_band(band: Vector2, dist: float) -> bool:
	return band == Vector2.ZERO or (dist >= band.x - 0.3 and dist <= band.y + 0.3)


## The distances (centre to centre, straight ahead) at which `action`'s weapon arc lands on a target
## of radius `t_radius` and height `t_height`, from the swing's geometry at the giant's stage and
## weapon now (AttackGeometry, as PlayerAttack sweeps it), over every tilt the swing's vertical aim
## may take at a target (PlayerAttack.aim_offset_range, P17b): Vector2(nearest, farthest), or
## Vector2.ZERO when it is not a weapon arc or lands nowhere within 14 m. Cached.
func reach_band(action: ActionDef, t_radius: float, t_height: float) -> Vector2:
	if action == null or action.hit_shape != "weapon_arc" or action.arc.is_empty() or player.attack == null:
		return Vector2.ZERO
	var tilts := Vector2(player.attack.arc_pitch_offset_for(action), player.attack.arc_pitch_offset_for(action))
	if player.attack.has_method("aim_offset_range"):
		tilts = player.attack.aim_offset_range(action)
	var key := "%d|%s|%.2f|%.2f|%.2f|%.1f|%.1f|%.1f|%.1f" % [player.current_growth_stage(), action.id,
		player.arm_length, player.weapon_length, float(player.weapon_hit_radius()), t_radius, t_height, tilts.x, tilts.y]
	if _bands.has(key):
		return _bands[key]
	var segs: Array = []
	var pitch := tilts.x
	while pitch <= tilts.y + 1e-4:
		for i in 25:
			var ang := AttackGeometry.arc_point(action, float(i) / 24.0)
			var dir := AttackGeometry.local_direction(ang.x, ang.y + pitch)
			segs.append(AttackGeometry.segment_local(player.weapon_pivot, dir, player.arm_length,
				player.arm_length + player.weapon_length))
		pitch += 2.0
	# Where the swings land: through the core of the target's body (PlayerAttack.AIM_CORE of its
	# radius, as the aim wants it), not the edge of its capsule (its hurtboxes are narrower).
	var hit := float(player.weapon_hit_radius()) + t_radius * PlayerAttack.AIM_CORE
	var lo := INF
	var hi := -INF
	var d := 0.5
	while d <= 14.0:
		var a := Vector3(0, 0.05, -d)
		var b := Vector3(0, maxf(0.2, t_height), -d)
		for seg: PackedVector3Array in segs:
			var pts := Geometry3D.get_closest_points_between_segments(seg[0], seg[1], a, b)
			if pts[0].distance_to(pts[1]) <= hit:
				lo = minf(lo, d)
				hi = maxf(hi, d)
				break
		d += 0.25
	var band := Vector2(lo, hi) if lo <= hi else Vector2.ZERO
	_bands[key] = band
	return band


func defend_busy(tick: int) -> bool:
	if _block_until >= 0 or tick < _dodge_hold_until:
		return true
	for re: Dictionary in _reactions:
		if int(re.at) - tick <= 20 and not bool(re.get("light_shot", false)):
			return true   # P39: an arrow (a light shot) holds no blow off
	return false


## True during a light's recovery, when the next light of the chain may be pressed; Swing 2: and in any swing's
## recovery past its cancel point (the next light or heavy may cut it short, as a player's press would).
static func _chain_window(c: CombatController) -> bool:
	if c.state == CombatController.State.ATTACKING and c.cancel_point_reached():
		return true
	return c.state == CombatController.State.ATTACKING and c.action != null and c.action.kind == "light" \
		and c.phase() == ActionDef.Phase.RECOVERY and c.action.chain_next != ""


## Locks `t` when nothing (or a dead target) is locked: the camera turns to it, then the lock key.
## Returns the enemy to fight: the one locked when that is another threat close by on the giant's
## level (kept rather than toggling the lock each time the nearest enemy changes; the blows go
## where the lock points), else `t`.
func _ensure_lock(tick: int, t: EnemyActor) -> EnemyActor:
	var locked := player.targeting.locked_entity()
	if locked != null and locked.is_alive():
		if locked == t.entity:
			return t
		# P38 (plan M6-M9 §6.1): at stages 4-6 a formation is one lock group whose focus member changes
		# as the giant moves; a lock on t's formation (its group, or another of its members) is t's lock -
		# the blows go to the focus member - not a reason to toggle the lock.
		var la := locked.actor as EnemyActor
		if la != null and t.formation != null and la.formation == t.formation and is_threat(la):
			return la
		var other := locked.actor as EnemyActor
		if other != null and is_threat(other) and other.global_position.distance_to(player.global_position) < 10.0 \
				and not t.is_in_group(OgreBoss.GROUP) and not is_elevated(other):
			return other
		if tick >= _lock_wait_until:
			player.router.inject_edge(&"lock_press")   # toggle off, then lock `t`
			_lock_wait_until = tick + 2
		return t
	if tick >= _lock_wait_until:
		player.camera_rig.yaw = TargetingRules.yaw_of(_flat(t.global_position - player.global_position))
		player.router.inject_edge(&"lock_press")
		_lock_wait_until = tick + 8
	return t


## Holding a body: lock another enemy if there is one, then throw it (light).
func _throw(tick: int) -> void:
	var held: CombatEntity = player.grab.held_entity()
	var others: Array[EnemyActor] = []
	for e in threats(25.0):
		if held == null or e.entity != held:
			others.append(e)
	if not others.is_empty() and tick - _hold_started < 40:
		var locked := player.targeting.locked_entity()
		if locked == null or locked != others[0].entity:
			_ensure_lock(tick, others[0])
			return
	player.router.inject_edge(&"light")


## Abilities by rule (plan §5.1). True when one was used this tick.
func _abilities(tick: int, t: EnemyActor, dist: float) -> bool:
	# M9 gate: a slotted ability this run has not used yet is tried at the first free tick it is ready and
	# fits the target (_first_use_slot), not only at the skill's look (once a second for the novice): its
	# windows are short - a grip has a body in reach for a moment, an area blow a foe close - and came while
	# the novice was mid-blow, so in the confirmation matrix Rampart Grip went unused in 12 runs of 18,
	# Formation Sweep in 11 and Titan Stomp in 9 (plan §6.4: every slotted ability used at least once a run).
	if _world_rules() and player.controller.state == CombatController.State.LOCOMOTION:
		var first := _first_use_slot(dist)
		if first != "":
			use_slot(first, "first use: %s" % str(player.controller.loadout.get(first, "")))
			return true
	if tick < _next_ability_tick:
		return false
	var c := player.controller
	# P39: from stage 4 (the world) a look at the abilities that finds the giant mid-blow waits for its
	# next free tick instead of being spent: the novice's light chains filled most of its one-a-second
	# looks, so its slotted abilities were used once a run or never (P38's peaceful run: Titan Stomp in 0
	# of 9 windows, Sweeping Blow 0 of 13) - a measure of the bot's timing, not of the abilities. The
	# Valley (stages 1-3) keeps P17a's rule, so its matrix stays comparable with the M6 gate's.
	if c.state != CombatController.State.LOCOMOTION and player.current_growth_stage() >= 4:
		return false
	_next_ability_tick = tick + (NOVICE_ABILITY_EVERY_TICKS if skill == NOVICE else EXPERT_ABILITY_EVERY_TICKS)
	if c.state != CombatController.State.LOCOMOTION:
		return false
	var pools := player.entity.combatant.pools
	var is_boss := t.is_in_group(OgreBoss.GROUP)
	var reach := float(player.profile.get("melee_reach_m", 3.5))
	var near := threats(reach + 2.0, false).size()
	var crowd := threats(8.0, false).size()
	var key := ""
	if pools.health < pools.health_max * 0.5:
		key = ready_slot(MEND)
		if key != "":
			use_slot(key, "mend below 50% health")
			return true
	if is_boss and not _stone_skin_done and dist < 20.0:
		key = ready_slot(STONE_SKIN)
		if key != "":
			_stone_skin_done = true
			use_slot(key, "stone skin at the boss")
			return true
	if pools.fury >= pools.fury_max - 0.01 and (is_boss or crowd >= 3):
		key = ready_slot(SURGE)
		if key != "":
			use_slot(key, "titan surge")
			return true
	# P39: from stage 4 a lone big foe within reach - a boss, a troll, a rival giant - is worth the area
	# blows and the roar: P17a's rules want two enemies within reach (three for the roar), so Titan Stomp,
	# Earthquake, Formation Sweep and Titan Roar were never used against Harrok, the Matriarch or a troll
	# (the first world matrix's runs: the novice died six and seven times to Harrok with Earthquake ready
	# in 11 combat windows and used in none, Formation Sweep 0 of 12). The Valley (stages 1-3) keeps
	# P17a's rules, so its matrix stays comparable with the M6 gate's.
	var big := player.current_growth_stage() >= 4 and big_foe(t) and dist <= reach + 2.0
	if crowd >= 3 or (big and dist <= reach):
		key = ready_slot(ROAR)
		if key != "":
			use_slot(key, "roar at %d enemies" % crowd if crowd >= 3 else "roar at a big foe")
			return true
	if near >= 2 or big:
		var area: Array = [FOOTFALL, SWEEP]
		if player.current_growth_stage() >= 4 and _used_tick(slot_of(SWEEP)) < _used_tick(slot_of(FOOTFALL)):
			area = [SWEEP, FOOTFALL]   # P39: the two area blows take turns from stage 4
		for id: String in area:
			key = ready_slot(id)
			if key != "":
				use_slot(key, "%s at %d enemies" % [id, near] if near >= 2 else "%s at a big foe" % id)
				return true
	var locked := player.targeting.locked_entity()
	if locked != null and locked == t.entity:
		var arch := RunMetrics.archetype_of(t.entity)
		var casting := t.controller != null and t.controller.state == CombatController.State.CASTING
		if (arch == "mage" and casting) or (arch == "archer" and dist > 10.0) or (is_elevated(t) and dist > 4.0):
			key = ready_slot(RUNIC_BOLT)
			if key != "":
				use_slot(key, "runic bolt at a %s" % arch)
				return true
		if (arch == "archer" and dist > 10.0) or is_elevated(t):
			key = ready_slot(BOULDER_HURL)
			if key != "":
				use_slot(key, "boulder hurl at a %s" % arch)
				return true
	if _world_rules():
		key = _rotation_slot(tick)
		if key != "":
			use_slot(key, "rotation: %s" % str(c.loadout.get(key, "")))
			return true
	return false


## M9 gate: the slot whose ability (as slotted now: an evolution counts as its own) this run has not used
## yet, that nothing refuses now and that fits the fight's target `dist` m off - an area blow only at a foe
## within reach; afforded out of the expert's dodge reserve, as a player tries what his hotbar holds. The
## heal keeps its own rule and a charge is left out, as in the rotation. "" when none (or the run has no
## metrics).
func _first_use_slot(dist: float) -> String:
	if bot == null or bot.metrics == null:
		return ""
	var uses: Dictionary = bot.metrics.ability_uses
	var reach := float(player.profile.get("melee_reach_m", 3.5))
	for key: String in GiantPlayer.SLOT_KEYS:
		var id := str(player.controller.loadout.get(key, ""))
		if id == "" or int(uses.get(id, 0)) > 0 or id == MEND or evolves_from_chain(id, MEND):
			continue
		var def := GameData.get_action(id)
		if def == null or not _stamina_for(def) or not keeps_floor(def):
			continue
		if typeof(def.params.get("motion")) == TYPE_DICTIONARY and def.hit_shape != "grab":
			continue
		if def.hit_shape in AREA_SHAPES and dist > reach + 2.0:
			continue
		if slot_reason(key) == "":
			return key
	return ""


## P39: the tick a slot's ability was last used (-1: never in this level).
func _used_tick(key: String) -> int:
	return int(_last_used.get(key, -1)) if key != "" else -1


## P39: the slotted ability the rules have not used for ROTATION_IDLE_TICKS, the longest unused first,
## that nothing refuses now (the heal keeps its own rule; a charge is left out); "" when none.
func _rotation_slot(tick: int) -> String:
	var best := ""
	var best_tick := 1 << 40
	for key: String in GiantPlayer.SLOT_KEYS:
		var id := str(player.controller.loadout.get(key, ""))
		if id == "":
			continue
		var own_rule := false
		for own: String in [MEND]:
			if id == own or evolves_from_chain(id, own):
				own_rule = true
		var def := GameData.get_action(id)
		if own_rule or def == null or not affordable(def) or not keeps_floor(def):
			continue
		if typeof(def.params.get("motion")) == TYPE_DICTIONARY and def.hit_shape != "grab":
			continue   # a charge carries the giant off: left to a player who means to go there
		var last := _used_tick(key)
		if last >= 0 and tick - last < ROTATION_IDLE_TICKS:
			continue
		if last < best_tick and slot_reason(key) == "":
			best = key
			best_tick = last
	return best


## A4: the stamina a slotted ability must leave (0: none; TitanDuelBot keeps a titan's down's heavies).
var ability_stamina_floor := 0.0


## A4: whether spending `a`'s stamina on an ability leaves ability_stamina_floor (always, at 0 or for a free one).
func keeps_floor(a: ActionDef) -> bool:
	if ability_stamina_floor <= 0.0 or a == null or a.stamina_cost <= 0.0:
		return true
	return player.entity.combatant.pools.stamina - a.stamina_cost >= ability_stamina_floor


## M9 gate: true when the giant has the stamina `a` costs (the expert's dodge reserve aside).
func _stamina_for(a: ActionDef) -> bool:
	return a == null or a.stamina_cost <= 0.0 or player.entity.combatant.pools.stamina >= a.stamina_cost


## Phase 2 of the Ogre King: stand with a pillar behind the giant (the charge ends on it), unless
## the boss is close or recovering (then fight). True while repositioning.
func _boss_positioning(_tick: int, t: EnemyActor) -> bool:
	if not t.is_in_group(OgreBoss.GROUP) or not t.has_method("boss_phase") or int(t.call("boss_phase")) < 2:
		return false
	var c := t.controller
	if c != null and (c.state == CombatController.State.STAGGERED or c.phase() == ActionDef.Phase.RECOVERY):
		return false
	var d := _flat(t.global_position - player.global_position).length()
	if d < 9.0:
		return false
	var arena := player.get_tree().get_first_node_in_group(BossArena.GROUP) as BossArena
	if arena == null:
		return false
	var best := Vector3.INF
	var best_d := INF
	for p: Vector3 in arena.pillar_positions():
		var dd := p.distance_to(player.global_position)
		if dd < best_d:
			best_d = dd
			best = p
	if not best.is_finite():
		return false
	var away := _flat(best - t.global_position)
	if away.length_squared() < 1e-3:
		return false
	var spot := best - away.normalized() * 6.0
	if _flat(spot - player.global_position).length() > 2.0 and bot != null:
		bot.steer_toward(spot, true)
		return true
	if bot != null:
		bot.stop_moving()
	return true


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
