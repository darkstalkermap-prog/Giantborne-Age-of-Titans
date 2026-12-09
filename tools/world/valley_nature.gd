class_name ValleyNature
extends RefCounted
## WORLD1: the Valley's natural look for its builder (tools/builders/valley.gd), from the nature builder's materials
## and meshes (tools/builders/nature.gd, assets/world/nature/):
##   * the ground mask (assets/world/nature/valley_mask.res, an Image; its texture valley_mask_tex.res): one texel a
##     metre over MASK_RECT, R gravel road (the layout's roads), G dirt (dirt ground, the riverbed, round the houses),
##     B forest floor, A paving; the rest grass. One ground material draws every ground plane through it, and the
##     grass field (GrassField) reads it on the CPU;
##   * the cliffs: each district's cliff boxes as one rock mesh per material (NatureMeshes.cliffs; the boxes keep
##     their collision and the navigation, invisible), saved as assets/world/nature/valley/<district>_<mat>.res;
##   * the trees: the layout's scenery and ridge trees as textured firs and broadleaves (TREE_KINDS) of about the
##     height their trunk gave the blockout, each a near mesh (to NEAR_END_M) and a far one (NEAR_END_M on, the
##     scenery's distance: the valley_scenery group);
##   * boulders at the cliffs' feet and ferns on the forest floor (visual only).
## Everything is seeded by the layout: the same layout builds the same Valley.

const NATURE_DIR := "res://assets/world/nature/"
const OUT_DIR := "res://assets/world/nature/valley/"
const MASK_PATH := "res://assets/world/nature/valley/valley_mask.res"
const MASK_TEX_PATH := "res://assets/world/nature/valley/valley_mask_tex.res"
## x0, z0, width, depth (m) of the mask: the map and its rim.
const MASK_RECT := Rect2(-212, -212, 432, 424)
const MASK_PX_M := 1.0
## A road's soft shoulder (m past its half width) and a ground patch's soft edge.
const ROAD_SOFT_M := 1.6
const PATCH_SOFT_M := 3.0
## The tree variants (nature MESHES keys) and how often each stands: firs mostly, some broadleaves at the forest's edge.
const TREE_KINDS := ["fir_a", "fir_b", "fir_c", "fir_a", "fir_b", "broad_a", "fir_c", "broad_b"]
const NEAR_END_M := 85.0
## The trees are drawn this much taller than the blockout's (7 + 6 r m).
const TREE_HEIGHT_K := 1.2
## How far into the map (m) a cliff's face counts as the map's edge (not drawn: nobody sees its back).
const EDGE_BOUNDS := Rect2(-210, -210, 428, 420)
const CLIFF_MATS := {"cliff": "mat_cliff", "cliff_dark": "mat_cliff_dark"}


static func mat(key: String) -> Material:
	return load(NATURE_DIR + key + ".tres") as Material


static func mesh(key: String) -> Mesh:
	return load(NATURE_DIR + "meshes/" + key + ".res") as Mesh


## The kinds of the nature meshes a district may draw (valley _unit_meshes adds these).
static func mesh_kinds() -> Array:
	var out := []
	for k: String in ["fir_a", "fir_b", "fir_c", "broad_a", "broad_b"]:
		out.append(k)
		out.append(k + "_far")
	out.append_array(["boulder_a", "boulder_b", "boulder_c", "fern", "bush_a", "bush_b"])
	return out


static func is_nature_kind(kind: String) -> bool:
	return mesh_kinds().has(kind)


# --------------------------------------------------------------------------- the ground mask

