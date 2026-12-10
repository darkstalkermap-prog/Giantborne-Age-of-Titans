class_name Difficulty
extends RefCounted
## GUIDE1 (the new-player audit, findings 6 and 7: no difficulty option; a bare "DEFEATED / Enter / A" death screen).
##
## Difficulty: the setting "difficulty" (Settings > Basic) is "normal" (the default), "story" or (BAL1) "hard". Story:
## enemies hit the giant much softer (status.story_mode: damage taken x0.3, the bots' assist path), and (FIX1) every enemy's and
## titan's attack winds up 30 % longer (windup_scale; EnemyActor sets it on its controller each tick). "Make this fight easier?" on the
## death screen can instead make one fight Story (story_fight): it lasts until that fight ends (its boss falls, is
## driven out or yields, or the giant leaves it) or a New Game. keep() (GameSession, every KEEP_TICKS ticks) puts the
## status on the giant while Story is in effect and takes it off when it is not.
##
## Deaths: note_death() (Events.entity_died of the giant) counts the deaths of each fight - the boss fight engaged when
## he fell ("boss:<boss id>"), else the enemy that struck the last blow ("enemy:<enemy id>") - and keeps what beat him
## (last_death: the fight's key, the name - "The Stormcaller" - and a one-line hint: the boss's or the enemy's
## record's death_hint, else a plain hint by the kind of foe). The counts live in static vars, so they survive the
## death's reload; a fight's count is forgotten when it ends. offer_easier() is true from the OFFER_AFTER-th death in
## the same fight, while that fight is not Story already.
##
## BAL1: Hard - enemies and titans hit the giant harder (status.hard_mode: damage taken x1.4),
## their windups run 15 % shorter (HARD_WINDUP_SCALE; the telegraph still shows for the whole windup), they press on
## sooner between strikes and notice him sooner (pause_scale, notice_scale: EnemyActor hands them to its brain each tick),
## and titans and bosses take a little less from each blow (status.hard_titan: damage taken x0.9, as if about 11 % more
## health; keep_titan). The death screen offers "Make this fight easier?" from the HARD_OFFER_AFTER-th death in a fight
## (on Normal from the OFFER_AFTER-th); a fight made Story that way is Story, not Hard, until it ends. Waking by the fight
## (FIX1) is its own setting and stays the player's choice.

const SETTING := "difficulty"
const STORY := "story"
const NORMAL := "normal"
const HARD := "hard"
## The Difficulty row's choices: [setting value, label].
const OPTIONS := [[STORY, "Story (enemies hit softly and slower)"], [NORMAL, "Normal"],
	[HARD, "Hard (enemies hit harder and faster)"]]
const STATUS := "status.story_mode"
const SOURCE := "difficulty"
## BAL1: Hard's statuses - on the giant (damage taken x1.4) and on titans and bosses (damage taken x0.9).
const HARD_STATUS := "status.hard_mode"
const HARD_TITAN_STATUS := "status.hard_titan"
## POL2: on a titan whose record gives hard_blow_mult: his blows on Hard multiplied by it (outgoing damage).
const HARD_BLOWS_STATUS := "status.hard_titan_blows"
## BAL1: Hard's enemies and titans wind up their attacks this much (15 % shorter: the glow still shows, for less long).
const HARD_WINDUP_SCALE := 0.85
## BAL1: Hard's pause between an enemy's strikes, and its moment of noticing the giant, are scaled by these.
const HARD_PAUSE_SCALE := 0.8
const HARD_NOTICE_SCALE := 0.6
## BAL1: on Hard the death screen offers "Make this fight easier?" from this death in the same fight.
const HARD_OFFER_AFTER := 3
## POL2: a titan's or boss's damage taken on Hard when his record gives no hard_damage_taken_mult (BAL1's 0.9).
const HARD_TITAN_SCALE := 0.9
## How often keep() looks (ticks), and how little of the status may be left before it is renewed (seconds).
const KEEP_TICKS := 30
const RENEW_S := 120.0
## The death screen offers "Make this fight easier?" from this death in the same fight.
const OFFER_AFTER := 2
## FIX1: Story's enemies and titans wind up their attacks this much longer (CombatController.windup_scale: the
## glow before a big hit lasts longer, so there is time to dodge).
const STORY_WINDUP_SCALE := 1.3
## The hint when no record has one.
const DEFAULT_HINT := "Watch for the glow before a big hit, then dodge."
const BOSS_HINT := "Hit him when he is down, and dodge his big swings."

## Deaths per fight key since the fight began (survive the reload).
static var deaths: Dictionary = {}
## The fight made Story for this fight only ("" none).
static var story_fight := ""
## The last death: {"key", "name", "hint", "boss_id", "count"} ({} none yet).
static var last_death: Dictionary = {}


