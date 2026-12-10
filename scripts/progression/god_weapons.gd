class_name GodWeapons
extends RefCounted
## GROW1 (docs/systems/GROW1.md): the gods' weapons. At the end of the opening (the giant set down in golden light) the
## gods offer three weapons - a club, a blade and a hammer (IDS: records with god_given) - and the giant takes one.
##
## - The chosen weapon fits the giant at every growth stage (fit_max_stage 10: no "too small for you now").
## - A town forge raises it +1..+5 (TIERS: a little more damage at each tier, iron bands from +1, titan bands and a rune
##   from +3, a gold rune at +5 - WeaponVisuals.god_tier). One button: "Upgrade (needs 3 iron, 2 wood)".
## - State lives in two world flags (saved with every checkpoint, no save format change): FLAG_WEAPON (the id chosen,
##   unset until the gift is taken) and FLAG_TIER (0..MAX_TIER).
## - The weapon the giant holds is the record with the tier folded in (tiered()): its damage_multiplier times the tier's,
##   its name with "+2", "god_tier" for the mesh. PlayerEquipment folds it in whenever it equips a god weapon.
## Pure rules plus two calls that change the game (choose, apply_upgrade); the screens and the forge use them.

const IDS := ["weapon.gods_club", "weapon.gods_blade", "weapon.gods_hammer"]
const FLAG_WEAPON := "gods.weapon"
const FLAG_TIER := "gods.weapon_tier"
const MAX_TIER := 5
## Tier n (1..5): [damage multiplier over the weapon's own, cost to reach it from n - 1].
const TIERS := {
	1: [1.15, [{"item": "item.iron_ingot", "count": 2}, {"item": "item.wood_scrap", "count": 2}]],
	2: [1.30, [{"item": "item.iron_ingot", "count": 3}, {"item": "item.wood_scrap", "count": 3}]],
	3: [1.45, [{"item": "item.titan_iron", "count": 1}, {"item": "item.iron_ingot", "count": 3}]],
	4: [1.60, [{"item": "item.titan_iron", "count": 2}, {"item": "item.iron_ingot", "count": 3}]],
	5: [1.80, [{"item": "item.titan_iron", "count": 3}, {"item": "item.iron_ingot", "count": 4}]],
}
## The materials' short names on the Upgrade button ("3 iron, 2 wood").
const SHORT_NAMES := {"item.iron_ingot": "iron", "item.wood_scrap": "wood", "item.titan_iron": "titan iron"}
## The starter weapon the gift replaces (it leaves the owned list).
const STARTER := "weapon.club"


static func is_god(rec: Dictionary) -> bool:
	return bool(rec.get("god_given", false))


static func is_god_id(id: String) -> bool:
	return IDS.has(id) or is_god(GameData.get_record(id))


## The weapon the gods gave ("" before the gift).
static func chosen() -> String:
	var v: Variant = WorldState.get_flag(FLAG_WEAPON, "")
	return str(v) if typeof(v) == TYPE_STRING else ""


## True until the gift is taken.
static func gift_pending() -> bool:
	return chosen() == ""


## The god weapon's tier now (0..MAX_TIER).
static func tier() -> int:
	var v: Variant = WorldState.get_flag(FLAG_TIER, 0)
	return clampi(int(v) if SchemaUtil.is_number(v) else 0, 0, MAX_TIER)


## The damage multiplier tier `t` puts on the weapon's own (1.0 at +0).
static func tier_mult(t: int) -> float:
	return float((TIERS.get(clampi(t, 0, MAX_TIER), [1.0]) as Array)[0])


## The cost of raising the weapon to tier `t` ([] for +0 or beyond MAX_TIER).
static func cost_of(t: int) -> Array:
	return (TIERS.get(t, [1.0, []]) as Array)[1] if t >= 1 and t <= MAX_TIER else []


## "God's name +2" for a weapon record at tier `t` (no suffix at +0).
static func tier_name(rec: Dictionary, t: int) -> String:
	var base := str(rec.get("display_name", rec.get("id", "weapon")))
	return base if t <= 0 else "%s +%d" % [base, t]


