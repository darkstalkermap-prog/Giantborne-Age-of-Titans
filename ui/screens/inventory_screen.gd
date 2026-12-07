class_name InventoryScreen
extends RefCounted
## The bag's rules (P12; C3 rebuilt the inventory, decision C3-5): what the giant wears (worn_tiles: the seven armour
## slots and the weapon), what he carries (bag_entries: the weapons and armour not worn, then the trophies, quest
## things, keys and materials of WorldState.inventory), what came since the bag was last seen (fresh_ids, mark_seen:
## the "NEW" marks), what a slot can take (slot_choices) and when nothing may change (blocked_reason: in a fight).
## H1 (decision H1-1) moved the screen into the player screen's Inventory tab (InventoryPage); these stay its rules.

const COMBAT_MESSAGE := "Not during combat"
const LEFT_SLOTS := ["head", "shoulders", "chest", "arms"]
const RIGHT_SLOTS := ["weapon", "waist", "legs", "trinket"]
## The bag's order by kind.
const KIND_ORDER := ["weapon", "armour", "trophy", "quest", "key", "material"]
const KIND_NAMES := {"weapon": "Weapon", "armour": "Armour", "trophy": "Trophy", "quest": "Quest item", "key": "Key",
	"material": "Material"}

## What the bag held when it was last looked at (id -> count), for the "NEW" marks (this session; not saved).
static var _seen: Dictionary = {}


## A worn slot's name as the player reads it ("Head", ..., "Weapon"): Armour.SLOT_NAMES and the weapon's.
static func slot_name(slot: String) -> String:
	return "Weapon" if slot == "weapon" else str(Armour.SLOT_NAMES.get(slot, slot))
static var _seen_init := false

## Why nothing in the bag may change for `p` now ("" = it may): in combat (H1: the Inventory tab still shows it).
static func blocked_reason(p: GiantPlayer) -> String:
	if p != null and is_instance_valid(p) and p.entity != null and p.entity.combatant != null \
			and p.entity.combatant.pools.in_combat():
		return COMBAT_MESSAGE
	return ""


# --------------------------------------------------------------------------- the "new" marks

## The ids whose count grew since the bag was last looked at ({} the first time this session: nothing is marked).
static func fresh_ids() -> Dictionary:
	var out := {}
	if not _seen_init:
		return out
	for e: Dictionary in bag_entries(null):
		if int(e.count) > int(_seen.get(str(e.id), 0)):
			out[str(e.id)] = true
	return out


## What the bag holds now is seen (the marks clear the next time it opens).
static func mark_seen() -> void:
	_seen.clear()
	for e: Dictionary in bag_entries(null):
		_seen[str(e.id)] = int(e.count)
	_seen_init = true


## Tests: forget what was seen (as at the session's start); `seen_all` marks what the bag holds now as seen.
static func reset_seen(seen_all := false) -> void:
	_seen.clear()
	_seen_init = false
	if seen_all:
		mark_seen()


# --------------------------------------------------------------------------- content (static: tests read it)

## The worn slots: [{"slot", "id" ("" empty), "text"}] - the seven armour slots and the weapon.
static func worn_tiles(p: GiantPlayer) -> Array:
	var out: Array = []
	var eq: Dictionary = GameSession.expansion.get("equipment", {})
	var held: Dictionary = eq.get("slots", {})
	for slot: String in LEFT_SLOTS + RIGHT_SLOTS:
		if slot == "weapon":
			var wid := str(p.equipment.weapon_id()) if p != null and is_instance_valid(p) and p.equipment != null else ""
			out.append({"slot": slot, "id": wid, "text": p.equipment.weapon_name(wid) if wid != "" else CharacterScreen.EMPTY_SLOT})
			continue
		var item := str(held.get(slot, ""))
		var ok := item != "" and not Armour.piece(item).is_empty()
		out.append({"slot": slot, "id": item if ok else "",
			"text": Armour.piece_name(item, Armour.tier_of(eq, item)) if ok else CharacterScreen.EMPTY_SLOT})
	return out


