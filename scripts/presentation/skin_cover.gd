class_name SkinCover
extends RefCounted
## ARM1: the giant's skin kept inside what he wears. A piece of armour (a worn part, a forged plate, a stone) or a
## garment sits a few millimetres off the skin in the rest pose; in a stride, a crouch or a stomp the skin's own
## weights move it a little differently from the piece's, and the calf, the knee, the belly or the shoulder came out
## through it. So the skin under a shown piece sinks inside it: GiantLook gives the skin shader, per body mesh, a small
## texture of each vertex's sink (read by VERTEX_ID; giant_skin's cover_tex) and the shader moves the vertex in along
## its normal by it, on the Web's renderer and the desktop's alike.
##
## Which skin, and how far. A body vertex is under a piece when, in the rest pose, its normal's line (from RAY_IN_M
## inside the skin to RAY_OUT_M outside it) meets the piece on a face skinned to one of the vertex's own bones (the
## other leg's greave or the cuirass beside the arm is not over that skin). Then the vertex and the point it met are
## both posed in POSES (the stand, the walk's and the run's strides, the jump's crouch, the stomp, the jump: the
## giant's clips, each bone's skinning matrix worked out from the clip's tracks): where the piece slides more than
## SLIDE_M off the vertex's line in any of them (the knee's skin out over a greave's rim in a crouch), the vertex is
## no longer under it - it shows in that pose, so it must stay where the skin is; else it sinks SINK_M below the
## piece in the pose that brings it closest (a tight fit, or the pose that pushes it through: the belly folding
## over a belt, the calf swelling in a stride), at most MAX_M and never more than THICK_SHARE of the body's own
## thickness there (an ankle is not turned inside out). The sink eases in from the nearest skin not under the piece
## (the distance measured over the three body meshes welded at their seams, so no crack opens between them): up to
## SINK_M over the first FADE_M, the rest of a pose's need over the next FADE_M - the skin at a rim stays at the rim, so
## no gap opens under it. Nothing sinks outside a piece. A piece's sinks
## are worked out once a process (the meshes are shared), the look's once a change of what is worn.
##
##   apply(root, index, shown_ids, mats)  sets cover_tex / cover_width / cover_max_m on the body materials `mats` of
##                                   `root` for the index meshes `shown_ids` and the worn parts (only when what covers
##                                   the skin changed); returns how many vertices sink.
##   sinks_of(root, index, covers)   {body mesh id: PackedFloat32Array} (metres; tests and the probe).
##   inner_of(root, index, covers)   {body mesh id: PackedByteArray}: 1 for each vertex at least FADE_M inside what
##                                   covers it in every pose - skin that must never show (the probe's measure).

const RAY_IN_M := 0.05
const RAY_OUT_M := 0.09
const SINK_M := 0.03
const SLIDE_M := 0.05
const FADE_M := 0.03
const THICK_SHARE := 0.4
const MAX_M := 0.12
## The poses a piece's fit is checked in: [clip of SkinnedRig's library, seconds into it].
const POSES := [["idle", 0.5], ["walk", 0.27], ["walk", 0.8], ["run", 0.27], ["run", 0.8], ["sprint", 0.27],
	["land", 0.08], ["stomp_r", 0.3], ["stomp_r", 0.45], ["stomp_r", 0.6], ["airborne", 0.0], ["brace", 0.0],
	["roar", 0.4]]
## A bone's weight on a vertex that counts it as the vertex's bone.
const MIN_WEIGHT := 0.12
## The texture's width (texels; the body's 15,000 vertices need 59 rows).
const WIDTH := 256
const WELD_M := 0.0005
const BODY_CATEGORY := "body"
## Index categories whose shown meshes cover the skin (the hair, beards, beads and eyes do not; a free mesh, the capes,
## swings away from it).
const COVER_CATEGORIES := ["garment", "armour", "accessory"]
const META_KEY := &"skin_cover_key"
const META_COUNT := &"skin_cover_count"

## The body's welded surface, keyed by the body meshes' instance ids.
static var _bodies := {}
## A piece's sinks on a body: "<piece key>|<body nodes>" -> {welded node: Vector2(sink in metres, the rim's ease)}.
static var _pieces := {}
## The skinning matrices of POSES (an Array of Array[Transform3D], a matrix a skeleton bone), keyed by bone count.
static var _pose_mats := {}
static var _empty: ImageTexture