## A copy of god weapon `rec` at tier `t` (-1: the tier now): damage_multiplier x tier_mult, the name with its "+N",
## god_tier for the mesh. Any other record comes back as it is.
static func tiered(rec: Dictionary, t := -1) -> Dictionary:
	if not is_god(rec):
		return rec
	var at := tier() if t < 0 else clampi(t, 0, MAX_TIER)
	var src: Dictionary = GameData.get_record(str(rec.get("id", "")))
	if src.is_empty():
		src = rec
	var out := src.duplicate(true)
	out["damage_multiplier"] = float(src.get("damage_multiplier", 1.0)) * tier_mult(at)
	out["display_name"] = tier_name(src, at)
	out["god_tier"] = at
	return out


## "3 iron, 2 wood" for a cost list.
static func cost_words(cost: Array) -> String:
	var parts := PackedStringArray()
	for c: Variant in cost:
		if typeof(c) != TYPE_DICTIONARY:
			continue
		var item := str(c.get("item", ""))
		var word := str(SHORT_NAMES.get(item, GameData.get_record(item).get("display_name", item))).to_lower()
		parts.append("%d %s" % [int(c.get("count", 1)), word])
	return ", ".join(parts)


## The gift's three cards: [{"id", "name" ("Club"), "line" ("Fast and simple"), "title" (the record's name)}].
static func cards() -> Array:
	var out: Array = []
	for id: String in IDS:
		var rec := GameData.get_record(id)
		if rec.is_empty():
			continue
		out.append({"id": id, "name": str(rec.get("gift_name", rec.get("display_name", id))),
			"line": str(rec.get("gift_line", "")), "title": str(rec.get("display_name", id))})
	return out


## Takes god weapon `id`: the flag set, the weapon granted and held (whatever the giant is doing: the gift is given
## at rest), the starter club dropped from the owned list. {ok, message}.
static func choose(player: GiantPlayer, id: String) -> Dictionary:
	if not IDS.has(id) or GameData.get_record(id).is_empty():
		return {"ok": false, "message": "There is no gift '%s'." % id}
	if player == null or not is_instance_valid(player) or player.equipment == null:
		return {"ok": false, "message": "There is no one to give it to."}
	WorldState.set_flag(FLAG_WEAPON, id)
	if not WorldState.has_flag(FLAG_TIER):
		WorldState.set_flag(FLAG_TIER, 0)
	var eq: PlayerEquipment = player.equipment
	eq.grant_weapon(id, false)
	eq.equip_now(id)
	var owned: Array = []
	for w in eq.owned():
		if w != STARTER and (w == id or not IDS.has(w)):
			owned.append(w)
	eq.apply_state({PlayerEquipment.STATE_OWNED: owned})
	var rec := GameData.get_record(id)
	var msg := "The gods gave you the %s!" % str(rec.get("display_name", id))
	Events.hud_message.emit(msg, "good")
	return {"ok": true, "message": msg}


## Raises the god weapon one tier (the forge has checked and paid): the flag, then the weapon in hand again.
static func apply_upgrade(player: GiantPlayer) -> int:
	var t := mini(tier() + 1, MAX_TIER)
	WorldState.set_flag(FLAG_TIER, t)
	if player != null and is_instance_valid(player) and player.equipment != null:
		player.equipment.refresh_weapon()
	return t


## MID1: the tier the giant was last told he can reach (a world flag: told once a tier, kept by the save).
const FLAG_READY_TOLD := "gods.weapon_ready_told"


## MID1: true when the gods' weapon can go up a tier with what the giant carries (its next tier's cost all in the bag).
static func upgrade_ready() -> bool:
	if gift_pending() or tier() >= MAX_TIER:
		return false
	for c: Variant in cost_of(tier() + 1):
		if typeof(c) == TYPE_DICTIONARY and WorldState.count_of(str(c.get("item", ""))) < int(c.get("count", 1)):
			return false
	return true


## MID1: the HUD line once the bag first holds what the next tier costs ("" when not ready, or already told for this
## tier): "You can make your Sky-oak Club stronger! Take it to a town forge." The flag remembers the tier told.
static func ready_notice() -> String:
	if not upgrade_ready():
		return ""
	var next := tier() + 1
	if int(WorldState.get_flag(FLAG_READY_TOLD, 0)) >= next:
		return ""
	WorldState.set_flag(FLAG_READY_TOLD, next)
	var rec := GameData.get_record(chosen())
	return "You can make your %s stronger! Take it to a town forge." % str(rec.get("display_name", "weapon"))


## The strength as pips: "■■□□□" for +2 (GROW1's forge card).
static func pips(t: int) -> String:
	return "\u25a0".repeat(clampi(t, 0, MAX_TIER)) + "\u25a1".repeat(MAX_TIER - clampi(t, 0, MAX_TIER))
