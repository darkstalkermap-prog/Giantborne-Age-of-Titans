class_name RockKit
extends RefCounted
## E5: rock and small works made at load (no file): faceted crags with strata and ledges, frost-split boulders, rough
## standing stones, dry-stone blocks and dead trees - each face flat-shaded so the stone reads as broken, not
## moulded. The vertex colour is the stone's sRGB colour and, in its alpha, 1 - weather (the frost stone material,
## assets/world/shared/mat_frost_stone.tres: snow on what faces up, lichen, grime run down the faces). Built in the
## frame it is given (usually the world's). Presentation only.

var _verts := PackedVector3Array()
var _norms := PackedVector3Array()
var _cols := PackedColorArray()
var _rng := RandomNumberGenerator.new()
## The middle of the shape being made: a face is turned to look away from it.
var _centre := Vector3.ZERO


func _init(seed := 1) -> void:
	_rng.seed = seed


func rng() -> RandomNumberGenerator:
	return _rng


func triangles() -> int:
	return _verts.size() / 3


func is_empty() -> bool:
	return _verts.is_empty()


func mesh() -> ArrayMesh:
	if _verts.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _verts
	arr[Mesh.ARRAY_NORMAL] = _norms
	arr[Mesh.ARRAY_COLOR] = _cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## One flat face (counter-clockwise seen from outside: Godot's front faces are clockwise, so the order is flipped).
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, col_b := Color(0, 0, 0, -1.0), col_c := Color(0, 0, 0, -1.0)) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - _centre) < 0.0:
		n = -n
		var t := b
		b = c
		c = t
		var tc: Color = col_b
		col_b = col_c
		col_c = tc
	_verts.append_array(PackedVector3Array([a, c, b]))
	_norms.append_array(PackedVector3Array([n, n, n]))
	_cols.append(col)
	_cols.append(col_c if col_c.a >= 0.0 else col)
	_cols.append(col_b if col_b.a >= 0.0 else col)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri(a, b, c, col)
	tri(a, c, d, col)


## A crag: a column of broken rock `height` tall on `base`, about `radius` round, leaning by `lean` (m over its height,
## horizontal), its sides stepped in strata (a band a few metres tall stands out or in: ledges that catch the snow),
## its top a sloped broken cap. Darker toward its foot (the shade of the ground about it), its bands lighter and
## darker. `sides` facets round.
func crag(base: Vector3, height: float, radius: Vector3, col: Color, lean := Vector3.ZERO, sides := 7, weather := 0.85,
		taper := 0.55) -> void:
	var rings: Array = []
	var phase := _rng.randf() * TAU
	_centre = base + lean * 0.5 + Vector3(0, height * 0.45, 0)
	var y := 0.0
	var bands: Array[float] = [0.0]
	while y < height:
		y += _rng.randf_range(height * 0.08, height * 0.2)
		bands.append(minf(y, height))
	var radii: Array[float] = []
	for k in sides:
		radii.append(_rng.randf_range(0.72, 1.18))
	var wander := Vector3.ZERO
	for i in bands.size():
		var f := bands[i] / height
		if i > 0:
			wander += Vector3(_rng.randf_range(-1.0, 1.0) * radius.x, 0, _rng.randf_range(-1.0, 1.0) * radius.z) * 0.12
			for k in sides:
				radii[k] = clampf(radii[k] + _rng.randf_range(-0.16, 0.16), 0.55, 1.35)
		var c := base + lean * f + Vector3(0, bands[i], 0) + wander * f
		var flare := 1.0 + 0.3 * (1.0 - smoothstep(0.0, 0.25, f))
		var shrink := lerpf(1.0, taper, f) * _rng.randf_range(0.9, 1.08) * flare
		var ring: Array[Vector3] = []
		for k in sides:
			var a := phase + TAU * float(k) / float(sides) + _rng.randf_range(-0.12, 0.12)
			var r := radii[k] * shrink * _rng.randf_range(0.88, 1.12)
			ring.append(c + Vector3(cos(a) * radius.x * r, _rng.randf_range(-0.04, 0.04) * height * (0.0 if i == 0 else 1.0),
				sin(a) * radius.z * r))
		rings.append(ring)
		# a ledge: the next band steps in (its top a shelf)
		if i > 0 and i < bands.size() - 1 and _rng.randf() < 0.22:
			var inset: Array[Vector3] = []
			for p: Vector3 in ring:
				inset.append(c + (p - c) * _rng.randf_range(0.86, 0.95) + Vector3(0, height * 0.01, 0))
			rings.append(inset)
	for i in rings.size() - 1:
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var f := float(i) / float(rings.size() - 1)
		var shade := lerpf(0.62, 1.0, smoothstep(0.0, 0.45, f)) * _rng.randf_range(0.86, 1.1)
		var bc := Color(col.r * shade, col.g * shade, col.b * shade, 1.0 - weather)
		for k in sides:
			var k1 := (k + 1) % sides
			var fc := bc.lightened(_rng.randf_range(-0.04, 0.05))
			quad(r0[k], r0[k1], r1[k1], r1[k], fc)
	# the top: a broken slope of facets to a high point off the middle
	var top: Array = rings[rings.size() - 1]
	var tc := Vector3.ZERO
	for p: Vector3 in top:
		tc += p
	tc /= float(top.size())
	tc += Vector3(_rng.randf_range(-0.45, 0.45) * radius.x, height * _rng.randf_range(0.01, 0.07), _rng.randf_range(-0.45, 0.45) * radius.z)
	var cc := Color(col.r, col.g, col.b, 1.0 - weather)
	for k in sides:
		tri(top[k], top[(k + 1) % sides], tc, cc)