static func mask_image(layout: Dictionary) -> Image:
	var w := int(MASK_RECT.size.x / MASK_PX_M)
	var h := int(MASK_RECT.size.y / MASK_PX_M)
	var r := PackedFloat32Array()
	r.resize(w * h)
	var g := r.duplicate()
	var b := r.duplicate()
	var a := r.duplicate()
	var chans := {"dirt": g, "forest_floor": b, "pavement": a}
	for e: Dictionary in layout.get("ground", []):
		var ch: Variant = chans.get(str(e.get("mat", "")))
		if ch != null:
			_patch(ch, w, h, _rect(e), PATCH_SOFT_M)
	for e: Dictionary in layout.get("water", []):
		_patch(g, w, h, _rect(e).grow(1.5), PATCH_SOFT_M)
	for e: Dictionary in layout.get("houses", []):
		var p := Vector2(float(e.pos[0]), float(e.pos[1]))
		var s := Vector2(float(e.size[0]), float(e.size[1]))
		_disc(g, w, h, p, s.length() * 0.5 + 2.5, 4.0, 0.75)
	for rd: Dictionary in layout.get("roads", []):
		var pts: Array = rd.points
		var half := float(rd.get("w", 12.0)) * 0.5
		for i in pts.size() - 1:
			_segment(r, w, h, Vector2(float(pts[i][0]), float(pts[i][1])), Vector2(float(pts[i + 1][0]), float(pts[i + 1][1])),
				half)
	var data := PackedByteArray()
	data.resize(w * h * 4)
	for i in w * h:
		var rr := clampf(r[i], 0.0, 1.0)
		# a road over the patches: the patches give way under it
		var rest := 1.0 - rr
		var aa := clampf(a[i], 0.0, 1.0) * rest
		var gg := clampf(g[i], 0.0, 1.0) * rest * (1.0 - aa)
		var bb := clampf(b[i], 0.0, 1.0) * rest * (1.0 - aa) * (1.0 - gg)
		data[i * 4] = int(round(rr * 255.0))
		data[i * 4 + 1] = int(round(gg * 255.0))
		data[i * 4 + 2] = int(round(bb * 255.0))
		data[i * 4 + 3] = int(round(aa * 255.0))
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)


## The mask's weights at (x, z): Color(road, dirt, forest, paving) (all 0 off the mask).
static func mask_at(img: Image, x: float, z: float) -> Color:
	var px := Vector2i(int(floor((x - MASK_RECT.position.x) / MASK_PX_M)), int(floor((z - MASK_RECT.position.y) / MASK_PX_M)))
	if px.x < 0 or px.y < 0 or px.x >= img.get_width() or px.y >= img.get_height():
		return Color(0, 0, 0, 0)
	return img.get_pixelv(px)


static func _rect(e: Dictionary) -> Rect2:
	var mn := Vector2(float(e.min[0]), float(e.min[1]))
	var mx := Vector2(float(e.max[0]), float(e.max[1]))
	return Rect2(mn, mx - mn)


static func _px_range(lo: float, hi: float, origin: float, n: int) -> Vector2i:
	return Vector2i(clampi(int(floor((lo - origin) / MASK_PX_M)), 0, n), clampi(int(ceil((hi - origin) / MASK_PX_M)), 0, n))


## A rectangle's weight, 1 inside, easing to 0 over `soft` m past its edge (max with what is there).
static func _patch(ch: PackedFloat32Array, w: int, h: int, rect: Rect2, soft: float) -> void:
	var xs := _px_range(rect.position.x - soft, rect.end.x + soft, MASK_RECT.position.x, w)
	var zs := _px_range(rect.position.y - soft, rect.end.y + soft, MASK_RECT.position.y, h)
	for j in range(zs.x, zs.y):
		var z := MASK_RECT.position.y + (j + 0.5) * MASK_PX_M
		for i in range(xs.x, xs.y):
			var x := MASK_RECT.position.x + (i + 0.5) * MASK_PX_M
			var dx := maxf(maxf(rect.position.x - x, x - rect.end.x), 0.0)
			var dz := maxf(maxf(rect.position.y - z, z - rect.end.y), 0.0)
			var d := sqrt(dx * dx + dz * dz)
			var v := 1.0 - smoothstep(0.0, soft, d)
			ch[j * w + i] = maxf(ch[j * w + i], v)


