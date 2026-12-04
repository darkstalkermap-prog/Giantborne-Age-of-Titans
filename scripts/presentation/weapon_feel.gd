class_name WeaponFeel
extends RefCounted
## Play 1: how heavy a blow of a weapon family feels - the camera's kick and shake on a landed blow, the size of the
## impact's burst, the pitch and level of its hit sound and whether a bone or a cut layer sounds under it. A
## multiplier around 1 (an axe); fists lightest, a hammer and a tree heaviest. Presentation only: the damage, the
## reach and the timing are the action's and the weapon's own numbers and are not read from here.

const WEIGHT := {"fists": 0.75, "sword": 0.85, "axe": 1.0, "club": 1.05, "natural": 1.05, "hammer": 1.2, "tree": 1.3}
## The families whose blows on a body cut (a slice under the hit), and those that crush (a bone crack under a heavy one).
const CUTTING := ["sword", "axe"]
const BLUNT := ["club", "natural", "hammer", "tree", "fists"]


## The weapon family `actor` holds ("" without a weapon).
static func family_of(actor: Object) -> String:
	if actor == null or not ("weapon" in actor):
		return ""
	var w: Variant = actor.get("weapon")
	return str((w as Dictionary).get("family", "")) if typeof(w) == TYPE_DICTIONARY else ""


## The feel's weight of `family` (1.0 for an unknown one).
static func weight(family: String) -> float:
	return float(WEIGHT.get(family, 1.0))


static func weight_of(actor: Object) -> float:
	return weight(family_of(actor))
