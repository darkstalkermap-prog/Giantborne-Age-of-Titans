class_name NatureMeshes
extends RefCounted
## WORLD1: the world's trees, plants and rocks, built from code (tools/builders/nature.gd saves them under
## assets/world/nature/). Every mesh is seeded and so the same on every build.
##   * Firs (fir()): a tapering trunk with a root flare and a slight lean, and whorls of drooping branch cards (the
##     foliage atlas's fir branches: needles on a stem) round it, longer below and shorter toward a leader at the top -
##     the classic spire, layered as a real fir is. Two surfaces: bark and needles.
##   * Broadleaf trees (broadleaf()): a trunk forking into limbs under a crown of leaf-cluster cards on and inside an
##     ellipsoid.
##   * Bushes, ferns, grass clumps, tufts and flowers: a few cards each.
##   * Boulders (boulder()): an icosphere pushed out by noise, flattened below and squashed, for a triplanar stone.
## The foliage cards carry the canopy's rounded normals (out from the crown's axis and up), an ambient occlusion in
## their vertex colour (darker inside and below) and in its alpha how free they are in the wind (0 at the trunk).
## A mesh's height is its own (metres); scenery transforms scale it.

const ATLAS_JSON := "res://assets/world/nature/foliage_atlas.json"

static var _regions := {}


## The foliage atlas's region `key` in UV (x, y, w, h).
static func region(key: String) -> Rect2:
	if _regions.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ATLAS_JSON))
		if typeof(parsed) == TYPE_DICTIONARY:
			_regions = (parsed as Dictionary).get("regions", {})
	var r: Variant = _regions.get(key)
	if typeof(r) != TYPE_ARRAY:
		push_error("NatureMeshes: no atlas region '%s'" % key)
		return Rect2(0, 0, 1, 1)
	return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))


# --------------------------------------------------------------------------- building blocks

## A card strip along `pts` (its spine, root first), `widths` wide at each point, its across direction `side` at
## each point, mapped onto atlas region `reg` (u along the spine 0..1 across the region's x, v across its y).
## `normals`: the rounded normal at each point; `ao`, `free`: vertex colour and wind weight at each point.
static func strip(st: SurfaceTool, pts: Array, widths: Array, sides: Array, reg: Rect2, normals: Array, ao: Array,
		free: Array, along_x := true) -> int:
	var n := pts.size()
	var tris := 0
	for i in n - 1:
		var quad := []
		for k in [i, i + 1]:
			var t := float(k) / float(n - 1)
			var half: Vector3 = (sides[k] as Vector3) * float(widths[k]) * 0.5
			var uv_a: Vector2
			var uv_b: Vector2
			if along_x:
				uv_a = Vector2(reg.position.x + reg.size.x * t, reg.position.y)
				uv_b = Vector2(reg.position.x + reg.size.x * t, reg.position.y + reg.size.y)
			else:
				# the spine up the region (its bottom the root): u across, v from the bottom up
				uv_a = Vector2(reg.position.x, reg.position.y + reg.size.y * (1.0 - t))
				uv_b = Vector2(reg.position.x + reg.size.x, reg.position.y + reg.size.y * (1.0 - t))
			quad.append([(pts[k] as Vector3) - half, uv_a, k])
			quad.append([(pts[k] as Vector3) + half, uv_b, k])
		# quad: a0, b0, a1, b1
		for tri in [[0, 2, 1], [1, 2, 3]]:
			for q: int in tri:
				var v: Array = quad[q]
				var k: int = v[2]
				st.set_normal(normals[k])
				st.set_uv(v[1])
				var c := float(ao[k])
				st.set_color(Color(c, c, c, float(free[k])))
				st.add_vertex(v[0])
			tris += 1
	return tris


