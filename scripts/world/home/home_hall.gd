class_name HomeHall
extends Node3D
## LATE1 (docs/systems/LATE1.md, owner decision E): the trophy hall in the giant's home - ten plinths in the castle's
## colonnades, one for each titan in the roster's order: the first five between the south row's columns, the next
## four between the north row's (west to east, where no fallen drum lies), and the last - the Worldbreaker's - on
## the old kings' dais by their table. Each is dressed stone with a gilt rim and a name plaque on its face toward the
## nave; a slain titan's trophy (his HUNT1 piece, its own meshes from the giant's parts, coloured as what it is made
## of) floats over his plinth in a soft gold glow, turning slowly, while it is not worn. A titan still to hunt has a
## "?" and an empty plinth; a trophy he wears says so on its plaque. By the gate: his hearth (a ring of stones and a
## fire) and a ring of gold light on the floor (the way back down). HomeSite makes it and refreshes it (refresh()).
## Built in code from primitives and the castle's own stone material; no new assets.

## Castle-local (JackPlaces.castle_point offsets) plinth places, in the roster's order; y is the floor under it (the
## dais is 2.8 m up).
const PLINTHS := [Vector3(46, 0, -22), Vector3(62, 0, -22), Vector3(78, 0, -22), Vector3(94, 0, -22), Vector3(110, 0, -22),
	Vector3(62, 0, 14), Vector3(78, 0, 14), Vector3(94, 0, 14), Vector3(110, 0, 14), Vector3(112, 2.8, 5.5)]
const HEARTH := Vector3(34.0, 0.0, -11.0)
const RING := Vector3(12.0, 0.0, -4.0)
const FOOT := Vector3(7.2, 1.4, 7.2)
const SHAFT := Vector3(5.6, 10.0, 5.6)
const CAP := Vector3(6.6, 1.0, 6.6)
const TOP_Y := 12.4
const TROPHY_M := 7.5
const STAND_DEG := 70.0
const FLOAT_M := 4.6
const SPIN := 0.25
const PLAQUE_Y := 5.0
const STONE := Color(0.8, 0.77, 0.7)
const STONE_DARK := Color(0.62, 0.6, 0.56)
const GILT := Color(0.86, 0.68, 0.3)
## Trophy colours by what the part's mesh name says it is made of (the giant's parts load plain white).
const TINTS := [
	["gilded", Color(0.95, 0.74, 0.3), 0.9, 0.3, 0.0], ["bronze", Color(0.78, 0.48, 0.22), 0.9, 0.35, 0.0],
	["iron", Color(0.38, 0.39, 0.42), 0.8, 0.45, 0.0], ["frost", Color(0.72, 0.9, 1.0), 0.1, 0.12, 0.35],
	["storm", Color(0.36, 0.44, 0.72), 0.4, 0.3, 0.45], ["warden", Color(0.42, 0.62, 0.3), 0.0, 0.6, 0.3],
	["keystone", Color(0.76, 0.72, 0.62), 0.0, 0.8, 0.0], ["quarry", Color(0.6, 0.56, 0.5), 0.0, 0.85, 0.0],
	["jaw", Color(0.9, 0.86, 0.74), 0.0, 0.6, 0.0], ["tooth", Color(0.92, 0.88, 0.76), 0.0, 0.6, 0.0],
	["horn", Color(0.58, 0.42, 0.28), 0.0, 0.5, 0.0]]

## Per plinth (roster order): {"titan", "at" (world, its foot's centre), "plaque": Label3D, "trophy": Node3D or null}.
var plinths: Array = []
var hearth_at := Vector3.ZERO
var ring_at := Vector3.ZERO
var fire: Node3D = null
var _material: Material = null
var _shown := {}
var _t := 0.0
var _fire_mat: StandardMaterial3D = null
var _fire_light: OmniLight3D = null


## `stone`: the castle's stone material (CloudCastle.stone_mesh's), so the plinths are of its stone.
func _init(stone: Material = null) -> void:
	_material = stone


func _ready() -> void:
	name = "HomeHall"
	_build()


