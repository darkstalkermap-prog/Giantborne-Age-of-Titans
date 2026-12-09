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
## How far below that the hanging hair stops going back with the chin (it only drops; see moved).
const HANG_FREE := 0.15
## The gape (N1: a man going into a stage-6 or -7 giant's mouth is wider than its plain opening): a second shape,
## SHAPE_GAPE, that takes the jaw on from OPEN_DEG to GAPE_DEG and lifts the upper lip by UPPER_LIFT (up and a little
## out, fading toward the nose, the corners and the inside: lift_at). It holds the change from the plain open mouth, so
## with SHAPE at 1 it opens the mouth on to the gape (SkinnedRig sets it from PoseBrainModifier.mouth_gape).
const SHAPE_GAPE := "mouth_gape"
const GAPE_DEG := 26.0
const UPPER_LIFT := Vector3(0.0, 0.009, 0.003)
## The upper lip's lift fades out this far above the mouth's line (start, end; metres) and from the lips' inside back.
const LIFT_BAND := Vector2(0.012, 0.04)
const LIFT_Z := Vector2(0.245, 0.272)
## A beard round the open mouth (both shapes): its hair is cards (each a small piece of the mesh), and a card near
## the mouth (its middle within CARD_ZONE of the mouth's line's middle, wholly inside it, no bigger than CARD_MAX) moves
## as one, so none is stretched across the opening: a card whose middle is above the mouth's line (the moustache) stays
## with the upper lip (it lifts with it in the gape) and goes aside toward the nearer corner, the more the nearer the
## middle it lies (PART_W at the middle, nothing from PART_OUT out), lifting PART_LIFT as it goes; one whose middle is
## below goes down whole with the jaw (its share at its middle). A card that hangs over the mouth's line (its end past
## it) is moved clear of it besides, up or down, PART_CLEAR past the line, fading out from the lips' middle to
## CLEAR_X, so no strand hangs across the opening. A sheet (the short beard: one piece) parts as the lips do
## (_sheet_rim). Nothing moves at rest.
const CARD_ZONE := Vector3(0.1, 0.075, 0.2)   # (half width, half height about the mouth's line, the least z)
const CARD_MAX := 0.09
const PART_W := 0.03
const PART_OUT := 0.06
const PART_LIFT := 0.004
const PART_CLEAR := 0.004
const CLEAR_X := Vector2(0.045, 0.075)

## Source mesh id -> {"src": WeakRef, "mesh": ArrayMesh}.
static var _made: Dictionary = {}
## The face round the mouth as the first head made gave it (_face_from): its outer skin's points at rest and their
## normals open and gaping, in cells of FACE_CELL for the nearest point - a moustache's card parted aside takes the
## face's light where it goes (_face_normal), not its own from over the lip.
static var _face: Dictionary = {}
const FACE_BOX_MIN := Vector3(-0.16, 3.2, 0.12)
const FACE_BOX_MAX := Vector3(0.16, 3.42, 0.36)
const FACE_CELL := 0.015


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


## True when `mesh` carries SHAPE (`shape`: another of the jaw's shapes).
static func has_shape(mesh: Mesh, shape := SHAPE) -> bool:
	var am := mesh as ArrayMesh
	if am == null:
		return false
	for b in am.get_blend_shape_count():
		if am.get_blend_shape_name(b) == StringName(shape):
			return true
	return false


## Forgets the meshes made (tests).
static func clear_cache() -> void:
	_made.clear()
	_face.clear()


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


## The turn of the jaw at share `w` of its full opening (`deg`: GAPE_DEG for the gape), about the hinge.
static func turn(w: float, deg := OPEN_DEG) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(deg) * w)


