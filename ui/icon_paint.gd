class_name IconPaint
extends RefCounted
## H1: draws an IconBook spec into a square of a CanvasItem (ItemIcon's _draw, the icon sheet): the category's ground
## and frame (square, round or hexagonal) in the rarity's colour, the glyph - the silhouette, outlined dark so it reads
## on any ground at 32-64 px - and the mark's badge. Shapes are in a unit square (0..1, y down). `empty` draws the
## glyph as a faint outline only (an empty equipment slot).

const OUTLINE := Color(0, 0, 0, 0.6)
const BADGE := Color(0.05, 0.05, 0.07, 0.92)

var ci: CanvasItem
## A dry run (no canvas item: tests): nothing is drawn, every polygon is checked instead - one that cannot be
## triangulated (it crosses itself) is named in `broken`.
var broken: PackedStringArray = []
var _glyph := ""
var o := Vector2.ZERO
var s := 48.0
var empty := false
var _fade := 1.0


func _init(p_ci: CanvasItem, rect: Rect2, p_empty := false) -> void:
	ci = p_ci
	s = minf(rect.size.x, rect.size.y)
	o = rect.position + (rect.size - Vector2(s, s)) * 0.5
	empty = p_empty


## Draws spec `sp` (IconBook.spec): the frame (unless `framed` is false), the glyph, the mark.
func paint(sp: Dictionary, framed := true) -> void:
	if framed and not empty:
		frame(str(sp.get("frame", "square")), sp.get("ground", Color(0.14, 0.14, 0.16)),
			IconBook.RARITY_COLORS[clampi(int(sp.get("rarity", 0)), 0, 4)])
	var c: Color = sp.get("color", IconBook.IRON)
	if empty:
		c = Color(1, 1, 1, 0.30)
	var inner := 0.12 if str(sp.get("frame", "square")) != "square" else 0.08
	var keep_o := o
	var keep_s := s
	o += Vector2(s, s) * inner
	s *= 1.0 - inner * 2.0
	if str(sp.get("mark", "")) == "glow" and not empty:
		circ(0.5, 0.5, 0.42, Color(c.r, c.g, c.b, 0.18))
		circ(0.5, 0.5, 0.32, Color(c.r, c.g, c.b, 0.22))
	glyph(str(sp.get("glyph", "item")), c, str(sp.get("head", "")))
	o = keep_o
	s = keep_s
	if not empty:
		mark(str(sp.get("mark", "")), c)


# --------------------------------------------------------------------------- primitives

func P(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		out.append(o + Vector2(float(flat[i]), float(flat[i + 1])) * s)
	return out


func poly(flat: Array, col: Color, outline := true) -> void:
	var pts := P(flat)
	if ci == null:
		if Geometry2D.triangulate_polygon(pts).is_empty():
			broken.append(_glyph)
		return
	if empty:
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, col, 1.5, true)
		return
	ci.draw_colored_polygon(pts, col)
	if outline:
		var loop2 := pts.duplicate()
		loop2.append(pts[0])
		ci.draw_polyline(loop2, OUTLINE, maxf(1.0, s * 0.022), true)


func circ(x: float, y: float, r: float, col: Color, outline := false) -> void:
	if ci == null:
		return
	if empty:
		ci.draw_arc(o + Vector2(x, y) * s, r * s, 0.0, TAU, 24, col, 1.5, true)
		return
	ci.draw_circle(o + Vector2(x, y) * s, r * s, col)
	if outline:
		ci.draw_arc(o + Vector2(x, y) * s, r * s, 0.0, TAU, 28, OUTLINE, maxf(1.0, s * 0.022), true)


func ring(x: float, y: float, r: float, w: float, col: Color, a0 := 0.0, a1 := TAU) -> void:
	if ci == null:
		return
	ci.draw_arc(o + Vector2(x, y) * s, r * s, a0, a1, 32, col, maxf(1.0, (0.012 if empty else w) * s), true)


func line(x1: float, y1: float, x2: float, y2: float, w: float, col: Color, outline := false) -> void:
	if ci == null:
		return
	var a := o + Vector2(x1, y1) * s
	var b := o + Vector2(x2, y2) * s
	if empty:
		ci.draw_line(a, b, col, 1.5, true)
		return
	if outline:
		ci.draw_line(a, b, OUTLINE, w * s + maxf(2.0, s * 0.04), true)
	ci.draw_line(a, b, col, w * s, true)


func rect(x: float, y: float, w: float, h: float, col: Color, outline := true) -> void:
	poly([x, y, x + w, y, x + w, y + h, x, y + h], col, outline)


## The category's ground and frame: a rounded square, a disc or a hexagon, its border in `rim` (the rarity).
func frame(shape: String, ground: Color, rim: Color) -> void:
	if ci == null:
		return
	var w := maxf(1.5, s * 0.05)
	match shape:
		"round":
			ci.draw_circle(o + Vector2(0.5, 0.5) * s, 0.47 * s, ground)
			ci.draw_arc(o + Vector2(0.5, 0.5) * s, 0.47 * s - w * 0.5, 0.0, TAU, 40, rim, w, true)
		"hex":
			var pts := PackedVector2Array()
			for i in 6:
				var a := PI / 6.0 + i * PI / 3.0
				pts.append(o + (Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.48) * s)
			ci.draw_colored_polygon(pts, ground)
			var loop := pts.duplicate()
			loop.append(pts[0])
			ci.draw_polyline(loop, rim, w, true)
		_:
			var sb := StyleBoxFlat.new()
			sb.bg_color = ground
			sb.border_color = rim
			sb.set_border_width_all(int(ceil(w)))
			sb.set_corner_radius_all(int(s * 0.12))
			sb.anti_aliasing = true
			ci.draw_style_box(sb, Rect2(o + Vector2(1, 1), Vector2(s - 2, s - 2)))
			# the rarity also as a corner bar (readable where the border is not)
			ci.draw_rect(Rect2(o + Vector2(s * 0.12, s - w * 1.6), Vector2(s * 0.76, w * 0.8)), Color(rim, 0.65))


# --------------------------------------------------------------------------- marks

