class_name GiantNape
extends RefCounted
## N1: long hair kept off the shoulders while the head tips back for the gape (docs/systems/N1.md §3a). A hair part
## is skinned almost all to the head bone (its chains' roots too), so when the eat tips the head back
## (PoseBrainModifier.TIP_BACK_DEG) the hair that hangs below the back of the head swings forward and down with it,
## into the neck and the shoulders. SHAPE is a corrective blend shape made here at run time, once a process for each
## source mesh, in GiantJaw's way: at a value of 1 it takes that hair back up and back by the head's full tip undone
## (the neck's share about the neck, the head's about the head, as the modifier turns them), fading to nothing on the
## scalp and at the temples, so the hanging hair stays where it hung while the head above it tips. Nothing is added
## to the assets; GiantModel puts the shape on a hair part when it is loaded and SkinnedRig sets its value from the
## tip (PoseBrainModifier.tip_back). Presentation only.
##
## Every place here is in the meshes' own (bind) space at stage 1: +Y up, +Z the giant's front, metres.

const SHAPE := "nape_tip"
## The neck's and the head's bones at rest (the armature every part is exported on).
const NECK := Vector3(0.0, 3.1746, 0.0217)
const HEAD := Vector3(0.0, 3.352, 0.0644)
## The tip it undoes: the head's full tip back and the neck's share of it (PoseBrainModifier's).
const TIP_DEG := 10.0
const NECK_SHARE := 0.4
## The hair taken back: none above FADE_Y.x, all below FADE_Y.y; none before FADE_Z.x, all behind FADE_Z.y.
const FADE_Y := Vector2(3.4, 3.24)
const FADE_Z := Vector2(0.1, -0.02)
## Less than this moved anywhere (metres): the part has no hair there and keeps its own mesh.
const MOVED_MIN := 0.002

## Source mesh id -> {"src": WeakRef, "mesh": ArrayMesh}.
static var _made: Dictionary = {}


## `src` with SHAPE added (the same mesh when it has it already or has no hair below the back of the head).
static func tipped(src: Mesh) -> Mesh:
	var am := src as ArrayMesh
	if am == null or am.get_surface_count() == 0 or GiantJaw.has_shape(am, SHAPE):
		return src
	var key := am.get_instance_id()
	var hit: Dictionary = _made.get(key, {})
	if not hit.is_empty() and (hit.src as WeakRef).get_ref() == am:
		return hit.mesh if hit.mesh != null else src
	var out := _build(am)
	_made[key] = {"src": weakref(am), "mesh": out}   # (null: nothing to take back, not looked at again)
	return out if out != null else src


## Forgets the meshes made (tests).
static func clear_cache() -> void:
	_made.clear()


## The share (0..1) of the tip a point has undone by its place.
static func weight_at(p: Vector3) -> float:
	return smoothstep(FADE_Y.x, FADE_Y.y, p.y) * smoothstep(FADE_Z.x, FADE_Z.y, p.z)


## The head's tip back (share `w` of TIP_DEG) undone at point `p`: where a point must be at rest to be drawn at `p`
## once the neck and the head have turned.
static func undone(p: Vector3, w := 1.0) -> Vector3:
	var a := deg_to_rad(TIP_DEG * w)
	# (the modifier turns the neck by its share about the neck, then the head by the rest about where the head now is;
	# face up is a turn about -X here)
	var neck := Basis(Vector3.RIGHT, -a * NECK_SHARE)
	var head := Basis(Vector3.RIGHT, -a * (1.0 - NECK_SHARE))
	var h1 := NECK + neck * (HEAD - NECK)
	var p1 := h1 + head.inverse() * (p - h1)
	return NECK + neck.inverse() * (p1 - NECK)


static func _build(am: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	out.blend_shape_mode = am.blend_shape_mode
	for b in am.get_blend_shape_count():
		out.add_blend_shape(am.get_blend_shape_name(b))
	out.add_blend_shape(SHAPE)
	var back := Basis(Vector3.RIGHT, deg_to_rad(TIP_DEG))
	var any := false
	for s in am.get_surface_count():
		var arrays := am.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
		var tangents: Variant = arrays[Mesh.ARRAY_TANGENT]
		var pos := verts.duplicate()
		var nor: Variant = (normals as PackedVector3Array).duplicate() if normals != null else null
		var tan: Variant = (tangents as PackedFloat32Array).duplicate() if tangents != null else null
		for i in verts.size():
			var f := weight_at(verts[i])
			if f <= 0.0:
				continue
			pos[i] = verts[i].lerp(undone(verts[i]), f)
			if (pos[i] - verts[i]).length() >= MOVED_MIN:
				any = true
			if nor != null:
				var n: Vector3 = (normals as PackedVector3Array)[i]
				nor[i] = n.lerp(back * n, f)
			if tan != null:
				var t0 := Vector3(tan[i * 4], tan[i * 4 + 1], tan[i * 4 + 2])
				var t := t0.lerp(back * t0, f)
				tan[i * 4] = t.x
				tan[i * 4 + 1] = t.y
				tan[i * 4 + 2] = t.z
		var shapes: Array = am.surface_get_blend_shape_arrays(s)
		var like: Array = shapes[0] if not shapes.is_empty() else arrays
		shapes = shapes.duplicate()
		var mine := []
		mine.resize(Mesh.ARRAY_MAX)
		mine[Mesh.ARRAY_VERTEX] = pos
		if nor != null and like.size() > Mesh.ARRAY_NORMAL and like[Mesh.ARRAY_NORMAL] != null:
			mine[Mesh.ARRAY_NORMAL] = nor
		if tan != null and like.size() > Mesh.ARRAY_TANGENT and like[Mesh.ARRAY_TANGENT] != null:
			mine[Mesh.ARRAY_TANGENT] = tan
		if out.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE:
			mine = GiantJaw._relative(mine, arrays)
		shapes.append(mine)
		var fmt := am.surface_get_format(s)
		var flags := fmt & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.add_surface_from_arrays(am.surface_get_primitive_type(s), arrays, shapes, GiantJaw._lods(am, s), flags)
		out.surface_set_material(s, am.surface_get_material(s))
		out.surface_set_name(s, am.surface_get_name(s))
	if not any:
		return null
	out.custom_aabb = am.custom_aabb
	out.resource_name = am.resource_name
	for m in am.get_meta_list():
		out.set_meta(m, am.get_meta(m))
	return out
