class_name CloudCastle
extends Node3D
## J1 (docs/systems/J1.md): the hall of the old giant kings on its cloud, 200 m over the beanstalk's root (chapters 7
## and 9). A ruin built for giants (150 x 72 m; its columns 50 m tall), in code, from the project's CC0 stone scan
## (assets/shaders/castle_stone.gdshader: coursed ashlar, flagstones, dressed drums, weathering, moss):
##   * the west gate the climb comes out at: two great piers and a broken arch, its fallen voussoirs below it, the
##     beanstalk's vines creeping in over the floor and up the north pier;
##   * two rows of fluted columns on moulded bases, their drums' joints showing, Doric capitals; some still carry
##     their architrave, some are broken off jagged, their drums fallen and rolled across the floor;
##   * long walls of great coursed blocks, ruined to stepped tops, breached; through the breaches and a crack in the
##     east wall the sun falls in warm shafts;
##   * a floor of big cracked flags with mist drifting low over it;
##   * the four things a child is looking for, each set in its own lit place: the stone table on its dais with the
##     Cloud Kings' Horn on a red runner; the gilt harp on its plinth in a shaft of light by the south wall; the
##     goose's old nest among fallen drums in the north aisle; and on the east wall the carving - five giant kings in
##     relief, arms raised to a gilt sun, framed (no words on the wall: the giant reads them when he looks, E).
## The cumulus bank it stands in (JackClouds) hides the floor's underside and the walls' feet from below, and banks
## up round its rim. Invisible walls along the floor's edges keep a giant on it; the climb is the site's.
##
## HOME3: it is built on its plan (J1's measures, JackPlaces' castle points) and scaled JackPlaces.CASTLE_SCALE times
## about the west rim's middle as it is made (S(): every vertex, collision shape, prop, light and cloud), so the hall a
## full-grown giant comes home to is 270 x 130 m, its columns 85 m tall; the stone's pattern scales with it.
##
## Cost: one stone mesh (one draw call), the creepers (two), the bank and the mist (two), the props (a few dozen
## small meshes), five lights, a handful of light shafts, a few dozen collision shapes. Built only while the stalk
## reaches it and stands.

const STONE := Color(0.74, 0.72, 0.68)
const STONE_WARM := Color(0.78, 0.73, 0.64)
const STONE_DARK := Color(0.56, 0.55, 0.53)
const GILT := Color(0.86, 0.68, 0.3)
const SCAN := "res://assets/scans/stone.png"
const CARVING_TEXT := "Here the kings of the giants sat above the weather.\nThey kept the sky, and the valley under it.\nWhen they went down into the world,\nthey left the way open behind them,\nand the hall for the giant the gods would send."
const COLUMN_R := 2.8
const COLUMN_H := 44.0
const DRUM_M := 5.5
## HOME3: the castle's scale over its plan.
const K := JackPlaces.CASTLE_SCALE

var floor_y := 0.0
var horn: Node3D = null
var harp: Node3D = null
var nest: Node3D = null
var clouds: Array[MeshInstance3D] = []
var cloud_material: ShaderMaterial = null
var stone_mesh: MeshInstance3D = null
var creepers: MeshInstance3D = null

var _st: SurfaceTool = null
var _body: StaticBody3D = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	build()


## A point of the hall's plan: (x, z) offsets from the root as JackPlaces' castle points, y over the floor. Unscaled:
## S() puts it in the world.
func P(x: float, y: float, z: float) -> Vector3:
	return Vector3(JackPlaces.ROOT.x + x, floor_y + y, JackPlaces.ROOT.z + z)


## HOME3: a plan point (P's) where it stands in the world - the plan scaled about the west rim's middle.
func S(p: Vector3) -> Vector3:
	var a := Vector3(JackPlaces.ROOT.x + JackPlaces.CASTLE_ANCHOR.x, floor_y, JackPlaces.ROOT.z + JackPlaces.CASTLE_ANCHOR.y)
	return a + (p - a) * K


func build() -> void:
	floor_y = JackPlaces.castle_floor_y()
	_rng.seed = 707
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_body = StaticBody3D.new()
	_body.name = "Collision"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_floor()
	_gate()
	_walls()
	_columns()
	_end_wall()
	_carving()
	_dais_and_table()
	_rubble()
	var mesh := _st.commit()
	_st = null
	stone_mesh = MeshInstance3D.new()
	stone_mesh.name = "Stone"
	stone_mesh.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/castle_stone.gdshader") as Shader
	mat.set_shader_parameter("scan", load(SCAN))
	mat.set_shader_parameter("floor_y", floor_y)
	mat.set_shader_parameter("moss_at", S(P(-2.0, 0.0, 8.0)))
	mat.set_shader_parameter("moss_m", 70.0 * K)
	mat.set_shader_parameter("stone_k", K)
	stone_mesh.material_override = mat
	stone_mesh.visibility_range_end = 2400.0
	add_child(stone_mesh)
	_creepers()
	_props()
	_lights()
	_clouds()


# --------------------------------------------------------------------------- the hall

