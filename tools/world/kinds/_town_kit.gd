extends RefCounted
## TOWN1: the towns' shared look (not a kind: WorldLayout skips names that start with "_"). Every town building and
## every piece of a town's life is drawn from here as vertex-coloured parts (tools/world/layout.gd), so it goes into
## a mesh that is already drawn - a breakable house's own Intact mesh, a chunk's structures mesh, the Valley's town
## mesh - and costs no draw call of its own.
##   * cottage(): a house of `size` [w, h, d] (ridge along x, front +z, base on the ground at y 0): a stone plinth,
##     its walls, a timber frame, a roof of two pitched slopes with eaves and a ridge over a gable in the wall's
##     colour, a chimney, a door with its step and lintel, shuttered windows with sills (window boxes on some), and
##     by its seed a lean-to with a woodpile, a bench or a water butt. Its look (wall, roof, trim, shutter colours)
##     comes from its town (LOOKS) and its own seed, so no two houses of a town are quite alike.
##   * item(): one piece of a town's life (a well, a cart, hay, a woodpile, a washing line, a garden, a stall, a
##     lantern post, a bench, barrels and crates, a fence run, bunting, a market cross, beehives, a trough, a
##     signpost, a drying rack, a boat, a fishing net, a shield rack, a stone pen).
##   * chimney_top(): where a cottage's chimney ends (its smoke: tools/world/kinds/chimney_smoke.gd).

const L := preload("res://tools/world/layout.gd")

## Each town's palette: wall colours, roof (material and tint list), the timber's colour, shutters and doors, and
## whether its houses are timber framed. A house picks its own from these by its seed.
const LOOKS := {
	# Millford: millers and farmers - warm limewash and golden thatch, dark oak frames, green and sage shutters
	"millford": {"walls": [Color(0.86, 0.79, 0.64), Color(0.84, 0.72, 0.52), Color(0.88, 0.83, 0.72), Color(0.8, 0.7, 0.58)],
		"roofs": ["thatch", "thatch", "thatch", "shingle"], "timber": Color(0.27, 0.19, 0.12), "frame": true,
		"shutters": [Color(0.27, 0.42, 0.28), Color(0.45, 0.52, 0.38), Color(0.32, 0.4, 0.45)],
		"doors": [Color(0.36, 0.25, 0.15), Color(0.28, 0.38, 0.27), Color(0.42, 0.3, 0.18)]},
	# Brannock: a walled market town - pale plaster and stone under red tile and slate, blue and red shutters
	"brannock": {"walls": [Color(0.9, 0.87, 0.8), Color(0.86, 0.8, 0.62), Color(0.8, 0.82, 0.8), Color(0.74, 0.62, 0.52)],
		"roofs": ["red", "red", "slate", "thatch"], "timber": Color(0.24, 0.17, 0.11), "frame": true,
		"shutters": [Color(0.2, 0.3, 0.52), Color(0.55, 0.2, 0.16), Color(0.24, 0.38, 0.4)],
		"doors": [Color(0.3, 0.2, 0.12), Color(0.2, 0.28, 0.45), Color(0.5, 0.18, 0.14)]},
	# Thornwick: a valley village - rough daub and dark straw, weathered timber, red and blue shutters
	"thornwick": {"walls": [Color(0.82, 0.76, 0.64), Color(0.78, 0.7, 0.56), Color(0.85, 0.8, 0.7)],
		"roofs": ["thatch", "thatch", "thatch_old"], "timber": Color(0.3, 0.22, 0.14), "frame": true,
		"shutters": [Color(0.55, 0.24, 0.18), Color(0.28, 0.36, 0.5), Color(0.4, 0.46, 0.3)],
		"doors": [Color(0.38, 0.26, 0.16), Color(0.3, 0.22, 0.14)]},
	# stone houses (a slate-roofed stone house of any town)
	"stone": {"walls": [Color(0.6, 0.58, 0.54), Color(0.55, 0.53, 0.5), Color(0.64, 0.6, 0.54)],
		"roofs": ["slate", "slate", "red"], "timber": Color(0.28, 0.2, 0.13), "frame": false,
		"shutters": [Color(0.3, 0.24, 0.16), Color(0.22, 0.3, 0.45)], "doors": [Color(0.3, 0.21, 0.13)]},
}
const DEFAULT_LOOK := "millford"
## Roof materials: [tints], slope thickness (m), pitch (rise over half the depth).
const ROOFS := {
	"thatch": [[Color(0.56, 0.45, 0.25), Color(0.5, 0.41, 0.23), Color(0.6, 0.48, 0.28)], 0.6, 1.05],
	"thatch_old": [[Color(0.52, 0.45, 0.3), Color(0.47, 0.41, 0.28)], 0.6, 1.05],
	"red": [[Color(0.6, 0.27, 0.18), Color(0.52, 0.24, 0.17), Color(0.66, 0.33, 0.22)], 0.28, 0.85],
	"slate": [[Color(0.3, 0.32, 0.37), Color(0.35, 0.36, 0.41), Color(0.27, 0.29, 0.34)], 0.24, 0.95],
	"shingle": [[Color(0.44, 0.36, 0.27), Color(0.38, 0.31, 0.24)], 0.3, 0.95],
	"moss": [[Color(0.21, 0.27, 0.16), Color(0.24, 0.29, 0.17), Color(0.2, 0.25, 0.15)], 0.7, 0.9],
}
const PLINTH := Color(0.45, 0.44, 0.41)
const GLASS := Color(0.13, 0.12, 0.12)
const STONE := Color(0.52, 0.5, 0.47)
const FLOWERS := [Color(0.82, 0.22, 0.2), Color(0.92, 0.76, 0.2), Color(0.6, 0.3, 0.66), Color(0.95, 0.95, 0.9)]
const CLOTHS := [Color(0.92, 0.9, 0.84), Color(0.62, 0.26, 0.2), Color(0.3, 0.4, 0.6), Color(0.8, 0.72, 0.42),
	Color(0.45, 0.55, 0.35)]
const HAY := Color(0.82, 0.7, 0.36)
const SOIL := Color(0.36, 0.26, 0.17)
const LEAF := Color(0.3, 0.5, 0.22)
const LAMP := Color(1.0, 0.78, 0.42)


## A colour from a record's value: a Color, a palette key, or [r, g, b].
static func col(v: Variant, fallback: Color) -> Color:
	if v is Color:
		return v
	if typeof(v) == TYPE_ARRAY and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	if typeof(v) == TYPE_STRING and L.PALETTE.has(str(v)):
		return L.PALETTE[str(v)]
	return fallback


## A stable seed from a string (an element's id or position).
static func seed_of(key: String) -> int:
	return absi(hash(key)) % 100003


static func _pick(list: Array, seed: int, salt: int) -> Variant:
	return list[(seed / maxi(1, salt) + salt * 7) % list.size()]