## Forgets every piece's sinks (the probe's timing of a first wear; the body's surface and the poses are kept unless
## `all`).
static func forget(all := false) -> void:
	_pieces.clear()
	if all:
		_bodies.clear()
		_pose_mats.clear()


## Every covering mesh of `root` now: the shown index meshes of COVER_CATEGORIES (not free) and the worn parts.
static func covers_of(root: Node, index: Dictionary, shown_ids: Array) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var meshes: Dictionary = index.get("meshes", {}) if typeof(index.get("meshes")) == TYPE_DICTIONARY else {}
	for id: Variant in shown_ids:
		var e: Variant = meshes.get(str(id))
		if typeof(e) != TYPE_DICTIONARY or not str((e as Dictionary).get("category", "")) in COVER_CATEGORIES:
			continue
		if bool((e as Dictionary).get("free", false)) or not ((e as Dictionary).get("chains", []) as Array).is_empty():
			continue
		var mi := GiantLook.mesh_node(root, index, str(id))
		if mi != null and mi.visible and mi.mesh != null:
			out.append(mi)
	for mi: MeshInstance3D in GiantLook.worn_nodes(root):
		if mi.visible and mi.mesh != null:
			out.append(mi)
	return out


## The body meshes of `root` ({id: MeshInstance3D}), in id order.
static func bodies_of(root: Node, index: Dictionary) -> Dictionary:
	var out := {}
	var meshes: Dictionary = index.get("meshes", {}) if typeof(index.get("meshes")) == TYPE_DICTIONARY else {}
	var ids := meshes.keys()
	ids.sort()
	for id: Variant in ids:
		if typeof(meshes[id]) == TYPE_DICTIONARY and str(meshes[id].get("category", "")) == BODY_CATEGORY:
			var mi := GiantLook.mesh_node(root, index, str(id))
			if mi != null and mi.mesh != null:
				out[str(id)] = mi
	return out


static func apply(root: Node3D, index: Dictionary, shown_ids: Array, mats: Dictionary) -> int:
	var bodies := bodies_of(root, index)
	var covers: Array[MeshInstance3D] = []
	if GiantLook.skin_hiding:
		covers = covers_of(root, index, shown_ids)
	var keys := PackedStringArray()
	for mi: MeshInstance3D in covers:
		keys.append(_piece_key(mi))
	keys.sort()
	var key := ",".join(keys)
	if root.get_meta(META_KEY, "<none>") == key:
		return int(root.get_meta(META_COUNT, 0))
	var sinks := _sinks(root, bodies, covers)
	var count := 0
	for id: String in bodies:
		var mat := mats.get(id) as ShaderMaterial
		if mat == null:
			continue
		var s: PackedFloat32Array = sinks.get(id, PackedFloat32Array())
		var any := false
		for v in s:
			if v > 0.0:
				any = true
				count += 1
		# (set as they are: they are no part of the look's values GiantLook compares, so its next look is not made
		# to set everything again)
		if not any:
			mat.set_shader_parameter("cover_tex", _none())   # (every sampler holds a texture)
			mat.set_shader_parameter("cover_width", 0)
			continue
		mat.set_shader_parameter("cover_tex", _texture(s))
		mat.set_shader_parameter("cover_width", WIDTH)
		mat.set_shader_parameter("cover_max_m", MAX_M)
	root.set_meta(META_KEY, key)
	root.set_meta(META_COUNT, count)
	return count


## {body mesh id: PackedFloat32Array of each vertex's sink in metres} for the covering meshes `covers` (tests).
static func sinks_of(root: Node, index: Dictionary, covers: Array) -> Dictionary:
	var typed: Array[MeshInstance3D] = []
	for c: Variant in covers:
		typed.append(c as MeshInstance3D)
	return _sinks(root, bodies_of(root, index), typed)


