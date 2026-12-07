class_name SettlementCards
extends RefCounted
## U1 (docs/systems/U1.md §1.4): what the Settlements tab's card for a settlement shows, read from the data as it is
## now - nothing is kept anywhere that could go stale:
##   * its emblem (the record's `emblem`, drawn by Emblem), its name and the name of its tier;
##   * its population (the record's tier's `population`);
##   * its folk's standing toward the giant in plain words (FactionState.standing of the record's `faction`);
##   * one line of what comes next (the tier being earned and its first project), or that it has grown all it can;
##   * its quest givers (quest_givers): the people standing within its settle_m of its centre who can give or take a
##     quest - those the level's encounters spawn there now and the talkers the layout places there - each with
##     the mark over them now ("!" a quest to give, "?" one to hand in: QuestMarks.world_marks).
## Plus Emblem (the settlement's picture) and Face (a person's small portrait from their record's palette).

const STANDING_WORDS := {"neutral": "Friendly", "reconciled": "Friendly again", "warned": "Wary",
	"stood_down": "Afraid of you", "hostile": "Hostile"}
const STANDING_COLORS := {"neutral": Color(0.55, 0.95, 0.55), "reconciled": Color(0.55, 0.95, 0.55),
	"warned": Color(1.0, 0.72, 0.35), "stood_down": Color(1.0, 0.72, 0.35), "hostile": Color(1.0, 0.42, 0.38)}

## Every string any quest record holds (its flags, its dialogues, its places) - a conversation is a quest giver's when
## its id, or a flag one of its choices sets, is among them. Built once a run (the quest records do not change).
static var _quest_words: Dictionary = {}


## The card of settlement record `r`: {"id", "name", "emblem", "tier", "max_tier", "tier_name", "population",
## "standing" (FactionState's word), "standing_text", "standing_color", "next", "givers" (quest_givers)}.
static func card(r: Dictionary) -> Dictionary:
	var st := SettlementWork.state(r)
	var tier := SettlementRules.tier_of(st)
	var top := SettlementRules.max_tier(r)
	var standing := FactionState.standing(str(r.get("faction", "")))
	if standing == "":
		standing = "neutral"
	var next := "It has grown all it can."
	if tier < top:
		next = "Next: %s" % SettlementRules.tier_name(r, tier + 1)
		var projects := SettlementRules.current_projects(r, st)
		if not projects.is_empty():
			next += " - %s" % str((projects[0] as Dictionary).get("name", ""))
	return {"id": str(r.get("id", "")), "name": str(r.get("display_name", "")), "emblem": str(r.get("emblem", "")),
		"tier": tier, "max_tier": top, "tier_name": SettlementRules.tier_name(r, tier),
		"population": population(r, tier), "standing": standing,
		"standing_text": str(STANDING_WORDS.get(standing, standing.capitalize())),
		"standing_color": STANDING_COLORS.get(standing, UiKit.TEXT), "next": next, "givers": quest_givers(r)}


## How many live in settlement `r` at tier `tier` (its tier's population; the last tier's past the end).
static func population(r: Dictionary, tier: int) -> int:
	var tiers := SettlementRules.tiers(r)
	if tiers.is_empty():
		return 0
	return int((tiers[clampi(tier, 0, tiers.size() - 1)] as Dictionary).get("population", 0))