## The look of an element: its "look", else its faction's, else `fallback`.
static func look_of(el: Dictionary, fallback := DEFAULT_LOOK) -> String:
	var k := str(el.get("look", el.get("faction", fallback)))
	return k if LOOKS.has(k) else fallback


## The roof of a cottage: its material key ("" = the town's pick by seed).
static func _roof_key(look: Dictionary, seed: int, roof: String) -> String:
	if roof != "" and ROOFS.has(roof):
		return roof
	return str(_pick(look.roofs, seed, 3))


## Marks the angular parts of `parts` flat-shaded (WorldLayout.add_parts: "flat"), so a wall reads as a wall and not
## as a pillow; round parts keep the smooth shading. Returns `parts`.
static func flat(parts: Array) -> Array:
	for p: Dictionary in parts:
		var shape := str(p.shape)
		if shape == "sphere" and _small(p):
			p["shape"] = "gem"
			shape = "gem"
		if shape in ["box", "roof", "pyramid", "wedge", "gem", "plate"]:
			p["flat"] = true
	return parts


## Spheres no bigger than this (metres, on every axis) become "gem"s: at a giant's height a flower head, a
## cabbage or a lamp glass reads the same with 8 faces as with 64, and towns are full of them.
const GEM_MAX := 1.3


static func _small(p: Dictionary) -> bool:
	var s: Vector3 = p.get("size", Vector3.ONE)
	return maxf(s.x, maxf(s.y, s.z)) <= GEM_MAX


# --------------------------------------------------------------------------- cottages

## A cottage's parts (see the header). `opts`: "look" (a LOOKS key), "seed", "roof" (a ROOFS key or ""),
## "wall" (a Color to force), "frame" (bool), "extras" (bool: the lean-to, bench, butt; default true).
static func cottage(s: Vector3, opts: Dictionary = {}) -> Array:
	var look: Dictionary = LOOKS.get(str(opts.get("look", DEFAULT_LOOK)), LOOKS[DEFAULT_LOOK])
	var seed := int(opts.get("seed", 0))
	var wall: Color = opts.get("wall", _pick(look.walls, seed, 1))
	var timber: Color = look.timber
	var shutter: Color = _pick(look.shutters, seed, 5)
	var door_c: Color = _pick(look.doors, seed, 11)
	var framed := bool(opts.get("frame", look.frame))
	var roof_key := _roof_key(look, seed, str(opts.get("roof", "")))
	var roof_spec: Array = ROOFS[roof_key]
	var roof_c: Color = _pick(roof_spec[0], seed, 13)
	var w := s.x
	var h := s.y
	var d := s.z
	var out: Array = []
	# the plinth and the walls
	out.append(L.part("box", Vector3(0, -0.8, 0), Vector3(w + 0.35, 1.25, d + 0.35), PLINTH))
	out.append(L.part("box", Vector3(0, -0.5, 0), Vector3(w, h + 0.5, d), wall))
	# the roof: a gable in the wall's colour under two pitched slopes, a ridge
	var rise := d * 0.5 * float(roof_spec[2])
	out.append_array(gable_roof(Vector3(0, h, 0), w, d, rise, roof_c, float(roof_spec[1]), wall, 0.55, 0.7))
	if framed:
		out.append_array(_frame(w, h, d, rise, timber))
	else:
		# quoins at the corners of a stone house
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				out.append(L.part("box", Vector3(sx * (w * 0.5 - 0.15), -0.3, sz * (d * 0.5 - 0.15)), Vector3(0.5, h + 0.2, 0.5),
					wall.darkened(0.12)))
	# the chimney (always on the back slope, its side by the seed)
	var top := chimney_point(s, seed, rise)
	out.append(L.part("box", Vector3(top.x, h * 0.6, top.z), Vector3(1.0, top.y - h * 0.6, 1.0), STONE))
	out.append(L.part("box", Vector3(top.x, top.y - 0.05, top.z), Vector3(1.3, 0.25, 1.3), STONE.darkened(0.25)))
	# the door, its lintel and step (the front, +z)
	var door_x := (float(seed % 5) - 2.0) * w * 0.07
	out.append(L.part("box", Vector3(door_x, 0.0, d * 0.5), Vector3(1.25, 2.3, 0.16), door_c))
	out.append(L.part("box", Vector3(door_x, 2.3, d * 0.5 + 0.04), Vector3(1.75, 0.28, 0.2), timber))
	out.append(L.part("box", Vector3(door_x, -0.3, d * 0.5 + 0.5), Vector3(1.8, 0.4, 0.9), PLINTH))
	# the windows: the front's either side of the door, the back's, one high in each gable
	var flowers := seed % 3 != 0
	for sx: float in [-1.0, 1.0]:
		var wx := door_x + sx * maxf(2.0, w * 0.3)
		if absf(wx) < w * 0.5 - 0.8:
			out.append_array(window(Vector3(wx, h * 0.38, d * 0.5), 0.0, shutter, timber, flowers, seed + int(sx)))
		if h >= 5.0:
			out.append_array(window(Vector3(wx * 0.9, h * 0.72, d * 0.5), 0.0, shutter, timber, false, seed, 0.8))
		out.append_array(window(Vector3(sx * w * 0.22, h * 0.42, -d * 0.5), 180.0, shutter, timber, false, seed))
		out.append_array(window(Vector3(sx * w * 0.5, h * 0.55, 0), sx * 90.0, shutter, timber, false, seed, 0.75))
	if bool(opts.get("extras", true)):
		out.append_array(_extras(w, h, d, seed, timber, door_x, roof_c))
	return flat(out)


## The top of a cottage's chimney (its frame: base centre on the ground, front +z).
static func chimney_point(s: Vector3, seed: int, rise := -1.0) -> Vector3:
	if rise < 0.0:
		rise = s.z * 0.5
	var side := -1.0 if seed % 2 == 0 else 1.0
	return Vector3(side * (s.x * 0.5 - 1.3), s.y + rise + 1.1, -s.z * 0.18)


## The chimney top of a cottage built with cottage(s, opts).
static func chimney_top(s: Vector3, opts: Dictionary) -> Vector3:
	var look: Dictionary = LOOKS.get(str(opts.get("look", DEFAULT_LOOK)), LOOKS[DEFAULT_LOOK])
	var seed := int(opts.get("seed", 0))
	var spec: Array = ROOFS[_roof_key(look, seed, str(opts.get("roof", "")))]
	return chimney_point(s, seed, s.z * 0.5 * float(spec[2]))


