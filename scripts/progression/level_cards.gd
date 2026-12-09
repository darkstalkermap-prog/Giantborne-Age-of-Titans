class_name LevelCards
extends RefCounted
## GROW1 (docs/systems/GROW1.md; the owner chose "Pick 1 of 2 cards"): a level's reward as one choice of two big cards
## in plain words ("Hit harder", "Tougher skin", "New move: Bulwark"), laid over the attributes and talents underneath,
## so the balance, the saves, the bots and the tests keep the same numbers.
##
## - The choices waiting are worked out from the points not spent yet (no state of their own): every 3 attribute points
##   are a choice (a cairn's single point is one too), and once those are spent, talent points a talent could take are
##   one more. A level gives 3 attribute points and 1 talent point, so a level is one choice.
## - A choice's two cards: an attribute card (ATTR_CARDS: 3 points into one attribute - the last choice takes what is
##   left), and a talent card when a talent can be learned now (it learns the talent and puts the same points into its
##   tree's attribute: TREE_ATTRIBUTE), else a second attribute card. With no attribute points left, two talent cards.
## - Which attribute: the one lowest after its weight (WEIGHTS: hitting and toughness first), so the cards change.
## - "automatic" (Settings "level_up_choices"): every choice is taken at once, the talent card when there is one.
## Pure over a PlayerProgression (it reads its points and calls its allocate / learn_talent).

const SETTING := "level_up_choices"
const MODES := ["cards", "automatic"]
const POINTS := 3
## attribute -> [title, line, picture id].
const ATTR_CARDS := {
	"strength": ["Hit harder", "Every blow and every move hits harder.", "talent.destroyer_heavy_hands"],
	"endurance": ["Tougher skin", "More health and more stamina.", "talent.guardian_stone_hide"],
	"dexterity": ["Faster swings", "Your blows come back quicker.", "talent.destroyer_relentless"],
	"constitution": ["Steady feet", "Much harder to knock down.", "talent.guardian_steady_stance"],
	"intellect": ["Stronger magic", "More power for your rune moves.", "talent.primordial_runic_mind"],
	"willpower": ["Shrug off fire and ice", "Fire, frost and lightning hurt you less.", "talent.guardian_grounded"],
}
## How much an attribute is wanted (higher: offered sooner).
const WEIGHTS := {"strength": 6, "endurance": 6, "constitution": 3, "dexterity": 2, "intellect": 0, "willpower": 0}
const ORDER := ["strength", "endurance", "constitution", "dexterity", "intellect", "willpower"]
## A talent card's points go into its tree's attribute.
const TREE_ATTRIBUTE := {"destroyer": "strength", "guardian": "endurance", "primordial": "intellect"}
## The talents' card titles in plain words (a talent that teaches a move reads "New move: <its name>").
const TALENT_TITLES := {
	"talent.destroyer_heavy_hands": "Heavier blows", "talent.destroyer_iron_grip": "Longer grab",
	"talent.destroyer_bone_breaker": "Break their guard", "talent.destroyer_juggernaut": "Hard to stagger",
	"talent.destroyer_relentless": "Tire less", "talent.destroyer_bloodied_fury": "Fury from every foe",
	"talent.destroyer_titans_wrath": "Titan's wrath",
	"talent.guardian_steady_stance": "Plant your feet", "talent.guardian_stone_hide": "Skin like stone",
	"talent.guardian_tireless": "Never tired", "talent.guardian_unyielding": "Smaller wounds",
	"talent.guardian_grounded": "Earth-blood", "talent.guardian_protector": "Heal better",
	"talent.guardian_mountains_heart": "Mountain's heart",
	"talent.primordial_kindled": "Quick to anger", "talent.primordial_runic_mind": "Cheaper spells",
	"talent.primordial_quick_runes": "Moves come back sooner", "talent.primordial_wellspring": "Deeper magic",
	"talent.primordial_regrowth": "Wounds close faster", "talent.primordial_worldsong": "World-song",
}


static func mode() -> String:
	var m := str(Settings.get_value(SETTING)) if Settings.values.has(SETTING) else "cards"
	return m if MODES.has(m) else "cards"


static func automatic() -> bool:
	return mode() == "automatic"


# --------------------------------------------------------------------------- what waits

## The choices waiting for `prog` (a PlayerProgression).
static func pending(prog: Object) -> int:
	if prog == null:
		return 0
	var u := int(prog.get("unspent_attribute_points"))
	if u > 0:
		return maxi(1, u / POINTS)
	return 1 if not learnable_talents(prog).is_empty() else 0


## The points the next attribute card spends: 3, or every point left on the last choice.
static func points_now(prog: Object) -> int:
	var u := int(prog.get("unspent_attribute_points"))
	return u if u < POINTS * 2 else POINTS