## The quest givers in settlement `r` now: [{"id" (their world id), "name", "npc" (their record id, "" for a talker
## with none), "palette" ({"skin", "hair", "cloth"} colours), "mark" ("!", "?" or "")}], the steward first, then by
## name; each person once. A person counts who stands within the record's settle_m (on the ground plane) of its
## centre (SettlementWatch.centre_of), is there now (an encounter's requires_flags set and forbids_flags not, a
## talker's visible_when_flag / hidden_when_flag, alive) and whose conversation is a quest giver's (is_quest_dialogue).
static func quest_givers(r: Dictionary) -> Array:
	var level := str(r.get("level", ""))
	var centre := SettlementWatch.centre_of(r)
	var reach := float(r.get("settle_m", 150.0))
	if level == "" or centre == Vector3.INF:
		return []
	var ctx := Quests.condition_context() if Quests.is_active() else {"flags": WorldState.flags}
	var flags: Dictionary = ctx.get("flags", WorldState.flags)
	var marks := {}
	for m: Dictionary in QuestMarks.world_marks(level):
		marks[str(m.id)] = str(m.mark)
	var seen := {}
	var out: Array = []
	for rec: Dictionary in GameData.records_of_type("encounter"):
		if str(rec.get("level", "")) != level or not _flags_allow(rec, flags):
			continue
		for sp: Variant in rec.get("spawns", []):
			if typeof(sp) != TYPE_DICTIONARY or typeof(sp.get("position_m")) != TYPE_ARRAY:
				continue
			var npc := GameData.get_record(str(sp.get("definition", "")))
			var id := str(sp.get("entity_id", ""))
			var at: Array = sp.position_m
			if id == "" or not is_quest_dialogue(str(npc.get("dialogue", ""))) or QuestConditions.is_killed(ctx, id):
				continue
			if Vector2(float(at[0]) - centre.x, float(at[2]) - centre.z).length() > reach:
				continue
			_add(out, seen, id, str(npc.get("display_name", id)), str(npc.get("id", "")), npc, marks)
	var idx := WorldIndex.for_level(level)
	if idx != null:
		for id: String in idx.talkers:
			var t: Dictionary = idx.talkers[id]
			var vis := str(t.get("visible_when_flag", ""))
			var hid := str(t.get("hidden_when_flag", ""))
			if (vis != "" and not QuestConditions.truthy(flags.get(vis))) or (hid != "" and QuestConditions.truthy(flags.get(hid))):
				continue
			var pos: Vector3 = t.get("position", Vector3.INF)
			if not is_quest_dialogue(str(t.get("dialogue", ""))) or Vector2(pos.x - centre.x, pos.z - centre.z).length() > reach:
				continue
			var npc := GameData.get_record(str(t.get("npc_id", "")))
			var d := GameData.get_record(str(t.get("dialogue", "")))
			if QuestConditions.is_killed(ctx, str(t.get("npc_id", id))):
				continue
			_add(out, seen, id, str(npc.get("display_name", d.get("speaker", id))), str(npc.get("id", "")), npc, marks)
	var steward := str(r.get("steward", ""))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := steward != "" and str(a.name).contains(steward)
		var sb := steward != "" and str(b.name).contains(steward)
		if sa != sb:
			return sa
		return str(a.name) < str(b.name))
	return out


static func _add(out: Array, seen: Dictionary, id: String, name: String, npc_id: String, npc: Dictionary,
		marks: Dictionary) -> void:
	if seen.has(name):
		if str(marks.get(id, "")) != "" and str((out[int(seen[name])] as Dictionary).mark) == "":
			(out[int(seen[name])] as Dictionary).mark = str(marks[id])
		return
	seen[name] = out.size()
	var body: Dictionary = npc.get("body", {}) if typeof(npc.get("body")) == TYPE_DICTIONARY else {}
	var pal: Dictionary = body.get("palette", {}) if typeof(body.get("palette")) == TYPE_DICTIONARY else {}
	out.append({"id": id, "name": name, "npc": npc_id, "palette": pal, "mark": str(marks.get(id, ""))})


static func _flags_allow(rec: Dictionary, flags: Dictionary) -> bool:
	for f: Variant in rec.get("requires_flags", []):
		if not QuestConditions.truthy(flags.get(str(f))):
			return false
	for f: Variant in rec.get("forbids_flags", []):
		if QuestConditions.truthy(flags.get(str(f))):
			return false
	return true


