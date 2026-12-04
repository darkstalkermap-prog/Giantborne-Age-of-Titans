class_name ItemIcon
extends Control
## A drawn icon for an inventory cell, an equipment slot, an ability or a talent (C3; H1 made every one its own: the
## spec is IconBook's, the drawing IconPaint's - no image files). `kind` is the glyph (IconBook.spec: the silhouette),
## `tint` its colour; the frame and ground show the category and rarity. An empty slot draws its slot's outline
## faintly. `count` > 1 prints "x3" at the bottom right, `fresh` a "NEW" tag, `tier` > 1 a reforged piece's pips;
## `refused` dims it (a drag that cannot land).
## U1: an ability, a talent or an ancestry is drawn as its picture (SkillPictures: the giant doing the move, framed in
## its family's colour) instead of a glyph, wherever it shows. C5: so is a material or a piece of gear that has a
## rendered still life (CraftPictures), framed in its rarity's colour.

const FRESH := Color(1.0, 0.82, 0.30)

## The glyph (IconBook / IconPaint.glyph) and its colour - kept as fields for the tests and the slots' outlines.
var kind := "item"
var tint := IconBook.IRON
var count := 0
var fresh := false
var empty := false
var framed := true
var tier := 0
var refused := false
var thing_id := ""
## U1: the thing's picture (SkillPictures), or null for a glyph.
var picture: Texture2D = null
## C5: the picture is a material's or a piece of gear's (CraftPictures): it is framed in the rarity's colour.
var crafted := false
var _spec: Dictionary = {}


static func of(id: String, p_count := 0, p_fresh := false) -> ItemIcon:
	var ic := ItemIcon.new()
	ic.set_thing(id, p_count, p_fresh)
	return ic


## An empty slot's outline ("weapon" draws a club's).
static func of_slot(slot: String) -> ItemIcon:
	var ic := ItemIcon.new()
	ic.set_empty_slot(slot)
	return ic


func set_thing(id: String, p_count := 0, p_fresh := false) -> void:
	thing_id = id
	picture = SkillPictures.texture_for(id)
	crafted = false
	if picture == null:
		picture = CraftPictures.texture_for(id)
		crafted = picture != null
	_spec = IconBook.spec(id)
	kind = str(_spec.glyph)
	tint = _spec.color
	count = p_count
	fresh = p_fresh
	empty = false
	queue_redraw()


func set_empty_slot(slot: String) -> void:
	thing_id = ""
	picture = null
	var g := "club" if slot == "weapon" else slot
	_spec = {"glyph": g, "mark": "", "color": Color(1, 1, 1, 0.3), "frame": "square", "rarity": 0, "head": ""}
	kind = g
	tint = Color(1, 1, 1, 0.22)
	empty = true
	count = 0
	fresh = false
	tier = 0
	queue_redraw()


func spec() -> Dictionary:
	return _spec


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(44, 44)


## The glyph for record `id` (IconBook.spec).
static func kind_of(id: String) -> String:
	return str(IconBook.spec(id).glyph)


## The colour for record `id` (IconBook.spec).
static func tint_of(id: String) -> Color:
	return IconBook.spec(id).color


func _draw() -> void:
	if _spec.is_empty():
		_spec = {"glyph": kind, "color": tint, "frame": "square", "rarity": 0, "mark": "", "head": ""}
	if picture != null and not empty:
		var ps := minf(size.x, size.y)
		var pr := Rect2((size - Vector2(ps, ps)) * 0.5, Vector2(ps, ps))
		draw_rect(pr, Color(0.06, 0.06, 0.07))
		draw_texture_rect(picture, pr, false)   # (the picture brings its own frame, in its family's colour)
		if crafted:   # C5: a material's or a piece's still life, framed in its rarity's colour
			var rim := IconBook.RARITY_COLORS[clampi(int(_spec.get("rarity", 0)), 0, 4)] as Color
			var w := maxf(1.5, ps * 0.035)
			draw_rect(pr.grow(-w * 0.5), Color(rim, 0.9), false, w)
			draw_rect(Rect2(pr.position + Vector2(ps * 0.12, ps - w * 2.2), Vector2(ps * 0.76, w * 0.9)), Color(rim, 0.65))
	else:
		var painter := IconPaint.new(self, Rect2(Vector2.ZERO, size), empty)
		painter.paint(_spec, framed)
	if refused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.02, 0.02, 0.55))
	var s := minf(size.x, size.y)
	var o := (size - Vector2(s, s)) * 0.5
	if tier > 1:
		for i in tier - 1:
			draw_circle(o + Vector2(s * (0.14 + i * 0.12), s * 0.86), maxf(2.0, s * 0.045), IconBook.GOLD)
	if count > 1:
		var fs := clampi(int(s * 0.24), 10, 15)
		HudKit.draw_text(self, o + Vector2(s - 4.0, s - 4.0) - Vector2(fs * 1.5, 0), "x%d" % count, fs, UiKit.TEXT)
	if fresh:
		draw_rect(Rect2(o + Vector2(2, 2), Vector2(28, 13)), FRESH)
		HudKit.draw_text(self, o + Vector2(4, 13), "NEW", 10, Color(0.1, 0.08, 0.02))