func _floor() -> void:
	var cx := (JackPlaces.CASTLE_MIN.x + JackPlaces.CASTLE_MAX.x) * 0.5
	var cz := (JackPlaces.CASTLE_MIN.y + JackPlaces.CASTLE_MAX.y) * 0.5
	var sx := JackPlaces.CASTLE_MAX.x - JackPlaces.CASTLE_MIN.x
	var sz := JackPlaces.CASTLE_MAX.y - JackPlaces.CASTLE_MIN.y
	_box(P(cx, -3.0, cz), Vector3(sx, 6.0, sz), Basis(), STONE, 0.7)
	# the rock it is founded on, ragged, sinking into the cloud
	_box(P(cx, -13.0, cz), Vector3(sx - 10.0, 14.0, sz - 8.0), Basis(), STONE_DARK, 0.5)
	for k in 14:
		var a := TAU * float(k) / 14.0
		var at := P(cx + cos(a) * sx * 0.42, -18.0 - _rng.randf_range(0.0, 10.0), cz + sin(a) * sz * 0.4)
		_box(at, Vector3(_rng.randf_range(14, 26), _rng.randf_range(10, 18), _rng.randf_range(12, 20)),
			Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), a, _rng.randf_range(-0.3, 0.3))), STONE_DARK, 0.5)
	# the edge broken: flags slipped and tilted down off the rim
	for k in 12:
		var t := _rng.randf()
		var on_x := k % 2 == 0
		var x := lerpf(JackPlaces.CASTLE_MIN.x + 8.0, JackPlaces.CASTLE_MAX.x - 8.0, t) if on_x else \
			(JackPlaces.CASTLE_MIN.x + 1.0 if k % 4 == 1 else JackPlaces.CASTLE_MAX.x - 1.0)
		var z := (JackPlaces.CASTLE_MIN.y + 1.0 if k % 4 == 0 else JackPlaces.CASTLE_MAX.y - 1.0) if on_x else \
			lerpf(JackPlaces.CASTLE_MIN.y + 8.0, JackPlaces.CASTLE_MAX.y - 8.0, t)
		if not on_x and x < 20.0:
			continue   # (the west rim stays whole where the climb comes out)
		_box(P(x, -1.6, z), Vector3(_rng.randf_range(6, 10), 2.0, _rng.randf_range(5, 8)),
			Basis.from_euler(Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.35, 0.35))),
			STONE_DARK, 0.7)
	# collision: the floor, invisible walls along its edges
	_shape(P(cx, -3.0, cz), Vector3(sx, 6.0, sz))
	_shape(P(cx, 30.0, JackPlaces.CASTLE_MIN.y - 1.0), Vector3(sx + 4.0, 66.0, 2.0))
	_shape(P(cx, 30.0, JackPlaces.CASTLE_MAX.y + 1.0), Vector3(sx + 4.0, 66.0, 2.0))
	_shape(P(JackPlaces.CASTLE_MIN.x - 1.0, 30.0, cz), Vector3(2.0, 66.0, sz + 4.0))
	_shape(P(JackPlaces.CASTLE_MAX.x + 1.0, 30.0, cz), Vector3(2.0, 66.0, sz + 4.0))


## The west gate: two great piers, the arch between them broken on its south side.
func _gate() -> void:
	var gx := 22.0
	for z: float in [-22.0, 14.0]:
		_box(P(gx, 1.0, z), Vector3(12.0, 2.0, 12.0), Basis(), STONE_DARK, 0.85)
		_box(P(gx, 21.0, z), Vector3(9.0, 40.0, 9.0), Basis(), STONE, 1.0)
		_box(P(gx, 40.8, z), Vector3(10.6, 1.6, 10.6), Basis(), STONE_WARM, 0.85)
		_shape(P(gx, 21.0, z), Vector3(9.0, 42.0, 9.0))
	# the arch: voussoirs round a half circle springing from the piers' tops; the south third has fallen
	var cz := -4.0
	var rad := 13.5
	var spring := 41.6
	var n := 15
	for k in n:
		var a0 := PI * float(k) / float(n)
		var a1 := PI * float(k + 1) / float(n)
		var am := (a0 + a1) * 0.5
		if am > PI * 0.66 and k != n - 1:
			continue
		var mid := P(gx, spring + sin(am) * (rad + 1.8), cz + cos(am) * (rad + 1.8))
		var b := Basis(Vector3.RIGHT, -am + PI * 0.5)
		var w := 2.0 * (rad + 1.8) * sin((a1 - a0) * 0.5) - 0.2
		_box(mid, Vector3(9.0, 3.6, w), b, STONE_WARM if k == n / 2 else STONE, 0.85)
	# its fallen stones at the south pier's foot
	for k in 4:
		_box(P(gx + _rng.randf_range(-8, 10), 1.6, -12.0 + _rng.randf_range(-4, 4)), Vector3(8.5, 3.4, 4.2),
			Basis.from_euler(Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0, TAU), _rng.randf_range(-0.4, 0.4))),
			STONE, 0.85)
	# the walls from the piers out to the corners
	_ruined_wall(Vector3(gx, 0, 18.5), Vector3(gx, 0, 32.0), 5.0, 30.0)
	_ruined_wall(Vector3(gx, 0, -26.5), Vector3(gx, 0, -40.0), 5.0, 16.0)


## A wall from a to b (floor-level points), `thick` m thick, up to `h` m high, its top broken in steps: each course of
## blocks a little shorter at one end or the other than the one under it.
func _ruined_wall(a: Vector3, b: Vector3, thick: float, h: float) -> void:
	var along := b - a
	var length := along.length()
	var dir := along / maxf(length, 0.01)
	var basis := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
	var course := 2.6
	var lo := 0.0
	var hi := length
	var y := 0.0
	while y < h and hi - lo > 2.0:
		var ch := minf(course, h - y)
		var mid := (lo + hi) * 0.5
		var at := P(a.x, 0.0, a.z) + dir * mid + Vector3.UP * (y + ch * 0.5)
		_box(at, Vector3(hi - lo, ch, thick), basis, STONE, 1.0)
		y += ch
		if y > h * 0.35:
			if _rng.randf() < 0.55:
				lo += _rng.randf_range(0.0, 3.5)
			if _rng.randf() < 0.55:
				hi -= _rng.randf_range(0.0, 3.5)
	_shape(P(a.x, 0.0, a.z) + dir * length * 0.5 + Vector3.UP * h * 0.5, Vector3(length, h, thick), basis)


