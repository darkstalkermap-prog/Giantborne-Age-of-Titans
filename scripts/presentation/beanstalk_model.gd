class_name BeanstalkModel
extends RefCounted
## J1 (docs/systems/J1.md): the beanstalk's meshes, built here in code (no outside model). The fairy-tale stalk: a
## rope of vines twisted round each other - wide at the root, where buttress roots spread out and grip the soil
## under a heaved-up mound of earth, tapering as it rises with a gentle, irregular lean and bow - its outer vines
## peeling off at different heights into side vines that arch out and droop; big heart-shaped leaves of every size
## on their stalks, curling tendrils, hanging bean pods and a few pea flowers; ridged, bark-like vines low down,
## young and smooth at the top, which nods over in a hook. Each stage is its own height, girth and silhouette
## (STAGE_HEIGHT_M, STAGE_GIRTH_M; more vines in the rope, more side vines, more and bigger leaves stage by stage).
##
## One seeded plan per stage (plan(): the vines' paths, the roots, every leaf, tendril, pod and flower) feeds both
## meshes, so the far LOD is the near mesh's own shape: the rope as one tube along the same axis, each side vine a
## thin tube, each leaf one heart-cut card in the same place, the same size, lit and coloured by the same shader.
## Everything is seeded (SEED): a stage builds the same mesh every time; meshes are cached per stage.
##
## Surfaces: near() has two, 0 the vines (part 0 of assets/shaders/beanstalk.gdshader: UV round x along, COLOR.b the
## height fraction, COLOR.r the bark's age, COLOR.g 1 on the soil mound, COLOR.a 0 on a cut face) and 1 the leaves,
## pods and flowers (part 1: a leaf's UV is its own plane, x across and y along, in leaf lengths from where its stalk
## joins it; COLOR.r flutter, COLOR.g tint, COLOR.b the leaf's edge fraction, COLOR.a 1 a leaf, 0.5 a flower, 0 a
## pod); far() has two, the tubes (part 0) and the leaf cards (part 2). stump() is the felled ending's stump and
## fallen() the length of trunk lying across the field (parts 0 and 1, withered by the material's `wither`).
##
## The stalk stands on its local origin and rises along +y.

const SEED := 4111
const SHADER := "res://assets/shaders/beanstalk.gdshader"
const BARK := "res://assets/scans/bark.png"
## The stalk's height (m above its root) at each stage: 0 none (the beans in the ground), 1 a sprout, 2 a sapling,
## 3 four times a man's house, 4 into the low clouds, 5 most of the way, 6 into the cloud bank at the castle's edge, 7
## its hook out over the cloud, 8 high over it, 9 into the high cloud above. Monotonic (test_j1_look).
const STAGE_HEIGHT_M := [0.0, 1.7, 11.0, 40.0, 85.0, 140.0, 206.0, 262.0, 318.0, 380.0]
## The rope's diameter at its foot (m), by stage: from stage 6 thick enough for the giant who climbs it (a stage-7
## giant is 24 m tall; a man climbs a trunk a quarter of his height round much as easily).
const STAGE_GIRTH_M := [0.0, 0.08, 0.7, 2.8, 4.4, 6.2, 8.4, 10.6, 12.8, 15.0]
## The vines twisted into the rope, by stage.
const STRANDS := [0, 1, 3, 4, 5, 6, 7, 8, 9, 10]
## Leaves, roots and a leaf's length (m) by stage.
const LEAVES := [0, 6, 26, 70, 120, 170, 220, 260, 300, 340]
const ROOTS := [0, 0, 4, 6, 8, 9, 10, 11, 12, 12]
const LEAF_M := [0.0, 0.25, 1.4, 4.2, 7.0, 9.5, 12.0, 14.0, 16.0, 18.0]
## The gentle lean (its direction; the top stands about 4.5 % of its height off the root) and the wander's phases
## (chosen so that, from stage 6, the rope passes the cloud castle's west edge where the climb comes out).
const LEAN_DIR := Vector3(-0.32, 0.0, 0.95)
const LEAN_SHARE := 0.045
const WANDER_PHASE := [1.0824, 6.0022, 2.9423, 4.1986]
## The felled stalk lies this way (north-west, across the field and away from Millford's houses), and this much of it
## (m) lies in one piece before the break.
const FALL_DIR := Vector3(-0.5, 0.0, 0.866)
const FALLEN_M := 170.0
const STUMP_CUT_M := 7.5
## Sides of a vine's ring (near; the thin ones fewer) and of the far tube.
const SIDES := 12
const FAR_SIDES := 9
## The far LOD's leaf cards over the leaves they stand for.
const FAR_LEAF_GROW := 1.3

static var _plan_cache := {}
static var _near_cache := {}
static var _far_cache := {}
static var _stump: ArrayMesh = null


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
	return float(STAGE_HEIGHT_M[clampi(stage, 0, 9)])


static func girth(stage: int) -> float:
	return float(STAGE_GIRTH_M[clampi(stage, 0, 9)])


## A fresh material of `part` (each site keeps its own, so its stalk's uniforms - height, frost, storm - are its own).
static func material(part: int, stalk_height: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADER) as Shader
	m.set_shader_parameter("part", part)
	m.set_shader_parameter("stalk_height", stalk_height)
	if part == 0:
		m.set_shader_parameter("bark_tex", load(BARK))
	return m


