class_name IconBook
extends RefCounted
## H1: what every icon the player sees is (docs/systems/H1.md, decision H1-3) - one spec per thing: the weapons a
## giant can carry, the armour pieces, the items (materials, trophies, quest things, keys), the abilities a giant
## learns and the talents. Drawn in code by IconPaint (no image files: nothing added to the web pack), each from
##   * a glyph - its silhouette (IconPaint.GLYPHS): one per item; a weapon family's head grown, banded or gilded by its
##     forging; an armour slot's shape in its set's own cut (each set's helm its own outline); a trinket the stone it was
##     made from on its cord; an ability's or a talent's sign;
##   * a mark - a small badge in the corner (a set's emblem, a weapon's forging, an evolution's rank) or "";
##   * its colour (what it is made of: a set's colour, iron, bronze, ice...) and its category's ground and frame shape
##     (CATEGORIES: square for things carried, round for abilities, a hexagon for talents);
##   * its rarity (RARITY_COLORS, the frame's colour: common, fine, rare, epic, legendary - a weapon's forging, a set's
##     standing, a titan's material or trophy).
## No two things share a spec's signature (glyph, mark and colour: test_icon_book), and every thing in all_ids() has a
## spec of its own (none falls back to the generic one).

const RARITY_COLORS := [Color(0.50, 0.52, 0.56), Color(0.45, 0.78, 0.45), Color(0.40, 0.64, 0.98),
	Color(0.74, 0.50, 0.98), Color(1.0, 0.76, 0.30)]
const RARITY_NAMES := ["Common", "Fine", "Rare", "Epic", "Legendary"]
## category -> [ground colour, frame shape ("square", "round", "hex")]
const CATEGORIES := {
	"weapon": [Color(0.22, 0.13, 0.11), "square"], "armour": [Color(0.11, 0.15, 0.21), "square"],
	"material": [Color(0.12, 0.16, 0.13), "square"], "trophy": [Color(0.22, 0.18, 0.08), "square"],
	"quest": [Color(0.24, 0.15, 0.06), "square"], "key": [Color(0.08, 0.18, 0.18), "square"],
	"ability": [Color(0.12, 0.11, 0.24), "round"], "ultimate": [Color(0.26, 0.16, 0.05), "round"],
	"talent": [Color(0.16, 0.16, 0.18), "hex"], "item": [Color(0.14, 0.14, 0.16), "square"],
}
const CATEGORY_NAMES := {"weapon": "Weapon", "armour": "Armour", "material": "Material", "trophy": "Trophy",
	"quest": "Quest item", "key": "Key", "ability": "Ability", "ultimate": "Ultimate", "talent": "Talent", "item": "Item"}

const IRON := Color(0.66, 0.68, 0.72)
const DARK_IRON := Color(0.42, 0.43, 0.47)
const STONE := Color(0.66, 0.62, 0.55)
const HIDE := Color(0.62, 0.43, 0.27)
const WOOD := Color(0.58, 0.41, 0.24)
const GOLD := Color(0.96, 0.78, 0.34)
const BRONZE := Color(0.78, 0.55, 0.28)
const GREEN_BRONZE := Color(0.42, 0.66, 0.56)
const ICE := Color(0.66, 0.86, 1.0)
const EMBER := Color(1.0, 0.48, 0.18)
const SLAG := Color(0.34, 0.30, 0.30)
const BONE := Color(0.90, 0.86, 0.74)
const AMBER := Color(1.0, 0.66, 0.16)
const GREEN := Color(0.36, 0.70, 0.30)
const CLOTH := Color(0.36, 0.58, 0.34)
const COPPER := Color(0.40, 0.76, 0.62)
const VIOLET := Color(0.74, 0.56, 1.0)
const SKY := Color(0.56, 0.80, 1.0)
const HEAL := Color(0.46, 0.92, 0.52)
const FURY := Color(1.0, 0.64, 0.22)
const ROCK := Color(0.72, 0.64, 0.52)