## Where point `p` goes with the mouth fully open at share `w` (a beard's hair below BEARD_HANG_Y moves as the point
## above it at that height does); `deg`: the jaw's turn (GAPE_DEG for the gape).
static func moved(p: Vector3, w: float, beard := false, deg := OPEN_DEG) -> Vector3:
	if w <= 0.0:
		return p
	var q := p
	if beard and q.y < BEARD_HANG_Y:
		q.y = BEARD_HANG_Y
	var d := HINGE + turn(w, deg) * (q - HINGE) - q
	if beard and p.y < BEARD_HANG_Y and d.z < 0.0:
		# (hanging hair drops with the chin but is not pulled back with it into the throat: the chin goes back as the
		# jaw turns down, the throat stays)
		d.z *= smoothstep(BEARD_HANG_Y - HANG_FREE, BEARD_HANG_Y, p.y)
	return p + d


## The share (0..1) of UPPER_LIFT a point above the mouth's line takes in the gape by its place: the upper lip's front
## and the skin over it, fading toward the nose, the corners and the lip's inside (the lips' rows aside: _weights).
static func lift_at(p: Vector3) -> float:
	var up := p.y - SLIT_Y
	if up < -0.004:
		return 0.0
	var x := 1.0 - smoothstep(LIP_OPEN_X.x, LIP_OPEN_X.y + 0.01, absf(p.x))
	return x * smoothstep(LIFT_Z.x, LIFT_Z.y, p.z) * (1.0 - smoothstep(LIFT_BAND.x, LIFT_BAND.y, up))


