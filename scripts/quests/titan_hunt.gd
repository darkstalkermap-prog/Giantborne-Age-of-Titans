class_name TitanHunt
extends RefCounted
## HUNT1 (docs/systems/HUNT1.md): the titan hunt is the spine of the game - "Hunt the 10 titans" is the main goal the
## tracker, the compass, the HUD marker and the map follow whenever no story stage blocks the way.
##
## * The hunt is a synthetic quest (ID, like a running world event in Quests' P37 block): Quests lists it among the
##   active quests while it is open (open_now), its objective is objective() - the next titan's lair, one short line
##   ("Hunt the Stormcaller on the Stormstair") and "3 of 10 slain" - and Quests.tracked_id() follows it unless the
##   player chose another quest (T / the journal) or the story leads (story_leads).
## * The next titan (target): of the titans not yet beaten (slain, or ended by his outcome), those the giant can hunt
##   now (huntable: his growth stage reaches the titan's `hunt_stage` and his lair's POI `min_stage`, the titan's act
##   has begun, his lair is on this level, and his encounter's flags hold or are LAIR_FLAGS that coming there sets) -
##   the nearest of them; ties to the roster's order. None huntable: the story leads (it is what grows the giant and
##   opens the act and the land), so a story stage "blocks the way" exactly when no titan can be hunted yet.
## * Startable by going there (arrive): within ARRIVE_M of the hunted titan's lair, the flags his encounter waits for
##   that only a talk set before (LAIR_FLAGS: Orrik's Moot challenge) are set -
##   every titan quest also starts on its POI's discovery, so the lore of the people stays, but is optional.
## * Giant's Hollow (finding 13): while the Valley's first stage (leave the Hollow) is current and the Hollow's lessons
##   are open, the tracker follows quest.tutorial (hollow_leads), so the camp, the dummies and the post are shown.
## Pure reads of GameData, WorldState and the giant; arrive() is the only writer (flags).

const ID := "quest.titan_hunt"
const TITLE := "The Titan Hunt"
const TOTAL_TEXT := "%d of %d titans slain"
## Within this far of the hunted titan's lair (level space, flat) the giant has "gone there" (arrive).
const ARRIVE_M := 220.0
## The level the hunt leads on (the Valley's own titan is its story's boss).
const LEVEL := "level.world"
## The flags a titan's encounter waits for that a talk set before: coming to his lair while he is hunted sets them.
const LAIR_FLAGS := {"titan.harrok": ["lead.harrok.hearth"]}
## The hunt's line for each titan: where, in a few plain words.
const LINES := {
	"titan.stoneback": "Hunt Stoneback in the quarry by Millford",
	"titan.ogre_king": "Hunt the Ogre King in Kingsfall",
	"titan.rootwarden": "Hunt the Rootwarden in the Greywood",
	"titan.bastion": "Hunt the Broken Warden at the old toll-keep",
	"titan.frostbound": "Hunt the Frostbound on the Rimeglass",
	"titan.harrok": "Hunt Orrik the Fetterer at the Moot",
	"titan.stormcaller": "Hunt the Stormcaller on the Stormstair",
	"titan.cinder": "Hunt the Cinder Titan in the Ember Hollow",
	"titan.hollow": "Hunt the Hollow Titan in the Kingsward",
	"titan.worldbreaker": "Hunt the Worldbreaker at the Hornstone",
}
## The Valley's first stage, while the Hollow's lessons lead (finding 13).
## The story presses (it leads, not the hunt) at these stages - a beat that follows straight on from the last (act
## two's council at the throne, the moment the finale ends) - and wherever its objective lies within STORY_NEAR_M of
## the giant on this level (he is there: the story's thing is in front of him).
const PRESSING := {"quest.act_two_main": ["council"]}
const STORY_NEAR_M := 250.0
const HOLLOW_MAIN := "quest.main"
const HOLLOW_STAGE := "leave_hollow"
const HOLLOW_QUEST := "quest.tutorial"

## MID1: the titan the hunt pointed at last (Quests.hunt_objective keeps it): another huntable titan takes the hunt
## from him only when it is more than STICKY_M nearer, so the tracker, the compass and the map do not flip between two
## titans about as far away while the giant walks a winding road to one of them.
static var sticky_id := ""
const STICKY_M := 250.0

## titan id -> his lair {"level", "at", "poi"} for this data revision (TitanSalvage.site walks every encounter).
static var _lairs := {}
static var _lairs_rev := -1


# --------------------------------------------------------------------------- the titans

