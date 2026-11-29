class_name WorldbreakerBody
extends RefCounted
## F1: the Worldbreaker's rock and iron made at load (no file: plain numbers, the same mesh every time). F1 built his
## whole body here (lofted sections); F3 (decision F3-1) replaced the body with a modelled one
## (assets/creatures/worldbreaker.glb), and this builder now makes what is still his code's: the crystals of his heart
## and the rock of its hollow (WorldbreakerModel), the last chain's links and his boulders (WorldbreakerRig). Built in
## model space (the Stormcaller's frame: 34 m, facing +Z, his left +X): faceted crags (`crag`: a convex block cut by
## planes, flat-shaded) and iron links, either skinned to one bone or built bare to ride a BoneAttachment3D.
##
## The vertex colour (worldbreaker_skin.gdshader): r = rock (0 the hide, 1 a crag), g = iron, b = the piece's own
## tone, a = how open the surface is (1 in the open, low in a crease: the shader darkens it). UV and UV2 carry the
## vertex's rest position (x, y | z, -), so the stone's grain is fixed to him, not to the world, however he moves.

var skinned := true
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _b := PackedInt32Array()
var _w := PackedFloat32Array()
var _i := PackedInt32Array()
## Bone name -> its bind index in the model's Skin (set by WorldbreakerModel).
var bind_of := {}


func _init(p_skinned := true, p_bind_of := {}) -> void:
	skinned = p_skinned
	bind_of = p_bind_of


func _weights(w: Dictionary) -> Array:
	var bi := [0, 0, 0, 0]
	var ww := [0.0, 0.0, 0.0, 0.0]
	if not skinned:
		return [bi, ww]
	var k := 0
	var total := 0.0
	for bone: String in w:
		if k < 4 and bind_of.has(bone) and float(w[bone]) > 0.0:
			bi[k] = int(bind_of[bone])
			ww[k] = float(w[bone])
			total += ww[k]
			k += 1
	if total <= 0.0:
		ww[0] = 1.0
	else:
		for q in 4:
			ww[q] = float(ww[q]) / total
	return [bi, ww]


func _vert(p: Vector3, n: Vector3, col: Color, w: Array) -> int:
	_v.append(p)
	_n.append(n)
	_c.append(col)
	_uv.append(Vector2(p.x, p.y))
	_uv2.append(Vector2(p.z, 0.0))
	if skinned:
		for q in 4:
			_b.append(int((w[0] as Array)[q]))
			_w.append(float((w[1] as Array)[q]))
	return _v.size() - 1


## A faceted crag: a convex block cut by `facets` planes round `centre` within the ellipsoid of `basis` (its columns
## the half-axes), flat-shaded; `seed` picks the cuts. Skinned to `w` (or bare). `rockness` its colour's r.
func crag(centre: Vector3, basis: Basis, seed_value: int, w := {}, tone := 0.5, facets := 14, rockness := 1.0,
		ao := 1.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var planes: Array = []
	for f in facets:
		var n := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		if n.length() < 0.2:
			n = Vector3.UP
		planes.append([n.normalized(), rng.randf_range(0.72, 0.98)])
	var rows := 9
	var cols := 12
	var pts: Array = []
	for i in rows + 1:
		var v := PI * float(i) / float(rows)
		var row: Array[Vector3] = []
		for k in cols:
			var u := TAU * float(k) / float(cols) + (0.5 if i % 2 == 1 else 0.0) * TAU / float(cols)
			var d := Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u))
			var t := 1.0
			for pl: Array in planes:
				var dn := (pl[0] as Vector3).dot(d)
				if dn > 1e-3:
					t = minf(t, float(pl[1]) / dn)
			row.append(centre + basis * (d * t))
		pts.append(row)
	var wts := _weights(w)
	for i in rows:
		for k in cols:
			var a: Vector3 = pts[i][k]
			var b: Vector3 = pts[i][(k + 1) % cols]
			var c: Vector3 = pts[i + 1][(k + 1) % cols]
			var d: Vector3 = pts[i + 1][k]
			_flat(a, d, c, centre, tone, rockness, ao, wts)
			_flat(a, c, b, centre, tone, rockness, ao, wts)


func _flat(a: Vector3, b: Vector3, c: Vector3, centre: Vector3, tone: float, rock: float, ao: float, wts: Array) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 1e-7:
		return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - centre) < 0.0:
		n = -n
		var t := b
		b = c
		c = t
	var col := Color(rock, 0.0, tone, ao)
	var i0 := _vert(a, n, col, wts)
	var i1 := _vert(b, n, col, wts)
	var i2 := _vert(c, n, col, wts)
	_i.append_array(PackedInt32Array([i0, i1, i2]))


func _tri_out(a: int, b: int, c: int, want: Vector3) -> void:
	var n := (_v[b] - _v[a]).cross(_v[c] - _v[a])
	if n.dot(want) < 0.0:
		_i.append_array(PackedInt32Array([a, c, b]))
	else:
		_i.append_array(PackedInt32Array([a, b, c]))


## One link: an elongated ring in the plane of `dir` and `side`, centred at `at`.
func link_at(at: Vector3, dir: Vector3, side: Vector3, length: float, bar: float, w := {}, tone := 0.35) -> void:
	var axis := dir.cross(side).normalized()
	var segs := 14
	var sides := 6
	var base := _v.size()
	var wts := _weights(w)
	var half_l := length * 0.5 - bar
	var half_w := length * 0.28
	for s in segs:
		var a := TAU * float(s) / float(segs)
		var out := (dir * cos(a) * half_l + side * sin(a) * half_w)
		var o := out.normalized()
		var mid := at + out
		for k in sides:
			var b := TAU * float(k) / float(sides)
			var nn := (o * cos(b) + axis * sin(b)).normalized()
			_vert(mid + nn * bar, nn, Color(0.0, 1.0, tone, 1.0), wts)
	for s in segs:
		for k in sides:
			var a := base + s * sides + k
			var b := base + s * sides + (k + 1) % sides
			var c := base + ((s + 1) % segs) * sides + (k + 1) % sides
			var d := base + ((s + 1) % segs) * sides + k
			_tri_out(a, b, c, _n[a])
			_tri_out(a, c, d, _n[a])


static func _along(points: PackedVector3Array, s: float) -> Vector3:
	var acc := 0.0
	for i in points.size() - 1:
		var seg := points[i].distance_to(points[i + 1])
		if acc + seg >= s or i == points.size() - 2:
			return points[i].lerp(points[i + 1], clampf((s - acc) / maxf(seg, 1e-5), 0.0, 1.0))
		acc += seg
	return points[points.size() - 1]


func is_empty() -> bool:
	return _i.is_empty()


func triangles() -> int:
	return _i.size() / 3


func mesh() -> ArrayMesh:
	if _i.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_TEX_UV2] = _uv2
	if skinned:
		arr[Mesh.ARRAY_BONES] = _b
		arr[Mesh.ARRAY_WEIGHTS] = _w
	arr[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