static func _build(am: ArrayMesh, lips: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.blend_shape_mode = am.blend_shape_mode
	for b in am.get_blend_shape_count():
		out.add_blend_shape(am.get_blend_shape_name(b))
	out.add_blend_shape(SHAPE)
	out.add_blend_shape(SHAPE_GAPE)
	var any := false
	for s in am.get_surface_count():
		var arrays := am.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var wl := _weights(verts, arrays[Mesh.ARRAY_INDEX], lips)
		var w: PackedFloat32Array = wl[0]
		var lift: PackedFloat32Array = wl[1]
		var part := PackedVector3Array()
		var over_lip := PackedByteArray()   # (a card above the mouth's line, parted aside: it takes the face's light)
		if not lips:
			var cards := _cards(verts, arrays[Mesh.ARRAY_INDEX])
			part = cards[2]
			var cw: PackedFloat32Array = cards[0]
			var cl: PackedFloat32Array = cards[1]
			var carded := false
			over_lip.resize(verts.size())
			for i in verts.size():
				if cw[i] >= 0.0:
					w[i] = cw[i]
					lift[i] = cl[i]
					carded = true
					if cw[i] == 0.0 and part[i] != Vector3.ZERO:
						over_lip[i] = 1
			if not carded:
				_sheet_rim(verts, w, lift, part)   # (one sheet round the mouth: it parts as the lips do)
		var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
		var tangents: Variant = arrays[Mesh.ARRAY_TANGENT]
		# (the open mouth, and the gape as the open mouth plus its change)
		var pos := verts.duplicate()
		var gpos := verts.duplicate()
		var nor: Variant = (normals as PackedVector3Array).duplicate() if normals != null else null
		var gnor: Variant = (normals as PackedVector3Array).duplicate() if normals != null else null
		var tan: Variant = (tangents as PackedFloat32Array).duplicate() if tangents != null else null
		var gtan: Variant = (tangents as PackedFloat32Array).duplicate() if tangents != null else null
		for i in verts.size():
			var aside := part[i] if not part.is_empty() else Vector3.ZERO
			if w[i] <= 0.0 and lift[i] <= 0.0 and aside == Vector3.ZERO:
				continue
			any = true
			var open := moved(verts[i], w[i], not lips) + aside
			var gape := moved(verts[i], w[i], not lips, GAPE_DEG) + aside + UPPER_LIFT * lift[i]
			pos[i] = open
			gpos[i] = verts[i] + (gape - open)
			var r := turn(w[i])
			var rg := turn(w[i], GAPE_DEG)
			if nor != null:
				var n: Vector3 = (normals as PackedVector3Array)[i]
				nor[i] = r * n
				gnor[i] = n + (rg * n - r * n)
				if not over_lip.is_empty() and over_lip[i] == 1 and not _face.is_empty():
					var fo := _face_normal(open, false)
					var fg := _face_normal(gape, true)
					if fo != Vector3.ZERO and fg != Vector3.ZERO:
						nor[i] = fo
						gnor[i] = fg - fo + n   # (the gape's shape is a change on the open one)
			if tan != null:
				var t0 := Vector3(tan[i * 4], tan[i * 4 + 1], tan[i * 4 + 2])
				var t := r * t0
				var tg := t0 + (rg * t0 - t)
				tan[i * 4] = t.x
				tan[i * 4 + 1] = t.y
				tan[i * 4 + 2] = t.z
				gtan[i * 4] = tg.x
				gtan[i * 4 + 1] = tg.y
				gtan[i * 4 + 2] = tg.z
		if lips and arrays[Mesh.ARRAY_TEX_UV2] == null and nor != null:
			arrays[Mesh.ARRAY_TEX_UV2] = _inside(verts, normals)
		if lips and _face.is_empty() and nor != null:
			_face_from(verts, nor, gnor)
		var shapes: Array = am.surface_get_blend_shape_arrays(s)
		var like: Array = shapes[0] if not shapes.is_empty() else arrays
		shapes = shapes.duplicate()
		for pair: Array in [[pos, nor, tan], [gpos, gnor, gtan]]:
			var mine := []
			mine.resize(Mesh.ARRAY_MAX)
			mine[Mesh.ARRAY_VERTEX] = pair[0]
			if pair[1] != null and like.size() > Mesh.ARRAY_NORMAL and like[Mesh.ARRAY_NORMAL] != null:
				mine[Mesh.ARRAY_NORMAL] = pair[1]
			if pair[2] != null and like.size() > Mesh.ARRAY_TANGENT and like[Mesh.ARRAY_TANGENT] != null:
				mine[Mesh.ARRAY_TANGENT] = pair[2]
			if out.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE:
				mine = _relative(mine, arrays)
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


## Keeps the head's outer skin round the mouth (FACE_BOX; not the mouth's inside, which faces into it) for
## _face_normal: its points at rest and their normals in the open shape and in the gape, by cell.
static func _face_from(verts: PackedVector3Array, nor: PackedVector3Array, gnor: PackedVector3Array) -> void:
	var box := AABB(FACE_BOX_MIN, FACE_BOX_MAX - FACE_BOX_MIN)
	var pts := PackedVector3Array()
	var open := PackedVector3Array()
	var gape := PackedVector3Array()
	var cells := {}
	for i in verts.size():
		var p := verts[i]
		if not box.has_point(p) or (p - INSIDE_CENTRE).dot(nor[i]) < 0.0:
			continue
		var c := Vector3i((p / FACE_CELL).floor())
		if not cells.has(c):
			cells[c] = PackedInt32Array()
		var at: PackedInt32Array = cells[c]
		at.append(pts.size())
		cells[c] = at
		pts.append(p)
		open.append(nor[i])
		gape.append(gnor[i])
	_face = {"cells": cells, "pts": pts, "open": open, "gape": gape}


## The face's normal (open, or in the gape) at its point nearest `p` in the cells next to it (two cells out when
## none is there); zero when none is.
static func _face_normal(p: Vector3, gape: bool) -> Vector3:
	var c := Vector3i((p / FACE_CELL).floor())
	var cells: Dictionary = _face.cells
	var pts: PackedVector3Array = _face.pts
	for r in [1, 2]:
		var best := INF
		var at := -1
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				for dz in range(-r, r + 1):
					var key := c + Vector3i(dx, dy, dz)
					if not cells.has(key):
						continue
					for k: int in (cells[key] as PackedInt32Array):
						var d := pts[k].distance_squared_to(p)
						if d < best:
							best = d
							at = k
		if at >= 0:
			return (_face.gape as PackedVector3Array)[at] if gape else (_face.open as PackedVector3Array)[at]
	return Vector3.ZERO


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
## Also each vertex's share of the gape's upper-lip lift (lift_at; in the lips' box the upper lip's row takes it all,
## fading at the corners, the lower lip's none): [weights, lifts].
static func _weights(verts: PackedVector3Array, index: Variant, lips: bool) -> Array:
	var n := verts.size()
	var w := PackedFloat32Array()
	w.resize(n)
	var lift := PackedFloat32Array()
	lift.resize(n)
	var box := PackedByteArray()
	box.resize(n)
	var aabb := AABB(LIP_BOX_MIN, LIP_BOX_MAX - LIP_BOX_MIN)
	for i in n:
		w[i] = weight_at(verts[i], not lips)
		lift[i] = lift_at(verts[i]) if w[i] <= 0.0 else 0.0
		if lips and aabb.has_point(verts[i]):
			box[i] = 1
	if not lips or index == null:
		return [w, lift]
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
		var on_lip := 0.0 if lower else (1.0 - smoothstep(LIP_OPEN_X.x, LIP_OPEN_X.y + 0.01, absf(verts[i].x))) \
			* smoothstep(LIFT_Z.x - 0.02, LIFT_Z.x, verts[i].z)
		lift[i] = on_lip if w[i] <= 0.0 else 0.0
	return [w, lift]


## A beard that is one sheet round the mouth (the short beard: no cards there) parts as the lips do: its rows round
## the lips (within SHEET_RIM of the mouth's line, before SHEET_Z) are the upper lip's or the lower lip's by their side
## of the line - above it they stay (and lift with the upper lip in the gape), below it they go down whole with the
## jaw - fading into their own share at the corners as the head's lip rows do (LIP_OPEN_X); and near the corners
## they slide out sideways (SHEET_ASIDE at the line, less away from it and toward the middle), a parting, so the
## stubble's own depth does not lie over the corners of the opening. Without it the rim's rows near the corners took a
## part of the jaw's turn by the cheek's band and sagged across the opening where the lips under them stay. Nothing
## moves at rest.
const SHEET_RIM := 0.03
const SHEET_Z := 0.2
const SHEET_ASIDE := 0.008


static func _sheet_rim(verts: PackedVector3Array, w: PackedFloat32Array, lift: PackedFloat32Array,
		aside: PackedVector3Array) -> void:
	for i in verts.size():
		var p := verts[i]
		if p.z < SHEET_Z or absf(p.y - SLIT_Y) > SHEET_RIM or absf(p.x) > LIP_OPEN_X.y + SHEET_RIM:
			continue
		if aside.size() == verts.size():
			var near := 1.0 - smoothstep(0.0, SHEET_RIM, absf(p.y - SLIT_Y))
			var corner := smoothstep(0.01, LIP_OPEN_X.x + 0.01, absf(p.x)) \
				* (1.0 - smoothstep(LIP_OPEN_X.y, LIP_OPEN_X.y + SHEET_RIM, absf(p.x)))
			aside[i] += Vector3(signf(p.x) * SHEET_ASIDE * near * corner, 0.0, 0.0)
		if absf(p.x) > LIP_OPEN_X.y:
			continue
		var lower := p.y < SLIT_Y
		var shut := smoothstep(LIP_OPEN_X.x, LIP_OPEN_X.y, absf(p.x))
		w[i] = lerpf(1.0 if lower else 0.0, w[i], shut)
		if not lower and w[i] <= 0.0:
			lift[i] = maxf(lift[i], (1.0 - smoothstep(LIP_OPEN_X.x, LIP_OPEN_X.y + 0.01, absf(p.x)))
				* (1.0 - smoothstep(LIFT_BAND.x, LIFT_BAND.y, p.y - SLIT_Y)))
		elif lower:
			lift[i] = 0.0


## A beard's cards near the mouth (see CARD_ZONE): for each vertex its jaw share, its gape's lift (-1: not a card's
## near the mouth; it keeps its own) and its move aside: [shares, lifts, moves].
static func _cards(verts: PackedVector3Array, index: Variant) -> Array:
	var n := verts.size()
	var cw := PackedFloat32Array()
	cw.resize(n)
	cw.fill(-1.0)
	var cl := PackedFloat32Array()
	cl.resize(n)
	var out := PackedVector3Array()
	out.resize(n)
	if index == null:
		return [cw, cl, out]
	var near := PackedByteArray()
	near.resize(n)
	for i in n:
		var p := verts[i]
		if p.z > CARD_ZONE.z and absf(p.x) < CARD_ZONE.x and absf(p.y - SLIT_Y) < CARD_ZONE.y:
			near[i] = 1
	var idx: PackedInt32Array = index
	var parent: Array[int] = []
	parent.resize(n)
	for i in n:
		parent[i] = i
	var cut := {}
	for t in range(0, idx.size(), 3):
		var tri := [idx[t], idx[t + 1], idx[t + 2]]
		var inside := near[tri[0]] + near[tri[1]] + near[tri[2]]
		if inside == 0:
			continue
		if inside < 3:
			for v: int in tri:
				if near[v] == 1:
					cut[v] = true   # (a piece that runs out of the zone: not a card near the mouth)
			continue
		_join(parent, tri[0], tri[1])
		_join(parent, tri[1], tri[2])
	var lo := {}
	var hi := {}
	var sum := {}
	var cnt := {}
	var bad := {}
	for i in n:
		if near[i] == 0:
			continue
		var r := _root(parent, i)
		lo[r] = (lo.get(r, verts[i]) as Vector3).min(verts[i])
		hi[r] = (hi.get(r, verts[i]) as Vector3).max(verts[i])
		sum[r] = (sum.get(r, Vector3.ZERO) as Vector3) + verts[i]
		cnt[r] = int(cnt.get(r, 0)) + 1
		if cut.has(i):
			bad[r] = true
	for i in n:
		if near[i] == 0:
			continue
		var r := _root(parent, i)
		var size: Vector3 = (hi[r] as Vector3) - (lo[r] as Vector3)
		if bad.has(r) or size.x > CARD_MAX or size.y > CARD_MAX:
			continue
		var c: Vector3 = (sum[r] as Vector3) / float(cnt[r])
		var over := 1.0 - smoothstep(CLEAR_X.x, CLEAR_X.y, absf(c.x))
		if c.y < SLIT_Y:
			cw[i] = weight_at(c, true)   # (down whole with the jaw, at its middle's share)
			out[i] = Vector3(0.0, -maxf((hi[r] as Vector3).y - SLIT_Y + PART_CLEAR, 0.0) * over, 0.0)
			continue
		cw[i] = 0.0
		cl[i] = lift_at(Vector3(c.x, maxf(c.y, SLIT_Y), maxf(c.z, LIFT_Z.y)))
		var share := maxf(1.0 - absf(c.x) / PART_OUT, 0.0)
		out[i] = Vector3((1.0 if c.x >= 0.0 else -1.0) * PART_W * share, PART_LIFT * share
			+ maxf(SLIT_Y + PART_CLEAR - (lo[r] as Vector3).y, 0.0) * over, 0.0)
	return [cw, cl, out]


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


# --------------------------------------------------------------------------- the mouth's inside: teeth and a tongue

## The open mouth's inside (built here at run time, once a process for each head mesh; nothing on disk): a row of upper
## teeth just behind the upper lip, a row of lower teeth behind the lower lip (a little further back: the bite's
## overlap) and a tongue on the floor of the mouth behind them. Each tooth is a small rounded block on the dental arch
## (ARCH: its front at the middle, curving back to the sides), the four front ones a little wider; their colour is a
## worn ivory darkening toward the back and the gums (the inside is in its own shadow), the tongue a dark rose. The lower
## teeth and the tongue carry SHAPE as the jaw does (turned about HINGE with the lower lip), the upper teeth stay with
## the skull; every vertex is skinned as the head's mouth is (the bones and weights of the head's vertex nearest
## INSIDE_CENTRE), so the inside moves with the head, its bow and its breath. The mesh is meant to be drawn only while
## the mouth stands open (SkinnedRig shows it then).
const ARCH_FRONT_Z := 0.276
const ARCH_HALF_X := 0.034
const ARCH_BACK := 0.036
const UPPER_TEETH_Y := Vector2(3.3175, 3.2935)   # (gum, cutting edge)
const LOWER_TEETH_Y := Vector2(3.2775, 3.2955)
const LOWER_BACK := 0.006
## The lower row stands deeper in the mouth's shadow.
const LOWER_SHADE := 0.85
const TOOTH_DEPTH := 0.009
## Tooth widths from the middle outward along the arch (metres; mirrored on the other side).
const TOOTH_W := [0.0092, 0.0078, 0.0074, 0.0076, 0.0082, 0.0086]
const TONGUE_C := Vector3(0.0, 3.276, 0.212)
const TONGUE_HALF := Vector3(0.026, 0.008, 0.04)
const IVORY := Color(0.72, 0.65, 0.53)
const GUM := Color(0.42, 0.2, 0.2)
const TONGUE := Color(0.4, 0.17, 0.18)
const INSIDE_NAME := "MouthInside"

static var _insides: Dictionary = {}


## The inside's mesh for the head mesh `head` (null when it has no skinning to copy).
static func inside(head: Mesh) -> ArrayMesh:
	var am := head as ArrayMesh
	if am == null or am.get_surface_count() == 0:
		return null
	var key := am.get_instance_id()
	var hit: Dictionary = _insides.get(key, {})
	if not hit.is_empty() and (hit.src as WeakRef).get_ref() == am:
		return hit.mesh
	var out := _build_inside(am)
	if out != null:
		_insides[key] = {"src": weakref(am), "mesh": out}
	return out


## Where the arch is at `s` (-1 one side's back, 0 the middle, 1 the other's): its front surface's point at height 0.
static func _arch(s: float, back := 0.0) -> Vector3:
	return Vector3(s * ARCH_HALF_X, 0.0, ARCH_FRONT_Z - back - ARCH_BACK * s * s)


static func _build_inside(head: ArrayMesh) -> ArrayMesh:
	var arrays := head.surface_get_arrays(0)
	var hv: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var hb: Variant = arrays[Mesh.ARRAY_BONES]
	var hw: Variant = arrays[Mesh.ARRAY_WEIGHTS]
	if hb == null or hw == null or hv.is_empty():
		return null
	var per := (hb as PackedInt32Array).size() / hv.size()
	var near := 0
	for i in hv.size():
		if hv[i].distance_squared_to(INSIDE_CENTRE) < hv[near].distance_squared_to(INSIDE_CENTRE):
			near = i
	var bones := (hb as PackedInt32Array).slice(near * per, near * per + per)
	var weights := (hw as PackedFloat32Array).slice(near * per, near * per + per)
	var teeth := _Strip.new()
	var tongue := _Strip.new()
	# the teeth: from the middle outward on both sides
	var total := 0.0
	for w: float in TOOTH_W:
		total += w
	for side: float in [-1.0, 1.0]:
		var along := 0.0
		for i in TOOTH_W.size():
			var w: float = TOOTH_W[i]
			var s0 := side * along / total
			var s1 := side * (along + w) / total
			along += w
			var shade := 1.0 - 0.3 * smoothstep(0.3, 1.0, absf((s0 + s1) * 0.5))
			_tooth(teeth, s0, s1, UPPER_TEETH_Y, 0.0, shade, false)
			_tooth(teeth, s0, s1, LOWER_TEETH_Y, LOWER_BACK, shade * LOWER_SHADE, true)
	_tongue(tongue)
	var out := ArrayMesh.new()
	out.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	out.add_blend_shape(SHAPE)
	out.add_blend_shape(SHAPE_GAPE)
	for st: _Strip in [teeth, tongue]:
		var a := st.arrays(bones, weights, per)
		var moved_v := PackedVector3Array()
		var moved_n := PackedVector3Array()
		var gape_v := PackedVector3Array()
		var gape_n := PackedVector3Array()
		for i in st.v.size():
			var lower := st.lower[i] > 0
			moved_v.append(moved(st.v[i], 1.0) if lower else st.v[i])
			moved_n.append(turn(1.0) * st.n[i] if lower else st.n[i])
			# (the gape: the open mouth's change on to it, from the rest)
			gape_v.append(st.v[i] + (moved(st.v[i], 1.0, false, GAPE_DEG) - moved(st.v[i], 1.0)) if lower else st.v[i])
			gape_n.append((st.n[i] + turn(1.0, GAPE_DEG) * st.n[i] - turn(1.0) * st.n[i]).normalized() if lower else st.n[i])
		var shapes := []
		for pair: Array in [[moved_v, moved_n], [gape_v, gape_n]]:
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			shape[Mesh.ARRAY_VERTEX] = pair[0]
			shape[Mesh.ARRAY_NORMAL] = pair[1]
			shapes.append(shape)
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, shapes, {}, flags)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
		mat.roughness = 0.45 if st == teeth else 0.6
		mat.metallic_specular = 0.25
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		out.surface_set_material(out.get_surface_count() - 1, mat)
	out.resource_name = "mouth_inside"
	return out


