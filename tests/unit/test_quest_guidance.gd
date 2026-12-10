extends TestSuite
## Play 1 (the owner: "make the questing easy - the accuracy of the quest, the way of locating it and what is
## needed"). For every stage of every quest:
##   * every marker resolves to a place its level's index knows (a marker, an area, a POI, a prop, a stone);
##   * the stage's open markers point at the thing the stage asks for: one of them lies within REACH_M of the
##     nearest place its condition names (an area's edge, a prop, an encounter, a kill target's spawn, a POI, a
##     near target);
##   * a stage finished by talking to someone points at where that person stands, in every state of the world
##     the stage can be in - a talker who moves once a titan's ground reopens (Ysolde home to Thornstead, Brann to
##     the barrow, Hode to the keep) is followed by the stage's markers (markers_done_when);
##   * the objective says what is needed: a count of things (count n of, all of two or more things to break or
##     kill) names its number, and a growth step names its stage.
## And the tracker's live line (QuestConditions.progress, Quests.objective_progress) counts what is done.

const VALLEY := "level.valley"
const WORLD := "level.world"
## How far a stage's marker may stand from the place its condition names.
const REACH_M := 60.0
const NUMBERS := ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
const LAYOUTS := "res://tools/data/world"


func _level_of(id: String) -> String:
	if id.begins_with("world."):
		return WORLD
	if id.begins_with("valley."):
		return VALLEY
	if GameData.has_record(id):
		return str(GameData.get_record(id).get("level", ""))
	return ""


## The place `id` in the index of its level (both levels when the id does not say), Vector3.INF when unknown.
func _pos(id: String) -> Vector3:
	var lv := _level_of(id)
	for l in ([lv] if lv != "" else [VALLEY, WORLD]):
		var idx := WorldIndex.for_level(l)
		if idx != null and idx.position_of(id).is_finite():
			return idx.position_of(id)
	return Vector3.INF


## The radius of an area `id` (0 for anything else).
func _area_radius(id: String) -> float:
	var idx := WorldIndex.for_level(_level_of(id) if _level_of(id) != "" else WORLD)
	if idx == null or not idx.areas.has(id):
		return 0.0
	var e: Dictionary = idx.areas[id]
	if e.has("radius"):
		return float(e.radius)
	if e.has("size"):
		var s: Vector3 = e.size
		return minf(s.x, s.z) * 0.5
	return 0.0


static func _conditions(c: Variant, out: Array) -> void:
	if typeof(c) != TYPE_DICTIONARY:
		return
	if str((c as Dictionary).get("type", "")) == "not":
		return
	out.append(c)
	var of: Variant = (c as Dictionary).get("of")
	if typeof(of) == TYPE_ARRAY:
		for sub: Variant in of:
			_conditions(sub, out)


func _spawn_pos(entity_id: String) -> Vector3:
	for id in GameData.ids_of_type("encounter"):
		for s: Dictionary in GameData.get_record(id).get("spawns", []):
			if str(s.get("entity_id", "")) == entity_id:
				var a: Array = s.get("position_m", [])
				return Vector3(a[0], a[1], a[2])
	return Vector3.INF


## The places a condition names: [[label, position, radius]].
func _places(cond: Variant) -> Array:
	var out: Array = []
	var conds: Array = []
	_conditions(cond, conds)
	for c: Dictionary in conds:
		match str(c.get("type", "")):
			"entered":
				out.append(["area " + str(c.area), _pos(str(c.area)), _area_radius(str(c.area))])
			"destroyed":
				out.append(["prop " + str(c.world_id), _pos(str(c.world_id)), 0.0])
			"encounter_cleared":
				out.append(["encounter " + str(c.encounter), _pos(str(c.encounter)), 0.0])
			"discovered":
				out.append(["poi " + str(c.poi), _pos(str(c.poi)), 0.0])
			"near":
				out.append(["near " + str(c.target), _pos(str(c.target)), 0.0])
			"killed":
				for t: Variant in c.targets:
					var p := _pos(str(t))
					out.append(["kill " + str(t), p if p.is_finite() else _spawn_pos(str(t)), 0.0])
	return out


## The titans' grounds: reopened flag -> defeated flag (a ground reopens only after its titan falls).
func _reopen_implies() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(LAYOUTS):
		if not f.ends_with(".json"):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(LAYOUTS + "/" + f))
		_collect_arenas(data, out)
	return out


func _collect_arenas(o: Variant, out: Dictionary) -> void:
	if typeof(o) == TYPE_DICTIONARY:
		var d: Dictionary = o
		if str(d.get("reopened_flag", "")) != "" and str(d.get("defeated_flag", "")) != "":
			out[str(d.reopened_flag)] = str(d.defeated_flag)
		for v: Variant in d.values():
			_collect_arenas(v, out)
	elif typeof(o) == TYPE_ARRAY:
		for v: Variant in o:
			_collect_arenas(v, out)


