class_name JackClouds
extends RefCounted
## J1 (docs/systems/J1.md): the beanstalk story's clouds - the cumulus bank the cloud castle stands in, the cloud the
## stalk's top vanishes into at its last stages, and chapter 6's storm. A bank is one merged mesh of lumpy puffs
## (ellipsoids, their bottoms flattened where a puff is a base puff: a cumulus's flat base), drawn in one call by
## assets/shaders/jack_cloud.gdshader, which lights it from the sun as weather is lit: cream-white tops, a bright
## sunward side, a soft blue-grey underside, thin soft edges.
##
## A puff: {"c": centre, "r": radii (Vector3), "flat": how far under its centre the base is cut (share of r.y; 1 none),
## "h": where it sits in the bank (0 its base .. 1 its top), "op": its opacity (mist under 1)}.
## Vertex COLOR: r its place in the bank, g its opacity, b a random per puff (the shader's variety).

const SHADER := "res://assets/shaders/jack_cloud.gdshader"
const RINGS := 11
const SEGS := 20


## One mesh of every puff in `puffs` (seeded lumps from `seed_n`).
static func bank(puffs: Array, seed_n: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for pf: Dictionary in puffs:
		var centre: Vector3 = pf.c
		var r: Vector3 = pf.r
		var flat := float(pf.get("flat", 1.0))
		var col := Color(float(pf.get("h", 0.5)), float(pf.get("op", 1.0)), rng.randf(), 1.0)
		var ph := Vector3(rng.randf_range(0, 6.3), rng.randf_range(0, 6.3), rng.randf_range(0, 6.3))
		var base := v.size()
		for ri in RINGS + 1:
			var lat := PI * float(ri) / float(RINGS) - PI * 0.5
			for s in SEGS + 1:
				var lon := TAU * float(s) / float(SEGS)
				var d := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
				# lumps: a cauliflower of smaller swellings over the puff
				var lump := 1.0 + 0.13 * sin(d.x * 4.1 + ph.x) * sin(d.y * 3.7 + ph.y) + 0.08 * sin(d.z * 6.3 + ph.z + d.x * 2.0)
				var p := Vector3(d.x * r.x, d.y * r.y, d.z * r.z) * lump
				var nn := Vector3(d.x / r.x, d.y / r.y, d.z / r.z).normalized()
				if p.y < -flat * r.y:
					p.y = -flat * r.y - (p.y + flat * r.y) * 0.08
					nn = (nn + Vector3.DOWN * 2.0).normalized()
				v.append(centre + p)
				n.append(nn)
				c.append(col)
		for ri in RINGS:
			for s in SEGS:
				var a := base + ri * (SEGS + 1) + s
				var b := a + SEGS + 1
				idx.append_array([a, a + 1, b, a + 1, b + 1, b])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	if not v.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


## A cloud material: `dark` 1 the storm's slate clouds, else the fair-weather bank.
## `clear_of_fog` (FIX2): drawn without the world's fog - the banks heaped round the giant's home far below it
## (HomeSky), which the fog turned hazy far out (the sea of clouds under them is fog-free too).
static func material(dark := 0.0, opacity := 1.0, clear_of_fog := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _clear_shader() if clear_of_fog else load(SHADER) as Shader
	m.set_shader_parameter("dark", dark)
	m.set_shader_parameter("opacity", opacity)
	return m


## FIX2: the cloud shader with fog_disabled added to its render mode (made once a run).
static func _clear_shader() -> Shader:
	if _clear == null:
		var base := load(SHADER) as Shader
		_clear = Shader.new()
		_clear.code = base.code.replace("unshaded;", "unshaded, fog_disabled;")
	return _clear


static var _clear: Shader = null


## Points the material's light at the level's sun (the first DirectionalLight3D in `tree`), when there is one.
static func light_from_sun(m: ShaderMaterial, tree: SceneTree) -> void:
	if m == null or tree == null:
		return
	for n in tree.root.find_children("*", "DirectionalLight3D", true, false):
		var sun := n as DirectionalLight3D
		if sun == null or not sun.visible:
			continue
		m.set_shader_parameter("sun_dir", sun.global_transform.basis.z.normalized())
		m.set_shader_parameter("sun_color", Color(sun.light_color, 1.0))
		return


## A cumulus bank of puffs over the rectangle `lo`..`hi` (x, z) with its flat base at `base_y`, heaped to about
## `top_y` round its rim (`rim_heap` 0..1: how much higher the rim is than the middle), plus a few loose puffs
## drifting out from it. Returns the puffs (bank() makes the mesh).
static func cumulus(lo: Vector2, hi: Vector2, base_y: float, top_y: float, rng: RandomNumberGenerator,
		count := 40, rim_heap := 0.6) -> Array:
	var out: Array = []
	var cx := (lo.x + hi.x) * 0.5
	var cz := (lo.y + hi.y) * 0.5
	var ex := (hi.x - lo.x) * 0.5
	var ez := (hi.y - lo.y) * 0.5
	var depth := top_y - base_y
	# the base: wide, flat-bottomed puffs under everything
	var base_n := maxi(count / 3, 4)
	for k in base_n:
		var a := TAU * float(k) / float(base_n) + rng.randf_range(-0.2, 0.2)
		var rr := rng.randf_range(0.35, 0.95)
		var c := Vector3(cx + cos(a) * ex * rr, base_y + depth * 0.22, cz + sin(a) * ez * rr)
		var rad := Vector3(rng.randf_range(0.32, 0.5) * ex, depth * rng.randf_range(0.28, 0.38), rng.randf_range(0.35, 0.55) * ez)
		out.append({"c": c, "r": rad, "flat": 0.62, "h": 0.15, "op": 1.0})
	out.append({"c": Vector3(cx, base_y + depth * 0.2, cz), "r": Vector3(ex * 0.8, depth * 0.3, ez * 0.8), "flat": 0.6,
		"h": 0.1, "op": 1.0})
	# the heaps round the rim, higher where the rim is, crowned with smaller puffs
	var rim_n := maxi(count - base_n, 6)
	for k in rim_n:
		var a := TAU * float(k) / float(rim_n) + rng.randf_range(-0.12, 0.12)
		var edge := Vector2(cos(a) * ex, sin(a) * ez)
		var rr := rng.randf_range(0.92, 1.18)
		var rise := rng.randf_range(0.35, 1.0) * lerpf(0.45, 1.0, rim_heap)
		var s := rng.randf_range(0.11, 0.2) * maxf(ex, ez)
		var c := Vector3(cx + edge.x * rr, base_y + depth * (0.35 + 0.45 * rise), cz + edge.y * rr)
		out.append({"c": c, "r": Vector3(s * 1.25, s * rng.randf_range(0.75, 1.0), s * 1.15), "flat": 0.7, "h": 0.4 + 0.45 * rise,
			"op": 1.0})
		if rng.randf() < 0.55:
			var s2 := s * rng.randf_range(0.45, 0.7)
			out.append({"c": c + Vector3(rng.randf_range(-0.4, 0.4) * s, s * 0.75, rng.randf_range(-0.4, 0.4) * s),
				"r": Vector3(s2, s2 * 0.9, s2), "flat": 1.0, "h": 0.85 + 0.15 * rise, "op": 1.0})
	return out