## True when roster entry `t`'s titan has been beaten: slain, or his fight ended by its outcome (spared, fled).
static func is_done(t: Dictionary, flags: Dictionary) -> bool:
	if ExpansionState.slain_by_flags(t, flags):
		return true
	var of := str(t.get("outcome_flag", ""))
	return of != "" and QuestConditions.truthy(flags.get(of))


## How many of the roster's titans are slain (the trophy wall's count) and how many there are.
static func slain_count(flags: Dictionary) -> int:
	var n := 0
	for t: Dictionary in ExpansionState.roster():
		if ExpansionState.slain_by_flags(t, flags):
			n += 1
	return n


static func total() -> int:
	return ExpansionState.roster().size()


## "3 of 10 titans slain".
static func count_text(flags: Dictionary) -> String:
	return TOTAL_TEXT % [slain_count(flags), total()]


## Titan `t`'s lair: {"level", "at": Vector3 (level space), "poi"} ({} when he has no encounter). His POI's position
## when it has one, else his boss encounter's centre.
static func lair(t: Dictionary) -> Dictionary:
	if _lairs_rev != GameData.revision:
		_lairs.clear()
		_lairs_rev = GameData.revision
	var id := str(t.get("id", ""))
	if _lairs.has(id):
		return _lairs[id]
	var out := {}
	var s := TitanSalvage.site(t)
	if not s.is_empty():
		out = {"level": str(s.level), "at": s.at, "poi": str(t.get("sighted_poi", ""))}
		var poi := GameData.get_record(str(out.poi))
		var p: Variant = poi.get("position_m")
		if typeof(p) == TYPE_ARRAY and (p as Array).size() == 3:
			out.at = Vector3(float(p[0]), float(p[1]), float(p[2]))
	_lairs[id] = out
	return out


## The line the tracker shows for titan `t` ("Hunt the Frostbound on the Rimeglass").
static func line_for(t: Dictionary) -> String:
	var id := str(t.get("id", ""))
	return str(LINES.get(id, "Hunt %s" % str(t.get("display_name", id))))


## True when the giant can hunt titan `t` now, in context `ctx` ({"flags", "stage", "level"}; see target()).
static func huntable(t: Dictionary, ctx: Dictionary) -> bool:
	var flags: Dictionary = ctx.get("flags", {})
	if is_done(t, flags) or str(t.get("enemy", "")) == "":
		return false
	var stage := int(ctx.get("stage", 0))
	if int(t.get("hunt_stage", 99)) > stage:
		return false
	if int(t.get("act", 1)) >= 2 and not ActTwo.begun(flags):
		return false
	var l := lair(t)
	if l.is_empty() or str(l.level) != str(ctx.get("level", "")) or str(l.level) != LEVEL:
		return false
	var poi := GameData.get_record(str(l.poi))
	if int(poi.get("min_stage", 0)) > stage:
		return false
	var settable: Array = LAIR_FLAGS.get(str(t.get("id", "")), [])
	for f: String in encounter_flags(t):
		if not settable.has(f) and not QuestConditions.truthy(flags.get(f)):
			return false
	return true


## The flags titan `t`'s encounter requires ([] when none).
static func encounter_flags(t: Dictionary) -> Array:
	var ids: Array = t.get("boss_ids", [])
	for rec: Dictionary in GameData.records_of_type("encounter"):
		for sp: Variant in rec.get("spawns", []):
			if typeof(sp) == TYPE_DICTIONARY and ids.has(str(sp.get("entity_id", ""))):
				return (rec.get("requires_flags", []) as Array).duplicate()
	return []


