class_name JackPond
extends Node3D
## J1 (docs/systems/J1.md): the millpond west of Millford (chapter 2: the giant scoops the sprout's water from it).
## A field pond, not a disc: its outline wanders (outline(): a few slow waves on its radius, longer one way than the
## other), the water stands a little over the field in it, held by a low bank of trodden mud that slopes off into
## the grass, darker and wet at the waterline (the world water's look: storm_water_shore.gdshader, the same that
## draws the Stormstair's pools and the Rimeglass tarn, its "depth" deepening toward the middle); flat stones half
## sunk in the bank, clumps of reeds and rushes round two thirds of it (none on the side facing the stalk, where a
## giant walks in), a few lily pads.
## Wading: the pond is in the group WADE_GROUP; GiantTrail asks wade_surface() for the water over a point, so a
## giant's legs ring and splash in it as in any water. It is no storm water (StormWater: no rules of the storms
## or the titans' shocks run through it), only a pond.

const WADE_GROUP := "wade_water"
## The pond's water over its bed in the middle, as drawn (m): the shader deepens its colour toward the middle.
const LOOK_DEPTH_M := 1.6
## How high the water stands over the lowest of the field under its outline (m), and the bank over the water.
const OVER_FIELD_M := 0.45
const BANK_OVER_M := 0.28
const RINGS := 9
const SEGS := 64

var centre := Vector3.ZERO
var radius := 11.0
var surface_y := 0.0

var _ground := Callable()
var _o := Vector3.ZERO


## Builds the pond round `c` (its middle, x and z), `r` its mean radius; `ground(x, z)` the field's height.
func build(c: Vector3, r: float, ground: Callable) -> void:
	name = "Millpond"
	centre = c
	radius = r
	_ground = ground
	add_to_group(WADE_GROUP)
	_o = global_position if is_inside_tree() else position
	var low := INF
	for k in 32:
		var a := TAU * float(k) / 32.0
		var e := edge(a)
		low = minf(low, float(ground.call(e.x, e.z)))
	surface_y = low + OVER_FIELD_M
	_water()
	_bank()
	_stones()
	_reeds()
	_lilies()


## The outline's radius at angle `a` (round the middle, x toward +x).
func outline(a: float) -> float:
	return radius * (1.0 + 0.16 * sin(2.0 * a + 0.7) + 0.08 * sin(3.0 * a + 2.1) + 0.045 * sin(5.0 * a + 0.4))


func edge(a: float, u := 1.0) -> Vector3:
	var rr := outline(a) * u
	return Vector3(centre.x + cos(a) * rr, 0.0, centre.z + sin(a) * rr)


## The water's surface over world point `p` (NAN outside the pond).
func wade_surface(p: Vector3) -> float:
	var d := Vector2(p.x - centre.x, p.z - centre.z)
	if d.length() > outline(atan2(d.y, d.x)):
		return NAN
	return surface_y


# --------------------------------------------------------------------------- the look

func _water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for ri in RINGS + 1:
		var u := pow(float(ri) / float(RINGS), 0.7)
		var row: Array = []
		for k in SEGS:
			var a := TAU * float(k) / float(SEGS)
			var e := edge(a, u)
			var g := float(_ground.call(e.x, e.z))
			# its colour's depth: the real water near the bank, a bowl's toward the middle
			var look := surface_y - g
			if look > 0.0:
				look = maxf(look, LOOK_DEPTH_M * (1.0 - u * u))
			row.append([Vector3(e.x, surface_y + 0.03, e.z) - _o, Vector2(look, u * 1.0)])
		grid.append(row)
	_grid_into(st, grid)
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	st.generate_normals()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load(StormWater.SHORE_SHADER) as Shader
	m.set_shader_parameter(&"deep", Color(0.09, 0.15, 0.14))
	m.set_shader_parameter(&"sky", StormWater.WORLD_SKY)
	m.set_shader_parameter(&"shallow", Color(0.26, 0.27, 0.19))
	m.set_shader_parameter(&"rain", 0.0)
	m.set_shader_parameter(&"ripple", 0.35)
	m.set_shader_parameter(&"rim_fade", Vector2(1.5, 1.6))
	m.render_priority = StormWater.SHORE_PRIORITY
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 900.0
	add_child(mi)


