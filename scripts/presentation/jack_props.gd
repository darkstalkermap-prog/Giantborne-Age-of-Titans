class_name JackProps
extends RefCounted
## J1 (docs/systems/J1.md): the beanstalk story's small props, built in code from primitive meshes (no outside model):
## Jack's straw hat, the giant goose and her nest and golden egg, the bean patch, Last Hearth's coal pan, the
## woodcutters' log pile, the cloud harp, a fire's flames and smoke, steam, rain and the water dripping from a
## giant's cupped hand. Each function returns a fresh Node3D standing on its local origin; materials are shared.

static var _mats := {}


## A lit material of colour `c` (shared per colour, roughness and emission).
static func mat(c: Color, rough := 0.85, emit := Color(0, 0, 0), emit_energy := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%s|%.2f" % [c.to_html(), rough, emit.to_html(), emit_energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_energy
	_mats[key] = m
	return m


static func _mesh(parent: Node3D, mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE,
		node_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


static func _sphere(r: float, segs := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = maxi(segs / 2, 6)
	return s


static func _cyl(top: float, bottom: float, h: float, segs := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c


## Jack's wide straw hat (fits a 1.42 m boy's head; the head bone's origin at the neck).
static func straw_hat() -> Node3D:
	var n := Node3D.new()
	n.name = "StrawHat"
	var straw := mat(Color(0.83, 0.7, 0.42), 0.95)
	var band := mat(Color(0.42, 0.22, 0.14), 0.9)
	_mesh(n, _cyl(0.2, 0.21, 0.012, 20), straw, Vector3(0, 0.16, 0))
	_mesh(n, _cyl(0.085, 0.1, 0.11, 14), straw, Vector3(0, 0.22, 0))
	_mesh(n, _cyl(0.101, 0.101, 0.03, 14), band, Vector3(0, 0.185, 0))
	# a frayed edge: a slightly larger, thinner ring of straw drooping at the back
	_mesh(n, _cyl(0.215, 0.205, 0.006, 20), straw, Vector3(0, 0.15, -0.01), Vector3(-0.08, 0, 0))
	return n


## The giant goose: white, orange beak and legs, about 2.6 m to the top of her head; her head bobs (bob_goose).
static func goose() -> Node3D:
	var n := Node3D.new()
	n.name = "Goose"
	var white := mat(Color(0.93, 0.92, 0.88), 0.8)
	var grey := mat(Color(0.72, 0.72, 0.7), 0.85)
	var orange := mat(Color(0.93, 0.5, 0.12), 0.6)
	var black := mat(Color(0.04, 0.04, 0.04), 0.3)
	var body := Node3D.new()
	body.name = "Body"
	n.add_child(body)
	_mesh(body, _sphere(0.8, 20), white, Vector3(0, 1.15, 0), Vector3(0.12, 0, 0), Vector3(0.95, 0.78, 1.35))
	# folded wings, a little grey
	for s: float in [-1.0, 1.0]:
		_mesh(body, _sphere(0.6, 16), grey, Vector3(0.48 * s, 1.25, -0.12), Vector3(0.25, 0, 0.18 * s),
			Vector3(0.35, 0.55, 1.25))
	# tail
	_mesh(body, _sphere(0.35, 12), white, Vector3(0, 1.38, -1.05), Vector3(-0.6, 0, 0), Vector3(0.8, 0.4, 1.0))
	# legs and feet
	for s: float in [-1.0, 1.0]:
		_mesh(n, _cyl(0.06, 0.07, 0.6, 8), orange, Vector3(0.28 * s, 0.32, 0.05))
		_mesh(n, _sphere(0.2, 10), orange, Vector3(0.28 * s, 0.03, 0.2), Vector3.ZERO, Vector3(0.9, 0.15, 1.2))
	# neck and head (the head node bobs)
	var neck := Node3D.new()
	neck.name = "Neck"
	neck.position = Vector3(0, 1.45, 0.75)
	n.add_child(neck)
	_mesh(neck, _cyl(0.17, 0.3, 1.0, 12), white, Vector3(0, 0.42, 0.12), Vector3(0.25, 0, 0))
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.95, 0.28)
	neck.add_child(head)
	_mesh(head, _sphere(0.24, 14), white, Vector3.ZERO, Vector3.ZERO, Vector3(0.85, 0.9, 1.15))
	_mesh(head, _cyl(0.05, 0.1, 0.34, 10), orange, Vector3(0, -0.05, 0.36), Vector3(PI * 0.5, 0, 0),
		Vector3(1.0, 1.0, 0.7))
	for s: float in [-1.0, 1.0]:
		_mesh(head, _sphere(0.035, 8), black, Vector3(0.17 * s, 0.07, 0.12))
	return n


## Bobs the goose's head and sways her a little (time t seconds; `phase` per goose).
static func bob_goose(goose_node: Node3D, t: float, phase := 0.0) -> void:
	var neck := goose_node.get_node_or_null("Neck") as Node3D
	if neck != null:
		neck.rotation.x = 0.12 * sin(t * 1.3 + phase) + 0.25 * maxf(sin(t * 0.37 + phase), 0.0) ** 6
		neck.rotation.y = 0.3 * sin(t * 0.21 + phase)
	var body := goose_node.get_node_or_null("Body") as Node3D
	if body != null:
		body.rotation.z = 0.03 * sin(t * 0.9 + phase)


## The goose walking (`walking`, her waddle: her body rolls side to side with each step, her head nods with it) or
## standing to graze (dipping her head to the grass now and then and looking round between); time t seconds.
static func waddle_goose(goose_node: Node3D, t: float, walking: bool, phase := 0.0) -> void:
	var neck := goose_node.get_node_or_null("Neck") as Node3D
	var body := goose_node.get_node_or_null("Body") as Node3D
	if walking:
		var step := sin(t * 5.2 + phase)
		if body != null:
			body.rotation.z = 0.11 * step
			body.position.y = 0.04 * absf(step)
		if neck != null:
			neck.rotation.x = 0.1 + 0.08 * absf(cos(t * 5.2 + phase))
			neck.rotation.y = 0.05 * step
			neck.rotation.z = -0.06 * step
		return
	if body != null:
		body.rotation.z = lerpf(body.rotation.z, 0.02 * sin(t * 0.9 + phase), 0.1)
		body.position.y = lerpf(body.position.y, 0.0, 0.1)
	if neck != null:
		# a peck every few seconds (the head down to the grass and up), and a slow look round between
		var peck := pow(maxf(sin(t * 0.8 + phase), 0.0), 8.0)
		neck.rotation.x = lerpf(neck.rotation.x, 0.08 * sin(t * 1.3) + 1.05 * peck, 0.2)
		neck.rotation.y = lerpf(neck.rotation.y, 0.55 * sin(t * 0.31 + phase) * (1.0 - peck), 0.1)
		neck.rotation.z = lerpf(neck.rotation.z, 0.0, 0.1)


## The goose's nest: a deep bowl of sticks, vine and straw woven round and round (one mesh of a hundred twigs laid
## round the rim at random tilts, the lining straw), with the golden egg (child "Egg", shown by the caller).
static func nest() -> Node3D:
	var n := Node3D.new()
	n.name = "Nest"
	var rng := RandomNumberGenerator.new()
	rng.seed = 127
	var sticks := SurfaceTool.new()
	sticks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vines := SurfaceTool.new()
	vines.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 110:
		var a := rng.randf() * TAU
		var arc := rng.randf_range(0.5, 1.2)
		var r := rng.randf_range(0.95, 1.4)
		var y := rng.randf_range(0.05, 0.55) * (0.6 + 0.4 * (r - 0.95) / 0.45)
		var tilt := rng.randf_range(-0.18, 0.18)
		var pts := PackedVector3Array()
		var radii: Array = []
		for j in 4:
			var t := float(j) / 3.0
			var aa := a + arc * t
			pts.append(Vector3(cos(aa) * r, y + tilt * (t - 0.5) + 0.04 * sin(t * 7.0 + float(k)), sin(aa) * r))
			radii.append(rng.randf_range(0.025, 0.05))
		var st := vines if k % 4 == 0 else sticks
		st.append_from(tube(pts, radii, 5), 0, Transform3D.IDENTITY)
	_mesh(n, sticks.commit(), mat(Color(0.5, 0.4, 0.27), 1.0), Vector3.ZERO)
	_mesh(n, vines.commit(), mat(Color(0.3, 0.36, 0.16), 0.95), Vector3.ZERO)
	# the lining: a shallow bowl of pale straw, and a few stalks sticking out of the rim
	_mesh(n, _sphere(1.15, 18), mat(Color(0.72, 0.62, 0.38), 1.0), Vector3(0, 0.12, 0), Vector3.ZERO, Vector3(1.0, 0.22, 1.0))
	var egg := _mesh(n, _sphere(0.32, 16), mat(Color(0.95, 0.75, 0.25), 0.25, Color(0.6, 0.4, 0.05), 0.25),
		Vector3(0.35, 0.5, 0.15), Vector3(0.2, 0, 0.3), Vector3(0.85, 1.15, 0.85), "Egg")
	(egg.material_override as StandardMaterial3D).metallic = 0.9
	return n


## The bean patch: a dug round of dark earth, its five beans laid ready (child "Beans", hidden once pressed in) and a
## giant's footprint pressed into it (child "Print", shown once they are in).
static func bean_patch() -> Node3D:
	var n := Node3D.new()
	n.name = "BeanPatch"
	var soil := mat(Color(0.25, 0.18, 0.12), 1.0)
	var soil_dark := mat(Color(0.17, 0.12, 0.08), 1.0)
	_mesh(n, _cyl(3.2, 3.6, 0.25, 24), soil, Vector3(0, 0.05, 0))
	for k in 9:
		var a := TAU * float(k) / 9.0 + 0.3
		_mesh(n, _sphere(0.5, 8), soil, Vector3(cos(a) * 3.3, 0.12, sin(a) * 3.3), Vector3(0, a, 0),
			Vector3(1.2, 0.35, 0.8))
	var beans := Node3D.new()
	beans.name = "Beans"
	n.add_child(beans)
	var bean_mat := mat(Color(0.55, 0.28, 0.55), 0.35)
	for k in 5:
		var a := TAU * float(k) / 5.0
		_mesh(beans, _sphere(0.11, 10), bean_mat, Vector3(cos(a) * 0.9, 0.22, sin(a) * 0.9), Vector3(0, a, 0),
			Vector3(1.0, 0.7, 1.5))
	var print_node := Node3D.new()
	print_node.name = "Print"
	print_node.visible = false
	n.add_child(print_node)
	_mesh(print_node, _cyl(1.0, 1.0, 0.05, 16), soil_dark, Vector3(0, 0.16, 0.2), Vector3.ZERO, Vector3(0.9, 1, 1.6))
	for k in 5:
		_mesh(print_node, _sphere(0.3, 8), soil_dark, Vector3(-0.6 + 0.3 * float(k), 0.16, 1.9 - 0.08 * absf(float(k) - 2.0)),
			Vector3.ZERO, Vector3(1, 0.15, 1.3))
	# look 6: the patch lies on the ground - its 21 small meshes would each cost a shadow pass draw call for no shade
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## Last Hearth's coal pan: an iron pan on three legs, heaped with glowing coals.
static func coal_pan() -> Node3D:
	var n := Node3D.new()
	n.name = "CoalPan"
	var iron := mat(Color(0.18, 0.17, 0.16), 0.6)
	_mesh(n, _cyl(1.4, 1.0, 0.5, 18), iron, Vector3(0, 0.95, 0))
	for k in 3:
		var a := TAU * float(k) / 3.0
		_mesh(n, _cyl(0.08, 0.1, 0.9, 6), iron, Vector3(cos(a) * 0.9, 0.42, sin(a) * 0.9), Vector3(0.25 * sin(a), 0, -0.25 * cos(a)))
	var glow := mat(Color(0.3, 0.08, 0.02), 0.9, Color(1.0, 0.38, 0.08), 2.6)
	var coals := Node3D.new()
	coals.name = "Coals"
	n.add_child(coals)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 18:
		var r := rng.randf_range(0.0, 1.05)
		var a := rng.randf() * TAU
		_mesh(coals, _sphere(rng.randf_range(0.14, 0.26), 6), glow, Vector3(cos(a) * r, 1.22 + (1.05 - r) * 0.15, sin(a) * r),
			Vector3(rng.randf(), rng.randf(), 0))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.2)
	light.light_energy = 1.4
	light.omni_range = 7.0
	light.position = Vector3(0, 1.8, 0)
	n.add_child(light)
	return n


## The hot coals laid in a knot of the stalk's root (after chapter 5): a small glowing heap.
static func coal_heap() -> Node3D:
	var n := Node3D.new()
	n.name = "CoalHeap"
	var glow := mat(Color(0.3, 0.08, 0.02), 0.9, Color(1.0, 0.38, 0.08), 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for k in 10:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 0.7)
		_mesh(n, _sphere(rng.randf_range(0.14, 0.24), 6), glow, Vector3(cos(a) * r, 0.12, sin(a) * r))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.2)
	light.light_energy = 0.9
	light.omni_range = 5.0
	light.position = Vector3(0, 0.8, 0)
	n.add_child(light)
	return n


## The woodcutters' log pile, saw-horse and an axe in a block: their camp at the stalk's foot (chapter 3).
static func log_pile() -> Node3D:
	var n := Node3D.new()
	n.name = "LogPile"
	var bark := mat(Color(0.33, 0.25, 0.17), 0.95)
	var cut := mat(Color(0.7, 0.58, 0.4), 0.9)
	var rows := [[-0.7, 0.0, 0.7], [-0.35, 0.35], [0.0]]
	for i in rows.size():
		for x: float in rows[i]:
			var y := 0.36 + float(i) * 0.6
			_mesh(n, _cyl(0.33, 0.35, 4.2, 10), bark, Vector3(x, y, 0), Vector3(PI * 0.5, 0, 0))
			for e: float in [-1.0, 1.0]:
				_mesh(n, _cyl(0.32, 0.32, 0.02, 10), cut, Vector3(x, y, e * 2.11), Vector3(PI * 0.5, 0, 0))
	# the block and its axe
	_mesh(n, _cyl(0.45, 0.5, 0.7, 10), bark, Vector3(3.2, 0.35, 1.0))
	_mesh(n, _cyl(0.04, 0.04, 1.1, 6), cut, Vector3(3.2, 1.05, 1.0), Vector3(0.0, 0.0, 0.35))
	_mesh(n, BoxMesh.new(), mat(Color(0.45, 0.45, 0.47), 0.4), Vector3(3.0, 1.52, 1.0), Vector3(0, 0, 0.35),
		Vector3(0.32, 0.18, 0.05))
	return n


## The cloud harp: a tall gilt frame with strings of light (the castle's; Jack's harp of chapter 6).
static func harp() -> Node3D:
	var n := Node3D.new()
	n.name = "Harp"
	var gilt := mat(Color(0.85, 0.66, 0.28), 0.3)
	gilt = gilt.duplicate() as StandardMaterial3D
	gilt.metallic = 0.9
	var dark_gilt := gilt.duplicate() as StandardMaterial3D
	dark_gilt.albedo_color = Color(0.62, 0.45, 0.2)
	var string_mat := mat(Color(0.95, 0.95, 0.85), 0.2, Color(1.0, 0.92, 0.7), 1.2)
	# a triangle frame: the fore-pillar (a slim column bowed outward, a crown and a foot), the sound box rising
	# from the foot at the back, and the neck curling between their tops in an S to a scrolled head
	var pillar := PackedVector3Array()
	for k in 7:
		var f := float(k) / 6.0
		pillar.append(Vector3(-1.5 - 0.22 * sin(f * PI), 0.4 + f * 4.7, 0))
	_mesh(n, tube(pillar, [0.2, 0.17, 0.15, 0.15, 0.15, 0.17, 0.22], 10), gilt, Vector3.ZERO)
	var box := PackedVector3Array()
	for k in 6:
		var f := float(k) / 5.0
		box.append(Vector3(lerpf(-1.2, 1.55, f), 0.45 + f * 3.9, 0))
	_mesh(n, tube(box, [0.22, 0.34, 0.44, 0.5, 0.46, 0.3], 10), dark_gilt, Vector3.ZERO, Vector3.ZERO, Vector3(1, 1, 0.6))
	var neck := PackedVector3Array()
	for k in 13:
		var f := float(k) / 12.0
		neck.append(Vector3(lerpf(-1.65, 1.6, f), 5.1 + 0.75 * sin(f * PI * 1.15) - 0.85 * f, 0))
	var nr: Array = []
	for k in 13:
		nr.append(0.24 - 0.06 * sin(float(k) / 12.0 * PI))
	_mesh(n, tube(neck, nr, 10), gilt, Vector3.ZERO)
	# the scrolled head over the pillar, the feet
	_mesh(n, _sphere(0.36, 14), gilt, Vector3(-1.85, 5.25, 0), Vector3.ZERO, Vector3(1.1, 0.9, 0.7))
	var tor := TorusMesh.new()
	tor.inner_radius = 0.16
	tor.outer_radius = 0.3
	tor.rings = 16
	tor.ring_segments = 8
	_mesh(n, tor, gilt, Vector3(-2.05, 5.5, 0), Vector3(PI * 0.5, 0, 0))
	_mesh(n, _cyl(0.55, 0.75, 0.35, 14), gilt, Vector3(-0.2, 0.18, 0), Vector3.ZERO, Vector3(2.0, 1.0, 0.8))
	# the strings, from the neck to the sound box
	for k in 11:
		var f := (float(k) + 0.6) / 11.6
		var x := lerpf(-1.25, 1.3, f)
		var g := clampf((x + 1.65) / 3.25, 0.0, 1.0)
		var top := 5.1 + 0.75 * sin(g * PI * 1.15) - 0.85 * g - 0.2
		var bottom := 0.45 + clampf((x + 1.2) / 2.75, 0.0, 1.0) * 3.9 + 0.3
		if top - bottom < 0.2:
			continue
		_mesh(n, _cyl(0.025, 0.025, top - bottom, 4), string_mat, Vector3(x, (top + bottom) * 0.5, 0))
	return n


## The Cloud Kings' Horn: a long ox-horn curving up to its bell, ivory banded with gilt, a gilt mouthpiece; lies
## along +x, its bell raised (about 3.6 m long).
static func kings_horn() -> Node3D:
	var n := Node3D.new()
	n.name = "Horn"
	var ivory := mat(Color(0.9, 0.84, 0.7), 0.45)
	var gilt := mat(Color(0.86, 0.68, 0.3), 0.3)
	gilt = gilt.duplicate() as StandardMaterial3D
	gilt.metallic = 0.85
	var pts := PackedVector3Array()
	var radii: Array = []
	for k in 17:
		var f := float(k) / 16.0
		pts.append(Vector3(f * 3.4 - 1.7, 0.28 + 0.95 * f * f * f + 0.1 * f, 0.18 * sin(f * PI)))
		radii.append(lerpf(0.07, 0.42, f * f) + (0.18 if k == 16 else 0.0))
	_mesh(n, tube(pts, radii, 14), ivory, Vector3.ZERO)
	# gilt bands, the bell's rim and the mouthpiece
	for k: int in [4, 8, 12, 15]:
		var a: Vector3 = pts[k]
		var dir: Vector3 = (pts[k + 1] - pts[k - 1]).normalized()
		var r: float = radii[k]
		var ring := _mesh(n, _cyl(r * 1.12, r * 1.12, 0.12 + r * 0.25, 14), gilt, a)
		ring.basis = Basis(Quaternion(Vector3.UP, dir))
	var bell := _mesh(n, _cyl(0.62, 0.5, 0.12, 18), gilt, pts[16])
	bell.basis = Basis(Quaternion(Vector3.UP, (pts[16] - pts[15]).normalized()))
	_mesh(n, _sphere(0.1, 10), gilt, pts[0] - Vector3(0.06, 0, 0))
	# a cord hung from two bands
	return n


## A long white goose feather lying flat (about 1 m): a quill and its vane.
static func feather() -> Node3D:
	var n := Node3D.new()
	n.name = "Feather"
	var white := mat(Color(0.94, 0.93, 0.89), 0.85)
	_mesh(n, _cyl(0.012, 0.02, 1.0, 5), mat(Color(0.85, 0.82, 0.74), 0.6), Vector3(0, 0.03, 0), Vector3(PI * 0.5, 0, 0))
	_mesh(n, _sphere(0.5, 10), white, Vector3(0.03, 0.03, 0.08), Vector3.ZERO, Vector3(0.2, 0.025, 0.85))
	return n


static var _cue_mat: ShaderMaterial = null


## The errand's mark (jack_cue.gdshader): a soft gold ring `radius` m round its middle laid over the ground
## (`ground(x, z)`: the ground's height at a point given in the mark's own space, relative to its middle), and a low
## curtain of light rising from it (`rise` m). Drawn out to 600 m.
static func cue(radius: float, ground: Callable, rise := -1.0) -> MeshInstance3D:
	var segs := clampi(int(radius * 4.0), 28, 72)
	var width := clampf(radius * 0.22, 0.5, 3.0)
	var up := rise if rise > 0.0 else clampf(radius * 0.7, 1.5, 9.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array = []
	for k in segs + 1:
		var a := TAU * float(k) / float(segs)
		var d := Vector3(cos(a), 0, sin(a))
		var pi := d * (radius - width)
		var po := d * (radius + width * 0.4)
		pi.y = float(ground.call(pi.x, pi.z)) + 0.25
		po.y = float(ground.call(po.x, po.z)) + 0.25
		var pm := d * radius
		pm.y = float(ground.call(pm.x, pm.z)) + 0.2
		ring.append([pi, po, pm])
	for k in segs:
		var a0: Array = ring[k]
		var a1: Array = ring[k + 1]
		# the ring on the ground
		for v: Array in [[a0[0], 0.0], [a1[0], 0.0], [a1[1], 1.0], [a0[0], 0.0], [a1[1], 1.0], [a0[1], 1.0]]:
			st.set_color(Color(1, 1, 1, 1))
			st.set_uv(Vector2(float(v[1]), 0.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
		# the curtain over its middle line
		var b0: Vector3 = a0[2]
		var b1: Vector3 = a1[2]
		var n := (b0 + b1).normalized() * Vector3(1, 0, 1)
		for v: Array in [[b0, 0.0], [b1, 0.0], [b1 + Vector3.UP * up, 1.0], [b0, 0.0], [b1 + Vector3.UP * up, 1.0],
				[b0 + Vector3.UP * up, 1.0]]:
			st.set_color(Color(1, 1, 1, 0))
			st.set_uv(Vector2(0.0, float(v[1])))
			st.set_normal(n)
			st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.name = "Cue"
	mi.mesh = st.commit()
	if _cue_mat == null:
		_cue_mat = ShaderMaterial.new()
		_cue_mat.shader = load("res://assets/shaders/jack_cue.gdshader") as Shader
	mi.material_override = _cue_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 600.0
	return mi


## A tube along `pts`, `radii[i]` its radius at each, `sides` round, its ends capped; smooth normals, no UV.
static func tube(pts: PackedVector3Array, radii: Array, sides := 10) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var prev_side := Vector3.FORWARD
	for i in pts.size():
		var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := prev_side - dir * prev_side.dot(dir)
		if side.length_squared() < 1e-4:
			side = dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		prev_side = side
		var up := dir.cross(side).normalized()
		var ring: Array = []
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var o := side * cos(a) + up * sin(a)
			ring.append([pts[i] + o * float(radii[i]), o])
		rings.append(ring)
	for i in pts.size() - 1:
		for s in sides:
			var q: Array = [rings[i][s], rings[i][s + 1], rings[i + 1][s + 1], rings[i + 1][s]]
			for idx: int in [0, 2, 1, 0, 3, 2]:
				st.set_normal(q[idx][1])
				st.add_vertex(q[idx][0])
	for e: int in [0, pts.size() - 1]:
		var dir := (pts[mini(e + 1, pts.size() - 1)] - pts[maxi(e - 1, 0)]).normalized() * (1.0 if e > 0 else -1.0)
		for s in sides:
			var tri: Array = [pts[e], rings[e][s][0], rings[e][s + 1][0]]
			if e > 0:
				tri = [pts[e], rings[e][s + 1][0], rings[e][s][0]]
			for v: Vector3 in tri:
				st.set_normal(dir)
				st.add_vertex(v)
	return st.commit()


## A fire on the ground (chapter 8): flame cards in a flickering particle burst, embers, smoke and a light.
static func fire() -> Node3D:
	var n := Node3D.new()
	n.name = "Fire"
	var flame := CPUParticles3D.new()
	flame.name = "Flames"
	flame.amount = 40
	flame.lifetime = 0.9
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 1.4
	flame.direction = Vector3.UP
	flame.spread = 12.0
	flame.gravity = Vector3(0, 3.5, 0)
	flame.initial_velocity_min = 1.0
	flame.initial_velocity_max = 2.4
	flame.scale_amount_min = 1.2
	flame.scale_amount_max = 2.4
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.4)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.vertex_color_use_as_albedo = true
	fm.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
	fm.albedo_texture = _soft_dot()
	q.material = fm
	flame.mesh = q
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.4, 0.95))
	grad.set_color(1, Color(0.8, 0.15, 0.02, 0.0))
	grad.add_point(0.45, Color(1.0, 0.45, 0.08, 0.8))
	flame.color_ramp = grad
	flame.add_to_group(FarSleep.PARTICLE_GROUP)   # PERF5: a quarter of the work far from the giant
	n.add_child(flame)
	var smoke := CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.add_to_group(FarSleep.PARTICLE_GROUP)
	smoke.amount = 18
	smoke.lifetime = 4.0
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 1.0
	smoke.position = Vector3(0, 2.5, 0)
	smoke.direction = Vector3(0.2, 1, 0)
	smoke.spread = 15.0
	smoke.gravity = Vector3(0.6, 1.2, 0)
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 2.0
	smoke.scale_amount_min = 2.5
	smoke.scale_amount_max = 5.0
	var sq := QuadMesh.new()
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	sm.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
	sm.albedo_texture = _soft_dot()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sq.material = sm
	smoke.mesh = sq
	var sg := Gradient.new()
	sg.set_color(0, Color(0.2, 0.18, 0.16, 0.0))
	sg.set_color(1, Color(0.35, 0.34, 0.33, 0.0))
	sg.add_point(0.25, Color(0.22, 0.2, 0.18, 0.55))
	smoke.color_ramp = sg
	n.add_child(smoke)
	# charred wood under the flames
	var char_m := mat(Color(0.08, 0.06, 0.05), 1.0, Color(0.9, 0.25, 0.05), 0.6)
	for k in 4:
		var a := float(k) * 0.8
		_mesh(n, _cyl(0.2, 0.22, 2.4, 6), char_m, Vector3(cos(a) * 0.3, 0.2, sin(a) * 0.3), Vector3(0, a, PI * 0.5))
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 2.2
	light.omni_range = 12.0
	light.position = Vector3(0, 2.0, 0)
	n.add_child(light)
	return n


## A puff of steam or dust (one shot; `col` its colour): free it after `lifetime` seconds.
static func puff(col: Color, radius := 1.5, amount := 24) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Puff"
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = amount
	p.lifetime = 2.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 50.0
	p.gravity = Vector3(0, 0.8, 0)
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.0
	var q := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
	m.albedo_texture = _soft_dot()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(col, 0.0))
	g.set_color(1, Color(col, 0.0))
	g.add_point(0.15, Color(col, 0.6))
	p.color_ramp = g
	p.emitting = true
	return p


