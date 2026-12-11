class_name RoadKit
extends RefCounted
## LATE2 (docs/systems/LATE2.md): the things of a man's size on the late roads - a covered wagon, an ox, a tent, a
## herder's hut, a timber watch post, a fence, a camp fire - as lists of plain parts, so the same shape can be drawn
## two ways: as a few MeshInstance3D nodes (a feat's wagons, the wagon in the giant's arms) or as MultiMesh instances
## (RoadLife: every wagon, ox and hut built near the giant in a handful of draw calls). Presentation only: nothing
## here is solid or read by the simulation.
##
## A part is [shape, Transform3D (the unit shape scaled and placed, local: +Y up, -Z the thing's front), Color]; the
## shapes are unit meshes (SHAPES): "box" (1 m cube), "cyl" (1 m tall, 1 m across), "cone" (1 m tall, 1 m across the
## foot), "prism" (a 1 m roof ridge along Z), "ball" (1 m across). The colours are screen colours.

const SHAPES := ["box", "cyl", "cone", "prism", "ball"]

const WOOD := Color(0.42, 0.29, 0.17)
const WOOD_DARK := Color(0.3, 0.2, 0.12)
const CANVAS := Color(0.78, 0.72, 0.58)
const CANVAS_DARK := Color(0.6, 0.53, 0.4)
const IRON := Color(0.32, 0.32, 0.34)
const OX := Color(0.45, 0.32, 0.2)
const OX_PALE := Color(0.66, 0.56, 0.42)
const HORN := Color(0.86, 0.82, 0.7)
const STONE := Color(0.5, 0.49, 0.46)
const STONE_DARK := Color(0.36, 0.35, 0.33)
const THATCH := Color(0.62, 0.52, 0.3)
const TURF := Color(0.36, 0.42, 0.26)
const HIDE := Color(0.55, 0.4, 0.28)
const SOOT := Color(0.16, 0.14, 0.13)
const RED := Color(0.62, 0.16, 0.12)
const BLUE := Color(0.26, 0.36, 0.55)
const GOLD := Color(1.0, 0.8, 0.35)

static var _meshes: Dictionary = {}
static var _node_mats: Dictionary = {}
static var _batch_mat: StandardMaterial3D = null


## The unit mesh of `shape` (shared by every user).
static func mesh(shape: String) -> Mesh:
	if _meshes.has(shape):
		return _meshes[shape]
	var m: Mesh
	match shape:
		"cyl":
			var c := CylinderMesh.new()
			c.top_radius = 0.5
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 8
			c.rings = 1
			m = c
		"cone":
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = 0.5
			c.height = 1.0
			c.radial_segments = 8
			c.rings = 1
			m = c
		"prism":
			var p := PrismMesh.new()
			p.size = Vector3.ONE
			m = p
		"ball":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 8
			s.rings = 4
			m = s
		_:
			var b := BoxMesh.new()
			b.size = Vector3.ONE
			m = b
	_meshes[shape] = m
	return m


## The material every MultiMesh of parts draws with (the instance colour is the albedo).
static func batch_material() -> StandardMaterial3D:
	if _batch_mat == null:
		_batch_mat = StandardMaterial3D.new()
		_batch_mat.vertex_color_use_as_albedo = true
		_batch_mat.vertex_color_is_srgb = true
		_batch_mat.roughness = 0.92
	return _batch_mat


## LATE2 (cheap feats): the plain meshes under `root` (MeshInstance3D descendants whose material is a plain colour, no
## glow) merged into ONE mesh of vertex colours drawn with batch_material() - one draw call (and one a shadow pass)
## where there were a dozen. For things that move only as a whole (a feat's pivot: a tower, a camp piece, a wagon).
## Returns how many meshes were merged (0: nothing to do).
static func flatten(root: Node3D) -> int:
	var parts: Array = []
	for mi: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var mat := m.material_override as StandardMaterial3D
		if m.mesh == null or mat == null or mat.emission_enabled or not m.visible:
			continue
		parts.append(m)
	if parts.size() < 2:
		return 0
	var inv := root.global_transform.affine_inverse() if root.is_inside_tree() else Transform3D.IDENTITY
	var list: Array = []
	for m: MeshInstance3D in parts:
		var xf := inv * m.global_transform if root.is_inside_tree() else _relative(root, m)
		list.append([m.mesh, xf, (m.material_override as StandardMaterial3D).albedo_color])
	var out := MeshInstance3D.new()
	out.name = "Flat"
	out.mesh = _merge(list)
	out.material_override = batch_material()
	root.add_child(out)
	for m: MeshInstance3D in parts:
		m.get_parent().remove_child(m)
		m.queue_free()
	return parts.size()