## The bank: a ring of mud from under the water's edge up over it and down into the field, wet and dark by the
## water, drying lighter and greener out to the grass.
func _bank() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var us := [0.9, 0.98, 1.04, 1.12, 1.24, 1.42]
	var grid: Array = []
	for u: float in us:
		var row: Array = []
		for k in SEGS:
			var a := TAU * float(k) / float(SEGS)
			var e := edge(a, u)
			var g := float(_ground.call(e.x, e.z))
			var wob := 0.08 * sin(a * 7.0 + u * 5.0)
			var y: float
			if u < 1.0:
				y = surface_y - 0.35
			elif u < 1.1:
				y = maxf(surface_y + BANK_OVER_M * 0.6 + wob, g + 0.05)
			elif u < 1.3:
				y = maxf(lerpf(surface_y + BANK_OVER_M, g, (u - 1.1) / 0.2) + wob, g + 0.04)
			else:
				y = g - 0.05
			var dry := clampf((u - 1.0) / 0.42, 0.0, 1.0)
			var col := Color(0.2, 0.17, 0.12).lerp(Color(0.36, 0.33, 0.2), dry)
			col = col.lerp(Color(0.33, 0.38, 0.19), clampf((u - 1.2) / 0.22, 0.0, 1.0))
			row.append([Vector3(e.x, y, e.z) - _o, col])
		grid.append(row)
	for ri in grid.size() - 1:
		for k in SEGS:
			var q: Array = [grid[ri][k], grid[ri][(k + 1) % SEGS], grid[ri + 1][(k + 1) % SEGS], grid[ri + 1][k]]
			for idx: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(q[idx][1])
				st.add_vertex(q[idx][0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Bank"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
	m.roughness = 0.92
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.visibility_range_end = 700.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # look 6: it lies on the ground (a shadow pass call for nothing)
	add_child(mi)


func _grid_into(st: SurfaceTool, grid: Array) -> void:
	for ri in grid.size() - 1:
		for k in SEGS:
			var q: Array = [grid[ri][k], grid[ri][(k + 1) % SEGS], grid[ri + 1][(k + 1) % SEGS], grid[ri + 1][k]]
			for idx: int in [0, 2, 1, 0, 3, 2]:
				st.set_uv(q[idx][1])
				st.add_vertex(q[idx][0])


## Flat stones half sunk in the bank (the castle's stone shader, its rough rock).
func _stones() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for n in 14:
		var a := rng.randf() * TAU
		if absf(wrapf(a - _in_angle(), -PI, PI)) < 0.35:
			continue
		var e := edge(a, rng.randf_range(1.0, 1.15))
		var size := Vector3(rng.randf_range(0.6, 1.4), rng.randf_range(0.25, 0.45), rng.randf_range(0.5, 1.1))
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))) \
			* Basis.from_scale(size)
		var at := Vector3(e.x, maxf(float(_ground.call(e.x, e.z)), surface_y) - size.y * 0.3, e.z) - _o
		for i in idx:
			var v := verts[i]
			v += v * 0.12 * sin(v.x * 5.0 + v.z * 3.0 + float(n))
			st.set_color(Color(0.62, 0.6, 0.55, 0.5))
			st.set_normal((b.inverse().transposed() * norms[i]).normalized())
			st.add_vertex(at + b * v)
	var mi := MeshInstance3D.new()
	mi.name = "Stones"
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/castle_stone.gdshader") as Shader
	m.set_shader_parameter("scan", load("res://assets/scans/stone.png"))
	m.set_shader_parameter("scan_scale", 0.6)
	m.set_shader_parameter("floor_y", surface_y)
	m.set_shader_parameter("moss_at", centre)
	m.set_shader_parameter("moss_m", 0.0)
	mi.material_override = m
	mi.visibility_range_end = 400.0
	add_child(mi)