## A gable roof from `base` (the wall tops' middle): two slopes of `thick` m with `eave` m of overhang down the
## slope and `gable_over` m past each gable, a ridge, and the gable triangles in `gable_c` under them.
static func gable_roof(base: Vector3, w: float, d: float, rise: float, roof_c: Color, thick: float, gable_c: Color,
		eave := 0.55, gable_over := 0.6) -> Array:
	var out: Array = []
	out.append(L.part("roof", base + Vector3(0, -0.02, 0), Vector3(w - 0.04, rise - 0.06, d - 0.04), gable_c))
	var half := d * 0.5
	var ang := atan2(rise, half)
	var run := half + eave * cos(ang)
	var length := run / cos(ang)
	var y_eave := rise - run * tan(ang)
	for side: float in [-1.0, 1.0]:
		var mid := Vector3(0, (rise + y_eave) * 0.5, side * run * 0.5)
		out.append(L.part("box", base + mid, Vector3(w + gable_over * 2.0, thick, length), roof_c, 0.0,
			Vector3(side * rad_to_deg(ang), 0, 0)))
	out.append(L.part("box", base + Vector3(0, rise - 0.05, 0), Vector3(w + gable_over * 2.0 + 0.1, thick * 0.9, 0.55),
		roof_c.darkened(0.22)))
	return out


## The timber frame of a framed house: corner posts, sill and wall plates, a middle rail and studs on the long
## walls, braces, and the gables' king posts.
static func _frame(w: float, h: float, d: float, rise: float, c: Color) -> Array:
	var out: Array = []
	var fz := d * 0.5 + 0.04
	var fx := w * 0.5 + 0.04
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			out.append(L.part("box", Vector3(sx * (w * 0.5 - 0.12), -0.1, sz * (d * 0.5 - 0.12)), Vector3(0.42, h + 0.1, 0.42), c))
	# the timbers on the walls are plates, their backs to the wall (yaw turns local +z out of the wall)
	for sz: float in [-1.0, 1.0]:
		var yaw := 0.0 if sz > 0.0 else 180.0
		for y: float in [0.25, h * 0.52, h - 0.28]:
			out.append(L.part("plate", Vector3(0, y, sz * fz), Vector3(w, 0.26, 0.14), c, yaw))
		for k: int in [-1, 1]:
			out.append(L.part("plate", Vector3(k * w * 0.27, 0.2, sz * fz), Vector3(0.24, h - 0.4, 0.12), c, yaw))
		# braces in the end bays, leaning in
		for k: int in [-1, 1]:
			out.append(L.part("plate", Vector3(k * w * 0.39, h * 0.52 + 0.1, sz * fz), Vector3(0.2, h * 0.5, 0.1), c, yaw,
				Vector3(0, 0, k * 32.0 * sz)))
	for sx: float in [-1.0, 1.0]:
		var yaw := sx * 90.0
		for y: float in [0.25, h * 0.52, h - 0.28]:
			out.append(L.part("plate", Vector3(sx * fx, y, 0), Vector3(d, 0.26, 0.14), c, yaw))
		out.append(L.part("plate", Vector3(sx * fx, h - 0.2, 0), Vector3(0.24, rise * 0.85, 0.14), c, yaw))
		out.append(L.part("plate", Vector3(sx * fx, h + rise * 0.42, 0), Vector3(d * 0.5, 0.22, 0.14), c, yaw))
	return out


## A window at `at` (its sill's middle on the wall face; `yaw` turns it to face out of the wall: 0 front, 180 back,
## +-90 the gables): a dark pane, a frame, open shutters and a sill, flowers in a box on some.
static func window(at: Vector3, yaw: float, shutter: Color, timber: Color, flowers := false, seed := 0, scale := 1.0) -> Array:
	var out: Array = []
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var ww := 0.95 * scale
	var wh := 1.05 * scale
	var p := func(local: Vector3) -> Vector3: return at + b * local
	# the frame, the pane, its bar and the shutters lie on the wall: plates (no back, no bottom)
	out.append(L.part("plate", p.call(Vector3(0, 0, 0.02)), Vector3(ww + 0.3, wh + 0.3, 0.12), timber, yaw))
	out.append(L.part("plate", p.call(Vector3(0, 0.15, 0.06)), Vector3(ww, wh, 0.12), GLASS, yaw))
	out.append(L.part("plate", p.call(Vector3(0, 0.12 + wh * 0.5 - 0.05, 0.12)), Vector3(ww, 0.1, 0.06), timber, yaw))
	for sx: float in [-1.0, 1.0]:
		out.append(L.part("plate", p.call(Vector3(sx * (ww * 0.5 + 0.38), 0.12, 0.08)), Vector3(ww * 0.5, wh + 0.05, 0.08), shutter, yaw))
	out.append(L.part("box", p.call(Vector3(0, -0.1, 0.14)), Vector3(ww + 0.5, 0.14, 0.32), timber, yaw))
	if flowers:
		out.append(L.part("box", p.call(Vector3(0, -0.36, 0.26)), Vector3(ww + 0.2, 0.28, 0.32), timber.lightened(0.1), yaw))
		for k in 3:
			out.append(L.part("sphere", p.call(Vector3((k - 1) * ww * 0.33, -0.12, 0.27)), Vector3(0.36, 0.3, 0.3),
				FLOWERS[(seed + k) % FLOWERS.size()] if k != 1 else LEAF, yaw))
	return out


## A house's life about it, by its seed: a lean-to with a woodpile on a gable end, a bench by the door, a water
## butt at a corner.
static func _extras(w: float, h: float, d: float, seed: int, timber: Color, door_x: float, roof_c: Color) -> Array:
	var out: Array = []
	if seed % 4 != 1:
		# a lean-to on one gable end, its single slope off the wall, a woodpile under it
		var sx := 1.0 if seed % 2 == 0 else -1.0
		var x0 := sx * (w * 0.5 + 1.0)
		for sz: float in [-1.0, 1.0]:
			out.append(L.part("box", Vector3(sx * (w * 0.5 + 1.85), -0.2, sz * d * 0.3), Vector3(0.22, 2.1, 0.22), timber))
		out.append(L.part("box", Vector3(x0 + sx * 0.25, 1.9, 0), Vector3(2.6, 0.18, d * 0.7), roof_c.darkened(0.1), 0.0,
			Vector3(0, 0, -sx * 16.0)))
		for row in 3:
			for k in 4:
				out.append(L.part("cyl", Vector3(x0 + sx * (row * 0.45 - 0.2), 0.0 + (k % 2) * 0.05, -d * 0.25 + k * d * 0.16 - row * 0.05),
					Vector3(0.42, 1.5 - row * 0.3, 0), Color(0.5, 0.38, 0.24) if (k + row) % 2 == 0 else Color(0.58, 0.45, 0.3), 0.0,
					Vector3(90, 0, 0)))
	if seed % 3 != 2:
		# a bench beside the door
		var bx := door_x + (1.9 if seed % 2 == 0 else -1.9)
		if absf(bx) < w * 0.5 - 1.0:
			out.append(L.part("box", Vector3(bx, 0.45, d * 0.5 + 0.45), Vector3(1.6, 0.12, 0.45), timber.lightened(0.15)))
			for k: int in [-1, 1]:
				out.append(L.part("box", Vector3(bx + k * 0.65, -0.1, d * 0.5 + 0.45), Vector3(0.12, 0.55, 0.4), timber))
	if seed % 5 < 3:
		# a water butt at a front corner
		var cx := (w * 0.5 - 0.6) * (-1.0 if seed % 2 == 0 else 1.0)
		out.append(L.part("cyl", Vector3(cx, -0.1, d * 0.5 + 0.6), Vector3(0.9, 1.15, 0), Color(0.42, 0.3, 0.19)))
		out.append(L.part("cyl", Vector3(cx, 0.28, d * 0.5 + 0.6), Vector3(0.95, 0.1, 0), Color(0.25, 0.25, 0.27)))
		out.append(L.part("cyl", Vector3(cx, 0.75, d * 0.5 + 0.6), Vector3(0.95, 0.1, 0), Color(0.25, 0.25, 0.27)))
	return out