## {body mesh id: each vertex's sink} (PackedFloat32Array, metres) or, `inner`, its PackedByteArray of 1 where the
## vertex is at least FADE_M inside a covering piece.
static func _sinks(root: Node, bodies: Dictionary, covers: Array[MeshInstance3D], inner := false) -> Dictionary:
	var out := {}
	if bodies.is_empty():
		return out
	var sk := GiantLook._skeleton_of(root)
	var body := _body(bodies, sk)
	var node_sink := PackedFloat32Array()
	node_sink.resize(int(body.nodes))
	for mi: MeshInstance3D in covers:
		var own: Dictionary = _piece(mi, body, sk)
		for n: int in own:
			var v: Vector2 = own[n]
			node_sink[n] = maxf(node_sink[n], v.y if inner else v.x)
	for id: String in bodies:
		var map: PackedInt32Array = body.maps[id]
		if inner:
			var b := PackedByteArray()
			b.resize(map.size())
			for v in map.size():
				b[v] = 1 if node_sink[map[v]] >= 1.0 else 0
			out[id] = b
			continue
		var s := PackedFloat32Array()
		s.resize(map.size())
		for v in map.size():
			s[v] = node_sink[map[v]]
		out[id] = s
	return out


static func inner_of(root: Node, index: Dictionary, covers: Array) -> Dictionary:
	var typed: Array[MeshInstance3D] = []
	for c: Variant in covers:
		typed.append(c as MeshInstance3D)
	return _sinks(root, bodies_of(root, index), typed, true)


## The body as one welded surface: its nodes' rest positions, normals and skin weights, each mesh's vertex -> node
## map, the edges between nodes with their lengths, and a TriangleMesh of it (its thickness).
static func _body(bodies: Dictionary, sk: Skeleton3D) -> Dictionary:
	var ids := PackedStringArray()
	for id: String in bodies:
		ids.append("%s:%d" % [id, (bodies[id] as MeshInstance3D).mesh.get_instance_id()])
	var key := ",".join(ids)
	if _bodies.has(key):
		return _bodies[key]
	var weld := {}
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var wb: Array = []   # node -> PackedInt32Array of skeleton bones
	var ww: Array = []   # node -> PackedFloat32Array of their weights
	var maps := {}
	var edges := {}   # Vector2i(a, b) a < b -> length
	var faces := PackedVector3Array()
	for id: String in bodies:
		var mi: MeshInstance3D = bodies[id]
		var xf := _rest_xform(mi, sk)
		var arr := mi.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var vw := _vertex_weights(arr, mi.skin, sk)
		var map := PackedInt32Array()
		map.resize(at.size())
		for v in at.size():
			var p := xf * at[v]
			var q := Vector3i((p / WELD_M).round())
			var n: int = weld.get(q, -1)
			if n < 0:
				n = pos.size()
				weld[q] = n
				pos.append(p)
				nrm.append((xf.basis * ns[v]).normalized())
				wb.append(vw[0][v])
				ww.append(vw[1][v])
			map[v] = n
		maps[id] = map
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		for t in range(0, idx.size() - 2, 3):
			for e in 3:
				var a := map[idx[t + e]]
				var b := map[idx[t + (e + 1) % 3]]
				faces.append(pos[a])
				if a != b:
					edges[Vector2i(mini(a, b), maxi(a, b))] = pos[a].distance_to(pos[b])
	var ea := PackedInt32Array()
	var eb := PackedInt32Array()
	var el := PackedFloat32Array()
	for e: Vector2i in edges:
		ea.append(e.x)
		eb.append(e.y)
		el.append(float(edges[e]))
	var tm := TriangleMesh.new()
	tm.create_from_faces(faces)
	var out := {"nodes": pos.size(), "pos": pos, "nrm": nrm, "wb": wb, "ww": ww, "maps": maps, "ea": ea, "eb": eb,
		"el": el, "tm": tm, "thick": {}}
	_bodies[key] = out
	return out


## A covering mesh's key: its rest mesh (the file's, before the build moves a copy: by its path, so a part let go and
## loaded again keeps its sinks) and where it hangs.
static func _piece_key(mi: MeshInstance3D) -> String:
	var base := _rest_mesh(mi)
	var id := "" if base == null else (base.resource_path if base.resource_path != "" else str(base.get_instance_id()))
	return "%s@%s" % [id, str(mi.transform.origin.snapped(Vector3.ONE * 0.001))]