## The badge in the bottom-right corner, or the rank chevrons in the top-left.
func mark(m: String, c: Color) -> void:
	if m == "" or m == "glow" or m.begins_with("tree_"):
		return
	var keep_o := o
	var keep_s := s
	if ci != null:
		ci.draw_circle(o + Vector2(0.80, 0.80) * s, 0.17 * s, BADGE)
		ci.draw_arc(o + Vector2(0.80, 0.80) * s, 0.17 * s, 0.0, TAU, 20, Color(1, 1, 1, 0.35), maxf(1.0, s * 0.02),
			true)
	o = o + Vector2(0.66, 0.66) * s
	s = s * 0.28
	var w := Color(0.95, 0.93, 0.88)
	if m.begins_with("rank"):   # an evolution: one gold chevron a rank above the first
		var n := int(m.substr(4)) - 1
		for i in n:
			var y := 0.62 - i * 0.3 + (n - 1) * 0.15
			poly([0.1, y + 0.1, 0.5, y - 0.18, 0.9, y + 0.1, 0.9, y + 0.3, 0.5, y + 0.02, 0.1, y + 0.3], IconBook.GOLD,
				false)
	match m:
		"claw":
			for i in 3:
				line(0.2 + i * 0.25, 0.15, 0.1 + i * 0.25, 0.85, 0.12, c.lightened(0.3))
		"rivets":
			for p: Vector2 in [Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.5, 0.72)]:
				circ(p.x, p.y, 0.15, IconBook.IRON.lightened(0.2))
		"chip":
			poly([0.15, 0.6, 0.35, 0.2, 0.75, 0.15, 0.9, 0.55, 0.6, 0.9, 0.25, 0.85], IconBook.ROCK, false)
		"boss":
			circ(0.5, 0.5, 0.36, IconBook.BRONZE)
			circ(0.5, 0.5, 0.14, IconBook.BRONZE.lightened(0.4))
		"leaf":
			poly([0.5, 0.05, 0.85, 0.45, 0.5, 0.95, 0.15, 0.45], IconBook.GREEN, false)
			line(0.5, 0.2, 0.5, 0.9, 0.06, IconBook.GREEN.darkened(0.5))
		"tower":
			poly([0.2, 0.95, 0.2, 0.25, 0.32, 0.25, 0.32, 0.1, 0.44, 0.1, 0.44, 0.25, 0.56, 0.25, 0.56, 0.1, 0.68, 0.1,
				0.68, 0.25, 0.8, 0.25, 0.8, 0.95], IconBook.STONE, false)
		"link":
			ring(0.36, 0.5, 0.22, 0.1, w)
			ring(0.64, 0.5, 0.22, 0.1, w)
		"flake":
			for k in 3:
				var a := k * PI / 3.0
				line(0.5 - cos(a) * 0.4, 0.5 - sin(a) * 0.4, 0.5 + cos(a) * 0.4, 0.5 + sin(a) * 0.4, 0.09, IconBook.ICE)
		"bolt":
			poly([0.55, 0.05, 0.2, 0.55, 0.45, 0.55, 0.35, 0.95, 0.8, 0.4, 0.55, 0.4, 0.7, 0.05], IconBook.SKY, false)
		"eye":
			poly([0.05, 0.5, 0.5, 0.2, 0.95, 0.5, 0.5, 0.8], w, false)
			circ(0.5, 0.5, 0.17, Color(0.1, 0.08, 0.05))
		"flame":
			poly([0.5, 0.02, 0.8, 0.5, 0.7, 0.9, 0.3, 0.9, 0.2, 0.5, 0.4, 0.45], IconBook.EMBER, false)
			poly([0.5, 0.4, 0.62, 0.7, 0.5, 0.85, 0.38, 0.7], IconBook.AMBER, false)
		"bands":
			rect(0.1, 0.28, 0.8, 0.14, w, false)
			rect(0.1, 0.58, 0.8, 0.14, w, false)
		"titan":
			poly([0.1, 0.6, 0.3, 0.2, 0.7, 0.15, 0.92, 0.5, 0.7, 0.9, 0.25, 0.88], IconBook.ROCK, false)
			line(0.3, 0.5, 0.7, 0.55, 0.06, Color(0.2, 0.18, 0.15))
		"rime":
			for k in 3:
				poly([0.15 + k * 0.25, 0.15, 0.35 + k * 0.25, 0.15, 0.25 + k * 0.25, 0.9], IconBook.ICE, false)
		"great":
			poly([0.1, 0.55, 0.5, 0.15, 0.9, 0.55, 0.75, 0.55, 0.5, 0.33, 0.25, 0.55], w, false)
			poly([0.1, 0.9, 0.5, 0.5, 0.9, 0.9, 0.75, 0.9, 0.5, 0.68, 0.25, 0.9], w, false)
		"weave":   # the Wayfarer set: a cloth's weave
			for k in 3:
				line(0.2 + k * 0.3, 0.12, 0.2 + k * 0.3, 0.88, 0.1, Color(0.82, 0.76, 0.6))
				line(0.12, 0.2 + k * 0.3, 0.88, 0.2 + k * 0.3, 0.1, Color(0.6, 0.54, 0.4))
		"stitch":  # the Tanner's set: a seam
			line(0.12, 0.5, 0.88, 0.5, 0.06, c.lightened(0.3))
			for k in 4:
				line(0.18 + k * 0.2, 0.32, 0.18 + k * 0.2, 0.68, 0.07, w)
		"fang":    # the Bonewright set: a bone fang
			poly([0.3, 0.12, 0.7, 0.12, 0.6, 0.5, 0.5, 0.92, 0.4, 0.5], IconBook.BONE, false)
		"anvil":   # the Plate set: the smith's anvil
			poly([0.08, 0.26, 0.78, 0.26, 0.92, 0.36, 0.66, 0.46, 0.62, 0.64, 0.8, 0.86, 0.2, 0.86, 0.38, 0.64, 0.34, 0.46,
				0.08, 0.4], w, false)
		"high":
			var star := []
			for k in 10:
				var a := -PI / 2.0 + k * PI / 5.0
				var r := 0.45 if k % 2 == 0 else 0.2
				star.append_array([0.5 + cos(a) * r, 0.52 + sin(a) * r])
			poly(star, IconBook.GOLD, false)
	o = keep_o
	s = keep_s


# --------------------------------------------------------------------------- glyphs