## The talents `prog` could learn now, best first: those teaching a move, then by tier, then by tree.
static func learnable_talents(prog: Object) -> Array:
	if prog == null or not prog.has_method("talent_view"):
		return []
	var view: Dictionary = prog.call("talent_view")
	var rows: Array = []
	for id: Variant in Talents.ids():
		if not bool(Talents.check(view, str(id)).get("ok", false)):
			continue
		var tree := Talents.tree_of(str(id))
		rows.append([0 if not Talents.grants_of(str(id)).is_empty() else 1, Talents.tier_of(str(id)),
			["destroyer", "guardian", "primordial"].find(tree), str(id)])
	rows.sort()
	var out: Array = []
	for r: Array in rows:
		out.append(str(r[3]))
	return out


## The attributes in the order they are offered now (lowest after its weight first).
static func attribute_order(prog: Object) -> Array:
	var attrs: Dictionary = prog.call("attributes") if prog != null and prog.has_method("attributes") else {}
	var rows: Array = []
	for i in ORDER.size():
		var key: String = ORDER[i]
		rows.append([int(attrs.get(key, 10)) - int(WEIGHTS.get(key, 0)), i, key])
	rows.sort()
	var out: Array = []
	for r: Array in rows:
		out.append(str(r[2]))
	return out


## The two cards of the next choice ([] when none waits): [{"kind": "attribute" | "talent", "id" (attribute key or
## talent id), "points", "attribute", "title", "line", "picture"}].
static func offer(prog: Object) -> Array:
	if pending(prog) <= 0:
		return []
	var u := int(prog.get("unspent_attribute_points"))
	var talents := learnable_talents(prog)
	var order := attribute_order(prog)
	var out: Array = []
	if u <= 0:
		for id: String in talents.slice(0, 2):
			out.append(talent_card(id, 0))
		return out
	var pts := points_now(prog)
	out.append(attribute_card(str(order[0]), pts))
	if not talents.is_empty():
		out.append(talent_card(str(talents[0]), pts))
	else:
		out.append(attribute_card(str(order[1]), pts))
	return out


static func attribute_card(key: String, pts: int) -> Dictionary:
	var info: Array = ATTR_CARDS.get(key, [key.capitalize(), "", ""])
	return {"kind": "attribute", "id": key, "attribute": key, "points": pts, "title": str(info[0]),
		"line": str(info[1]), "picture": str(info[2])}


static func talent_card(id: String, pts: int) -> Dictionary:
	var grants := Talents.grants_of(id)
	var title := str(TALENT_TITLES.get(id, Talents.display_name(id)))
	var picture := id
	if not grants.is_empty():
		var def := GameData.get_action(str(grants[0]))
		title = "New move: %s" % (def.display_name if def != null else Talents.display_name(id))
		picture = str(grants[0])
	var line := str(Talents.record(id).get("description", ""))
	var attr := str(TREE_ATTRIBUTE.get(Talents.tree_of(id), "strength"))
	if pts > 0:
		line += " And: %s." % str((ATTR_CARDS.get(attr, [attr]) as Array)[0]).to_lower()
	return {"kind": "talent", "id": id, "attribute": attr, "points": pts, "title": title, "line": line,
		"picture": picture}


# --------------------------------------------------------------------------- taking one

## Takes `card` (one of offer()'s): its points into its attribute, its talent learned. {ok, message, learned}.
static func take(prog: Object, card: Dictionary) -> Dictionary:
	if prog == null:
		return {"ok": false, "message": "", "learned": []}
	var learned: Array = []
	if str(card.get("kind", "")) == "talent":
		var r: Dictionary = prog.call("learn_talent", str(card.id))
		if not bool(r.get("ok", false)):
			return {"ok": false, "message": str(r.get("message", "")), "learned": []}
		learned = r.get("learned", [])
	var pts := mini(int(card.get("points", 0)), int(prog.get("unspent_attribute_points")))
	if pts > 0:
		var a: Dictionary = prog.call("allocate", {str(card.get("attribute", "strength")): pts})
		if not bool(a.get("ok", false)) and str(card.get("kind", "")) != "talent":
			return {"ok": false, "message": str(a.get("message", "")), "learned": []}
	return {"ok": true, "message": str(card.get("title", "")), "learned": learned}


## Takes every waiting choice the automatic way (the talent card when there is one, else the first card); at most
## `limit` choices. Returns how many were taken.
static func auto_take(prog: Object, limit := 40) -> int:
	var n := 0
	while n < limit and pending(prog) > 0:
		var cards := offer(prog)
		if cards.is_empty():
			break
		var pick: Dictionary = cards[0]
		for c: Dictionary in cards:
			if str(c.kind) == "talent":
				pick = c
				break
		if not bool(take(prog, pick).get("ok", false)):
			# a talent refused (in a fight): the attribute card instead, so the points never wait
			var fallback: Dictionary = cards[0]
			if str(fallback.kind) != "attribute" or not bool(take(prog, fallback).get("ok", false)):
				break
		n += 1
	return n
