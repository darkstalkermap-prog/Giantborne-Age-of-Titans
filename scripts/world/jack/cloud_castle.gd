class_name CloudCastle
extends Node3D
## J1 (docs/systems/J1.md): the castle of the old giant kings on its cloud, 200 m over the beanstalk's root (chapters 7
## and 9). Built in code from boxes and drums with the waystones' stone material (assets/shaders/landmark.gdshader:
## the vertex colour is the stone, its alpha the material): a flagged floor on a cloud bank, a ruined hall - broken
## walls, two rows of columns, some fallen - a stone table where the kings' gift waits, a cloud harp, the goose's old
## nest, a cracked throne and the carving on the end wall (a mural of giants under a sun, and the words cut under
## it). Invisible walls along the floor's edges keep a giant on it; the climb is the site's (a fade, not platforming).
##
## Cost: one merged stone mesh (one draw call), the clouds (ten puffs, one material), the props (a few dozen small
## primitives), a handful of static collision boxes. Built only while the stalk reaches it and stands.
##
## Its spots (JackSpot): the carving (chapter 7: jack.carving_read), the gift (chapter 9: jack.gift_taken) and the
## way down; their rules are the site's (BeanstalkSite.castle_spots).

const STONE := Color(0.74, 0.74, 0.77)
const STONE_DARK := Color(0.58, 0.58, 0.62)
const GILT := Color(0.86, 0.68, 0.3)
const CARVING_TEXT := "Here the kings of the giants sat above the weather.\nThey kept the sky, and the valley under it.\nWhen they went down into the world,\nthey left the way open behind them."

var floor_y := 0.0
var horn: Node3D = null
var harp: Node3D = null
var nest: Node3D = null
var clouds: Array[MeshInstance3D] = []
var cloud_material: ShaderMaterial = null
var stone_mesh: MeshInstance3D = null

var _st: SurfaceTool = null


func _ready() -> void:
	build()