## The glyph `g` in colour `c`; `head` varies a weapon's head or an armour piece's set cut.
func glyph(g: String, c: Color, head := "") -> void:
	_glyph = g + ("/" + head if head != "" else "")
	var dk := c.darkened(0.42)
	var lt := c.lightened(0.32)
	if empty:
		dk = c
		lt = c
	match g:
		# ---- weapons
		"club":
			line(0.18, 0.86, 0.56, 0.42, 0.1, IconBook.WOOD, true)
			var k := 1.18 if head == "great" else 1.0
			poly(_scaled([0.46, 0.44, 0.52, 0.2, 0.7, 0.08, 0.88, 0.18, 0.88, 0.4, 0.7, 0.54], 0.7, 0.3, k), c)
			_head_trim(head, 0.7, 0.3, k, c)
			if head != "stone":
				circ(0.64, 0.24, 0.035, dk)
				circ(0.76, 0.38, 0.03, dk)
		"sword":
			var k := 1.12 if head == "great" else 1.0
			poly(_scaled([0.3, 0.64, 0.8, 0.12, 0.88, 0.1, 0.86, 0.2, 0.36, 0.7], 0.6, 0.4, k), lt)
			line(0.2, 0.56, 0.42, 0.8, 0.06, dk, true)
			line(0.13, 0.88, 0.3, 0.7, 0.07, IconBook.WOOD, true)
			circ(0.11, 0.9, 0.045, dk)
			_head_trim(head, 0.62, 0.38, k, c)
		"longsword":
			poly([0.26, 0.68, 0.78, 0.1, 0.9, 0.06, 0.88, 0.2, 0.36, 0.76], lt)
			line(0.3, 0.66, 0.82, 0.12, 0.025, dk)
			line(0.14, 0.58, 0.44, 0.88, 0.07, IconBook.GOLD, true)
			line(0.1, 0.92, 0.28, 0.74, 0.07, Color(0.3, 0.22, 0.2), true)
			ring(0.5, 0.5, 0.08, 0.03, IconBook.GOLD)
		"axe":
			line(0.2, 0.9, 0.64, 0.14, 0.07, IconBook.WOOD, true)
			var k := 1.2 if head == "great" else 1.0
			poly(_scaled([0.54, 0.2, 0.76, 0.06, 0.92, 0.3, 0.84, 0.52, 0.62, 0.38], 0.72, 0.3, k), c)
			_head_trim(head, 0.74, 0.3, k, c)
		"greataxe":
			line(0.22, 0.92, 0.62, 0.12, 0.07, Color(0.3, 0.22, 0.18), true)
			poly([0.52, 0.22, 0.72, 0.04, 0.9, 0.24, 0.8, 0.5, 0.6, 0.36], c)
			poly([0.52, 0.22, 0.34, 0.1, 0.24, 0.3, 0.42, 0.42, 0.58, 0.34], c)
			circ(0.56, 0.28, 0.05, IconBook.GOLD)
		"hammer":
			line(0.22, 0.9, 0.58, 0.32, 0.07, IconBook.WOOD, true)
			var k := 1.2 if head == "great" else 1.0
			poly(_scaled([0.38, 0.26, 0.6, 0.08, 0.88, 0.38, 0.66, 0.56], 0.63, 0.32, k), c)
			_head_trim(head, 0.63, 0.32, k, c)
		"bellhammer":
			line(0.22, 0.9, 0.54, 0.38, 0.07, IconBook.WOOD, true)
			poly([0.42, 0.42, 0.46, 0.2, 0.6, 0.08, 0.76, 0.12, 0.86, 0.3, 0.84, 0.5, 0.66, 0.58], c)
			circ(0.62, 0.36, 0.06, dk)
			ring(0.64, 0.32, 0.2, 0.03, lt, -2.4, 0.4)
		"maul":
			line(0.3, 0.92, 0.5, 0.48, 0.09, IconBook.WOOD if head != "ember" else Color(0.2, 0.18, 0.18), true)
			var big := 1.15 if head == "great" else 1.0
			poly(_scaled([0.22, 0.24, 0.5, 0.08, 0.86, 0.22, 0.86, 0.5, 0.56, 0.62, 0.22, 0.5], 0.54, 0.35, big), c)
			_head_trim(head, 0.54, 0.35, big, c)
		"bar":
			line(0.16, 0.86, 0.84, 0.14, 0.11, c, true)
			for t: float in [0.3, 0.5, 0.7]:
				circ(0.16 + 0.68 * t, 0.86 - 0.72 * t, 0.04, lt)
			ring(0.12, 0.9, 0.07, 0.035, lt)
		"fists":
			var k := 1.1 if head == "great" else 1.0
			poly(_scaled([0.2, 0.42, 0.8, 0.42, 0.84, 0.74, 0.62, 0.86, 0.3, 0.86, 0.16, 0.72], 0.5, 0.6, k), c)
			for i in 4:
				circ(0.29 + i * 0.14, 0.38, 0.075 * k, lt, true)
			line(0.22, 0.6, 0.62, 0.6, 0.04, dk)
			_head_trim(head, 0.5, 0.55, k, c)
		"tree":
			line(0.5, 0.92, 0.5, 0.42, 0.11, Color(0.42, 0.28, 0.16), true)
			line(0.5, 0.92, 0.36, 0.98, 0.05, Color(0.42, 0.28, 0.16))
			line(0.5, 0.92, 0.66, 0.98, 0.05, Color(0.42, 0.28, 0.16))
			if head == "pine":
				poly([0.5, 0.04, 0.8, 0.44, 0.66, 0.44, 0.84, 0.7, 0.16, 0.7, 0.34, 0.44, 0.2, 0.44], c)
			else:
				circ(0.36, 0.36, 0.17, c, true)
				circ(0.64, 0.34, 0.18, c, true)
				circ(0.5, 0.2, 0.18, c, true)
				circ(0.5, 0.44, 0.16, c)
		# ---- armour
		"head":
			_helm(head, c, dk, lt)
		"shoulders":
			_shoulders(head, c, dk, lt)
		"chest":
			poly([0.2, 0.2, 0.38, 0.14, 0.5, 0.22, 0.62, 0.14, 0.8, 0.2, 0.76, 0.86, 0.24, 0.86], c)
			_trim(head, Rect2(0.28, 0.3, 0.44, 0.5), c, dk, lt)
		"arms":
			poly([0.12, 0.3, 0.42, 0.22, 0.46, 0.8, 0.2, 0.84], c)
			poly([0.58, 0.22, 0.88, 0.3, 0.8, 0.84, 0.54, 0.8], c)
			_trim(head, Rect2(0.18, 0.36, 0.24, 0.4), c, dk, lt)
			_trim(head, Rect2(0.58, 0.36, 0.24, 0.4), c, dk, lt)
		"waist":
			rect(0.1, 0.28, 0.8, 0.18, c)
			poly([0.16, 0.46, 0.46, 0.46, 0.42, 0.86, 0.2, 0.84], dk)
			poly([0.54, 0.46, 0.84, 0.46, 0.8, 0.84, 0.58, 0.86], dk)
			rect(0.43, 0.26, 0.14, 0.22, lt)
			_trim(head, Rect2(0.18, 0.5, 0.64, 0.3), c, dk, lt)
		"legs":
			poly([0.18, 0.1, 0.44, 0.1, 0.44, 0.9, 0.22, 0.9], c)
			poly([0.56, 0.1, 0.82, 0.1, 0.78, 0.9, 0.56, 0.9], c)
			_trim(head, Rect2(0.22, 0.2, 0.18, 0.62), c, dk, lt)
			_trim(head, Rect2(0.6, 0.2, 0.18, 0.62), c, dk, lt)
		"trinket":
			ring(0.5, 0.5, 0.26, 0.06, c)
		"amulet_keystone", "amulet_heart", "amulet_crystal", "amulet_geode", "amulet_lodestone", "amulet_wood":
			ring(0.5, 0.3, 0.26, 0.035, Color(0.82, 0.74, 0.5), PI, TAU)
			line(0.24, 0.3, 0.38, 0.5, 0.035, Color(0.82, 0.74, 0.5))
			line(0.76, 0.3, 0.62, 0.5, 0.035, Color(0.82, 0.74, 0.5))
			var gem: String = {"amulet_keystone": "keystone", "amulet_heart": "heart", "amulet_crystal": "crystal",
				"amulet_geode": "geode", "amulet_lodestone": "lodestone", "amulet_wood": "heart"}[g]
			var gc := c
			match g:
				"amulet_heart":
					gc = IconBook.EMBER
				"amulet_crystal":
					gc = IconBook.ICE
				"amulet_wood":
					gc = Color(0.5, 0.32, 0.2)
				"amulet_lodestone":
					gc = Color(0.34, 0.36, 0.4)
			_sub(gem, gc, 0.24, 0.42, 0.52)
		"ring_band":
			ring(0.5, 0.55, 0.28, 0.12, c)
			for i in 4:
				circ(0.5 + cos(i * PI / 2.0 + 0.4) * 0.28, 0.55 + sin(i * PI / 2.0 + 0.4) * 0.28, 0.05, lt)
		"torc_worn":
			ring(0.5, 0.52, 0.3, 0.1, IconBook.GOLD, -1.1, 4.25)
			circ(0.5 + cos(-1.1) * 0.3, 0.52 + sin(-1.1) * 0.3, 0.08, c)
			circ(0.5 + cos(4.25) * 0.3, 0.52 + sin(4.25) * 0.3, 0.08, c)
			ring(0.5, 0.52, 0.3, 0.025, dk, -1.0, 4.1)
		"signet":
			ring(0.5, 0.62, 0.24, 0.09, c)
			poly([0.32, 0.2, 0.68, 0.2, 0.72, 0.42, 0.28, 0.42], lt)
			circ(0.5, 0.31, 0.06, dk)
		# ---- items
		"drop":
			poly([0.5, 0.08, 0.72, 0.46, 0.74, 0.66, 0.62, 0.84, 0.38, 0.84, 0.26, 0.66, 0.28, 0.46], c)
			circ(0.42, 0.58, 0.06, lt)
		"armring":
			ring(0.5, 0.5, 0.3, 0.14, c)
			ring(0.5, 0.5, 0.3, 0.03, lt, 3.6, 5.6)
			for i in 6:
				circ(0.5 + cos(i * PI / 3.0) * 0.3, 0.5 + sin(i * PI / 3.0) * 0.3, 0.035, dk)
		"banner":
			line(0.24, 0.08, 0.24, 0.94, 0.05, IconBook.WOOD, true)
			poly([0.27, 0.12, 0.84, 0.12, 0.84, 0.62, 0.56, 0.52, 0.27, 0.62], c)
			circ(0.55, 0.34, 0.08, IconBook.GOLD)
		"cairn":
			poly([0.2, 0.86, 0.26, 0.68, 0.74, 0.68, 0.82, 0.86], dk)
			poly([0.3, 0.68, 0.36, 0.5, 0.66, 0.5, 0.7, 0.68], c)
			poly([0.14, 0.46, 0.5, 0.3, 0.86, 0.46, 0.5, 0.5], lt)
		"heart":
			poly([0.5, 0.88, 0.14, 0.5, 0.14, 0.3, 0.3, 0.16, 0.5, 0.26, 0.7, 0.16, 0.86, 0.3, 0.86, 0.5], c)
			poly([0.5, 0.7, 0.32, 0.5, 0.38, 0.34, 0.5, 0.42], lt, false)
		"horn":
			poly([0.14, 0.86, 0.24, 0.6, 0.42, 0.36, 0.64, 0.18, 0.88, 0.1, 0.72, 0.28, 0.54, 0.5, 0.34, 0.86], c)
			poly([0.72, 0.18, 0.88, 0.1, 0.8, 0.24], IconBook.EMBER, false)
		"slag":
			poly([0.12, 0.6, 0.2, 0.34, 0.4, 0.26, 0.56, 0.32, 0.76, 0.24, 0.9, 0.44, 0.84, 0.72, 0.56, 0.8, 0.3, 0.78],
				c)
			for p: Vector2 in [Vector2(0.34, 0.5), Vector2(0.6, 0.56), Vector2(0.72, 0.4)]:
				circ(p.x, p.y, 0.05, IconBook.EMBER.darkened(0.2))
		"crown":
			poly([0.12, 0.78, 0.12, 0.36, 0.3, 0.54, 0.5, 0.24, 0.7, 0.54, 0.88, 0.36, 0.88, 0.78], c)
			rect(0.12, 0.66, 0.76, 0.12, dk)
			for x: float in [0.3, 0.5, 0.7]:
				circ(x, 0.72, 0.035, IconBook.GOLD)
		"plate":
			poly([0.14, 0.3, 0.4, 0.16, 0.86, 0.22, 0.82, 0.74, 0.5, 0.86, 0.18, 0.7], c)
			for p: Vector2 in [Vector2(0.3, 0.4), Vector2(0.6, 0.34), Vector2(0.44, 0.62), Vector2(0.7, 0.62)]:
				circ(p.x, p.y, 0.04, dk)
		"chain":
			for i in 3:
				var x := 0.24 + i * 0.26
				var y := 0.7 - i * 0.2
				ring(x, y, 0.14, 0.07, c)
		"tablet":
			poly([0.22, 0.86, 0.22, 0.26, 0.36, 0.12, 0.64, 0.12, 0.78, 0.26, 0.78, 0.86], c)
			for i in 4:
				line(0.32, 0.34 + i * 0.12, 0.68, 0.34 + i * 0.12, 0.03, dk)
		"crystal":
			poly([0.5, 0.06, 0.74, 0.3, 0.68, 0.82, 0.5, 0.94, 0.32, 0.82, 0.26, 0.3], c)
			poly([0.5, 0.06, 0.58, 0.3, 0.5, 0.8, 0.42, 0.3], lt, false)
		"strap":
			poly([0.12, 0.66, 0.3, 0.3, 0.5, 0.22, 0.7, 0.3, 0.88, 0.66, 0.78, 0.7, 0.64, 0.4, 0.5, 0.36, 0.36, 0.4,
				0.22, 0.7], c)
			for p: Vector2 in [Vector2(0.26, 0.52), Vector2(0.5, 0.29), Vector2(0.74, 0.52)]:
				circ(p.x, p.y, 0.035, lt)
		"torc":
			ring(0.5, 0.5, 0.32, 0.08, c, -1.2, 4.35)
			ring(0.5, 0.5, 0.32, 0.03, dk, -1.0, 4.1)
			circ(0.5 + cos(-1.2) * 0.32, 0.5 + sin(-1.2) * 0.32, 0.07, lt)
			circ(0.5 + cos(4.35) * 0.32, 0.5 + sin(4.35) * 0.32, 0.07, lt)
		"pelt":
			poly([0.28, 0.12, 0.5, 0.2, 0.72, 0.12, 0.84, 0.36, 0.78, 0.66, 0.86, 0.86, 0.62, 0.78, 0.5, 0.88, 0.38, 0.78,
				0.14, 0.86, 0.22, 0.66, 0.16, 0.36], c)
			if c.g > c.r * 0.9:   # the King's hide: scarred
				line(0.32, 0.36, 0.6, 0.62, 0.035, dk)
				line(0.6, 0.3, 0.42, 0.56, 0.035, dk)
			else:
				line(0.5, 0.26, 0.5, 0.76, 0.03, dk)
		"tusk":
			poly([0.16, 0.84, 0.22, 0.6, 0.36, 0.38, 0.56, 0.2, 0.86, 0.1, 0.66, 0.26, 0.5, 0.46, 0.38, 0.7, 0.34, 0.9], c)
			line(0.2, 0.86, 0.36, 0.9, 0.05, Color(0.5, 0.2, 0.18))
			line(0.36, 0.56, 0.5, 0.36, 0.025, dk)
		"shard":
			poly([0.2, 0.9, 0.36, 0.4, 0.62, 0.06, 0.7, 0.34, 0.54, 0.9], c)
			line(0.4, 0.82, 0.6, 0.18, 0.03, lt)
		"spike":
			poly([0.4, 0.9, 0.42, 0.5, 0.5, 0.06, 0.58, 0.5, 0.6, 0.9], c)
			rect(0.34, 0.72, 0.32, 0.1, IconBook.GOLD)
		"ingot":
			poly([0.14, 0.6, 0.28, 0.4, 0.86, 0.4, 0.72, 0.6], lt)
			poly([0.14, 0.6, 0.72, 0.6, 0.72, 0.74, 0.14, 0.74], c)
			poly([0.72, 0.6, 0.86, 0.4, 0.86, 0.54, 0.72, 0.74], dk)
		"ingots":
			for k in 2:
				var y := 0.2 * k
				poly([0.1 + k * 0.1, 0.5 + y, 0.22 + k * 0.1, 0.34 + y, 0.74 + k * 0.1, 0.34 + y, 0.62 + k * 0.1,
					0.5 + y], lt)
				poly([0.1 + k * 0.1, 0.5 + y, 0.62 + k * 0.1, 0.5 + y, 0.62 + k * 0.1, 0.6 + y, 0.1 + k * 0.1, 0.6 + y], c)
			poly([0.44, 0.14, 0.5, 0.26, 0.56, 0.14, 0.5, 0.06], IconBook.GOLD, false)
		"book":
			poly([0.2, 0.16, 0.76, 0.16, 0.8, 0.86, 0.24, 0.86], c)
			rect(0.24, 0.16, 0.08, 0.7, dk, false)
			rect(0.74, 0.22, 0.06, 0.6, Color(0.92, 0.88, 0.76), false)
			circ(0.53, 0.48, 0.1, IconBook.GOLD)
		"bell":
			poly([0.5, 0.12, 0.66, 0.2, 0.72, 0.5, 0.86, 0.76, 0.14, 0.76, 0.28, 0.5, 0.34, 0.2], c)
			circ(0.5, 0.82, 0.07, dk)
			line(0.46, 0.08, 0.54, 0.08, 0.06, dk)
			line(0.2, 0.68, 0.8, 0.68, 0.03, lt)
		"knot":
			ring(0.38, 0.42, 0.18, 0.08, c)
			ring(0.62, 0.42, 0.18, 0.08, c)
			ring(0.5, 0.64, 0.18, 0.08, c)
		"circlet":
			ring(0.5, 0.56, 0.32, 0.1, c, PI, TAU)
			poly([0.18, 0.56, 0.82, 0.56, 0.82, 0.68, 0.18, 0.68], c)
			for x: float in [0.28, 0.5, 0.72]:
				circ(x, 0.62, 0.04, dk)
			poly([0.4, 0.26, 0.5, 0.1, 0.6, 0.26], dk)
		"ore":
			poly([0.14, 0.6, 0.24, 0.3, 0.52, 0.2, 0.8, 0.3, 0.88, 0.6, 0.66, 0.82, 0.32, 0.8], Color(0.42, 0.38, 0.34))
			for p: Vector2 in [Vector2(0.36, 0.46), Vector2(0.6, 0.38), Vector2(0.56, 0.64), Vector2(0.74, 0.54)]:
				poly([p.x - 0.06, p.y, p.x, p.y - 0.06, p.x + 0.06, p.y, p.x, p.y + 0.06], c.lightened(0.3), false)
		"geode":
			circ(0.5, 0.52, 0.36, c, true)
			circ(0.5, 0.52, 0.18, dk)
			line(0.28, 0.24, 0.46, 0.5, 0.03, dk)
			line(0.46, 0.5, 0.4, 0.84, 0.03, dk)
		"slab":
			poly([0.12, 0.4, 0.62, 0.24, 0.9, 0.42, 0.4, 0.6], lt)
			poly([0.12, 0.4, 0.4, 0.6, 0.4, 0.78, 0.12, 0.58], dk)
			poly([0.4, 0.6, 0.9, 0.42, 0.9, 0.6, 0.4, 0.78], c)
			line(0.26, 0.5, 0.26, 0.68, 0.04, IconBook.DARK_IRON)
			line(0.66, 0.51, 0.66, 0.7, 0.04, IconBook.DARK_IRON)
		"tine":
			line(0.5, 0.92, 0.5, 0.46, 0.08, c, true)
			line(0.5, 0.5, 0.24, 0.12, 0.07, c, true)
			line(0.5, 0.5, 0.78, 0.12, 0.07, c, true)
			line(0.5, 0.5, 0.5, 0.08, 0.07, c, true)
		"lodestone":
			poly([0.2, 0.56, 0.3, 0.26, 0.6, 0.16, 0.82, 0.36, 0.8, 0.7, 0.5, 0.86, 0.26, 0.76], c)
			for i in 3:
				line(0.22, 0.36 + i * 0.16, 0.82, 0.3 + i * 0.18, 0.03, IconBook.COPPER)
			circ(0.52, 0.52, 0.06, IconBook.SKY)
		"sack":
			poly([0.36, 0.22, 0.64, 0.22, 0.58, 0.34, 0.8, 0.56, 0.72, 0.86, 0.28, 0.86, 0.2, 0.56, 0.42, 0.34], c)
			line(0.38, 0.3, 0.62, 0.3, 0.04, dk)
			poly([0.42, 0.22, 0.5, 0.08, 0.58, 0.22], dk)
		"cloth_bolt":   # a bolt of homespun, its loose end unrolled
			poly([0.14, 0.62, 0.52, 0.62, 0.86, 0.86, 0.46, 0.86], dk)
			poly([0.14, 0.3, 0.6, 0.3, 0.6, 0.62, 0.14, 0.62], c)
			circ(0.6, 0.46, 0.16, lt, true)
			ring(0.6, 0.46, 0.08, 0.02, dk)
			for k in 3:
				line(0.2 + k * 0.12, 0.32, 0.2 + k * 0.12, 0.6, 0.015, dk)
		"bone":
			line(0.26, 0.74, 0.74, 0.26, 0.11, c, true)
			for p: Vector2 in [Vector2(0.18, 0.74), Vector2(0.26, 0.84), Vector2(0.74, 0.16), Vector2(0.84, 0.26)]:
				circ(p.x, p.y, 0.09, c, true)
		"block":
			poly([0.2, 0.34, 0.5, 0.2, 0.82, 0.34, 0.52, 0.48], lt)
			poly([0.2, 0.34, 0.52, 0.48, 0.52, 0.86, 0.2, 0.72], c)
			poly([0.52, 0.48, 0.82, 0.34, 0.82, 0.72, 0.52, 0.86], dk)
		"bark":
			poly([0.24, 0.12, 0.76, 0.18, 0.84, 0.5, 0.74, 0.88, 0.22, 0.84, 0.16, 0.48], c)
			for i in 3:
				line(0.32 + i * 0.16, 0.2, 0.3 + i * 0.18, 0.82, 0.03, dk)
			circ(0.66, 0.6, 0.05, IconBook.AMBER)
		"log":
			poly([0.12, 0.42, 0.66, 0.3, 0.72, 0.62, 0.18, 0.74], c)
			circ(0.7, 0.46, 0.17, lt, true)
			ring(0.7, 0.46, 0.1, 0.025, dk)
			circ(0.7, 0.46, 0.03, IconBook.AMBER)
		"keystone":
			poly([0.2, 0.16, 0.8, 0.16, 0.66, 0.86, 0.34, 0.86], c)
			line(0.32, 0.3, 0.68, 0.3, 0.03, dk)
		"planks":
			for k in 3:
				var y := 0.3 + k * 0.16
				poly([0.12, y, 0.86, y - 0.06, 0.88, y + 0.06, 0.14, y + 0.12], c if k != 1 else lt)
		# ---- abilities and talents
		"stomp":
			poly([0.34, 0.18, 0.58, 0.18, 0.64, 0.56, 0.78, 0.62, 0.78, 0.74, 0.3, 0.74, 0.3, 0.5], c)
			ring(0.54, 0.84, 0.36, 0.04, lt, PI + 0.4, TAU - 0.4)
		"quake":
			poly([0.34, 0.08, 0.56, 0.08, 0.6, 0.4, 0.72, 0.46, 0.72, 0.56, 0.3, 0.56, 0.3, 0.36], c)
			poly([0.1, 0.72, 0.36, 0.66, 0.46, 0.8, 0.6, 0.66, 0.9, 0.72, 0.6, 0.76, 0.46, 0.94, 0.36, 0.76], lt)
		"sweep":
			ring(0.5, 0.62, 0.36, 0.1, c, PI + 0.3, TAU - 0.3)
			poly([0.78, 0.34, 0.92, 0.44, 0.76, 0.5], c)
			line(0.5, 0.62, 0.5, 0.9, 0.06, lt)
		"stoneskin":
			poly([0.5, 0.08, 0.82, 0.2, 0.78, 0.6, 0.5, 0.9, 0.22, 0.6, 0.18, 0.2], c)
			line(0.32, 0.36, 0.5, 0.5, 0.03, IconBook.SLAG)
			line(0.5, 0.5, 0.66, 0.34, 0.03, IconBook.SLAG)
			line(0.5, 0.5, 0.5, 0.74, 0.03, IconBook.SLAG)
		"grip":
			poly([0.24, 0.4, 0.72, 0.36, 0.8, 0.56, 0.7, 0.8, 0.34, 0.82, 0.2, 0.62], c)
			for i in 4:
				line(0.3 + i * 0.12, 0.36, 0.3 + i * 0.12, 0.2, 0.08, c, true)
			ring(0.5, 0.6, 0.12, 0.04, dk)
		"grip_iron":
			poly([0.24, 0.4, 0.72, 0.36, 0.8, 0.56, 0.7, 0.8, 0.34, 0.82, 0.2, 0.62], c)
			rect(0.2, 0.5, 0.62, 0.1, IconBook.IRON)
			for i in 4:
				line(0.3 + i * 0.12, 0.36, 0.3 + i * 0.12, 0.22, 0.08, c, true)
		"hurl":
			circ(0.66, 0.34, 0.2, c, true)
			line(0.64, 0.3, 0.74, 0.4, 0.03, dk)
			ring(0.66, 0.86, 0.56, 0.03, lt, PI + 0.5, PI + 1.3)
			circ(0.16, 0.84, 0.05, lt)
		"bolt_rune":
			line(0.12, 0.88, 0.5, 0.5, 0.05, Color(c, 0.6))
			poly([0.48, 0.18, 0.86, 0.18, 0.86, 0.56, 0.48, 0.56], c)
			line(0.58, 0.26, 0.58, 0.48, 0.035, Color(0.1, 0.06, 0.16))
			line(0.58, 0.3, 0.76, 0.42, 0.035, Color(0.1, 0.06, 0.16))
		"lance":
			poly([0.1, 0.9, 0.7, 0.24, 0.9, 0.1, 0.76, 0.3, 0.16, 0.92], c)
			poly([0.7, 0.24, 0.9, 0.1, 0.76, 0.3], lt)
			line(0.22, 0.6, 0.38, 0.76, 0.03, lt)
		"mend":
			poly([0.5, 0.86, 0.14, 0.5, 0.14, 0.3, 0.3, 0.16, 0.5, 0.26, 0.7, 0.16, 0.86, 0.3, 0.86, 0.5], c)
			rect(0.44, 0.32, 0.12, 0.36, Color(0.95, 1, 0.95), false)
			rect(0.32, 0.44, 0.36, 0.12, Color(0.95, 1, 0.95), false)
		"sprout":
			line(0.5, 0.9, 0.5, 0.4, 0.06, Color(0.4, 0.28, 0.16))
			poly([0.5, 0.5, 0.2, 0.36, 0.16, 0.12, 0.42, 0.24], c)
			poly([0.5, 0.42, 0.82, 0.26, 0.86, 0.04, 0.56, 0.16], c)
		"roar":
			poly([0.1, 0.34, 0.36, 0.34, 0.36, 0.66, 0.1, 0.66], c)
			for i in 3:
				ring(0.36, 0.5, 0.16 + i * 0.15, 0.05, c, -0.8, 0.8)
		"surge":
			for i in 3:
				var y := 0.62 - i * 0.22
				poly([0.18, y + 0.18, 0.5, y, 0.82, y + 0.18, 0.82, y + 0.3, 0.5, y + 0.12, 0.18, y + 0.3], c)
		"charge":
			poly([0.12, 0.62, 0.28, 0.3, 0.52, 0.24, 0.6, 0.44, 0.4, 0.7], c)
			poly([0.56, 0.4, 0.9, 0.52, 0.56, 0.66], lt)
			line(0.06, 0.82, 0.42, 0.82, 0.04, lt)
		"cleave":
			poly([0.1, 0.62, 0.5, 0.12, 0.9, 0.62, 0.74, 0.54, 0.5, 0.28, 0.26, 0.54], c)
			line(0.5, 0.32, 0.5, 0.9, 0.06, lt)
		"tower_shield":
			poly([0.24, 0.12, 0.76, 0.12, 0.76, 0.7, 0.5, 0.92, 0.24, 0.7], c)
			line(0.5, 0.18, 0.5, 0.84, 0.04, dk)
			line(0.3, 0.42, 0.7, 0.42, 0.04, dk)
		"wall":
			for row in 3:
				var y := 0.24 + row * 0.2
				var off := 0.0 if row % 2 == 0 else 0.13
				for k in 3:
					var x := 0.1 + off + k * 0.27
					if x + 0.24 <= 0.94:
						rect(x, y, 0.24, 0.18, c)
		"storm":
			circ(0.34, 0.34, 0.16, c, true)
			circ(0.56, 0.28, 0.2, c, true)
			circ(0.74, 0.38, 0.14, c, true)
			rect(0.2, 0.36, 0.64, 0.14, c, false)
			poly([0.52, 0.5, 0.36, 0.74, 0.5, 0.74, 0.42, 0.94, 0.66, 0.66, 0.54, 0.66, 0.62, 0.5], IconBook.GOLD)
		"thunderclap":
			circ(0.5, 0.5, 0.16, c, true)
			for i in 8:
				var a := i * PI / 4.0
				line(0.5 + cos(a) * 0.24, 0.5 + sin(a) * 0.24, 0.5 + cos(a) * 0.42, 0.5 + sin(a) * 0.42, 0.05, lt)
		"mountain_ward":
			poly([0.08, 0.84, 0.36, 0.3, 0.5, 0.5, 0.64, 0.2, 0.92, 0.84], c)
			poly([0.64, 0.2, 0.72, 0.36, 0.56, 0.36], Color(0.95, 0.95, 1.0), false)
			ring(0.5, 0.58, 0.42, 0.04, lt, PI + 0.3, TAU - 0.3)
		"claws":
			for i in 3:
				poly([0.2 + i * 0.22, 0.86, 0.3 + i * 0.22, 0.16, 0.4 + i * 0.22, 0.86, 0.3 + i * 0.22, 0.7], c)
		"stride":
			poly([0.14, 0.86, 0.2, 0.56, 0.36, 0.56, 0.38, 0.86], c)
			poly([0.56, 0.5, 0.62, 0.2, 0.78, 0.2, 0.8, 0.5], c)
			rect(0.42, 0.62, 0.12, 0.28, ROCK_DARK(), true)
		"fist_weight":
			poly([0.22, 0.46, 0.72, 0.42, 0.78, 0.66, 0.66, 0.86, 0.32, 0.86, 0.18, 0.68], c)
			for i in 4:
				circ(0.3 + i * 0.13, 0.42, 0.07, lt, true)
			poly([0.4, 0.06, 0.6, 0.06, 0.66, 0.28, 0.34, 0.28], IconBook.DARK_IRON)
		"bone_broken":
			line(0.2, 0.8, 0.46, 0.54, 0.1, c, true)
			line(0.54, 0.46, 0.8, 0.2, 0.1, c, true)
			for p: Vector2 in [Vector2(0.12, 0.8), Vector2(0.2, 0.88), Vector2(0.8, 0.12), Vector2(0.88, 0.2)]:
				circ(p.x, p.y, 0.08, c, true)
			poly([0.4, 0.44, 0.5, 0.4, 0.6, 0.56, 0.5, 0.6], IconBook.EMBER, false)
		"chevrons":
			for i in 3:
				var x := 0.14 + i * 0.22
				poly([x, 0.2, x + 0.18, 0.5, x, 0.8, x + 0.1, 0.8, x + 0.28, 0.5, x + 0.1, 0.2], c)
		"ram":
			poly([0.1, 0.5, 0.3, 0.24, 0.7, 0.24, 0.84, 0.4, 0.84, 0.6, 0.7, 0.76, 0.3, 0.76], c)
			ring(0.74, 0.46, 0.14, 0.06, lt, -1.6, 2.0)
			line(0.2, 0.5, 0.06, 0.5, 0.05, lt)
		"blood":
			poly([0.5, 0.08, 0.74, 0.5, 0.74, 0.68, 0.62, 0.86, 0.38, 0.86, 0.26, 0.68, 0.26, 0.5], Color(0.86, 0.18, 0.16))
			poly([0.5, 0.42, 0.6, 0.62, 0.5, 0.74, 0.4, 0.62], IconBook.FURY, false)
		"wrath":
			poly([0.14, 0.7, 0.14, 0.3, 0.32, 0.46, 0.5, 0.16, 0.68, 0.46, 0.86, 0.3, 0.86, 0.7], c)
			poly([0.5, 0.42, 0.66, 0.68, 0.58, 0.86, 0.42, 0.86, 0.34, 0.68], IconBook.EMBER)
		"feet":
			poly([0.18, 0.26, 0.38, 0.24, 0.42, 0.78, 0.2, 0.8], c)
			poly([0.58, 0.24, 0.8, 0.26, 0.8, 0.8, 0.58, 0.78], c)
			line(0.1, 0.88, 0.9, 0.88, 0.05, lt)
		"lungs":
			poly([0.44, 0.24, 0.44, 0.8, 0.26, 0.84, 0.14, 0.66, 0.2, 0.34], c)
			poly([0.56, 0.24, 0.56, 0.8, 0.74, 0.84, 0.86, 0.66, 0.8, 0.34], c)
			line(0.5, 0.08, 0.5, 0.4, 0.06, lt)
		"anvil":
			poly([0.1, 0.28, 0.78, 0.28, 0.92, 0.4, 0.66, 0.46, 0.6, 0.66, 0.74, 0.82, 0.26, 0.82, 0.4, 0.66, 0.34, 0.46],
				c)
		"roots":
			line(0.5, 0.08, 0.5, 0.5, 0.1, c, true)
			line(0.5, 0.5, 0.2, 0.86, 0.06, c, true)
			line(0.5, 0.5, 0.8, 0.86, 0.06, c, true)
			line(0.5, 0.5, 0.5, 0.92, 0.06, c, true)
		"shield_ally":
			poly([0.14, 0.14, 0.62, 0.14, 0.62, 0.62, 0.38, 0.84, 0.14, 0.62], c)
			circ(0.76, 0.42, 0.1, lt)
			poly([0.62, 0.86, 0.66, 0.56, 0.86, 0.56, 0.9, 0.86], lt)
		"mountain_heart":
			poly([0.06, 0.86, 0.36, 0.26, 0.5, 0.44, 0.64, 0.16, 0.94, 0.86], c)
			poly([0.5, 0.82, 0.38, 0.68, 0.42, 0.6, 0.5, 0.64, 0.58, 0.6, 0.62, 0.68], IconBook.EMBER, false)
		"rune_eye":
			poly([0.06, 0.5, 0.5, 0.2, 0.94, 0.5, 0.5, 0.8], c)
			circ(0.5, 0.5, 0.15, Color(0.1, 0.06, 0.16))
			line(0.46, 0.42, 0.54, 0.58, 0.03, lt)
		"kindle":
			poly([0.5, 0.06, 0.78, 0.48, 0.7, 0.86, 0.3, 0.86, 0.22, 0.48, 0.4, 0.42], c)
			poly([0.5, 0.4, 0.64, 0.7, 0.5, 0.82, 0.36, 0.7], IconBook.AMBER, false)
		"rune_fast":
			poly([0.36, 0.2, 0.76, 0.2, 0.76, 0.6, 0.36, 0.6], c)
			line(0.46, 0.28, 0.46, 0.52, 0.035, Color(0.1, 0.06, 0.16))
			line(0.46, 0.4, 0.66, 0.28, 0.035, Color(0.1, 0.06, 0.16))
			for i in 3:
				line(0.08, 0.3 + i * 0.12, 0.28, 0.3 + i * 0.12, 0.035, lt)
			line(0.2, 0.78, 0.86, 0.78, 0.04, lt)
		"spring":
			poly([0.5, 0.1, 0.7, 0.44, 0.62, 0.6, 0.38, 0.6, 0.3, 0.44], c)
			ring(0.5, 0.78, 0.26, 0.04, lt, PI, TAU)
			ring(0.5, 0.78, 0.38, 0.03, lt, PI + 0.3, TAU - 0.3)
		"leaf_cycle":
			poly([0.5, 0.2, 0.76, 0.46, 0.5, 0.8, 0.24, 0.46], c)
			ring(0.5, 0.5, 0.42, 0.04, lt, -2.6, 1.8)
			poly([0.78, 0.82, 0.9, 0.7, 0.92, 0.88], lt)
		"song":
			for i in 3:
				ring(0.5, 0.5, 0.14 + i * 0.13, 0.04, c)
			circ(0.5, 0.5, 0.08, lt)
		_:
			poly([0.24, 0.3, 0.76, 0.3, 0.8, 0.76, 0.2, 0.76], c)