func _build() -> void:
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roster := ExpansionState.roster()
	for i in PLINTHS.size():
		var at := place(PLINTHS[i])
		var aisle := _aisle(i)
		_box(st, at + Vector3(0, FOOT.y * 0.5, 0), FOOT, STONE_DARK, 0.85)
		_box(st, at + Vector3(0, FOOT.y + SHAFT.y * 0.5, 0), SHAFT, STONE, 0.85)
		_box(st, at + Vector3(0, FOOT.y + SHAFT.y + CAP.y * 0.5, 0), CAP, STONE, 0.85)
		_box(st, at + Vector3(0, TOP_Y + 0.12, 0), Vector3(CAP.x - 0.5, 0.24, CAP.z - 0.5), GILT, 0.15)
		# the plaque's gilt frame, on the face toward the aisle
		_box(st, at + Vector3(0, FOOT.y + PLAQUE_Y, 0) + aisle * (SHAFT.z * 0.5 + 0.06), Vector3(4.8, 2.4, 0.12), GILT, 0.15)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(FOOT.x, TOP_Y, FOOT.z)
		cs.shape = shape
		cs.position = at + Vector3(0, TOP_Y * 0.5, 0)
		body.add_child(cs)
		var plaque := Label3D.new()
		plaque.name = "Plaque%d" % i
		plaque.font_size = 96
		plaque.pixel_size = 0.0105
		plaque.outline_size = 18
		plaque.modulate = Color(0.24, 0.16, 0.06)
		plaque.outline_modulate = Color(0.98, 0.86, 0.5, 0.0)
		plaque.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plaque.width = 420.0
		plaque.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		plaque.double_sided = false
		plaque.position = at + Vector3(0, FOOT.y + PLAQUE_Y, 0) + aisle * (SHAFT.z * 0.5 + 0.14)
		plaque.basis = Basis.looking_at(-aisle, Vector3.UP)
		plaque.visibility_range_end = 220.0
		add_child(plaque)
		var titan := str((roster[i] as Dictionary).get("id", "")) if i < roster.size() else ""
		plinths.append({"titan": titan, "at": at, "plaque": plaque, "trophy": null})
	# the hearth: a ring of stones round a bed of embers, by the gate
	hearth_at = JackPlaces.castle_point(HEARTH)
	for k in 11:
		var a := TAU * float(k) / 11.0
		var p := hearth_at + Vector3(cos(a) * 5.2, 0.8, sin(a) * 5.2)
		_box(st, p, Vector3(2.6, 1.6, 2.0), STONE_DARK, 0.85, Basis(Vector3.UP, -a))
	ring_at = JackPlaces.castle_point(RING)
	var mesh := MeshInstance3D.new()
	mesh.name = "Plinths"
	mesh.mesh = st.commit()
	mesh.material_override = _material if _material != null else _plain(STONE, 0.0, 0.9)
	add_child(mesh)
	_build_fire()
	_build_ring()
	var glow := OmniLight3D.new()
	glow.name = "HallGlow"
	glow.light_color = Color(1.0, 0.86, 0.6)
	glow.light_energy = 1.3
	glow.position = place(Vector3(78, 26, -4))
	glow.omni_range = 70.0
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 260.0
	glow.distance_fade_length = 60.0
	add_child(glow)


func _build_fire() -> void:
	fire = Node3D.new()
	fire.name = "Hearth"
	fire.position = hearth_at
	fire.scale = Vector3.ONE * 1.8
	add_child(fire)
	var embers := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 2.3
	disc.bottom_radius = 2.5
	disc.height = 0.3
	embers.mesh = disc
	embers.position = Vector3(0, 0.15, 0)
	embers.material_override = _plain(Color(0.25, 0.08, 0.03), 0.0, 0.9, Color(1.0, 0.35, 0.08), 1.6)
	fire.add_child(embers)
	_fire_mat = _plain(Color(1.0, 0.6, 0.2), 0.0, 1.0, Color(1.0, 0.55, 0.15), 3.0)
	_fire_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fire_mat.albedo_color.a = 0.85
	for k in 5:
		var tongue := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.9 - 0.08 * k
		cone.height = 3.2 - 0.3 * k
		cone.radial_segments = 8
		tongue.mesh = cone
		tongue.name = "Flame%d" % k
		var a := TAU * float(k) / 5.0
		tongue.position = Vector3(cos(a) * 0.8 * float(k > 0), cone.height * 0.5 + 0.2, sin(a) * 0.8 * float(k > 0))
		tongue.material_override = _fire_mat
		tongue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire.add_child(tongue)
	_fire_light = OmniLight3D.new()
	_fire_light.light_color = Color(1.0, 0.62, 0.3)
	_fire_light.light_energy = 2.2
	_fire_light.omni_range = 36.0
	_fire_light.position = Vector3(0, 3.0, 0)
	_fire_light.distance_fade_enabled = true
	_fire_light.distance_fade_begin = 200.0
	_fire_light.distance_fade_length = 40.0
	fire.add_child(_fire_light)