func _walls() -> void:
	# south (z -38) and north (z 30): runs of wall ruined to different heights, breached between
	var south := [[26.0, 46.0, 44.0], [46.0, 54.0, 6.0], [54.0, 72.0, 16.0], [76.0, 98.0, 50.0], [98.0, 104.0, 4.0],
		[104.0, 118.0, 24.0], [123.0, 152.0, 47.0]]
	var north := [[26.0, 42.0, 32.0], [42.0, 60.0, 9.0], [64.0, 86.0, 46.0], [86.0, 98.0, 12.0], [98.0, 126.0, 52.0],
		[131.0, 152.0, 38.0]]
	for run: Array in south:
		_ruined_wall(Vector3(run[0], 0, -38.0), Vector3(run[1], 0, -38.0), 4.0, run[2])
	for run: Array in north:
		_ruined_wall(Vector3(run[0], 0, 30.0), Vector3(run[1], 0, 30.0), 4.0, run[2])
	# buttresses on the outside of the tall runs
	for x: float in [36.0, 88.0, 140.0]:
		_box(P(x, 14.0, -42.0), Vector3(6.0, 28.0, 5.0), Basis(), STONE, 1.0)
	for x: float in [72.0, 112.0]:
		_box(P(x, 15.0, 34.0), Vector3(6.0, 30.0, 5.0), Basis(), STONE, 1.0)


## The rows of columns: whole ones carrying their capitals (and here and there their architrave), broken ones
## jagged at the top with their drums fallen round them.
func _columns() -> void:
	var rows := {-22.0: ["I", "I", "B", "I", "I", "F", "I", "B"], 14.0: ["I", "F", "I", "I", "B", "I", "I", "F"]}
	for z: float in rows:
		var plan: Array = rows[z]
		for i in plan.size():
			var x := 38.0 + 16.0 * float(i)
			var kind := str(plan[i])
			_column_base(P(x, 0, z))
			if kind == "I":
				_shaft(P(x, 2.6, z), COLUMN_H, 0.0)
				_capital(P(x, 2.6 + COLUMN_H, z))
			else:
				var stub := _rng.randf_range(7.0, 24.0) if kind == "B" else _rng.randf_range(3.0, 9.0)
				_shaft(P(x, 2.6, z), stub, 2.2)
				if kind == "F":
					# the rest of it lies where it fell: its drums rolled apart, the capital beyond them
					var yaw := _rng.randf_range(-0.6, 0.6) + (PI * 0.5 if z < 0.0 else -PI * 0.5)
					var dir := Vector3(sin(yaw), 0, cos(yaw))
					var at := P(x, COLUMN_R, z) + dir * (stub * 0.2 + 4.0)
					for d in 4:
						var drift := dir * DRUM_M * 1.08 + dir.cross(Vector3.UP) * _rng.randf_range(-1.5, 1.5)
						_drum_lying(at, dir.rotated(Vector3.UP, _rng.randf_range(-0.25, 0.25)), DRUM_M - 0.3)
						at += drift
					_box(at + Vector3.DOWN * (COLUMN_R - 1.6) + dir * 2.0, Vector3(8.0, 3.2, 8.0),
						Basis.from_euler(Vector3(0.3, yaw + 0.4, 0.15)), STONE_WARM, 0.85)
			_shape_cyl(P(x, (2.6 + (COLUMN_H if kind == "I" else 20.0)) * 0.5, z), COLUMN_R + 0.3,
				2.6 + (COLUMN_H if kind == "I" else 20.0))
	# the architrave still lying across three pairs of whole columns
	for span: Array in [[38.0, 54.0, -22.0], [86.0, 102.0, 14.0], [134.0, 150.0, -22.0]]:
		var x0: float = span[0]
		var x1: float = minf(span[1], 146.0)
		_box(P((x0 + x1) * 0.5, 2.6 + COLUMN_H + 3.0 + 2.2, span[2]), Vector3(x1 - x0 + 8.0, 4.4, 7.0), Basis(), STONE, 1.0)
		_box(P((x0 + x1) * 0.5, 2.6 + COLUMN_H + 3.0 + 4.8, span[2]), Vector3(x1 - x0 + 9.0, 0.8, 8.0), Basis(), STONE_WARM, 0.85)


func _column_base(at: Vector3) -> void:
	_box(at + Vector3.UP * 0.6, Vector3(COLUMN_R * 2.9, 1.2, COLUMN_R * 2.9), Basis(), STONE_DARK, 0.85)
	_frustum(at + Vector3.UP * 1.2, COLUMN_R * 1.32, COLUMN_R * 1.08, 1.4, 24, STONE, 0.85)


