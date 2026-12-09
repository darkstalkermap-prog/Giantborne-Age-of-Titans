class_name CraftGuide
extends RefCounted
## C5 (docs/systems/C5.md): the crafting loop in plain words - hunt, gather, make what helps against the next titan.
##
## * The next titan (next_titan / next_pick: one rule for the forge's banner, its list's order and anything else that
##   says "next titan"; C5 fix-up): the titan the player is heading for, never one already beaten - the titan of the
##   tracked quest (a quest "heads for" a titan when its current stage or a later one names his defeated or outcome
##   flag, one of his boss ids or his lair, or it is his lead: LEAD_QUESTS); else the titan of another active quest
##   (in the tracker's order); else the nearest titan on this level the giant's growth stage is ready for (his
##   `hunt_stage`; then one ready elsewhere, in the roster's order); else the roster's order. Deterministic: ties go
##   to the roster's order.
## * His charm: the recipe whose `helps_against` names him ("Frost Charm: Frost hurts less."). It is made at any
##   forge from common materials that wanderers leave every time they are killed (a wander entry's `farm` map,
##   WanderDirector.set_farm_loot), in places open before he is hunted (his roster `hunt_stage`).
## * The groups of the forge's Make tab: the next titan first, then every other titan not yet beaten in the roster's
##   order - each with his charm first and then what is made from his parts (a recipe whose materials his loot or
##   his remains give) -, then the plain gear (hide, iron), and last the beaten titans.
## * Where a material is found (sources_of): the wanderers that leave it (repeatable), a fallen titan's remains
##   (repeatable: TitanSalvage), the titan himself (once), the chests and caches (once).
## * The pin: one recipe (the flag PIN_FLAG, saved with the world's flags) whose missing materials the quest tracker
##   shows in place of the side quest (pin_lines()).
## Pure reads of GameData and WorldState; nothing here changes the world but pin() / unpin().

const PIN_FLAG := "craft.pin"
## What the forge's list calls a wanderer: definition -> plural, plain ("Trolls").
const NOUNS := {"enemy.wolf": "Wolves", "enemy.dire_wolf": "Dire wolves", "enemy.troll": "Trolls",
	"enemy.troll_whelp": "Trolls", "enemy.rimkin_giant": "Rimkin giants", "enemy.ogre": "Ogres",
	"enemy.rival_giant": "Rival giants"}
## Wanderers of a template whose members are plain soldiers: the template's own word ("Raiders").
const TEMPLATE_NOUNS := {"encounter.tpl_crownmarch_raider_band": "Raiders",
	"encounter.tpl_drowned_ruin_robbers": "Ruin robbers", "encounter.tpl_aldmere_remnants": "Deserters"}
const BASIC := ""
## The lead quests that name no titan in their data (a rumour, a watcher's tale): quest -> the titan they lead to.
const LEAD_QUESTS := {"quest.hearth_frost_lead": "titan.frostbound", "quest.harrok_lead": "titan.harrok",
	"quest.stormcaller_lead": "titan.stormcaller", "quest.cinder_lead": "titan.cinder",
	"quest.hollow_lead": "titan.hollow", "quest.worldbreaker_lead": "titan.worldbreaker"}
## next_pick's reasons.
const WHY_TRACKED := "tracked"
const WHY_QUEST := "quest"
const WHY_NEAR := "near"
const WHY_READY := "ready"
const WHY_ROSTER := "roster"


# --------------------------------------------------------------------------- the titans

static func roster() -> Array:
	return ExpansionState.roster()


static func titan(titan_id: String) -> Dictionary:
	for t: Dictionary in roster():
		if str(t.get("id", "")) == titan_id:
			return t
	return {}


static func titan_name(titan_id: String) -> String:
	return str(titan(titan_id).get("display_name", titan_id))


static func is_defeated(t: Dictionary) -> bool:
	var f := str(t.get("defeated_flag", ""))
	return f != "" and BreakableProp.flag_truthy(WorldState.get_flag(f, null))


## The titan the player is heading for now ({} once every one has fallen): next_pick(next_context()).titan.
static func next_titan() -> Dictionary:
	return next_pick(next_context()).titan


