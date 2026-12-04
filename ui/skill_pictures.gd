class_name SkillPictures
extends RefCounted
## U1 (docs/systems/U1.md §1.1, rule 1 "pictures first"): the picture of every ability, talent and ancestry - the
## game's own giant doing the move, rendered by tools/u1_picture_driver.gd and graded by tools/u1_pictures.py into
## assets/ui/pictures/<shot>.png. The same picture everywhere the thing is shown (ItemIcon draws it: the shrine's
## talents and abilities, the player screen's Abilities page; the HUD's hotbar).
##
##   an ability      its own shot (its id without "ability.")
##   a talent        the picture of the ability it teaches (effects.grants); a passive talent its own shot of
##                   TALENT_SHOTS - a move that shows what it gives (Heavy Hands a heavy blow, Tireless a run, ...)
##   an ancestry     ANCESTRY_SHOTS: its signature ability's picture (Unaligned: the giant standing as he is)

const DIR := "res://assets/ui/pictures/"
const TALENT_SHOTS := {
	"talent.destroyer_bloodied_fury": "pose_fury",
	"talent.destroyer_bone_breaker": "bone_breaker",
	"talent.destroyer_heavy_hands": "pose_heavy",
	"talent.destroyer_iron_grip": "boulder_hurl_right",
	"talent.destroyer_juggernaut": "shoulder_charge_right",
	"talent.destroyer_relentless": "pose_light",
	"talent.destroyer_titans_wrath": "titan_surge_low",
	"talent.guardian_grounded": "titan_stomp_low",
	"talent.guardian_mountains_heart": "pose_stand",
	"talent.guardian_protector": "ancestral_mend_front",
	"talent.guardian_steady_stance": "pose_block",
	"talent.guardian_stone_hide": "stone_skin_low",
	"talent.guardian_tireless": "pose_sprint",
	"talent.guardian_unyielding": "bulwark_right",
	"talent.primordial_kindled": "thunder_roar_right",
	"talent.primordial_quick_runes": "runic_bolt_right",
	"talent.primordial_regrowth": "primal_regrowth_low",
	"talent.primordial_runic_mind": "rune_lance_low",
	"talent.primordial_wellspring": "ancestral_mend_low",
	"talent.primordial_worldsong": "storm_call_right",
}
const ANCESTRY_SHOTS := {
	"ancestry.neutral": "pose_unaligned",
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