## True when conversation `dialogue_id` can give or take a quest: its id, or a flag one of its choices sets, is named
## by some quest record.
static func is_quest_dialogue(dialogue_id: String) -> bool:
	if dialogue_id == "":
		return false
	if _quest_words.is_empty():
		for q: Dictionary in GameData.records_of_type("quest"):
			_collect(q, _quest_words)
	if _quest_words.has(dialogue_id):
		return true
	var rec := GameData.get_record(dialogue_id)
	var nodes: Variant = rec.get("nodes", [])
	if typeof(nodes) == TYPE_DICTIONARY:
		nodes = (nodes as Dictionary).values()
	if typeof(nodes) != TYPE_ARRAY:
		return false
	for n: Variant in nodes:
		if typeof(n) != TYPE_DICTIONARY:
			continue
		for c: Variant in (n as Dictionary).get("choices", []):
			if typeof(c) != TYPE_DICTIONARY or typeof(c.get("effects")) != TYPE_DICTIONARY:
				continue
			var sf: Variant = c.effects.get("set_flags", {})
			if typeof(sf) == TYPE_DICTIONARY:
				for k: Variant in sf:
					if _quest_words.has(str(k)):
						return true
	return false


static func _collect(v: Variant, into: Dictionary) -> void:
	match typeof(v):
		TYPE_DICTIONARY:
			for x: Variant in (v as Dictionary).values():
				_collect(x, into)
		TYPE_ARRAY:
			for x: Variant in v:
				_collect(x, into)
		TYPE_STRING:
			into[str(v)] = true


## The settlement's picture: a bronze-rimmed shield with its sign in pale gold (a mill wheel, a hut on stilts over
## water, a hearth's flame, a bell, a tower).
class Emblem:
	extends Control

	var kind := ""

	func _init(p_kind := "") -> void:
		kind = p_kind
		custom_minimum_size = Vector2(84, 96)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pts := PackedVector2Array([Vector2(w * 0.04, h * 0.06), Vector2(w * 0.96, h * 0.06), Vector2(w * 0.96, h * 0.52)])
		for i in 13:
			var t := float(i) / 12.0
			pts.append(Vector2(w * 0.5 + w * 0.46 * cos(PI * t), h * 0.52 + h * 0.44 * sin(PI * t)))
		pts.append(Vector2(w * 0.04, h * 0.52))
		draw_colored_polygon(pts, Color(0.16, 0.15, 0.14))
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(Vector2(w * 0.5, h * 0.48) + (p - Vector2(w * 0.5, h * 0.48)) * 0.86)
		draw_colored_polygon(inner, Color(0.22, 0.2, 0.17))
		var rim := pts.duplicate()
		rim.append(pts[0])
		draw_polyline(rim, Color(0.72, 0.56, 0.32), 2.5, true)
		var g := Color(0.93, 0.8, 0.52)
		var c := Vector2(w * 0.5, h * 0.46)
		var s := w * 0.27
		match kind:
			"mill":
				draw_arc(c, s, 0, TAU, 32, g, 2.5, true)
				draw_arc(c, s * 0.3, 0, TAU, 16, g, 2.0, true)
				for i in 8:
					var a := TAU * i / 8.0
					draw_line(c + Vector2(cos(a), sin(a)) * s * 0.3, c + Vector2(cos(a), sin(a)) * s * 1.18, g, 2.5, true)
			"stilts":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s, -s * 0.1), c + Vector2(0, -s * 0.85),
					c + Vector2(s, -s * 0.1)]), g)
				draw_rect(Rect2(c + Vector2(-s * 0.75, -s * 0.1), Vector2(s * 1.5, s * 0.55)), g)
				for x: float in [-0.6, 0.0, 0.6]:
					draw_line(c + Vector2(s * x, s * 0.45), c + Vector2(s * x, s * 1.05), g, 2.5)
				for y: float in [0.85, 1.12]:
					draw_line(c + Vector2(-s * 1.05, s * y), c + Vector2(s * 1.05, s * y), Color(g, 0.6), 2.0)
			"hearth":
				var flame := PackedVector2Array()
				for i in 25:
					var t := float(i) / 24.0 * TAU
					var r := s * (0.62 + 0.38 * absf(sin(t * 0.5)))
					flame.append(c + Vector2(sin(t) * r * 0.75, -cos(t) * r * (1.25 if cos(t) > 0 else 0.7)) + Vector2(0, s * 0.15))
				draw_colored_polygon(flame, g)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.25, s * 0.75), c + Vector2(0, -s * 0.05),
					c + Vector2(s * 0.25, s * 0.75)]), Color(0.22, 0.2, 0.17))
				draw_line(c + Vector2(-s * 1.0, s * 1.0), c + Vector2(s * 1.0, s * 1.0), g, 3.0)
			"bell":
				var bell := PackedVector2Array([c + Vector2(-s * 0.35, -s * 0.75), c + Vector2(s * 0.35, -s * 0.75),
					c + Vector2(s * 0.55, s * 0.2), c + Vector2(s * 0.95, s * 0.7), c + Vector2(-s * 0.95, s * 0.7),
					c + Vector2(-s * 0.55, s * 0.2)])
				draw_colored_polygon(bell, g)
				draw_circle(c + Vector2(0, s * 0.92), s * 0.18, g)
				draw_line(c + Vector2(0, -s * 1.05), c + Vector2(0, -s * 0.75), g, 3.0)
			"tower":
				draw_rect(Rect2(c + Vector2(-s * 0.5, -s * 0.55), Vector2(s, s * 1.6)), g)
				for i in 3:
					draw_rect(Rect2(c + Vector2(-s * 0.62 + s * 0.48 * i, -s * 0.9), Vector2(s * 0.3, s * 0.4)), g)
				draw_rect(Rect2(c + Vector2(-s * 0.17, s * 0.55), Vector2(s * 0.34, s * 0.5)), Color(0.22, 0.2, 0.17))
			_:
				draw_circle(c, s * 0.5, g)