## What next_pick reads, from the game as it is now: {"tracked": the tracked quest, "active": the active quests in
## the tracker's order, "stages": quest -> its current stage, "stage": the giant's growth stage (0 = no giant),
## "level": the level he is on, "pos": where he stands (level space; Vector3.INF = no giant)}.
static func next_context() -> Dictionary:
	var ctx := {"tracked": "", "active": PackedStringArray(), "stages": {}, "stage": 0, "level": "", "pos": Vector3.INF}
	ctx.tracked = Quests.tracked_id()
	ctx.active = Quests.active_quest_ids()
	for id: String in ctx.active:
		ctx.stages[id] = Quests.stage_of(id)
	if ctx.active.has(TitanHunt.ID):   # HUNT1: the hunt's "stage" is the titan it points at
		ctx.stages[TitanHunt.ID] = str(Quests.hunt_objective().get("titan", ""))
	var p := GameSession.player()
	if p != null and is_instance_valid(p) and p.is_inside_tree():
		ctx.stage = p.current_growth_stage()
		ctx.level = GameSession.current_level_id()
		var root := p.get_tree().get_first_node_in_group(LevelRoot.GROUP) as Node3D
		ctx.pos = p.global_position - (root.global_position if root != null and root.is_inside_tree() else Vector3.ZERO)
	return ctx


## The next titan for context `ctx` (next_context's keys; any left out count as none) and why: {"titan": his roster
## entry ({} when every one has fallen), "why": WHY_TRACKED | WHY_QUEST | WHY_NEAR | WHY_READY | WHY_ROSTER | ""}.
## Pure: GameData and the defeated flags only. A beaten titan is never next.
static func next_pick(ctx: Dictionary) -> Dictionary:
	var open: Array = roster().filter(func(t: Dictionary) -> bool: return not is_defeated(t))
	if open.is_empty():
		return {"titan": {}, "why": ""}
	var stages: Dictionary = ctx.get("stages", {})
	var tracked := str(ctx.get("tracked", ""))
	if tracked != "":
		var t := _first_open(quest_titans(tracked, str(stages.get(tracked, ""))), open)
		if not t.is_empty():
			return {"titan": t, "why": WHY_TRACKED}
	for q: Variant in ctx.get("active", PackedStringArray()):
		var t := _first_open(quest_titans(str(q), str(stages.get(str(q), ""))), open)
		if not t.is_empty():
			return {"titan": t, "why": WHY_QUEST}
	var stage := int(ctx.get("stage", 0))
	if stage > 0:
		var ready: Array = open.filter(func(t: Dictionary) -> bool: return int(t.get("hunt_stage", 99)) <= stage)
		var pos: Variant = ctx.get("pos", Vector3.INF)
		var level := str(ctx.get("level", ""))
		var best: Dictionary = {}
		var best_d := INF
		if typeof(pos) == TYPE_VECTOR3 and (pos as Vector3).is_finite() and level != "":
			for t: Dictionary in ready:
				var s := TitanSalvage.site(t)
				if s.is_empty() or str(s.level) != level:
					continue
				var at: Vector3 = s.at
				var d := Vector2(at.x - (pos as Vector3).x, at.z - (pos as Vector3).z).length()
				if d < best_d:
					best_d = d
					best = t
		if not best.is_empty():
			return {"titan": best, "why": WHY_NEAR}
		if not ready.is_empty():
			return {"titan": ready[0], "why": WHY_READY}
	return {"titan": open[0], "why": WHY_ROSTER}


static func _first_open(ids: PackedStringArray, open: Array) -> Dictionary:
	for t: Dictionary in open:
		if ids.has(str(t.id)):
			return t
	return {}


