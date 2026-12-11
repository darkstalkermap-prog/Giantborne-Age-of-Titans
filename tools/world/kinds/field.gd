extends RefCounted
## Element kind "field" (P25): a field of `size` [w, d] in strips along local x - style "wheat",
## "barley" (golden) or "green" (young crops), alternating with darker furrows, 0.6 m tall and
## following the ground under each strip. Crops never collide (no solids): a giant walks through.

const L := preload("res://tools/world/layout.gd")


static func parts(el: Dictionary, ctx: Dictionary) -> Array:
	var s := L.size3(el, Vector3(60, 0.6, 40))
	var strips := maxi(2, int(s.z / 6.0))
	var green := str(el.get("style", "wheat")) == "green"
	var crop: Color = L.color_of("crop_green" if green else "crop")
	var soil: Color = L.color_of("soil")
	var xf: Transform3D = ctx.frame
	var f: HeightField = ctx.field
	var out: Array = []
	# (TOWN1: each strip is drills - low ridges that catch the light - in pieces of about 12 m along it, each on the
	# ground under it and a little lighter or darker than its neighbours, so a field reads as grown, not painted;
	# the furrows' strips are ploughed ridges of soil)
	var pieces := maxi(1, int(round(s.x / 12.0)))
	var seed := absi(hash(str(el.get("id", "field"))))
	for k in strips:
		var z := -s.z * 0.5 + (k + 0.5) * s.z / strips
		var width := s.z / strips * 0.86
		var drills := 3 if k % 2 == 0 else 4
		for i in pieces:
			var x := -s.x * 0.5 + (i + 0.5) * s.x / pieces
			var len := s.x / pieces + 0.2
			var y := _ground(xf, f, x, z)
			# (tilted with the ground under it, along and across, so no piece sinks into a slope)
			var slope_x := (_ground(xf, f, x + len * 0.5, z) - _ground(xf, f, x - len * 0.5, z)) / len
			var slope_z := (_ground(xf, f, x, z + width * 0.5) - _ground(xf, f, x, z - width * 0.5)) / width
			var tilt := Vector3(-rad_to_deg(atan(slope_z)), 0.0, rad_to_deg(atan(slope_x)))
			var jitter := float((seed / (1 + i + k * 7)) % 7 - 3) * 0.022
			var c: Color = crop if k % 2 == 0 else soil
			c = c.lightened(jitter) if jitter > 0.0 else c.darkened(-jitter)
			out.append(L.part("box", Vector3(x, y - 0.6, z), Vector3(len, 0.8, width), c.darkened(0.12), 0.0, tilt))
			for dr in drills:
				var dz := -width * 0.5 + (dr + 0.5) * width / drills
				var at := Vector3(x, y + 0.15 + slope_z * dz, z + dz)
				out.append(L.part("roof", at, Vector3(len, s.y if k % 2 == 0 else 0.35, width / drills * 0.98), c, 0.0,
					Vector3(0.0, 0.0, tilt.z)))
	for p: Dictionary in out:
		p["flat"] = true
	return out


## The ground's height at (x, z) of the field's frame, in the frame.
static func _ground(xf: Transform3D, f: HeightField, x: float, z: float) -> float:
	var w := xf * Vector3(x, 0, z)
	return f.sample(w.x, w.z) - xf.origin.y


static func solids(_el: Dictionary, _ctx: Dictionary) -> Array:
	return []


static func build(_kit: SceneKit, el: Dictionary, ctx: Dictionary) -> Node3D:
	return L.parts_node("Field", parts(el, ctx))