## A fluted shaft of drums from `at`, `h` tall; `jag` > 0 breaks its top off (that much higher at its highest).
func _shaft(at: Vector3, h: float, jag: float) -> void:
	var flutes := 20
	var sides := 40
	var y := 0.0
	var phase := _rng.randf_range(0.0, 1.0)
	while y < h - 0.01:
		var dh := minf(DRUM_M, h - y)
		var last := y + dh >= h - 0.01
		var rings := [0.0, 0.18, dh - 0.18, dh]
		var ring_pts: Array = []
		for ri in rings.size():
			var ry: float = rings[ri]
			var shrink := 0.965 if ri == 0 or ri == 3 else 1.0
			var taper := 1.0 - 0.1 * ((y + ry) / (COLUMN_H + 4.0))
			var pts := []
			for s in sides + 1:
				var a := TAU * float(s) / float(sides)
				var flute := 1.0 - 0.045 * pow(absf(sin(a * float(flutes) * 0.5)), 0.6)
				var r := COLUMN_R * taper * shrink * flute
				var top := 0.0
				if last and ri == 3 and jag > 0.0:
					top = jag * (0.5 + 0.5 * sin(a * 3.0 + phase * 6.0)) * _rng.randf_range(0.5, 1.0)
				pts.append(at + Vector3(cos(a) * r, y + ry + top, sin(a) * r))
			ring_pts.append(pts)
		for ri in rings.size() - 1:
			var p0: Array = ring_pts[ri]
			var p1: Array = ring_pts[ri + 1]
			for s in sides:
				var a := TAU * (float(s) + 0.5) / float(sides)
				var nn := Vector3(cos(a), 0, sin(a))
				_quad(p0[s], p0[s + 1], p1[s + 1], p1[s], nn, STONE, 0.85)
		if last:
			# the top: a broken one's torn face, else the drum's bed under the capital
			var top_pts: Array = ring_pts[3]
			var c := at + Vector3.UP * (y + dh + (jag * 0.3 if jag > 0.0 else 0.0))
			for s in sides:
				_tri(c, top_pts[s + 1], top_pts[s], Vector3.UP, STONE_DARK if jag > 0.0 else STONE, 0.5 if jag > 0.0 else 0.85)
		y += dh


## A Doric capital at `at` (the shaft's top): the necking, the swelling echinus, the square abacus.
func _capital(at: Vector3) -> void:
	_frustum(at, COLUMN_R * 0.93, COLUMN_R * 0.95, 0.5, 32, STONE, 0.85)
	_frustum(at + Vector3.UP * 0.5, COLUMN_R * 0.95, COLUMN_R * 1.42, 1.5, 32, STONE_WARM, 0.85)
	_box(at + Vector3.UP * 2.6, Vector3(COLUMN_R * 3.1, 1.2, COLUMN_R * 3.1), Basis(), STONE_WARM, 0.85)


## A drum lying on its side at `at` (its axis along `dir`, centre at its radius over the floor).
func _drum_lying(at: Vector3, dir: Vector3, length: float) -> void:
	var sides := 32
	var d := dir.normalized()
	var u := Vector3.UP
	var v := d.cross(u)
	var c0 := at - d * length * 0.5
	var c1 := at + d * length * 0.5
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var f0 := 1.0 - 0.045 * pow(absf(sin(a0 * 10.0)), 0.6)
		var f1 := 1.0 - 0.045 * pow(absf(sin(a1 * 10.0)), 0.6)
		var o0 := (u * cos(a0) + v * sin(a0)) * COLUMN_R * f0
		var o1 := (u * cos(a1) + v * sin(a1)) * COLUMN_R * f1
		var nn := (u * cos((a0 + a1) * 0.5) + v * sin((a0 + a1) * 0.5))
		_quad(c0 + o0, c0 + o1, c1 + o1, c1 + o0, nn, STONE, 0.85)
		_tri(c0, c0 + o1, c0 + o0, -d, STONE_WARM, 0.85)
		_tri(c1, c1 + o0, c1 + o1, d, STONE_WARM, 0.85)
	_shape(at, Vector3(length, COLUMN_R * 1.8, COLUMN_R * 1.8), Basis(d, Vector3.UP, d.cross(Vector3.UP)))


## The east wall: the hall's full height, a crack through its north half where the sun comes in, pilasters
## framing the carving, a cornice.
func _end_wall() -> void:
	var x := 150.5
	_ruined_wall(Vector3(x, 0, -40.0), Vector3(x, 0, -6.0), 5.0, 56.0)
	_ruined_wall(Vector3(x, 0, -6.0), Vector3(x, 0, 12.0), 5.0, 54.0)
	# the crack: a gap from 12 to 15 above 30 m, the wall north of it lower
	_ruined_wall(Vector3(x, 0, 12.0), Vector3(x, 0, 15.0), 5.0, 30.0)
	_ruined_wall(Vector3(x, 0, 15.0), Vector3(x, 0, 32.0), 5.0, 42.0)
	for z: float in [-24.0, 16.0]:
		_box(P(x - 3.0, 22.0, z), Vector3(2.0, 44.0, 4.0), Basis(), STONE_WARM, 0.85)
		_box(P(x - 3.0, 1.0, z), Vector3(3.0, 2.0, 5.0), Basis(), STONE_DARK, 0.85)


