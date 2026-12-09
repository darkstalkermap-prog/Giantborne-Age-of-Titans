class_name TitanTrophy
extends RefCounted
## HUNT1 (docs/systems/HUNT1.md): each titan leaves one wearable trophy - a piece of the "Titan trophies" set
## (data/armour/armour_trophy_*.json: his own stone, ice, iron or root on a giant's torc, ring or belt, built from the
## giant index's existing meshes) with one small gift in plain words. At his fall the piece is the giant's (grant,
## from GameSession's titan-slain hook); the victory moment (ui/hud/hunt_moment.gd) then shows the trophy wall and
## asks "Equip now?" (ui/screens/trophy_screen.gd: equip). A save whose titans fell before this build gets their
## trophies on its first load (give_owed). Pure over the equipment dictionary (Armour's), except equip(), which also
## refreshes the giant.

## titan id -> {"piece": armour id, "plain": the gift in plain words}.
const TROPHIES := {
	"titan.stoneback": {"piece": "armour.trophy_stoneback", "plain": "80 more health"},
	"titan.ogre_king": {"piece": "armour.trophy_ogre_king", "plain": "25 more stamina"},
	"titan.rootwarden": {"piece": "armour.trophy_rootwarden", "plain": "Your wounds slowly close"},
	"titan.bastion": {"piece": "armour.trophy_bastion", "plain": "Blocking tires you less"},
	"titan.frostbound": {"piece": "armour.trophy_frostbound", "plain": "Cold slows you less"},
	"titan.harrok": {"piece": "armour.trophy_harrok", "plain": "Chains fall off you faster"},
	"titan.stormcaller": {"piece": "armour.trophy_stormcaller", "plain": "Lightning hurts you less"},
	"titan.cinder": {"piece": "armour.trophy_cinder", "plain": "Heat hurts you less"},
	"titan.hollow": {"piece": "armour.trophy_hollow", "plain": "Heavy blows hit harder"},
	"titan.worldbreaker": {"piece": "armour.trophy_worldbreaker", "plain": "100 more health, every blow a bit harder"},
}


## Titan `titan_id`'s trophy: {"piece", "plain", "name", "slot"} ({} when he has none).
static func of(titan_id: String) -> Dictionary:
	var t: Dictionary = TROPHIES.get(titan_id, {})
	if t.is_empty():
		return {}
	var rec := Armour.piece(str(t.piece))
	if rec.is_empty():
		return {}
	return {"piece": str(t.piece), "plain": str(t.plain), "name": str(rec.get("display_name", t.piece)),
		"slot": str(rec.get("slot", ""))}


## Gives titan `titan_id`'s trophy to equipment `eq` (owned, not worn). True when it was new.
static func grant(eq: Dictionary, titan_id: String) -> bool:
	var t := of(titan_id)
	return not t.is_empty() and Armour.grant(eq, str(t.piece))


## Every slain titan's trophy that `eq` does not own yet (a save from before this build): the titan ids given.
static func give_owed(eq: Dictionary, flags: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for t: Dictionary in ExpansionState.roster():
		if ExpansionState.slain_by_flags(t, flags) and grant(eq, str(t.id)):
			out.append(str(t.id))
	return out


## What wearing the trophy replaces: the name of the piece worn in its slot now ("" when the slot is empty or it is
## the trophy itself).
static func replaces(eq: Dictionary, titan_id: String) -> String:
	var t := of(titan_id)
	if t.is_empty():
		return ""
	var worn := str((eq.get("slots", {}) as Dictionary).get(str(t.slot), ""))
	return Armour.display_name(worn) if worn != "" and worn != str(t.piece) else ""


## "Equip now": wears titan `titan_id`'s trophy (granted first when it is not owned) and refreshes the giant `p`.
## A gift of the fight: put on at once, even with the fight's last foes about. True when it is worn.
static func equip(eq: Dictionary, titan_id: String, p: GiantPlayer = null) -> bool:
	var t := of(titan_id)
	if t.is_empty():
		return false
	Armour.grant(eq, str(t.piece))
	if not Armour.equip(eq, str(t.piece)):
		return false
	Armour.refresh_player(p)
	Events.armour_changed.emit(Sim.tick, "equipped", str(t.piece))
	return true