## A person's small portrait: a round dark frame with their bust in their record's colours (skin, hair, cloth), and
## their mark ("!" a quest to give, "?" one to hand in) on a gold disc at its corner when they have one now.
class Face:
	extends Control

	var palette := {}
	var mark := ""

	func _init(p_palette := {}, p_mark := "") -> void:
		palette = p_palette
		mark = p_mark
		custom_minimum_size = Vector2(44, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _col(key: String, fallback: Color) -> Color:
		var s := str(palette.get(key, ""))
		return Color.from_string(s, fallback) if s != "" else fallback

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5
		var c := Vector2(r, r)
		draw_circle(c, r, Color(0.14, 0.14, 0.15))
		var skin := _col("skin", Color(0.78, 0.62, 0.5))
		var hair := _col("hair", Color(0.3, 0.22, 0.16))
		var cloth := _col("cloth", Color(0.42, 0.38, 0.32))
		var body := PackedVector2Array()
		for i in 17:
			var t := PI + PI * float(i) / 16.0
			body.append(c + Vector2(cos(t) * r * 0.78, r * 0.98 + sin(t) * r * 0.62))
		draw_colored_polygon(body, cloth)
		draw_circle(c + Vector2(0, -r * 0.12), r * 0.36, skin)
		draw_arc(c + Vector2(0, -r * 0.18), r * 0.36, PI * 1.05, PI * 1.95, 12, hair, r * 0.2)
		draw_arc(c, r - 1.0, 0, TAU, 32, Color(0.72, 0.56, 0.32, 0.8), 2.0, true)
		if mark != "":
			var m := c + Vector2(r * 0.72, -r * 0.72)
			draw_circle(m, r * 0.36, UiKit.SELECTED)
			var f := get_theme_default_font()
			var fs := int(r * 0.6)
			var tw := f.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(f, m + Vector2(-tw * 0.5, fs * 0.36), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.12, 0.1, 0.06))
