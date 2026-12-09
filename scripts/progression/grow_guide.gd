class_name GrowGuide
extends RefCounted
## GROW1 (finding 2: growth was hidden): when the giant can grow, which shrine can grow him, and what growing brings.
##
## - can_grow_at(rec, player): the shrine record's own gates for the giant's next stage (it grows anyone that far, its
##   flags and conditions, the stage's own requirement and level) - everything but where he stands and what he is
##   doing (those are the shrine's "Hold E" moment: blocker_line).
## - best(player, index, offset): the nearest shrine of the level that can grow him now ({} when none), from the level's
##   index (every shrine of a streamed world, loaded or not): {"world_id", "record", "position" (world space),
##   "target", "name", "distance"}.
## - blocker_line(check): a growth refusal as one plain line ("Finish the fight first").
## - news_lines(old_stage, new_stage): what the new size opens, in plain words ("Now you can wade the deep Wend"), from
##   the stages' permissions and the size gates (SizeGate's stages).
## Pure; GrowOverlay polls best() about once a second.

const SETTING := "grow_guide"
## What a stage opens (its size gates and its new permissions), in plain words.
const STAGE_NEWS := {
	2: ["Now you can hurl boulders and smash barricades"],
	3: ["Now you can tear up great oaks and swing them"],
	4: ["Now you can wade the deep Wend", "Now you can break fortified gates", "Now you trample fences underfoot"],
	5: ["Now you can cross the Mere's deep channel", "Now you can heave rockfalls aside",
		"Now you sweep through soldiers' lines"],
	6: ["Now you can climb the Giant's Stair and pass the Moot's stones", "Now you can seize siege engines"],
	7: ["Now you can climb beyond the broken rim", "Now you stride over walls and towers"],
	8: ["Now armies break at the sight of you", "Now you can climb higher still"],
	9: ["Now you can climb the highest passes"],
	10: ["Now you stand as tall as the first kings"],
}
const BLOCKER_LINES := {
	"combat": "Finish the fight first",
	"busy": "Stand still first",
	"holding": "Put down what you hold first",
	"clearance": "Step into the open first",
}


## The shrine record of a placed shrine's world id ("world.shrine.kingsgate" -> "shrine.world_kingsgate",
## "valley.shrine.grove" -> "shrine.grove"); "" when unknown.
static func record_id_of(world_id: String) -> String:
	var parts := world_id.split(".")
	if parts.size() != 3 or parts[1] != "shrine":
		return ""
	var id := "shrine.%s" % parts[2] if parts[0] == "valley" else "shrine.%s_%s" % [parts[0], parts[2]]
	return id if not GameData.get_record(id).is_empty() else ""


## {ok, reason, message} for growing the giant one stage at a shrine of record `rec`, leaving out where he stands and
## what he is doing.
static func can_grow_at(rec: Dictionary, player: GiantPlayer) -> Dictionary:
	if player == null or not is_instance_valid(player) or player.growth == null:
		return PlayerGrowth.result_fail("no_profile")
	var target: int = player.growth_stage + 1
	var prof: Dictionary = player.growth.profile_for_stage(target)
	if prof.is_empty():
		return PlayerGrowth.result_fail("no_profile")
	var gate := PlayerGrowth.shrine_gate(target, rec, Callable(WorldState, "get_flag"))
	if not gate.ok:
		return gate
	var ctx := Quests.condition_context()
	var conds := PlayerGrowth.conditions_gate(rec, ctx)
	if not conds.ok:
		return conds
	var req := PlayerGrowth.requirement_gate(prof, ctx)
	if not req.ok:
		return req
	return PlayerGrowth.level_gate(prof, player.controller.level)


## The nearest shrine of `index` that can grow `player` now, or {}. `offset` is the level root's place (index
## positions are the root's).
static func best(player: GiantPlayer, index: WorldIndex, offset := Vector3.ZERO) -> Dictionary:
	if index == null or player == null or not is_instance_valid(player) or player.growth == null:
		return {}
	var out := {}
	var here := player.global_position
	for id: Variant in index.checkpoints:
		var e: Dictionary = index.checkpoints[id]
		if str(e.get("kind", "")) != "shrine" or typeof(e.get("position")) != TYPE_VECTOR3:
			continue
		var rid := record_id_of(str(id))
		if rid == "":
			continue
		var rec := GameData.get_record(rid)
		if not bool(can_grow_at(rec, player).ok):
			continue
		var at: Vector3 = (e.position as Vector3) + offset
		var d := Vector2(at.x - here.x, at.z - here.z).length()
		if out.is_empty() or d < float(out.distance):
			out = {"world_id": str(id), "record": rid, "position": at, "target": player.growth_stage + 1,
				"name": str(rec.get("display_name", "a shrine")), "distance": d}
	return out


## A growth refusal as one plain line.
static func blocker_line(check: Dictionary) -> String:
	var reason := str(check.get("reason", ""))
	if BLOCKER_LINES.has(reason):
		return str(BLOCKER_LINES[reason])
	var msg := str(check.get("message", ""))
	return msg if msg != "" else PlayerGrowth.default_message(reason)


## What growing from `old_stage` to `new_stage` opens, in plain words.
static func news_lines(old_stage: int, new_stage: int) -> PackedStringArray:
	var out := PackedStringArray()
	for s in range(old_stage + 1, new_stage + 1):
		for line: Variant in STAGE_NEWS.get(s, []):
			out.append(str(line))
	return out


static func guide_on() -> bool:
	return not Settings.values.has(SETTING) or bool(Settings.get_value(SETTING))