static func _ss(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## The rope's axis at height y of a stalk H tall: a lean that grows with height, an irregular wander that the foot
## does not share, and the young tip nodding over in a hook.
static func axis(y: float, h: float) -> Vector3:
	var f := clampf(y / maxf(h, 0.01), 0.0, 1.0)
	var lean := LEAN_DIR * (h * LEAN_SHARE * pow(f, 1.4))
	var amp := minf(h * 0.03, 6.0) * _ss(0.0, 0.35, f)
	var x := amp * (sin(y * 0.013 + WANDER_PHASE[0]) + 0.5 * sin(y * 0.041 + WANDER_PHASE[1]) + 0.22 * sin(y * 0.11 + 0.3))
	var z := amp * (0.8 * cos(y * 0.011 + WANDER_PHASE[2]) + 0.45 * sin(y * 0.037 + WANDER_PHASE[3])
		+ 0.2 * sin(y * 0.13 + 1.0))
	var hook := _ss(0.9, 1.0, f) * minf(h * 0.045, 7.0)
	return Vector3(x + hook, y - hook * 0.35, z) + lean


## The rope's diameter at height y (the foot's girth G flaring out at the ground, tapering to a young tip).
static func girth_at(y: float, h: float, g: float) -> float:
	var f := clampf(y / maxf(h, 0.01), 0.0, 1.0)
	var zone := maxf(minf(h * 0.06, g * 1.2), 0.01)
	var flare := 1.0 + 0.45 * pow(clampf(1.0 - y / zone, 0.0, 1.0), 2.0)
	return g * maxf(1.0 - 0.85 * pow(f, 0.85), 0.06) * flare


## A heart leaf's outline: its radius (in leaf lengths, from where the stalk joins it) at angle `theta` from the tip
## (0) round to the notch between the lobes (PI). The shader's far cards cut the same shape (heart_r there).
static func heart_r(theta: float) -> float:
	var r := 0.47 + 0.53 * pow(maxf(1.0 - theta / 0.8, 0.0), 1.7)
	r *= 1.0 - 0.15 * _ss(1.4, 2.5, theta)
	r *= 1.0 - 0.92 * _ss(2.55, PI, theta)
	return r


# --------------------------------------------------------------------------- the plan

## The stage's plan: {"h", "g", "strands": [{pts, rad, ridge}], "sides": [{pts, rad}] (the side vines), "roots":
## [{pts, rad}], "leaves": [{base, dir, side, face, len, tint, droop, pet: [pts, rad]}], "tendrils": [{at, out,
## len}], "pods": [{at, len}], "flowers": [{at, out, size}], "mound": radius}.
static func plan(stage: int) -> Dictionary:
	if _plan_cache.has(stage):
		return _plan_cache[stage]
	var h := height(stage)
	var g := girth(stage)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + stage * 31
	var p := {"h": h, "g": g, "strands": [], "sides": [], "roots": [], "leaves": [], "tendrils": [], "pods": [],
		"flowers": [], "mound": 0.0}
	_plan_rope(p, stage, rng)
	_plan_roots(p, stage, rng)
	_plan_leaves(p, stage, rng)
	_plan_cache[stage] = p
	return p


static func _plan_rope(p: Dictionary, stage: int, rng: RandomNumberGenerator) -> void:
	var h: float = p.h
	var g: float = p.g
	var count: int = STRANDS[stage]
	var dy := clampf(maxf(g * 0.22, h / 260.0), 0.03, 3.4)
	var pitch := clampf(g * 6.0, 1.0, 90.0)
	var outer := maxi(count - 1, 1)
	for j in count:
		var lead := j == 0
		var phase := TAU * float(j) / float(outer) + rng.randf_range(-0.25, 0.25)
		var end_f := 1.0 if lead else rng.randf_range(0.32, 0.93)
		if stage <= 2 and not lead:
			end_f = rng.randf_range(0.55, 0.85)
		var peel := not lead and stage >= 3 and rng.randf() < 0.85
		var bulge := rng.randf_range(0.0, TAU)
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		var y := -g * 0.15
		var y_end := h * end_f
		var last_out := Vector3.RIGHT
		while true:
			var yy := minf(y, y_end)
			var r := girth_at(maxf(yy, 0.0), h, g) * 0.5
			var ax := axis(maxf(yy, 0.0), h)
			var sr: float
			if count == 1:
				sr = r
			elif lead:
				var wind0 := phase + TAU * yy / pitch
				ax += Vector3(cos(wind0), 0.0, sin(wind0)) * r * 0.18
				sr = r * (0.62 if count <= 3 else 0.55)
			else:
				var wind := phase + TAU * yy / pitch + 0.25 * sin(yy * 0.09 + float(j) * 1.7)
				var dir := Vector3(cos(wind), 0.0, sin(wind))
				last_out = dir
				ax += dir * r * 0.64
				sr = minf(r * 0.4, PI * 0.64 * r / float(outer) * 1.02)
				# a vine ending here thins into the others (or peels away, below)
				var f := clampf(yy / maxf(y_end, 0.01), 0.0, 1.0)
				if not peel:
					sr *= clampf((1.0 - f) * 7.0, 0.12, 1.0)
			sr *= 1.0 + 0.12 * sin(yy * 0.07 + bulge)
			pts.append(ax)
			rad.append(maxf(sr, 0.004))
			if y >= y_end:
				break
			y += dy
		var ridge := 0.0 if g < 1.0 else 0.07
		p.strands.append({"pts": pts, "rad": rad, "ridge": ridge, "end_y": y_end})
		if peel and pts.size() >= 2:
			# the side vine: out and up from the rope, arching over and drooping, its tip curling
			var start := pts[pts.size() - 1]
			var r0 := rad[rad.size() - 1]
			var length := clampf(h * rng.randf_range(0.07, 0.16), g * 2.0, 60.0)
			var out := (last_out + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))).normalized()
			var sp := PackedVector3Array()
			var sr2 := PackedFloat32Array()
			var steps := 12
			for k in range(1, steps + 1):
				var t := float(k) / float(steps)
				var curl := _ss(0.7, 1.0, t)
				var q := start + out * length * (t * 0.85) + Vector3.UP * length * (0.45 * t - 0.75 * t * t) \
					+ out.cross(Vector3.UP) * sin(t * 2.4) * length * 0.08 + Vector3.UP * curl * length * 0.12
				sp.append(q)
				sr2.append(maxf(r0 * (1.0 - 0.8 * t), 0.004))
			var side := {"pts": PackedVector3Array([start]) + sp, "rad": PackedFloat32Array([r0]) + sr2, "len": length}
			p.sides.append(side)