# --------------------------------------------------------------------------- a town's life

## One piece of a town's life at `at` (its base on the ground), turned by `yaw` degrees. `it` is the item's record:
## "style", "size" (by style), "color", "seed", "points" (fence and bunting: frame-local points [x, y, z]).
static func item(style: String, at: Vector3, yaw: float, it: Dictionary = {}) -> Array:
	var seed := int(it.get("seed", seed_of("%s%.1f%.1f" % [style, at.x, at.z])))
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var raw: Array = []
	match style:
		"well":
			raw.append(L.part("cyl", Vector3(0, -0.4, 0), Vector3(3.2, 1.4, 0), STONE))
			raw.append(L.part("cyl", Vector3(0, 0.95, 0), Vector3(2.4, 0.08, 0), Color(0.18, 0.24, 0.26)))
			for sx: float in [-1.0, 1.0]:
				raw.append(L.part("box", Vector3(sx * 1.35, 0.5, 0), Vector3(0.25, 2.6, 0.25), Color(0.3, 0.22, 0.14)))
			raw.append(L.part("cyl", Vector3(-1.35, 2.5, 0), Vector3(0.3, 2.7, 0), Color(0.34, 0.25, 0.16), 0.0, Vector3(0, 0, -90)))
			raw.append(L.part("roof", Vector3(0, 3.0, 0), Vector3(3.4, 1.0, 2.2), Color(0.55, 0.26, 0.18)))
			raw.append(L.part("box", Vector3(0.3, 1.0, 0.9), Vector3(0.5, 0.45, 0.5), Color(0.4, 0.3, 0.2)))
		"cart":
			var c := Color(0.48, 0.36, 0.22)
			raw.append(L.part("box", Vector3(0, 0.8, 0), Vector3(3.2, 0.25, 1.8), c))
			for sz: float in [-1.0, 1.0]:
				raw.append(L.part("box", Vector3(0, 1.05, sz * 0.85), Vector3(3.2, 0.5, 0.1), c.darkened(0.1)))
				raw.append(L.part("cyl", Vector3(0.2, 0.75, sz * 1.0), Vector3(1.5, 0.15, 0), Color(0.3, 0.22, 0.14), 0.0,
					Vector3(90 * sz, 0, 0)))
			raw.append(L.part("box", Vector3(-2.4, 0.7, 0), Vector3(2.4, 0.12, 0.12), c.darkened(0.2), 0.0, Vector3(0, 0, -6)))
			match seed % 3:
				0:
					raw.append(L.part("sphere", Vector3(0.2, 0.9, 0), Vector3(2.9, 1.2, 1.6), HAY))
				1:
					for k in 4:
						raw.append(L.part("sphere", Vector3(-0.9 + k * 0.6, 1.0, (k % 2) * 0.35 - 0.15), Vector3(0.75, 0.7, 0.6),
							Color(0.86, 0.82, 0.72)))
				_:
					for k in 3:
						raw.append(L.part("cyl", Vector3(-0.8 + k * 0.8, 1.0, 0), Vector3(0.7, 0.9, 0), Color(0.46, 0.33, 0.2)))
		"hay":
			# a stack of square bales
			for k in 5:
				var row := 0 if k < 3 else 1
				var x := (k - 1) * 1.25 if row == 0 else (k - 3.5) * 1.25
				raw.append(L.part("box", Vector3(x, -0.1 + row * 0.85, 0), Vector3(1.2, 0.85, 0.85), HAY.darkened(0.04 * (k % 2))))
		"haystack":
			raw.append(L.part("cyl", Vector3(0, -0.2, 0), Vector3(3.6, 2.2, 0), HAY))
			raw.append(L.part("cone", Vector3(0, 2.0, 0), Vector3(3.8, 2.2, 0), HAY.darkened(0.06)))
		"woodpile":
			for row in 3:
				for k in 6 - row:
					raw.append(L.part("cyl", Vector3(-1.3 + k * 0.52 + row * 0.26, 0.2 + row * 0.42, 0), Vector3(0.48, 1.5, 0),
						Color(0.55, 0.42, 0.27) if (k + row) % 2 == 0 else Color(0.46, 0.34, 0.22), 0.0, Vector3(90, 0, 0)))
			raw.append(L.part("box", Vector3(2.0, -0.1, 0.3), Vector3(0.7, 0.6, 0.7), Color(0.45, 0.33, 0.2)))
		"washing":
			var span := float(it.get("size", 7.0))
			var c := Color(0.36, 0.27, 0.17)
			for sx: float in [-0.5, 0.5]:
				raw.append(L.part("box", Vector3(sx * span, -0.2, 0), Vector3(0.18, 2.6, 0.18), c))
			raw.append(L.part("box", Vector3(0, 2.25, 0), Vector3(span, 0.04, 0.04), Color(0.8, 0.78, 0.7)))
			var n := int(span / 1.3)
			for k in n:
				var cw := 0.6 + float((seed + k) % 3) * 0.2
				raw.append(L.part("box", Vector3(-span * 0.5 + 0.8 + k * (span - 1.6) / maxf(1.0, n - 1), 1.35 + float(k % 2) * 0.15, 0),
					Vector3(cw, 0.9 - float(k % 2) * 0.15, 0.04), CLOTHS[(seed + k) % CLOTHS.size()]))
		"garden":
			# a dug plot with rows of greens and a low wattle edge
			var sz := L.size3(it, Vector3(6, 0, 4))
			raw.append(L.part("box", Vector3(0, -0.3, 0), Vector3(sz.x, 0.42, sz.z), SOIL))
			var rows := maxi(2, int(sz.z / 0.9))
			for r in rows:
				var z := -sz.z * 0.5 + (r + 0.5) * sz.z / rows
				var leaf := LEAF if (r + seed) % 3 != 0 else Color(0.42, 0.55, 0.24)
				var plants := maxi(2, int(sz.x / 0.8))
				for k in plants:
					raw.append(L.part("sphere", Vector3(-sz.x * 0.5 + (k + 0.5) * sz.x / plants, 0.05, z), Vector3(0.55, 0.42, 0.5), leaf))
			for sx: float in [-1.0, 1.0]:
				raw.append(L.part("box", Vector3(sx * (sz.x * 0.5 + 0.1), -0.2, 0), Vector3(0.12, 0.75, sz.z + 0.3), Color(0.46, 0.36, 0.22)))
			for szz: float in [-1.0, 1.0]:
				raw.append(L.part("box", Vector3(0, -0.2, szz * (sz.z * 0.5 + 0.1)), Vector3(sz.x + 0.3, 0.75, 0.12), Color(0.46, 0.36, 0.22)))
		"stall":
			var cloth: Color = col(it.get("color"), _pick(CLOTHS, seed, 1))
			for sx: float in [-1.0, 1.0]:
				for szz: float in [-1.0, 1.0]:
					raw.append(L.part("box", Vector3(1.7 * sx, -0.3, 1.1 * szz), Vector3(0.18, 2.8 if szz < 0 else 2.3, 0.18), Color(0.3, 0.22, 0.14)))
			raw.append(L.part("box", Vector3(0, 2.25, 0), Vector3(3.9, 0.12, 2.8), cloth, 0.0, Vector3(-11, 0, 0)))
			for k in 4:
				raw.append(L.part("box", Vector3(-1.5 + k * 1.0, 1.82, 1.38), Vector3(0.5, 0.35, 0.04), cloth.lightened(0.35) if k % 2 == 0 else cloth))
			raw.append(L.part("box", Vector3(0, 0.0, 0.5), Vector3(3.2, 0.95, 1.1), Color(0.48, 0.36, 0.22)))
			for k in 5:
				var goods: Color = [Color(0.85, 0.55, 0.2), Color(0.6, 0.75, 0.3), Color(0.8, 0.3, 0.25), Color(0.86, 0.8, 0.6),
					Color(0.5, 0.36, 0.22)][(seed + k) % 5]
				raw.append(L.part("sphere", Vector3(-1.2 + k * 0.6, 0.95, 0.5), Vector3(0.5, 0.3, 0.6), goods))
		"lantern":
			raw.append(L.part("box", Vector3(0, -0.3, 0), Vector3(0.22, 3.6, 0.22), Color(0.25, 0.19, 0.13)))
			raw.append(L.part("box", Vector3(0.45, 3.1, 0), Vector3(0.9, 0.12, 0.12), Color(0.25, 0.19, 0.13)))
			raw.append(L.part("box", Vector3(0.8, 2.45, 0), Vector3(0.42, 0.55, 0.42), LAMP))
			raw.append(L.part("pyramid", Vector3(0.8, 2.98, 0), Vector3(0.55, 0.3, 0.55), Color(0.18, 0.18, 0.2)))
		"bench":
			raw.append(L.part("box", Vector3(0, 0.42, 0), Vector3(2.0, 0.12, 0.5), Color(0.5, 0.38, 0.24)))
			for sx: float in [-1.0, 1.0]:
				raw.append(L.part("box", Vector3(sx * 0.8, -0.1, 0), Vector3(0.14, 0.55, 0.45), Color(0.34, 0.25, 0.16)))
		"barrels":
			var n := 3 + seed % 3
			for k in n:
				var a := TAU * float(k) / n
				var p := Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else 0.95)
				raw.append(L.part("cyl", p + Vector3(0, -0.1, 0), Vector3(0.9, 1.2, 0), Color(0.46, 0.32, 0.19) if k % 2 == 0 else Color(0.4, 0.28, 0.17)))
				raw.append(L.part("cyl", p + Vector3(0, 0.75, 0), Vector3(0.95, 0.1, 0), Color(0.24, 0.24, 0.26)))
			raw.append(L.part("box", Vector3(1.9, -0.1, 0.4), Vector3(1.1, 0.9, 1.1), Color(0.56, 0.43, 0.27), 15.0))
			raw.append(L.part("box", Vector3(1.8, 0.8, 0.35), Vector3(0.9, 0.7, 0.9), Color(0.5, 0.38, 0.24), 40.0))
			raw.append(L.part("sphere", Vector3(-1.6, -0.1, 0.6), Vector3(0.9, 0.8, 0.75), Color(0.82, 0.76, 0.6)))
		"fence", "stone_wall":
			var pts: Array = it.get("points_local", [])
			var stone := style == "stone_wall"
			for k in range(pts.size() - 1):
				var a: Vector3 = pts[k]
				var c: Vector3 = pts[k + 1]
				raw.append_array(_run(a, c, stone))
			b = Basis()
			at = Vector3.ZERO
		"bunting":
			var pts: Array = it.get("points_local", [])
			for k in range(pts.size() - 1):
				var a: Vector3 = pts[k]
				var c: Vector3 = pts[k + 1]
				var dir := c - a
				var length := Vector2(dir.x, dir.z).length()
				var ry := rad_to_deg(atan2(-dir.z, dir.x))
				var n := int(length / 1.1)
				for f in n:
					var t := (f + 0.5) / n
					var sag := sin(t * PI) * 0.9
					var p := a.lerp(c, t) - Vector3(0, sag, 0)
					raw.append(L.part("pyramid", p, Vector3(0.62, 0.6, 0.04), CLOTHS[(seed + f + k) % CLOTHS.size()],
						ry, Vector3(180, 0, 0)))
			b = Basis()
			at = Vector3.ZERO
		"cross":
			# a market cross on steps
			for k in 3:
				raw.append(L.part("box", Vector3(0, -0.4 + k * 0.4, 0), Vector3(5.0 - k * 1.3, 0.45, 5.0 - k * 1.3), STONE.lightened(0.08 * k)))
			raw.append(L.part("box", Vector3(0, 0.8, 0), Vector3(0.6, 5.0, 0.6), STONE.lightened(0.15)))
			raw.append(L.part("box", Vector3(0, 4.6, 0), Vector3(2.2, 0.5, 0.5), STONE.lightened(0.15)))
			raw.append(L.part("pyramid", Vector3(0, 5.8, 0), Vector3(0.8, 0.8, 0.8), STONE.lightened(0.15)))
		"beehives":
			for k in 3:
				raw.append(L.part("box", Vector3(-1.4 + k * 1.4, -0.1, 0), Vector3(0.5, 0.6, 0.5), Color(0.4, 0.3, 0.2)))
				raw.append(L.part("cone", Vector3(-1.4 + k * 1.4, 0.45, 0), Vector3(1.0, 1.0, 0), Color(0.78, 0.66, 0.38)))
		"trough":
			raw.append(L.part("box", Vector3(0, -0.2, 0), Vector3(2.6, 0.85, 0.9), Color(0.42, 0.31, 0.19)))
			raw.append(L.part("box", Vector3(0, 0.6, 0), Vector3(2.3, 0.06, 0.6), Color(0.26, 0.38, 0.44)))
		"signpost":
			raw.append(L.part("box", Vector3(0, -0.3, 0), Vector3(0.22, 3.4, 0.22), Color(0.32, 0.24, 0.15)))
			raw.append(L.part("box", Vector3(0.7, 2.5, 0), Vector3(1.5, 0.35, 0.08), Color(0.6, 0.48, 0.3), 12.0))
			raw.append(L.part("box", Vector3(-0.6, 2.0, 0), Vector3(1.3, 0.35, 0.08), Color(0.6, 0.48, 0.3), -20.0))
		"rack":
			# a drying rack: two A-frames and poles hung with fish or hides
			var span := float(it.get("size", 5.0))
			for sx: float in [-0.5, 0.5]:
				for tz: float in [-1.0, 1.0]:
					raw.append(L.part("box", Vector3(sx * span, -0.2, 0), Vector3(0.14, 2.8, 0.14), Color(0.32, 0.24, 0.15), 0.0,
						Vector3(tz * 14.0, 0, 0)))
			raw.append(L.part("box", Vector3(0, 2.35, 0), Vector3(span + 0.4, 0.12, 0.12), Color(0.32, 0.24, 0.15)))
			var hang: Color = col(it.get("color"), Color(0.6, 0.5, 0.38))
			for k in int(span / 0.7):
				raw.append(L.part("box", Vector3(-span * 0.5 + 0.4 + k * 0.7, 1.3, 0), Vector3(0.35, 1.0, 0.06), hang.darkened(0.08 * (k % 3))))
		"boat":
			var c := Color(0.36, 0.27, 0.18)
			raw.append(L.part("box", Vector3(0, -0.3, 0), Vector3(4.2, 0.7, 1.4), c, 0.0))
			for sx: float in [-1.0, 1.0]:
				raw.append(L.part("pyramid", Vector3(sx * 2.4, -0.3, 0), Vector3(0.9, 0.7, 1.4), c.darkened(0.1), sx * 90.0))
			raw.append(L.part("box", Vector3(0, 0.15, 0), Vector3(0.3, 0.08, 1.3), c.lightened(0.2)))
			raw.append(L.part("box", Vector3(0.6, 0.35, 0.3), Vector3(2.6, 0.08, 0.1), c.lightened(0.15), 14.0))
		"net":
			for sx: float in [-1.0, 1.0]:
				raw.append(L.part("box", Vector3(sx * 2.0, -0.3, 0), Vector3(0.16, 2.6, 0.16), Color(0.32, 0.24, 0.15)))
			raw.append(L.part("box", Vector3(0, 0.6, 0), Vector3(4.0, 1.6, 0.03), Color(0.45, 0.46, 0.4)))
			raw.append(L.part("box", Vector3(0, 2.1, 0), Vector3(4.2, 0.1, 0.1), Color(0.32, 0.24, 0.15)))
		"shields":
			# a rack of round shields along a rail (the steadings')
			raw.append(L.part("box", Vector3(0, 1.4, 0), Vector3(6.0, 0.2, 0.2), Color(0.3, 0.22, 0.14)))
			for sx: float in [-1.0, 1.0]:
				raw.append(L.part("box", Vector3(sx * 2.9, -0.3, 0), Vector3(0.2, 2.0, 0.2), Color(0.3, 0.22, 0.14)))
			for k in 4:
				var sc: Color = [Color(0.62, 0.2, 0.16), Color(0.85, 0.75, 0.5), Color(0.2, 0.32, 0.5), Color(0.3, 0.45, 0.28)][(seed + k) % 4]
				raw.append(L.part("cyl", Vector3(-2.1 + k * 1.4, 0.65, 0.15), Vector3(1.2, 0.1, 0), sc, 0.0, Vector3(90, 0, 0)))
				raw.append(L.part("cyl", Vector3(-2.1 + k * 1.4, 0.65, 0.26), Vector3(0.3, 0.08, 0), Color(0.45, 0.45, 0.48), 0.0, Vector3(90, 0, 0)))
		"pen":
			# a pen (sheep or goats) of `size` [w, -, d]: dry stone, or with "stone": false a post-and-rail fence
			var sz := L.size3(it, Vector3(10, 0, 7))
			var stone_pen := bool(it.get("stone", true))
			var corners := [Vector3(-sz.x * 0.5, 0, -sz.z * 0.5), Vector3(sz.x * 0.5, 0, -sz.z * 0.5), Vector3(sz.x * 0.5, 0, sz.z * 0.5),
				Vector3(1.2, 0, sz.z * 0.5)]
			for k in range(corners.size() - 1):
				raw.append_array(_run(corners[k], corners[k + 1], stone_pen))
			raw.append_array(_run(Vector3(-1.2, 0, sz.z * 0.5), Vector3(-sz.x * 0.5, 0, sz.z * 0.5), stone_pen))
			raw.append_array(_run(Vector3(-sz.x * 0.5, 0, sz.z * 0.5), Vector3(-sz.x * 0.5, 0, -sz.z * 0.5), stone_pen))
		"flowers":
			var sz := L.size3(it, Vector3(3, 0, 1.2))
			raw.append(L.part("box", Vector3(0, -0.3, 0), Vector3(sz.x, 0.4, sz.z), SOIL.lightened(0.05)))
			var n := maxi(3, int(sz.x / 0.5))
			for k in n:
				raw.append(L.part("sphere", Vector3(-sz.x * 0.5 + (k + 0.5) * sz.x / n, 0.02, (k % 2 - 0.5) * sz.z * 0.4), Vector3(0.5, 0.45, 0.5),
					FLOWERS[(seed + k) % FLOWERS.size()] if k % 3 != 2 else LEAF))
		"banner":
			# a tall pole flying a long cloth (`color`), its top `size` m up
			var hgt := float(it.get("size", 9.0))
			var cloth: Color = col(it.get("color"), L.PALETTE.canvas_red)
			raw.append(L.part("cyl", Vector3(0, -0.5, 0), Vector3(0.35, hgt + 0.5, 0), Color(0.28, 0.2, 0.13)))
			raw.append(L.part("box", Vector3(0.9, hgt - 0.4, 0), Vector3(2.0, 0.15, 0.15), Color(0.28, 0.2, 0.13)))
			raw.append(L.part("box", Vector3(0.95, hgt - 3.6, 0), Vector3(1.6, 3.2, 0.06), cloth))
			raw.append(L.part("pyramid", Vector3(0.95, hgt - 3.6, 0), Vector3(1.6, 0.8, 0.06), cloth, 0.0, Vector3(180, 0, 0)))
			raw.append(L.part("box", Vector3(0.95, hgt - 2.3, 0.04), Vector3(0.7, 0.7, 0.04), cloth.lightened(0.45)))
		"sacks":
			for k in 4:
				raw.append(L.part("sphere", Vector3(-0.9 + k * 0.6, -0.1 + (k % 2) * 0.1, (k % 2) * 0.45), Vector3(0.75, 0.85, 0.6),
					Color(0.86, 0.82, 0.7) if k % 3 != 0 else Color(0.76, 0.68, 0.5)))
	var out: Array = []
	for p: Dictionary in raw:
		var q := p.duplicate()
		q.pos = at + b * (p.pos as Vector3)
		q.yaw = float(p.get("yaw", 0.0)) + yaw
		out.append(q)
	return flat(out)