## A tapering tube along `spine` (root first) with radii `radii`, `sides` round, bark UVs (u round, v up in metres
## over `v_scale`), ambient occlusion `ao` and wind weight `free` per ring.
static func tube(st: SurfaceTool, spine: Array, radii: Array, sides: int, ao: Array, free: Array, v_scale := 2.0,
		cap := true) -> int:
	var tris := 0
	var rings := []
	var vdist := 0.0
	for k in spine.size():
		var p: Vector3 = spine[k]
		var dir: Vector3
		if k < spine.size() - 1:
			dir = ((spine[k + 1] as Vector3) - p).normalized()
		else:
			dir = (p - (spine[k - 1] as Vector3)).normalized()
		if k > 0:
			vdist += p.distance_to(spine[k - 1])
		var ref := Vector3.RIGHT if absf(dir.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
		var a := dir.cross(ref).normalized()
		var b := dir.cross(a).normalized()
		var ring := []
		for s in sides + 1:
			var ang := TAU * float(s) / float(sides)
			var nrm := (a * cos(ang) + b * sin(ang)).normalized()
			ring.append([p + nrm * float(radii[k]), nrm, Vector2(float(s) / float(sides) * maxf(1.0, round(float(radii[0]) * 4.0)), vdist / v_scale)])
		rings.append(ring)
	for k in spine.size() - 1:
		for s in sides:
			var q := [rings[k][s], rings[k][s + 1], rings[k + 1][s], rings[k + 1][s + 1]]
			var ks := [k, k, k + 1, k + 1]
			for tri in [[0, 2, 1], [1, 2, 3]]:
				for i: int in tri:
					st.set_normal(q[i][1])
					st.set_uv(q[i][2])
					var c := float(ao[ks[i]])
					st.set_color(Color(c, c, c, float(free[ks[i]])))
					st.add_vertex(q[i][0])
				tris += 1
	return tris


static func _commit(surfaces: Array) -> ArrayMesh:
	## surfaces: [[SurfaceTool, Material, tangents?], ...]
	var mesh := ArrayMesh.new()
	for s: Array in surfaces:
		var st := s[0] as SurfaceTool
		st.index()
		if bool(s[2]):
			st.generate_tangents()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, s[1] as Material)
	return mesh


# --------------------------------------------------------------------------- trees