static func _disc(ch: PackedFloat32Array, w: int, h: int, c: Vector2, radius: float, soft: float, strength: float) -> void:
	var xs := _px_range(c.x - radius - soft, c.x + radius + soft, MASK_RECT.position.x, w)
	var zs := _px_range(c.y - radius - soft, c.y + radius + soft, MASK_RECT.position.y, h)
	for j in range(zs.x, zs.y):
		var z := MASK_RECT.position.y + (j + 0.5) * MASK_PX_M
		for i in range(xs.x, xs.y):
			var x := MASK_RECT.position.x + (i + 0.5) * MASK_PX_M
			var d := Vector2(x, z).distance_to(c)
			var v := (1.0 - smoothstep(radius, radius + soft, d)) * strength
			ch[j * w + i] = maxf(ch[j * w + i], v)


static func _segment(ch: PackedFloat32Array, w: int, h: int, p0: Vector2, p1: Vector2, half: float) -> void:
	var reach := half + ROAD_SOFT_M
	var xs := _px_range(minf(p0.x, p1.x) - reach, maxf(p0.x, p1.x) + reach, MASK_RECT.position.x, w)
	var zs := _px_range(minf(p0.y, p1.y) - reach, maxf(p0.y, p1.y) + reach, MASK_RECT.position.y, h)
	for j in range(zs.x, zs.y):
		var z := MASK_RECT.position.y + (j + 0.5) * MASK_PX_M
		for i in range(xs.x, xs.y):
			var x := MASK_RECT.position.x + (i + 0.5) * MASK_PX_M
			var q := Geometry2D.get_closest_point_to_segment(Vector2(x, z), p0, p1)
			var d := q.distance_to(Vector2(x, z))
			var v := 1.0 - smoothstep(half - ROAD_SOFT_M * 0.5, half + ROAD_SOFT_M * 0.5, d)
			ch[j * w + i] = maxf(ch[j * w + i], v)


## The Valley's ground material: the nature ground through the mask.
static func ground_material(tex: Texture2D) -> ShaderMaterial:
	var m := (mat("mat_ground") as ShaderMaterial).duplicate() as ShaderMaterial
	m.set_shader_parameter("vertex_surface", false)
	m.set_shader_parameter("mask", tex)
	m.set_shader_parameter("mask_rect", Vector4(MASK_RECT.position.x, MASK_RECT.position.y, MASK_RECT.size.x, MASK_RECT.size.y))
	return m


# --------------------------------------------------------------------------- cliffs

## district -> {material key ("cliff"|"cliff_dark") -> Array[AABB]} of the layout's cliff boxes.
static func cliff_boxes(layout: Dictionary, district_of: Callable) -> Dictionary:
	var out := {}
	for c: Dictionary in layout.get("cliffs", []):
		var m := str(c.get("mat", "cliff"))
		if not CLIFF_MATS.has(m):
			continue
		var r := _rect(c)
		var hgt := float(c.get("h", 30.0))
		var box := AABB(Vector3(r.position.x, 0.0, r.position.y), Vector3(r.size.x, hgt, r.size.y))
		var d := str(district_of.call(c, box.get_center()))
		if not out.has(d):
			out[d] = {}
		if not (out[d] as Dictionary).has(m):
			out[d][m] = []
		(out[d][m] as Array).append(box)
	return out


static func cliff_mesh(boxes: Array, seed: int, mat_key: String) -> ArrayMesh:
	return NatureMeshes.cliffs(boxes, seed, mat(CLIFF_MATS[mat_key]), EDGE_BOUNDS, 3.4, 1.5)