## A fence or dry-stone run from a to b (frame-local, on the ground at each end): posts and two rails, or a wall
## of stones.
static func _run(a: Vector3, c: Vector3, stone: bool) -> Array:
	var out: Array = []
	var dir := c - a
	var length := Vector2(dir.x, dir.z).length()
	if length < 0.2:
		return out
	var ry := rad_to_deg(atan2(-dir.z, dir.x))
	var tilt := rad_to_deg(atan2(dir.y, length))
	var mid := (a + c) * 0.5
	if stone:
		# dry stone: blocks of a few metres, each its own height and shade, under a course of cap stones
		var nb := maxi(1, int(ceil(length / 2.6)))
		for k in nb:
			var p := a.lerp(c, (k + 0.5) / nb)
			var shade := Color(0.43, 0.42, 0.38).darkened(float((k * 5 + int(absf(a.x))) % 4) * 0.05)
			var hb := 1.5 + float((k * 7 + int(absf(a.z))) % 3) * 0.15
			out.append(L.part("box", p + Vector3(0, -0.5, 0), Vector3(length / nb + 0.12, hb, 0.9), shade, ry, Vector3(0, 0, tilt)))
			out.append(L.part("box", p + Vector3(0, hb - 0.6, 0), Vector3(length / nb * 0.9, 0.26, 1.0), shade.darkened(0.12), ry,
				Vector3(0, 0, tilt)))
		return out
	var timber := Color(0.42, 0.32, 0.2)
	var n := maxi(1, int(ceil(length / 2.4)))
	for k in n + 1:
		var p := a.lerp(c, float(k) / n)
		out.append(L.part("box", p + Vector3(0, -0.3, 0), Vector3(0.18, 1.5, 0.18), timber.darkened(0.15), ry))
	for y: float in [0.45, 0.95]:
		out.append(L.part("box", mid + Vector3(0, y, 0), Vector3(length, 0.12, 0.08), timber, ry, Vector3(0, 0, tilt)))
	return out