## A fir `height` metres tall (trunk radius at the foot `r0`), from `seed`; `bark` and `needles` its materials.
## `bare` is the share of the trunk below the lowest whorl; `dense` scales the branches per whorl.
static func fir(seed: int, height: float, r0: float, bark: Material, needles: Material, bare := 0.16, dense := 1.0, wide := 1.0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_n := SurfaceTool.new()
	st_n.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * height * 0.012
	var axis := func(y: float) -> Vector3:
		var t := y / height
		return lean * t * t + Vector3(0, y, 0)
	var radius := func(y: float) -> float:
		var t := clampf(y / height, 0.0, 1.0)
		return r0 * pow(1.0 - t, 0.85) * (1.0 + 0.45 * exp(-y / (r0 * 1.6))) + 0.02
	# the trunk
	var spine := []
	var radii := []
	var ao := []
	var free := []
	var rings := 9
	for k in rings + 1:
		var y := height * 0.97 * float(k) / float(rings) - 0.3 * float(k == 0)
		spine.append(axis.call(maxf(y, -0.3)))
		radii.append(radius.call(maxf(y, 0.0)))
		ao.append(lerpf(0.55, 1.0, minf(1.0, y / (height * 0.35))))
		free.append(pow(float(k) / float(rings), 2.0) * 0.35)
	tube(st_b, spine, radii, 8 if r0 >= 0.25 else 6, ao, free, 2.4)
	# the whorls
	var y0 := height * bare
	var whorls := int(round(clampf(height * 0.9, 7.0, 20.0)))
	var regs := [region("fir_a"), region("fir_b")]
	var lmax := height * 0.3
	var az0 := rng.randf() * TAU
	for w in whorls:
		var t := float(w) / float(whorls - 1)
		var y := lerpf(y0, height * 0.9, pow(t, 0.92)) + rng.randf_range(-0.15, 0.15) * height / float(whorls)
		var nb := int(round(lerpf(6.0, 4.0, t) * dense))
		var length := lmax * pow(1.0 - t, 0.8) * rng.randf_range(0.85, 1.1) + height * 0.035
		az0 += 2.39996
		for j in nb:
			var az := az0 + TAU * float(j) / float(nb) + rng.randf_range(-0.25, 0.25)
			var out := Vector3(cos(az), 0, sin(az))
			var base: Vector3 = axis.call(y) + out * float(radius.call(y)) * 0.6
			var lift := lerpf(-0.12, 0.28, t)   # low branches droop, the young ones near the top reach up
			var droop := lerpf(0.34, 0.08, t)
			var l := length * rng.randf_range(0.85, 1.12)
			var p1 := base + out * l * 0.5 + Vector3.UP * l * (lift * 0.5 - 0.03)
			var p2 := base + out * l + Vector3.UP * l * (lift - droop)
			var side := out.cross(Vector3.UP).normalized()
			# roll the card about its branch a little
			var roll := rng.randf_range(-0.3, 0.3)
			var up_c := out.cross(side)
			side = (side * cos(roll) + up_c * sin(roll)).normalized()
			var wdt := l * 0.52 * wide
			var nrm_at := func(p: Vector3) -> Vector3:
				var c: Vector3 = axis.call(p.y)
				return ((p - c).normalized() * 0.8 + Vector3.UP * 0.55).normalized()
			var shade := lerpf(0.62, 1.0, t)
			strip(st_n, [base, p1, p2], [wdt * 0.55, wdt, wdt * 0.8], [side, side, side],
				regs[rng.randi() % 2], [nrm_at.call(base), nrm_at.call(p1), nrm_at.call(p2)],
				[shade * 0.55, shade * 0.85, shade], [0.0, 0.45, 1.0])
			# every other branch a steeper second card, for depth seen from the side
			if j % 2 == 0 and t < 0.85 and wide <= 1.0:
				var side2 := (out.cross(Vector3.UP).normalized() * cos(1.1) + up_c * sin(1.1)).normalized()
				var q1 := base + out * l * 0.45 + Vector3.UP * l * (lift * 0.4)
				var q2 := base + out * l * 0.85 + Vector3.UP * l * (lift - droop * 0.8)
				strip(st_n, [base, q1, q2], [wdt * 0.4, wdt * 0.75, wdt * 0.6], [side2, side2, side2],
					regs[rng.randi() % 2], [nrm_at.call(base), nrm_at.call(q1), nrm_at.call(q2)],
					[shade * 0.5, shade * 0.78, shade * 0.92], [0.0, 0.4, 0.9])
	# the leader: two crossed upright cards over the top
	var top: Vector3 = axis.call(height * 0.86)
	var tip: Vector3 = axis.call(height * 1.02)
	for k in 2:
		var s := Vector3(cos(k * PI * 0.5 + 0.4), 0, sin(k * PI * 0.5 + 0.4))
		var nr := (s.cross(Vector3.UP) + Vector3.UP).normalized()
		strip(st_n, [top, (top + tip) * 0.5, tip], [height * 0.09, height * 0.08, height * 0.04], [s, s, s],
			regs[1], [nr, nr, Vector3.UP], [0.95, 1.0, 1.0], [0.3, 0.6, 0.9])
	return _commit([[st_b, bark, true], [st_n, needles, false]])


## WORLD1 far LOD: a tree's crown as one closed, opaque hull (no alpha-tested cards: a far tree costs a few dozen
## triangles drawn once, not a heap of overlapping cards): a fir's tiers of jagged, drooping skirts up its spire, or a
## broadleaf's lumpy ellipsoid; the trunk below as a few-sided tube. `crown` draws the hull (nature_crown.gdshader).
## Built from the same seed and measures as fir() / broadleaf(), so it stands where its near twin's crown stood.
static func fir_hull(seed: int, height: float, r0: float, bark: Material, crown: Material, bare := 0.16) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 101
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_c := SurfaceTool.new()
	st_c.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y0 := height * bare
	tube(st_b, [Vector3(0, -0.3, 0), Vector3(0, y0 + 1.0, 0)], [r0 * 1.2, r0 * 0.8], 5, [0.55, 0.7], [0.0, 0.05], 2.4)
	var tiers := 5
	var lmax := height * 0.3 + height * 0.035
	var sides := 14
	for k in tiers:
		var t0 := float(k) / float(tiers)
		var t1 := float(k + 1) / float(tiers)
		var yb := lerpf(y0, height * 0.86, t0) - height * 0.03
		var yt := lerpf(y0, height * 0.86, t1) + height * 0.1
		if k == tiers - 1:
			yt = height * 1.0
		var rb := lmax * pow(1.0 - t0 * 0.92, 0.8)
		var droop := lerpf(0.3, 0.1, t0) * rb
		var shade := lerpf(0.6, 1.0, t0)
		var top := Vector3(0, yt, 0)
		var ring := []
		for j in sides:
			var a := TAU * float(j) / float(sides) + rng.randf_range(-0.12, 0.12)
			var r := rb * (1.0 if j % 2 == 0 else rng.randf_range(0.62, 0.8)) * rng.randf_range(0.88, 1.08)
			var y := yb - droop * (r / rb)
			ring.append(Vector3(cos(a) * r, y, sin(a) * r))
		var under := Vector3(0, yb + (yt - yb) * 0.18, 0)
		for j in sides:
			var a: Vector3 = ring[j]
			var b: Vector3 = ring[(j + 1) % sides]
			# the skirt's upper face (out and up) and its underside (back in to the trunk, darker)
			_hull_tri(st_c, top, b, a, shade, Vector3(0, 0, 0))
			_hull_tri(st_c, under, a, b, shade * 0.55, Vector3(0, 0, 0))
	return _commit([[st_b, bark, true], [st_c, crown, false]])


static func broadleaf_hull(seed: int, height: float, r0: float, bark: Material, crown: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var fork := height * rng.randf_range(0.32, 0.4)
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * height * 0.03
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	tube(st_b, [Vector3(0, -0.3, 0), Vector3(0, fork * 1.2, 0) + lean], [r0 * 1.4, r0 * 0.75], 5, [0.5, 0.85], [0.0, 0.1], 2.2)
	var st_c := SurfaceTool.new()
	st_c.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre := Vector3(0, height * 0.62, 0) + lean
	var rx := height * rng.randf_range(0.3, 0.36) * 1.08
	var ry := height * 0.3 * 1.08
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 1.6
	var ico := ico_sphere(1)
	var verts: PackedVector3Array = ico[0]
	var idx: PackedInt32Array = ico[1]
	var moved := []
	for v: Vector3 in verts:
		var k := 1.0 + 0.22 * noise.get_noise_3dv(v)
		var p := Vector3(v.x * rx, v.y * ry * (0.75 if v.y < 0.0 else 1.0), v.z * rx) * k
		moved.append(centre + p)
	for i in range(0, idx.size(), 3):
		var a: Vector3 = moved[idx[i]]
		var b: Vector3 = moved[idx[i + 1]]
		var c: Vector3 = moved[idx[i + 2]]
		var mid := (a + b + c) / 3.0
		var shade := lerpf(0.55, 1.0, clampf((mid.y - centre.y) / ry * 0.5 + 0.6, 0.0, 1.0))
		_hull_tri(st_c, a, b, c, shade, centre)
	return _commit([[st_b, bark, true], [st_c, crown, false]])


## One hull triangle (wound outward from the crown's axis, or from `centre` when it is not zero): flat per face, its
## normal rounded out and up as the cards' are; `shade` its ambient occlusion.
static func _hull_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, shade: float, centre: Vector3) -> void:
	var nrm := (b - a).cross(c - a).normalized()
	var mid := (a + b + c) / 3.0
	var out := mid - centre
	if centre == Vector3.ZERO:
		out = Vector3(mid.x, 0.0, mid.z)
	# (Godot draws clockwise faces: (b - a) x (c - a) points into the hull)
	if nrm.dot(out) > 0.0:
		var t := b
		b = c
		c = t
		nrm = -nrm
	var rounded := (out.normalized() * 0.75 + Vector3.UP * 0.5 - nrm * 0.3).normalized()
	for v: Vector3 in [a, b, c]:
		st.set_normal(rounded)
		st.set_uv(Vector2.ZERO)
		st.set_color(Color(shade, shade, shade, 0.0))
		st.add_vertex(v)


## A broadleaf tree `height` metres tall: a trunk forking into three or four limbs under a crown of leaf clusters.
static func broadleaf(seed: int, height: float, r0: float, bark: Material, leaves: Material, dense := 1.0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_l := SurfaceTool.new()
	st_l.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fork := height * rng.randf_range(0.32, 0.4)
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * height * 0.03
	var trunk := [Vector3(0, -0.3, 0), Vector3(0, fork * 0.35, 0) + lean * 0.3, Vector3(0, fork * 0.75, 0) + lean * 0.7,
		Vector3(0, fork, 0) + lean]
	tube(st_b, trunk, [r0 * 1.45, r0 * 1.05, r0 * 0.92, r0 * 0.8], 8, [0.5, 0.7, 0.85, 0.9], [0.0, 0.0, 0.05, 0.1], 2.2)
	var centre := Vector3(0, height * 0.62, 0) + lean
	var rx := height * rng.randf_range(0.3, 0.36)
	var ry := height * 0.3
	var limbs := 3 + rng.randi() % 2
	var az0 := rng.randf() * TAU
	for k in limbs:
		var az := az0 + TAU * float(k) / float(limbs) + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(az), 0, sin(az))
		var a: Vector3 = trunk[3]
		var b := a + out * rx * 0.35 + Vector3.UP * height * 0.14
		var c := centre + out * rx * 0.62 + Vector3.UP * ry * rng.randf_range(-0.1, 0.35)
		tube(st_b, [a, b, c], [r0 * 0.62, r0 * 0.42, r0 * 0.18], 6, [0.8, 0.75, 0.7], [0.1, 0.4, 0.7], 2.2)
	var regs := [region("leaves_a"), region("leaves_b"), region("leaves_c")]
	var cards := int(round(height * 7.0 * dense))
	for i in cards:
		# a Fibonacci point on the ellipsoid, the bottom cap left open (the crown's underside)
		var fy := 1.0 - 1.6 * (float(i) + 0.5) / float(cards)
		var rr := sqrt(maxf(0.0, 1.0 - fy * fy))
		var th := float(i) * 2.39996 + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(th) * rr, fy, sin(th) * rr)
		var depth := rng.randf_range(0.62, 1.0) if i % 4 != 0 else rng.randf_range(0.3, 0.6)
		var p := centre + Vector3(dir.x * rx, dir.y * ry, dir.z * rx) * depth
		var nrm := Vector3(dir.x / rx, dir.y / ry, dir.z / rx).normalized()
		nrm = (nrm + Vector3.UP * 0.25).normalized()
		var size := height * rng.randf_range(0.16, 0.24) / sqrt(dense)
		# the card faces out, rolled at random, tipped down a little
		var facing := (dir + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.5, 0.5))).normalized()
		var ref := Vector3.UP if absf(facing.y) < 0.9 else Vector3.RIGHT
		var u := facing.cross(ref).normalized()
		var v := facing.cross(u).normalized()
		var roll := rng.randf() * TAU
		var su := u * cos(roll) + v * sin(roll)
		var sv := facing.cross(su).normalized()
		var p0 := p - sv * size * 0.5
		var p1 := p + sv * size * 0.5
		var shade := lerpf(0.55, 1.0, clampf((dir.y + 0.6) / 1.4, 0.0, 1.0)) * lerpf(0.7, 1.0, depth)
		strip(st_l, [p0, p1], [size, size], [su, su], regs[rng.randi() % 3], [nrm, nrm], [shade, shade], [0.6, 1.0], false)
	return _commit([[st_b, bark, true], [st_l, leaves, false]])