static func _rest_mesh(mi: MeshInstance3D) -> Mesh:
	if mi.has_meta(GiantLook.PART_BASE):
		return mi.get_meta(GiantLook.PART_BASE) as Mesh
	return GiantLook.gear_base(mi)


## {welded body node: Vector2(sink in metres, the rim's ease: 1 at FADE_M or more inside)} of one covering mesh
## (see the class notes).
static func _piece(mi: MeshInstance3D, body: Dictionary, sk: Skeleton3D) -> Dictionary:
	var mesh := _rest_mesh(mi)
	if mesh == null or mesh.get_surface_count() == 0:
		return {}
	var key := "%s|%d" % [_piece_key(mi), int(body.nodes)]
	if _pieces.has(key):
		return _pieces[key]
	var xf := _rest_xform(mi, sk)
	var faces := PackedVector3Array()
	var corner_b: Array = []   # a face corner's skeleton bones and weights
	var corner_w: Array = []
	var box := AABB()
	var first := true
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var vw := _vertex_weights(arr, mi.skin, sk)
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(at.size())
			for i in at.size():
				idx[i] = i
		for t in range(0, idx.size() - 2, 3):
			for e in 3:
				var p := xf * at[idx[t + e]]
				faces.append(p)
				corner_b.append(vw[0][idx[t + e]])
				corner_w.append(vw[1][idx[t + e]])
				if first:
					box = AABB(p, Vector3.ZERO)
					first = false
				else:
					box = box.expand(p)
	var out := {}
	if faces.is_empty():
		_pieces[key] = out
		return out
	var tm := TriangleMesh.new()
	tm.create_from_faces(faces)
	var grown := box.grow(RAY_OUT_M + RAY_IN_M)
	var pos: PackedVector3Array = body.pos
	var nrm: PackedVector3Array = body.nrm
	var poses := _poses(sk)
	var want := {}   # node -> the sink it needs under the piece
	for n in pos.size():
		if not grown.has_point(pos[n]):
			continue
		var hit := tm.intersect_segment(pos[n] - nrm[n] * RAY_IN_M, pos[n] + nrm[n] * RAY_OUT_M)
		if hit.is_empty():
			continue
		var f := int(hit.get("face_index", -1)) * 3
		if f < 0 or f + 2 >= faces.size():
			continue
		var h: Vector3 = hit.position
		# the point met, skinned as the piece's face is there (its corners' weights by the point's barycentric share)
		var bary := Geometry3D.get_triangle_barycentric_coords(h, faces[f], faces[f + 1], faces[f + 2])
		var hw := {}
		var shared := false
		for c in 3:
			var cb: PackedInt32Array = corner_b[f + c]
			var cw: PackedFloat32Array = corner_w[f + c]
			for j in cb.size():
				hw[cb[j]] = float(hw.get(cb[j], 0.0)) + cw[j] * bary[c]
				shared = shared or (cw[j] >= MIN_WEIGHT and _has_bone(body.wb[n], body.ww[n], cb[j]))
		if not shared:
			continue
		var need := SINK_M + maxf(0.0, -(h - pos[n]).dot(nrm[n]))   # (the piece under the skin at rest: a tight fit)
		var slid := false
		for m: Array in poses:
			var v := _skin(m, body.wb[n], body.ww[n], pos[n])
			var nn := _skin_basis(m, body.wb[n], body.ww[n], nrm[n]).normalized()
			var hp := Vector3.ZERO
			for b: int in hw:
				hp += (m[b] as Transform3D) * h * float(hw[b])
			var off := hp - v
			var depth := off.dot(nn)
			if (off - nn * depth).length() > SLIDE_M or depth > RAY_OUT_M + SLIDE_M:
				slid = true
				break
			need = maxf(need, SINK_M - depth)
		if not slid:
			want[n] = need
	# the distance over the surface from the edge of what the piece covers, relaxed along the edges (beyond 2 FADE_M a
	# node sinks whole and how far does not matter)
	var dist := {}
	for n: int in want:
		dist[n] = INF
	var ea: PackedInt32Array = body.ea
	var eb: PackedInt32Array = body.eb
	var el: PackedFloat32Array = body.el
	var near := PackedInt32Array()   # the edges with a covered end
	for i in ea.size():
		if want.has(ea[i]) or want.has(eb[i]):
			near.append(i)
	var changed := true
	var rounds := 0
	while changed and rounds < 32:
		changed = false
		rounds += 1
		for i: int in near:
			var a := ea[i]
			var b := eb[i]
			var da: float = dist.get(a, 0.0)
			var db: float = dist.get(b, 0.0)
			if da + el[i] < minf(db, 2.0 * FADE_M):
				dist[b] = da + el[i]
				changed = true
			elif db + el[i] < minf(da, 2.0 * FADE_M):
				dist[a] = db + el[i]
				changed = true
	for n: int in want:
		var d: float = dist[n]
		var rim := 1.0 if is_inf(d) else smoothstep(0.0, FADE_M, d)
		if rim <= 0.0:
			continue
		# SINK_M at most within FADE_M of the rim, the rest of the pose's need only further in
		var need: float = want[n]
		var deep := 1.0 if is_inf(d) else smoothstep(FADE_M, 2.0 * FADE_M, d)
		var sink := minf(need, SINK_M) * rim + maxf(0.0, need - SINK_M) * deep
		out[n] = Vector2(minf(minf(MAX_M, sink), THICK_SHARE * _thickness(body, n)), rim)
	_pieces[key] = out
	return out


