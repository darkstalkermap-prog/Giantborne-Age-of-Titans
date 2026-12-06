extends RefCounted
## Schema module for "appearance_set" records (P42; plan M10 §2.3): one category of the giant's look
## (data/appearance/set_<category>.json), its options in the order the creator shows them. Loaded by
## DataValidator's registry (see data_validator.gd for the module contract).
##
##   {"schema_version": 1, "id": "appearance_set.hair", "type": "appearance_set", "category": "hair",
##    "display_name": "Hair", "options": [{"key": "long_back", "name": "Long, combed back",
##    "mesh": "Hair_long_back", "scalp_tint": 1.0, "default": true}, ...]}
##
## An option's id in a record is <category>.<key>. Every option has a key (unique in the set), a name,
## optionally "default": true and "requires": {"ancestry": <ancestry id>} (locked until that line is
## chosen); then the category's fields:
##   skin, ink, paintcolor, dye   color ("#rrggbb", sRGB)
##   eyes                         color, glow (0-1; the Stormborn eyes glow a little)
##   haircolor                    color, tip (the sun-bleached ends), natural (default true: Randomize
##                                picks a natural colour nine times in ten)
##   hair                         mesh (a giant index mesh id, "" for none), scalp_tint (0-1), length (0.3-1,
##                                optional: a shorter cut of the same mesh, P46)
##   beard                        mesh, stubble (0-1, the stubble mask), beard_tint (0-1, the skin under
##                                the cards takes the beard's colour)
##   tattoo, paint                design (a giant index design id), region (arms | chest | back | face)
##   scar                         design
##   mark                         design, color, glow (and requires: the line whose mark it is)
##   outfit                       slots (P53: slot -> a garment id of that slot; the slots left out are
##                                empty), garments (optional: M10's giant index garment ids, kept for the
##                                migration and checked against the slots), covers (M10's summary of the
##                                design regions its garments hide)
## The record v2's sets (P53; plan M11 §2.5, §2.6) and Part B's later ones (pre-declared here):
##   garment                      slot (one of Appearance.SLOTS), mesh (a giant index garment, or a garment mesh),
##                                material (cloth | leather | fur | metal), covers (the design regions it
##                                hides), hides_hair (all | top | none: a head garment's cut of the hair, P54)
##   metal                        color
##   build, face                  sliders from -1 to 1: low and high (optional) name the two ends
##   accessory                    slot (one of Appearance.ACCESSORY_SLOTS), mesh (a giant index mesh) (P54)
##   bead                         mesh (a giant index mesh; "" for none), color (optional) (P56)
##   garment, bead                npc (optional, P61): true for the rival giants' own pieces, worn by their looks
##                                only and never offered by the creator or Randomize (Appearance.is_npc)
##   garment, accessory           armour (optional, B1): true for a functional armour piece's look - worn only when
##                                the piece is (Armour.dress), never offered by the creator (Appearance.is_npc);
##                                a stone garment's own "color" (stone takes no dye)
##   garment                      part (optional, the gear pilot): the path of the piece's own glTF under
##                                assets/wardrobe/, skinned to the giant's bones, with its own painted material
##                                (material "painted": no dye); its mesh is then "" (it is no index mesh).
##                                part_limbs (optional): a top's sleeves, the faces over the arms as a second glTF
##                                there - drawn with the limbs (first person shows the arms, not the torso)
## Exactly one option is the default in every set except tattoo, paint, scar, mark, garment, accessory, build and
## face (none there).
## Cross-record rules (the presets against the sets, the default preset's choices) are
## Appearance.data_errors' (GameData, anchor P42); the index ids are checked by test_giant_look_real.

const U := preload("res://scripts/core/schemas/schema_util.gd")

const KEY_REGEX := "^[a-z][a-z0-9_]*$"
const PALETTES := ["skin", "eyes", "haircolor", "ink", "paintcolor", "dye", "mark"]


static func fields() -> Dictionary:
	return {
		"category": U.str_field(true, Appearance.ALL_CATEGORIES),
		"options": {"t": "array", "req": true, "items": "dict"},
	}