## A frost-split boulder about `size` (its half-extents), sat with its belly a little in the ground at `at`.
func boulder(at: Vector3, size: Vector3, col: Color, weather := 0.7, rows := 3, cols := 6) -> void:
	var yaw := _rng.randf() * TAU
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _rng.randf_range(-0.2, 0.2))
	var pts: Array = []
	for i in rows + 1:
		var th := PI * float(i) / float(rows)
		var row: Array[Vector3] = []
		for j in cols:
			var ph := TAU * (float(j) + (0.5 if i % 2 == 1 else 0.0)) / float(cols)
			var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var w := _rng.randf_range(0.8, 1.15)
			row.append(at + b * (n * size * w) + Vector3(0, size.y * 0.55, 0))
		pts.append(row)
	_centre = at + Vector3(0, size.y * 0.55, 0)
	var c := Color(col.r, col.g, col.b, 1.0 - weather)
	for i in rows:
		var a0: Array = pts[i]
		var a1: Array = pts[i + 1]
		for j in cols:
			var j1 := (j + 1) % cols
			var fc := c.darkened(_rng.randf_range(0.0, 0.12)) if i < rows - 1 else c.darkened(0.25)
			if i == 0:
				tri(a0[j], a1[j1], a1[j], fc)
			elif i == rows - 1:
				tri(a0[j], a0[j1], a1[j], fc)
			else:
				quad(a0[j], a0[j1], a1[j1], a1[j], fc)


## A rough box: `half` its half-extents in `basis`, centred at `c`, each corner nudged by up to `jag` of its size.
func block(c: Vector3, half: Vector3, basis: Basis, col: Color, weather := 0.6, jag := 0.12) -> void:
	var p: Array[Vector3] = []
	for k in 8:
		var s := Vector3(1.0 if k & 1 else -1.0, 1.0 if k & 2 else -1.0, 1.0 if k & 4 else -1.0)
		var j := Vector3(_rng.randf_range(-jag, jag), _rng.randf_range(-jag, jag), _rng.randf_range(-jag, jag))
		p.append(c + basis * ((s + j) * half))
	_centre = c
	var cc := Color(col.r, col.g, col.b, 1.0 - weather)
	var top := cc.lightened(0.04)
	var side := cc.darkened(0.06)
	quad(p[2], p[6], p[7], p[3], top)       # +y
	quad(p[0], p[1], p[5], p[4], side.darkened(0.2))   # -y
	quad(p[1], p[3], p[7], p[5], side)      # +x
	quad(p[0], p[4], p[6], p[2], side)      # -x
	quad(p[4], p[5], p[7], p[6], cc)        # +z
	quad(p[0], p[2], p[3], p[1], cc)        # -z