## Rain round the stalk in the storm (chapter 6): streaks falling over a `radius` m circle.
static func rain(radius: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Rain"
	p.add_to_group(FarSleep.PARTICLE_GROUP)   # PERF5
	p.set_meta(FarSleep.RADIUS_META, radius)
	p.amount = 500
	p.lifetime = 1.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radius, 1.0, radius)
	p.direction = Vector3(0.15, -1, 0)
	p.spread = 3.0
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = 22.0
	p.initial_velocity_max = 26.0
	var q := QuadMesh.new()
	q.size = Vector2(0.04, 1.4)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.albedo_color = Color(0.75, 0.8, 0.88, 0.35)
	q.material = m
	p.mesh = q
	return p


## Water dripping from a giant's cupped hands (chapter 2, while he carries it).
static func drips() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Drips"
	p.amount = 30
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	p.direction = Vector3.DOWN
	p.gravity = Vector3(0, -9.8, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var s := SphereMesh.new()
	s.radius = 0.07
	s.height = 0.18
	s.radial_segments = 6
	s.rings = 3
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.68, 0.8, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	s.material = m
	p.mesh = s
	return p


static var _dot: ImageTexture = null


## A soft round dot (32 px, white with a smooth alpha falloff) for the particles.
static func _soft_dot() -> ImageTexture:
	if _dot != null:
		return _dot
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(float(x) - 15.5, float(y) - 15.5).length() / 15.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a * (3.0 - 2.0 * a)))
	_dot = ImageTexture.create_from_image(img)
	return _dot