## The field specs of one option of `category`.
static func option_fields(category: String) -> Dictionary:
	var f := {
		"key": U.str_field(true),
		"name": U.str_field(true),
		"default": U.bool_field(),
		"requires": {"t": "dict", "fields": {"ancestry": U.ref("ancestry", true)}},
	}
	match category:
		"skin", "ink", "paintcolor", "dye":
			f["color"] = U.str_field(true)
		"eyes":
			f["color"] = U.str_field(true)
			f["glow"] = U.num(0.0, 1.0)
		"haircolor":
			f["color"] = U.str_field(true)
			f["tip"] = U.str_field(true)
			f["natural"] = U.bool_field()
		"hair":
			f["mesh"] = U.str_field(true)
			f["scalp_tint"] = U.num(0.0, 1.0, true)
			f["length"] = U.num(0.3, 1.0)   # P46: the share of its cards' length the style keeps (1 when absent)
		"beard":
			f["mesh"] = U.str_field(true)
			f["stubble"] = U.num(0.0, 1.0, true)
			f["beard_tint"] = U.num(0.0, 1.0, true)
			f["length"] = U.num(0.3, 1.0)   # P46: as the hair's
		"tattoo", "paint":
			f["design"] = U.str_field(true)
			f["region"] = U.str_field(true, Appearance.DESIGN_REGIONS)
		"scar":
			f["design"] = U.str_field(true)
		"mark":
			f["design"] = U.str_field(true)
			f["color"] = U.str_field(true)
			f["glow"] = U.num(0.0, 1.0)
		"outfit":
			var slots := {}
			for slot: String in Appearance.SLOTS:
				slots[slot] = U.str_field()
			f["slots"] = {"t": "dict", "req": true, "fields": slots}
			# look step 1: the dyes it puts on its slots (slot -> a dye of the garment's palette; Appearance.data_errors)
			f["dyes"] = {"t": "dict", "fields": slots.duplicate()}
			f["garments"] = {"t": "array", "items": "string"}
			f["covers"] = U.enum_array(Appearance.DESIGN_REGIONS)
		"garment":
			f["slot"] = U.str_field(true, Appearance.SLOTS)
			f["mesh"] = U.str_field(true)
			f["material"] = U.str_field(true, Appearance.MATERIALS)
			f["covers"] = U.enum_array(Appearance.DESIGN_REGIONS)
			f["hides_hair"] = U.str_field(false, ["all", "top", "none"])
			f["dye"] = U.str_field(false)   # the W33 look lane: its own dye or metal (Appearance.data_errors checks it)
			f["npc"] = {"t": "bool"}        # P61: the rival giants' own (Appearance.is_npc)
			f["armour"] = {"t": "bool"}     # B1: a functional armour piece's look (worn by the Equipment tab only)
			f["color"] = U.str_field()      # B1: a stone garment's own colour (it takes no dye)
			f["part"] = U.str_field()       # the gear pilot: a piece made outside the kit, the path of its own glTF
			f["part_limbs"] = U.str_field() # the gear pilot: a top's sleeves, a second glTF drawn with the limbs
		"metal":
			f["color"] = U.str_field(true)
		"build", "face":
			f["low"] = U.str_field()
			f["high"] = U.str_field()
		"accessory":
			f["slot"] = U.str_field(true, Appearance.ACCESSORY_SLOTS)
			f["mesh"] = U.str_field(true)
			f["material"] = U.str_field(false, Appearance.MATERIALS)
			f["armour"] = {"t": "bool"}     # B1: the Quarry set's heart-stone (worn by the Equipment tab only)
		"bead":
			f["mesh"] = U.str_field(true)
			f["color"] = U.str_field()
			f["npc"] = {"t": "bool"}        # P61: the rival giants' braided-beard rings (Appearance.is_npc)
	return f


