class_name HornSetting
extends LandSetting
## E5 (decision E5-3): the Hornstone's setting, made at load (RockKit: no file, no world data) - what the rim's coarse
## terrain cannot draw at the foot of the Sundered Horns:
##   * the wall behind the stone given shape: buttresses of broken rock stepped in strata along the cliff's foot and a
##     second row up its slope, the talus fallen from them lying at their feet;
##   * the cleft between the Horns given depth: its two sides lined with sheer walls that darken as they go in, and two
##     chockstones wedged high between them;
##   * things of a man's size on the Horn Way, so a giant of 140 ft reads as one: the old kings' waymarkers either side
##     of it, a herders' ruined bothy, a sheepfold's broken wall by the King's Track, a cairn, wind-killed trees.
## Laid on the ground (WorldRoot.height_at) a group a frame once the chunk under it is loaded; the meshes are kept for
## the run (the same numbers every time). Nothing solid: a giant walks through what is under his ankle, and the rock is
## out of his way at the wall. Added by LastChainLook beside the last chain (one per prop). Presentation only.

const NAME := "HornSetting"
const ROCK := Color(0.37, 0.365, 0.355)
## The clear ground the setting keeps off: the Hornstone, the staple and the chain's way north, the shrine's pad.
const KEEP_CLEAR := [[Vector2(-376, -1634), 16.0], [Vector2(-404, -1624), 22.0], [Vector2(-382, -1594), 16.0]]
## The cleft's mouth (x either side of its middle at -402) and how far north the cliff's foot line is looked for.
const CLEFT_X := -402.0
const CLEFT_HALF := 20.0
const GROUPS := ["wall", "upper", "cleft", "talus", "works"]

## Adds the setting under `parent` (the last chain's prop) unless it has one.
static func ensure(parent: Node) -> void:
	if parent == null or parent.get_node_or_null(NAME) != null or not parent.is_inside_tree():
		return
	if parent.get_tree().get_first_node_in_group(WorldRoot.WORLD_GROUP) == null:
		return   # (only in the real world: the setting is laid on its ground)
	var s := HornSetting.new()
	s.name = NAME
	s.top_level = true
	parent.add_child(s)


func groups() -> PackedStringArray:
	return PackedStringArray(GROUPS)


func probes() -> Array:
	return [Vector2(-400, -1640), Vector2(-470, -1700), Vector2(-330, -1700), Vector2(-402, -1780)]


func _style(g: String) -> Array:
	return [520.0 if g in ["talus", "works"] else 1600.0, g != "talus"]


func _clear(x: float, z: float, pad := 0.0) -> bool:
	for k: Array in KEEP_CLEAR:
		if Vector2(x, z).distance_to(k[0] as Vector2) < float(k[1]) + pad:
			return false
	return true


## The cliff's foot north of the Hoarfell at `x`: the first z (going north) where the ground rises 8 m over the field.
func _foot_z(x: float) -> float:
	return _foot(Vector2(x, -1636.0), Vector2(0, -1), 8.0, 64.0).y


