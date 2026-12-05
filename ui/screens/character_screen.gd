class_name CharacterScreen
extends RefCounted
## The Character rules (A4's Character menu, B1's Equipment tab, C4's Settlements): what the giant is, where he can
## grow, what he wears and what each piece does, the titans met and the materials held - pure builders over the live
## state. H1 (decision H1-1) folded the menu into the player screen (PlayerScreen: its Character, Titans and
## Settlements tabs, and the Inventory tab's slots and comparisons read these); the menu itself is gone, its key (C /
## pad Y) opens the player screen on its Character tab.

const GOLD := Color(1.0, 0.86, 0.45)
const FT_PER_M := 3.28084
## The approved story's stages beyond the six built (docs/DECISIONS.md section 2.7): [stage, height ft, level].
## C1: a stage with a growth profile is shown from it; only the rest (9 and 10 now) as these locked rows.
const BEYOND := [[7, 78, 13], [8, 96, 15], [9, 116, 17], [10, 140, 20]]
const BEYOND_TEXT := "Beyond the rim"
## The materials the titans leave, shown first in the Materials tab: A4's Stoneback three (kept for the tests that name
## them); B4: every titan of the roster's now (titan_materials: B2 and B3 left the King's and the Rootwarden's among
## "Other materials", without their words).
const TITAN_MATERIALS := ["item.stoneback_heart_stone", "item.stoneback_slab", "item.quarry_iron"]
const SLOT_NAMES := {"head": "Head", "shoulders": "Shoulders", "chest": "Chest", "arms": "Arms", "waist": "Waist",
	"legs": "Legs", "trinket": "Trinket"}
const NOT_YET := "not yet available"
## B1: an empty armour slot's row; a slot's own row (EQUIP_SLOT_W px) and its toggle's words.
const EMPTY_SLOT := "empty"
const SHOWN := "Shown"
const HIDDEN := "Hidden"
const TAKE_OFF := "Take off"
const STATE_TEXT := {"unseen": "Not yet seen", "sighted": "Sighted", "slain": "Slain"}
const WATCH_INTRO := "Watch the intro"
const WATCH_INTRO_BLOCKED := "Watch the intro (not in a fight)"

## The live giant beside the Giant tab only where a display draws it (headless runs and tests have none: the
## preview's model would load for nothing).
static func wants_preview() -> bool:
	return DisplayServer.get_name() != "headless"


## A5: whether the intro can be replayed from here at all: in play in the open world (not in the cutscene-only
## session, where the title's button plays it) with its record.
static func intro_place_ok() -> bool:
	return GameSession.level_id == GameSession.WORLD_LEVEL_ID and not GameSession.cinematic_only \
		and GameSession.current_level() is WorldRoot and not GameData.get_record(ExpansionState.INTRO_ID).is_empty()


## A5: why the intro cannot play now ("" when it can): only while a checkpoint could be taken (this menu aside).
static func intro_blocked() -> String:
	for b: String in GameSession.checkpoint_blockers():
		if b != "screen":
			return b
	return ""


## C4: the settlements the giant has found: its POI discovered, its tier above 0, or a project begun.
static func known_settlements() -> Array:
	var out: Array = []
	for r: Dictionary in SettlementRules.records():
		var st: Variant = (GameSession.expansion.get("settlements", {}) as Dictionary).get(str(r.poi))
		var begun := typeof(st) == TYPE_DICTIONARY and (int(st.get("level", 0)) > 0 or not (st.get("projects", {}) as Dictionary).is_empty())
		var found := QuestConditions.truthy(WorldState.get_flag(Discovery.discovered_flag(str(r.poi)))) \
			if str(r.get("level", "")) == "level.world" else false   # (the Valley's: once its first tier has come)
		if begun or found or SettlementRules.tier_from_flags(r, WorldState.flags) > 0:
			out.append(r)
	return out


static func _equipment() -> Dictionary:
	var eq: Variant = GameSession.expansion.get("equipment")
	if typeof(eq) != TYPE_DICTIONARY:
		GameSession.expansion["equipment"] = Armour.empty()
	for k: String in ["slots", "pieces", "hidden"]:
		if typeof((GameSession.expansion.equipment as Dictionary).get(k)) != TYPE_DICTIONARY:
			GameSession.expansion.equipment[k] = Armour.empty()[k]
	return GameSession.expansion.equipment


# --------------------------------------------------------------------------- content (static: tests read it)

