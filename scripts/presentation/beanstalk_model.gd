class_name BeanstalkModel
extends RefCounted
## J1 (docs/systems/J1.md): the beanstalk's meshes, built here in code (no outside model): a braid of vine strands
## twisting round a gently wandering axis, its root flare, trifoliate leaves on short stalks in a spiral up it, curling
## tendrils and hanging pods - and for each stage a far LOD (an eight-sided tube and crossed leaf-mass cards: the
## impostor that keeps it a landmark across the map). Everything is seeded (SEED), so a stage builds the same mesh
## every time; meshes are cached per stage.
##
## Surfaces: near() has two, 0 the vine (part 0 of assets/shaders/beanstalk.gdshader: UV round x along, COLOR.b the
## height fraction) and 1 the leaves and pods (part 1: UV in leaf space, COLOR.r flutter, COLOR.g tint, COLOR.a 1 a
## leaf, 0 a pod); far() has two, the tube (part 0) and the cards (part 2). stump() is the felled ending's stump
## (part 0; its cut face COLOR.a 0).
##
## The stalk stands on its local origin and rises along +y; heights and girths are JackStory's STAGE_HEIGHT_M and
## STAGE_GIRTH_M.

const SEED := 4111
const SHADER := "res://assets/shaders/beanstalk.gdshader"
const BARK := "res://assets/scans/bark.png"
## Sides of a strand's ring (near) and of the far tube.
const SIDES := 10
const FAR_SIDES := 8

static var _near_cache := {}
static var _far_cache := {}
static var _stump: ArrayMesh = null
static var _materials := {}


## Builds or returns the near mesh of `stage` (1-9; null for 0).
static func near(stage: int) -> ArrayMesh:
	if stage <= 0:
		return null
	if not _near_cache.has(stage):
		_near_cache[stage] = _build_near(stage)
	return _near_cache[stage]


## The far LOD of `stage` (null below stage 3: a sapling is not seen from afar).
static func far(stage: int) -> ArrayMesh:
	if stage < 3:
		return null
	if not _far_cache.has(stage):
		_far_cache[stage] = _build_far(stage)
	return _far_cache[stage]


static func height(stage: int) -> float:
	return float(JackStory.STAGE_HEIGHT_M[clampi(stage, 0, 9)])


static func girth(stage: int) -> float:
	return float(JackStory.STAGE_GIRTH_M[clampi(stage, 0, 9)])


## A fresh material of `part` (each site keeps its own, so its stalk's uniforms - height, frost, storm - are its own).
static func material(part: int, stalk_height: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER) as Shader
	m.set_shader_parameter("part", part)
	m.set_shader_parameter("stalk_height", stalk_height)
	if part == 0:
		m.set_shader_parameter("bark_tex", load(BARK))
	return m


## The vine's axis at height y of a stalk H tall: a slow wander that the foot does not share, and a hook at the tip.
static func axis(y: float, h: float) -> Vector3:
	var f := clampf(y / maxf(h, 0.01), 0.0, 1.0)
	var amp := minf(h * 0.035, 7.0) * pow(f, 0.8)
	var x := amp * (sin(y * 0.021 + 0.7) + 0.45 * sin(y * 0.057 + 2.1))
	var z := amp * (cos(y * 0.017 + 0.3) * 0.8 + 0.4 * sin(y * 0.049 + 4.0))
	# the young tip nods over
	var hook := smoothstep(0.9, 1.0, f) * minf(h * 0.04, 4.0)
	return Vector3(x + hook, y - hook * 0.3, z)


## A leaflet's length at `stage` (m): big, broad leaves - a fifth of a sapling, eighteen metres on the full stalk.
static func leaf_length(stage: int) -> float:
	if stage <= 1:
		return 0.24
	return clampf(0.25 + girth(stage) * 1.5 + height(stage) * 0.025, 0.3, 18.0)


## The braid's diameter at height y (the foot's girth G, tapering to a tip).
static func girth_at(y: float, h: float, g: float) -> float:
	var f := clampf(y / maxf(h, 0.01), 0.0, 1.0)
	return g * maxf(1.0 - 0.8 * pow(f, 1.25), 0.06) * (1.0 + 0.35 * smoothstep(0.04, 0.0, f))


# --------------------------------------------------------------------------- mesh building