## One tooth between arch shares s0 and s1: its front face (bowed), its cutting edge and its back; `ys`: (gum, edge).
static func _tooth(st: _Strip, s0: float, s1: float, ys: Vector2, back: float, shade: float, lower: bool) -> void:
	var gap := 0.05   # (each tooth a little narrower than its share: the dark seams between them)
	var a := lerpf(s0, s1, gap)
	var b := lerpf(s1, s0, gap)
	var cols := 4
	var rows := 3
	var front: Array = []
	var rear: Array = []
	for r in rows + 1:
		var t := float(r) / rows   # 0 at the gum, 1 at the edge
		var row_f: Array = []
		var row_b: Array = []
		for c in cols + 1:
			var u := float(c) / cols
			var s := lerpf(a, b, u)
			var p := _arch(s, back)
			# (the edge rounded at the corners; the face bowed out a little in its middle)
			var round_in := 0.0018 * pow(absf(u * 2.0 - 1.0), 3.0) * smoothstep(0.6, 1.0, t)
			var y := lerpf(ys.x, ys.y, t) + (round_in if not lower else -round_in)
			var bow := 0.0012 * sin(u * PI) * sin(clampf(t, 0.0, 1.0) * PI * 0.9 + 0.2)
			var out_dir := Vector3(_arch_slope(s), 0.0, 1.0).normalized()
			row_f.append(Vector3(p.x, y, p.z) + out_dir * bow)
			row_b.append(Vector3(p.x, y, p.z) - out_dir * TOOTH_DEPTH)
		front.append(row_f)
		rear.append(row_b)
	var col_at := func(t: float) -> Color:
		var c := IVORY.lerp(GUM, smoothstep(0.35, 0.0, t) * 0.55) * shade
		c.a = 1.0
		return c
	var outward := Vector3(_arch_slope((a + b) * 0.5), 0.0, 1.0).normalized()
	st.grid(front, func(r: int, c: int) -> Color: return col_at.call(float(r) / rows), lower, outward)
	st.grid(rear, func(r: int, c: int) -> Color: return (col_at.call(float(r) / rows) as Color) * 0.7, lower, -outward)
	# the cutting edge between the front and the back
	var edge_f: Array = front[rows]
	var edge_b: Array = rear[rows]
	st.grid([edge_f, edge_b], func(r: int, c: int) -> Color: return (col_at.call(1.0) as Color) * 0.8, lower,
		Vector3.UP if lower else Vector3.DOWN)