## The titan the hunt points at for context `ctx` ({"flags": the world's flags, "stage": the giant's growth stage,
## "level": the level played, "pos": where the giant stands, level space; Vector3.INF = unknown; MID1: "prefer": the
## titan hunted until now): the nearest huntable titan, ties to the roster's order - but the preferred one while he is
## huntable and no more than STICKY_M farther than the nearest; {} when none can be hunted now. Pure.
static func target(ctx: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_d := INF
	var kept: Dictionary = {}
	var kept_d := INF
	var pos: Variant = ctx.get("pos", Vector3.INF)
	var known := typeof(pos) == TYPE_VECTOR3 and (pos as Vector3).is_finite()
	for t: Dictionary in ExpansionState.roster():
		if not huntable(t, ctx):
			continue
		if not known:
			return t
		var at: Vector3 = lair(t).at
		var d := Vector2(at.x - (pos as Vector3).x, at.z - (pos as Vector3).z).length()
		if d < best_d - 0.001:
			best_d = d
			best = t
		if str(t.get("id", "")) == str(ctx.get("prefer", "")):
			kept = t
			kept_d = d
	# MID1: the titan hunted until now stays hunted unless another is more than STICKY_M nearer
	if not kept.is_empty() and kept_d <= best_d + STICKY_M:
		return kept
	return best


## The hunt's context now: the world's flags, the giant's stage, the level played and his position.
static func context_now() -> Dictionary:
	var ctx := {"flags": WorldState.flags, "stage": 0, "level": GameSession.current_level_id(), "pos": Vector3.INF,
		"prefer": sticky_id}
	var p := GameSession.player()
	if p != null and is_instance_valid(p) and p.is_inside_tree():
		ctx.stage = p.current_growth_stage()
		var root := p.get_tree().get_first_node_in_group(LevelRoot.GROUP) as Node3D
		ctx.pos = p.global_position - (root.global_position if root != null and root.is_inside_tree() else Vector3.ZERO)
	return ctx


## The hunt's objective for context `ctx` (Quests.objective_for's shape; {} when no titan can be hunted now): the
## titan's lair as its position, its one line, the count as its progress.
static func objective(ctx: Dictionary) -> Dictionary:
	var t := target(ctx)
	if t.is_empty():
		return {}
	var l := lair(t)
	var at: Vector3 = l.at
	var marker := str(l.poi)
	return {"quest_id": ID, "stage_id": str(t.id), "text": line_for(t), "kind": "hunt", "marker_id": marker,
		"position": at, "targets": PackedStringArray(t.get("boss_ids", [])), "bot": {},
		"title": "%s  -  %d of %d" % [TITLE, slain_count(ctx.get("flags", {})), total()], "main": false,
		"stage_index": slain_count(ctx.get("flags", {})), "stage_count": total(),
		"markers": PackedStringArray([marker]), "positions": [at], "waiting_text": "",
		"via_exit": "", "via_name": "", "via_text": "", "lead": false,
		"progress": count_text(ctx.get("flags", {})), "titan": str(t.id), "hunt": true}


# --------------------------------------------------------------------------- what leads

## True when the story leads the tracker in context `ctx` rather than the hunt: no titan can be hunted now (the story
## is then the way to the next one: a growth, the act, the land beyond a gate).
static func story_leads(ctx: Dictionary) -> bool:
	return target(ctx).is_empty()


## Finding 13: true while the Hollow's lessons should lead: the Valley's first stage is current and quest.tutorial is
## active (`stages`: quest id -> its current stage; `active`: the active quest ids).
static func hollow_leads(main_id: String, stages: Dictionary, active: PackedStringArray) -> bool:
	return main_id == HOLLOW_MAIN and str(stages.get(HOLLOW_MAIN, "")) == HOLLOW_STAGE and active.has(HOLLOW_QUEST)


# --------------------------------------------------------------------------- going there

## The giant has come to titan `t`'s lair (within ARRIVE_M, on its level): sets his LAIR_FLAGS, so his fight can begin
## without a talk (his quest starts on his POI, found as the giant comes near). Returns the flags it set (tests).
static func arrive(t: Dictionary, ctx: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if t.is_empty():
		return out
	var l := lair(t)
	var pos: Variant = ctx.get("pos", Vector3.INF)
	if l.is_empty() or str(l.level) != str(ctx.get("level", "")) or typeof(pos) != TYPE_VECTOR3 \
			or not (pos as Vector3).is_finite():
		return out
	var at: Vector3 = l.at
	if Vector2(at.x - (pos as Vector3).x, at.z - (pos as Vector3).z).length() > ARRIVE_M:
		return out
	for f: String in LAIR_FLAGS.get(str(t.get("id", "")), []):
		if WorldState.try_set_flag(f, true):
			out.append(f)
	return out


## True when the story's objective `obj` (of quest `quest_id` at `stage`) should lead rather than the hunt, for
## context `ctx` (PRESSING, STORY_NEAR_M).
static func story_presses(quest_id: String, stage: String, obj: Dictionary, ctx: Dictionary) -> bool:
	if (PRESSING.get(quest_id, []) as Array).has(stage):
		return true
	var at: Variant = obj.get("position")
	var pos: Variant = ctx.get("pos")
	if not (at is Vector3) or not (pos is Vector3) or not (at as Vector3).is_finite() or not (pos as Vector3).is_finite():
		return false
	if str(obj.get("level", ctx.get("level", ""))) not in ["", str(ctx.get("level", ""))]:
		return false
	var d := Vector2((at as Vector3).x - (pos as Vector3).x, (at as Vector3).z - (pos as Vector3).z).length()
	return d <= STORY_NEAR_M