## A bush about `size` metres across: leaf cards on a low dome.
static func bush(seed: int, size: float, leaves: Material, keys := ["leaves_a", "leaves_b", "leaves_c"]) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cards := 16
	var r := size * 0.5
	for i in cards:
		var fy := 1.0 - 1.1 * (float(i) + 0.5) / float(cards)
		var rr := sqrt(maxf(0.0, 1.0 - fy * fy))
		var th := float(i) * 2.39996
		var dir := Vector3(cos(th) * rr, maxf(fy, -0.1), sin(th) * rr)
		var p := Vector3(dir.x * r, dir.y * r * 0.75 + r * 0.35, dir.z * r) * rng.randf_range(0.55, 0.95)
		var nrm := (dir + Vector3.UP * 0.4).normalized()
		var s := size * rng.randf_range(0.42, 0.6)
		var facing := (dir + Vector3(rng.randf_range(-0.4, 0.4), 0.2, rng.randf_range(-0.4, 0.4))).normalized()
		var su := facing.cross(Vector3.UP if absf(facing.y) < 0.9 else Vector3.RIGHT).normalized()
		var roll := rng.randf() * TAU
		su = (su * cos(roll) + facing.cross(su) * sin(roll)).normalized()
		var sv := facing.cross(su).normalized()
		var shade := lerpf(0.55, 1.0, clampf(dir.y + 0.4, 0.0, 1.0))
		strip(st, [p - sv * s * 0.5, p + sv * s * 0.5], [s, s], [su, su], region(keys[rng.randi() % keys.size()]),
			[nrm, nrm], [shade, shade], [0.3, 0.8], false)
	return _commit([[st, leaves, false]])


