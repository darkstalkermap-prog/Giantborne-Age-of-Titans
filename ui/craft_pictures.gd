class_name CraftPictures
extends RefCounted
## C5 (docs/systems/C5.md): the pictures of the materials and of the gear a forge makes - each a small still life
## rendered by tools/c5_icons.py (the thing modelled and lit the same way every time, on a dark warm ground) into
## assets/ui/craft/<name>.png, <name> the record id after its type ("item.hide" -> hide.png, "armour.charm_frost" ->
## charm_frost.png, "weapon.rime_maul" -> rime_maul.png). ItemIcon draws it wherever the thing shows (the bag, the
## worn slots, the forge, the Titans tab's materials), framed in its rarity's colour; a thing with no picture keeps
## its drawn glyph (IconBook / IconPaint).

const DIR := "res://assets/ui/craft/"

static var _cache: Dictionary = {}


## The picture's path for record `id` ("" for a thing that is not an item, an armour piece or a weapon).
static func path_for(id: String) -> String:
	for prefix: String in ["item.", "armour.", "weapon."]:
		if id.begins_with(prefix):
			return DIR + id.trim_prefix(prefix) + ".png"
	return ""


static func has_picture(id: String) -> bool:
	var p := path_for(id)
	return p != "" and ResourceLoader.exists(p)


## The picture of `id`, or null.
static func texture_for(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var tex: Texture2D = null
	if has_picture(id):
		tex = load(path_for(id)) as Texture2D
	_cache[id] = tex
	return tex