func _build_ring() -> void:
	var ring := MeshInstance3D.new()
	ring.name = "WayDown"
	var torus := TorusMesh.new()
	torus.inner_radius = 6.6
	torus.outer_radius = 7.6
	torus.rings = 48
	ring.mesh = torus
	ring.position = ring_at + Vector3(0, 0.25, 0)
	ring.scale = Vector3(1.0, 0.35, 1.0)
	ring.material_override = _plain(GILT, 0.9, 0.3, Color(1.0, 0.8, 0.4), 1.4)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var beam := MeshInstance3D.new()
	beam.name = "WayDownLight"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 6.8
	cyl.bottom_radius = 7.1
	cyl.height = 40.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	beam.mesh = cyl
	beam.position = ring_at + Vector3(0, 20.0, 0)
	var bm := _plain(Color(1.0, 0.86, 0.5, 0.16), 0.0, 1.0, Color(1.0, 0.82, 0.45), 0.6)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)


## A castle-local point (x and z from the stalk's root, y up from the castle's floor) in the world.
static func place(local: Vector3) -> Vector3:
	return JackPlaces.castle_point(local) + Vector3(0, local.y, 0)


## Shows what GiantHome.hall says: each plinth's plaque, and the trophies standing on theirs.
func refresh(flags: Dictionary, eq: Dictionary) -> void:
	var rows := GiantHome.hall(flags, eq)
	for i in mini(rows.size(), plinths.size()):
		var row: Dictionary = rows[i]
		var pl: Dictionary = plinths[i]
		var plaque := pl.plaque as Label3D
		if not bool(row.slain):
			plaque.text = "?"
		elif bool(row.worn):
			plaque.text = "%s\nyou wear it" % str(row.name).to_upper()
		else:
			plaque.text = str(row.name).to_upper()
		var want := bool(row.shown)
		var have: Node3D = pl.trophy
		if want and have == null:
			pl.trophy = _trophy_for(row.trophy as Dictionary, pl.at as Vector3)
		elif not want and have != null:
			have.queue_free()
			pl.trophy = null


## How many trophies stand on their plinths now.
func shown_count() -> int:
	var n := 0
	for pl: Dictionary in plinths:
		if pl.trophy != null:
			n += 1
	return n


## Plinth `i`'s place for the giant to stand and press E (on the nave's side).
func spot_at(i: int) -> Vector3:
	var at: Vector3 = plinths[i].at
	return at + _aisle(i) * (FOOT.z * 0.5 + 3.0)


## The way plinth `i`'s plaque faces: toward the nave's middle line (the dais's, west down the hall).
static func _aisle(i: int) -> Vector3:
	if PLINTHS[i].y > 0.0:
		return Vector3(-1, 0, 0)
	return Vector3(0, 0, 1) if PLINTHS[i].z < -4.0 else Vector3(0, 0, -1)