static func ROCK_DARK() -> Color:
	return Color(0.46, 0.42, 0.36)


## `flat` scaled by `k` about (cx, cy) (a greatforged head is bigger).
static func _scaled(flat: Array, cx: float, cy: float, k: float) -> Array:
	if is_equal_approx(k, 1.0):
		return flat
	var out: Array = []
	for i in range(0, flat.size(), 2):
		out.append(cx + (float(flat[i]) - cx) * k)
		out.append(cy + (float(flat[i + 1]) - cy) * k)
	return out


## A small glyph `g` drawn in the square (x, y, size) of this one (a trinket's stone on its cord).
func _sub(g: String, c: Color, x: float, y: float, size: float) -> void:
	var keep_o := o
	var keep_s := s
	o = o + Vector2(x, y) * s
	s = s * size
	glyph(g, c)
	o = keep_o
	s = keep_s


## A weapon head's forging drawn over it (about (cx, cy)): iron bands, a stone cap, rime, gilt or embers.
func _head_trim(head: String, cx: float, cy: float, k: float, c: Color) -> void:
	match head:
		"bands":
			line(cx - 0.14 * k, cy - 0.12 * k, cx + 0.04 * k, cy + 0.14 * k, 0.04, IconBook.DARK_IRON)
			line(cx - 0.02 * k, cy - 0.18 * k, cx + 0.16 * k, cy + 0.06 * k, 0.04, IconBook.DARK_IRON)
		"stone":
			poly([cx - 0.12, cy - 0.04, cx - 0.02, cy - 0.16, cx + 0.14, cy - 0.12, cx + 0.16, cy + 0.06, cx + 0.02,
				cy + 0.14], IconBook.ROCK)
		"rime":
			for i in 3:
				var x := cx - 0.12 + i * 0.1
				poly([x, cy - 0.1, x + 0.06, cy - 0.1, x + 0.03, cy + 0.12], Color(0.9, 0.97, 1.0), false)
		"gilt":
			ring(cx, cy, 0.1 * k, 0.035, IconBook.GOLD)
			circ(cx, cy, 0.04, IconBook.GOLD)
		"great":
			line(cx - 0.1, cy, cx + 0.1, cy, 0.03, c.lightened(0.5))
		"ember":
			for p: Vector2 in [Vector2(-0.12, -0.06), Vector2(0.04, 0.04), Vector2(0.14, -0.1)]:
				circ(cx + p.x, cy + p.y, 0.04, IconBook.EMBER)


