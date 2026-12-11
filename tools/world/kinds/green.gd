extends RefCounted
## Element kind "green" (P25; plan M6-M9 §2.12, decision 31): a settlement's green for big giants
## - a round sward of `radius` m in a trodden ring, ringed with low stones, and its meeting stone, where a talker
## meets a giant too big for the settlement's streets (the POI's green_m). The meeting stone is a
## solid; the rest is the structures mesh.

const L := preload("res://tools/world/layout.gd")
const TK := preload("res://tools/world/kinds/_town_kit.gd")


static func parts(el: Dictionary, ctx: Dictionary) -> Array:
	var r := float(el.get("radius", 24.0))
	# (TOWN1: no bright disc any more. The green is a square of flagstones laid on the ground stone by stone, each
	# tilted with the ground under it, so it never stands up like a stage or sinks into a slope - or, with "floor":
	# "grass", the meadow's own grass; its ring stones are weathered and set unevenly; a maypole with its ribbons,
	# benches facing in and flower beds by the meeting stone make it the town's gathering place)
	var flags := str(el.get("floor", "flags")) != "grass"
	var out: Array = []
	var step := 3.0
	var n := int(ceil(r / step))
	var seed := TK.seed_of(str(el.get("id", "green")))
	var base := Color(0.5, 0.47, 0.41)
	for i in range(-n if flags else 0, n + 1 if flags else 0):
		for j in range(-n, n + 1):
			var c := Vector2(i * step + (step * 0.5 if j % 2 != 0 else 0.0), j * step)
			if c.length() > r - step * 0.4:
				continue
			var tone := float(absi(seed + i * 31 + j * 17) % 9 - 4) * 0.025
			var col := base.lightened(tone) if tone > 0.0 else base.darkened(-tone)
			var size := Vector3(step - 0.16, 0.55, step - 0.16)
			out.append(_on_ground(ctx, Vector3(c.x, 0, c.y), size, col, 0.13))
	for k in 16:
		var a := TAU * k / 16.0
		var big := 0.8 + 0.2 * float((k * 7) % 3)
		var at := Vector3(cos(a) * (r + 0.6), 0, sin(a) * (r + 0.6))
		var stone := _on_ground(ctx, at, Vector3(0.8 * big, 1.1 * big + 0.5, 0.7 * big), Color(0.38, 0.37, 0.34).darkened(0.06 * float(k % 3)),
			1.1 * big, rad_to_deg(a) + 11.0 * (k % 3))
		out.append(stone)
	out.append(L.part("box", Vector3(0, -0.5, -r * 0.4), Vector3(3.0, 4.2, 1.8), "stone", 8.0))
	out.append(L.part("box", Vector3(0, 2.2, -r * 0.4 + 0.92), Vector3(0.9, 0.9, 0.1), "rune", 8.0))
	for sx: float in [-1.0, 1.0]:
		out.append_array(TK.item("flowers", Vector3(sx * 3.2, 0, -r * 0.4 + 0.4), 8.0, {"size": [2.6, 0, 1.2], "seed": int(sx + 2)}))
	# the maypole, opposite the stone, its ribbons hanging out and down
	var mp := Vector3(0, 0, r * 0.55)
	out.append(L.part("cyl", mp + Vector3(0, -0.5, 0), Vector3(0.5, 9.5, 0), "timber"))
	out.append(L.part("sphere", mp + Vector3(0, 8.8, 0), Vector3(1.0, 0.9, 1.0), TK.LEAF))
	for k in 6:
		var a := TAU * k / 6.0
		out.append(L.part("box", mp + Vector3(cos(a) * 0.9, 4.4, sin(a) * 0.9), Vector3(0.1, 4.6, 0.32), TK.CLOTHS[k % TK.CLOTHS.size()],
			-rad_to_deg(a), Vector3(0, 0, 12.0)))
	# benches facing in
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0
		out.append_array(TK.item("bench", Vector3(cos(a) * r * 0.82, 0, sin(a) * r * 0.82), 90.0 - rad_to_deg(a), {"seed": k}))
	return TK.flat(out)


## A part of `size` at `at` (the element's frame) on the ground under it, standing `top` m out of it and tilted
## with the ground (flat where there is no ground to read).
static func _on_ground(ctx: Dictionary, at: Vector3, size: Vector3, color: Color, top: float, yaw := 0.0) -> Dictionary:
	if ctx.get("field") == null or ctx.get("frame") == null:
		return L.part("box", Vector3(at.x, top - size.y, at.z), size, color, yaw)
	var xf: Transform3D = ctx.frame
	var f: HeightField = ctx.field
	var h := func(x: float, z: float) -> float:
		var w := xf * Vector3(x, 0, z)
		return f.sample(w.x, w.z) - xf.origin.y
	var e := maxf(size.x, size.z) * 0.5
	var sx := (float(h.call(at.x + e, at.z)) - float(h.call(at.x - e, at.z))) / (2.0 * e)
	var sz := (float(h.call(at.x, at.z + e)) - float(h.call(at.x, at.z - e))) / (2.0 * e)
	# (the tilt is applied before the yaw: a turned stone leans a little off the slope, as set stones do)
	return L.part("box", Vector3(at.x, float(h.call(at.x, at.z)) + top - size.y, at.z), size, color, yaw,
		Vector3(-rad_to_deg(atan(sz)), 0.0, rad_to_deg(atan(sx))))


static func solids(el: Dictionary, _ctx: Dictionary) -> Array:
	var r := float(el.get("radius", 24.0))
	return [L.solid("box", Vector3(0, 1.6, -r * 0.4), Vector3(3.0, 4.2, 1.8), 8.0)]


static func build(_kit: SceneKit, el: Dictionary, ctx: Dictionary) -> Node3D:
	return L.parts_node("Green", parts(el, ctx))