class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()

	func add(p: Vector3, nn: Vector3, t: Vector2, col: Color) -> int:
		v.append(p)
		n.append(nn)
		uv.append(t)
		c.append(col)
		return v.size() - 1

	func tri(a: int, b: int, d: int) -> void:
		idx.append(a)
		idx.append(b)
		idx.append(d)

	func commit(mesh: ArrayMesh, mat: Material) -> void:
		if v.is_empty():
			return
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


## A tube through `pts` with radii `radii`: `sides` round, u wrapping `u_wraps` times, v = distance / v_tile, COLOR.b
## the height fraction of each ring (`h` the stalk's height), COLOR.r 0.
static func _tube(b: Buf, pts: PackedVector3Array, radii: PackedFloat32Array, sides: int, u_wraps: float,
		v_tile: float, h: float, cap_end := true) -> void:
	var count := pts.size()
	if count < 2:
		return
	var t0 := (pts[1] - pts[0]).normalized()
	var ref := Vector3.RIGHT if absf(t0.dot(Vector3.UP)) > 0.9 else Vector3.UP
	var nrm := t0.cross(ref).normalized()
	var dist := 0.0
	var base := b.v.size()
	for i in count:
		var t: Vector3
		if i == 0:
			t = pts[1] - pts[0]
		elif i == count - 1:
			t = pts[i] - pts[i - 1]
		else:
			t = pts[i + 1] - pts[i - 1]
		t = t.normalized()
		# parallel transport of the frame
		nrm = (nrm - t * nrm.dot(t)).normalized()
		var bin := t.cross(nrm)
		if i > 0:
			dist += pts[i].distance_to(pts[i - 1])
		var hf := clampf(pts[i].y / maxf(h, 0.01), 0.0, 1.0)
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var d := nrm * cos(a) + bin * sin(a)
			b.add(pts[i] + d * radii[i], d, Vector2(float(s) / float(sides) * u_wraps, dist / v_tile), Color(0, 0, hf, 1))
	for i in count - 1:
		for s in sides:
			var a := base + i * (sides + 1) + s
			var d := a + sides + 1
			b.tri(a, d, a + 1)
			b.tri(a + 1, d, d + 1)
	if cap_end and radii[count - 1] > 0.0:
		var tip := b.add(pts[count - 1] + (pts[count - 1] - pts[count - 2]).normalized() * radii[count - 1] * 0.8,
			(pts[count - 1] - pts[count - 2]).normalized(), Vector2(0.5, dist / v_tile),
			Color(0, 0, clampf(pts[count - 1].y / maxf(h, 0.01), 0.0, 1.0), 1))
		var last := base + (count - 1) * (sides + 1)
		for s in sides:
			b.tri(last + s, tip, last + s + 1)


## One leaflet: `len_m` long from `at` along `dir`, its face toward `up`, drooping, cupped, pointed - UV u across
## (-1..1), v base to tip; COLOR.r flutter, COLOR.g tint.
static func _leaflet(b: Buf, at: Vector3, dir: Vector3, up: Vector3, len_m: float, tint: float, h: float,
		droop: float) -> void:
	var side := dir.cross(up).normalized()
	var face := side.cross(dir).normalized()
	const NU := 5
	const NV := 7
	var base := b.v.size()
	var hf := clampf(at.y / maxf(h, 0.01), 0.0, 1.0)
	for j in NV:
		var v := float(j) / float(NV - 1)
		# ovate with a drawn-out point
		var w := len_m * 0.36 * pow(sin(PI * pow(v, 0.72)), 0.9) * (1.0 - 0.25 * v)
		var bend := droop * v * v * len_m
		for i in NU:
			var u := float(i) / float(NU - 1) * 2.0 - 1.0
			var cup := -0.18 * w * u * u
			var p := at + dir * (v * len_m) + side * (u * w) + face * cup - Vector3.UP * bend
			var nn := (face + side * u * 0.35).normalized()
			b.add(p, nn, Vector2(u, v), Color(1.0, tint, hf, 1.0))
	for j in NV - 1:
		for i in NU - 1:
			var a := base + j * NU + i
			b.tri(a, a + NU, a + 1)
			b.tri(a + 1, a + NU, a + NU + 1)


