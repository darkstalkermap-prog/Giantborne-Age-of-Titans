class_name GiantHome
extends RefCounted
## LATE1 (docs/systems/LATE1.md, owner decision E): the Castle in the Cloud is the giant's home - the hall of the old
## giant kings on its cloud over Millford (CloudCastle, JackPlaces), given to him by the gods. The owner: "make the
## Castle in the Cloud the Giant's home and a place to store and display the trophies of fallen titans".
##
## - The home is given (FLAG_GIVEN, saved with the world's flags) once he has earned it: his first titan slain (the
##   gods raise his home for his trophies) or Jack's beanstalk climbed to it (JackStory.CASTLE_REACHED). give_if_earned()
##   sets it once and says so; a save from before this build is given it on its first load (HomeSite).
## - From then the castle stands on its cloud whether or not the beanstalk reaches it or was cut down (BeanstalkSite),
##   and he goes home from the pause menu (HomeSite.go_home) - and back down to where he was (go_down).
## - Inside, the trophy hall (HomeHall): a plinth for each of the ten titans with a name plaque; a slain titan's trophy
##   stands on his plinth while it is not worn. At a plinth E opens the trophy screen for that trophy (TrophyScreen,
##   hall mode): wear it, or put it back on its plinth. A great hearth to rest at (health and magic back, the game
##   saved), and a ring of gold light that takes him back down.
## Pure rules over a flags dictionary and the equipment dictionary (Armour's), apart from give_if_earned.

const FLAG_GIVEN := "home.castle.given"
const LEVEL := "level.world"
const NAME := "the Castle in the Cloud"
const GIVEN_LINE := "The gods have given you a home: the Castle in the Cloud, high over Millford. Your trophies stand there. Go home from the pause menu."
const NO_HOME := "You have no home yet. Bring down a titan first."
const NOT_HERE := "Your home is above the clouds of the Old Kingdom."
const AT_HOME := "You are home."


static func given(flags: Dictionary) -> bool:
	return QuestConditions.truthy(flags.get(FLAG_GIVEN))


## True once the giant has earned his home: a titan slain, or the beanstalk climbed to the castle.
static func earned(flags: Dictionary) -> bool:
	if QuestConditions.truthy(flags.get(JackStory.CASTLE_REACHED)):
		return true
	for t: Dictionary in ExpansionState.roster():
		if ExpansionState.slain_by_flags(t, flags):
			return true
	return false


## Gives the home once it is earned (the flag, and GIVEN_LINE on the HUD unless `quiet`). True when given now.
static func give_if_earned(quiet := false) -> bool:
	if given(WorldState.flags) or not earned(WorldState.flags):
		return false
	WorldState.set_flag(FLAG_GIVEN, true)
	if not quiet:
		Events.hud_message.emit(GIVEN_LINE, "good")
	return true


## The roster's titans in their order with what the hall shows for each: [{"titan", "name" (short, for the plaque),
## "slain", "trophy" (TitanTrophy.of), "worn" (the trophy is on him), "shown" (it stands on its plinth)}].
static func hall(flags: Dictionary, eq: Dictionary) -> Array:
	var out: Array = []
	var worn := worn_ids(eq)
	for t: Dictionary in ExpansionState.roster():
		var id := str(t.get("id", ""))
		var slain := ExpansionState.slain_by_flags(t, flags)
		var trophy := TitanTrophy.of(id)
		var on_him := not trophy.is_empty() and worn.has(str(trophy.piece))
		out.append({"titan": id, "name": plaque_name(str(t.get("display_name", ""))), "slain": slain,
			"trophy": trophy, "worn": on_him, "shown": slain and not trophy.is_empty() and not on_him})
	return out


## A titan's name for his plaque: short ("The Frostbound Titan" -> "Frostbound", "Orrik the Fetterer" -> "Orrik").
static func plaque_name(display_name: String) -> String:
	var n := display_name.trim_prefix("The ").trim_suffix(" Titan")
	if n.contains(" the "):
		n = n.get_slice(" the ", 0)
	return n


## True when `titan_id`'s trophy is worn now.
static func is_worn(eq: Dictionary, titan_id: String) -> bool:
	var t := TitanTrophy.of(titan_id)
	return not t.is_empty() and worn_ids(eq).has(str(t.piece))


## The armour ids worn now (every slot's piece).
static func worn_ids(eq: Dictionary) -> Array:
	var out: Array = []
	var slots: Variant = eq.get("slots", {})
	if typeof(slots) == TYPE_DICTIONARY:
		for v: Variant in (slots as Dictionary).values():
			if str(v) != "":
				out.append(str(v))
	return out


## Puts `titan_id`'s trophy back on its plinth (takes it off; it stays his). True when it came off.
static func put_back(eq: Dictionary, titan_id: String, p: GiantPlayer = null) -> bool:
	var t := TitanTrophy.of(titan_id)
	if t.is_empty() or not is_worn(eq, titan_id):
		return false
	if not Armour.unequip(eq, str(t.slot)):
		return false
	Armour.refresh_player(p)
	Events.armour_changed.emit(Sim.tick, "unequipped", str(t.piece))
	return true
