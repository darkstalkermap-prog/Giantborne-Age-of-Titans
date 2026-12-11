extends RefCounted
## Element kind "hall" (P25): a great building of `size` [w, h, d]: style "hall" (a timber hall on
## a stone footing with a steep roof: Edda's hall, Hollowmere's long hut), "longhouse" (a giants'
## 40 m longhouse with a turf roof: Skarn, Harrok's Hall), "keep" (a stone keep with crenels and a
## corner turret: Fort Aldmere's), "mill" (a mill house with its wheel). Structures mesh; solid body.

const L := preload("res://tools/world/layout.gd")
const TK := preload("res://tools/world/kinds/_town_kit.gd")


static func parts(el: Dictionary, _ctx: Dictionary) -> Array:
	var s := L.size3(el, Vector3(30, 10, 14))
	var out: Array = []
	match str(el.get("style", "hall")):
		"keep":
			out.append(L.part("box", Vector3(0, -1, 0), Vector3(s.x, s.y + 1, s.z), "stone"))
			for i in 4:
				var cx := (-0.5 + (i % 2)) * (s.x - 2.0)
				var cz := (-0.5 + (i / 2)) * (s.z - 2.0)
				out.append(L.part("box", Vector3(cx, s.y, cz), Vector3(2.4, 2.2, 2.4), "stone_dark"))
			out.append(L.part("cyl", Vector3(s.x * 0.35, s.y, -s.z * 0.3), Vector3(s.x * 0.3, s.y * 0.45, 0), "stone_light"))
			out.append(L.part("cone", Vector3(s.x * 0.35, s.y * 1.45, -s.z * 0.3), Vector3(s.x * 0.36, s.y * 0.35, 0), "roof_slate"))
			out.append(L.part("box", Vector3(0, s.y + 2.2, 0), Vector3(0.4, 8.0, 0.4), "timber_dark"))
			out.append(L.part("box", Vector3(1.6, s.y + 7.4, 0), Vector3(3.0, 2.0, 0.2), "banner_blue"))
		# (TOWN1: the longhouse, the mill and the hall are the town kit's - framed walls, roofs with eaves, doors and
		# windows; same footprints and heights as before)
		"longhouse":
			out.append_array(TK.longhouse(s, TK.seed_of(str(el.get("id", "longhouse")))))
		"mill":
			out.append_array(TK.mill(s, TK.seed_of(str(el.get("id", "mill")))))
		_:
			out.append_array(TK.hall(s, TK.seed_of(str(el.get("id", "hall")))))
	return out


static func solids(el: Dictionary, _ctx: Dictionary) -> Array:
	var s := L.size3(el, Vector3(30, 10, 14))
	var h := s.y * (0.6 if str(el.get("style", "hall")) == "longhouse" else 1.0)
	return [L.solid("box", Vector3(0, h * 0.5 - 0.5, 0), Vector3(s.x, h + 1.0, s.z))]


## The world point its hearth smokes from (chimney_smoke.gd): a longhouse's or a hall's louvre.
static func chimneys(el: Dictionary, ctx: Dictionary) -> Array:
	var s := L.size3(el, Vector3(30, 10, 14))
	match str(el.get("style", "hall")):
		"longhouse":
			return [(L.frame(el, ctx) as Transform3D) * TK.longhouse_vent(s)]
		"hall":
			return [(L.frame(el, ctx) as Transform3D) * TK.hall_vent(s)]
	return []


static func build(_kit: SceneKit, el: Dictionary, ctx: Dictionary) -> Node3D:
	return L.parts_node("Hall", parts(el, ctx))