## The carving on the east wall, facing down the hall (-x): a framed panel, a gilt sun over five giant kings in low
## relief, arms raised to it, the middle one crowned; a band of cloud scrolls under their feet.
func _carving() -> void:
	var fx := 147.6
	var cz := -4.0
	var w := 36.0
	var top := 36.0
	var bottom := 7.0
	var face := Basis(Vector3(0, 0, -1), Vector3.UP, Vector3(1, 0, 0))   # local x across (toward -z), z into the wall
	# the panel and its frame
	_box(P(fx + 0.4, (top + bottom) * 0.5, cz), Vector3(0.8, top - bottom, w), Basis(), Color(0.8, 0.77, 0.7), 0.3)
	for y: float in [bottom - 0.8, top + 0.8]:
		_box(P(fx - 0.2, y, cz), Vector3(1.8, 1.6, w + 3.2), Basis(), STONE_WARM, 0.85)
	for z: float in [cz - w * 0.5 - 0.8, cz + w * 0.5 + 0.8]:
		_box(P(fx - 0.2, (top + bottom) * 0.5, z), Vector3(1.8, top - bottom + 3.2, 1.6), Basis(), STONE_WARM, 0.85)
	var relief := Color(0.84, 0.8, 0.72)
	# the sun: a gilt disc and its rays
	var sun := P(fx - 0.3, 31.6, cz)
	_disc(sun, Vector3(-1, 0, 0), 2.4, 0.6, GILT, 0.15)
	for k in 12:
		var a := TAU * float(k) / 12.0
		var at := sun + Vector3(0, sin(a), cos(a)) * 3.8
		_box(at + Vector3(-0.1, 0, 0), Vector3(0.5, 2.2, 0.7), Basis(Vector3.RIGHT, PI * 0.5 - a), GILT, 0.15)
	# five kings, the middle one tallest and crowned
	for k in 5:
		var z := cz - 14.0 + 7.0 * float(k)
		var tall := 1.0 + (0.14 if k == 2 else 0.0) - 0.04 * absf(float(k) - 2.0)
		_figure(P(fx - 0.3, bottom + 2.6, z), tall * 0.68, k == 2, relief, float(k))
	# the cloud scrolls along the panel's foot
	for k in 9:
		var z := cz - w * 0.5 + 2.2 + 4.0 * float(k)
		_disc(P(fx - 0.2, bottom + 1.4, z), Vector3(-1, 0, 0), 1.9, 0.5, relief, 0.3)
	_shape(P(fx + 1.0, 22.0, cz), Vector3(3.0, 44.0, w + 4.0))


## A king in low relief standing at `feet` on the wall (facing -x), `tall` x 22 m: one outline cut out of the stone
## and standing proud of it (a long robe to the ground, broad shoulders, both arms raised to the sun, open hands),
## a round head over it, a gilt crown on the middle one. `which` turns his arms a little, so no two are alike.
func _figure(feet: Vector3, tall: float, crowned: bool, col: Color, which: float) -> void:
	var s := tall
	var depth := 1.0
	var lift := 0.6 * sin(which * 2.3)
	var half := [Vector2(0.0, 0.0), Vector2(3.4, 0.0), Vector2(3.0, 2.0), Vector2(2.4, 6.0), Vector2(2.0, 10.0),
		Vector2(2.2, 12.6), Vector2(2.9, 14.2), Vector2(3.5, 15.4), Vector2(4.5 + lift * 0.3, 18.6 + lift),
		Vector2(5.2 + lift * 0.4, 21.6 + lift), Vector2(4.6 + lift * 0.4, 22.4 + lift), Vector2(3.9 + lift * 0.3, 21.8 + lift),
		Vector2(3.4 + lift * 0.2, 19.0 + lift), Vector2(2.4, 16.4), Vector2(1.1, 15.6), Vector2(0.75, 16.0)]
	var outline := PackedVector2Array()
	for k in range(half.size() - 1, -1, -1):
		var v: Vector2 = half[k]
		outline.append(Vector2(v.x, v.y) * s)
	for k in range(1, half.size() - 1):
		var v: Vector2 = half[k]
		outline.append(Vector2(-v.x, v.y) * s)
	_relief(feet, outline, depth, col)
	# the head, and the crown
	var head := PackedVector2Array()
	for k in 16:
		var a := TAU * float(k) / 16.0
		head.append(Vector2(cos(a) * 1.4, 17.5 + sin(a) * 1.55) * s)
	_relief(feet, head, depth * 1.1, col)
	if crowned:
		var crown := PackedVector2Array([Vector2(-1.2, 18.4), Vector2(1.2, 18.4), Vector2(1.45, 20.0), Vector2(0.75, 19.3),
			Vector2(0.0, 20.4), Vector2(-0.75, 19.3), Vector2(-1.45, 20.0)])
		for k in crown.size():
			crown[k] *= s
		_relief(feet + Vector3(-0.05, 0, 0), crown, depth * 1.25, GILT, 0.15)


## A flat outline (`pts`, across the wall and up, from `at`) standing `depth` m proud of the wall (toward -x): its
## face and its sides.
func _relief(at: Vector3, pts: PackedVector2Array, depth: float, col: Color, kind := 0.3) -> void:
	var tris := Geometry2D.triangulate_polygon(pts)
	if tris.is_empty():
		return
	var w := func(v: Vector2, d: float) -> Vector3: return at + Vector3(-d, v.y, v.x)
	for i in range(0, tris.size(), 3):
		_tri(w.call(pts[tris[i]], depth), w.call(pts[tris[i + 1]], depth), w.call(pts[tris[i + 2]], depth), Vector3(-1, 0, 0),
			col, kind)
		_tri(w.call(pts[tris[i]], depth), w.call(pts[tris[i + 2]], depth), w.call(pts[tris[i + 1]], depth), Vector3(-1, 0, 0),
			col, kind)
	for k in pts.size():
		var a := pts[k]
		var b := pts[(k + 1) % pts.size()]
		var e := (b - a).normalized()
		var n := Vector3(-0.35, -e.x, e.y).normalized()
		_quad(w.call(a, 0.0), w.call(b, 0.0), w.call(b, depth), w.call(a, depth), n, col, kind)
		_quad(w.call(a, 0.0), w.call(a, depth), w.call(b, depth), w.call(b, 0.0), -n, col, kind)