## `x` skinned by the matrices `m` with the bones `b` and weights `w`.
static func _skin(m: Array, b: PackedInt32Array, w: PackedFloat32Array, x: Vector3) -> Vector3:
	var out := Vector3.ZERO
	for j in b.size():
		out += (m[b[j]] as Transform3D) * x * w[j]
	return out


static func _skin_basis(m: Array, b: PackedInt32Array, w: PackedFloat32Array, x: Vector3) -> Vector3:
	var out := Vector3.ZERO
	for j in b.size():
		out += (m[b[j]] as Transform3D).basis * x * w[j]
	return out


static func _has_bone(b: PackedInt32Array, w: PackedFloat32Array, bone: int) -> bool:
	for j in b.size():
		if b[j] == bone and w[j] >= MIN_WEIGHT:
			return true
	return false


## The skinning matrix of every skeleton bone in each of POSES (the pose's global bone transform times the bone's
## inverse global rest), from the clips' tracks; the rest pose's own (identities) first.
static func _poses(sk: Skeleton3D) -> Array:
	if sk == null:
		return []
	var count := sk.get_bone_count()
	if _pose_mats.has(count):
		return _pose_mats[count]
	var out: Array = []
	var lib := SkinnedRig.clip_library()
	var inv_rest: Array[Transform3D] = []
	for b in count:
		inv_rest.append(sk.get_bone_global_rest(b).affine_inverse())
	for p: Array in POSES:
		if lib == null or not lib.has_animation(str(p[0])):
			continue
		var anim := lib.get_animation(str(p[0]))
		var t := minf(float(p[1]), anim.length)
		var pos: Array[Vector3] = []
		var rot: Array[Quaternion] = []
		var scl: Array[Vector3] = []
		for b in count:
			var r := sk.get_bone_rest(b)
			pos.append(r.origin)
			rot.append(r.basis.get_rotation_quaternion())
			scl.append(r.basis.get_scale())
		for tr in anim.get_track_count():
			var bone := sk.find_bone(str(anim.track_get_path(tr).get_concatenated_subnames()))
			if bone < 0:
				continue
			match anim.track_get_type(tr):
				Animation.TYPE_POSITION_3D:
					pos[bone] = anim.position_track_interpolate(tr, t)
				Animation.TYPE_ROTATION_3D:
					rot[bone] = anim.rotation_track_interpolate(tr, t)
				Animation.TYPE_SCALE_3D:
					scl[bone] = anim.scale_track_interpolate(tr, t)
		var glob: Array[Transform3D] = []
		glob.resize(count)
		var done := PackedByteArray()
		done.resize(count)
		var mats: Array = []
		mats.resize(count)
		for b in count:
			_global(sk, b, pos, rot, scl, glob, done)
			mats[b] = glob[b] * inv_rest[b]
		out.append(mats)
	_pose_mats[count] = out
	return out


