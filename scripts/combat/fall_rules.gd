class_name FallRules
extends RefCounted
## H4 (decision H4-4): what the giant throws high comes down dead - the owner's words: "if the giant throws something
## high in the air when it lands whether it siege engine or creature when they land they should die if there capable
## of being thrown".
##
## The rule, by measure: a body the player threw (PlayerGrab's throw: ProjectileSystem carries it) falls from the
## highest point of its flight to where it lands (its feet: the apex of its middle less its middle's height above its
## feet, against its feet where it is set down). When that fall is FALL_HEIGHTS of its own height or more (and at least
## FALL_MIN_M), the landing kills it whatever health it has left: one ordinary hit of the thrower's (fall_hit) through
## the hit queue, in place of the throw's landing hit - so the XP, the loot, the quests' kill counts, the world state,
## morale and the save follow as for any kill of his. A lower fall is the throw's landing hit as before.
##
## What it never kills: what the crush never kills by its own nature (CrushRules.refusal's titan, boss or story foe,
## rival giant, training post, the unkillable, a protected record). An ally is not spared as a crush spares it (nor a
## neutral townsman, whom since H6 a crush no longer spares either): a throw is a deliberate act (decision 17: a deliberate blow still harms, and is still an
## offence). Only the player's throws: a troll's thrown whelp lands as before.
##
## A siege engine the giant hurls smashes where it lands whatever the height (P32's rule, unchanged: ever since P32 a
## thrown engine is destroyed by its landing). Nothing else the giant cannot already grab and throw is made throwable.

const ACTION_ID := "fall"
const POWER := 99999.0
const TAGS := ["Fall", "Unblockable", "Unparryable", "Unavoidable"]
## A fall of this many of the body's own heights kills (a soldier of 1.8 m: 7.2 m; a troll of 5.5 m: 22 m) ...
const FALL_HEIGHTS := 4.0
## ... and never less than this (a wolf of 0.9 m: 4 m).
const FALL_MIN_M := 4.0
## The short label a fatal fall shows over the body instead of its damage (HitFeedback).
const LABEL := "FATAL FALL"
## Refusals of CrushRules.refusal that a deliberate throw does not share (the body is no longer held; area effects'
## spared bystanders).
const NOT_FOR_THROWS := ["held", "spared"]


## The fall (m) that kills a body `height_m` tall.
static func lethal_fall_m(height_m: float) -> float:
	return maxf(FALL_MIN_M, FALL_HEIGHTS * maxf(height_m, 0.0))


## The height of `e` for the rule: its combatant's height_m, else its record's, else 1.8 m.
static func height_of(e: CombatEntity) -> float:
	if e != null and e.combatant != null and e.combatant.height_m > 0.0:
		return e.combatant.height_m
	var rec: Variant = e.actor.get("record") if e != null and e.actor != null and is_instance_valid(e.actor) else null
	if typeof(rec) == TYPE_DICTIONARY and float((rec as Dictionary).get("height_m", 0.0)) > 0.0:
		return float((rec as Dictionary).get("height_m", 0.0))
	return 1.8


## Why a fall of `fall_m` thrown by `thrower` would not kill `target` ("" = it does): "short" below its lethal fall,
## "not_player" for anyone's throw but the player's, else CrushRules.refusal's reason.
static func refusal(thrower: CombatEntity, target: CombatEntity, fall_m: float) -> String:
	if thrower == null or not is_instance_valid(thrower) or thrower.team != CombatEntity.Team.PLAYER:
		return "not_player"
	if target == null or not is_instance_valid(target):
		return "none"
	if fall_m < lethal_fall_m(height_of(target)):
		return "short"
	var why := CrushRules.refusal(thrower, target)
	return "" if why in NOT_FOR_THROWS else why


## The fatal landing of `target_id`, thrown by `attacker` from `from`, at `at`: one HitEvent, the thrower's.
static func fall_hit(attacker: CombatEntity, target_id: String, instance_id: int, stage: int, from: Vector3,
		at: Vector3) -> HitEvent:
	var e := HitEvent.new()
	e.tick = Sim.tick
	e.instance_id = instance_id
	e.attacker_id = attacker.entity_id
	e.target_id = target_id
	e.action_id = ACTION_ID
	e.power = POWER
	e.attacker_stat = 0.0
	e.ability_multiplier = 1.0
	e.size_policy = "none"
	e.damage_split = {"physical": 1.0}
	e.tags = PackedStringArray(TAGS)
	e.category = "projectile"
	e.crit = false
	e.area_effect = false
	e.attacker_growth_stage = stage
	if attacker.combatant != null:
		e.attacker_height_m = attacker.combatant.height_m
	e.attacker_position = from
	e.hit_point = at
	e.distance = Vector2(at.x - from.x, at.z - from.z).length()
	return e