## The dais before the carving and the stone table on it (the gift's place, chapter 9).
func _dais_and_table() -> void:
	var t := JackPlaces.CASTLE_TABLE
	_box(P(t.x, 0.8, t.z), Vector3(32.0, 1.6, 28.0), Basis(), STONE_WARM, 0.85)
	_box(P(t.x, 2.2, t.z), Vector3(26.0, 1.2, 22.0), Basis(), STONE, 0.85)
	var top := 2.8 + 11.0
	_box(P(t.x, top - 1.0, t.z), Vector3(24.0, 2.0, 11.0), Basis(), STONE_WARM, 0.85)
	_box(P(t.x, top - 2.4, t.z), Vector3(22.6, 0.8, 9.6), Basis(), STONE, 0.85)
	for dx: float in [-8.0, 8.0]:
		# trestle legs, shaped: a foot, a waisted upright, a head
		_box(P(t.x + dx, 3.6, t.z), Vector3(4.0, 1.6, 10.0), Basis(), STONE, 0.85)
		_box(P(t.x + dx, 7.8, t.z), Vector3(2.4, 7.0, 6.0), Basis(), STONE_WARM, 0.85)
		_box(P(t.x + dx, top - 3.6, t.z), Vector3(3.6, 1.6, 9.0), Basis(), STONE, 0.85)
	_box(P(t.x, 6.0, t.z), Vector3(14.0, 1.4, 1.6), Basis(), STONE, 0.85)
	_shape(P(t.x, 1.4, t.z), Vector3(32.0, 2.8, 28.0))
	_shape(P(t.x, top * 0.5 + 1.4, t.z), Vector3(24.0, top - 2.8, 11.0))


## Fallen blocks over the floor, mostly along the walls they fell from.
func _rubble() -> void:
	for k in 22:
		var by_south := k % 2 == 0
		var x := _rng.randf_range(30.0, 146.0)
		var z := (-33.0 + _rng.randf_range(0.0, 6.0)) if by_south else (25.0 - _rng.randf_range(0.0, 6.0))
		if absf(x - JackPlaces.CASTLE_HARP.x) < 9.0 and by_south:
			continue
		if absf(x - JackPlaces.CASTLE_NEST.x) < 10.0 and not by_south:
			continue
		var size := Vector3(_rng.randf_range(4.5, 7.5), 2.6, _rng.randf_range(3.0, 5.0)) * _rng.randf_range(0.7, 1.15)
		_box(P(x, size.y * 0.4, z), size, Basis.from_euler(Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(0, TAU),
			_rng.randf_range(-0.3, 0.3))), STONE, 1.0)
	# smaller spalls
	for k in 30:
		var x := _rng.randf_range(26.0, 148.0)
		var z := _rng.randf_range(-36.0, 28.0)
		if absf(z - (-4.0)) < 12.0:
			continue
		var sz := _rng.randf_range(0.8, 2.0)
		_box(P(x, sz * 0.3, z), Vector3(sz * 1.4, sz, sz * 1.1), Basis.from_euler(Vector3(_rng.randf(), _rng.randf() * TAU, _rng.randf())),
			STONE_DARK, 0.5)


# --------------------------------------------------------------------------- the beanstalk come in, the props

func _creepers() -> void:
	var paths: Array = []
	var start := P(-1.0, 0.4, 8.0)
	# over the floor to the north pier and up its west face
	var a := PackedVector3Array()
	for k in 9:
		var t := float(k) / 8.0
		a.append(start.lerp(P(16.5, 0.4, 12.0), t) + Vector3(0, 0, sin(t * 5.0) * 1.2))
	paths.append({"pts": a, "face": Vector3.UP})
	var up := PackedVector3Array()
	for k in 12:
		var t := float(k) / 11.0
		up.append(P(17.3, 0.6 + t * 30.0, 12.0 + sin(t * 7.0) * 1.6 + t * 2.0))
	paths.append({"pts": up, "face": Vector3(-1, 0, 0)})
	# along the north wall's foot into the hall
	var b := PackedVector3Array()
	for k in 14:
		var t := float(k) / 13.0
		b.append(start.lerp(P(64.0, 0.4, 26.0), t) + Vector3(0, 0, sin(t * 9.0) * 1.8))
	paths.append({"pts": b, "face": Vector3.UP})
	# short runners out over the flags
	for k in 5:
		var c := PackedVector3Array()
		var dir := Vector3(cos(-0.9 + 0.45 * float(k)), 0, sin(-0.9 + 0.45 * float(k)))
		for j in 6:
			var t := float(j) / 5.0
			c.append(start + dir * (8.0 + 18.0 * t) + Vector3(0, 0.3, 0) + dir.cross(Vector3.UP) * sin(t * 4.0 + float(k)) * 1.5)
		paths.append({"pts": c, "face": Vector3.UP})
	for path: Dictionary in paths:
		var pts: PackedVector3Array = path.pts
		for k in pts.size():
			pts[k] = S(pts[k])
		path.pts = pts
	var mesh := BeanstalkModel.creeper(paths, 0.55 * K, 3.2 * K, 515)
	creepers = MeshInstance3D.new()
	creepers.name = "Creepers"
	creepers.mesh = mesh
	creepers.position = Vector3.ZERO
	var bark := BeanstalkModel.material(0, 400.0)
	bark.set_shader_parameter("wind", 0.0)
	var leaf := BeanstalkModel.material(1, 400.0)
	leaf.set_shader_parameter("wind", 0.4)
	creepers.set_surface_override_material(0, bark)
	if mesh.get_surface_count() > 1:
		creepers.set_surface_override_material(1, leaf)
	creepers.visibility_range_end = 600.0
	add_child(creepers)