## The angle (round the middle) of the side a giant walks in by (toward the stalk's root): no reeds there.
func _in_angle() -> float:
	var d := JackPlaces.ROOT - centre
	return atan2(d.z, d.x)


## Clumps of reeds and rushes: each clump a dozen blades leaning out from its middle, green going straw-yellow to
## their tips, a few with brown seed heads.
func _reeds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 26:
		var a := rng.randf() * TAU
		if absf(wrapf(a - _in_angle(), -PI, PI)) < 0.8:
			continue
		var e := edge(a, rng.randf_range(0.9, 1.06))
		var base := Vector3(e.x, maxf(float(_ground.call(e.x, e.z)), surface_y - 0.2), e.z) - _o
		var blades := rng.randi_range(9, 16)
		for b in blades:
			var ang := rng.randf() * TAU
			var lean := Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(0.05, 0.35)
			var h := rng.randf_range(1.4, 2.6)
			var foot := base + Vector3(cos(ang), 0, sin(ang)) * rng.randf_range(0.0, 0.35)
			var w := rng.randf_range(0.035, 0.06)
			var side := Vector3(-sin(ang), 0, cos(ang)) * w
			var segs := 4
			var prev_l := foot - side
			var prev_r := foot + side
			for sgi in segs:
				var t := float(sgi + 1) / float(segs)
				var mid := foot + Vector3.UP * h * t + lean * h * t * t
				var ww := 1.0 - t * 0.9
				var l := mid - side * ww
				var r := mid + side * ww
				var c0 := Color(0.28, 0.36, 0.14).lerp(Color(0.62, 0.6, 0.3), float(sgi) / float(segs))
				var c1 := Color(0.28, 0.36, 0.14).lerp(Color(0.62, 0.6, 0.3), t)
				for v: Array in [[prev_l, c0], [prev_r, c0], [r, c1], [prev_l, c0], [r, c1], [l, c1]]:
					st.set_color(v[1])
					st.set_normal((lean + Vector3.UP * 0.3 + Vector3(cos(ang), 0, sin(ang))).normalized())
					st.add_vertex(v[0])
				prev_l = l
				prev_r = r
			if b % 5 == 0:
				# a bulrush's seed head on a stiff stem
				var top := foot + Vector3.UP * (h + 0.5) + lean * (h + 0.5)
				var u := Vector3(0.06, 0, 0)
				var vv := Vector3(0, 0, 0.06)
				var brown := Color(0.33, 0.2, 0.1)
				for q: Array in [[u, vv], [vv, -u], [-u, -vv], [-vv, u]]:
					for v: Vector3 in [top + q[0] - Vector3.UP * 0.35, top + q[1] - Vector3.UP * 0.35, top + q[1],
							top + q[0] - Vector3.UP * 0.35, top + q[1], top + q[0]]:
						st.set_color(brown)
						st.set_normal(((q[0] as Vector3) + (q[1] as Vector3)).normalized())
						st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "Reeds"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.visibility_range_end = 320.0
	add_child(mi)


func _lilies() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 9:
		var a := rng.randf() * TAU
		if absf(wrapf(a - _in_angle(), -PI, PI)) < 0.6:
			continue
		var e := edge(a, rng.randf_range(0.6, 0.85))
		var c := Vector3(e.x, surface_y + 0.05, e.z) - _o
		var r := rng.randf_range(0.35, 0.6)
		var notch := rng.randf() * TAU
		var col := Color(0.25, 0.36, 0.15).lerp(Color(0.34, 0.42, 0.18), rng.randf())
		for k in 12:
			var a0 := notch + 0.35 + (TAU - 0.7) * float(k) / 12.0
			var a1 := notch + 0.35 + (TAU - 0.7) * float(k + 1) / 12.0
			for v: Vector3 in [c, c + Vector3(cos(a1), 0, sin(a1)) * r, c + Vector3(cos(a0), 0, sin(a0)) * r]:
				st.set_color(col)
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "Lilies"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
	m.roughness = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.visibility_range_end = 260.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # look 6: flat on the water
	add_child(mi)