## A standing stone: rough, a little tapered and leaning, `height` tall, its foot sunk at `base`.
func standing_stone(base: Vector3, height: float, width: float, col: Color, weather := 0.75) -> void:
	var yaw := _rng.randf() * TAU
	var tilt := Vector3(_rng.randf_range(-0.08, 0.08), 0, _rng.randf_range(-0.08, 0.08))
	var b := Basis(Vector3.UP, yaw)
	var levels := 3
	var rings: Array = []
	for i in levels + 1:
		var f := float(i) / float(levels)
		var w := width * lerpf(1.0, 0.7, f) * _rng.randf_range(0.92, 1.05)
		var d := width * 0.55 * lerpf(1.0, 0.75, f)
		var c := base + Vector3(0, height * f - 0.4, 0) + tilt * height * f
		var ring: Array[Vector3] = []
		for k in 5:
			var a := TAU * float(k) / 5.0 + 0.3
			ring.append(c + b * Vector3(cos(a) * w * 0.5 * _rng.randf_range(0.85, 1.1), 0, sin(a) * d * 0.5))
		rings.append(ring)
	_centre = base + Vector3(0, height * 0.45, 0)
	var cc := Color(col.r, col.g, col.b, 1.0 - weather)
	for i in levels:
		for k in 5:
			quad(rings[i][k], rings[i][(k + 1) % 5], rings[i + 1][(k + 1) % 5], rings[i + 1][k], cc.darkened(_rng.randf_range(0.0, 0.1)))
	var top: Array = rings[levels]
	var tc: Vector3 = (top[0] + top[2]) * 0.5 + Vector3(0, width * 0.25, 0)
	for k in 5:
		tri(top[k], top[(k + 1) % 5], tc, cc)


## A wind-killed tree: a twisted trunk of a few drums and some bare limbs, `height` tall.
func dead_tree(base: Vector3, height: float, col := Color(0.34, 0.31, 0.28), weather := 0.55) -> void:
	var at := base + Vector3(0, -0.4, 0)
	var dir := Vector3(_rng.randf_range(-0.15, 0.15), 1.0, _rng.randf_range(-0.15, 0.15)).normalized()
	var r := height * 0.055
	var segs := 4
	for k in segs:
		var seg := height / float(segs)
		var to := at + dir * seg
		_limb(at, to, r, r * 0.75, col, weather)
		if k >= 1:
			for b in _rng.randi_range(1, 2):
				var a := _rng.randf() * TAU
				var out := (Vector3(cos(a), _rng.randf_range(0.5, 1.1), sin(a))).normalized()
				var bl := height * _rng.randf_range(0.18, 0.32) * (1.2 - float(k) * 0.15)
				var mid := at + dir * seg * 0.6
				_limb(mid, mid + out * bl, r * 0.5, r * 0.12, col, weather)
		at = to
		dir = (dir + Vector3(_rng.randf_range(-0.3, 0.3), 0.1, _rng.randf_range(-0.3, 0.3))).normalized()
		r *= 0.75


func _limb(a: Vector3, b: Vector3, ra: float, rb: float, col: Color, weather := 0.55) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	var n := 5
	_centre = (a + b) * 0.5
	var cc := Color(col.r, col.g, col.b, 1.0 - weather)
	for k in n:
		var a0 := TAU * float(k) / float(n)
		var a1 := TAU * float(k + 1) / float(n)
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		quad(a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb, cc.darkened(0.05 * float(k % 2)))