func _props() -> void:
	var t := JackPlaces.castle_point(JackPlaces.CASTLE_TABLE)
	horn = JackProps.kings_horn()
	horn.position = t + Vector3(0, 13.95 * K, 0)
	horn.rotation.y = 0.35
	horn.scale = Vector3.ONE * 2.6 * K
	add_child(horn)
	var runner := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(20.0, 0.12, 4.0) * K
	runner.mesh = rb
	runner.material_override = JackProps.mat(Color(0.5, 0.12, 0.1), 0.95)
	runner.position = t + Vector3(0, 13.86 * K, 0)
	add_child(runner)
	harp = JackProps.harp()
	harp.position = JackPlaces.castle_point(JackPlaces.CASTLE_HARP) + Vector3(0, 2.0 * K, 0)
	harp.rotation.y = 0.5
	harp.scale = Vector3.ONE * 4.0 * K
	add_child(harp)
	var plinth := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(14.0, 2.0, 9.0) * K
	plinth.mesh = pb
	plinth.material_override = stone_mesh.material_override
	plinth.position = JackPlaces.castle_point(JackPlaces.CASTLE_HARP) + Vector3(0, 1.0 * K, 0)
	plinth.rotation.y = 0.5
	add_child(plinth)
	_shape(P(JackPlaces.CASTLE_HARP.x, 10.0, JackPlaces.CASTLE_HARP.z), Vector3(14.0, 20.0, 9.0), Basis(Vector3.UP, 0.5))
	nest = JackProps.nest()
	nest.position = JackPlaces.castle_point(JackPlaces.CASTLE_NEST)
	nest.scale = Vector3.ONE * 3.4 * K
	(nest.get_node("Egg") as Node3D).visible = false
	add_child(nest)
	# the nest's place: two fallen drums sheltering it, and a few long white feathers
	var c := P(JackPlaces.CASTLE_NEST.x, 0.0, JackPlaces.CASTLE_NEST.z)
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_drum_lying(c + Vector3(-9.0, COLUMN_R, -2.0), Vector3(0.3, 0, 1).normalized(), DRUM_M)
	_drum_lying(c + Vector3(3.0, COLUMN_R, 8.0), Vector3(1, 0, -0.2).normalized(), DRUM_M)
	var extra := MeshInstance3D.new()
	extra.mesh = _st.commit()
	_st = null
	extra.material_override = stone_mesh.material_override
	add_child(extra)
	for k in 5:
		var f := JackProps.feather()
		f.position = S(c + Vector3(_rng.randf_range(-7, 7), 0.15, _rng.randf_range(-7, 7)))
		f.rotation = Vector3(0, _rng.randf() * TAU, 0)
		f.scale = Vector3.ONE * 2.6 * K
		add_child(f)
	for node: Node3D in [horn, harp, nest]:
		BeanstalkSite._set_range(node, 420.0 * K)


## Warm light where each thing is (the table, the harp, the nest, the carving) and the sun's shafts through the
## breaches.
func _lights() -> void:
	var warm := Color(1.0, 0.82, 0.58)
	var spots := [[JackPlaces.CASTLE_TABLE, Vector3(-6, 24, 0), 34.0, 1.6], [JackPlaces.CASTLE_HARP, Vector3(-6, 20, 6), 30.0, 1.5],
		[JackPlaces.CASTLE_NEST, Vector3(4, 12, -4), 22.0, 1.2], [JackPlaces.CASTLE_CARVING, Vector3(-16, 22, 0), 38.0, 1.4]]
	for sp: Array in spots:
		var l := OmniLight3D.new()
		l.light_color = warm
		l.light_energy = float(sp[3])
		l.omni_range = float(sp[2]) * K
		l.omni_attenuation = 1.2
		l.position = JackPlaces.castle_point(sp[0]) + (sp[1] as Vector3) * K
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 260.0 * K
		l.distance_fade_length = 60.0
		add_child(l)
	var shaft_mat := ShaderMaterial.new()
	shaft_mat.shader = load("res://assets/shaders/jack_light_shaft.gdshader") as Shader
	# through the south breach onto the harp, through the east crack onto the table and carving, through the north
	# breaches across the floor
	for s: Array in [[Vector3(120.5, 40, -40), JackPlaces.CASTLE_HARP + Vector3(0, 4, 0), 8.0],
			[Vector3(150.5, 44, 13.5), JackPlaces.CASTLE_TABLE + Vector3(4, 12, 2), 6.0],
			[Vector3(51.0, 34, 32), Vector3(56.0, 0, 4.0), 9.0], [Vector3(92.0, 38, 32), Vector3(98.0, 0, 6.0), 7.0]]:
		_shaft_of_light(S(P(s[0].x, s[0].y, s[0].z)), S(P(s[1].x, s[1].y, s[1].z)), float(s[2]) * K, shaft_mat)


func _shaft_of_light(from: Vector3, to: Vector3, width: float, m: ShaderMaterial) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	var length := from.distance_to(to)
	q.size = Vector2(width, length)
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the quad's top (UV.y 0) at the gap; a cross of two along the shaft, so it reads from every side
	var up := (from - to).normalized()
	for k in 2:
		var m2 := mi if k == 0 else mi.duplicate() as MeshInstance3D
		var side := up.cross(Vector3.UP).normalized().rotated(up, PI * 0.5 * float(k))
		m2.transform = Transform3D(Basis(side, up, side.cross(up).normalized()), (from + to) * 0.5)
		m2.visibility_range_end = 360.0 * K
		add_child(m2)


