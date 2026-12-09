class_name KingsFieldSetting
extends LandSetting
## E5 (decision E5-5): the King's Field's setting - the old kings' high field was grey and plain:
##   * the muster floor: great flagstones round where the empty king keeps his vigil, sunk, split and gapped, and the
##     processional way of them from the muster-ring's gate to his place;
##   * the crags under the Horns behind him: broken outcrops along the field's north step and buttresses of rock up the
##     rise to the rim, so the wall behind the field has shape;
##   * stones fallen from the muster-ring and the barrows, scattered;
##   * his two banners rotted to rags: long tattered cloths on weathered poles instead of the plain flags.
## Added by LandSettings where the field's chunk loads. Presentation only.

const NAME := "KingsFieldSetting"
const VIGIL := Vector2(-700, -1504)
const GATE := Vector2(-604, -1498)
const BANNERS := [Vector2(-742, -1530), Vector2(-660, -1530)]
const GROUPS := ["floor", "step", "rise", "scatter", "banners"]
const CLOTH := Color(0.3, 0.1, 0.085)
## The field's rock: a shade darker than the scatter's, as the terrain's own faces are.
const ROCK := Color(0.36, 0.355, 0.345)
const TIMBER := Color(0.27, 0.23, 0.19)

static var _cloth_mat: StandardMaterial3D = null
var _hid_banners := false


func groups() -> PackedStringArray:
	return PackedStringArray(GROUPS)


func probes() -> Array:
	return [VIGIL, Vector2(-700, -1600), Vector2(-700, -1700), Vector2(-820, -1680), Vector2(-580, -1680), GATE]


func _style(g: String) -> Array:
	return [600.0 if g in ["floor", "scatter", "banners"] else 1600.0, g != "floor"]


func _process(delta: float) -> void:
	super(delta)
	if not _hid_banners and "banners" in built:
		_hid_banners = true
		_hide_old_banners()


## The plain flags the world data drew where the rags now hang (their meshes hidden; the nodes kept).
func _hide_old_banners() -> void:
	var root := get_parent()
	while root != null and not (root is TerrainChunk):
		root = root.get_parent()
	if root == null:
		return
	for n: Node in root.find_children("*kingsward*banner*", "", true, false):
		for c: Node in n.get_children():
			if c is GeometryInstance3D:
				(c as GeometryInstance3D).visible = false


func _add(g: String, mesh: ArrayMesh) -> void:
	super(g, mesh)
	if g == "banners" and mesh != null:
		var mi := get_node_or_null(g.capitalize()) as MeshInstance3D
		if mi != null:
			mi.material_override = null   # (two surfaces: the timber's stone material and the cloth's)


func _build(g: String) -> ArrayMesh:
	var kit := RockKit.new(6101 + GROUPS.find(g) * 7919)
	var r := kit.rng()
	match g:
		"floor":
			# rings of flagstones round his place, and the processional way to it from the gate
			for ring in 5:
				var rad := 13.0 + float(ring) * 8.0
				var count := int(TAU * rad / 7.0)
				for k in count:
					if r.randf() < 0.1 + 0.12 * float(ring):
						continue   # (gaps where a stone is gone)
					var a := TAU * (float(k) + r.randf_range(-0.15, 0.15)) / float(count) + float(ring) * 0.3
					var p := VIGIL + Vector2(cos(a), sin(a)) * (rad + r.randf_range(-1.2, 1.2))
					_flag(kit, p, Vector2(r.randf_range(3.0, 3.6), r.randf_range(3.2, 3.8)), a + PI * 0.5)
			var way := GATE - VIGIL
			var n := int(way.length() / 6.5)
			for k in range(3, n):
				var c := VIGIL + way * (float(k) / float(n))
				var side := way.normalized().orthogonal()
				for s: float in [-1.0, 1.0]:
					if r.randf() < 0.25:
						continue
					_flag(kit, c + side * s * r.randf_range(3.2, 3.8), Vector2(r.randf_range(2.6, 3.1), r.randf_range(2.6, 3.1)),
						atan2(way.y, way.x) + r.randf_range(-0.08, 0.08))
		"step":
			# outcrops along the field's north step (where the field rises to the Horns' foot)
			var x := -850.0
			while x < -560.0:
				var foot := _foot(Vector2(x, -1540.0), Vector2(0, -1), 7.0, 90.0)
				var by := _h(foot.x, foot.y - 3.0) - 4.0
				var hh := r.randf_range(9.0, 20.0)
				kit.crag(Vector3(foot.x, by, foot.y - r.randf_range(4.0, 10.0)), hh, Vector3(r.randf_range(10.0, 16.0), 0, r.randf_range(7.0, 11.0)),
					ROCK.darkened(r.randf_range(0.0, 0.15)), Vector3(r.randf_range(-3, 3), 0, -hh * 0.3),
					r.randi_range(6, 8), 0.45, 0.45)
				x += r.randf_range(22.0, 36.0)
		"rise":
			# buttresses up the rise to the rim behind him: two rows, taller as they go back
			var x := -870.0 + r.randf_range(0.0, 8.0)
			while x < -520.0:
				var z := -1672.0 + r.randf_range(-10.0, 10.0)
				var by := _h(x, z) - 8.0
				var hh := r.randf_range(36.0, 70.0)
				kit.crag(Vector3(x, by, z), hh, Vector3(r.randf_range(14.0, 22.0), 0, r.randf_range(10.0, 15.0)),
					ROCK.lerp(DARK, r.randf_range(0.0, 0.5)), Vector3(r.randf_range(-4, 4), 0, -hh * 0.3), r.randi_range(6, 8), 0.45, 0.4)
				x += r.randf_range(26.0, 40.0)
		"scatter":
			# stones fallen from the muster-ring and the barrows, and a few boulders brought down off the Horns
			for k in 70:
				var a := r.randf() * TAU
				var rad := r.randf_range(50.0, 120.0)
				var p := Vector2(-700, -1460) + Vector2(cos(a), sin(a)) * rad
				if p.distance_to(VIGIL) < 46.0 or _on_way(p):
					continue
				var s := r.randf_range(0.8, 3.2) * (2.0 if r.randf() < 0.12 else 1.0)
				if r.randf() < 0.5:
					kit.boulder(Vector3(p.x, _h(p.x, p.y) - s * 0.35, p.y), Vector3(s, s * 0.6, s * 0.8),
						ROCK.lerp(STONE_WARM, r.randf() * 0.5).darkened(r.randf_range(0.0, 0.15)), 0.35)
				else:
					# a dressed block of the ring, fallen and half sunk
					kit.block(Vector3(p.x, _h(p.x, p.y) + s * 0.15, p.y), Vector3(s * 1.3, s * 0.45, s * 0.7),
						Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.25, 0.25)), ROCK.darkened(r.randf_range(0.0, 0.15)),
						0.3, 0.08)
		"banners":
			return _banners(kit)
	return kit.mesh()