static func _plan_roots(p: Dictionary, stage: int, rng: RandomNumberGenerator) -> void:
	var g: float = p.g
	var h: float = p.h
	var count: int = ROOTS[stage]
	var big_r := girth_at(0.0, h, g) * 0.5
	var reach := 0.0
	for k in count:
		var a := TAU * float(k) / float(count) + rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var perp := dir.cross(Vector3.UP)
		var length := minf(big_r * rng.randf_range(1.3, 2.4), 24.0)
		var r0 := big_r * rng.randf_range(0.24, 0.34)
		var y0 := big_r * rng.randf_range(0.55, 0.95)
		var wob := rng.randf_range(-1.0, 1.0)
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		var steps := 10
		for s in steps + 1:
			var t := float(s) / float(steps)
			var d := big_r * 0.45 + length * t
			var y := y0 * pow(1.0 - t, 2.2) - r0 * 0.55 * t
			pts.append(axis(0.0, h) + dir * d + perp * sin(t * 3.0 + wob) * length * 0.1 * t + Vector3.UP * y)
			rad.append(maxf(r0 * pow(1.0 - 0.85 * t, 1.2), 0.01))
		p.roots.append({"pts": pts, "rad": rad})
		reach = maxf(reach, big_r * 0.45 + length)
		# a smaller root forking off it, and diving into the soil
		if stage >= 4 and k % 2 == 0:
			var at := 5
			var fdir := dir.rotated(Vector3.UP, rng.randf_range(0.45, 0.8) * (1.0 if k % 4 == 0 else -1.0))
			var sp := PackedVector3Array()
			var sr := PackedFloat32Array()
			for s in 7:
				var t := float(s) / 6.0
				sp.append(pts[at] + fdir * length * 0.45 * t - Vector3.UP * rad[at] * 0.9 * t)
				sr.append(maxf(rad[at] * 0.55 * (1.0 - 0.8 * t), 0.01))
			p.roots.append({"pts": sp, "rad": sr})
	p.mound = maxf(big_r * 1.25, reach * 0.75) if count > 0 else 0.0


static func _plan_leaves(p: Dictionary, stage: int, rng: RandomNumberGenerator) -> void:
	var h: float = p.h
	var g: float = p.g
	var count: int = LEAVES[stage]
	var base_len: float = LEAF_M[stage]
	var start_f := 0.42 if stage == 1 else (0.16 if stage == 2 else 0.06)
	var golden := deg_to_rad(137.5)
	var sides: Array = p.sides
	# the leaves grow in nodes of two or three (a tendril and now and then a pod or a spray of flowers with them),
	# up the rope in a spiral and along the side vines, closer together toward the young top
	var made := 0
	var node := 0
	while made < count:
		var on_side := not sides.is_empty() and rng.randf() < 0.32
		var at: Vector3
		var out: Vector3
		var f: float
		if on_side:
			var sv: Dictionary = sides[rng.randi_range(0, sides.size() - 1)]
			var pts: PackedVector3Array = sv.pts
			var i := rng.randi_range(3, pts.size() - 1)
			at = pts[i]
			var along := (pts[i] - pts[i - 1]).normalized()
			out = along.cross(Vector3.UP).normalized() * (1.0 if node % 2 == 0 else -1.0)
			out = (out + Vector3(along.x, 0, along.z) * 0.6).normalized()
			f = clampf(at.y / h, 0.0, 1.0)
		else:
			f = start_f + (1.0 - start_f) * pow(clampf((float(made) + rng.randf_range(0.0, 1.5)) / float(count), 0.0, 1.0), 0.8)
			var y := f * h
			var a := float(node) * golden + rng.randf_range(-0.4, 0.4)
			out = Vector3(cos(a), 0.0, sin(a))
			at = axis(y, h) + out * girth_at(y, h, g) * 0.46
		var in_node := 1 if stage == 1 else rng.randi_range(2, 3)
		for q in in_node:
			if made >= count:
				break
			var o := out.rotated(Vector3.UP, (float(q) - float(in_node - 1) * 0.5) * rng.randf_range(0.7, 1.1))
			var length := base_len * rng.randf_range(0.55, 1.3) * lerpf(1.0, 0.45, _ss(0.75, 1.0, f))
			if stage == 1:
				length = base_len * lerpf(0.8, 1.2, f)
			_plan_leaf(p, rng, at + Vector3.UP * float(q) * base_len * 0.05, o, length, h)
			made += 1
		var ll := base_len * lerpf(1.0, 0.5, _ss(0.75, 1.0, f))
		if node % 2 == 0 or stage <= 2:
			p.tendrils.append({"at": at, "out": out.rotated(Vector3.UP, 1.4), "len": ll * rng.randf_range(0.7, 1.2)})
		if stage >= 4 and node % 3 == 1:
			p.pods.append({"at": at + out * ll * 0.2 - Vector3.UP * ll * 0.05, "len": ll * rng.randf_range(0.55, 0.8)})
		if stage >= 3 and node % 5 == 3:
			p.flowers.append({"at": at + out * ll * 0.15 + Vector3.UP * ll * 0.08, "out": out.rotated(Vector3.UP, -1.2),
				"size": ll * 0.12})
		node += 1
	# the young tip: a last small leaf on the hook
	if stage >= 1:
		_plan_leaf(p, rng, axis(h, h), Vector3.RIGHT, base_len * 0.55, h)


