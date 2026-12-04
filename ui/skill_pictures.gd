class_name SkillPictures
extends RefCounted
## U1 (docs/systems/U1.md §1.1, rule 1 "pictures first"): the picture of every ability, talent and ancestry - the
## game's own giant doing the move with what it does shown big (the stomp's shockwave, the sweep's trail, the ward's
## shell, ...), on its family's tone in a thin frame of its family's colour; rendered by tools/u1_picture_driver.gd
## and checked, graded and framed by tools/u1_pictures.py into assets/ui/pictures/<shot>.png. The same picture
## everywhere the thing is shown (ItemIcon draws it: the shrine's talents and abilities, the player screen's
## Abilities page; the HUD's hotbar).
##
##   an ability      its own shot (its id without "ability.")
##   a talent        the picture of the ability it teaches (effects.grants); a passive talent its own shot of
##                   TALENT_SHOTS - what it gives (Tireless a long run with its dust behind, Bone Breaker a shield
##                   splintering under the club, Mountain's Heart a glowing heart in his chest, ...)
##   an ancestry     ANCESTRY_SHOTS: its signature ability's picture (Unaligned: the giant as he is)

const DIR := "res://assets/ui/pictures/"
const TALENT_SHOTS := {
	"talent.destroyer_bloodied_fury": "talent_bloodied_fury",
	"talent.destroyer_bone_breaker": "talent_bone_breaker",
	"talent.destroyer_heavy_hands": "talent_heavy_hands",
	"talent.destroyer_iron_grip": "talent_iron_grip",
	"talent.destroyer_juggernaut": "talent_juggernaut",
	"talent.destroyer_relentless": "talent_relentless",
	"talent.destroyer_titans_wrath": "talent_titans_wrath",
	"talent.guardian_grounded": "talent_grounded",
	"talent.guardian_mountains_heart": "talent_mountains_heart",
	"talent.guardian_protector": "talent_protector",
	"talent.guardian_steady_stance": "talent_steady_stance",
	"talent.guardian_stone_hide": "talent_stone_hide",
	"talent.guardian_tireless": "talent_tireless",
	"talent.guardian_unyielding": "talent_unyielding",
	"talent.primordial_kindled": "talent_kindled",
	"talent.primordial_quick_runes": "talent_quick_runes",
	"talent.primordial_regrowth": "talent_regrowth",
	"talent.primordial_runic_mind": "talent_runic_mind",
	"talent.primordial_wellspring": "talent_wellspring",
	"talent.primordial_worldsong": "talent_worldsong",
}
const ANCESTRY_SHOTS := {
	"ancestry.neutral": "unaligned",
	"ancestry.stoneblood": "bedrock_ward",
	"ancestry.wildheart": "wild_surge",
	"ancestry.stormborn": "thunderhead",
}

static var _cache: Dictionary = {}


## The shot of ability, talent or ancestry `id` ("" for anything else).
static func shot_for(id: String) -> String:
	if id.begins_with("ability."):
		return id.trim_prefix("ability.")
	if id.begins_with("talent."):
		var grants: Variant = (Talents.record(id).get("effects", {}) as Dictionary).get("grants", []) \
			if typeof(Talents.record(id).get("effects")) == TYPE_DICTIONARY else []
		if typeof(grants) == TYPE_ARRAY and not (grants as Array).is_empty():
			return shot_for(str(grants[0]))
		return str(TALENT_SHOTS.get(id, ""))
	if id.begins_with("ancestry."):
		return str(ANCESTRY_SHOTS.get(id, ""))
	return ""


## The picture's path ("" when `id` has no shot).
static func path_for(id: String) -> String:
	var shot := shot_for(id)
	return DIR + shot + ".png" if shot != "" else ""


## The picture of `id`, or null (no shot, or no file: an enemy's action, an item).
static func texture_for(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var path := path_for(id)
	var tex: Texture2D = load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null
	_cache[id] = tex
	return tex


## The picture of `id` as a tile of the hotbar's atlas (SkillPictureAtlas: every picture at 64 px in one texture, so
## the HUD's slots draw them in one batch), or null.
static func hotbar_texture(id: String) -> Texture2D:
	var key := "hotbar|" + id
	if _cache.has(key):
		return _cache[key]
	var shot := shot_for(id)
	var tex: AtlasTexture = null
	if shot != "" and SkillPictureAtlas.INDEX.has(shot) and ResourceLoader.exists(SkillPictureAtlas.TEXTURE):
		var i := int(SkillPictureAtlas.INDEX[shot])
		var t := SkillPictureAtlas.TILE
		tex = AtlasTexture.new()
		tex.atlas = load(SkillPictureAtlas.TEXTURE) as Texture2D
		tex.region = Rect2((i % SkillPictureAtlas.COLUMNS) * t, (i / SkillPictureAtlas.COLUMNS) * t, t, t)
	_cache[key] = tex
	return tex