# --------------------------------------------------------------------------- halls

## A giants' longhouse of `s` [w, h, d] (Skarn's, Harrok's Hall): a stone footing, dark plank walls with posts, a
## turf roof of two slopes over plank gables, crossed horn beams at each gable, smoke louvres on the ridge, a porch
## over its door, shield racks along its front.
static func longhouse(s: Vector3, seed := 0) -> Array:
	var out: Array = []
	var wall_h := s.y * 0.45
	var timber := Color(0.3, 0.22, 0.14)
	out.append(L.part("box", Vector3(0, -1.2, 0), Vector3(s.x + 0.8, 1.9, s.z + 0.8), PLINTH))
	out.append(L.part("box", Vector3(0, -1, 0), Vector3(s.x, wall_h + 1, s.z), timber))
	var n := maxi(2, int(s.x / 4.0))
	for k in n + 1:
		var x := -s.x * 0.5 + k * s.x / n
		for sz: float in [-1.0, 1.0]:
			out.append(L.part("box", Vector3(x, -0.5, sz * (s.z * 0.5 + 0.1)), Vector3(0.7, wall_h + 0.4, 0.5), timber.darkened(0.25)))
	var rise := s.y * 0.55
	var turf: Array = ROOFS.moss[0]
	out.append_array(gable_roof(Vector3(0, wall_h, 0), s.x, s.z, rise, turf[seed % turf.size()], 1.0, timber.lightened(0.08), 1.6, 1.0))
	# the horns: two beams crossed over each gable's peak
	for sx: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			out.append(L.part("box", Vector3(sx * (s.x * 0.5 + 1.0), wall_h + rise - 1.2, t * 0.6), Vector3(0.5, 4.2, 0.5),
				timber.darkened(0.2), 0.0, Vector3(t * 38.0, 0, 0)))
	# smoke louvres on the ridge
	for k in 3:
		var x := (float(k) - 1.0) * (s.x * 0.5 - 2.0)   # (the middle one at x 0: longhouse_vent)
		out.append(L.part("box", Vector3(x, wall_h + rise - 0.2, 0), Vector3(1.8, 1.3, 1.8), timber.darkened(0.1)))
		out.append(L.part("pyramid", Vector3(x, wall_h + rise + 1.1, 0), Vector3(2.4, 0.8, 2.4), turf[0]))
	# the door and its porch
	out.append(L.part("box", Vector3(0, -0.5, s.z * 0.5 + 0.1), Vector3(5.0, 6.0, 0.4), Color(0.42, 0.3, 0.18)))
	for sx: float in [-1.0, 1.0]:
		out.append(L.part("box", Vector3(sx * 3.4, -0.5, s.z * 0.5 + 3.0), Vector3(0.7, 6.8, 0.7), timber.darkened(0.15)))
	out.append_array(gable_roof(Vector3(0, 6.2, s.z * 0.5 + 1.8), 7.6, 4.2, 2.0, turf[0], 0.6, timber, 0.5, 0.0).slice(1))
	for sx: float in [-1.0, 1.0]:
		out.append_array(item("shields", Vector3(sx * s.x * 0.3, 0.0, s.z * 0.5 + 1.0), 0.0, {"seed": seed + int(sx)}))
	return flat(out)


