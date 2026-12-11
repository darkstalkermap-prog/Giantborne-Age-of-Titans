extends RefCounted
## Element kind "town_life" (TOWN1): the everyday life of a town - its well and market cross, carts, hay, woodpiles,
## washing lines, gardens, stalls, lantern posts, benches, barrels, fences, bunting, beehives, troughs, signposts,
## racks, boats and nets, shield racks, pens and flower beds (tools/world/kinds/_town_kit.gd item()), and its
## outbuildings ("cottage": a small house of the town's look). Static: merged into its chunk's structures mesh, so a
## whole town's life costs no draw call of its own. The element's pos is the town's middle; each item is
##   {"style", "at": [dx, dz] (metres from pos, world axes), "yaw" (degrees), "size", "color", "seed", "lift" (m up),
##    "float" (true: on the water's surface where there is water)}
## on the ground under it; a "fence" / "stone_wall" / "bunting" item has "points": [[dx, dz] or [dx, dz, height]].
## Solids: the well, the market cross, a cart, a stall, a pen's walls and a cottage are navigation obstacles and
## stop the giant's feet as any small building does; the rest is dressing he walks over.

const L := preload("res://tools/world/layout.gd")
const TK := preload("res://tools/world/kinds/_town_kit.gd")
## The solid box of each solid style: [size, centre] in the item's own frame.
const SOLID := {
	"well": [Vector3(3.2, 3.0, 3.2), Vector3(0, 1.3, 0)],
	"cross": [Vector3(4.6, 2.0, 4.6), Vector3(0, 0.6, 0)],
	"cart": [Vector3(3.4, 1.6, 2.0), Vector3(0, 0.8, 0)],
	"stall": [Vector3(3.4, 1.0, 1.2), Vector3(0, 0.5, 0.5)],
}


## The key an element's item seeds come from: its id, else its "seed_key" (the town's name).
static func _key(el: Dictionary) -> String:
	return str(el.get("id", el.get("seed_key", "town")))


static func _world(el: Dictionary, it: Dictionary, key := "at") -> Vector2:
	var p := L.pos2(el)
	var a: Array = it.get(key, [0, 0])
	return p + Vector2(float(a[0]), float(a[1]))


## An item's place in the element's frame, on the ground (ctx.field) under it.
static func _local(el: Dictionary, it: Dictionary, ctx: Dictionary) -> Vector3:
	var w := _world(el, it)
	if ctx.get("field") == null or ctx.get("frame") == null:
		var a: Array = it.get("at", [0, 0])
		return Vector3(float(a[0]), float(it.get("lift", 0.0)), float(a[1]))
	var lp := L.local_point(ctx, w.x, w.y, float(it.get("lift", 0.0)))
	if bool(it.get("float", false)) and ctx.get("feats") != null:
		# (a boat rides on the water there, if there is water)
		var surface := (ctx.feats as WorldFeatures).water_surface_at(ctx.field, w.x, w.y)
		if not is_nan(surface):
			lp = (ctx.frame as Transform3D).affine_inverse() * Vector3(w.x, surface + 0.35, w.y)
	return lp


## The yaw of an item in the element's frame (its "yaw" is a world yaw).
static func _yaw(el: Dictionary, it: Dictionary) -> float:
	return float(it.get("yaw", 0.0)) - float(el.get("yaw", 0.0))