## True while the Story setting is chosen.
static func story_setting() -> bool:
	return str(Settings.get_value(SETTING)) == STORY


## True while Story is in effect: the setting, or one fight made easier.
static func story_now() -> bool:
	return story_setting() or story_fight != ""


## BAL1: true while the Hard setting is chosen.
static func hard_setting() -> bool:
	return str(Settings.get_value(SETTING)) == HARD


## BAL1: true while Hard is in effect: the setting, and no fight made Story for itself just now.
static func hard_now() -> bool:
	return hard_setting() and story_fight == ""


## FIX1: the windup scale of an enemy's attacks now: STORY_WINDUP_SCALE while Story is in effect, (BAL1)
## HARD_WINDUP_SCALE while Hard is, else 1.0.
static func windup_scale() -> float:
	if story_now():
		return STORY_WINDUP_SCALE
	return HARD_WINDUP_SCALE if hard_now() else 1.0


## BAL1: the scale of the pause between an enemy's strikes now (HARD_PAUSE_SCALE on Hard, else 1.0).
static func pause_scale() -> float:
	return HARD_PAUSE_SCALE if hard_now() else 1.0


## BAL1: the scale of an enemy's moment of noticing the giant now (HARD_NOTICE_SCALE on Hard, else 1.0).
static func notice_scale() -> float:
	return HARD_NOTICE_SCALE if hard_now() else 1.0


## BAL1: true for an actor Hard's titan status is for: a signature titan or a boss.
static func is_titan_or_boss(actor: Node) -> bool:
	if actor == null or not is_instance_valid(actor):
		return false
	if actor is TitanEnemy or actor.is_in_group("bosses"):
		return true
	var rec: Variant = actor.get("record")
	return typeof(rec) == TYPE_DICTIONARY and str((rec as Dictionary).get("archetype", "")) == "boss"


## POL2: the share of each blow a titan or boss takes on Hard: his record's "hard_damage_taken_mult" (tuned per titan,
## so each stays winnable on Hard), else HARD_TITAN_SCALE.
static func titan_hard_scale(actor: Node) -> float:
	if actor == null or not is_instance_valid(actor):
		return HARD_TITAN_SCALE
	var rec: Variant = actor.get("record")
	if typeof(rec) == TYPE_DICTIONARY:
		return float((rec as Dictionary).get("hard_damage_taken_mult", HARD_TITAN_SCALE))
	return HARD_TITAN_SCALE


## POL2: a titan's or boss's blows on Hard, as a share of his Normal ones before the giant's own x1.4: his record's
## "hard_blow_mult", else 1.0.
static func titan_hard_blows(actor: Node) -> float:
	if actor == null or not is_instance_valid(actor):
		return 1.0
	var rec: Variant = actor.get("record")
	if typeof(rec) == TYPE_DICTIONARY:
		return float((rec as Dictionary).get("hard_blow_mult", 1.0))
	return 1.0


## BAL1: puts status.hard_titan on a living titan or boss `actor` while Hard is in effect (renewed before it runs out),
## and takes it off when it is not.
static func keep_titan(actor: Node) -> void:
	if not is_titan_or_boss(actor):
		return
	var e: CombatEntity = actor.get("entity")
	if e == null or e.combatant == null or not e.is_alive():
		return
	var st := e.combatant.statuses
	if hard_now():
		if not st.has(HARD_TITAN_STATUS) or st.remaining_s(HARD_TITAN_STATUS, Sim.tick) < RENEW_S:
			e.apply_status(HARD_TITAN_STATUS, titan_hard_scale(actor), -1.0, SOURCE)   # POL2: his own scale
		var blows := titan_hard_blows(actor)   # POL2: his own blows on Hard, where his record tunes them
		if blows != 1.0 and (not st.has(HARD_BLOWS_STATUS) or st.remaining_s(HARD_BLOWS_STATUS, Sim.tick) < RENEW_S):
			e.apply_status(HARD_BLOWS_STATUS, blows, -1.0, SOURCE)
	else:
		if st.has(HARD_TITAN_STATUS):
			st.remove(HARD_TITAN_STATUS)
		if st.has(HARD_BLOWS_STATUS):
			st.remove(HARD_BLOWS_STATUS)