## The top of a longhouse's middle smoke louvre (its frame), where its hearth's smoke comes out.
static func longhouse_vent(s: Vector3) -> Vector3:
	return Vector3(0, s.y * 0.45 + s.y * 0.55 + 1.9, 0)


## The top of a hall's smoke louvre (its frame).
static func hall_vent(s: Vector3) -> Vector3:
	return Vector3(0, 1.4 + s.y * 0.55 + s.y * 0.65 + 1.8, 0)


## A great hall of `s` [w, h, d] (Edda's, Hollowmere's long hut): a stone footing, framed timber walls with windows,
## a steep thatch roof with eaves, crossed beams at the gables, a smoke louvre, a porch over its doors.
static func hall(s: Vector3, seed := 0, roof := "thatch") -> Array:
	var out: Array = []
	var timber := Color(0.3, 0.22, 0.14)
	var wall := Color(0.74, 0.62, 0.44)
	var wall_h := s.y * 0.55
	out.append(L.part("box", Vector3(0, -1, 0), Vector3(s.x + 0.6, 2.4, s.z + 0.6), PLINTH))
	out.append(L.part("box", Vector3(0, 1.4, 0), Vector3(s.x, wall_h, s.z), wall))
	var n := maxi(2, int(s.x / 3.2))
	for k in n + 1:
		var x := -s.x * 0.5 + k * s.x / n
		for sz: float in [-1.0, 1.0]:
			out.append(L.part("box", Vector3(x, 1.4, sz * (s.z * 0.5 + 0.06)), Vector3(0.45, wall_h, 0.2), timber))
			if k < n and k != n / 2:
				out.append_array(window(Vector3(x + s.x / n * 0.5, 1.4 + wall_h * 0.4, sz * s.z * 0.5), 0.0 if sz > 0 else 180.0,
					Color(0.36, 0.26, 0.16), timber, false, seed + k))
	for sz: float in [-1.0, 1.0]:
		out.append(L.part("box", Vector3(0, 1.4 + wall_h - 0.35, sz * (s.z * 0.5 + 0.08)), Vector3(s.x, 0.4, 0.22), timber))
	var spec: Array = ROOFS.get(roof, ROOFS.thatch)
	var rise := s.y * 0.65
	var roof_c: Color = spec[0][seed % (spec[0] as Array).size()]
	out.append_array(gable_roof(Vector3(0, 1.4 + wall_h, 0), s.x, s.z, rise, roof_c, float(spec[1]) + 0.2, wall, 1.0, 0.9))
	for sx: float in [-1.0, 1.0]:
		out.append(L.part("box", Vector3(sx * (s.x * 0.5 + 0.1), 1.4 + wall_h, 0), Vector3(0.25, rise * 0.9, 0.4), timber))
		for t: float in [-1.0, 1.0]:
			out.append(L.part("box", Vector3(sx * (s.x * 0.5 + 0.9), 1.4 + wall_h + rise - 0.9, t * 0.45), Vector3(0.35, 3.0, 0.35),
				timber, 0.0, Vector3(t * 36.0, 0, 0)))
	out.append(L.part("box", Vector3(0, 1.4 + wall_h + rise - 0.3, 0), Vector3(2.0, 1.2, 1.6), timber))
	out.append(L.part("roof", Vector3(0, 1.4 + wall_h + rise + 0.9, 0), Vector3(2.8, 0.9, 2.2), roof_c.darkened(0.15)))
	# the doors under a porch
	out.append(L.part("box", Vector3(0, 1.4, s.z * 0.5 + 0.1), Vector3(3.0, 4.0, 0.3), Color(0.38, 0.27, 0.16)))
	for sx: float in [-1.0, 1.0]:
		out.append(L.part("box", Vector3(sx * 2.4, -0.5, s.z * 0.5 + 2.6), Vector3(0.45, 6.4, 0.45), timber))
	out.append_array(gable_roof(Vector3(0, 5.8, s.z * 0.5 + 1.6), 5.6, 3.6, 1.6, roof_c, 0.35, timber, 0.4, 0.0).slice(1))
	out.append(L.part("box", Vector3(0, -0.5, s.z * 0.5 + 1.6), Vector3(5.2, 1.3, 3.0), PLINTH.lightened(0.05)))
	return flat(out)