func _build(g: String) -> ArrayMesh:
	var kit := RockKit.new(9301 + GROUPS.find(g) * 7919)
	var r := kit.rng()
	match g:
		"wall", "upper":
			# the buttresses: along the foot (upper: a second row up the slope), none in the cleft's mouth
			var x := -486.0 + r.randf_range(0.0, 6.0)
			while x < -316.0:
				var fz := _foot_z(x)
				if absf(x - CLEFT_X) > CLEFT_HALF + 4.0 and _clear(x, fz, 12.0):
					var back := r.randf_range(0.0, 6.0) if g == "wall" else r.randf_range(16.0, 30.0)
					var z := fz - back
					var by := _h(x, z) - 5.0
					var hh := r.randf_range(22.0, 58.0) if g == "wall" else r.randf_range(50.0, 110.0)
					var rad := Vector3(r.randf_range(9.0, 15.0), 0, r.randf_range(7.0, 12.0))
					var tone := ROCK.lerp(STONE_WARM, r.randf() * 0.4).darkened(r.randf_range(0.0, 0.14))
					kit.crag(Vector3(x, by, z), hh, rad, tone, Vector3(r.randf_range(-4, 4), 0, -hh * r.randf_range(0.15, 0.35)),
						r.randi_range(6, 8), 0.45, r.randf_range(0.3, 0.55))
				x += r.randf_range(9.0, 15.0) if g == "wall" else r.randf_range(13.0, 20.0)
		"cleft":
			# the cleft's sides: sheer walls going in, darker the deeper; two chockstones wedged high between them
			for side: float in [-1.0, 1.0]:
				var z := -1652.0
				while z > -1786.0:
					var x := CLEFT_X + side * r.randf_range(22.0, 27.0)
					var depth := clampf((-1652.0 - z) / 130.0, 0.0, 1.0)
					var by := _h(x, z) - 8.0
					var hh := r.randf_range(130.0, 210.0) * lerpf(0.8, 1.1, depth)
					var tone := STONE.lerp(DARK, 0.35 + 0.55 * depth).darkened(r.randf_range(0.0, 0.1))
					kit.crag(Vector3(x, by, z), hh, Vector3(r.randf_range(9.0, 13.0), 0, r.randf_range(8.0, 12.0)), tone,
						Vector3(-side * r.randf_range(2.0, 6.0), 0, r.randf_range(-6, 2)), 7, 0.55, 0.75)
					z -= r.randf_range(10.0, 15.0)
			kit.boulder(Vector3(CLEFT_X + 1.0, _h(CLEFT_X, -1772.0) + 150.0, -1772.0), Vector3(16, 10, 11), DARK, 0.6, 3, 7)
			kit.boulder(Vector3(CLEFT_X - 2.0, _h(CLEFT_X, -1786.0) + 110.0, -1786.0), Vector3(13, 8, 10), DARK.darkened(0.2), 0.6, 3, 7)
		"talus":
			# what fell from the wall: a band of stones along its foot, thinning out onto the field
			var x := -488.0
			while x < -314.0:
				var fz := _foot_z(x)
				for k in 3:
					var out := r.randf_range(-4.0, 26.0) * (1.0 if k < 2 else 1.6)
					var z := fz + out
					var xx := x + r.randf_range(-5.0, 5.0)
					if not _clear(xx, z, 4.0) or absf(xx - CLEFT_X) < 10.0 and z < -1648.0:
						continue
					var s := r.randf_range(1.2, 4.5) * (1.6 if out < 4.0 else 1.0)
					kit.boulder(Vector3(xx, _h(xx, z) - s * 0.35, z), Vector3(s, s * r.randf_range(0.5, 0.8), s * r.randf_range(0.7, 1.0)),
						STONE.lerp(STONE_WARM, r.randf()).darkened(r.randf_range(0.0, 0.15)), 0.3)
				x += r.randf_range(4.0, 7.0)
		"works":
			_works(kit)
	return kit.mesh()