func build() -> void:
	floor_y = JackPlaces.castle_floor_y()
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo := JackPlaces.CASTLE_MIN
	var hi := JackPlaces.CASTLE_MAX
	var r := JackPlaces.ROOT
	var cx := r.x + (lo.x + hi.x) * 0.5
	var cz := r.z + (lo.y + hi.y) * 0.5
	var sx := hi.x - lo.x
	var sz := hi.y - lo.y
	# the floor: a thick slab, its edge stepped down into the cloud
	_box(Vector3(cx, floor_y - 1.5, cz), Vector3(sx, 3.0, sz), 0.0, STONE_DARK)
	_box(Vector3(cx, floor_y - 4.5, cz), Vector3(sx - 6.0, 3.0, sz - 6.0), 0.0, STONE_DARK)
	_box(Vector3(cx + 4.0, floor_y + 0.15, cz), Vector3(sx - 24.0, 0.3, sz - 14.0), 0.0, STONE)
	# the long walls, broken: runs of wall of different heights with gaps
	var rng := RandomNumberGenerator.new()
	rng.seed = 707
	for side: float in [-1.0, 1.0]:
		var z := cz + side * (sz * 0.5 - 2.0)
		var x := r.x + lo.x + 18.0
		while x < r.x + hi.x - 4.0:
			var run := rng.randf_range(8.0, 16.0)
			var h := rng.randf_range(6.0, 34.0) if rng.randf() > 0.25 else rng.randf_range(2.0, 5.0)
			_box(Vector3(x + run * 0.5, floor_y + h * 0.5, z), Vector3(run, h, 3.5), 0.0, STONE)
			# a ragged top: a few blocks fallen to its foot
			for k in 2:
				_box(Vector3(x + rng.randf_range(1.0, run - 1.0), floor_y + 1.0, z - side * rng.randf_range(3.0, 6.0)),
					Vector3(2.4, 2.0, 2.4) * rng.randf_range(0.7, 1.3), rng.randf() * TAU, STONE_DARK)
			x += run + rng.randf_range(2.0, 7.0)
	# the end wall behind the throne and the carving
	var ex := r.x + hi.x - 2.0
	_box(Vector3(ex, floor_y + 19.0, cz), Vector3(3.5, 38.0, sz - 4.0), 0.0, STONE)
	# columns: two rows, some broken, two fallen across the floor
	for row: float in [-1.0, 1.0]:
		var z := cz + row * 13.0
		var k := 0
		var x := r.x + 30.0
		while x < r.x + 104.0:
			var broken := (k + int(row > 0.0)) % 3 == 1
			var h := rng.randf_range(5.0, 14.0) if broken else 30.0
			_drum(Vector3(x, floor_y, z), 2.2, h)
			_box(Vector3(x, floor_y + 0.6, z), Vector3(5.6, 1.2, 5.6), 0.0, STONE_DARK)
			if not broken:
				_box(Vector3(x, floor_y + h + 0.8, z), Vector3(5.8, 1.6, 5.8), 0.0, STONE_DARK)
			elif k % 2 == 0:
				_fallen(Vector3(x + 3.0, floor_y, z - row * 6.0), row * 1.1 + 0.4, 2.0, 16.0)
			x += 14.0
			k += 1
	# the throne, cracked, before the carving
	var tx := r.x + 102.0
	_box(Vector3(tx, floor_y + 2.0, cz), Vector3(8.0, 4.0, 12.0), 0.0, STONE_DARK)
	_box(Vector3(tx + 3.0, floor_y + 9.0, cz), Vector3(2.5, 14.0, 12.0), 0.0, STONE)
	_box(Vector3(tx - 0.5, floor_y + 6.5, cz - 5.5), Vector3(6.0, 3.0, 1.5), 0.0, STONE)
	_box(Vector3(tx - 0.5, floor_y + 6.5, cz + 5.5), Vector3(6.0, 3.0, 1.5), 0.2, STONE)
	# the stone table and its benches
	var t := JackPlaces.castle_point(JackPlaces.CASTLE_TABLE)
	_box(t + Vector3(0, 4.1, 0), Vector3(14.0, 1.2, 6.0), 0.0, STONE)
	for dx: float in [-5.0, 5.0]:
		_box(t + Vector3(dx, 1.75, 0), Vector3(1.6, 3.5, 4.0), 0.0, STONE_DARK)
	_box(t + Vector3(0, 1.2, 5.5), Vector3(12.0, 2.4, 2.0), 0.0, STONE_DARK)
	_box(t + Vector3(-1.0, 1.2, -5.5), Vector3(9.0, 2.4, 2.0), 0.15, STONE_DARK)
	# the carving: a raised panel, a sun of gilt rays and giants in a row under it (low-relief blocks)
	var cv := JackPlaces.castle_point(JackPlaces.CASTLE_CARVING)
	var face_x := ex - 1.75
	_box(Vector3(face_x - 0.3, floor_y + 14.0, cv.z), Vector3(0.6, 18.0, 22.0), 0.0, STONE_DARK)
	_box(Vector3(face_x - 0.7, floor_y + 19.5, cv.z), Vector3(0.6, 3.0, 3.0), PI * 0.25, GILT, 0.5)
	for k in 8:
		var a := TAU * float(k) / 8.0
		_box(Vector3(face_x - 0.7, floor_y + 19.5 + sin(a) * 3.2, cv.z + cos(a) * 3.2), Vector3(0.4, 0.6, 2.0), 0.0,
			GILT, 0.5, Vector3(a, 0, 0))
	for k in 5:
		var z := cv.z - 8.0 + 4.0 * float(k)
		var hh := 7.0 + 1.2 * float(k % 2)
		_box(Vector3(face_x - 0.7, floor_y + 7.0 + hh * 0.5, z), Vector3(0.6, hh, 1.8), 0.0, STONE)
		_box(Vector3(face_x - 0.7, floor_y + 7.0 + hh + 0.9, z), Vector3(0.6, 1.6, 1.4), 0.0, STONE)
		# arms raised to the sun
		_box(Vector3(face_x - 0.7, floor_y + 7.0 + hh + 0.2, z - 1.2), Vector3(0.5, 2.6, 0.5), 0.0, STONE, 1.0,
			Vector3(0.5, 0, 0))
		_box(Vector3(face_x - 0.7, floor_y + 7.0 + hh + 0.2, z + 1.2), Vector3(0.5, 2.6, 0.5), 0.0, STONE, 1.0,
			Vector3(-0.5, 0, 0))
	var mesh := _st.commit()
	_st = null
	stone_mesh = MeshInstance3D.new()
	stone_mesh.name = "Stone"
	stone_mesh.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/landmark.gdshader") as Shader
	mat.set_shader_parameter("glow_color", Color(1.0, 0.8, 0.4))
	mat.set_shader_parameter("glow", 0.0)
	stone_mesh.material_override = mat
	stone_mesh.visibility_range_end = 2400.0
	add_child(stone_mesh)
	var words := Label3D.new()
	words.name = "CarvingWords"
	words.text = CARVING_TEXT
	words.font_size = 96
	words.pixel_size = 0.012
	words.modulate = Color(0.25, 0.22, 0.2)
	words.outline_size = 0
	words.position = Vector3(face_x - 1.05, floor_y + 5.6, cv.z)
	words.rotation = Vector3(0, -PI * 0.5, 0)
	words.visibility_range_end = 120.0
	add_child(words)
	_collisions(cx, cz, sx, sz, ex)
	_props()
	_clouds(cx, cz, sx, sz)