## {"level", "xp_text", "stage", "stage_name", "height_m", "height_ft"} of the giant (the player, else the
## session's character).
static func giant_info(p: GiantPlayer) -> Dictionary:
	var level := int(GameSession.character.get("level", 1))
	var xp_text := ""
	var stage := int(GameSession.character.get("growth_stage", 1))
	if p != null and is_instance_valid(p) and p.progression != null:
		level = int(p.progression.level)
		stage = int(p.growth.stage()) if p.growth != null else int(p.profile.get("stage", stage))
		if p.progression.at_level_cap():
			xp_text = "the highest level"
		else:
			xp_text = "XP %d / %d to level %d" % [p.progression.xp_into_level(), p.progression.xp_needed(), level + 1]
	var prof := TitanDuel.profile(stage)
	var h := float(prof.get("height_m", 3.66))
	return {"level": level, "xp_text": xp_text, "stage": stage,
		"stage_name": str(prof.get("display_name", "")).get_slice(" (", 0), "height_m": h,
		"height_ft": int(round(h * FT_PER_M))}


## The growth track, stages 1-10: [{"stage", "height_ft", "level", "state": reached | next | later | beyond,
## "text"}]. Stages 1-6 come from the growth profiles (their heights and required levels); the next stage says
## what it needs - the level, and the shrines that grow a giant to it with their conditions; 7-10 are BEYOND.
static func growth_track(p: GiantPlayer) -> Array:
	var info := giant_info(p)
	var stage := int(info.stage)
	var level := int(info.level)
	var out: Array = []
	var built := 0   # C1: every stage with a growth profile (1-8, D3: 1-9), not six
	for rec: Dictionary in GameData.records_of_type("growth_profile"):
		built = maxi(built, int(rec.get("stage", 0)))
	for s in range(1, built + 1):
		var prof := TitanDuel.profile(s)
		if prof.is_empty():
			continue
		var need := int(prof.get("required_level", 1))
		var row := {"stage": s, "height_ft": int(round(float(prof.get("height_m", 0.0)) * FT_PER_M)), "level": need,
			"state": "reached" if s <= stage else ("next" if s == stage + 1 else "later"), "text": "",
			"natural": NaturalAbilities.track_note(s)}   # N1: what the giant can simply do from this size
		if s <= stage:
			row.text = "reached" if s < stage else "you are here"
		elif s == stage + 1:
			row.text = "next: " + needs_text(s, level, need)
		else:
			row.text = "later"
			var req: Variant = prof.get("growth_requirement")   # C1: what a later stage asks, told plainly
			if typeof(req) == TYPE_DICTIONARY and str((req as Dictionary).get("track_text", "")) != "":
				row.text = "later: " + str(req.track_text)
		out.append(row)
	for b: Array in BEYOND:
		if int(b[0]) <= built:
			continue
		out.append({"stage": int(b[0]), "height_ft": int(b[1]), "level": int(b[2]), "state": "beyond",
			"text": "%s (locked)" % BEYOND_TEXT})
	return out


## What growing to `stage` needs at `level`: the required level, and where (the shrines whose max_stage is that
## stage, with the first of their conditions' texts).
static func needs_text(stage: int, level: int, need: int) -> String:
	var parts := PackedStringArray()
	parts.append("level %d (you are %d)" % [need, level] if level < need else "level %d (met)" % need)
	var names := PackedStringArray()
	var cond := ""
	for rec: Dictionary in GameData.records_of_type("shrine"):
		if str(rec.id) == "shrine.sandbox" or not bool(rec.get("allows_growth", false)) \
				or int(rec.get("max_stage", 0)) != stage:
			continue
		names.append(str(rec.get("display_name", rec.id)))
		var texts: Variant = rec.get("growth_conditions_text", [])
		if cond == "" and typeof(texts) == TYPE_ARRAY and not (texts as Array).is_empty():
			cond = str(texts[0])
	names.sort()
	# C1: a stage's own requirement (its profile's growth_requirement) says where and what in its track_text
	var req: Variant = TitanDuel.profile(stage).get("growth_requirement")
	if typeof(req) == TYPE_DICTIONARY and str((req as Dictionary).get("track_text", "")) != "":
		# D3: and whether it is met yet (the stage is open to the giant once its titan has fallen)
		var met := bool(PlayerGrowth.requirement_gate(TitanDuel.profile(stage), Quests.condition_context()).ok)
		parts.append(str(req.track_text) + (" (done)" if met else ""))
		return "; ".join(parts)
	if not names.is_empty():
		parts.append("grow at " + " or ".join(names))
	if cond != "":
		parts.append(cond.left(1).to_lower() + cond.substr(1).trim_suffix("."))
	return "; ".join(parts)