## LATE2: `parts` (RoadKit's [shape, transform, colour]) as ONE mesh of vertex colours (draw it with batch_material()):
## a thing that moves as a whole - a caravan's wagon, its oxen - in one draw call, moved by one transform.
static func merged(parts: Array) -> ArrayMesh:
	var list: Array = []
	for p: Array in parts:
		list.append([mesh(str(p[0])), p[1], p[2]])
	return _merge(list)


## [mesh, transform, colour] merged into one ArrayMesh of vertex colours.
static func _merge(list: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for e: Array in list:
		var src := e[0] as Mesh
		var xf: Transform3D = e[1]
		var c: Color = e[2]
		var nb := xf.basis.inverse().transposed()
		for si in src.get_surface_count():
			var arr := src.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var ii: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var base := verts.size()
			for k in v.size():
				verts.append(xf * v[k])
				norms.append((nb * nn[k]).normalized() if k < nn.size() else Vector3.UP)
				cols.append(c)
			if ii.is_empty():
				for k in v.size():
					idx.append(base + k)
			else:
				for k in ii.size():
					idx.append(base + ii[k])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## `n`'s transform relative to its ancestor `root` (out of the tree).
static func _relative(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var at: Node = n
	while at != null and at != root:
		if at is Node3D:
			xf = (at as Node3D).transform * xf
		at = at.get_parent()
	return xf


## One shared plain material per colour for parts drawn as nodes.
static func node_material(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if _node_mats.has(key):
		return _node_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.92
	_node_mats[key] = m
	return m


## A part: `shape` of `size` at `at`, turned `rot` (Euler, radians), coloured `c`.
static func part(shape: String, size: Vector3, at: Vector3, c: Color, rot := Vector3.ZERO) -> Array:
	return [shape, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), at), c]


## `parts` moved by `xf` (a copy).
static func placed(parts: Array, xf: Transform3D) -> Array:
	var out: Array = []
	for p: Array in parts:
		out.append([p[0], xf * (p[1] as Transform3D), p[2]])
	return out


## `parts` as MeshInstance3D nodes under `parent` (shared meshes and materials). Returns the nodes.
static func build_nodes(parent: Node3D, parts: Array, shadows := true) -> Array:
	var out: Array = []
	for p: Array in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh(str(p[0]))
		mi.transform = p[1]
		mi.material_override = node_material(p[2])
		if not shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		out.append(mi)
	return out


# --------------------------------------------------------------------------- the things

## A merchant's covered wagon, about 5.4 m long and 3.4 m tall, its pole forward (-Z). `cloth` the hood's colour.
static func wagon(cloth := CANVAS, load_color := WOOD) -> Array:
	var out: Array = []
	out.append(part("box", Vector3(2.2, 0.5, 4.6), Vector3(0, 1.2, 0), WOOD))
	out.append(part("box", Vector3(2.3, 0.45, 0.12), Vector3(0, 1.62, 2.28), WOOD_DARK))
	out.append(part("box", Vector3(2.3, 0.45, 0.12), Vector3(0, 1.62, -2.28), WOOD_DARK))
	out.append(part("prism", Vector3(2.3, 1.6, 4.0), Vector3(0, 2.25, 0.15), cloth))
	for x: float in [-1.2, 1.2]:
		for z: float in [-1.55, 1.55]:
			out.append(part("cyl", Vector3(1.3, 0.16, 1.3), Vector3(x, 0.65, z), WOOD_DARK, Vector3(0, 0, PI * 0.5)))
			out.append(part("cyl", Vector3(0.3, 0.2, 0.3), Vector3(x * 1.04, 0.65, z), IRON, Vector3(0, 0, PI * 0.5)))
	out.append(part("box", Vector3(0.14, 0.14, 2.6), Vector3(0, 0.95, -3.4), WOOD))
	out.append(part("box", Vector3(0.9, 0.7, 0.8), Vector3(0.4, 1.8, 2.7), load_color))
	out.append(part("cyl", Vector3(0.6, 0.8, 0.6), Vector3(-0.55, 1.85, 2.7), WOOD_DARK))
	return out


## An ox, about 2.6 m long and 1.7 m at the shoulder, facing -Z.
static func ox(pale := false) -> Array:
	var c := OX_PALE if pale else OX
	var out: Array = []
	out.append(part("box", Vector3(1.0, 1.05, 2.2), Vector3(0, 1.25, 0), c))
	out.append(part("box", Vector3(0.95, 0.4, 0.7), Vector3(0, 1.85, -0.6), c))
	out.append(part("box", Vector3(0.55, 0.6, 0.75), Vector3(0, 1.45, -1.4), c))
	out.append(part("box", Vector3(0.42, 0.3, 0.3), Vector3(0, 1.28, -1.85), OX_PALE if not pale else OX))
	out.append(part("cone", Vector3(0.14, 0.55, 0.14), Vector3(0.38, 1.82, -1.35), HORN, Vector3(0, 0, -1.1)))
	out.append(part("cone", Vector3(0.14, 0.55, 0.14), Vector3(-0.38, 1.82, -1.35), HORN, Vector3(0, 0, 1.1)))
	for x: float in [-0.32, 0.32]:
		for z: float in [-0.75, 0.75]:
			out.append(part("box", Vector3(0.24, 0.85, 0.24), Vector3(x, 0.42, z), c))
	out.append(part("box", Vector3(0.08, 0.8, 0.08), Vector3(0, 1.1, 1.12), c, Vector3(0.3, 0, 0)))
	return out


## Two oxen under one yoke, 1.4 m apart, facing -Z (the yoke over their necks).
static func ox_pair() -> Array:
	var out: Array = []
	out.append_array(placed(ox(false), Transform3D(Basis.IDENTITY, Vector3(-0.7, 0, 0))))
	out.append_array(placed(ox(true), Transform3D(Basis.IDENTITY, Vector3(0.7, 0, 0))))
	out.append(part("box", Vector3(2.4, 0.16, 0.18), Vector3(0, 2.05, -1.05), WOOD_DARK))
	return out


## A raider's tent (3 x 3.6 m), ridge along Z. `burnt`: slumped and sooty (its camp cleared).
static func tent(c := CANVAS_DARK, burnt := false) -> Array:
	if burnt:
		return [part("prism", Vector3(3.2, 0.6, 3.8), Vector3(0, 0.3, 0), SOOT), part("box", Vector3(0.12, 0.12, 2.6),
			Vector3(0.4, 0.1, 0.3), WOOD_DARK, Vector3(0, 0.6, 0))]
	return [part("prism", Vector3(3.0, 2.2, 3.6), Vector3(0, 1.1, 0), c),
		part("cyl", Vector3(0.12, 2.5, 0.12), Vector3(0, 1.25, 1.85), WOOD),
		part("cyl", Vector3(0.12, 2.5, 0.12), Vector3(0, 1.25, -1.85), WOOD)]


## A camp fire: a ring of stones and a heap of logs (`lit`: a small red glow of embers).
static func fire(lit := true) -> Array:
	var out: Array = []
	for i in 7:
		var a := TAU * i / 7.0
		out.append(part("box", Vector3(0.45, 0.3, 0.45), Vector3(cos(a) * 1.0, 0.15, sin(a) * 1.0), STONE_DARK, Vector3(0, a, 0)))
	out.append(part("box", Vector3(0.2, 0.2, 1.4), Vector3(0, 0.2, 0), WOOD_DARK, Vector3(0, 0.6, 0)))
	out.append(part("box", Vector3(0.2, 0.2, 1.4), Vector3(0, 0.3, 0), WOOD_DARK, Vector3(0, -0.6, 0)))
	if lit:
		out.append(part("cone", Vector3(0.7, 0.8, 0.7), Vector3(0, 0.55, 0), Color(0.95, 0.42, 0.12)))
	return out


## A rack of hides on two posts, 2.6 m wide.
static func rack() -> Array:
	return [part("cyl", Vector3(0.14, 2.2, 0.14), Vector3(-1.2, 1.1, 0), WOOD),
		part("cyl", Vector3(0.14, 2.2, 0.14), Vector3(1.2, 1.1, 0), WOOD),
		part("box", Vector3(2.6, 0.1, 0.1), Vector3(0, 2.15, 0), WOOD),
		part("box", Vector3(1.0, 1.2, 0.06), Vector3(-0.5, 1.45, 0), HIDE),
		part("box", Vector3(0.8, 1.0, 0.06), Vector3(0.6, 1.55, 0), HIDE)]


## A stretch of sharpened stakes, 3.3 m wide.
static func palisade() -> Array:
	var out: Array = []
	for s in 6:
		var x := (s - 2.5) * 0.55
		out.append(part("cyl", Vector3(0.32, 2.3, 0.32), Vector3(x, 1.15, 0), WOOD))
		out.append(part("cone", Vector3(0.32, 0.5, 0.32), Vector3(x, 2.55, 0), WOOD))
	return out


## A herder's hut: drystone walls (5 x 4 m), a thatched roof, a door on its -Z side and a smoke hole's chimney.
static func hut(wall := STONE, roof := THATCH) -> Array:
	return [part("box", Vector3(5.0, 2.4, 4.0), Vector3(0, 1.2, 0), wall),
		part("prism", Vector3(4.0, 2.2, 5.6), Vector3(0, 3.5, 0), roof, Vector3(0, PI * 0.5, 0)),
		part("box", Vector3(1.0, 1.7, 0.1), Vector3(0.6, 0.85, -2.02), SOOT),
		part("box", Vector3(0.6, 1.6, 0.6), Vector3(-1.6, 4.0, 0.6), STONE_DARK),
		part("box", Vector3(5.2, 0.3, 4.2), Vector3(0, 0.15, 0), STONE_DARK)]


## A timber watch post: four legs, a platform at 8 m with a rail, a hide roof and a ladder on its -Z side, a pennant.
static func watch_post(banner := BLUE) -> Array:
	var out: Array = []
	for x: float in [-1.5, 1.5]:
		for z: float in [-1.5, 1.5]:
			out.append(part("box", Vector3(0.35, 11.0, 0.35), Vector3(x, 5.5, z), WOOD))
	out.append(part("box", Vector3(4.2, 0.35, 4.2), Vector3(0, 8.0, 0), WOOD_DARK))
	for s: float in [-2.0, 2.0]:
		out.append(part("box", Vector3(4.2, 0.9, 0.12), Vector3(0, 8.6, s), WOOD))
		out.append(part("box", Vector3(0.12, 0.9, 4.2), Vector3(s, 8.6, 0), WOOD))
	out.append(part("prism", Vector3(4.8, 1.8, 4.8), Vector3(0, 11.9, 0), HIDE))
	out.append(part("box", Vector3(0.9, 8.0, 0.12), Vector3(0, 4.0, -1.9), WOOD_DARK, Vector3(-0.12, 0, 0)))
	out.append(part("cyl", Vector3(0.1, 4.0, 0.1), Vector3(1.5, 14.6, 1.5), WOOD))
	out.append(part("box", Vector3(0.06, 1.0, 1.5), Vector3(1.5, 15.9, 2.25), banner))
	out.append(part("box", Vector3(3.8, 0.12, 1.6), Vector3(0, 0.06, -3.0), STONE_DARK))
	return out


## A fence of posts and two rails, `len_m` long along X.
static func fence(len_m: float) -> Array:
	var out: Array = []
	var n := maxi(2, int(len_m / 2.5) + 1)
	for i in n:
		var x := -len_m * 0.5 + len_m * float(i) / float(n - 1)
		out.append(part("box", Vector3(0.18, 1.3, 0.18), Vector3(x, 0.65, 0), WOOD))
	out.append(part("box", Vector3(len_m, 0.1, 0.08), Vector3(0, 0.9, 0), WOOD))
	out.append(part("box", Vector3(len_m, 0.1, 0.08), Vector3(0, 0.45, 0), WOOD))
	return out


## A small stack of crates and a barrel.
static func crates() -> Array:
	return [part("box", Vector3(1.0, 1.0, 1.0), Vector3(0, 0.5, 0), WOOD),
		part("box", Vector3(0.9, 0.9, 0.9), Vector3(0.2, 1.45, 0.1), CANVAS_DARK, Vector3(0, 0.4, 0)),
		part("cyl", Vector3(0.85, 1.0, 0.85), Vector3(1.1, 0.5, 0.2), WOOD_DARK)]


## A raiders' banner on a pole (5 m).
static func banner(c := RED) -> Array:
	return [part("cyl", Vector3(0.16, 5.0, 0.16), Vector3(0, 2.5, 0), WOOD),
		part("box", Vector3(0.06, 1.6, 1.0), Vector3(0, 4.0, 0.55), c)]