## The arch's outward normal's x share at s (its slope): d z / d x of the parabola, turned.
static func _arch_slope(s: float) -> float:
	return 2.0 * ARCH_BACK * s / ARCH_HALF_X


## The tongue: the top half of a flattened dome on the mouth's floor, its tip rounded under the lower teeth.
static func _tongue(st: _Strip) -> void:
	var cols := 8
	var rows := 8
	var grid: Array = []
	for r in rows + 1:
		var v := float(r) / rows   # 0 the tip (front), 1 the root (back)
		var row: Array = []
		for c in cols + 1:
			var u := float(c) / cols * 2.0 - 1.0
			var z := TONGUE_C.z + TONGUE_HALF.z * (1.0 - 2.0 * v)
			var width := TONGUE_HALF.x * sqrt(clampf(1.0 - pow(1.0 - 2.0 * v, 4.0), 0.05, 1.0)) * (1.0 + 0.15 * v)
			var x := u * width
			var lift := TONGUE_HALF.y * (1.0 - u * u) * sqrt(clampf(1.0 - pow(1.0 - 2.0 * v, 2.0), 0.0, 1.0))
			# (a shallow furrow down the middle)
			lift -= 0.0015 * exp(-u * u * 18.0) * smoothstep(0.1, 0.5, v)
			row.append(Vector3(x, TONGUE_C.y + lift, z))
		grid.append(row)
	st.grid(grid, func(r: int, c: int) -> Color:
		var col := TONGUE * (1.0 - 0.6 * smoothstep(0.2, 1.0, float(r) / rows))
		col.a = 1.0
		return col, true, Vector3.UP)