## A trifoliate leaf on its stalk: from `at` (on the vine's skin) outward along `out`.
static func _leaf(bark: Buf, leaves: Buf, rng: RandomNumberGenerator, at: Vector3, out: Vector3, len_m: float,
		h: float) -> void:
	var pet_len := len_m * rng.randf_range(0.45, 0.7)
	var pet_dir := (out + Vector3.UP * rng.randf_range(0.15, 0.6)).normalized()
	var pr := maxf(len_m * 0.025, 0.004)
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	for k in 4:
		var f := float(k) / 3.0
		pts.append(at + pet_dir * pet_len * f - Vector3.UP * pet_len * 0.12 * f * f)
		rad.append(pr * (1.0 - 0.4 * f))
	_tube(bark, pts, rad, 5, 1.0, maxf(len_m, 0.2), h, false)
	var tip := pts[3]
	var d := (pet_dir * Vector3(1, 0.3, 1)).normalized()
	var flat := Vector3(d.x, 0.0, d.z).normalized()
	if flat == Vector3.ZERO:
		flat = Vector3.RIGHT
	var up := Vector3.UP
	var tint := rng.randf()
	var droop := rng.randf_range(0.15, 0.4)
	_leaflet(leaves, tip, (flat + Vector3.DOWN * 0.15).normalized(), up, len_m, tint, h, droop)
	for sgn: float in [-1.0, 1.0]:
		var lat := flat.rotated(Vector3.UP, sgn * deg_to_rad(rng.randf_range(62.0, 80.0)))
		_leaflet(leaves, tip - flat * len_m * 0.04, (lat + Vector3.DOWN * 0.2).normalized(), up, len_m * 0.82,
			clampf(tint + rng.randf_range(-0.15, 0.15), 0.0, 1.0), h, droop)


## A curling tendril from `at`, outward along `out`.
static func _tendril(bark: Buf, rng: RandomNumberGenerator, at: Vector3, out: Vector3, len_m: float, h: float) -> void:
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	var side := out.cross(Vector3.UP).normalized()
	var r0 := maxf(len_m * 0.022, 0.004)
	var steps := 22
	var turns := rng.randf_range(1.5, 2.6)
	for k in steps:
		var f := float(k) / float(steps - 1)
		var coil := smoothstep(0.35, 1.0, f) * len_m * 0.16 * (1.0 - 0.5 * f)
		var a := f * turns * TAU
		pts.append(at + out * len_m * f * 0.8 + Vector3.UP * len_m * 0.25 * sin(f * PI * 0.8)
			+ side * cos(a) * coil + Vector3.UP * sin(a) * coil)
		rad.append(r0 * (1.0 - 0.75 * f))
	_tube(bark, pts, rad, 4, 1.0, maxf(len_m, 0.3), h)