static func parts(el: Dictionary, ctx: Dictionary) -> Array:
	var out: Array = []
	var look := TK.look_of(el)
	var k := 0
	for it: Dictionary in el.get("items", []):
		k += 1
		var style := str(it.get("style", ""))
		var seed := int(it.get("seed", TK.seed_of("%s.%d" % [_key(el), k])))
		var rec := it.duplicate()
		rec["seed"] = seed
		if style in ["fence", "stone_wall", "bunting"]:
			var pts: Array = []
			var heights: Array = []
			for q: Array in it.get("points", []):
				var w := L.pos2(el) + Vector2(float(q[0]), float(q[1]))
				var lp := L.local_point(ctx, w.x, w.y) if ctx.get("field") != null and ctx.get("frame") != null \
					else Vector3(float(q[0]), 0.0, float(q[1]))
				var up := float(q[2]) if q.size() > 2 else (4.0 if style == "bunting" else 0.0)
				lp.y += up
				heights.append(up)
				pts.append(lp)
			rec["points_local"] = pts
			out.append_array(TK.item(style, Vector3.ZERO, 0.0, rec))
			if style == "bunting":
				# the poles the bunting hangs from
				for i in pts.size():
					var p: Vector3 = pts[i]
					var hgt := float(heights[i])
					out.append(L.part("box", Vector3(p.x, p.y - hgt - 0.4, p.z), Vector3(0.24, hgt + 0.6, 0.24), Color(0.3, 0.22, 0.14), 0.0,
						Vector3.ZERO))
				TK.flat(out)
			continue
		var at := _local(el, it, ctx)
		var yaw := _yaw(el, it)
		if style == "cottage" or style == "shed":
			var s := L.size3(it, Vector3(7, 4, 6) if style == "cottage" else Vector3(5, 3, 4))
			var opts := {"look": str(it.get("look", look)), "seed": seed, "extras": style == "cottage"}
			if it.has("roof"):
				opts["roof"] = str(it.roof)
			var b := Basis(Vector3.UP, deg_to_rad(yaw))
			for p: Dictionary in TK.cottage(s, opts):
				var q := p.duplicate()
				q.pos = at + b * (p.pos as Vector3)
				q.yaw = float(p.get("yaw", 0.0)) + yaw
				out.append(q)
			continue
		out.append_array(TK.item(style, at, yaw, rec))
	return out


static func solids(el: Dictionary, ctx: Dictionary) -> Array:
	var out: Array = []
	for it: Dictionary in el.get("items", []):
		var style := str(it.get("style", ""))
		var at := Vector3.ZERO
		var yaw := 0.0
		if SOLID.has(style) or style in ["cottage", "shed"]:
			at = _local(el, it, ctx)
			yaw = _yaw(el, it)
		if SOLID.has(style):
			var spec: Array = SOLID[style]
			var b := Basis(Vector3.UP, deg_to_rad(yaw))
			out.append(L.solid("box", at + b * (spec[1] as Vector3), spec[0], yaw))
		elif style in ["cottage", "shed"]:
			var s := L.size3(it, Vector3(7, 4, 6) if style == "cottage" else Vector3(5, 3, 4))
			out.append(L.solid("box", at + Vector3(0, (s.y + 0.5) * 0.5 - 0.5, 0), Vector3(s.x, s.y + 0.5, s.z), yaw))
	return out


## The world points its cottages' chimneys smoke from (chimney_smoke.gd).
static func chimneys(el: Dictionary, ctx: Dictionary) -> Array:
	var out: Array = []
	var xf := L.frame(el, ctx)
	var c := ctx.duplicate()
	c["frame"] = xf
	var look := TK.look_of(el)
	var k := 0
	for it: Dictionary in el.get("items", []):
		k += 1
		if str(it.get("style", "")) != "cottage":
			continue
		var seed := int(it.get("seed", TK.seed_of("%s.%d" % [_key(el), k])))
		var opts := {"look": str(it.get("look", look)), "seed": seed}
		if it.has("roof"):
			opts["roof"] = str(it.roof)
		var s := L.size3(it, Vector3(7, 4, 6))
		var local := _local(el, it, c) + Basis(Vector3.UP, deg_to_rad(_yaw(el, it))) * TK.chimney_top(s, opts)
		out.append(xf * local)
	return out


static func build(_kit: SceneKit, el: Dictionary, ctx: Dictionary) -> Node3D:
	return L.parts_node("TownLife", parts(el, ctx))