## A helm in its set's cut.
func _helm(style: String, c: Color, dk: Color, lt: Color) -> void:
	match style:
		"frostbound":
			poly([0.14, 0.78, 0.14, 0.5, 0.24, 0.2, 0.32, 0.5, 0.42, 0.08, 0.5, 0.48, 0.58, 0.08, 0.68, 0.5, 0.76, 0.2,
				0.86, 0.5, 0.86, 0.78], c)
			rect(0.14, 0.62, 0.72, 0.16, lt)
		"stormcaller":
			rect(0.16, 0.6, 0.68, 0.18, c)
			for x: float in [0.22, 0.5, 0.78]:
				line(x, 0.62, x, 0.3, 0.06, c, true)
				line(x, 0.36, x - 0.08, 0.16, 0.04, c)
				line(x, 0.36, x + 0.08, 0.16, 0.04, c)
		_:
			# the dome and cheeks every helm shares
			poly([0.24, 0.6, 0.28, 0.32, 0.5, 0.2, 0.72, 0.32, 0.76, 0.6, 0.76, 0.84, 0.6, 0.84, 0.56, 0.56, 0.44, 0.56,
				0.4, 0.84, 0.24, 0.84], c)
			match style:
				"iron":
					rect(0.14, 0.52, 0.72, 0.08, dk)
					rect(0.47, 0.54, 0.06, 0.24, dk)
				"kingsfall":
					poly([0.26, 0.34, 0.3, 0.1, 0.4, 0.26, 0.5, 0.04, 0.6, 0.26, 0.7, 0.1, 0.74, 0.34], dk)
				"fetterer":
					poly([0.26, 0.38, 0.1, 0.3, 0.04, 0.08, 0.18, 0.24, 0.3, 0.3], IconBook.BONE)
					poly([0.74, 0.38, 0.9, 0.3, 0.96, 0.08, 0.82, 0.24, 0.7, 0.3], IconBook.BONE)
				"bastion":
					poly([0.22, 0.34, 0.22, 0.16, 0.32, 0.16, 0.32, 0.24, 0.44, 0.24, 0.44, 0.12, 0.56, 0.12, 0.56, 0.24,
						0.68, 0.24, 0.68, 0.16, 0.78, 0.16, 0.78, 0.34], lt)
				"cinder":
					poly([0.3, 0.3, 0.34, 0.1, 0.46, 0.2, 0.54, 0.06, 0.62, 0.2, 0.72, 0.12, 0.7, 0.3], IconBook.SLAG)
					circ(0.5, 0.16, 0.04, IconBook.EMBER)
				"hollow":
					rect(0.3, 0.42, 0.4, 0.06, Color(0.05, 0.04, 0.03), false)
					poly([0.34, 0.24, 0.4, 0.12, 0.5, 0.2, 0.6, 0.12, 0.66, 0.24], IconBook.GOLD)
				_:
					rect(0.24, 0.5, 0.52, 0.06, dk)