## The Attributes tab's lines (read-only: where to change them last).
static func attribute_lines(p: GiantPlayer) -> PackedStringArray:
	var out := PackedStringArray()
	if p == null or not is_instance_valid(p) or p.progression == null:
		out.append("No giant in play.")
		return out
	var attrs: Dictionary = p.progression.attributes()
	for key: String in Progression.ATTRIBUTE_KEYS:
		var info: Array = Progression.ATTRIBUTE_INFO.get(key, [key.capitalize(), ""])
		out.append("%s %d   %s" % [str(info[0]), int(attrs.get(key, 0)), str(info[1])])
	out.append("Unspent attribute points: %d" % int(p.progression.unspent_attribute_points))
	out.append(p.progression.ancestry_line())
	out.append(p.progression.talent_line())
	out.append("Spend attribute points here or at a shrine; talents and the ancestry are chosen at a shrine.")
	return out


## {"weapon": [lines], "slots": [{"slot", "name", "item", "text", "hidden"}]}: the weapon in hand and its numbers, and
## the seven armour slots (B1: what each wears - its name with its tier, and its perk - or EMPTY_SLOT).
static func equipment_rows(p: GiantPlayer) -> Dictionary:
	var weapon := PackedStringArray()
	if p != null and is_instance_valid(p) and p.equipment != null:
		var id := str(p.equipment.weapon_id())
		var rec := GameData.get_record(id)
		weapon.append("%s%s" % [p.equipment.weapon_name(id), "  (too small for you now)" if p.equipment.is_too_small() else ""])
		weapon.append("Damage x%.2f    Length %.1f m (x%.1f at your size)    Fits up to stage %d" % [
			float(rec.get("damage_multiplier", 1.0)), float(rec.get("length_m", 0.0)), p.equipment.effective_weapon_scale(),
			int(rec.get("fit_max_stage", 6))])
		var light := GameData.get_action(str(p.controller.loadout.get("light", "")))
		var heavy := GameData.get_action(str(p.controller.loadout.get("heavy", "")))
		if light != null and heavy != null:
			weapon.append("Light: %s (power %d)    Heavy: %s (power %d)" % [light.display_name, int(light.power),
				heavy.display_name, int(heavy.power)])
		var perk: Variant = rec.get("perk", {})
		if typeof(perk) == TYPE_DICTIONARY and str(perk.get("text", "")) != "":
			weapon.append("Perk: " + str(perk.text))
	else:
		weapon.append("No weapon in hand.")
	var slots: Array = []
	var eq: Dictionary = GameSession.expansion.get("equipment", {})
	var held: Dictionary = eq.get("slots", {})
	for s: String in ExpansionState.ARMOUR_SLOTS:
		var item := str(held.get(s, ""))
		var text := EMPTY_SLOT
		if item != "" and not Armour.piece(item).is_empty():
			text = Armour.piece_name(item, Armour.tier_of(eq, item))
			var pk := Armour.perk(Armour.perk_of(eq, item))
			if not pk.is_empty():
				text += " (%s)" % str(pk.get("display_name", ""))
		slots.append({"slot": s, "name": str(SLOT_NAMES.get(s, s.capitalize())), "item": item, "text": text,
			"hidden": Armour.is_hidden(eq, s)})
	return {"weapon": weapon, "slots": slots}


## B1: the weapon in hand on one line (the Equipment tab): its name, damage, fit, heavy and perk.
static func weapon_summary(p: GiantPlayer) -> String:
	if p == null or not is_instance_valid(p) or p.equipment == null:
		return "No weapon in hand."
	var id := str(p.equipment.weapon_id())
	var rec := GameData.get_record(id)
	var parts := PackedStringArray()
	parts.append("%s%s" % [p.equipment.weapon_name(id), " (too small for you now)" if p.equipment.is_too_small() else ""])
	parts.append("damage x%.2f, fits up to stage %d" % [float(rec.get("damage_multiplier", 1.0)), int(rec.get("fit_max_stage", 6))])
	var heavy := GameData.get_action(str(p.controller.loadout.get("heavy", "")))
	if heavy != null:
		parts.append("heavy: %s" % heavy.display_name)
	var perk: Variant = rec.get("perk", {})
	if typeof(perk) == TYPE_DICTIONARY and str(perk.get("text", "")) != "":
		parts.append(str(perk.text))
	return " - ".join(parts)