## Items: id -> [glyph, mark, colour].
const ITEMS := {
	"item.amber_sap": ["drop", "", AMBER],
	"item.barrow_arm_ring": ["armring", "", Color(0.36, 0.34, 0.30)],
	"item.brannock_banner": ["banner", "", CLOTH],
	"item.cairn_capstone": ["cairn", "", Color(0.72, 0.76, 0.80)],
	"item.cinder_heart": ["heart", "glow", EMBER],
	"item.cinder_horn": ["horn", "", SLAG],
	"item.cinder_slag": ["slag", "", Color(0.30, 0.26, 0.26)],
	"item.crown_first_king": ["crown", "", DARK_IRON],
	"item.drowned_bronze": ["plate", "", GREEN_BRONZE],
	"item.fetter_iron": ["chain", "", DARK_IRON],
	"item.first_king_epitaph": ["tablet", "", Color(0.46, 0.50, 0.56)],
	"item.frostbound_heart": ["crystal", "glow", ICE],
	"item.gate_iron": ["strap", "", Color(0.36, 0.36, 0.38)],
	"item.harrok_oath": ["armring", "", BRONZE],
	"item.heir_torc": ["torc", "", GOLD],
	"item.hide": ["pelt", "", HIDE],
	"item.hoarfrost_shard": ["shard", "", ICE],
	"item.hollow_crown": ["spike", "", Color(0.50, 0.46, 0.36)],
	"item.hollow_gilt": ["plate", "", Color(0.80, 0.66, 0.36)],
	"item.iron_ingot": ["ingot", "", IRON],
	"item.kings_annals": ["book", "", Color(0.56, 0.20, 0.20)],
	"item.kings_bell_bronze": ["bell", "", BRONZE],
	"item.oath_knot": ["knot", "", DARK_IRON],
	"item.ogre_crown_iron": ["circlet", "", Color(0.36, 0.34, 0.33)],
	"item.ogre_hide": ["pelt", "", Color(0.48, 0.50, 0.36)],
	"item.ogre_tusk": ["tusk", "", BONE],
	"item.quarry_iron": ["ore", "", Color(0.56, 0.54, 0.52)],
	"item.stoneback_heart_stone": ["geode", "", ROCK],
	"item.stoneback_slab": ["slab", "", STONE],
	"item.storm_tine": ["tine", "", COPPER],
	"item.stormcaller_lodestone": ["lodestone", "", Color(0.32, 0.34, 0.38)],
	"item.supply_cache": ["sack", "", Color(0.74, 0.64, 0.44)],
	"item.titan_iron": ["ingots", "", Color(0.44, 0.46, 0.54)],
	"item.trophy_bone": ["bone", "", BONE],
	"item.warden_ashlar": ["block", "", Color(0.70, 0.66, 0.58)],
	"item.warden_bark": ["bark", "", Color(0.46, 0.36, 0.26)],
	"item.warden_heartwood": ["log", "", Color(0.50, 0.30, 0.18)],
	"item.warden_keystone": ["keystone", "", Color(0.74, 0.70, 0.60)],
	"item.wood_scrap": ["planks", "", WOOD],
	# C5: the wanderers' materials
	"item.troll_tallow": ["drop", "", Color(0.74, 0.70, 0.58)],
	"item.rimestone": ["geode", "", Color(0.78, 0.84, 0.86)],
	"item.drowned_copper": ["tine", "", Color(0.36, 0.60, 0.50)],
	"item.chain_links": ["chain", "", Color(0.50, 0.50, 0.52)],
	"item.homespun": ["cloth_bolt", "", Color(0.76, 0.70, 0.56)],
}
## The items a titan leaves are rare, their trophies legendary (the frame).
const ITEM_RARITY := {"trophy": 4, "quest": 3, "key": 2}

## Weapon families: family -> [glyph, colour of the head]. A family's forgings (the id's suffix) change the glyph's
## head (FORGING: [mark, rarity, head]: "" plain, "bands", "stone", "rime", "great", "gilt").
const FAMILIES := {"club": ["club", WOOD], "sword": ["sword", IRON], "axe": ["axe", IRON], "hammer": ["hammer", IRON],
	"fists": ["fists", DARK_IRON], "tree": ["tree", GREEN]}
const FORGING := {"": ["", 0, ""], "reinforced": ["bands", 1, "bands"], "titan": ["titan", 2, "stone"],
	"rimforged": ["rime", 2, "rime"], "greatforged": ["great", 3, "great"], "highforged": ["high", 4, "gilt"]}