func _on_way(p: Vector2) -> bool:
	var way := GATE - VIGIL
	var t := clampf((p - VIGIL).dot(way) / way.length_squared(), 0.0, 1.0)
	return p.distance_to(VIGIL + way * t) < 10.0


## A flagstone `half` (x along `yaw`, y across) laid flush in the ground at `p`, tipped a little, its edges worn.
func _flag(kit: RockKit, p: Vector2, half: Vector2, yaw: float) -> void:
	var r := kit.rng()
	var gy := _h(p.x, p.y)
	var b := Basis(Vector3.UP, -yaw) * Basis(Vector3.RIGHT, r.randf_range(-0.04, 0.04)) * Basis(Vector3.BACK, r.randf_range(-0.04, 0.04))
	kit.block(Vector3(p.x, gy - 0.38 + r.randf_range(-0.1, 0.05), p.y), Vector3(half.x, 0.45, half.y), b,
		Color(0.34, 0.33, 0.31).darkened(r.randf_range(0.0, 0.2)), 0.12, 0.04)


## The two banners: weathered poles and cross-bars (stone material) and long cloths rotted to rags (their own material).
func _banners(kit: RockKit) -> ArrayMesh:
	var r := kit.rng()
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for at: Vector2 in BANNERS:
		var gy := _h(at.x, at.y)
		var top := gy + 30.0
		kit._limb(Vector3(at.x, gy - 1.0, at.y), Vector3(at.x + 0.2, top + 1.2, at.y), 0.55, 0.4, TIMBER)
		var bar_l := Vector3(at.x - 0.6, top, at.y)
		var bar_r := Vector3(at.x + 9.0, top - 0.3, at.y)
		kit._limb(bar_l, bar_r, 0.3, 0.26, TIMBER)
		_rag(cloth, bar_l + Vector3(0.8, -0.3, 0.0), 7.6, 17.0, r)
	var m := kit.mesh()
	if m == null:
		return null
	m.surface_set_material(0, material())
	cloth.generate_normals()
	var arrays := cloth.commit_to_arrays()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(1, cloth_material())
	return m


## A cloth hung from `from` along +x, `width` wide and `length` long: its hem ragged, holes rotted through it, a dark
## border at its head, folded a little as it hangs and swung back at the foot by the wind.
func _rag(st: SurfaceTool, from: Vector3, width: float, length: float, r: RandomNumberGenerator) -> void:
	var cols := 12
	var rows := 16
	var hem: Array[float] = []
	for k in cols + 1:
		hem.append(length * r.randf_range(0.5, 1.0) * (0.75 + 0.25 * absf(sin(float(k) * 1.3))))
	var grid: Array = []
	for i in rows + 1:
		var row: Array = []
		var f := float(i) / float(rows)
		for k in cols + 1:
			var x := width * float(k) / float(cols)
			var y := -length * f
			var fold := 0.35 * sin(float(k) * 1.9 + f * 2.0) * (0.3 + f)
			var blow := -2.2 * f * f
			row.append(from + Vector3(x + 0.3 * sin(f * 3.0), y, fold + blow))
		grid.append(row)
	for i in rows:
		for k in cols:
			var f := float(i + 1) / float(rows)
			if -length * f < -minf(hem[k], hem[k + 1]):
				continue   # past the ragged hem
			if i > 1 and r.randf() < 0.07:
				continue   # a hole rotted through
			var shade := 0.75 + 0.25 * r.randf()
			var c := CLOTH * shade
			if i == 0:
				c = Color(0.22, 0.16, 0.1)
			c.a = 1.0
			for v: Vector3 in [grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i][k], grid[i + 1][k + 1], grid[i + 1][k]]:
				st.set_color(c)
				st.add_vertex(v)


static func cloth_material() -> StandardMaterial3D:
	if _cloth_mat == null:
		_cloth_mat = StandardMaterial3D.new()
		_cloth_mat.vertex_color_use_as_albedo = true
		_cloth_mat.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
		_cloth_mat.roughness = 0.95
		_cloth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _cloth_mat