## Pauldrons in their set's cut.
func _shoulders(style: String, c: Color, dk: Color, lt: Color) -> void:
	match style:
		"hide":
			poly([0.32, 0.4, 0.38, 0.12, 0.5, 0.06, 0.62, 0.12, 0.68, 0.4, 0.5, 0.34], dk)
			poly([0.06, 0.66, 0.16, 0.38, 0.5, 0.3, 0.84, 0.38, 0.94, 0.66, 0.7, 0.58, 0.5, 0.64, 0.3, 0.58], c)
		"quarry":
			rect(0.08, 0.36, 0.34, 0.3, c)
			rect(0.58, 0.36, 0.34, 0.3, c)
			line(0.12, 0.5, 0.38, 0.52, 0.03, dk)
			line(0.62, 0.52, 0.88, 0.5, 0.03, dk)
		_:
			poly([0.08, 0.64, 0.16, 0.36, 0.42, 0.28, 0.46, 0.64], c)
			poly([0.54, 0.64, 0.58, 0.28, 0.84, 0.36, 0.92, 0.64], c)
			match style:
				"fetterer":
					for x: float in [0.18, 0.32, 0.68, 0.82]:
						poly([x - 0.04, 0.34, x, 0.12, x + 0.04, 0.34], IconBook.BONE)
				"frostbound":
					for x: float in [0.14, 0.28, 0.72, 0.86]:
						poly([x - 0.05, 0.36, x, 0.14, x + 0.05, 0.36], IconBook.ICE.lightened(0.3))
				"stormcaller":
					ring(0.26, 0.5, 0.1, 0.035, lt)
					ring(0.74, 0.5, 0.1, 0.035, lt)
				"bastion":
					for x: float in [0.14, 0.3, 0.62, 0.78]:
						rect(x, 0.2, 0.08, 0.1, lt)
				"warden":
					for x: float in [0.2, 0.34, 0.66, 0.8]:
						poly([x - 0.06, 0.48, x, 0.36, x + 0.06, 0.48, x, 0.6], IconBook.GREEN.darkened(0.2), false)
				"hollow":
					for y: float in [0.44, 0.54]:
						line(0.14, y, 0.42, y, 0.025, dk)
						line(0.58, y, 0.86, y, 0.025, dk)
				"cinder":
					for p: Vector2 in [Vector2(0.24, 0.46), Vector2(0.76, 0.46)]:
						circ(p.x, p.y, 0.05, IconBook.EMBER)
				_:
					line(0.16, 0.52, 0.4, 0.52, 0.04, dk)
					line(0.6, 0.52, 0.84, 0.52, 0.04, dk)


