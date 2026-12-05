class_name GiantJaw
extends RefCounted
## N1: the giant's mouth opens for the bite (docs/systems/N1.md §3a). The rig has no jaw bone and the body mesh is
## frozen (tools/giant/README.md), but the head mesh is the MakeHuman head: its lips are two separate rows of vertices
## that meet at the mouth's line, and behind them lies the mouth's own cavity (its roof, its floor, the inner lips). So
## the jaw is a blend shape made here at run time, once a process for each source mesh: SHAPE turns everything of the
## lower jaw - the lower lip, the chin, the floor of the mouth, the jaw's sides - about the jaw's hinge before the ear
## (HINGE, OPEN_DEG at a value of 1), fading into the cheeks, the neck and the throat, and the mouth opens on the
## cavity that was always there. The beards get the same shape (their hair below the chin moves down with it, not
## turned into the chest), so a beard drops with the chin. Nothing is added to the assets; GiantModel puts the shape
## on the head when a model is made and on a beard when its part is loaded, and SkinnedRig sets its value from the
## eat (PoseBrainModifier.mouth_open). Presentation only.
##
## Every place here is in the meshes' own (bind) space at stage 1: +Y up, +Z the giant's front, metres.

const SHAPE := "mouth_open"
## The jaw's hinge (the joint before the ear) and how far it turns at a value of 1 (degrees).
const HINGE := Vector3(0.0, 3.37, 0.095)
const OPEN_DEG := 15.0
## The mouth's line at the middle of the lips, and where the line runs back up to the hinge from the corners.
const SLIT_Y := 3.3025
const CORNER_Z := 0.27
## The lips' box: inside it a vertex is the upper or the lower lip by the row it belongs to (the two rows meet at the
## line, so a vertex there cannot tell by its place). Its half width stops short of the corners, where the rows join.
const LIP_BOX_MIN := Vector3(-0.046, 3.26, 0.22)
const LIP_BOX_MAX := Vector3(0.046, 3.34, 0.4)
## The lips part fully between the corners and not past them (|x|, metres).
const LIP_OPEN_X := Vector2(0.03, 0.055)
## How softly the jaw's upper edge fades into the cheek (half the band, metres): narrow at the mouth, wider at the side.
const CHEEK_BAND := Vector2(0.008, 0.022)
## The jaw's lower edge (the chin's underside, rising back to the jaw's angle) and how far below it the throat fades.
const CHIN := Vector2(0.21, 3.165)      # (z, y)
const ANGLE := Vector2(0.07, 3.22)
const THROAT_FADE := 0.05
## Behind the hinge nothing moves (the ear, the neck's back): the fade's start and end in z.
const BACK_FADE := Vector2(0.035, 0.125)
## A beard's hair below this height moves with the chin's underside (it hangs from it) instead of turning.
const BEARD_HANG_Y := 3.17

## Source mesh id -> {"src": WeakRef, "mesh": ArrayMesh}.
static var _made: Dictionary = {}


## `src` with SHAPE added (the same mesh when it has it already or holds nothing near the mouth). `lips`: the head
## (its lip rows are told apart); otherwise a beard (its hair below the chin hangs). Made once while `src` lives.
static func mouthed(src: Mesh, lips: bool) -> Mesh:
	var am := src as ArrayMesh
	if am == null or am.get_surface_count() == 0 or has_shape(am):
		return src
	var key := am.get_instance_id()
	var hit: Dictionary = _made.get(key, {})
	if not hit.is_empty() and (hit.src as WeakRef).get_ref() == am:
		return hit.mesh
	var out := _build(am, lips)
	if out == null:
		return src
	_made[key] = {"src": weakref(am), "mesh": out}
	return out


## True when `mesh` carries SHAPE.
static func has_shape(mesh: Mesh) -> bool:
	var am := mesh as ArrayMesh
	if am == null:
		return false
	for b in am.get_blend_shape_count():
		if am.get_blend_shape_name(b) == StringName(SHAPE):
			return true
	return false


## Forgets the meshes made (tests).
static func clear_cache() -> void:
	_made.clear()