## Things of a man's size: the waymarkers, the bothy, the sheepfold's wall, a cairn, dead trees.
func _works(kit: RockKit) -> void:
	var r := kit.rng()
	# the old kings' waymarkers either side of the Horn Way (a man's height and a half)
	for at: Vector2 in [Vector2(-397, -1569), Vector2(-377, -1570), Vector2(-399, -1607), Vector2(-364, -1607),
			Vector2(-420, -1560), Vector2(-355, -1562)]:
		kit.standing_stone(Vector3(at.x, _h(at.x, at.y), at.y), r.randf_range(2.3, 2.9), r.randf_range(0.8, 1.05), STONE_WARM)
	# a herders' bothy, roofless: three walls of coursed stone and a doorway, one end fallen
	var o := Vector2(-336, -1602)
	var yaw := deg_to_rad(18.0)
	var b := Basis(Vector3.UP, yaw)
	var gy := _h(o.x, o.y)
	var walls := [[Vector3(-3.2, 0, -2.4), Vector3(3.2, 0, -2.4), 2.0], [Vector3(3.2, 0, -2.4), Vector3(3.2, 0, 2.4), 1.7],
		[Vector3(-3.2, 0, -2.4), Vector3(-3.2, 0, 2.4), 1.2], [Vector3(-3.2, 0, 2.4), Vector3(-0.6, 0, 2.4), 1.8],
		[Vector3(0.9, 0, 2.4), Vector3(3.2, 0, 2.4), 1.5]]
	for w: Array in walls:
		_wall(kit, gy, o, b, w[0], w[1], float(w[2]))
	# its lintel fallen across the doorway, a few stones tumbled out of the low end
	var lc := Vector3(o.x, gy, o.y) + b * Vector3(0.2, 0.25, 3.3)
	kit.block(lc, Vector3(1.4, 0.22, 0.3), b * Basis(Vector3.UP, 0.4), STONE_WARM, 0.7, 0.06)
	for k in 5:
		var p := b * Vector3(-4.2 - r.randf_range(0, 1.6), 0, r.randf_range(-2.0, 2.0))
		kit.boulder(Vector3(o.x + p.x, gy - 0.1, o.y + p.z), Vector3(0.35, 0.22, 0.3) * r.randf_range(0.8, 1.3), STONE_WARM, 0.6)
	# the sheepfold's broken wall by the King's Track
	var fold := [Vector2(-476, -1590), Vector2(-452, -1596), Vector2(-434, -1600), Vector2(-428, -1616)]
	for i in fold.size() - 1:
		var a: Vector2 = fold[i]
		var c: Vector2 = fold[i + 1]
		var steps := int(a.distance_to(c) / 1.2)
		for k in steps:
			if r.randf() < 0.12:
				continue   # (gaps where it fell)
			var t := (float(k) + 0.5) / float(steps)
			var p := a.lerp(c, t)
			var hh := r.randf_range(0.9, 1.35)
			var yw := atan2(c.x - a.x, c.y - a.y)
			var gyy := _h(p.x, p.y)
			for course in int(hh / 0.4):
				kit.block(Vector3(p.x, gyy + 0.2 + 0.42 * course, p.y), Vector3(0.62, 0.2, 0.36), Basis(Vector3.UP, yw + r.randf_range(-0.15, 0.15)),
					STONE.darkened(r.randf_range(0.0, 0.15)), 0.75, 0.1)
	# a cairn where the Horn Way leaves the track
	var cz := Vector2(-417, -1577)
	var y := _h(cz.x, cz.y) - 0.2
	var w := 1.9
	for k in 5:
		var hh := w * 0.5
		kit.boulder(Vector3(cz.x + r.randf_range(-0.12, 0.12), y, cz.y + r.randf_range(-0.12, 0.12)), Vector3(w * 0.5, hh * 0.5, w * 0.45),
			STONE_WARM, 0.7)
		y += hh * 0.8
		w *= 0.78
	# wind-killed trees
	for t: Array in [[Vector2(-352, -1572), 7.5], [Vector2(-430, -1584), 6.2], [Vector2(-447, -1624), 8.0],
			[Vector2(-327, -1628), 6.8], [Vector2(-462, -1574), 5.6], [Vector2(-318, -1590), 7.0]]:
		var p: Vector2 = t[0]
		kit.dead_tree(Vector3(p.x, _h(p.x, p.y), p.y), float(t[1]))


## A dry-stone wall from `a` to `b` (the bothy's frame), `height` at its best, its top broken.
func _wall(kit: RockKit, gy: float, o: Vector2, b: Basis, a: Vector3, c: Vector3, height: float) -> void:
	var r := kit.rng()
	var length := a.distance_to(c)
	var n := maxi(int(length / 0.9), 1)
	var dir := (c - a) / length
	var yw := atan2(dir.x, dir.z)
	for k in n:
		var p := a + dir * (length * (float(k) + 0.5) / float(n))
		var hh := height * r.randf_range(0.55, 1.0)
		var courses := maxi(int(hh / 0.38), 1)
		for course in courses:
			var w := b * (p + Vector3(0, 0.2 + 0.4 * float(course), 0))
			kit.block(Vector3(o.x, gy, o.y) + w, Vector3(0.5, 0.19, 0.32), b * Basis(Vector3.UP, yw + r.randf_range(-0.1, 0.1)),
				STONE_WARM.darkened(r.randf_range(0.0, 0.14)), 0.7, 0.1)