## A small builder: quads from grids of points (rows x cols), flat-ish normals from the grid, colours a vertex.
class _Strip:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var lower := PackedByteArray()

	## `face`: the side the quads face (their normals are turned to it; the material draws both sides).
	func grid(pts: Array, colour: Callable, low: bool, face: Vector3) -> void:
		var rows: int = pts.size()
		var cols: int = (pts[0] as Array).size()
		var base := v.size()
		for r in rows:
			for k in cols:
				var p: Vector3 = pts[r][k]
				var du: Vector3 = (pts[r][mini(k + 1, cols - 1)] as Vector3) - (pts[r][maxi(k - 1, 0)] as Vector3)
				var dv: Vector3 = (pts[mini(r + 1, rows - 1)][k] as Vector3) - (pts[maxi(r - 1, 0)][k] as Vector3)
				var nn := dv.cross(du)
				nn = nn.normalized() if nn.length_squared() > 1e-14 else face
				v.append(p)
				n.append(-nn if nn.dot(face) < 0.0 else nn)
				c.append(colour.call(r, k))
				lower.append(1 if low else 0)
		for r in rows - 1:
			for k in cols - 1:
				var i0 := base + r * cols + k
				var i1 := i0 + 1
				var i2 := i0 + cols
				var i3 := i2 + 1
				idx.append_array([i0, i2, i1, i1, i2, i3])

	func arrays(bones: PackedInt32Array, weights: PackedFloat32Array, per: int) -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = idx
		var b := PackedInt32Array()
		var w := PackedFloat32Array()
		for i in v.size():
			b.append_array(bones)
			w.append_array(weights)
		a[Mesh.ARRAY_BONES] = b
		a[Mesh.ARRAY_WEIGHTS] = w
		return a