static func _global(sk: Skeleton3D, b: int, pos: Array[Vector3], rot: Array[Quaternion], scl: Array[Vector3],
		glob: Array[Transform3D], done: PackedByteArray) -> Transform3D:
	if done[b] == 1:
		return glob[b]
	var local := Transform3D(Basis(rot[b]).scaled(scl[b]), pos[b])
	var parent := sk.get_bone_parent(b)
	glob[b] = (_global(sk, parent, pos, rot, scl, glob, done) * local) if parent >= 0 else local
	done[b] = 1
	return glob[b]


## The body's thickness at node `n` along its normal, inwards (MAX_M / THICK_SHARE where the line meets nothing).
static func _thickness(body: Dictionary, n: int) -> float:
	var known: Dictionary = body.thick
	if known.has(n):
		return known[n]
	var p: Vector3 = (body.pos as PackedVector3Array)[n]
	var nr: Vector3 = (body.nrm as PackedVector3Array)[n]
	var far := MAX_M / THICK_SHARE
	var hit := (body.tm as TriangleMesh).intersect_segment(p - nr * 0.002, p - nr * far)
	var t := far if hit.is_empty() else p.distance_to(hit.position as Vector3)
	known[n] = t
	return t


## Each vertex's skeleton bones and their weights ([Array of PackedInt32Array, Array of PackedFloat32Array]; the
## weights above zero), through the mesh's skin.
static func _vertex_weights(arr: Array, skin: Skin, sk: Skeleton3D) -> Array:
	var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: Array = []
	var weights: Array = []
	bones.resize(at.size())
	weights.resize(at.size())
	var bi: Variant = arr[Mesh.ARRAY_BONES]
	var bw: Variant = arr[Mesh.ARRAY_WEIGHTS]
	if bi == null or bw == null or (bi as PackedInt32Array).is_empty():
		for v in at.size():
			bones[v] = PackedInt32Array()
			weights[v] = PackedFloat32Array()
		return [bones, weights]
	var ids: PackedInt32Array = bi
	var ws: PackedFloat32Array = bw
	var per := ids.size() / maxi(1, at.size())
	var to_bone := PackedInt32Array()
	if skin != null:
		to_bone.resize(skin.get_bind_count())
		for i in skin.get_bind_count():
			var name := skin.get_bind_name(i)
			to_bone[i] = sk.find_bone(name) if name != &"" and sk != null else skin.get_bind_bone(i)
	for v in at.size():
		var ob := PackedInt32Array()
		var ow := PackedFloat32Array()
		var total := 0.0
		for j in per:
			var w := ws[v * per + j]
			if w > 0.0:
				var b := ids[v * per + j]
				ob.append(to_bone[b] if b < to_bone.size() else b)
				ow.append(w)
				total += w
		if total > 0.0:
			for j in ow.size():
				ow[j] /= total
		bones[v] = ob
		weights[v] = ow
	return [bones, weights]


## The mesh node's place in its skeleton's space (the rest pose all the meshes were made in).
static func _rest_xform(mi: MeshInstance3D, sk: Skeleton3D) -> Transform3D:
	if sk == null or not mi.is_inside_tree() or not sk.is_inside_tree():
		return mi.transform
	return sk.global_transform.affine_inverse() * mi.global_transform


## One black texel: the cover texture of a body mesh nothing sinks on.
static func _none() -> ImageTexture:
	if _empty == null:
		_empty = ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_R8))
	return _empty


## The sinks as a texture of WIDTH texels a row, a vertex a texel (R: the sink over MAX_M).
static func _texture(s: PackedFloat32Array) -> ImageTexture:
	var rows := maxi(1, ceili(float(s.size()) / WIDTH))
	var bytes := PackedByteArray()
	bytes.resize(WIDTH * rows)
	for v in s.size():
		bytes[v] = clampi(roundi(s[v] / MAX_M * 255.0), 0, 255)
	return ImageTexture.create_from_image(Image.create_from_data(WIDTH, rows, false, Image.FORMAT_R8, bytes))
