class_name AshfellSetting
extends LandSetting
## E5 (decision E5-6): the Ashfell round the Ember Hollow, burned - the land was the Hoarfell's grey heath with nothing
## of the fire in it but the road: heath-trees burned to black stumps and bare charred limbs, stones blackened by the
## heat and split, a few cairns of the herders' standing scorched. No snow lies on what the fire touched. Added by
## LandSettings where the hollow's chunk loads. Presentation only.

const NAME := "AshfellSetting"
const CHAR := Color(0.085, 0.075, 0.07)
const CHAR_STONE := Color(0.27, 0.25, 0.23)
const GROUPS := ["trees", "stones"]
## What it keeps off: the beck's pools, the camp, Thornstead, the hollow's middle (where he fights).
const KEEP := [[Vector2(694, -1312), 34.0], [Vector2(692, -1252), 32.0], [Vector2(700, -1186), 30.0],
	[Vector2(556, -1310), 30.0], [Vector2(774, -1198), 28.0], [Vector2(700, -1240), 40.0], [Vector2(610, -1196), 26.0]]
const AREA := Rect2(518, -1392, 246, 292)


func groups() -> PackedStringArray:
	return PackedStringArray(GROUPS)


func probes() -> Array:
	return [Vector2(520, -1390), Vector2(762, -1102), Vector2(700, -1240)]


func _style(g: String) -> Array:
	return [520.0, g == "trees"]


func _free(p: Vector2) -> bool:
	for k: Array in KEEP:
		if p.distance_to(k[0] as Vector2) < float(k[1]):
			return false
	return true


func _build(g: String) -> ArrayMesh:
	var kit := RockKit.new(4201 + GROUPS.find(g) * 7919)
	var r := kit.rng()
	var n := 46 if g == "trees" else 60
	var placed := 0
	var tries := 0
	while placed < n and tries < n * 6:
		tries += 1
		var p := AREA.position + Vector2(r.randf() * AREA.size.x, r.randf() * AREA.size.y)
		if not _free(p):
			continue
		placed += 1
		var y := _h(p.x, p.y)
		if g == "trees":
			if r.randf() < 0.35:
				# a stump, burned off a man's height up
				kit._limb(Vector3(p.x, y - 0.3, p.y), Vector3(p.x + r.randf_range(-0.3, 0.3), y + r.randf_range(1.2, 2.6), p.y), 0.45, 0.32, CHAR, 0.0)
			else:
				kit.dead_tree(Vector3(p.x, y, p.y), r.randf_range(4.5, 8.5), CHAR.lightened(r.randf_range(0.0, 0.06)), 0.0)
		else:
			var s := r.randf_range(0.9, 3.4) * (1.8 if r.randf() < 0.1 else 1.0)
			kit.boulder(Vector3(p.x, y - s * 0.35, p.y), Vector3(s, s * 0.6, s * 0.85), CHAR_STONE.darkened(r.randf_range(0.0, 0.25)), 0.0)
	return kit.mesh()