## A fern: `fronds` arching fronds about `size` metres long round a crown.
static func fern(seed: int, size: float, mat: Material, fronds := 7) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var regs := [region("fern_a"), region("fern_b")]
	for i in fronds:
		var az := TAU * float(i) / float(fronds) + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(az), 0, sin(az))
		var l := size * rng.randf_range(0.75, 1.1)
		var rise := rng.randf_range(0.5, 0.85)
		var pts := [Vector3(0, 0.02, 0), out * l * 0.3 + Vector3.UP * l * rise * 0.55, out * l * 0.65 + Vector3.UP * l * rise * 0.6,
			out * l + Vector3.UP * l * rise * 0.25]
		var side := out.cross(Vector3.UP).normalized()
		var tilt := rng.randf_range(-0.35, 0.35)
		side = (side * cos(tilt) + Vector3.UP * sin(tilt)).normalized()
		var nr := (Vector3.UP * 0.8 + out * 0.4).normalized()
		strip(st, pts, [l * 0.12, l * 0.3, l * 0.28, l * 0.12], [side, side, side, side], regs[i % 2],
			[nr, nr, nr, nr], [0.6, 0.85, 1.0, 1.0], [0.0, 0.35, 0.7, 1.0], false)
	return _commit([[st, mat, false]])