## Where a dialogue can be held: [{"pos", "show": flag that must be set ("" none), "hide": flag that must not be}].
func _talk_places(dialogue: String) -> Array:
	var out: Array = []
	var idx := WorldIndex.for_level(WORLD)
	if idx != null:
		for k: String in idx.talkers:
			var t: Dictionary = idx.talkers[k]
			if str(t.get("dialogue", "")) == dialogue:
				out.append({"pos": t.position, "show": str(t.get("visible_when_flag", "")),
					"hide": str(t.get("hidden_when_flag", "")), "label": k})
	for nid in GameData.ids_of_type("npc"):
		if str(GameData.get_record(nid).get("dialogue", "")) != dialogue:
			continue
		for id in GameData.ids_of_type("encounter"):
			var rec := GameData.get_record(id)
			for s: Dictionary in rec.get("spawns", []):
				if str(s.get("definition", "")) != nid:
					continue
				var req: Array = rec.get("requires_flags", [])
				var forb: Array = rec.get("forbids_flags", [])
				var a: Array = s.get("position_m", [])
				out.append({"pos": Vector3(a[0], a[1], a[2]), "show": str(req[0]) if not req.is_empty() else "",
					"hide": str(forb[0]) if not forb.is_empty() else "", "label": str(s.entity_id)})
	return out


func _nearest(markers: PackedStringArray, at: Vector3) -> float:
	var best := INF
	for m in markers:
		var p := _pos(m)
		if p.is_finite():
			best = minf(best, Vector2(p.x, p.z).distance_to(Vector2(at.x, at.z)))
	return best


func test_every_marker_is_a_known_place() -> void:
	var n := 0
	for rec: Dictionary in GameData.records_of_type("quest"):
		for s: Dictionary in rec.get("stages", []):
			for m in Quests.stage_markers(s):
				n += 1
				assert_true(_pos(m).is_finite(), "%s/%s: marker %s is a place its level knows" % [rec.id, s.id, m])
			var lead: Variant = s.get("lead")
			if typeof(lead) == TYPE_DICTIONARY:
				for k: String in ["marker", "then"]:
					var id := str((lead as Dictionary).get(k, ""))
					if id != "":
						assert_true(_pos(id).is_finite(), "%s/%s: the lead's %s %s is a known place" % [rec.id, s.id, k, id])
	assert_true(n > 110, "every stage's markers are checked (%d)" % n)


func test_markers_stand_at_what_the_stage_asks_for() -> void:
	var checked := 0
	for rec: Dictionary in GameData.records_of_type("quest"):
		for s: Dictionary in rec.get("stages", []):
			var places := _places(s.get("complete_when"))
			if places.is_empty():
				continue
			var markers := Quests.markers_open_in(s, QuestConditions.empty_context())
			if markers.is_empty():
				continue
			var best := INF
			var best_label := ""
			for p: Array in places:
				var at: Vector3 = p[1]
				assert_true(at.is_finite(), "%s/%s: %s is a known place" % [rec.id, s.id, p[0]])
				if not at.is_finite():
					continue
				var d := maxf(_nearest(markers, at) - float(p[2]), 0.0)
				if d < best:
					best = d
					best_label = str(p[0])
			checked += 1
			assert_true(best <= REACH_M, "%s/%s: a marker stands within %d m of %s (%.0f m)" % [rec.id, s.id,
				int(REACH_M), best_label, best])
	assert_true(checked >= 40, "the stages that name a place are checked (%d)" % checked)


func test_a_talk_step_points_where_the_talker_stands() -> void:
	var implies := _reopen_implies()
	assert_true(implies.size() >= 6, "the titans' grounds are read (%d)" % implies.size())
	var checked := 0
	for rec: Dictionary in GameData.records_of_type("quest"):
		for s: Dictionary in rec.get("stages", []):
			var talk := QuestConditions.find_of_type(s.get("complete_when"), "dialogue_outcome")
			if talk.is_empty() or Quests.stage_markers(s).is_empty():
				continue
			var spots := _talk_places(str(talk.dialogue))
			for spot: Dictionary in spots:
				# The world as it is while this talker stands here: its show flag set (and what that implies), its
				# hide flag not.
				var ctx := QuestConditions.empty_context()
				if str(spot.show) != "":
					ctx.flags[str(spot.show)] = true
					if implies.has(str(spot.show)):
						ctx.flags[str(implies[str(spot.show)])] = true
				if QuestConditions.holds(s.get("complete_when"), ctx):
					continue   # the step is done before the talker can stand here
				var open := Quests.markers_open_in(s, ctx)
				var d := _nearest(open, spot.pos)
				checked += 1
				assert_true(d <= REACH_M, "%s/%s: with %s, a marker stands within %d m of %s (%.0f m)" % [rec.id, s.id,
					("flag " + str(spot.show)) if str(spot.show) != "" else "no flag", int(REACH_M), spot.label, d])
	assert_true(checked >= 12, "the talk steps are checked (%d)" % checked)


