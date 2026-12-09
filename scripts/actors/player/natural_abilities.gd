class_name NaturalAbilities
extends RefCounted
## N1 (the owner: "at a certain grow size the Giant should be able to eat people for small amounts of health make
## that a permanent toggleable and picking up people toggleable as well, so there is just natural Giant abilities as
## he or she grows"): what a giant can simply do because of his size, with no ability slot, no cost and no lesson -
## and the two switches that turn them off.
##
## * Pick people up (W1's pickup, PlayerGrab.is_pickup): from PICKUP_STAGE, where the giant is three times a man's
##   height (ability.grab_hold's grab.pickup_height_ratio), E lifts a person as they are. The setting "Pick up
##   people" (PICKUP_SETTING, on by default) turns every grab of a person off: no prompt, E does nothing to them -
##   not the pickup, not a staggered soldier's grab, not the fists' seize. Crushing Grip, Rampart Grip (combat
##   abilities in their slots), wolves and bigger creatures, siege engines and carried loads (PlayerHaul: the
##   king-stone, the goose) are not people and are not switched.
## * Eat people (PlayerGrab's eat): from EAT_STAGE, a giant holding a person may eat them (the action EAT_ID: the hand
##   comes up to the mouth, a gulp, the person is gone). It is one ordinary hit of the player's (eat_hit: XP, loot,
##   quests, factions and the town's anger as any kill, as a crush or a fatal fall is), and it gives back
##   EAT_HEAL_FRACTION of his health at most once every EAT_ID's cooldown (12 s) - a mouthful, never a meal: no
##   substitute for the healing items. Only people (PlayerGrab.is_person), and never what a crush never takes by its
##   nature (eat_refusal: titans, bosses and story foes, rival giants, training posts, the unkillable and the
##   protected). The setting "Eat people" (EAT_SETTING, on by default) turns it off: no prompt, the key does nothing.
##
## When a growth reaches either stage the HUD says so in plain words (unlock_notices), and the Character menu's growth
## track names the stage each comes with (track_note).

const PICKUP_SETTING := "pick_up_people"
const EAT_SETTING := "eat_people"
## The stage a person is picked up as they are: stage 2 (5.49 m) is the first at least three times a 1.8 m man.
const PICKUP_STAGE := 2
## The stage a person can be eaten: stage 6 (18.9 m). A 1.8 m man is under a tenth of the giant's height there - as
## long as his palm (10.8 % of his height, 2.0 m) and about two of his mouth's widths: he lies in the hand and goes to
## the mouth whole, as a man takes a bread roll. At stage 5 (14.6 m) the man is still longer than the palm.
const EAT_STAGE := 6
const EAT_ID := "ability.eat_held"
## The share of his maximum health one mouthful gives back.
const EAT_HEAL_FRACTION := 0.035
## The hit's own id (HitFeedback's label, the cue router's silence) and its parts.
const ACTION_ID := "eat"
const POWER := 99999.0
const TAGS := ["Eat", "Unblockable", "Unparryable", "Unavoidable"]
## The short word a person eaten shows instead of the hit's tens of thousands (HitFeedback).
const LABEL := "GULP!"
## The meta a body eaten carries (its death makes no cry and no fall: the gulp is the sound).
const EATEN_META := &"n1_eaten"
## CrushRules.refusal reasons that do not stop a mouthful: the body is in his hand; a deliberate act spares nobody
## an area effect spares (decision 17), as a throw does not.
const NOT_FOR_EATING := ["held", "spared"]


static func pickup_on() -> bool:
	return bool(Settings.get_value(PICKUP_SETTING))


static func eat_on() -> bool:
	return diet() == DIET_PEOPLE   # HUNT1: "What your giant eats" - People


## HUNT1 (docs/systems/HUNT1.md, finding 16): the setting "What your giant eats" (DIET_SETTING): DIET_FOOD (the
## default: sheep and the settlements' food stores, FoodSource, a hearty heal), DIET_PEOPLE (N1's mouthful of a held
## person, as before) or DIET_OFF (nothing).
const DIET_SETTING := "giant_diet"
const DIET_FOOD := "food"
const DIET_PEOPLE := "people"
const DIET_OFF := "off"
const DIET_NAMES := {"food": "Sheep and food", "people": "People", "off": "Nothing (off)"}


static func diet() -> String:
	return str(Settings.get_value(DIET_SETTING))


## True when a giant of `stage` is big enough to eat a person.
static func eat_unlocked(stage: int) -> bool:
	return stage >= EAT_STAGE


## Why the giant `eater` may not eat `target` ("" = he may): "not_person" for anything but a person, else what a crush
## refuses by the body's nature (CrushRules.refusal, less NOT_FOR_EATING).
static func eat_refusal(eater: CombatEntity, target: CombatEntity) -> String:
	if target == null or not is_instance_valid(target) or not PlayerGrab.is_person(target):
		return "not_person"
	var why := CrushRules.refusal(eater, target)
	return "" if why in NOT_FOR_EATING else why


## The health one mouthful gives back to a giant of `health_max`.
static func heal_amount(health_max: float) -> float:
	return EAT_HEAL_FRACTION * maxf(health_max, 0.0)


## The mouthful on `target_id` by `attacker`: one HitEvent, the player's - a deliberate act (not an area effect, so a
## townsperson eaten is an offence, as a throw is).
static func eat_hit(attacker: CombatEntity, target_id: String, instance_id: int, stage: int, at: Vector3) -> HitEvent:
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
	e.category = "melee"
	e.crit = false
	e.area_effect = false
	e.attacker_growth_stage = stage
	if attacker.combatant != null:
		e.attacker_height_m = attacker.combatant.height_m
	e.attacker_position = at
	e.hit_point = at
	e.distance = 0.0
	return e


## The plain words the HUD shows when a growth from `old_stage` to `new_stage` brings a natural ability, the keys as
## the bindings name them now (`pad`: the controller's buttons). A switched-off ability says where to turn it on, an
## eat with no key (or no pad button) where to give it one.
static func unlock_notices(old_stage: int, new_stage: int, pad := false) -> PackedStringArray:
	var out := PackedStringArray()
	if old_stage < PICKUP_STAGE and new_stage >= PICKUP_STAGE:
		if pickup_on():
			out.append("You are big enough to pick people up. Walk up to someone and press %s."
				% InputBindings.describe_action("interact", pad))
		else:
			out.append("You are big enough to pick people up. Turn on \"Pick up people\" in Settings to try it.")
	if old_stage < EAT_STAGE and new_stage >= EAT_STAGE:
		if eat_on() and pickup_on():
			var key := InputBindings.describe_action("eat", pad)
			if key == "-":   # no key for it yet (Settings.migrate_eat_binding: his own key on Q or pad Y)
				out.append("You are big enough to eat people. Eat has no %s yet: pick one on the Controls page."
					% ("pad button" if pad else "key"))
			else:
				out.append("You are big enough to eat people. Pick someone up, then press %s to eat them for a little health."
					% key)
		else:
			if diet() == DIET_PEOPLE:   # HUNT1: the default diet (sheep and food) never mentions people
				out.append("You are big enough to eat people. Turn on \"Pick up people\" in Settings to try it.")
	return out


## The natural abilities a growth stage brings, for the growth track ("" when none): "pick people up", "eat people".
static func track_note(stage: int) -> String:
	if stage == PICKUP_STAGE:
		return "pick people up"
	if stage == EAT_STAGE:
		return "eat people"
	return ""