func _clouds() -> void:
	var r := JackPlaces.ROOT
	cloud_material = JackClouds.material()
	JackClouds.light_from_sun(cloud_material, get_tree() if is_inside_tree() else null)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var lo3 := S(Vector3(r.x - 34.0, floor_y, r.z - 66.0))
	var hi3 := S(Vector3(r.x + 186.0, floor_y, r.z + 58.0))
	var lo := Vector2(lo3.x, lo3.z)
	var hi := Vector2(hi3.x, hi3.z)
	var puffs := JackClouds.cumulus(lo, hi, floor_y - 40.0 * K, floor_y + 9.0 * K, rng, 52, 0.5)
	var bank := MeshInstance3D.new()
	bank.name = "CloudBank"
	bank.mesh = JackClouds.bank(puffs, 11)
	bank.material_override = cloud_material
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bank.visibility_range_end = 2600.0
	add_child(bank)
	clouds.append(bank)
	# mist lying low over the floor, thicker in the corners and along the walls
	var mist: Array = []
	for k in 16:
		var along := k % 2 == 0
		var x := rng.randf_range(28.0, 148.0)
		var z := (-33.0 if k % 4 == 0 else 26.0) if along else rng.randf_range(-36.0, 28.0)
		if not along and absf(z + 4.0) < 10.0:
			z += 18.0 * signf(z + 4.0 + 0.01)
		# (kept off the nest, the harp and the table, so what the giant is looking for stands clear of it)
		var clear := true
		for spot: Vector3 in [JackPlaces.CASTLE_NEST, JackPlaces.CASTLE_HARP, JackPlaces.CASTLE_TABLE]:
			clear = clear and Vector2(x - spot.x, z - spot.z).length() > 20.0
		if not clear:
			continue
		mist.append({"c": S(P(x, 0.3, z)), "r": Vector3(rng.randf_range(9, 16), rng.randf_range(1.2, 2.0), rng.randf_range(6, 11)) * K,
			"flat": 0.2, "h": 0.6, "op": 0.26})
	var mm := MeshInstance3D.new()
	mm.name = "Mist"
	mm.mesh = JackClouds.bank(mist, 12)
	mm.material_override = JackClouds.material(0.0, 1.0)
	(mm.material_override as ShaderMaterial).set_shader_parameter("brightness", 1.08)
	JackClouds.light_from_sun(mm.material_override as ShaderMaterial, get_tree() if is_inside_tree() else null)
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mm.visibility_range_end = 500.0 * K
	add_child(mm)
	clouds.append(mm)


# --------------------------------------------------------------------------- mesh helpers

func _shape(at: Vector3, size: Vector3, basis := Basis()) -> void:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size * K
	cs.shape = b
	cs.transform = Transform3D(basis, S(at))
	_body.add_child(cs)


func _shape_cyl(at: Vector3, radius: float, h: float) -> void:
	var cs := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius * K
	c.height = h * K
	cs.shape = c
	cs.position = S(at)
	_body.add_child(cs)


func _tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, kind: float) -> void:
	var cc := Color(col, kind)
	for p: Vector3 in [a, b, c]:
		_st.set_color(cc)
		_st.set_normal(n)
		_st.add_vertex(S(p))


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, kind: float) -> void:
	_tri(a, c, b, n, col, kind)
	_tri(a, d, c, n, col, kind)


func _box(at: Vector3, size: Vector3, basis: Basis, col: Color, kind := 1.0) -> void:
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
		var wn := (basis * nrm).normalized()
		for idx: int in [0, 1, 2, 0, 2, 3]:
			_st.set_color(c)
			_st.set_normal(wn)
			_st.add_vertex(S(at + basis * (corners[idx] as Vector3)))


## A round frustum (a column's base, its capital's echinus) from `at` up `h`, radius r0 at its foot, r1 at its top.
func _frustum(at: Vector3, r0: float, r1: float, h: float, sides: int, col: Color, kind: float) -> void:
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var nn := (Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5)) + Vector3.UP * (r0 - r1) / maxf(h, 0.01)).normalized()
		_quad(at + d0 * r0, at + d1 * r0, at + d1 * r1 + Vector3.UP * h, at + d0 * r1 + Vector3.UP * h, nn, col, kind)
		_tri(at + Vector3.UP * h, at + d1 * r1 + Vector3.UP * h, at + d0 * r1 + Vector3.UP * h, Vector3.UP, col, kind)


## A disc standing out of the wall at `at`, facing `n`, `r` in radius, `depth` thick (a head, the sun, a scroll).
func _disc(at: Vector3, n: Vector3, r: float, depth: float, col: Color, kind: float) -> void:
	var sides := 18
	var u := n.cross(Vector3.UP).normalized()
	if u.length_squared() < 0.01:
		u = Vector3.RIGHT
	var v := n.cross(u).normalized()
	var front := at + n * depth
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var e0 := (u * cos(a0) + v * sin(a0)) * r
		var e1 := (u * cos(a1) + v * sin(a1)) * r
		_tri(front, front + e1 * 0.92, front + e0 * 0.92, n, col, kind)
		var side_n := (u * cos((a0 + a1) * 0.5) + v * sin((a0 + a1) * 0.5) + n * 0.4).normalized()
		_quad(at + e0, at + e1, front + e1 * 0.92, front + e0 * 0.92, side_n, col, kind)