## What the bag holds: [{"id", "name", "count", "kind", "description"}] - the weapons owned but not in hand, the
## armour owned but not worn, then the items (WorldState.inventory) by kind (trophy, quest, key, material), each
## kind by name. `p` null: the player in the tree.
static func bag_entries(p: GiantPlayer) -> Array:
	var out: Array = []
	if p == null and Engine.get_main_loop() is SceneTree:
		p = (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player") as GiantPlayer
	if p != null and is_instance_valid(p) and p.equipment != null:
		var hand := str(p.equipment.weapon_id())
		for id: String in p.equipment.owned():
			if id == hand:
				continue
			out.append({"id": id, "name": p.equipment.weapon_label(id), "count": 1, "kind": "weapon",
				"description": str(GameData.get_record(id).get("description", ""))})
	var eq: Dictionary = GameSession.expansion.get("equipment", {})
	var worn_ids := {}
	for s: Variant in (eq.get("slots", {}) as Dictionary).values():
		worn_ids[str(s)] = true
	for id: Variant in (eq.get("pieces", {}) as Dictionary).keys():
		if worn_ids.has(str(id)) or Armour.piece(str(id)).is_empty():
			continue
		var rec := Armour.piece(str(id))
		out.append({"id": str(id), "name": Armour.piece_name(str(id), Armour.tier_of(eq, str(id))), "count": 1,
			"kind": "armour", "description": str(rec.get("description", ""))})
	for row: Dictionary in item_rows():
		var kind := "quest" if bool(row.quest) else str(row.category)
		if not (kind in KIND_ORDER):
			kind = "material"
		out.append({"id": row.id, "name": row.name, "count": row.count, "kind": kind, "description": row.description})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka := KIND_ORDER.find(str(a.kind))
		var kb := KIND_ORDER.find(str(b.kind))
		if ka != kb:
			return ka < kb
		return str(a.name) < str(b.name))
	return out


## What `slot` can take: [{"id", "label", "current"}] - the armour pieces owned for it with Take off
## (CharacterScreen.slot_options), or, for the weapon, every weapon owned.
static func slot_choices(p: GiantPlayer, slot: String) -> Array:
	if slot != "weapon":
		return CharacterScreen.slot_options(slot)
	var out: Array = []
	if p == null or not is_instance_valid(p) or p.equipment == null:
		return out
	var hand := str(p.equipment.weapon_id())
	for id: String in p.equipment.owned():
		out.append({"id": id, "label": p.equipment.weapon_label(id), "current": id == hand})
	return out


## The inventory as rows: [{"id", "name", "count", "description", "category", "quest"}], quest
## items first, then by name.
static func item_rows() -> Array:
	var out: Array = []
	for id: String in WorldState.inventory:
		var count := int(WorldState.inventory[id])
		if count <= 0:
			continue
		var rec := GameData.get_record(id)
		out.append({"id": id, "name": str(rec.get("display_name", id)), "count": count,
			"description": str(rec.get("description", "")), "category": str(rec.get("category", "material")),
			"quest": bool(rec.get("quest_item", false))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a.quest) != bool(b.quest):
			return bool(a.quest)
		return str(a.name) < str(b.name))
	return out


## "Iron Ingot x2 [quest] — A bar of good iron..." for an item row.
static func item_line(row: Dictionary) -> String:
	var tag := "  [quest]" if bool(row.quest) else ""
	var desc := str(row.description)
	return "%s x%d%s%s" % [str(row.name), int(row.count), tag, (" — " + desc) if desc != "" else ""]


## The giant's outline behind the slots where no live preview is drawn (headless runs, tests).
class Silhouette:
	extends Control

	func _draw() -> void:
		var c := Color(1, 1, 1, 0.07)
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		draw_circle(Vector2(cx, h * 0.12), w * 0.11, c)
		draw_rect(Rect2(cx - w * 0.2, h * 0.2, w * 0.4, h * 0.34), c)
		draw_rect(Rect2(cx - w * 0.32, h * 0.22, w * 0.1, h * 0.32), c)
		draw_rect(Rect2(cx + w * 0.22, h * 0.22, w * 0.1, h * 0.32), c)
		draw_rect(Rect2(cx - w * 0.18, h * 0.54, w * 0.15, h * 0.42), c)
		draw_rect(Rect2(cx + w * 0.03, h * 0.54, w * 0.15, h * 0.42), c)