## Weapons of their own: id -> [glyph, head, colour, rarity].
const WEAPONS := {
	"weapon.gate_bar": ["bar", "", Color(0.40, 0.40, 0.42), 1],
	"weapon.quarry_maul": ["maul", "stone", STONE, 2],
	"weapon.heir_axe": ["greataxe", "", DARK_IRON, 3],
	"weapon.bell_hammer": ["bellhammer", "", BRONZE, 3],
	"weapon.rime_maul": ["maul", "rime", ICE, 3],
	"weapon.rime_maul_greathafted": ["maul", "great", ICE, 4],
	"weapon.oathblade": ["longsword", "", Color(0.80, 0.84, 0.90), 4],
	"weapon.cinder_maul": ["maul", "ember", SLAG, 4],
	"weapon.tree_oak": ["tree", "oak", GREEN, 0],
	"weapon.tree_pine": ["tree", "pine", Color(0.24, 0.52, 0.34), 1],
	# GROW1: the gods' three weapons
	"weapon.gods_club": ["club", "gilt", Color(0.86, 0.66, 0.36), 3],
	"weapon.gods_blade": ["longsword", "", Color(0.86, 0.90, 0.98), 3],
	"weapon.gods_hammer": ["hammer", "gilt", Color(0.72, 0.78, 0.92), 3],
}

## Armour sets: set -> [emblem mark, colour, rarity, style] (style: the set's cut of every slot's glyph).
const SETS := {
	"armour_set.hide": ["claw", HIDE, 0, "hide"],
	"armour_set.iron": ["rivets", IRON, 0, "iron"],
	"armour_set.quarry": ["chip", ROCK, 1, "quarry"],
	"armour_set.kingsfall": ["boss", BRONZE, 1, "kingsfall"],
	"armour_set.warden": ["leaf", Color(0.62, 0.48, 0.32), 2, "warden"],
	"armour_set.bastion": ["tower", Color(0.74, 0.70, 0.62), 2, "bastion"],
	"armour_set.fetterer": ["link", Color(0.58, 0.54, 0.50), 2, "fetterer"],
	"armour_set.frostbound": ["flake", ICE, 3, "frostbound"],
	"armour_set.stormcaller": ["bolt", COPPER, 3, "stormcaller"],
	"armour_set.hollow": ["eye", Color(0.66, 0.60, 0.44), 3, "hollow"],
	"armour_set.cinder": ["flame", Color(0.56, 0.34, 0.24), 4, "cinder"],
	"armour_set.charm": ["", Color(0.62, 0.55, 0.42), 1, "hide"],   # C5: the hunting charms
	"armour_set.trophy": ["boss", Color(0.78, 0.62, 0.32), 4, "hide"],   # HUNT1: the titans' trophies
	# the generated gear sets (the valley's weavers, tanners, bonewrights and smiths)
	"armour_set.wayfarer": ["weave", Color(0.58, 0.52, 0.38), 0, "wayfarer"],
	"armour_set.tanner": ["stitch", Color(0.50, 0.34, 0.22), 0, "tanner"],
	"armour_set.bonewright": ["fang", Color(0.80, 0.74, 0.62), 1, "bonewright"],
	"armour_set.plate": ["anvil", Color(0.30, 0.31, 0.34), 1, "plate"],
}
## Trinkets are the stone, coal, ice, ring or torc they were made from on a cord or as a band: id -> glyph.
const TRINKETS := {
	"armour.bastion_keystone": "amulet_keystone", "armour.cinder_heartcoal": "amulet_heart",
	"armour.frostbound_heart": "amulet_crystal", "armour.harrok_oath_ring": "ring_band",
	"armour.heir_torc": "torc_worn", "armour.hollow_signet": "signet", "armour.quarry_heart_stone": "amulet_geode",
	"armour.storm_lodestone": "amulet_lodestone", "armour.warden_heart": "amulet_wood",
	# C5: the hunting charms (each its own shape)
	"armour.charm_steady": "amulet_geode", "armour.charm_thick_hide": "signet", "armour.charm_greenwood": "amulet_wood",
	"armour.charm_shield": "amulet_keystone", "armour.charm_frost": "amulet_crystal", "armour.charm_chain": "ring_band",
	"armour.charm_lightning": "amulet_lodestone", "armour.charm_fire": "amulet_heart", "armour.charm_iron_will": "torc_worn",
	"armour.charm_last_chain": "chain",
	# HUNT1: the titans' trophies worn as trinkets
	"armour.trophy_stoneback": "amulet_geode", "armour.trophy_bastion": "amulet_keystone",
	"armour.trophy_frostbound": "amulet_crystal", "armour.trophy_stormcaller": "amulet_lodestone",
	"armour.trophy_worldbreaker": "amulet_heart",
}
## HUNT1: a trophy worn on the arms or the waist carries its titan's own head (the set's look), so no two match.
const TROPHY_HEADS := {"armour.trophy_rootwarden": "warden", "armour.trophy_harrok": "fetterer",
	"armour.trophy_hollow": "hollow", "armour.trophy_cinder": "cinder", "armour.trophy_ogre_king": "hide"}