## The titans quest `quest_id` heads for from stage `stage_id` on (its first stage when "" or unknown), in the
## roster's order: those whose defeated or outcome flag, boss id or lair (sighted_poi) that stage or a later one
## names, and the titan of a lead quest (LEAD_QUESTS).
static func quest_titans(quest_id: String, stage_id := "") -> PackedStringArray:
	var out := PackedStringArray()
	if quest_id == TitanHunt.ID:   # HUNT1: the titan hunt heads for the titan it points at
		if stage_id != "":
			out.append(stage_id)
		return out
	var rec := GameData.get_record(quest_id)
	var stages: Array = rec.get("stages", []) if typeof(rec.get("stages")) == TYPE_ARRAY else []
	var from := 0
	for i in stages.size():
		if typeof(stages[i]) == TYPE_DICTIONARY and str(stages[i].get("id", "")) == stage_id:
			from = i
	var text := JSON.stringify(stages.slice(from))
	for t: Dictionary in roster():
		var refs: Array = [str(t.get("defeated_flag", "")), str(t.get("outcome_flag", "")),
			str(t.get("sighted_poi", ""))]
		refs.append_array(t.get("boss_ids", []))
		var named := str(LEAD_QUESTS.get(quest_id, "")) == str(t.id)
		for r: Variant in refs:
			if str(r) != "" and text.contains('"%s"' % str(r)):
				named = true
		if named:
			out.append(str(t.id))
	return out


## The recipes made against titan `titan_id` (their `helps_against`), in their order.
static func charms_for(titan_id: String) -> PackedStringArray:
	var rows: Array = []
	for rec: Dictionary in GameData.records_of_type("recipe"):
		if str(rec.get("helps_against", "")) == titan_id:
			rows.append([int(rec.get("order", 500)), str(rec.id)])
	rows.sort()
	var out := PackedStringArray()
	for r: Array in rows:
		out.append(str(r[1]))
	return out


## "Frost Charm: Frost hurts less." for every charm against `titan_id`, joined.
static func helps_text(titan_id: String) -> String:
	var parts := PackedStringArray()
	for rid: String in charms_for(titan_id):
		parts.append("%s - %s" % [made_name(rid), plain_of(rid)])
	return "; ".join(parts)


static func plain_of(recipe_id: String) -> String:
	return str(GameData.get_record(recipe_id).get("plain", ""))


static func made_name(recipe_id: String) -> String:
	var makes := str(GameData.get_record(recipe_id).get("makes", ""))
	return str(GameData.get_record(makes).get("display_name", makes))


## The titan a recipe belongs to on the Make tab: the one it helps against, else the one whose fall unlocks it (its
## requires_flag is his defeated flag), else the one whose parts make it (his loot table or his remains give one of its
## materials), else BASIC ("").
static func group_of(recipe_id: String) -> String:
	var rec := GameData.get_record(recipe_id)
	var h := str(rec.get("helps_against", ""))
	if h != "":
		return h
	var flag := str(rec.get("requires_flag", ""))
	for t: Dictionary in roster():
		if flag != "" and str(t.get("defeated_flag", "")) == flag:
			return str(t.id)
	for t: Dictionary in roster():
		var parts := titan_items(t)
		for c: Variant in rec.get("cost", []):
			if typeof(c) == TYPE_DICTIONARY and parts.has(str(c.get("item", ""))):
				return str(t.id)
	return BASIC