## B1: the options of armour slot `slot`: [{"id", "label", "current"}] - each piece owned for it (its name with its
## tier; the one worn current) and, when it wears one, Take off ("-").
static func slot_options(slot: String) -> Array:
	var eq: Dictionary = GameSession.expansion.get("equipment", {})
	var worn := str((eq.get("slots", {}) as Dictionary).get(slot, ""))
	var out: Array = []
	for id: Variant in Armour.pieces_for_slot(slot):
		if Armour.owns(eq, str(id)):
			out.append({"id": str(id), "label": Armour.piece_name(str(id), Armour.tier_of(eq, str(id))),
				"current": str(id) == worn})
	if worn != "":
		out.append({"id": "-", "label": TAKE_OFF, "current": false})
	return out


## B1: what putting on `id` in `slot` (or "-": taking the slot's piece off; "": nothing) does to the giant's numbers:
## "Armour 16 -> 28 (blows 14% -> 22% lighter): better" ... the set bonuses it would make or break, and the piece's own
## words and perk.
static func compare_lines(p: GiantPlayer, slot: String, id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var eq: Dictionary = (GameSession.expansion.get("equipment", {}) as Dictionary).duplicate(true)
	if eq.is_empty():
		eq = Armour.empty()
	var base: Dictionary = p.progression.base_passives() if p != null and is_instance_valid(p) and p.progression != null else {}
	var before := Armour.stats(eq, base)
	if id == "":
		out.append("Armour %d: blows %d%% lighter    Poise +%d" % [roundi(before.armour), roundi(before.less_pct),
			roundi(before.poise)])
		out.append("Stamina recovery x%.2f    Weight %s" % [before.stamina_regen, _num(before.weight)])
		return out
	var after_eq := eq.duplicate(true)
	if id == "-":
		Armour.unequip(after_eq, slot)
	else:
		Armour.equip(after_eq, id)
		var rec := Armour.piece(id)
		out.append("%s - %s, tier %d" % [str(rec.get("display_name", id)),
			str(Armour.set_record(str(rec.get("set", ""))).get("display_name", "")), maxi(1, Armour.tier_of(eq, id))])
		var pk := Armour.perk(Armour.perk_of(eq, id))
		if not pk.is_empty():
			out.append("Perk: %s - %s" % [str(pk.get("display_name", "")), str(pk.get("text", ""))])
	var after := Armour.stats(after_eq, base)
	var armour_line := "Armour %d -> %d (blows %d%% -> %d%% lighter)" % [roundi(before.armour), roundi(after.armour),
		roundi(before.less_pct), roundi(after.less_pct)]
	if roundi(before.armour) != roundi(after.armour):
		armour_line += ": better" if after.armour > before.armour else ": worse"
	out.append(armour_line)
	# the rest two to a line (each with its own better / worse)
	var more := PackedStringArray()
	for spec: Array in [["Poise", before.poise, after.poise, "+%d", true],
			["Weight", before.weight, after.weight, "%.1f", false],
			["Stamina recovery", before.stamina_regen, after.stamina_regen, "x%.2f", true],
			["Stamina costs", before.stamina_cost, after.stamina_cost, "x%.2f", false],
			["Movement", before.move, after.move, "x%.2f", true], ["Health", before.health, after.health, "+%d", true]]:
		if not is_equal_approx(float(spec[1]), float(spec[2])) or spec[0] == "Poise" or spec[0] == "Weight":
			more.append(_cmp(str(spec[0]), float(spec[1]), float(spec[2]), str(spec[3]), bool(spec[4])))
	for k in range(0, more.size(), 2):
		out.append("    ".join(more.slice(k, k + 2)))
	var types := {}
	for t: Variant in before.resist:
		types[t] = true
	for t: Variant in after.resist:
		types[t] = true
	for t: Variant in types:
		var b := float((before.resist as Dictionary).get(t, 0.0)) * 100.0
		var a := float((after.resist as Dictionary).get(t, 0.0)) * 100.0
		if roundi(a) != roundi(b):
			out.append(_cmp("%s resistance" % str(t).capitalize(), b, a, "%d%%", true))
	var was := {}
	for b: Dictionary in Armour.bonuses(eq):
		if bool(b.active):
			was[str(b.set) + str(b.pieces)] = true
	for b: Dictionary in Armour.bonuses(after_eq):
		var k := str(b.set) + str(b.pieces)
		if not bool(b.active):
			continue
		if not was.has(k):
			out.append("Completes %s (%d pieces): %s - better" % [str(b.name), int(b.pieces), str(b.text)])
		was.erase(k)
	for k: Variant in was:
		out.append("Breaks a set bonus - worse")
	return out


static func _cmp(label: String, a: float, b: float, fmt: String, higher_better: bool) -> String:
	var line := "%s %s -> %s" % [label, fmt % a, fmt % b]
	if is_equal_approx(a, b):
		return line
	return line + (": better" if (b > a) == higher_better else ": worse")


static func _num(v: float) -> String:
	return ("%d" % roundi(v)) if is_equal_approx(v, roundf(v)) else ("%.1f" % v)


## B1: the worn armour's set bonuses and totals ("(none)" lines when nothing is worn).
static func worn_lines(p: GiantPlayer) -> PackedStringArray:
	var out := PackedStringArray()
	var eq: Dictionary = GameSession.expansion.get("equipment", {})
	if Armour.worn(eq).is_empty():
		out.append("(No armour worn: a forge makes it from iron, wolf hide and the titans' stone.)")
		return out
	var next_shown := {}
	var next := PackedStringArray()
	for b: Dictionary in Armour.bonuses(eq):
		if not bool(b.active):
			if next_shown.has(str(b.set)):
				continue
			next_shown[str(b.set)] = true
			next.append("%s, %d pieces (%d worn) - %s" % [str(b.set_name), int(b.pieces), int(b.worn), str(b.name)])
		else:
			out.append("%s, %d pieces - %s: %s" % [str(b.set_name), int(b.pieces), str(b.name), str(b.text)])
	if not next.is_empty():
		out.append("Not yet: " + "; ".join(next))
	var base: Dictionary = p.progression.base_passives() if p != null and is_instance_valid(p) and p.progression != null else {}
	var st := Armour.stats(eq, base)
	out.append("In all: armour %d (blows %d%% lighter), poise +%d, stamina recovery x%.2f, weight %s" % [
		roundi(st.armour), roundi(st.less_pct), roundi(st.poise), st.stamina_regen, _num(st.weight)])
	return out


## B1: puts on armour piece `id` in `slot` ("-": takes the slot's piece off) for the giant `p`, when it is out of
## combat: {"ok", "message"}. Events.armour_changed; the giant's passives and look follow (Armour.refresh_player).
static func apply_option(p: GiantPlayer, slot: String, id: String) -> Dictionary:
	var blocked := Armour.change_blocked()
	if blocked != "":
		return {"ok": false, "message": blocked}
	var eq := _equipment()
	if id == "-":
		var old := str(eq.slots.get(slot, ""))
		if not Armour.unequip(eq, slot):
			return {"ok": false, "message": "Nothing to take off."}
		Armour.refresh_player(p)
		Events.armour_changed.emit(Sim.tick, "unequipped", old)
		return {"ok": true, "message": "Taken off: %s." % Armour.display_name(old)}
	if not Armour.equip(eq, id):
		return {"ok": false, "message": "You do not have it."}
	Armour.refresh_player(p)
	Events.armour_changed.emit(Sim.tick, "equipped", id)
	return {"ok": true, "message": "Put on: %s." % Armour.display_name(id)}


## The Titans tab: one row a roster titan, in the story's order - {"id", "known", "state", "text", "name"}. Stoneback (the
## act's titan the hamlet warns of) always by name with his state; a titan with no record yet (the later ones)
## "???" (known false): nothing of it named.
static func titan_rows(state: Dictionary) -> Array:
	var out: Array = []
	var titans: Dictionary = state.get("titans", {})
	for t: Dictionary in ExpansionState.roster():
		var id := str(t.get("id", ""))
		var rec: Dictionary = titans.get(id, ExpansionState.titan_defaults())
		var playable := str(t.get("enemy", "")) != ""
		var st := str(rec.get("state", ExpansionState.STATE_UNSEEN))
		if not playable and st == ExpansionState.STATE_UNSEEN:
			out.append({"id": id, "known": false, "state": st, "text": "???", "name": "???"})
			continue
		var name := str(t.get("display_name", id))
		var epithet := str(t.get("epithet", ""))
		var text := "%s%s  -  %s" % [name, ", " + epithet if epithet != "" else "", str(STATE_TEXT.get(st, st))]
		if st == ExpansionState.STATE_UNSEEN and str(t.get("where", "")) != "":
			text += "; said to hold %s" % str(t.where)
		var plates := int(rec.get("plates_broken_best", 0))
		if plates > 0:
			text += "    Most plates broken in a fight: %d" % plates
		if st == ExpansionState.STATE_SLAIN:
			text += "    Kills: %d" % maxi(1, int(rec.get("kills", 1)))
			var drops := PackedStringArray()
			for d: Variant in rec.get("drops", []):
				if typeof(d) == TYPE_DICTIONARY:
					drops.append("%s x%d" % [str(GameData.get_record(str(d.item)).get("display_name", d.item)), int(d.count)])
			if not drops.is_empty():
				text += "    Dropped: " + ", ".join(drops)
		out.append({"id": id, "known": true, "state": st, "text": text, "name": name})
	return out


## An item's description as the player reads it: the record's first sentence, without its package tag ("A2: ").
static func material_text(rec: Dictionary) -> String:
	var d := str(rec.get("description", ""))
	var colon := d.find(": ")
	if colon >= 0 and colon <= 4:
		d = d.substr(colon + 2)
	d = d.get_slice(". ", 0).trim_suffix(".")
	return d.left(1).to_upper() + d.substr(1) + "." if d != "" else ""


## B4: the titans' materials in the roster's order - each signature titan's loot table (its guaranteed drops) and his
## plates' own loot, the materials only (category "material", or worked by a recipe) and only those no other loot table
## gives (an iron ingot or wood scrap is anyone's).
static func titan_materials() -> PackedStringArray:
	var own_tables := {}
	for t: Dictionary in ExpansionState.roster():
		own_tables[str(t.get("loot_table", ""))] = true
	var common := {}
	for rec: Dictionary in GameData.records_of_type("loot_table"):
		if own_tables.has(str(rec.get("id", ""))):
			continue
		for list: String in ["guaranteed", "entries"]:
			for e: Variant in rec.get(list, []):
				if typeof(e) == TYPE_DICTIONARY:
					common[str(e.get("item", ""))] = true
	var worked := {}   # (an item a recipe works counts as a material whatever its category: his heart-stone)
	for rec: Dictionary in GameData.records_of_type("recipe"):
		for c: Variant in rec.get("cost", []):
			if typeof(c) == TYPE_DICTIONARY:
				worked[str(c.get("item", ""))] = true
	var out := PackedStringArray()
	for t: Dictionary in ExpansionState.roster():
		var ids: Array = []
		for g: Variant in GameData.get_record(str(t.get("loot_table", ""))).get("guaranteed", []):
			if typeof(g) == TYPE_DICTIONARY:
				ids.append(str(g.get("item", "")))
		for pl: Variant in GameData.get_record(str(t.get("enemy", ""))).get("plates", []):
			if typeof(pl) == TYPE_DICTIONARY:
				for l: Variant in pl.get("loot", []):
					if typeof(l) == TYPE_DICTIONARY:
						ids.append(str(l.get("item", "")))
		for id: String in ids:
			var rec := GameData.get_record(id)
			if id == "" or out.has(id) or common.has(id) or (str(rec.get("category", "")) != "material"
					and not worked.has(id)):
				continue
			out.append(id)
	return out


## The Materials tab: {"titan": [{"id", "name", "count", "text"}], "other": [...]} from the inventory (WorldState),
## the titans' materials first (titan_materials' order), then every other item of category material by name.
static func material_rows() -> Dictionary:
	var titan: Array = []
	var other: Array = []
	var titan_ids := titan_materials()
	for id: String in titan_ids:
		var n := WorldState.count_of(id)
		if n > 0:
			var rec := GameData.get_record(id)
			titan.append({"id": id, "name": str(rec.get("display_name", id)), "count": n,
				"text": material_text(rec)})
	var names: Array = []
	for id: Variant in WorldState.inventory:
		var sid := str(id)
		var rec := GameData.get_record(sid)
		if titan_ids.has(sid) or str(rec.get("category", "material")) != "material" or WorldState.count_of(sid) <= 0:
			continue
		names.append([str(rec.get("display_name", sid)), sid])
	names.sort()
	for pair: Array in names:
		other.append({"id": str(pair[1]), "name": str(pair[0]), "count": WorldState.count_of(str(pair[1])), "text": ""})
	return {"titan": titan, "other": other}