## A clump of crossed cards `w` wide and `h` tall from atlas regions `keys` (grass, tufts, flowers).
static func clump(seed: int, w: float, h: float, mat: Material, keys: Array, cards := 3) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in cards:
		var az := PI * float(i) / float(cards) + rng.randf_range(-0.2, 0.2)
		var side := Vector3(cos(az), 0, sin(az))
		var off := Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15)) * w
		var lean := side.cross(Vector3.UP) * rng.randf_range(-0.15, 0.15) * h
		var nr := (side.cross(Vector3.UP).normalized() * 0.3 + Vector3.UP).normalized()
		var ww := w * rng.randf_range(0.8, 1.1)
		strip(st, [off, off + Vector3.UP * h * 0.5 + lean * 0.4, off + Vector3.UP * h + lean], [ww, ww, ww], [side, side, side],
			region(keys[rng.randi() % keys.size()]), [nr, nr, nr], [0.0, 0.6, 1.0], [0.0, 0.5, 1.0], false)
	return _commit([[st, mat, false]])


# --------------------------------------------------------------------------- rocks

## A boulder about 1 m across (scale it): an icosphere pushed out by noise, flattened at its foot and squashed.
static func boulder(seed: int, mat: Material, squash := 0.7) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.1
	noise.fractal_octaves = 3
	var verts := ico_sphere(2)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri_v: PackedVector3Array = verts[0]
	var idx: PackedInt32Array = verts[1]
	var moved := PackedVector3Array()
	moved.resize(tri_v.size())
	for i in tri_v.size():
		var d := tri_v[i]
		var r := 0.5 * (1.0 + 0.32 * noise.get_noise_3dv(d * 1.3) + 0.08 * noise.get_noise_3dv(d * 4.0 + Vector3(7, 3, 1)))
		var p := d * r
		p.y *= squash
		# a flat-ish bed where it sits
		if p.y < -0.12:
			p.y = -0.12 + (p.y + 0.12) * 0.25
		moved[i] = p
	for k in idx.size():
		st.add_vertex(moved[idx[k]])
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