## The share (0..1) of the jaw's turn a point takes by its place alone (the lips' rows aside); `beard`: no throat fade.
static func weight_at(p: Vector3, beard := false) -> float:
	var back := smoothstep(BACK_FADE.x, BACK_FADE.y, p.z)
	if back <= 0.0:
		return 0.0
	var line_y := SLIT_Y if p.z >= CORNER_Z else lerpf(HINGE.y, SLIT_Y, clampf((p.z - HINGE.z) / (CORNER_Z - HINGE.z), 0.0, 1.0))
	var band := lerpf(CHEEK_BAND.x, CHEEK_BAND.y, smoothstep(0.04, 0.12, absf(p.x)))
	var upper := smoothstep(-band, band, line_y - p.y)
	if upper <= 0.0:
		return 0.0
	var lower := 1.0
	if not beard:
		var low_y := CHIN.y if p.z >= CHIN.x else lerpf(ANGLE.y, CHIN.y, clampf((p.z - ANGLE.x) / (CHIN.x - ANGLE.x), 0.0, 1.0))
		lower = smoothstep(-THROAT_FADE, 0.0, p.y - low_y)
	return back * upper * lower


## The turn of the jaw at share `w` of its full opening, about the hinge.
static func turn(w: float) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(OPEN_DEG) * w)


## Where point `p` goes with the mouth fully open at share `w` (a beard's hair below BEARD_HANG_Y moves as the point
## above it at that height does).
static func moved(p: Vector3, w: float, beard := false) -> Vector3:
	if w <= 0.0:
		return p
	var q := p
	if beard and q.y < BEARD_HANG_Y:
		q.y = BEARD_HANG_Y
	return p + (HINGE + turn(w) * (q - HINGE) - q)