## Abilities: id -> [glyph, mark, colour] (an evolution keeps its base's glyph with a rank mark: "rank2", "rank3").
const ABILITIES := {
	"ability.heavy_footfall": ["stomp", "", FURY],
	"ability.titan_stomp": ["stomp", "rank2", FURY],
	"ability.earthquake": ["quake", "rank3", FURY],
	"ability.shattering_tread": ["quake", "rank4", EMBER],
	"ability.sweeping_blow": ["sweep", "", FURY],
	"ability.formation_sweep": ["sweep", "rank2", FURY],
	"ability.stone_skin": ["stoneskin", "", ROCK],
	"ability.crushing_grip": ["grip", "", FURY],
	"ability.rampart_grip": ["grip", "rank2", ROCK],
	"ability.boulder_hurl": ["hurl", "", ROCK],
	"ability.crag_hurl": ["hurl", "rank2", ROCK],
	"ability.mountain_hurl": ["hurl", "rank3", ROCK],
	"ability.runic_bolt": ["bolt_rune", "", VIOLET],
	"ability.rune_lance": ["lance", "", VIOLET],
	"ability.ancestral_mend": ["mend", "", HEAL],
	"ability.primal_regrowth": ["sprout", "", HEAL],
	"ability.thunder_roar": ["roar", "", SKY],
	"ability.titan_roar": ["roar", "rank2", SKY],
	"ability.worldshaking_roar": ["roar", "rank3", SKY],
	"ability.titan_surge": ["surge", "", GOLD],
	"ability.shoulder_charge": ["charge", "", FURY],
	"ability.cleave_of_ages": ["cleave", "", FURY],
	"ability.bulwark": ["tower_shield", "", STONE],
	"ability.stonewall_stance": ["wall", "", STONE],
	"ability.storm_call": ["storm", "", SKY],
	"ability.thunderhead": ["thunderclap", "", SKY],
	"ability.bedrock_ward": ["mountain_ward", "", ROCK],
	"ability.wild_surge": ["claws", "", HEAL],
	"ability.colossus_stride": ["stride", "", FURY],
	"ability.skyfall_leap": ["stride", "rank2", EMBER],   # LATE1: the stage-9 move
	"ability.heavens_wrath": ["storm", "rank3", GOLD],   # LATE1: the stage-10 move
}
## Talents: id -> glyph (the tree's colour and the hexagon frame; a talent that teaches an ability shows its sign).
const TALENTS := {
	"talent.destroyer_heavy_hands": "fist_weight", "talent.destroyer_iron_grip": "grip_iron",
	"talent.destroyer_shoulder_charge": "charge", "talent.destroyer_bone_breaker": "bone_broken",
	"talent.destroyer_relentless": "chevrons", "talent.destroyer_juggernaut": "ram",
	"talent.destroyer_cleave_of_ages": "cleave", "talent.destroyer_bloodied_fury": "blood",
	"talent.destroyer_titans_wrath": "wrath",
	"talent.guardian_stone_hide": "stoneskin", "talent.guardian_steady_stance": "feet",
	"talent.guardian_bulwark": "tower_shield", "talent.guardian_tireless": "lungs",
	"talent.guardian_unyielding": "anvil", "talent.guardian_grounded": "roots",
	"talent.guardian_stonewall_stance": "wall", "talent.guardian_protector": "shield_ally",
	"talent.guardian_mountains_heart": "mountain_heart",
	"talent.primordial_runic_mind": "rune_eye", "talent.primordial_kindled": "kindle",
	"talent.primordial_rune_lance": "lance", "talent.primordial_quick_runes": "rune_fast",
	"talent.primordial_wellspring": "spring", "talent.primordial_primal_regrowth": "sprout",
	"talent.primordial_storm_call": "storm", "talent.primordial_regrowth": "leaf_cycle",
	"talent.primordial_worldsong": "song",
}
const TREE_COLORS := {"destroyer": Color(1.0, 0.50, 0.40), "guardian": Color(0.76, 0.82, 0.92),
	"primordial": Color(0.76, 0.58, 1.0)}