static func semantic(d: Dictionary, ctx: String, out: Dictionary) -> void:
	var category := str(d.get("category", ""))
	var id: Variant = d.get("id")
	if typeof(id) == TYPE_STRING and category in Appearance.ALL_CATEGORIES and str(id) != Appearance.SET_PREFIX + category:
		out.errors.append("%s: the id of the %s set is '%s%s' (got '%s')" % [ctx, category, Appearance.SET_PREFIX,
			category, id])
	if not category in Appearance.ALL_CATEGORIES:
		return   # fields() reports the unknown category
	var opts: Variant = d.get("options")
	if typeof(opts) != TYPE_ARRAY:
		return
	if (opts as Array).is_empty():
		out.errors.append("%s.options: a set needs at least one option" % ctx)
		return
	var spec := option_fields(category)
	var re := RegEx.create_from_string(KEY_REGEX)
	var keys := {}
	var defaults := 0
	var i := 0
	for o: Variant in opts:
		var octx := "%s.options[%d]" % [ctx, i]
		i += 1
		if typeof(o) != TYPE_DICTIONARY:
			continue   # check_value reports it
		var opt: Dictionary = o
		U.check_fields(opt, spec, octx, out)
		var key := str(opt.get("key", ""))
		if typeof(opt.get("key")) == TYPE_STRING:
			if re.search(key) == null:
				out.errors.append("%s.key: '%s' must be lowercase letters, digits and underscores" % [octx, key])
			if keys.has(key):
				out.errors.append("%s.key: duplicate key '%s' in the %s set" % [octx, key, category])
			keys[key] = true
		if bool(opt.get("default", false)):
			defaults += 1
		for ckey: String in ["color", "tip"]:
			if typeof(opt.get(ckey)) == TYPE_STRING:
				_check_color(str(opt[ckey]), "%s.%s" % [octx, ckey], out)
		if category in ["tattoo", "paint", "scar", "mark"] and typeof(opt.get("design")) == TYPE_STRING and str(opt.design) == "":
			out.errors.append("%s.design: a design option names its giant index design" % octx)
		if category == "outfit" and typeof(opt.get("slots")) == TYPE_DICTIONARY:
			var worn := 0
			for slot: Variant in opt.slots:
				if typeof(opt.slots[slot]) == TYPE_STRING and str(opt.slots[slot]) != "":
					worn += 1
					if not str(opt.slots[slot]).begins_with("garment."):
						out.errors.append("%s.slots.%s: '%s' is not a garment id (garment.<key>)" % [octx, slot, opt.slots[slot]])
			if worn == 0:
				out.errors.append("%s.slots: an outfit shows at least one garment" % octx)
		var own_part := category == "garment" and typeof(opt.get("part")) == TYPE_STRING and str(opt.part) != ""
		if category in ["garment", "accessory"] and typeof(opt.get("mesh")) == TYPE_STRING and str(opt.mesh) == "" and not own_part:
			out.errors.append("%s.mesh: a %s names its giant index mesh" % [octx, category])
		if own_part and not (str(opt.part).begins_with(Appearance.PART_DIR) and str(opt.part).ends_with(".glb")):
			out.errors.append("%s.part: a piece's own glTF is a .glb under %s (got '%s')" % [octx, Appearance.PART_DIR, opt.part])
		if own_part and str(opt.get("mesh", "")) != "":
			out.errors.append("%s: a garment is an index mesh or a piece of its own (part), not both" % octx)
		if category == "garment" and typeof(opt.get("part_limbs")) == TYPE_STRING and str(opt.part_limbs) != "":
			if not own_part:
				out.errors.append("%s.part_limbs: sleeves belong to a piece of its own (part)" % octx)
			elif not (str(opt.part_limbs).begins_with(Appearance.PART_DIR) and str(opt.part_limbs).ends_with(".glb")):
				out.errors.append("%s.part_limbs: a piece's sleeves are a .glb under %s (got '%s')" % [octx, Appearance.PART_DIR, opt.part_limbs])
		if category == "mark" and Appearance.required_ancestry(opt) == "":
			out.errors.append("%s.requires: a mark belongs to a line (requires.ancestry)" % octx)
	if category in Appearance.NO_DEFAULT:
		if defaults > 0:
			out.errors.append("%s.options: the %s set has no default (an empty choice is its default)" % [ctx, category])
	elif defaults != 1:
		out.errors.append("%s.options: exactly one option of the %s set is the default (found %d)" % [ctx, category, defaults])


## "#rrggbb" only (sRGB, as every colour of the data).
static func _check_color(s: String, ctx: String, out: Dictionary) -> void:
	if s.length() != 7 or not s.begins_with("#") or not Color.html_is_valid(s):
		out.errors.append("%s: '%s' is not a colour (#rrggbb)" % [ctx, s])


static func required_ids() -> Dictionary:
	return {}
