class_name WorldbreakerBody
extends RefCounted
## F1: the Worldbreaker's body, made when his model is (no file: plain numbers, the same mesh every time) - the
## first titan, chained under the mountains since before the first kings, his hide gone to weathered stone and the
## rock grown over him in crags. Built in model space (the Stormcaller's frame: 34 m, facing +Z, his left +X) and
## carried by the same 23 bones (WorldbreakerModel).
##
## Two kinds of surface:
##   * the hide: closed tubes lofted from sections (`ring`: an ellipse round a centre, its radius bent by bumps at
##     given angles - a muscle, a groove, a brow), each section skinned to the bones it lies between, so a knee or an
##     elbow bends the hide instead of breaking it; capped where a tube ends in the open;
##   * the rock and the iron: faceted crags (`crag`: a convex block cut by planes, flat-shaded) and iron rings and
##     links, either skinned to one bone (dressing that never comes off) or built bare to ride a BoneAttachment3D (a
##     plate that breaks and falls).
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


## A section: {c, x, z, rx, rz, w: {bone: weight}, bumps: [[angle, height m, width rad], ...], tone, ao}. Angles run
## from x (0) toward z (PI/2).
static func ring(c: Vector3, x: Vector3, z: Vector3, rx: float, rz: float, w := {}, bumps := [], tone := 0.5,
		ao := 1.0) -> Dictionary:
	return {"c": c, "x": x.normalized(), "z": z.normalized(), "rx": rx, "rz": rz, "w": w, "bumps": bumps, "tone": tone,
		"ao": ao}


static func bump_at(bumps: Array, a: float) -> float:
	var h := 0.0
	for b: Array in bumps:
		var d := wrapf(a - float(b[0]), -PI, PI)
		var wd := maxf(float(b[2]), 1e-3)
		h += float(b[1]) * exp(-(d / wd) * (d / wd))
	return h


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


## A closed tube through `rings`, `cols` points round each; `cap0` / `cap1` close its first / last end with a dome.
func tube(rings: Array, cols := 28, cap0 := false, cap1 := false) -> void:
	var grid: Array = []
	for r: Dictionary in rings:
		var row: Array[Vector3] = []
		for k in cols:
			var a := TAU * float(k) / float(cols)
			var dir: Vector3 = (r.x as Vector3) * cos(a) * float(r.rx) + (r.z as Vector3) * sin(a) * float(r.rz)
			var len := dir.length()
			var h := bump_at(r.bumps, a)
			row.append((r.c as Vector3) + dir * ((len + h) / maxf(len, 1e-4)))
		grid.append(row)
	var rows := grid.size()
	var base := _v.size()
	for i in rows:
		var r: Dictionary = rings[i]
		var w := _weights(r.w)
		for k in cols:
			var ip := mini(i + 1, rows - 1)
			var im := maxi(i - 1, 0)
			var du: Vector3 = (grid[ip] as Array)[k] - (grid[im] as Array)[k]
			var dv: Vector3 = (grid[i] as Array)[(k + 1) % cols] - (grid[i] as Array)[(k - 1 + cols) % cols]
			var n := dv.cross(du).normalized()
			var p: Vector3 = (grid[i] as Array)[k]
			if n.dot(p - (r.c as Vector3)) < 0.0:
				n = -n
			_vert(p, n, Color(0.0, 0.0, float(r.tone), float(r.ao)), w)
	for i in rows - 1:
		for k in cols:
			var a := base + i * cols + k
			var b := base + i * cols + (k + 1) % cols
			var c := base + (i + 1) * cols + (k + 1) % cols
			var d := base + (i + 1) * cols + k
			_tri_out(a, d, c, (grid[i] as Array)[k] - (rings[i].c as Vector3))
			_tri_out(a, c, b, (grid[i] as Array)[k] - (rings[i].c as Vector3))
	if cap0:
		_cap(rings[0], grid[0], base, cols, -1.0, rings[1].c)
	if cap1:
		_cap(rings[rows - 1], grid[rows - 1], base + (rows - 1) * cols, cols, 1.0, rings[rows - 2].c)


func _cap(r: Dictionary, row: Array, first: int, cols: int, _side: float, inner: Vector3) -> void:
	var c: Vector3 = r.c
	var out := (c - inner).normalized()
	var reach := minf(float(r.rx), float(r.rz)) * 0.45
	var tip := _vert(c + out * reach, out, Color(0.0, 0.0, float(r.tone), float(r.ao)), _weights(r.w))
	for k in cols:
		var a := first + k
		var b := first + (k + 1) % cols
		_tri_out(a, b, tip, out)


## A triangle wound so its face points along `want`.
func _tri_out(a: int, b: int, c: int, want: Vector3) -> void:
	var n := (_v[b] - _v[a]).cross(_v[c] - _v[a])
	if n.dot(want) < 0.0:
		_i.append_array(PackedInt32Array([a, c, b]))
	else:
		_i.append_array(PackedInt32Array([a, b, c]))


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


## An iron ring (a torus) round `axis` through `centre`: `radius` to the bar's middle, the bar `bar` thick (half),
## its section squashed to `flat` along the axis (a band of hammered iron, not a wire).
func iron_ring(centre: Vector3, axis: Vector3, radius: float, bar: float, w := {}, segs := 24, flat := 1.0,
		tone := 0.4) -> void:
	axis = axis.normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u).normalized()
	var sides := 8
	var base := _v.size()
	var wts := _weights(w)
	for s in segs:
		var a := TAU * float(s) / float(segs)
		var out := u * cos(a) + v * sin(a)
		var mid := centre + out * radius
		for k in sides:
			var b := TAU * float(k) / float(sides)
			var n := (out * cos(b) + axis * sin(b) / maxf(flat, 0.2)).normalized()
			var p := mid + out * cos(b) * bar + axis * sin(b) * bar * flat
			_vert(p, n, Color(0.0, 1.0, tone, 1.0), wts)
	for s in segs:
		for k in sides:
			var a := base + s * sides + k
			var b := base + s * sides + (k + 1) % sides
			var c := base + ((s + 1) % segs) * sides + (k + 1) % sides
			var d := base + ((s + 1) % segs) * sides + k
			var want := _n[a]
			_tri_out(a, b, c, want)
			_tri_out(a, c, d, want)


## A run of chain links from `points[0]` along the polyline, each link `link` long (two links a pair: one flat, one
## turned), `bar` its iron's half thickness.
func chain(points: PackedVector3Array, link: float, bar: float, w := {}, tone := 0.35) -> void:
	if points.size() < 2:
		return
	var total := 0.0
	for i in points.size() - 1:
		total += points[i].distance_to(points[i + 1])
	var n := maxi(1, int(total / (link * 0.78)))
	for j in n:
		var s := (float(j) + 0.5) / float(n) * total
		var at := _along(points, s)
		var ahead := _along(points, minf(s + 0.1, total)) - _along(points, maxf(s - 0.1, 0.0))
		var dir := ahead.normalized() if ahead.length() > 1e-4 else Vector3.UP
		var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
		if j % 2 == 1:
			side = dir.cross(side).normalized()
		link_at(at, dir, side, link, bar, w, tone)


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