func _collisions(cx: float, cz: float, sx: float, sz: float, ex: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_shape(body, Vector3(cx, floor_y - 1.5, cz), Vector3(sx, 3.0, sz))
	# the edges: high invisible walls (a giant stays on the cloud)
	_shape(body, Vector3(cx, floor_y + 30.0, cz - sz * 0.5 - 1.0), Vector3(sx + 4.0, 64.0, 2.0))
	_shape(body, Vector3(cx, floor_y + 30.0, cz + sz * 0.5 + 1.0), Vector3(sx + 4.0, 64.0, 2.0))
	_shape(body, Vector3(cx - sx * 0.5 - 1.0, floor_y + 30.0, cz), Vector3(2.0, 64.0, sz + 4.0))
	_shape(body, Vector3(ex, floor_y + 19.0, cz), Vector3(3.5, 38.0, sz))
	var t := JackPlaces.castle_point(JackPlaces.CASTLE_TABLE)
	_shape(body, t + Vector3(0, 2.35, 0), Vector3(14.0, 4.7, 6.0))
	_shape(body, Vector3(JackPlaces.ROOT.x + 102.0, floor_y + 2.0, cz), Vector3(8.0, 4.0, 12.0))


func _shape(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = at
	body.add_child(cs)


func _props() -> void:
	var t := JackPlaces.castle_point(JackPlaces.CASTLE_TABLE)
	horn = _make_horn()
	horn.position = t + Vector3(0, 4.7, 0)
	horn.rotation.y = 0.4
	add_child(horn)
	harp = JackProps.harp()
	harp.position = JackPlaces.castle_point(JackPlaces.CASTLE_HARP)
	harp.rotation.y = 0.6
	harp.scale = Vector3.ONE * 2.2
	add_child(harp)
	nest = JackProps.nest()
	nest.position = JackPlaces.castle_point(JackPlaces.CASTLE_NEST)
	nest.scale = Vector3.ONE * 2.4
	(nest.get_node("Egg") as Node3D).visible = false
	add_child(nest)
	for node: Node3D in [horn, harp, nest]:
		BeanstalkSite._set_range(node, 320.0)


## The Cloud Kings' Horn: a long curved horn, gilt-bound (cylinders along a curve).
func _make_horn() -> Node3D:
	var n := Node3D.new()
	n.name = "Horn"
	var ivory := JackProps.mat(Color(0.9, 0.85, 0.72), 0.45)
	var gilt := JackProps.mat(GILT, 0.3)
	var steps := 9
	var prev := Vector3.ZERO
	for k in steps:
		var f := float(k + 1) / float(steps)
		var p := Vector3(f * 3.2 - 1.6, 0.25 + 0.9 * f * f, 0.0)
		var c := CylinderMesh.new()
		var r0 := lerpf(0.14, 0.55, float(k) / float(steps))
		c.top_radius = r0 * 1.12
		c.bottom_radius = r0
		c.height = prev.distance_to(p) if k > 0 else 0.4
		c.radial_segments = 12
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.material_override = gilt if k % 3 == 2 else ivory
		var dir := (p - prev).normalized() if k > 0 else Vector3.RIGHT
		mi.position = (p + prev) * 0.5
		mi.basis = Basis(Quaternion(Vector3.UP, dir))
		n.add_child(mi)
		prev = p
	return n


func _clouds(cx: float, cz: float, sx: float, sz: float) -> void:
	cloud_material = ShaderMaterial.new()
	cloud_material.shader = load("res://assets/shaders/jack_cloud.gdshader") as Shader
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 20
	sphere.rings = 10
	for k in 10:
		var a := TAU * float(k) / 10.0 + rng.randf_range(-0.2, 0.2)
		var mi := MeshInstance3D.new()
		mi.name = "Cloud%d" % k
		mi.mesh = sphere
		mi.material_override = cloud_material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rx := sx * 0.55 + rng.randf_range(0.0, 20.0)
		var rz := sz * 0.6 + rng.randf_range(0.0, 16.0)
		mi.position = Vector3(cx + cos(a) * rx, floor_y - rng.randf_range(4.0, 12.0), cz + sin(a) * rz)
		mi.scale = Vector3(rng.randf_range(30.0, 48.0), rng.randf_range(8.0, 14.0), rng.randf_range(24.0, 36.0))
		mi.visibility_range_end = 2400.0
		add_child(mi)
		clouds.append(mi)
	# the bank under the floor
	var under := MeshInstance3D.new()
	under.name = "CloudUnder"
	under.mesh = sphere
	under.material_override = cloud_material
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.position = Vector3(cx - 6.0, floor_y - 12.0, cz)
	under.scale = Vector3(sx * 0.72, 12.0, sz * 0.85)
	add_child(under)
	clouds.append(under)


# --------------------------------------------------------------------------- mesh helpers

func _box(at: Vector3, size: Vector3, yaw: float, col: Color, kind := 1.0, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot) * Basis(Vector3.UP, yaw) if rot != Vector3.ZERO else Basis(Vector3.UP, yaw)
	var h := size * 0.5
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	var c := Color(col, kind)
	for f: Array in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var centre := nrm * h
		var du := u * h
		var dv := v * h
		var corners := [centre - du - dv, centre - du + dv, centre + du + dv, centre + du - dv]
		var wn := (b * nrm).normalized()
		for idx: int in [0, 1, 2, 0, 2, 3]:
			_st.set_color(c)
			_st.set_normal(wn)
			_st.add_vertex(at + b * (corners[idx] as Vector3))


## A column: a twelve-sided drum `h` tall from `base`.
func _drum(base: Vector3, radius: float, h: float) -> void:
	var sides := 12
	var c := Color(STONE, 1.0)
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var p0 := Vector3(cos(a0), 0, sin(a0)) * radius
		var p1 := Vector3(cos(a1), 0, sin(a1)) * radius
		var quad := [base + p0, base + p0 + Vector3.UP * h, base + p1 + Vector3.UP * h, base + p1]
		var nrm := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
		for idx: int in [0, 1, 2, 0, 2, 3]:
			_st.set_color(c)
			_st.set_normal(nrm)
			_st.add_vertex(quad[idx])
		for tri: Array in [[base + Vector3.UP * h, base + p1 + Vector3.UP * h, base + p0 + Vector3.UP * h]]:
			for p: Vector3 in tri:
				_st.set_color(c)
				_st.set_normal(Vector3.UP)
				_st.add_vertex(p)


## A fallen column: drums lying along yaw `yaw` from `at`.
func _fallen(at: Vector3, yaw: float, radius: float, length: float) -> void:
	var dir := Vector3(cos(yaw), 0, sin(yaw))
	var drums := 3
	for k in drums:
		var p := at + dir * (length / float(drums)) * (float(k) + 0.5) + Vector3.UP * radius
		_box(p, Vector3(length / float(drums) - 0.6, radius * 1.8, radius * 1.8), -yaw + 0.08 * float(k), STONE_DARK)