static func _plan_leaf(p: Dictionary, rng: RandomNumberGenerator, at: Vector3, out: Vector3, length: float,
		h: float) -> void:
	var pet_len := length * rng.randf_range(0.35, 0.6)
	var pet_dir := (out + Vector3.UP * rng.randf_range(0.25, 0.8)).normalized()
	var pr := maxf(length * 0.028, 0.004)
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	for s in 5:
		var t := float(s) / 4.0
		pts.append(at + pet_dir * pet_len * t - Vector3.UP * pet_len * 0.22 * t * t)
		rad.append(pr * (1.0 - 0.45 * t))
	var flat := Vector3(pet_dir.x, 0.0, pet_dir.z).normalized()
	if flat == Vector3.ZERO:
		flat = Vector3.RIGHT
	flat = flat.rotated(Vector3.UP, rng.randf_range(-0.45, 0.45))
	var tilt := rng.randf_range(0.05, 0.55)
	var dir := (flat * cos(tilt) - Vector3.UP * sin(tilt)).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var face := side.cross(dir).normalized()
	# a little roll, so no two leaves catch the light alike
	var roll := rng.randf_range(-0.35, 0.35)
	side = side.rotated(dir, roll)
	face = face.rotated(dir, roll)
	p.leaves.append({"base": pts[pts.size() - 1], "dir": dir, "side": side, "face": face, "len": length,
		"tint": rng.randf(), "droop": rng.randf_range(0.12, 0.32), "pet": [pts, rad], "seed": rng.randf() * 10.0,
		"hf": clampf(at.y / maxf(h, 0.01), 0.0, 1.0)})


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

	## Smooth normals of the vertices from `v0` on, from the triangles from index `i0` on.
	func smooth(v0: int, i0: int) -> void:
		for k in range(v0, v.size()):
			n[k] = Vector3.ZERO
		var k := i0
		while k < idx.size():
			var a := idx[k]
			var b := idx[k + 1]
			var d := idx[k + 2]
			var fn := (v[b] - v[a]).cross(v[d] - v[a])
			if a >= v0:
				n[a] += fn
			if b >= v0:
				n[b] += fn
			if d >= v0:
				n[d] += fn
			k += 3
		for q in range(v0, v.size()):
			n[q] = n[q].normalized() if n[q].length_squared() > 1e-12 else Vector3.UP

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
		if mat != null:
			mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


## A tube through `pts` with radii `radii`: `sides` round, u wrapping `u_wraps` times, v = distance / v_tile;
## `ridge` > 0 ribs it lengthways (bark ridges: that share of the radius, twisting slowly); COLOR.b the height
## fraction of each ring (`h` the stalk's height), COLOR.r the bark's age (`age`).
static func _tube(b: Buf, pts: PackedVector3Array, radii: PackedFloat32Array, sides: int, u_wraps: float,
		v_tile: float, h: float, cap_end := true, ridge := 0.0, age := 0.0) -> void:
	var count := pts.size()
	if count < 2:
		return
	var t0 := (pts[1] - pts[0]).normalized()
	var ref := Vector3.RIGHT if absf(t0.dot(Vector3.UP)) > 0.9 else Vector3.UP
	var nrm := t0.cross(ref).normalized()
	var dist := 0.0
	var base := b.v.size()
	var ribs := 7.0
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
		var rib_k := ridge * (1.0 - _ss(0.15, 0.6, hf))
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var d := nrm * cos(a) + bin * sin(a)
			var rr := radii[i]
			var nn := d
			if rib_k > 0.0:
				var ph := a * ribs + dist * 0.05
				rr *= 1.0 + rib_k * cos(ph)
				nn = (d + (nrm * -sin(a) + bin * cos(a)) * rib_k * ribs * -sin(ph) * 0.5).normalized()
			b.add(pts[i] + d * rr, nn, Vector2(float(s) / float(sides) * u_wraps, dist / v_tile), Color(age, 0, hf, 1))
	for i in count - 1:
		for s in sides:
			var a := base + i * (sides + 1) + s
			var d := a + sides + 1
			b.tri(a, d, a + 1)
			b.tri(a + 1, d, d + 1)
	if cap_end and radii[count - 1] > 0.0:
		var dirn := (pts[count - 1] - pts[count - 2]).normalized()
		var tip := b.add(pts[count - 1] + dirn * radii[count - 1] * 0.8, dirn, Vector2(0.5, dist / v_tile),
			Color(age, 0, clampf(pts[count - 1].y / maxf(h, 0.01), 0.0, 1.0), 1))
		var last := base + (count - 1) * (sides + 1)
		for s in sides:
			b.tri(last + s, tip, last + s + 1)


static func _sides_for(r: float) -> int:
	return SIDES if r > 1.2 else (9 if r > 0.25 else (6 if r > 0.05 else 4))