## The items titan `t` leaves: his loot table's guaranteed ones and his remains'.
static func titan_items(t: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for g: Variant in GameData.get_record(str(t.get("loot_table", ""))).get("guaranteed", []):
		if typeof(g) == TYPE_DICTIONARY and not out.has(str(g.get("item", ""))):
			out.append(str(g.get("item", "")))
	for g: Variant in t.get("salvage", []):
		if typeof(g) == TYPE_DICTIONARY and not out.has(str(g.get("item", ""))):
			out.append(str(g.get("item", "")))
	return out


## The Make tab's groups: [{"titan": id ("" = the plain gear), "name", "next": bool, "defeated": bool, "charms":
## [recipe ids], "parts": [recipe ids]}] - the next titan first, the others not yet beaten in the roster's order, the
## plain gear, then the beaten titans in the roster's order.
## `recipe_ids` limits them (every recipe when empty); a group with nothing in it is left out.
static func groups(recipe_ids: PackedStringArray = PackedStringArray()) -> Array:
	var rows: Array = []
	for rec: Dictionary in GameData.records_of_type("recipe"):
		if recipe_ids.is_empty() or recipe_ids.has(str(rec.id)):
			rows.append([int(rec.get("order", 500)), str(rec.id)])
	rows.sort()
	var by: Dictionary = {}
	for r: Array in rows:
		var rid := str(r[1])
		var g := group_of(rid)
		if not by.has(g):
			by[g] = {"charms": [], "parts": []}
		(by[g].charms if str(GameData.get_record(rid).get("helps_against", "")) != "" else by[g].parts).append(rid)
	var next := str(next_titan().get("id", ""))
	var order: Array = []
	if next != "":
		order.append(next)
	for t: Dictionary in roster():
		if str(t.id) != next and not is_defeated(t):
			order.append(str(t.id))
	order.append(BASIC)
	for t: Dictionary in roster():
		if is_defeated(t):
			order.append(str(t.id))
	var out: Array = []
	for g: String in order:
		if not by.has(g):
			continue
		var t := titan(g)
		out.append({"titan": g, "name": "Plain gear" if g == BASIC else str(t.get("display_name", g)),
			"next": g != BASIC and g == next, "defeated": g != BASIC and is_defeated(t),
			"charms": by[g].charms, "parts": by[g].parts})
	return out


# --------------------------------------------------------------------------- where materials are found

## Every place item `item_id` comes from: [{"kind": wander | salvage | titan | cache, "text", "repeat": bool,
## "stage": the growth stage it is first met at (0 = any), "region": region id or "", "titan": titan id or ""}] -
## repeatable ones first. Worked out from the records only, so kept per item until the data changes (GameData.revision):
## the tracker asks every frame while a recipe is pinned. A copy: the caller may change it.
static func sources_of(item_id: String) -> Array:
	if _sources_revision != GameData.revision:
		_sources.clear()
		_sources_revision = GameData.revision
	if not _sources.has(item_id):
		_sources[item_id] = _find_sources(item_id)
	return (_sources[item_id] as Array).duplicate(true)


## sources_of's memo: item id -> its sources, for GameData.revision _sources_revision.
static var _sources := {}
static var _sources_revision := -1


static func _find_sources(item_id: String) -> Array:
	var out: Array = []
	var seen := {}
	for table: Dictionary in GameData.records_of_type("wander_table"):
		var region := str(table.get("region", ""))
		for entry: Variant in table.get("entries", []):
			if typeof(entry) != TYPE_DICTIONARY or typeof(entry.get("farm")) != TYPE_DICTIONARY:
				continue
			for def: Variant in entry.farm:
				if not table_gives(str(entry.farm[def]), item_id):
					continue
				var noun := str(NOUNS.get(str(def), TEMPLATE_NOUNS.get(str(entry.get("template", "")), "Wanderers")))
				var text := "%s %s" % [noun, region_phrase(region)]
				var stage := int(entry.get("min_stage", 0))
				if seen.has(text):
					var k: Dictionary = seen[text]
					k.stage = mini(int(k.stage), stage)
					continue
				var s := {"kind": "wander", "text": text, "repeat": true, "stage": stage, "region": region, "titan": ""}
				seen[text] = s
				out.append(s)
	for t: Dictionary in roster():
		for g: Variant in t.get("salvage", []):
			if typeof(g) == TYPE_DICTIONARY and str(g.get("item", "")) == item_id:
				out.append({"kind": "salvage", "text": "%s's remains, once he has fallen" % str(t.get("display_name", "")),
					"repeat": true, "stage": int(t.get("hunt_stage", 0)), "region": "",
					"titan": str(t.id)})
		if table_gives(str(t.get("loot_table", "")), item_id):
			out.append({"kind": "titan", "text": "%s, once" % str(t.get("display_name", "")), "repeat": false,
				"stage": int(t.get("hunt_stage", 0)), "region": "", "titan": str(t.id)})
	var cache := false
	for rec: Dictionary in GameData.records_of_type("loot_table"):
		var lid := str(rec.id)
		if lid.begins_with("loot.cache_") or lid.begins_with("loot.crate_") or lid == "loot.beacon_cache" \
				or lid == "loot.oath_reward" or lid == "loot.titan_bones":
			if table_gives(lid, item_id):
				cache = true
	if cache:
		out.append({"kind": "cache", "text": "Chests and caches, once each", "repeat": false, "stage": 0, "region": "",
			"titan": ""})
	return out


## True when loot table `table_id` can give `item_id` (guaranteed or rolled).
static func table_gives(table_id: String, item_id: String) -> bool:
	var rec := GameData.get_record(table_id)
	for list: String in ["guaranteed", "entries"]:
		for e: Variant in rec.get(list, []):
			if typeof(e) == TYPE_DICTIONARY and str(e.get("item", "")) == item_id:
				return true
	return false


## "in the Greywood", "on the Drowned Steps".
static func region_phrase(region_id: String) -> String:
	var n := str(GameData.get_record(region_id).get("display_name", ""))
	if n == "":
		return ""
	if n.begins_with("The "):
		n = "the " + n.substr(4)
	return ("on " if n.ends_with("Steps") else "in ") + n


## The repeatable sources of `item_id` (sources_of's "repeat" ones).
static func repeatable_sources(item_id: String) -> Array:
	return sources_of(item_id).filter(func(s: Dictionary) -> bool: return bool(s.repeat))


## The line the forge shows under a material: its first two repeatable sources, else its one-off one.
static func found_text(item_id: String) -> String:
	var all := sources_of(item_id)
	var texts := PackedStringArray()
	for s: Dictionary in all:
		if bool(s.repeat) and texts.size() < 2:
			texts.append(str(s.text))
	if texts.is_empty() and not all.is_empty():
		texts.append(str(all[0].text))
	return ", ".join(texts) if not texts.is_empty() else "Nowhere yet"


# --------------------------------------------------------------------------- have / need

## A recipe's materials against what the giant carries: [{"item", "name", "have", "need", "ok", "found"}].
static func needs(recipe_id: String) -> Array:
	var out: Array = []
	for c: Variant in GameData.get_record(recipe_id).get("cost", []):
		if typeof(c) != TYPE_DICTIONARY:
			continue
		var item := str(c.get("item", ""))
		var have := WorldState.count_of(item)
		var need := int(c.get("count", 1))
		out.append({"item": item, "name": str(GameData.get_record(item).get("display_name", item)), "have": have,
			"need": need, "ok": have >= need, "found": found_text(item)})
	return out


## The materials still short: needs() rows that are not ok.
static func missing(recipe_id: String) -> Array:
	return needs(recipe_id).filter(func(n: Dictionary) -> bool: return not bool(n.ok))


# --------------------------------------------------------------------------- the pin

static func pinned() -> String:
	var v: Variant = WorldState.get_flag(PIN_FLAG, "")
	return str(v) if typeof(v) == TYPE_STRING and GameData.has_record(str(v)) else ""


static func pin(recipe_id: String) -> void:
	if GameData.has_record(recipe_id):
		WorldState.set_flag(PIN_FLAG, recipe_id)


static func unpin() -> void:
	WorldState.set_flag(PIN_FLAG, "")


## The tracker's lines for the pinned recipe ({} when nothing is pinned): {"title": "Make: Frost Charm", "text":
## "Still need 2 Rimestone (Rimkin giants in the Hoarfell, 640 m)...", "need": "Ready" or "2 of 3 things ready"}.
## `marks` (CraftMarks.material_marks, the HUD's): a material marked on this level names that place and how far it
## is ("here" inside it); one not marked names where the forge says it is found.
static func pin_lines(marks: Array = []) -> Dictionary:
	var rid := pinned()
	if rid == "":
		return {}
	var rows := needs(rid)
	var short := PackedStringArray()
	var ready := 0
	var at := {}
	for m: Dictionary in marks:
		at[str(m.get("item", ""))] = m
	for n: Dictionary in rows:
		if bool(n.ok):
			ready += 1
		elif at.has(str(n.item)):
			var m: Dictionary = at[str(n.item)]
			var far := CraftMarks.distance_text(float(m.distance))
			short.append("%d %s (%s%s)" % [int(n.need) - int(n.have), str(n.name), str(m.text),
				(", " + far) if far != "" else ""])
		else:
			short.append("%d %s (%s)" % [int(n.need) - int(n.have), str(n.name), str(n.found).get_slice(", ", 0)])
	var title := "Make: %s" % made_name(rid)
	if short.is_empty():
		return {"title": title, "text": "You have everything. Go to a forge and make it.", "need": "Ready"}
	return {"title": title, "text": "Still need " + "; ".join(short), "need": "%d of %d things ready" % [ready, rows.size()]}