## A mill house of `s` [w, h, d]: stone walls with windows, a thatch roof with eaves, a waterwheel with spokes and
## paddles on its +x end, a sack hoist under a gable hood.
static func mill(s: Vector3, seed := 0) -> Array:
	var out: Array = []
	var timber := Color(0.3, 0.22, 0.14)
	out.append(L.part("box", Vector3(0, -1, 0), Vector3(s.x, s.y + 1, s.z), Color(0.6, 0.57, 0.52)))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			out.append(L.part("box", Vector3(sx * (s.x * 0.5 - 0.2), -0.8, sz * (s.z * 0.5 - 0.2)), Vector3(0.7, s.y + 0.8, 0.7), Color(0.5, 0.48, 0.44)))
	var roof_c: Color = ROOFS.thatch[0][seed % 3]
	out.append_array(gable_roof(Vector3(0, s.y, 0), s.x, s.z, s.z * 0.5, roof_c, 0.6, Color(0.6, 0.57, 0.52), 0.7, 0.6))
	for k in 3:
		var x := -s.x * 0.33 + k * s.x * 0.33
		out.append_array(window(Vector3(x, s.y * 0.35, s.z * 0.5), 0.0, Color(0.3, 0.4, 0.3), timber, false, seed + k))
		out.append_array(window(Vector3(x, s.y * 0.35, -s.z * 0.5), 180.0, Color(0.3, 0.4, 0.3), timber, false, seed + k))
	out.append(L.part("box", Vector3(-s.x * 0.15, 0.0, s.z * 0.5 + 0.05), Vector3(1.8, 2.8, 0.2), Color(0.4, 0.28, 0.17)))
	# the wheel: its rim, spokes and paddles, turned to face along z
	var r := s.y * 0.45
	var hub := Vector3(s.x * 0.5 + 1.0, s.y * 0.4, 0)
	out.append(L.part("cyl", hub + Vector3(-0.8, 0, 0), Vector3(0.7, 1.8, 0), timber, 0.0, Vector3(0, 0, -90)))
	for k in 8:
		var a := TAU * k / 8.0
		out.append(L.part("box", hub, Vector3(0.25, r, 0.25), timber.lightened(0.1), 0.0, Vector3(rad_to_deg(a), 0, 0)))
	for k in 12:
		var a := TAU * k / 12.0
		var p := hub + Vector3(0, sin(a) * r, cos(a) * r)
		out.append(L.part("box", p, Vector3(1.4, 0.15, 0.8), Color(0.45, 0.33, 0.2), 0.0, Vector3(-rad_to_deg(a), 0, 0)))
	# the hoist hood on the -x gable
	out.append(L.part("box", Vector3(-s.x * 0.5 - 0.6, s.y * 0.7, 0), Vector3(1.2, 0.3, 1.6), timber))
	out.append(L.part("roof", Vector3(-s.x * 0.5 - 0.6, s.y * 0.7 + 1.6, 0), Vector3(1.6, 0.8, 2.0), roof_c.darkened(0.1), 90.0))
	out.append_array(item("sacks", Vector3(-s.x * 0.5 - 1.6, 0.0, s.z * 0.3), 90.0, {"seed": seed}))
	return flat(out)