func _trophy_for(trophy: Dictionary, at: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Trophy"
	holder.position = at + Vector3(0, TOP_Y + FLOAT_M, 0)
	add_child(holder)
	var rec := Armour.piece(str(trophy.get("piece", "")))
	var look: Dictionary = rec.get("look", {}) if typeof(rec.get("look")) == TYPE_DICTIONARY else {}
	# each piece of the trophy on its own: the titan's relic (the heart, stone or lodestone a trophy hangs from its cord)
	# as a great faceted stone of its own colour at the middle, and each ring, torc or bone - the giant's own part
	# mesh - stood up round it to face the hall (a torc or a ring lies flat round a neck or an arm), side by side
	# when there are two
	var rings: Array = []
	for m: Variant in look.get("meshes", []):
		var mesh_name := str(m)
		if mesh_name.begins_with("Armour_"):
			holder.add_child(_relic(mesh_name))
			continue
		var got: Dictionary = GiantModel.load_part("res://assets/giant/parts/%s.glb" % mesh_name)
		var mesh := got.get("mesh") as Mesh
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _tint(mesh_name)
		rings.append(mi)
	for k in rings.size():
		var mi: MeshInstance3D = rings[k]
		var box := mi.mesh.get_aabb()
		var big := maxf(box.size.x, maxf(box.size.y, box.size.z))
		var b := Basis(Vector3.RIGHT, deg_to_rad(STAND_DEG)).scaled(Vector3.ONE * TROPHY_M / maxf(big, 0.01))
		var side := Vector3((float(k) - float(rings.size() - 1) * 0.5) * TROPHY_M * 0.6, 0, 0)
		mi.transform = Transform3D(b, side - b * box.get_center())
		holder.add_child(mi)
	# a soft gold glow under it, on the plinth's gilt
	var halo := MeshInstance3D.new()
	var q := CylinderMesh.new()
	q.top_radius = 3.0
	q.bottom_radius = 3.0
	q.height = 0.05
	halo.mesh = q
	halo.position = Vector3(0, -FLOAT_M + 0.27, 0)
	var hm := _plain(Color(1.0, 0.85, 0.45, 0.5), 0.0, 1.0, Color(1.0, 0.8, 0.4), 1.2)
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.material_override = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(halo)
	holder.rotation.y = at.x * 0.37
	return holder


func _process(delta: float) -> void:
	_t += delta
	for pl: Dictionary in plinths:
		var tr: Node3D = pl.trophy
		if tr != null and is_instance_valid(tr):
			tr.rotation.y += SPIN * delta
			tr.position.y = (pl.at as Vector3).y + TOP_Y + FLOAT_M + sin(_t * 0.8 + (pl.at as Vector3).x) * 0.25
	if fire != null:
		for k in 5:
			var f := fire.get_node_or_null("Flame%d" % k) as Node3D
			if f != null:
				f.scale = Vector3(1.0, 0.85 + 0.25 * sin(_t * (5.0 + k) + k * 1.7), 1.0)
		if _fire_light != null:
			_fire_light.light_energy = 2.0 + 0.4 * sin(_t * 7.3) * sin(_t * 3.1)


## A titan's relic as a great faceted stone (a crystal for ice, storm and the warden's heart; a dressed block for
## the Bastion's keystone; a rough boulder for Stoneback's quarry heart), coloured as the part it stands for.
static func _relic(mesh_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Relic"
	var n := mesh_name.to_lower()
	if n.contains("keystone"):
		var b := PrismMesh.new()
		b.size = Vector3(3.6, 3.0, 2.2)
		b.left_to_right = 0.5
		mi.mesh = b
		mi.rotation = Vector3(PI, 0, 0)
	elif n.contains("quarry"):
		var r := SphereMesh.new()
		r.radius = 2.0
		r.height = 3.4
		r.radial_segments = 7
		r.rings = 4
		mi.mesh = r
	else:
		var g := SphereMesh.new()
		g.radius = 1.7
		g.height = 4.4
		g.radial_segments = 6
		g.rings = 2
		mi.mesh = g
	mi.material_override = _tint(mesh_name)
	return mi


static func _tint(mesh_name: String) -> StandardMaterial3D:
	var n := mesh_name.to_lower()
	for t: Array in TINTS:
		if n.contains(str(t[0])):
			var glow: float = t[4]
			var col: Color = t[1]
			return _plain(col, float(t[2]), float(t[3]), col if glow > 0.0 else Color.BLACK, glow)
	return _plain(Color(0.7, 0.68, 0.64), 0.0, 0.7)


static func _plain(col: Color, metal: float, rough: float, emit := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	return m


static func _box(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, kind: float, basis := Basis()) -> void:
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
			st.set_color(c)
			st.set_normal(wn)
			st.add_vertex(at + basis * (corners[idx] as Vector3))