static func _build(am: ArrayMesh, lips: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.blend_shape_mode = am.blend_shape_mode
	for b in am.get_blend_shape_count():
		out.add_blend_shape(am.get_blend_shape_name(b))
	out.add_blend_shape(SHAPE)
	var any := false
	for s in am.get_surface_count():
		var arrays := am.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var w := _weights(verts, arrays[Mesh.ARRAY_INDEX], lips)
		var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
		var tangents: Variant = arrays[Mesh.ARRAY_TANGENT]
		var pos := verts.duplicate()
		var nor: Variant = (normals as PackedVector3Array).duplicate() if normals != null else null
		var tan: Variant = (tangents as PackedFloat32Array).duplicate() if tangents != null else null
		for i in verts.size():
			if w[i] <= 0.0:
				continue
			any = true
			pos[i] = moved(verts[i], w[i], not lips)
			var r := turn(w[i])
			if nor != null:
				nor[i] = r * (nor as PackedVector3Array)[i]
			if tan != null:
				var t := r * Vector3(tan[i * 4], tan[i * 4 + 1], tan[i * 4 + 2])
				tan[i * 4] = t.x
				tan[i * 4 + 1] = t.y
				tan[i * 4 + 2] = t.z
		if lips and arrays[Mesh.ARRAY_TEX_UV2] == null and nor != null:
			arrays[Mesh.ARRAY_TEX_UV2] = _inside(verts, normals)
		var shapes: Array = am.surface_get_blend_shape_arrays(s)
		var mine := []
		mine.resize(Mesh.ARRAY_MAX)
		mine[Mesh.ARRAY_VERTEX] = pos
		var like: Array = shapes[0] if not shapes.is_empty() else arrays
		if nor != null and like.size() > Mesh.ARRAY_NORMAL and like[Mesh.ARRAY_NORMAL] != null:
			mine[Mesh.ARRAY_NORMAL] = nor
		if tan != null and like.size() > Mesh.ARRAY_TANGENT and like[Mesh.ARRAY_TANGENT] != null:
			mine[Mesh.ARRAY_TANGENT] = tan
		if out.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE:
			mine = _relative(mine, arrays)
		shapes = shapes.duplicate()
		shapes.append(mine)
		var fmt := am.surface_get_format(s)
		var flags := fmt & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.add_surface_from_arrays(am.surface_get_primitive_type(s), arrays, shapes, _lods(am, s), flags)
		out.surface_set_material(s, am.surface_get_material(s))
		out.surface_set_name(s, am.surface_get_name(s))
	if not any:
		return null
	out.custom_aabb = am.custom_aabb
	out.resource_name = am.resource_name
	for m in am.get_meta_list():
		out.set_meta(m, am.get_meta(m))
	return out


## The mouth's inside, for the skin shader to draw dark (UV2.x: 0 outside, 1 deep in): a vertex of the mouth's
## cavity faces into it (its normal toward INSIDE_CENTRE, where the face's outer skin faces away), within INSIDE_BOX,
## and is the darker the deeper behind the lips it lies (INSIDE_DEPTH: z from the lips' inner edge inward). The lips'
## inner edge stays lip-coloured.
const INSIDE_CENTRE := Vector3(0.0, 3.3, 0.19)
const INSIDE_BOX_MIN := Vector3(-0.075, 3.19, 0.04)
const INSIDE_BOX_MAX := Vector3(0.075, 3.42, 0.305)
const INSIDE_DEPTH := Vector2(0.297, 0.262)


static func _inside(verts: PackedVector3Array, normals: PackedVector3Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(verts.size())
	var box := AABB(INSIDE_BOX_MIN, INSIDE_BOX_MAX - INSIDE_BOX_MIN)
	for i in verts.size():
		var p := verts[i]
		if box.has_point(p) and (p - INSIDE_CENTRE).dot(normals[i]) < 0.0:
			out[i] = Vector2(smoothstep(INSIDE_DEPTH.x, INSIDE_DEPTH.y, p.z), 0.0)
	return out


## A relative-mode shape holds the change from the base, not the place.
static func _relative(shape: Array, base: Array) -> Array:
	var out := shape.duplicate()
	for t in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		if out[t] != null:
			var a: PackedVector3Array = (out[t] as PackedVector3Array).duplicate()
			var b: PackedVector3Array = base[t]
			for i in a.size():
				a[i] -= b[i]
			out[t] = a
	if out[Mesh.ARRAY_TANGENT] != null:
		var ta: PackedFloat32Array = (out[Mesh.ARRAY_TANGENT] as PackedFloat32Array).duplicate()
		var tb: PackedFloat32Array = base[Mesh.ARRAY_TANGENT]
		for i in ta.size():
			ta[i] -= tb[i]
		out[Mesh.ARRAY_TANGENT] = ta
	return out


## The surface's LODs as add_surface_from_arrays takes them ({edge length: indices}).
static func _lods(am: ArrayMesh, s: int) -> Dictionary:
	var d := RenderingServer.mesh_get_surface(am.get_rid(), s)
	var out := {}
	var count := int(d.get("index_count", 0))
	var data: PackedByteArray = d.get("index_data", PackedByteArray())
	if count <= 0 or data.is_empty():
		return out
	var wide := data.size() / count >= 4
	for l: Dictionary in d.get("lods", []):
		var bytes: PackedByteArray = l.get("index_data", PackedByteArray())
		var idx := PackedInt32Array()
		if wide:
			idx = bytes.to_int32_array()
		else:
			idx.resize(bytes.size() / 2)
			for i in idx.size():
				idx[i] = bytes.decode_u16(i * 2)
		out[float(l.get("edge_length", 0.0))] = idx
	return out


## Each vertex's share of the turn: by its place (weight_at), and in the lips' box by its row - the upper lip stays,
## the lower lip goes with the jaw (each row is a piece of the mesh joined to the other only at the corners, outside
## the box), the two fading into each other at the corners (LIP_OPEN_X).
static func _weights(verts: PackedVector3Array, index: Variant, lips: bool) -> PackedFloat32Array:
	var n := verts.size()
	var w := PackedFloat32Array()
	w.resize(n)
	var box := PackedByteArray()
	box.resize(n)
	var aabb := AABB(LIP_BOX_MIN, LIP_BOX_MAX - LIP_BOX_MIN)
	for i in n:
		w[i] = weight_at(verts[i], not lips)
		if lips and aabb.has_point(verts[i]):
			box[i] = 1
	if not lips or index == null:
		return w
	# the rows: the pieces the lips' box's triangles make (joined by shared vertices), each the upper or the lower
	# lip by where most of it lies
	var idx: PackedInt32Array = index
	var parent: Array[int] = []   # (an Array: a packed array is passed by value)
	parent.resize(n)
	for i in n:
		parent[i] = i
	for t in range(0, idx.size(), 3):
		var a := idx[t]
		var b := idx[t + 1]
		var c := idx[t + 2]
		if box[a] == 1 and box[b] == 1:
			_join(parent, a, b)
		if box[b] == 1 and box[c] == 1:
			_join(parent, b, c)
		if box[a] == 1 and box[c] == 1:
			_join(parent, a, c)
	var sum := {}
	var cnt := {}
	for i in n:
		if box[i] == 1:
			var r := _root(parent, i)
			sum[r] = float(sum.get(r, 0.0)) + verts[i].y
			cnt[r] = int(cnt.get(r, 0)) + 1
	for i in n:
		if box[i] == 0:
			continue
		var r := _root(parent, i)
		var lower := float(sum[r]) / float(cnt[r]) < SLIT_Y
		var shut := smoothstep(LIP_OPEN_X.x, LIP_OPEN_X.y, absf(verts[i].x))
		w[i] = lerpf(1.0 if lower else 0.0, w[i], shut)
	return w


static func _root(parent: Array[int], i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


static func _join(parent: Array[int], a: int, b: int) -> void:
	var ra := _root(parent, a)
	var rb := _root(parent, b)
	if ra != rb:
		parent[maxi(ra, rb)] = mini(ra, rb)