## Boulders along the feet of `boxes` (not on the map's edge): [[kind, Transform3D]].
static func boulders(boxes: Array, seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := []
	var kinds := ["boulder_a", "boulder_b", "boulder_c"]
	for b: AABB in boxes:
		var lo := Vector2(b.position.x, b.position.z)
		var hi := Vector2(b.end.x, b.end.z)
		var sides := [[Vector2(lo.x, lo.y), Vector2(hi.x, lo.y), Vector2(0, -1)], [Vector2(hi.x, lo.y), Vector2(hi.x, hi.y), Vector2(1, 0)],
			[Vector2(hi.x, hi.y), Vector2(lo.x, hi.y), Vector2(0, 1)], [Vector2(lo.x, hi.y), Vector2(lo.x, lo.y), Vector2(-1, 0)]]
		for s: Array in sides:
			var a: Vector2 = s[0]
			var e: Vector2 = s[1]
			var n: Vector2 = s[2]
			var mid := (a + e) * 0.5
			if (n.x < 0 and mid.x <= EDGE_BOUNDS.position.x + 0.5) or (n.x > 0 and mid.x >= EDGE_BOUNDS.end.x - 0.5) \
					or (n.y < 0 and mid.y <= EDGE_BOUNDS.position.y + 0.5) or (n.y > 0 and mid.y >= EDGE_BOUNDS.end.y - 0.5):
				continue
			var length := a.distance_to(e)
			var t := rng.randf_range(2.0, 8.0)
			while t < length - 2.0:
				var p := a.lerp(e, t / length)
				var size := rng.randf_range(1.2, 3.2) * (1.6 if rng.randf() < 0.15 else 1.0)
				var at := Vector3(p.x, -0.15 * size, p.y) + Vector3(n.x, 0, n.y) * rng.randf_range(-0.4, 0.5) * size
				var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25))
				out.append([kinds[rng.randi() % kinds.size()], Transform3D(basis.scaled(Vector3.ONE * size), at)])
				t += rng.randf_range(4.0, 14.0)
	return out


# --------------------------------------------------------------------------- trees

## The variant of tree `i` (a scenery or ridge tree's index).
static func tree_kind(i: int, x: float, z: float) -> String:
	var hsh := absi(hash(Vector2i(int(round(x * 10.0)), int(round(z * 10.0)))) + i * 7)
	return TREE_KINDS[hsh % TREE_KINDS.size()]


## A tree's transform: `kind` standing at `at` with a trunk of radius `r` (blockout height 7 + 6 r), turned by a seeded
## yaw; uniformly scaled to TREE_HEIGHT_K of the blockout's height, the trunk no thinner than nine tenths of `r`.
static func tree_xform(kind: String, at: Vector3, r: float, i: int) -> Transform3D:
	var m := mesh(kind)
	var top := m.get_aabb().end.y if m != null else 16.0
	var h := (7.0 + 6.0 * r) * TREE_HEIGHT_K
	if kind.begins_with("broad"):
		h *= 0.8
	var s := h / maxf(top, 1.0)
	var r0 := 0.45 if kind.begins_with("fir") else 0.4
	var sxz := maxf(s, r * 0.9 / r0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(int(at.x * 10.0), int(at.z * 10.0), i))
	var yaw := rng.randf() * TAU
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sxz, s, sxz)), at)


## Ferns on the forest floor (the mask's B, off its roads and away from the trunks): [[kind, Transform3D]].
static func ferns(img: Image, trunks: Array, rect: Rect2, count: int, seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out := []
	var tries := count * 4
	while tries > 0 and out.size() < count:
		tries -= 1
		var x := rng.randf_range(rect.position.x, rect.end.x)
		var z := rng.randf_range(rect.position.y, rect.end.y)
		var m := mask_at(img, x, z)
		if m.b < 0.7 or m.r > 0.05:
			continue
		var near := false
		for t: Vector2 in trunks:
			if t.distance_squared_to(Vector2(x, z)) < 2.2 * 2.2:
				near = true
				break
		if near:
			continue
		var s := rng.randf_range(0.7, 1.4)
		var kind := "fern" if rng.randf() < 0.75 else ("bush_a" if rng.randf() < 0.5 else "bush_b")
		if kind != "fern":
			s *= 0.7
		out.append([kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, 0, z))])
	return out