## A set's pattern inside `r` (unit coords) of a chest, bracer, girdle or greave.
func _trim(style: String, r: Rect2, c: Color, dk: Color, lt: Color) -> void:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	match style:
		"iron":
			for i in 3:
				for j in 3:
					circ(x + w * (0.2 + i * 0.3), y + h * (0.2 + j * 0.3), 0.022, dk)
		"hide":
			for i in 4:
				line(x + w * 0.1, y + h * (0.15 + i * 0.22), x + w * 0.9, y + h * (0.2 + i * 0.22), 0.02, dk)
		"quarry":
			line(x, y + h * 0.5, x + w, y + h * 0.5, 0.03, dk)
			line(x + w * 0.5, y, x + w * 0.5, y + h * 0.5, 0.03, dk)
			line(x + w * 0.3, y + h * 0.5, x + w * 0.3, y + h, 0.03, dk)
		"kingsfall":
			circ(x + w * 0.5, y + h * 0.4, minf(w, h) * 0.22, IconBook.BRONZE.lightened(0.2), true)
		"warden":
			poly([x + w * 0.5, y + h * 0.05, x + w * 0.85, y + h * 0.45, x + w * 0.5, y + h * 0.95, x + w * 0.15,
				y + h * 0.45], IconBook.GREEN.darkened(0.15), false)
		"bastion":
			for j in 3:
				line(x, y + h * (0.25 + j * 0.25), x + w, y + h * (0.25 + j * 0.25), 0.02, dk)
		"fetterer":
			line(x, y, x + w, y + h, 0.05, IconBook.DARK_IRON)
			line(x + w, y, x, y + h, 0.05, IconBook.DARK_IRON)
		"frostbound":
			poly([x + w * 0.5, y + h * 0.1, x + w * 0.75, y + h * 0.45, x + w * 0.5, y + h * 0.9, x + w * 0.25,
				y + h * 0.45], IconBook.ICE.lightened(0.3), false)
		"stormcaller":
			var pts: Array = []
			for i in 6:
				pts.append(Vector2(x + w * (0.1 + i * 0.16), y + h * (0.3 if i % 2 == 0 else 0.7)))
			for i in 5:
				line(pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, 0.03, IconBook.COPPER.lightened(0.3))
		"hollow":
			rect(x + w * 0.3, y + h * 0.2, w * 0.4, h * 0.6, Color(0.06, 0.05, 0.04), false)
			rect(x + w * 0.2, y + h * 0.05, w * 0.6, h * 0.08, IconBook.GOLD, false)
		"cinder":
			for i in 2:
				for j in 2:
					ring(x + w * (0.3 + i * 0.4), y + h * (0.3 + j * 0.4), minf(w, h) * 0.15, 0.025, IconBook.EMBER, 0.0,
						PI)
		# the generated gear sets (the valley's weavers, tanners, bonewrights and smiths)
		"wayfarer":   # a patch, stitched on
			rect(x + w * 0.5, y + h * 0.45, w * 0.32, h * 0.36, lt, false)
			for i in 3:
				line(x + w * (0.54 + i * 0.12), y + h * 0.42, x + w * (0.54 + i * 0.12), y + h * 0.5, 0.015, dk)
		"tanner":     # a strap across, buckled
			line(x + w * 0.08, y + h * 0.3, x + w * 0.92, y + h * 0.7, 0.05, dk)
			rect(x + w * 0.42, y + h * 0.42, w * 0.16, h * 0.16, IconBook.IRON.lightened(0.2), false)
		"bonewright": # bone plates laced on
			for i in 3:
				rect(x + w * (0.12 + i * 0.27), y + h * 0.2, w * 0.2, h * 0.6, IconBook.BONE, false)
			line(x + w * 0.1, y + h * 0.5, x + w * 0.9, y + h * 0.5, 0.02, Color(0.56, 0.18, 0.14))
		"plate":      # riveted plate edges
			for j in 2:
				line(x, y + h * (0.33 + j * 0.34), x + w, y + h * (0.33 + j * 0.34), 0.03, lt)
				for i in 3:
					circ(x + w * (0.2 + i * 0.3), y + h * (0.33 + j * 0.34), 0.02, dk)
		_:
			pass