## Jack's farm clothes (jack_clothes.gdshader) as the next pass over his body's person material: a linen shirt, brown
## patched trousers and leather braces where the atlas has one cloth colour. False while the body is not built yet.
static func dress_jack(actor: Node3D) -> bool:
	var done := false
	for n in actor.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i) as ShaderMaterial
			if m == null or m.shader == null or not m.shader.resource_path.ends_with("person.gdshader") \
					or m.get_shader_parameter("gear") == true:
				continue
			if m.next_pass != null:
				return true
			var box := mi.mesh.get_aabb()
			var h := box.size.y
			var y0 := box.position.y
			var c := ShaderMaterial.new()
			c.shader = load("res://assets/shaders/jack_clothes.gdshader") as Shader
			for k: StringName in [&"albedo_tex", &"normal_tex", &"orm_tex", &"band_tex", &"normal_depth"]:
				var v: Variant = m.get_shader_parameter(k)
				if v != null:
					c.set_shader_parameter(k, v)
			c.set_shader_parameter(&"waist_y", y0 + h * 0.56)
			c.set_shader_parameter(&"shoulder_y", y0 + h * 0.81)
			c.set_shader_parameter(&"knee_y", y0 + h * 0.28)
			c.set_shader_parameter(&"half_width", h * 0.12)
			c.set_shader_parameter(&"brace_x", h * 0.05)
			c.set_shader_parameter(&"brace_w", h * 0.013)
			var mine := m.duplicate() as ShaderMaterial
			mine.next_pass = c
			if mi.material_override == m:
				mi.material_override = mine
			else:
				mi.set_surface_override_material(i, mine)
			done = true
	return done


## Jack's straw hat on the head bone of an actor's body (the presentation's side: the site only asks). False
## while the body has no skeleton with a head yet.
static func put_hat_on(actor: Node3D) -> bool:
	var skels := actor.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return false
	var sk := skels[0] as Skeleton3D
	if sk.find_bone("head") < 0:
		return false
	if sk.get_node_or_null("HatMount") != null:
		return true
	var att := BoneAttachment3D.new()
	att.name = "HatMount"
	att.bone_name = "head"
	sk.add_child(att)
	att.add_child(straw_hat())
	return true
