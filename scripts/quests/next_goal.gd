class_name NextGoal
extends RefCounted
## GUIDE1 (the new-player audit, finding 22: nothing pulls the player toward the content): the pause menu's "What to
## do next" card - the goal now in one line (the tracked quest's objective, Quests.tracked_objective) and one or two
## nearby things, in plain words with how far and which way: someone with a task ("!") or waiting for him ("?")
## (QuestMarks.world_marks), a place not found yet (Discovery), a fallen titan's remains ready to harvest
## (CraftMarks). Read once when the menu opens (none of it is cheap enough for every frame).

const NEAR_M := 600.0
const MAX_NEAR := 2
const NO_GOAL := "Explore! Look for a gold \"!\" over someone's head."
const DIRECTIONS := {"N": "north", "NE": "north-east", "E": "east", "SE": "south-east", "S": "south",
	"SW": "south-west", "W": "west", "NW": "north-west"}


## The goal's line: the tracked objective's words (NO_GOAL when there is none; "" where quests are off).
static func goal_line() -> String:
	if not Quests.is_active():
		return ""
	var o := Quests.tracked_objective()
	var text := str(o.get("text", ""))
	return text if text != "" else NO_GOAL


## MID1: how far and which way the goal is for a giant at `pos` (level space): "380 m east" to the nearest of the
## tracked objective's places (the door that leads there when it is on another level; "" when it has no place, quests
## are off, or the giant stands at it, within ARRIVED_M).
static func goal_where(pos: Vector3) -> String:
	if not Quests.is_active() or not pos.is_finite():
		return ""
	var o := Quests.tracked_objective()
	var best := Vector3.INF
	var points: Array = HudCompass.objective_positions(o)
	for v: Variant in points:
		if v is Vector3 and (best == Vector3.INF or Discovery.flat_distance(pos, v) < Discovery.flat_distance(pos, best)):
			best = v
	if best == Vector3.INF or Discovery.flat_distance(pos, best) < ARRIVED_M:
		return ""
	return where(pos, best)


const ARRIVED_M := 40.0


## "120 m north-east" from `from` to `to` (level space).
static func where(from: Vector3, to: Vector3) -> String:
	var d := Discovery.flat_distance(from, to)
	var dir := str(DIRECTIONS.get(HudCompass.cardinal(HudCompass.bearing_of(from, to)), ""))
	return "%d m %s" % [roundi(d / 10.0) * 10, dir]


## Up to MAX_NEAR nearby things for a giant at `pos` (level space) on `level_id`, nearest kind first: a quest giver,
## a place not found yet, a titan's remains ready. Pure but for the records and the flags it reads.
static func nearby(pos: Vector3, level_id: String, flags: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if level_id == "":
		return out
	var best_q := {}
	for q: Dictionary in QuestMarks.world_marks(level_id):
		var d := Discovery.flat_distance(pos, q.position)
		if d <= NEAR_M and (best_q.is_empty() or d < float(best_q.d)):
			best_q = {"d": d, "at": q.position, "mark": str(q.get("mark", "!"))}
	if not best_q.is_empty():
		out.append(("Someone has a task for you, %s" if str(best_q.mark) == "!" else "Someone is waiting for you, %s")
			% where(pos, best_q.at))
	var pois := Discovery.poi_table(level_id)
	var best_p := {}
	for id: String in pois:
		var info: Dictionary = pois[id]
		if str(info.get("kind", "")) == "secret" or not bool(info.get("compass", true)) or Discovery.is_known(flags, id):
			continue
		var at: Vector3 = info.get("position", Vector3.INF)
		if not at.is_finite():
			continue
		var d := Discovery.flat_distance(pos, at)
		if d <= NEAR_M and (best_p.is_empty() or d < float(best_p.d)):
			best_p = {"d": d, "at": at}
	if not best_p.is_empty() and out.size() < MAX_NEAR:
		out.append("A place you have not found yet, %s" % where(pos, best_p.at))
	for r: Variant in CraftMarks.remains_marks(level_id, WanderDirector.clock_s()):
		if out.size() >= MAX_NEAR:
			break
		if typeof(r) == TYPE_DICTIONARY and bool(r.get("ready", false)) \
				and Discovery.flat_distance(pos, r.position) <= NEAR_M:
			out.append("A fallen titan's remains to harvest, %s" % where(pos, r.position))
	return out