## A hanging bean pod from `at`.
static func _pod(leaves: Buf, rng: RandomNumberGenerator, at: Vector3, len_m: float, h: float) -> void:
	var sides := 7
	var steps := 14
	var dir := Vector3(rng.randf_range(-0.25, 0.25), -1.0, rng.randf_range(-0.25, 0.25)).normalized()
	var curl := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
	var beans := rng.randi_range(4, 6)
	var base := leaves.v.size()
	var hf := clampf(at.y / maxf(h, 0.01), 0.0, 1.0)
	var pts := PackedVector3Array()
	for k in steps:
		var f := float(k) / float(steps - 1)
		pts.append(at + dir * len_m * f + curl * len_m * 0.18 * f * f)
	var ref := Vector3.RIGHT
	for k in steps:
		var f := float(k) / float(steps - 1)
		var t := (pts[mini(k + 1, steps - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var nrm := t.cross(ref).normalized()
		var bin := t.cross(nrm)
		var swell := 0.75 + 0.25 * absf(sin(f * PI * float(beans)))
		var r := len_m * 0.085 * pow(sin(PI * clampf(f * 0.97 + 0.03, 0.0, 1.0)), 0.55) * swell
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var d := nrm * cos(a) * 0.75 + bin * sin(a)   # flattened, as a pod is
			leaves.add(pts[k] + d * r, d.normalized(), Vector2(float(s) / float(sides), f), Color(0, 0.5, hf, 0.0))
	for k in steps - 1:
		for s in sides:
			var a := base + k * (sides + 1) + s
			var d := a + sides + 1
			leaves.tri(a, d, a + 1)
			leaves.tri(a + 1, d, d + 1)


static func _strand_count(stage: int) -> int:
	return 1 if stage <= 1 else (3 if stage == 2 else 5)


static func _build_near(stage: int) -> ArrayMesh:
	var h := height(stage)
	var g := girth(stage)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var bark := Buf.new()
	var leaves := Buf.new()
	var strands := _strand_count(stage)
	var dy := clampf(maxf(g * 0.45, h / 170.0), 0.04, 2.4)
	var rings := int(ceil(h / dy)) + 1
	var bark_tile := clampf(g * 1.3, 0.12, 4.0)
	# the braid: each strand winds round the axis; the inner ones end lower, so the top is a single young vine
	for j in strands:
		var phase := TAU * float(j) / float(strands)
		var end_f := 1.0 if j == 0 else rng.randf_range(0.62, 0.9)
		var pitch := maxf(g * 7.0, 0.5)
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		for i in rings:
			var y := minf(float(i) * dy, h * end_f)
			var gy := girth_at(y, h, g)
			var f := y / (h * end_f)
			var ax := axis(y, h)
			var rr := 0.0
			var sr := gy * 0.5
			if strands > 1:
				var wind := phase + TAU * y / pitch * (1.0 + 0.1 * float(j))
				var off := gy * (0.33 if j > 0 else 0.0)
				ax += Vector3(cos(wind), 0.0, sin(wind)) * off
				sr = gy * (0.29 if j > 0 else 0.3)
				rr = off
			# a strand ending lower tapers out into the others
			if j > 0:
				sr *= clampf((1.0 - f) * 6.0, 0.15, 1.0)
			pts.append(ax)
			rad.append(maxf(sr, 0.005))
			if y >= h * end_f:
				break
		var wraps := maxf(round(PI * g * 0.5 / bark_tile), 1.0)
		_tube(bark, pts, rad, SIDES if g > 1.0 else 7, wraps, bark_tile, h)
	# the root flare: buttress roots spreading into the ground
	if stage >= 2:
		var roots := 5 if stage == 2 else 8
		for k in roots:
			var a := TAU * float(k) / float(roots) + rng.randf_range(-0.25, 0.25)
			var dir := Vector3(cos(a), 0.0, sin(a))
			var length := g * rng.randf_range(1.2, 2.0)
			var pts := PackedVector3Array()
			var rad := PackedFloat32Array()
			for s in 8:
				var f := float(s) / 7.0
				pts.append(dir * (g * 0.3 + length * f) + Vector3.UP * (g * 0.55 * pow(1.0 - f, 1.6) - g * 0.12 * f))
				rad.append(g * 0.2 * (1.0 - 0.75 * f))
			_tube(bark, pts, rad, 6, 1.0, bark_tile, h)
	# leaves, tendrils, pods in a spiral up the vine (bare low on an old stalk)
	var leaf_len := leaf_length(stage)
	var spacing := leaf_len * (0.3 if stage >= 3 else 0.55)
	var start_f := 0.45 if stage == 1 else (0.2 if stage == 2 else 0.07)
	var count := clampi(int(h * (1.0 - start_f) / spacing), 3, 160)
	var golden := deg_to_rad(137.5)
	for k in count:
		var f := start_f + (1.0 - start_f) * (float(k) + rng.randf_range(0.0, 0.6)) / float(count)
		var y := f * h
		var ax := axis(y, h)
		var a := float(k) * golden + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0.0, sin(a))
		var skin := ax + out * girth_at(y, h, g) * 0.45
		var ll := leaf_len * rng.randf_range(0.8, 1.15) * lerpf(1.0, 0.55, smoothstep(0.75, 1.0, f))
		_leaf(bark, leaves, rng, skin, out, ll, h)
		if k % 3 == 1:
			_tendril(bark, rng, skin, out.rotated(Vector3.UP, 0.6), ll * 1.1, h)
		if stage >= 4 and k % 5 == 2:
			_pod(leaves, rng, skin + out * ll * 0.3, ll * 0.85, h)
	# the young tip: a last leaf on the hook
	_leaf(bark, leaves, rng, axis(h, h), Vector3.RIGHT, leaf_len * 0.6, h)
	var mesh := ArrayMesh.new()
	bark.commit(mesh, null)
	leaves.commit(mesh, null)
	return mesh


static func _build_far(stage: int) -> ArrayMesh:
	var h := height(stage)
	var g := girth(stage)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var tube := Buf.new()
	var cards := Buf.new()
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	var rings := 28
	for i in rings + 1:
		var y := h * float(i) / float(rings)
		pts.append(axis(y, h))
		rad.append(girth_at(y, h, g) * 0.5)
	_tube(tube, pts, rad, FAR_SIDES, 3.0, maxf(g * 2.0, 1.0), h)
	var leaf_len := leaf_length(stage)
	var clumps := clampi(int(h / (leaf_len * 0.4)), 8, 80)
	for k in clumps:
		var f := 0.1 + 0.9 * (float(k) + 0.5) / float(clumps)
		var y := f * h
		var a := float(k) * 2.4 + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(a), 0.0, sin(a))
		var size := leaf_len * rng.randf_range(1.0, 1.45) * lerpf(1.0, 0.6, smoothstep(0.8, 1.0, f))
		var centre := axis(y, h) + out * (girth_at(y, h, g) * 0.5 + size * 0.3)
		var tint := rng.randf()
		# two crossed cards round the clump's centre
		for q in 2:
			var across := out.rotated(Vector3.UP, PI * 0.5 * float(q) + 0.4)
			var b0 := cards.v.size()
			var hf := clampf(y / h, 0.0, 1.0)
			var nn := across.cross(Vector3.UP).normalized()
			cards.add(centre - across * size * 0.5 - Vector3.UP * size * 0.45, nn, Vector2(0, 0), Color(0, tint, hf, 1))
			cards.add(centre + across * size * 0.5 - Vector3.UP * size * 0.45, nn, Vector2(1, 0), Color(0, tint, hf, 1))
			cards.add(centre + across * size * 0.5 + Vector3.UP * size * 0.45, nn, Vector2(1, 1), Color(0, tint, hf, 1))
			cards.add(centre - across * size * 0.5 + Vector3.UP * size * 0.45, nn, Vector2(0, 1), Color(0, tint, hf, 1))
			cards.tri(b0, b0 + 1, b0 + 2)
			cards.tri(b0, b0 + 2, b0 + 3)
	var mesh := ArrayMesh.new()
	tube.commit(mesh, null)
	cards.commit(mesh, null)
	return mesh


## The felled ending's stump: the braid's foot cut 3.2 m up, its cut face pale (COLOR.a 0), its roots.
static func stump() -> ArrayMesh:
	if _stump != null:
		return _stump
	var g := girth(9)
	var h := height(9)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 2
	var bark := Buf.new()
	var cut_y := 3.2
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	for i in 6:
		var y := cut_y * float(i) / 5.0
		pts.append(Vector3(0, y, 0))
		rad.append(girth_at(y, h, g) * 0.5)
	_tube(bark, pts, rad, 16, 4.0, 3.0, h, false)
	# the cut: a fan, slightly slanted, with a split
	var top_r := girth_at(cut_y, h, g) * 0.5
	var centre := bark.add(Vector3(0, cut_y + 0.1, 0), Vector3.UP, Vector2(0.5, 0.5), Color(0, 0, 0, 0))
	var first := bark.v.size()
	for s in 17:
		var a := TAU * float(s) / 16.0
		var lift := 0.25 * cos(a) + rng.randf_range(-0.08, 0.08)
		bark.add(Vector3(cos(a) * top_r, cut_y + lift, sin(a) * top_r), Vector3.UP, Vector2(0.5 + cos(a) * 0.5,
			0.5 + sin(a) * 0.5), Color(0, 0, 0, 0))
	for s in 16:
		bark.tri(centre, first + s + 1, first + s)
	for k in 8:
		var a := TAU * float(k) / 8.0 + rng.randf_range(-0.25, 0.25)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var length := g * rng.randf_range(1.2, 2.0)
		var rp := PackedVector3Array()
		var rr := PackedFloat32Array()
		for s in 8:
			var f := float(s) / 7.0
			rp.append(dir * (g * 0.3 + length * f) + Vector3.UP * (g * 0.55 * pow(1.0 - f, 1.6) - g * 0.12 * f))
			rr.append(g * 0.2 * (1.0 - 0.75 * f))
		_tube(bark, rp, rr, 6, 1.0, 3.0, h)
	_stump = ArrayMesh.new()
	bark.commit(_stump, null)
	return _stump