## Puts status.story_mode on `player` while Story is in effect (renewed before it runs out), and takes it off when
## it is not. Safe to call with no player.
static func keep(player: GiantPlayer) -> void:
	if player == null or not is_instance_valid(player) or player.entity == null or not player.entity.is_alive():
		return
	var st := player.entity.combatant.statuses
	if story_now():
		if not st.has(STATUS) or st.remaining_s(STATUS, Sim.tick) < RENEW_S:
			player.entity.apply_status(STATUS, NAN, -1.0, SOURCE)
	elif st.has(STATUS):
		st.remove(STATUS)
	if hard_now():   # BAL1
		if not st.has(HARD_STATUS) or st.remaining_s(HARD_STATUS, Sim.tick) < RENEW_S:
			player.entity.apply_status(HARD_STATUS, NAN, -1.0, SOURCE)
	elif st.has(HARD_STATUS):
		st.remove(HARD_STATUS)


## Events.entity_died: the giant's death is counted for its fight, and what beat him kept (last_death).
static func note_death(player_id: String, killer_id: String, engaged_boss_ids: PackedStringArray) -> void:
	var info := death_info(killer_id, engaged_boss_ids)
	var key := str(info.key)
	deaths[key] = int(deaths.get(key, 0)) + 1
	info["count"] = int(deaths[key])
	info["player"] = player_id
	last_death = info


## What beat the giant (pure but for the records and the live entities): the engaged boss fight first, else the
## killer's record. {"key", "name", "hint", "boss_id"}.
static func death_info(killer_id: String, engaged_boss_ids: PackedStringArray) -> Dictionary:
	if not engaged_boss_ids.is_empty():
		var boss_id := str(engaged_boss_ids[0])
		var be := Sim.get_entity(boss_id)
		var def_id := be.definition_id if be != null else _enemy_of_boss(boss_id)
		var rec := GameData.get_record(def_id)
		var name := be.display_name() if be != null else str(rec.get("display_name", "The boss"))
		return {"key": "boss:" + boss_id, "name": name, "hint": hint_of(rec, true), "boss_id": boss_id}
	var ke := Sim.get_entity(killer_id) if killer_id != "" else null
	if ke == null:
		return {"key": "other", "name": "", "hint": DEFAULT_HINT, "boss_id": ""}
	var krec := GameData.get_record(ke.definition_id)
	return {"key": "enemy:" + ke.definition_id, "name": ke.display_name(), "hint": hint_of(krec, false), "boss_id": ""}


## An enemy record's one-line death hint, else a plain one.
static func hint_of(rec: Dictionary, boss: bool) -> String:
	var h := str(rec.get("death_hint", ""))
	if h != "":
		return h
	return BOSS_HINT if boss else DEFAULT_HINT


## The enemy id of a titan's boss fight (the titan roster), "" when none is known.
static func _enemy_of_boss(boss_id: String) -> String:
	for roster: Dictionary in GameData.records_of_type("titan_roster"):
		for t: Variant in roster.get("titans", []):
			if typeof(t) == TYPE_DICTIONARY and (t.get("boss_ids", []) as Array).has(boss_id):
				return str(t.get("enemy", ""))
	return ""


## The death screen's line: "The Stormcaller got you" ("You fell" when nothing struck him).
static func cause_line(info: Dictionary) -> String:
	var name := str(info.get("name", ""))
	if name == "":
		return "You fell"
	return "%s got you" % (name.substr(0, 1).to_upper() + name.substr(1))


## True when the death screen offers "Make this fight easier?": the OFFER_AFTER-th death (BAL1: on Hard the
## HARD_OFFER_AFTER-th) or later in one fight that is not Story already.
static func offer_easier(info: Dictionary = last_death) -> bool:
	if info.is_empty() or story_setting():
		return false
	var key := str(info.get("key", ""))
	var after := HARD_OFFER_AFTER if hard_setting() else OFFER_AFTER   # BAL1: Hard offers it a death later
	return key != "other" and int(info.get("count", 0)) >= after and story_fight != key


## "Story for this fight": the fight of the last death is Story until it ends.
static func make_fight_easier() -> void:
	story_fight = str(last_death.get("key", ""))


## A fight ended (its boss fell, was driven out or yielded, or the giant left): its deaths are forgotten, and its
## Story ends.
static func fight_ended(boss_id: String) -> void:
	var key := "boss:" + boss_id
	deaths.erase(key)
	if story_fight == key:
		story_fight = ""


## A checkpoint was saved: the fights with ordinary enemies are over (a save waits until no enemy about is aware of the
## giant), so their counts and a one-fight Story for one of them end.
static func calm_saved() -> void:
	for key: Variant in deaths.keys():
		if str(key).begins_with("enemy:") or str(key) == "other":
			deaths.erase(key)
	if story_fight.begins_with("enemy:"):
		story_fight = ""


## A New Game, a quit to the title: every count and the one-fight Story are forgotten.
static func reset() -> void:
	deaths.clear()
	story_fight = ""
	last_death = {}
