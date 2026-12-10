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
## - news_lines(old_stage, new_stage): what the new size opens, in plain words ("You can now wade the deep Wend"), from
##   the stages' permissions and the size gates (SizeGate's stages).
## - card_lines(old_stage, new_stage, player): LATE1's growth card - what got better, in plain words and numbers
##   ("Taller: 62 ft -> 75 ft", "More health: +250", "Longer reach: 15 m -> 18 m", "New move: Skyfall Leap (key 6)")
##   and then news_lines.
## Pure; GrowOverlay polls best() about once a second.

const SETTING := "grow_guide"
## What a stage opens (its size gates and its new permissions), in plain words.
const STAGE_NEWS := {
	2: ["You can now hurl boulders and smash barricades"],
	3: ["You can now tear up great oaks and swing them"],
	4: ["You can now wade the deep Wend", "You can now break fortified gates", "You now trample fences underfoot"],
	5: ["You can now cross the Mere's deep channel", "You can now heave rockfalls aside",
		"You now sweep through soldiers' lines"],
	6: ["You can now climb the Giant's Stair and enter the Moot", "You can now seize siege engines"],
	7: ["You can now enter the lands beyond the broken rim", "You now stride over walls and towers"],
	8: ["Armies now break and run at the sight of you", "You can now climb higher passes"],
	9: ["You can now climb the highest passes"],
	10: ["You now stand as tall as the first kings"],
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


## LATE1 (decision A): what growing from `old_stage` to `new_stage` made better, in plain words with the numbers - the
## height in feet, the health the new size adds, the reach, each move the size teaches (with its key when `p` has it
## on one) - then what the size opens (news_lines).
const ARROW := " -> "


static func card_lines(old_stage: int, new_stage: int, p: GiantPlayer = null) -> PackedStringArray:
	var out := PackedStringArray()
	var profiles := GameData.records_of_type("growth_profile")
	var a := PlayerGrowth.find_profile(profiles, old_stage)
	var b := PlayerGrowth.find_profile(profiles, new_stage)
	if not a.is_empty() and not b.is_empty():
		out.append("Taller: %d ft%s%d ft" % [feet(a), ARROW, feet(b)])
		var hp := _bonus(b, "health") - _bonus(a, "health")
		if hp > 0:
			out.append("More health: +%d" % hp)
		var ra := float(a.get("melee_reach_m", 0.0))
		var rb := float(b.get("melee_reach_m", 0.0))
		if rb > ra:
			out.append("Longer reach: %d m%s%d m" % [roundi(ra), ARROW, roundi(rb)])
	for id: String in moves_of(old_stage, new_stage):
		var def := GameData.get_action(id)
		if def == null:
			continue
		var key := ""
		var has_p := p != null and is_instance_valid(p)
		if has_p and not p.known_abilities.has(id):
			out.append("New move at level %d: %s" % [def.unlock_level, def.display_name])
			continue
		if has_p and p.controller != null:
			for k: String in GiantPlayer.SLOT_KEYS:
				if str(p.controller.loadout.get(k, "")) == id:
					key = Progression.slot_key_label(k)
		out.append("New move: %s%s" % [def.display_name, " (key %s)" % key if key != "" else ""])
	out.append_array(news_lines(old_stage, new_stage))
	return out


## The moves of the ability library a giant learns by growing from `old_stage` to `new_stage` (their unlock_stage
## in between; not a talent's or an ancestry's), in library order.
static func moves_of(old_stage: int, new_stage: int) -> PackedStringArray:
	var out := PackedStringArray()
	for v: Variant in Progression.library():
		var def := GameData.get_action(str(v))
		if def == null or Progression.granted_by(str(v)) != "":
			continue
		if def.unlock_stage > old_stage and def.unlock_stage <= new_stage:
			out.append(str(v))
	return out


## A growth profile's height in feet.
static func feet(profile: Dictionary) -> int:
	return roundi(float(profile.get("height_m", 0.0)) * 3.28084)


static func _bonus(profile: Dictionary, key: String) -> int:
	var rb: Variant = profile.get("resource_bonus", {})
	return int((rb as Dictionary).get(key, 0)) if typeof(rb) == TYPE_DICTIONARY else 0


static func guide_on() -> bool:
	return not Settings.values.has(SETTING) or bool(Settings.get_value(SETTING))