## A heart leaf (near): two halves fanned round where its stalk joins it, cupped along the midrib, its edge waved,
## drooping toward its tip.
static func _leaf_mesh(b: Buf, lf: Dictionary, wither := 0.0) -> void:
	const ANG := [0.0, 0.16, 0.42, 0.8, 1.25, 1.7, 2.15, 2.55, 2.85, 3.1]
	const RINGS := [0.0, 0.55, 1.0]
	var L: float = lf.len
	var base: Vector3 = lf.base
	var dir: Vector3 = lf.dir
	var side: Vector3 = lf.side
	var face: Vector3 = lf.face
	var droop: float = float(lf.droop) + wither * 0.35
	var wseed: float = lf.seed
	var tint: float = lf.tint
	var v0 := b.v.size()
	var i0 := b.idx.size()
	for s: float in [-1.0, 1.0]:
		var start := b.v.size()
		for ai in ANG.size():
			var th: float = ANG[ai]
			var r := heart_r(th)
			for ri in RINGS.size():
				var t: float = RINGS[ri]
				var along := t * r * cos(th)
				var across := s * t * r * sin(th)
				var cup := 0.16 * absf(across) * (1.0 - 0.5 * t)
				var wave := 0.025 * sin(th * 6.0 + wseed) * t * t
				var bend := droop * maxf(along, 0.0) * maxf(along, 0.0)
				var curl := wither * 0.25 * t * t
				var q := base + dir * (along * L) + side * (across * L) + face * ((cup + wave + curl) * L) \
					- Vector3.UP * (bend * L)
				b.add(q, face, Vector2(across, along), Color(t, tint, t, 1.0))
		for ai in ANG.size() - 1:
			for ri in RINGS.size() - 1:
				var a := start + ai * RINGS.size() + ri
				var c := a + RINGS.size()
				if s > 0.0:
					b.tri(a, c, a + 1)
					b.tri(a + 1, c, c + 1)
				else:
					b.tri(a, a + 1, c)
					b.tri(a + 1, c + 1, c)
	b.smooth(v0, i0)
	# the faces' normals face the leaf's upper side
	for k in range(v0, b.v.size()):
		if b.n[k].dot(face) < 0.0:
			b.n[k] = -b.n[k]


## A curling tendril from `at`, outward along `out`.
static func _tendril(b: Buf, rng: RandomNumberGenerator, at: Vector3, out: Vector3, len_m: float, h: float) -> void:
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	var side := out.cross(Vector3.UP).normalized()
	var r0 := maxf(len_m * 0.02, 0.003)
	var steps := 22
	var turns := rng.randf_range(1.6, 2.8)
	for k in steps:
		var f := float(k) / float(steps - 1)
		var coil := _ss(0.3, 1.0, f) * len_m * 0.16 * (1.0 - 0.5 * f)
		var a := f * turns * TAU
		pts.append(at + out * len_m * f * 0.8 + Vector3.UP * len_m * 0.3 * sin(f * PI * 0.8)
			+ side * cos(a) * coil + Vector3.UP * sin(a) * coil)
		rad.append(r0 * (1.0 - 0.75 * f))
	_tube(b, pts, rad, 4, 1.0, maxf(len_m, 0.3), h)