const TREE_GROUNDS := {"destroyer": Color(0.24, 0.10, 0.09), "guardian": Color(0.13, 0.15, 0.19),
	"primordial": Color(0.17, 0.10, 0.25)}


## The spec of thing `id`: {"id", "glyph", "mark", "color", "category", "rarity", "ground", "frame", "head",
## "own" (false: the generic fallback)}.
static func spec(id: String) -> Dictionary:
	var rec := GameData.get_record(id) if id != "" else {}
	var out := {"id": id, "glyph": "item", "mark": "", "color": IRON, "category": "item", "rarity": 0, "head": "",
		"own": false}
	match str(rec.get("type", "")):
		"weapon":
			_weapon(id, rec, out)
		"armour":
			_armour(id, rec, out)
		"action":
			_ability(id, rec, out)
		"talent":
			_talent(id, rec, out)
		_:
			_item(id, rec, out)
	var cat: Array = CATEGORIES.get(str(out.category), CATEGORIES.item)
	if not out.has("ground"):
		out["ground"] = cat[0]
	out["frame"] = cat[1]
	return out


static func _item(id: String, rec: Dictionary, out: Dictionary) -> void:
	var cat := "quest" if bool(rec.get("quest_item", false)) else str(rec.get("category", "material"))
	if cat in ["", "<null>"] or not CATEGORIES.has(cat):
		cat = "material"
	out.category = cat
	var titan := cat == "material" and _titan_material(id)
	out.rarity = int(ITEM_RARITY.get(cat, 2 if titan else 0))
	var e: Array = ITEMS.get(id, JackIcons.ICONS.get(id, []))
	if not e.is_empty():
		out.glyph = str(e[0])
		out.mark = str(e[1])
		out.color = e[2]
		out.own = true


static var _titan_ids: PackedStringArray = []


## A titan's own material (CharacterScreen.titan_materials: his drops no other loot table gives).
static func _titan_material(id: String) -> bool:
	if _titan_ids.is_empty():
		_titan_ids = CharacterScreen.titan_materials()
	return _titan_ids.has(id)


## A weapon's forging: the id's suffix after its family ("weapon.axe_greatforged" -> "greatforged"; "" for the plain
## one).
static func forging_of(id: String) -> String:
	var tail := id.get_slice(".", 1)
	for f: String in FORGING:
		if f != "" and tail.ends_with("_" + f):
			return f
	return ""


static func _weapon(id: String, rec: Dictionary, out: Dictionary) -> void:
	out.category = "weapon"
	if WEAPONS.has(id):
		var w: Array = WEAPONS[id]
		out.glyph = str(w[0])
		out.head = str(w[1])
		out.color = w[2]
		out.rarity = int(w[3])
		out.mark = ""
		out.own = true
		return
	var fam := str(rec.get("family", "club"))
	var base := id.get_slice(".", 1).trim_suffix("_" + forging_of(id)) if forging_of(id) != "" else id.get_slice(".", 1)
	if not FAMILIES.has(fam) or base != fam:
		out.glyph = str(FAMILIES.get(fam, ["club"])[0]) if FAMILIES.has(fam) else "club"
		return   # an enemy's weapon: not the player's; the generic look
	var f: Array = FORGING[forging_of(id)]
	out.glyph = str(FAMILIES[fam][0])
	out.color = FAMILIES[fam][1]
	out.mark = str(f[0])
	out.rarity = int(f[1])
	out.head = str(f[2])
	out.own = true