## An icosphere of `subdiv` subdivisions: [vertices (unit), indices].
static func ico_sphere(subdiv: int) -> Array:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v := PackedVector3Array([Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)])
	for i in v.size():
		v[i] = v[i].normalized()
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6],
		[7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for s in subdiv:
		var mids := {}
		var nf := []
		for tri: Array in f:
			var m := []
			for e in 3:
				var a: int = tri[e]
				var b: int = tri[(e + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not mids.has(key):
					v.append(((v[a] + v[b]) * 0.5).normalized())
					mids[key] = v.size() - 1
				m.append(mids[key])
			nf.append([tri[0], m[0], m[2]])
			nf.append([tri[1], m[1], m[0]])
			nf.append([tri[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		f = nf
	var idx := PackedInt32Array()
	for tri: Array in f:
		# counter-clockwise seen from outside, as Godot's front faces are clockwise: flip
		idx.append(tri[0])
		idx.append(tri[2])
		idx.append(tri[1])
	return [v, idx]


# --------------------------------------------------------------------------- cliffs

## The cliffs of a set of boxes (AABBs, their foot on the ground) as one rock mesh: every face but the foot broken into
## a grid of about `cell_m` metres, pushed in and out by noise (bulges, buttresses and ledges in strata), the top's
## displacement small; vertices on a shared edge of two faces move alike, so the mass stays closed. Faces in
## `skip_normals` on the rim of `bounds` (outward, at the map's edge) are left out. `amp_k` scales the relief.
static func cliffs(boxes: Array, seed: int, mat: Material, bounds := Rect2(), cell_m := 2.6, amp_k := 1.0) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.045
	noise.fractal_octaves = 3
	var ledge := FastNoiseLite.new()
	ledge.seed = seed + 7
	ledge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ledge.frequency = 0.02
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: AABB in boxes:
		var lo := b.position - Vector3(0, 1.0, 0)
		var hi := b.end
		var amp := clampf(minf(b.size.x, b.size.z) * 0.12, 0.6, 2.8) * amp_k
		# faces: normal, u axis, v axis
		var faces := [[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
			[Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP],
			[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD]]
		for fc: Array in faces:
			var n: Vector3 = fc[0]
			var u_ax: Vector3 = fc[1]
			var v_ax: Vector3 = fc[2]
			var centre := (lo + hi) * 0.5 + n * ((hi - lo) * 0.5).dot(n.abs())
			if bounds.has_area() and n.y == 0.0:
				var c2 := Vector2(centre.x, centre.z)
				var out := Vector2(n.x, n.z)
				var edge := (c2.x <= bounds.position.x + 0.5 and out.x < 0.0) or (c2.x >= bounds.end.x - 0.5 and out.x > 0.0) \
					or (c2.y <= bounds.position.y + 0.5 and out.y < 0.0) or (c2.y >= bounds.end.y - 0.5 and out.y > 0.0)
				if edge:
					continue
			# a face buried in another box (a crest standing on its hill) is never seen
			var buried := false
			for other: AABB in boxes:
				if other != b and other.grow(0.05).has_point(centre + n * 0.5) and _face_inside(other.grow(0.05), centre, u_ax, v_ax, hi - lo):
					buried = true
					break
			if buried:
				continue
			var u_len := (hi - lo).dot(u_ax.abs())
			var v_len := (hi - lo).dot(v_ax.abs())
			var nu := maxi(1, int(ceil(u_len / cell_m)))
			# (the faces' rows a little taller than their columns: the strata run along them)
			var nv := maxi(1, int(ceil(v_len / (cell_m * (1.35 if n.y == 0.0 else 1.0)))))
			var grid := []
			for j in nv + 1:
				var row := []
				for i in nu + 1:
					var p := centre + u_ax * (float(i) / float(nu) - 0.5) * u_len + v_ax * (float(j) / float(nv) - 0.5) * v_len
					row.append(_cliff_point(p, lo, hi, amp, noise, ledge))
				grid.append(row)
			for j in nv:
				for i in nu:
					var a: Vector3 = grid[j][i]
					var bb: Vector3 = grid[j][i + 1]
					var c: Vector3 = grid[j + 1][i]
					var d: Vector3 = grid[j + 1][i + 1]
					# wind so the face is seen from outside
					for tri in [[a, c, bb], [bb, c, d]]:
						var nrm := ((tri[1] as Vector3) - (tri[0] as Vector3)).cross((tri[2] as Vector3) - (tri[0] as Vector3))
						if nrm.dot(n) > 0.0:
							tri = [tri[0], tri[2], tri[1]]
						for q: Vector3 in tri:
							st.add_vertex(q)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)
	return mesh


## True when the face (centre, axes, the box's size) lies inside `box` corner to corner.
static func _face_inside(box: AABB, centre: Vector3, u_ax: Vector3, v_ax: Vector3, size: Vector3) -> bool:
	var hu := u_ax * size.dot(u_ax.abs()) * 0.5
	var hv := v_ax * size.dot(v_ax.abs()) * 0.5
	for c: Vector3 in [centre - hu - hv, centre + hu - hv, centre - hu + hv, centre + hu + hv]:
		if not box.has_point(c):
			return false
	return true


## A point of a cliff box's surface moved by the relief: outward (the sum of the normals of the faces it lies on, so a
## shared edge moves alike) by a noise in strata, the foot row not lifted, the top only a little.
static func _cliff_point(p: Vector3, lo: Vector3, hi: Vector3, amp: float, noise: FastNoiseLite, ledge: FastNoiseLite) -> Vector3:
	var e := 0.01
	var dir := Vector3.ZERO
	if absf(p.x - lo.x) < e:
		dir.x -= 1.0
	if absf(p.x - hi.x) < e:
		dir.x += 1.0
	if absf(p.z - lo.z) < e:
		dir.z -= 1.0
	if absf(p.z - hi.z) < e:
		dir.z += 1.0
	var top := absf(p.y - hi.y) < e
	if dir == Vector3.ZERO and not top:
		return p
	# (stretched up the face: buttresses and gullies run down a cliff more than across it)
	var f := noise.get_noise_3d(p.x, p.y * 0.35, p.z) * 0.5 + 0.5
	# strata: ledges that run along the face, a band every few metres, wandering in height
	var band := sin((p.y + ledge.get_noise_2d(p.x, p.z) * 9.0) * 0.9) * 0.5 + 0.5
	# (mostly inward: the collision is the box, and the rock should not stand far out over the walkable ground)
	var push := (f * 0.75 + band * 0.25 - 0.45) * amp
	var out := p
	if dir != Vector3.ZERO:
		out += dir.normalized() * push
		# the faces lean back a little toward the top, as a weathered cliff does
		out += dir.normalized() * -amp * 0.4 * clampf((p.y - lo.y) / maxf(1.0, hi.y - lo.y), 0.0, 1.0)
	if top:
		# the rim rises and falls (only up: what stands on a top is never left floating)
		out.y += f * amp * 0.7
	elif p.y > lo.y + 0.01:
		out.y += (noise.get_noise_3d(p.x + 31.0, p.y, p.z) * 0.5) * amp * 0.3
	return out