## A hanging bean pod from `at`: long, flattened, swelling over each bean, curving at its end.
static func _pod(b: Buf, rng: RandomNumberGenerator, at: Vector3, len_m: float, h: float) -> void:
	var sides := 7
	var steps := 14
	var dir := Vector3(rng.randf_range(-0.25, 0.25), -1.0, rng.randf_range(-0.25, 0.25)).normalized()
	var curl := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
	var beans := rng.randi_range(4, 6)
	var base := b.v.size()
	var hf := clampf(at.y / maxf(h, 0.01), 0.0, 1.0)
	var pts := PackedVector3Array()
	for k in steps:
		var f := float(k) / float(steps - 1)
		pts.append(at + dir * len_m * f + curl * len_m * 0.2 * f * f)
	var ref := Vector3.RIGHT
	for k in steps:
		var f := float(k) / float(steps - 1)
		var t := (pts[mini(k + 1, steps - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var nrm := t.cross(ref).normalized()
		var bin := t.cross(nrm)
		var swell := 0.75 + 0.25 * absf(sin(f * PI * float(beans)))
		var r := len_m * 0.075 * pow(sin(PI * clampf(f * 0.97 + 0.03, 0.0, 1.0)), 0.55) * swell
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var d := nrm * cos(a) * 0.7 + bin * sin(a)
			b.add(pts[k] + d * r, d.normalized(), Vector2(float(s) / float(sides), f), Color(0, 0.5, hf, 0.0))
	for k in steps - 1:
		for s in sides:
			var a := base + k * (sides + 1) + s
			var d := a + sides + 1
			b.tri(a, d, a + 1)
			b.tri(a + 1, d, d + 1)


## A spray of pea flowers: three to five on a short stalk, each a rounded upright petal over a smaller pair.
static func _flowers(bark: Buf, leaves: Buf, rng: RandomNumberGenerator, at: Vector3, out: Vector3, size: float,
		h: float) -> void:
	var stalk_end := at + (out + Vector3.UP * 0.6).normalized() * size * 2.2
	_tube(bark, PackedVector3Array([at, (at + stalk_end) * 0.5 + Vector3.UP * size * 0.2, stalk_end]),
		PackedFloat32Array([size * 0.07, size * 0.06, size * 0.05]), 4, 1.0, size * 2.0, h, false)
	var n := rng.randi_range(3, 5)
	for k in n:
		var t := float(k) / float(maxi(n - 1, 1))
		var c := at.lerp(stalk_end, 0.4 + 0.6 * t) + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * size * 0.3
		var o := (out.rotated(Vector3.UP, rng.randf_range(-1.0, 1.0)) + Vector3.UP * 0.3).normalized()
		var sd := o.cross(Vector3.UP).normalized()
		var up := sd.cross(o).normalized()
		var hf := clampf(c.y / maxf(h, 0.01), 0.0, 1.0)
		# the banner: a rounded fan standing up behind the keel
		var centre := leaves.add(c, o, Vector2(0.0, 0.0), Color(0.6, 0.5, hf, 0.5))
		var first := leaves.v.size()
		for s in 7:
			var a := lerpf(-1.3, 1.3, float(s) / 6.0)
			var q := c + (sd * sin(a) + up * cos(a)) * size * 0.55 + o * size * 0.12 * (1.0 - cos(a))
			leaves.add(q, o, Vector2(sin(a) * 0.5, 1.0), Color(0.6, 0.5, hf, 0.5))
		for s in 6:
			leaves.tri(centre, first + s, first + s + 1)
		# the keel and wings: a small cupped pair in front
		for sg: float in [-1.0, 1.0]:
			var a0 := leaves.add(c, -up, Vector2(0.0, 0.2), Color(0.6, 0.5, hf, 0.5))
			var a1 := leaves.add(c + o * size * 0.45 + sd * sg * size * 0.2 - up * size * 0.1, -up, Vector2(0.3, 0.5),
				Color(0.6, 0.5, hf, 0.5))
			var a2 := leaves.add(c + o * size * 0.25 + sd * sg * size * 0.28 + up * size * 0.12, -up, Vector2(0.4, 0.6),
				Color(0.6, 0.5, hf, 0.5))
			leaves.tri(a0, a1, a2)


## The heaved-up earth round the foot, its roots running into it (COLOR.g 1: the soil).
static func _mound(b: Buf, radius: float, inner: float, lift: float) -> void:
	if radius <= 0.0:
		return
	var segs := 28
	var rings := 6
	var base := b.v.size()
	for ri in rings + 1:
		var t := float(ri) / float(rings)
		var r := lerpf(inner, radius, t)
		for s in segs + 1:
			var a := TAU * float(s) / float(segs)
			var wob := 1.0 + 0.12 * sin(a * 3.0 + 1.3) + 0.07 * sin(a * 7.0)
			var y := lift * pow(1.0 - t, 1.6) * wob - 0.35 * t * t
			b.add(Vector3(cos(a) * r * wob, y, sin(a) * r * wob), Vector3.UP, Vector2(cos(a) * r * 0.25, sin(a) * r * 0.25),
				Color(0, 1, 0, 1))
	for ri in rings:
		for s in segs:
			var a := base + ri * (segs + 1) + s
			var c := a + segs + 1
			b.tri(a, a + 1, c)
			b.tri(a + 1, c + 1, c)
	b.smooth(base, b.idx.size() - rings * segs * 6)


static func _build_near(stage: int) -> ArrayMesh:
	var p := plan(stage)
	var h: float = p.h
	var g: float = p.g
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 7 + stage
	var bark := Buf.new()
	var leaves := Buf.new()
	var bark_tile := clampf(g * 1.1, 0.12, 5.0)
	for s: Dictionary in p.strands:
		var rad: PackedFloat32Array = s.rad
		var r0 := rad[0]
		var wraps := maxf(round(TAU * r0 / bark_tile), 1.0)
		_tube(bark, s.pts, rad, _sides_for(r0), wraps, bark_tile, h, true, float(s.ridge), 1.0)
	for s: Dictionary in p.sides:
		var rad: PackedFloat32Array = s.rad
		_tube(bark, s.pts, rad, _sides_for(rad[0]), maxf(round(TAU * rad[0] / bark_tile), 1.0), bark_tile, h, true,
			0.0, 0.4)
	for r: Dictionary in p.roots:
		var rad: PackedFloat32Array = r.rad
		_tube(bark, r.pts, rad, _sides_for(rad[0]), maxf(round(TAU * rad[0] / bark_tile), 1.0), bark_tile, h, true,
			0.05, 1.0)
	if float(p.mound) > 0.0:
		_mound(bark, float(p.mound), girth_at(0.0, h, g) * 0.35, g * 0.16)
	for lf: Dictionary in p.leaves:
		var pet: Array = lf.pet
		_tube(bark, pet[0], pet[1], 5 if float(lf.len) > 1.0 else 4, 1.0, maxf(float(lf.len), 0.2), h, false, 0.0, 0.0)
		_leaf_mesh(leaves, lf)
	for t: Dictionary in p.tendrils:
		_tendril(bark, rng, t.at, t.out, float(t.len), h)
	for q: Dictionary in p.pods:
		_pod(leaves, rng, q.at, float(q.len), h)
	for fl: Dictionary in p.flowers:
		_flowers(bark, leaves, rng, fl.at, fl.out, float(fl.size), h)
	var mesh := ArrayMesh.new()
	bark.commit(mesh, null)
	leaves.commit(mesh, null)
	return mesh


## The far LOD: the near mesh's shape in few triangles - the rope one tube along its axis, the side vines thin
## tubes, every leaf one card the size of the leaf, cut to its heart in the shader (part 2).
static func _build_far(stage: int) -> ArrayMesh:
	var p := plan(stage)
	var h: float = p.h
	var g: float = p.g
	var tube := Buf.new()
	var cards := Buf.new()
	var pts := PackedVector3Array()
	var rad := PackedFloat32Array()
	var rings := 48
	for i in rings + 1:
		var y := h * float(i) / float(rings)
		pts.append(axis(y, h))
		rad.append(girth_at(y, h, g) * 0.5 * 0.92)
	_tube(tube, pts, rad, FAR_SIDES, 3.0, maxf(g * 2.0, 1.0), h, true, 0.0, 1.0)
	for s: Dictionary in p.sides:
		var sp: PackedVector3Array = s.pts
		var sr: PackedFloat32Array = s.rad
		var fp := PackedVector3Array()
		var fr := PackedFloat32Array()
		for i in range(0, sp.size(), 2):
			fp.append(sp[i])
			fr.append(sr[i])
		_tube(tube, fp, fr, 4, 1.0, maxf(g * 2.0, 1.0), h, false, 0.0, 0.4)
	for lf: Dictionary in p.leaves:
		# (a little larger than the leaf: from far off the foliage reads as a mass, as it does to the eye)
		var L: float = float(lf.len) * FAR_LEAF_GROW
		var base: Vector3 = lf.base
		var dir: Vector3 = lf.dir
		var side: Vector3 = lf.side
		var face: Vector3 = lf.face
		var droop := float(lf.droop) * 0.5
		var b0 := cards.v.size()
		var tint: float = lf.tint
		var hf: float = lf.hf
		for corner: Vector2 in [Vector2(-0.5, -0.36), Vector2(0.5, -0.36), Vector2(0.5, 1.0), Vector2(-0.5, 1.0)]:
			var along := corner.y
			var q := base + dir * (along * L) + side * (corner.x * L) - Vector3.UP * (droop * maxf(along, 0.0) * L)
			cards.add(q, face, corner, Color(1.0, tint, hf, 1.0))
		cards.tri(b0, b0 + 1, b0 + 2)
		cards.tri(b0, b0 + 2, b0 + 3)
	var mesh := ArrayMesh.new()
	tube.commit(mesh, null)
	cards.commit(mesh, null)
	return mesh


## The felled ending's stump: the stage-9 rope cut through STUMP_CUT_M up on a slant (the axe's), a few of its vines
## torn and splintered higher, every cut face pale wood with its rings (COLOR.a 0); its roots and the heaved earth.
static func stump() -> ArrayMesh:
	if _stump != null:
		return _stump
	var p := plan(9)
	var h: float = p.h
	var g: float = p.g
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 2
	var bark := Buf.new()
	var tile := g * 1.1
	var j := 0
	for s: Dictionary in p.strands:
		var pts: PackedVector3Array = s.pts
		var rad: PackedFloat32Array = s.rad
		var splinter := j % 4 == 2
		var cut := STUMP_CUT_M + 0.18 * pts[0].x + rng.randf_range(-0.6, 0.6) + (rng.randf_range(2.0, 5.0) if splinter else 0.0)
		var cp := PackedVector3Array()
		var cr := PackedFloat32Array()
		for i in pts.size():
			if pts[i].y > cut:
				var prev := pts[i - 1] if i > 0 else pts[i]
				var t := clampf((cut - prev.y) / maxf(pts[i].y - prev.y, 0.001), 0.0, 1.0)
				cp.append(prev.lerp(pts[i], t))
				cr.append(rad[i])
				break
			cp.append(pts[i])
			cr.append(rad[i])
		if cp.size() < 2:
			j += 1
			continue
		_tube(bark, cp, cr, SIDES, maxf(round(TAU * cr[0] / tile), 1.0), tile, h, false, float(s.ridge), 1.0)
		_cut_face(bark, rng, cp[cp.size() - 1], cr[cr.size() - 1], splinter, h)
		j += 1
	for r: Dictionary in p.roots:
		var rad: PackedFloat32Array = r.rad
		_tube(bark, r.pts, rad, _sides_for(rad[0]), maxf(round(TAU * rad[0] / tile), 1.0), tile, h, true, 0.05, 1.0)
	_mound(bark, float(p.mound), girth_at(0.0, h, g) * 0.35, g * 0.16)
	_stump = ArrayMesh.new()
	bark.commit(_stump, null)
	return _stump


## A vine's cut end at `c` (radius r): a pale face, slanted a little - or, `splinter`, torn: a ring of jagged spikes.
static func _cut_face(b: Buf, rng: RandomNumberGenerator, c: Vector3, r: float, splinter: bool, h: float) -> void:
	var segs := 14
	var centre := b.add(c + Vector3.UP * (r * 0.05), Vector3.UP, Vector2.ZERO, Color(0, 0, 0, 0))
	var first := b.v.size()
	for s in segs + 1:
		var a := TAU * float(s) / float(segs)
		var lift := 0.0
		if splinter:
			lift = (rng.randf_range(0.2, 1.0) if s % 2 == 0 else rng.randf_range(0.0, 0.25)) * r * 1.4
		var q := c + Vector3(cos(a) * r, lift, sin(a) * r)
		b.add(q, Vector3.UP, Vector2(cos(a) * r, sin(a) * r), Color(0, 0, 0, 0))
	for s in segs:
		b.tri(centre, first + s + 1, first + s)
	if splinter:
		b.smooth(centre, b.idx.size() - segs * 3)


## The length of the felled trunk lying across the field from the stump along FALL_DIR (the site's space: the root at
## the origin), resting on the ground `ground(x, z)` gives (the height under a point, relative to the root), its
## leaves withering (the material's `wither`), broken off at its far end. Two surfaces, as near().
static func fallen(ground: Callable) -> ArrayMesh:
	var p := plan(9)
	var h: float = p.h
	var g: float = p.g
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 3
	var bark := Buf.new()
	var leaves := Buf.new()
	var dir := FALL_DIR.normalized()
	var perp := dir.cross(Vector3.UP)
	var start := girth_at(STUMP_CUT_M, h, g) * 0.5 + 3.0
	var steps := 36
	var strands := 6
	var pitch := 70.0
	var axis_pts := PackedVector3Array()
	var axis_r := PackedFloat32Array()
	for k in steps + 1:
		var s := start + FALLEN_M * float(k) / float(steps)
		var r := girth_at(STUMP_CUT_M + s - start, h, g) * 0.5 * 0.95
		var q := dir * s + perp * sin(s * 0.012 + 0.5) * 6.0
		var gy: float = ground.call(q.x, q.z)
		axis_pts.append(Vector3(q.x, gy + r * 0.72, q.z))
		axis_r.append(r)
	for j in strands:
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		var phase := TAU * float(j) / float(strands)
		for k in axis_pts.size():
			var s := FALLEN_M * float(k) / float(steps)
			var r := axis_r[k]
			var wind := phase + TAU * s / pitch
			var off := (perp * cos(wind) + Vector3.UP * sin(wind)) * r * 0.55
			pts.append(axis_pts[k] + off)
			rad.append(r * 0.5)
		var tile := g * 1.1
		_tube(bark, pts, rad, SIDES, maxf(round(TAU * rad[0] / tile), 1.0), tile, h, false, 0.07, 1.0)
		_cut_face(bark, rng, pts[0] - dir * 0.2, rad[0], j % 2 == 0, h)
		_cut_face(bark, rng, pts[pts.size() - 1], rad[rad.size() - 1], true, h)
	# its leaves: wilting, hanging off it and lying in the grass beside it
	for k in 70:
		var s := rng.randf_range(0.05, 1.0)
		var i := int(s * float(steps))
		var c := axis_pts[i]
		var r := axis_r[i]
		var sg := 1.0 if k % 2 == 0 else -1.0
		var out := (perp * sg + Vector3.UP * rng.randf_range(-0.2, 0.7)).normalized()
		var at := c + out * r * 0.9
		var L := 12.0 * rng.randf_range(0.5, 1.2)
		var lf := {}
		var pet_end := at + out * L * 0.35
		var gy: float = ground.call(pet_end.x, pet_end.z)
		pet_end.y = maxf(pet_end.y - L * 0.2, gy + 0.3)
		var flat := Vector3(out.x, 0, out.z).normalized().rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
		var ldir := (flat - Vector3.UP * rng.randf_range(0.2, 0.7)).normalized()
		var side := ldir.cross(Vector3.UP).normalized()
		lf = {"base": pet_end, "dir": ldir, "side": side, "face": side.cross(ldir).normalized(), "len": L,
			"tint": rng.randf(), "droop": rng.randf_range(0.25, 0.45), "seed": rng.randf() * 10.0, "hf": 0.5}
		_tube(bark, PackedVector3Array([at, (at + pet_end) * 0.5 + Vector3.UP * L * 0.05, pet_end]),
			PackedFloat32Array([L * 0.03, L * 0.025, L * 0.02]), 5, 1.0, L, h, false, 0.0, 0.3)
		_leaf_mesh(leaves, lf, 1.0)
	var mesh := ArrayMesh.new()
	bark.commit(mesh, null)
	leaves.commit(mesh, null)
	return mesh


## For the checks (test_j1_look): the stage's silhouette numbers - {"height" (m, the mesh's top over its root),
## "girth" (m, the rope's diameter one girth up), "spread" (m, the leaves' and side vines' widest reach from the
## axis), "leaves", "vertices"}.
static func silhouette(stage: int) -> Dictionary:
	if stage <= 0:
		return {"height": 0.0, "girth": 0.0, "spread": 0.0, "leaves": 0, "vertices": 0}
	var p := plan(stage)
	var m := near(stage)
	var top := 0.0
	var verts := 0
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		verts += vv.size()
		for q in vv:
			top = maxf(top, q.y)
	var spread := 0.0
	for lf: Dictionary in p.leaves:
		var b: Vector3 = lf.base
		var a := axis(b.y, float(p.h))
		spread = maxf(spread, Vector2(b.x - a.x, b.z - a.z).length() + float(lf.len))
	var g: float = p.g
	return {"height": top, "girth": girth_at(minf(g, float(p.h) * 0.5), float(p.h), g), "spread": spread,
		"leaves": (p.leaves as Array).size(), "vertices": verts}


## Vines creeping over stone (the cloud castle's: the beanstalk's own, come in over the floor and up a pier): each
## path {"pts": PackedVector3Array, "face": the stone's outward normal there} a vine `r0` thick at its start, thinning
## to its tip, with heart leaves about `leaf_m` long along it, lying against the stone. Two surfaces, as near().
static func creeper(paths: Array, r0: float, leaf_m: float, seed_n: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var bark := Buf.new()
	var leaves := Buf.new()
	for path: Dictionary in paths:
		var pts: PackedVector3Array = path.pts
		var face: Vector3 = (path.face as Vector3).normalized()
		if pts.size() < 2:
			continue
		var rad := PackedFloat32Array()
		var total := 0.0
		for i in pts.size():
			if i > 0:
				total += pts[i].distance_to(pts[i - 1])
		var run := 0.0
		for i in pts.size():
			if i > 0:
				run += pts[i].distance_to(pts[i - 1])
			rad.append(maxf(r0 * (1.0 - 0.8 * run / maxf(total, 0.01)), 0.02))
		_tube(bark, pts, rad, 7, 1.0, r0 * 4.0, 400.0, true, 0.0, 0.5)
		var next := leaf_m * 0.3
		run = 0.0
		for i in range(1, pts.size()):
			var seg := pts[i].distance_to(pts[i - 1])
			var t := (pts[i] - pts[i - 1]) / maxf(seg, 0.001)
			while next < run + seg:
				var at := pts[i - 1] + t * (next - run)
				var k := 1.0 - next / maxf(total, 0.01)
				var side := t.cross(face).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
				var dir := (side * 0.8 + t * 0.4 + face * 0.25).normalized()
				var sd := dir.cross(face).normalized()
				var L := leaf_m * rng.randf_range(0.6, 1.2) * lerpf(0.55, 1.0, k)
				var base := at + face * r0 * 0.8 + dir * L * 0.15
				var lf := {"base": base, "dir": dir, "side": sd, "face": sd.cross(dir).normalized(), "len": L,
					"tint": rng.randf(), "droop": rng.randf_range(0.02, 0.12), "seed": rng.randf() * 10.0, "hf": 0.5}
				if (lf.face as Vector3).dot(face) < 0.0:
					lf.side = -sd
					lf.face = -(lf.face as Vector3)
				_tube(bark, PackedVector3Array([at, base]), PackedFloat32Array([r0 * 0.3, r0 * 0.22]), 4, 1.0, L, 400.0,
					false, 0.0, 0.0)
				_leaf_mesh(leaves, lf)
				next += leaf_m * rng.randf_range(0.35, 0.7)
			run += seg
	var mesh := ArrayMesh.new()
	bark.commit(mesh, null)
	leaves.commit(mesh, null)
	return mesh