static func _armour(id: String, rec: Dictionary, out: Dictionary) -> void:
	out.category = "armour"
	var s: Array = SETS.get(str(rec.get("set", "")), ["", IRON, 0, "iron"])
	out.color = s[1]
	out.rarity = int(s[2])
	out.mark = str(s[0])
	var slot := str(rec.get("slot", "chest"))
	if slot == "trinket":
		out.glyph = str(TRINKETS.get(id, "amulet_geode"))
	else:
		out.glyph = slot
		out.head = str(TROPHY_HEADS.get(id, s[3]))
	out.own = SETS.has(str(rec.get("set", ""))) and (slot != "trinket" or TRINKETS.has(id))


static func _ability(id: String, rec: Dictionary, out: Dictionary) -> void:
	var ult := str(rec.get("slot_kind", rec.get("kind", ""))) == "ultimate" or id == "ability.titan_surge"
	out.category = "ultimate" if ult else "ability"
	out.rarity = 4 if ult else 0
	if ABILITIES.has(id):
		var a: Array = ABILITIES[id]
		out.glyph = str(a[0])
		out.mark = str(a[1])
		out.color = a[2]
		out.own = true
		var m := str(a[1])
		if m.begins_with("rank"):
			out.rarity = maxi(int(out.rarity), int(m.substr(4)) - 1)


static func _talent(id: String, rec: Dictionary, out: Dictionary) -> void:
	out.category = "talent"
	var tree := str(rec.get("tree", ""))
	out.color = TREE_COLORS.get(tree, UiKit.TEXT)
	out.ground = TREE_GROUNDS.get(tree, Color(0.14, 0.14, 0.16))
	out.rarity = clampi(int(rec.get("tier", 1)) - 1, 0, 4)
	if TALENTS.has(id):
		out.glyph = str(TALENTS[id])
		out.mark = "tree_" + tree
		out.own = true


## What makes two icons look different: the glyph, its head, the mark and the colour (the frame and the ground follow
## the category, so they do not count).
static func signature(id: String) -> String:
	var s := spec(id)
	return "%s|%s|%s|%s" % [s.glyph, s.head, s.mark, (s.color as Color).to_html(false)]


## Everything the player can see an icon of: the weapons a giant can carry (those that grow with him), every armour
## piece, every item, the abilities a giant can learn (the progression's library, the talents' and the ancestries'),
## every talent.
static func all_ids() -> Array:
	var out: Array = []
	for rec: Dictionary in GameData.records_of_type("weapon"):
		if rec.has("scales_with_growth"):
			out.append(str(rec.id))
	for rec: Dictionary in GameData.records_of_type("armour"):
		if str(rec.get("slot", "")) != "":
			out.append(str(rec.id))
	for rec: Dictionary in GameData.records_of_type("item"):
		out.append(str(rec.id))
	for id: String in player_abilities():
		out.append(id)
	for rec: Dictionary in GameData.records_of_type("talent"):
		out.append(str(rec.id))
	out.sort()
	return out


## The abilities a giant can learn: the progression record's library, what the talents grant and replace with, and the
## ancestries' signatures.
static func player_abilities() -> Array:
	var ids := {}
	for rec: Dictionary in GameData.records_of_type("progression"):
		for a: Variant in rec.get("ability_library", []):
			ids[str(a)] = true
	for rec: Dictionary in GameData.records_of_type("talent"):
		for a: Variant in rec.get("grants", []):
			ids[str(a)] = true
		var rep: Variant = rec.get("replaces", {})
		if typeof(rep) == TYPE_DICTIONARY:
			for k: Variant in rep:
				ids[str(rep[k])] = true
	for rec: Dictionary in GameData.records_of_type("ancestry"):
		if str(rec.get("signature", "")) != "":
			ids[str(rec.signature)] = true
	var out: Array = ids.keys()
	out.sort()
	return out


## "Rare armour", "Legendary trophy"... (tooltips).
static func kind_line(id: String) -> String:
	var s := spec(id)
	return "%s %s" % [RARITY_NAMES[clampi(int(s.rarity), 0, 4)], str(CATEGORY_NAMES.get(str(s.category), "item")).to_lower()]