func test_the_objective_names_what_is_needed() -> void:
	for rec: Dictionary in GameData.records_of_type("quest"):
		for s: Dictionary in rec.get("stages", []):
			var text := str(s.get("objective", ""))
			assert_true(text.strip_edges().length() >= 12, "%s/%s has an objective" % [rec.id, s.id])
			var cond: Variant = s.get("complete_when")
			var lower := text.to_lower()
			if typeof(cond) == TYPE_DICTIONARY and str(cond.get("type", "")) == "count":
				var n := int(cond.get("n", 1))
				assert_true(_names_number(lower, n), "%s/%s names how many: %d (%s)" % [rec.id, s.id, n, text])
			elif typeof(cond) == TYPE_DICTIONARY and str(cond.get("type", "")) == "all":
				var things := 0
				for sub: Variant in cond.get("of", []):
					if ["destroyed", "killed"].has(str((sub as Dictionary).get("type", ""))):
						things += 1
				if things >= 2 and things == (cond.of as Array).size():
					assert_true(_names_number(lower, things), "%s/%s names how many: %d (%s)" % [rec.id, s.id, things, text])
			var grow := QuestConditions.find_of_type(cond, "stage_at_least")
			if typeof(cond) == TYPE_DICTIONARY and str(cond.get("type", "")) == "stage_at_least":
				# (FIX1: the player reads sizes, not stage numbers - the objective says to grow, in plain words)
				assert_true(lower.contains("grow") and not lower.contains("stage %d" % int(grow.stage)),
					"%s/%s says to grow, without the stage's number (%s)" % [rec.id, s.id, text])


static func _names_number(lower: String, n: int) -> bool:
	return lower.contains(str(n)) or (n < NUMBERS.size() and lower.contains(NUMBERS[n]))


func test_progress_counts_what_is_done() -> void:
	var ctx := QuestConditions.empty_context()
	var bells := {"type": "count", "n": 5, "of": []}
	for i in 5:
		bells.of.append({"type": "destroyed", "world_id": "world.drowned.bell_%d" % (i + 1)})
	assert_eq(QuestConditions.progress(bells, ctx), {"have": 0, "need": 5}, "none rung")
	ctx.destroyed["world.drowned.bell_2"] = true
	ctx.deltas["world.drowned.bell_4"] = {"destroyed": true}
	assert_eq(QuestConditions.progress(bells, ctx), {"have": 2, "need": 5}, "two rung (seen and saved)")
	var train := {"type": "all", "of": [
		{"type": "hits_on", "targets": ["d1"], "count": 3, "action_kind": "light"},
		{"type": "hits_on", "targets": ["d1"], "count": 1, "action_kind": "heavy"},
		{"type": "flag", "flag": "f"}]}
	ctx.hits = {"d1": {"a.light": 5, "a.heavy": 1}}
	ctx.hit_kinds = {"a.light": "light", "a.heavy": "heavy"}
	assert_eq(QuestConditions.progress(train, ctx), {"have": 4, "need": 5}, "light capped at 3, heavy 1, the flag not")
	assert_eq(QuestConditions.progress({"type": "has_item", "item": "i", "count": 1}, ctx), {}, "one thing is no count")
	assert_eq(QuestConditions.progress({"type": "killed", "targets": ["a", "b", "c"]}, ctx), {"have": 0, "need": 3}, "kills")
	assert_eq(QuestConditions.progress({"type": "any", "of": [{"type": "flag", "flag": "x"}, bells]}, ctx),
		{"have": 2, "need": 5}, "any: its countable part")
	assert_eq(QuestConditions.find_of_type({"type": "any", "of": [{"type": "flag", "flag": "x"},
		{"type": "stage_at_least", "stage": 7}]}, "stage_at_least"), {"type": "stage_at_least", "stage": 7}, "find_of_type")


func test_the_tracker_shows_the_need_line() -> void:
	var tracker: GDScript = load("res://ui/hud/quest_tracker.gd")
	var o := {"quest_id": "quest.x", "title": "X", "text": "Ring the five bells", "main": true, "progress": "2 of 5 done"}
	var side := {"quest_id": "quest.y", "title": "Y", "text": "Grow to stage 7", "main": false,
		"progress": "Needs level 14 (you are level 12)"}
	var lines: Dictionary = tracker.call("lines_for", [o, side], false, "", "")
	assert_eq([lines.main_text, lines.main_need, lines.side_text, lines.side_need],
		["Ring the five bells", "2 of 5 done", "Grow to stage 7", "Needs level 14 (you are level 12)"], "both need lines")
