class_name LastChainLook
extends Node3D
## E4: the last chain as it is drawn (presentation only): the last chain of the first titan's binding, made fast at the
## Hornstone's foot to an iron staple as tall as a house driven into the bedrock, its ring through the staple and its
## links - each taller than a man - rising north into the cleft between the Sundered Horns, taut, into the dark. Made
## when it enters the tree (HollowArmour's links and plates: no file).
## `broken` false: fast (the prop's Intact stage); true: torn out (Broken) - the staple lying on its side in the split
## rock, the ring and a few links lying from it toward the cleft, the last link burst open; the rest is gone into the
## mountain. When the prop is broken in play (Events.object_destroyed, not a save's restore) the running chain is seen
## hauled up and away into the cleft (E5: a rope of links that sags, lashes and scrapes over the ground), the ground
## shakes under the giant, rock falls and dust comes off the cleft's sides. The bedrock is frost-weathered stone (E5),
## and the Hornstone's setting (HornSetting) is added beside the prop.

@export var broken := false

## The chain's path from the ring, in the prop's frame (north is -z): over the ground to the lip, then down the cleft.
const PATH := [Vector3(0, 17.5, -6.5), Vector3(0, 15.0, -14.0), Vector3(0, 19.0, -22.0), Vector3(0, 29.0, -30.0),
	Vector3(0, 47.0, -40.0), Vector3(0, 74.0, -50.0), Vector3(0, 106.0, -58.0)]
const LINK_LEN := 13.0
const LINK_W := 8.0
const LINK_WIRE := 1.45

static var _fast: ArrayMesh = null
static var _torn: ArrayMesh = null
static var _running: ArrayMesh = null
static var _link: ArrayMesh = null
## The dust off the rock (grey, not the field's brown).
const ROCK_DUST := Color(0.6, 0.58, 0.55)
static var _rock_fast: ArrayMesh = null
static var _rock_split: ArrayMesh = null
static var _iron: StandardMaterial3D = null
static var _stone: StandardMaterial3D = null

## The running chain while it whips away (the break in play), and the seconds since the break began (-1: none).
var _run: MeshInstance3D = null
var _t := -1.0
## How many dust puffs and shakes the break raised (tests, the evidence's log).
var dust_raised := 0
var shakes := 0


func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Iron"
	mi.mesh = torn_mesh() if broken else fast_mesh()
	mi.material_override = iron_material()
	add_child(mi)
	var rock := MeshInstance3D.new()
	rock.name = "Rock"
	rock.mesh = split_rock_mesh() if broken else rock_mesh()
	rock.material_override = HornSetting.material()
	add_child(rock)
	# (E5: the stone's setting - the wall, the cleft, the things of a man's size - one beside the prop)
	HornSetting.ensure.call_deferred(prop())
	if broken:
		_run = MeshInstance3D.new()
		_run.name = "Running"
		_run.mesh = running_mesh()
		_run.material_override = iron_material()
		_run.visible = false
		add_child(_run)
		if not Events.object_destroyed.is_connected(_on_object_destroyed):
			Events.object_destroyed.connect(_on_object_destroyed)
	set_process(false)


func _exit_tree() -> void:
	if Events.object_destroyed.is_connected(_on_object_destroyed):
		Events.object_destroyed.disconnect(_on_object_destroyed)


## The BreakableProp this look belongs to (its stage node's parent), or null.
func prop() -> BreakableProp:
	var n := get_parent()
	while n != null and not (n is BreakableProp):
		n = n.get_parent()
	return n as BreakableProp


func breaking() -> bool:
	return _t >= 0.0


func _on_object_destroyed(_tick: int, world_id: String, _killer: String) -> void:
	var p := prop()
	if p == null or world_id != p.world_id or _run == null:
		return
	begin_break()


## The break in play (E5, decision E5-4): the running chain is a string of links (a MultiMesh: one draw) on a rope of
## points stepped at a fixed rate (Verlet, presentation only: nothing reads it back, and the same frames give the same
## chain): its far end is hauled away up into the cleft, slowly and then faster as the weight in the mountain takes it;
## the near end, burst free, is dragged after it - sagging under its own weight, lashing as the slack runs out of it,
## scraping along the ground (never through it) and up over the lip; rock comes off the cleft's sides as it goes.
const BREAK_S := 2.8
const STEP_S := 1.0 / 120.0
const PITCH := LINK_LEN * 0.78
const HAUL_M := 190.0
const HAUL_DIR := Vector3(0.0, 0.55, -0.835)
const GRAVITY := 16.0
## Where the running chain lies when the staple comes out (the prop's frame): from the burst link up into the cleft.
const RUN_PATH := [Vector3(5.0, 1.6, -35.0), Vector3(3.0, 2.2, -44.0), Vector3(1.0, 14.0, -47.0), Vector3(0.0, 47.0, -40.0),
	Vector3(0.0, 74.0, -50.0), Vector3(0.0, 106.0, -58.0), Vector3(0.0, 128.0, -76.0)]

var _pts := PackedVector3Array()
var _old := PackedVector3Array()
var _anchor0 := Vector3.ZERO
var _acc := 0.0
var _links: MultiMeshInstance3D = null
var _rocks: Array = []
var _rocks_dropped := false
var _world: WorldRoot = null
## The chain's points that hit the ground hard (their dust raised once each).
var _scraped := {}


func begin_break() -> void:
	if _run == null:
		return
	_t = 0.0
	_acc = 0.0
	_run.visible = false
	_world = get_tree().get_first_node_in_group(WorldRoot.WORLD_GROUP) as WorldRoot if is_inside_tree() else null
	_pts = _resample(PackedVector3Array(RUN_PATH), PITCH)
	_old = _pts.duplicate()
	_anchor0 = _pts[_pts.size() - 1]
	# the burst end snaps back: its first points given a kick away from the staple
	for i in mini(6, _pts.size()):
		_old[i] = _pts[i] - Vector3(0.6, -1.4, 2.2) * (1.0 - float(i) / 6.0) * STEP_S * 18.0
	_make_links()
	_draw_links()
	_quake(0.7)
	_dust_at(Vector3(0, 0.5, -2), 1.0)
	_dust_at(Vector3(3, 1.0, -33), 0.8)
	set_process(true)


func _process(delta: float) -> void:
	if _t < 0.0:
		_rocks_step(delta)
		return
	var was := _t
	_t += delta
	_acc += delta
	var steps := 0
	while _acc >= STEP_S and steps < 24:
		_acc -= STEP_S
		steps += 1
		_step(minf(was + STEP_S * float(steps), BREAK_S + 0.6))
	_draw_links()
	_rocks_step(delta)
	if was < 0.9 and _t >= 0.9:
		_dust_at(Vector3(0, 3.0, -22), 1.4)   # where it came off the ground
		_quake(0.45)
	if was < 1.5 and _t >= 1.5:
		_drop_rocks()
	if was < 1.8 and _t >= 1.8:
		for at: Vector3 in [Vector3(-16.0, 34.0, -36.0), Vector3(14.0, 40.0, -40.0), Vector3(0.0, 60.0, -48.0)]:
			_dust_at(at, 1.6)   # the cleft's sides shed their rock
		_quake(0.55)
	if _t >= BREAK_S:
		_t = -1.0
		if _links != null:
			_links.visible = false
		set_process(_rocks.size() > 0)


## One fixed step of the rope at time `t` since the break.
func _step(t: float) -> void:
	var n := _pts.size()
	var s := clampf(t / BREAK_S, 0.0, 1.0)
	var anchor := _anchor0 + HAUL_DIR * HAUL_M * s * s
	var g := Vector3(0.0, -GRAVITY * STEP_S * STEP_S, 0.0)
	for i in n:
		var p := _pts[i]
		var v := (p - _old[i]) * 0.992
		_old[i] = p
		_pts[i] = p + v + g
	_pts[n - 1] = anchor
	for _it in 10:
		for i in n - 1:
			var a := _pts[i]
			var b := _pts[i + 1]
			var d := b - a
			var l := d.length()
			if l < 1e-4:
				continue
			var k := (l - PITCH) / l
			if i + 1 == n - 1:
				_pts[i] = a + d * k
			else:
				_pts[i] = a + d * (k * 0.5)
				_pts[i + 1] = b - d * (k * 0.5)
		# the ground: the links lie on it, and scrape along it (friction), never through it
		for i in n - 1:
			var p := _pts[i]
			var floor_y := _floor_local(p) + LINK_W * 0.35
			if p.y < floor_y:
				var hit := (_old[i] - p).length() / STEP_S
				_pts[i] = Vector3(p.x, floor_y, p.z)
				_old[i] = _old[i].lerp(_pts[i], 0.35)
				if hit > 22.0 and not _scraped.has(i) and i % 4 == 0:
					_scraped[i] = true
					_dust_at(_pts[i], 0.55)


## The ground under a point of the prop's frame, in that frame (the world's, else the prop's floor).
func _floor_local(p: Vector3) -> float:
	if _world == null:
		return 0.0
	var w := global_transform * p
	var h := _world.height_at(w)
	if is_nan(h):
		return 0.0
	return (global_transform.affine_inverse() * Vector3(w.x, h, w.z)).y


static func _resample(points: PackedVector3Array, pitch: float) -> PackedVector3Array:
	var out := PackedVector3Array([points[0]])
	var carry := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var seg := a.distance_to(b)
		var d := pitch - carry
		while d <= seg:
			out.append(a.lerp(b, d / seg))
			d += pitch
		carry = seg - (d - pitch)
	return out


func _make_links() -> void:
	if _links == null:
		_links = MultiMeshInstance3D.new()
		_links.name = "RunningLinks"
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = link_mesh()
		mm.instance_count = _pts.size() - 1
		_links.multimesh = mm
		_links.material_override = iron_material()
		add_child(_links)
	_links.visible = true


## One link along +z (the running chain's MultiMesh), centred on the origin.
static func link_mesh() -> ArrayMesh:
	if _link == null:
		var ab := HollowArmour.new()
		ab.tone = 0.38
		ab.link(Vector3.ZERO, Vector3.BACK, LINK_LEN, LINK_W, LINK_WIRE, false)
		_link = ab.mesh()
	return _link


func _draw_links() -> void:
	if _links == null:
		return
	var mm := _links.multimesh
	for i in mm.instance_count:
		var a := _pts[i]
		var b := _pts[i + 1]
		var d := b - a
		if d.length() < 1e-3:
			d = Vector3.BACK
		var z := d.normalized()
		var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
		var x := up.cross(z).normalized()
		var y := z.cross(x)
		var basis := Basis(x, y, z)
		if i % 2 == 1:
			basis = basis * Basis(Vector3.BACK, PI * 0.5)
		mm.set_instance_transform(i, Transform3D(basis, (a + b) * 0.5))


## Rock off the cleft's sides as the chain tears up over the lip: a few blocks falling, bouncing once and lying.
func _drop_rocks() -> void:
	if _rocks_dropped or not is_inside_tree():
		return
	_rocks_dropped = true
	var r := RandomNumberGenerator.new()
	r.seed = 4441
	for k in 7:
		var side := -1.0 if k % 2 == 0 else 1.0
		var at := Vector3(side * r.randf_range(14.0, 24.0), r.randf_range(40.0, 80.0), r.randf_range(-44.0, -62.0))
		var kit := RockKit.new(5000 + k)
		var size := r.randf_range(2.2, 4.8)
		kit.boulder(Vector3(0, -size * 0.55, 0), Vector3(size, size * 0.75, size * 0.85), Color(0.42, 0.41, 0.39), 0.4)
		var mi := MeshInstance3D.new()
		mi.mesh = kit.mesh()
		mi.material_override = HornSetting.material()
		add_child(mi)
		mi.position = at
		_rocks.append({"node": mi, "v": Vector3(-side * r.randf_range(1.0, 4.0), r.randf_range(-2.0, 2.0), r.randf_range(4.0, 9.0)),
			"spin": Vector3(r.randf_range(-3, 3), r.randf_range(-2, 2), r.randf_range(-3, 3)), "bounced": 0, "size": size})


func _rocks_step(delta: float) -> void:
	if _rocks.is_empty():
		return
	var moving := 0
	for rk: Dictionary in _rocks:
		if int(rk.bounced) >= 2:
			continue
		moving += 1
		var n := rk.node as MeshInstance3D
		var v: Vector3 = rk.v
		v.y -= GRAVITY * delta
		var p := n.position + v * delta
		var floor_y := _floor_local(p) + float(rk.size) * 0.3
		if p.y < floor_y:
			p.y = floor_y
			rk.bounced = int(rk.bounced) + 1
			v = Vector3(v.x * 0.4, -v.y * 0.25, v.z * 0.4)
			if int(rk.bounced) == 1:
				_dust_at(p, 0.5)
		rk.v = v
		n.position = p
		n.rotate_object_local((rk.spin as Vector3).normalized(), (rk.spin as Vector3).length() * delta * (0.3 if int(rk.bounced) > 0 else 1.0))
	if moving == 0 and _t < 0.0:
		set_process(false)


func _quake(amount: float) -> void:
	if not is_inside_tree():
		return
	var g := get_tree().get_first_node_in_group("player") as GiantPlayer
	if g != null and g.camera_rig != null and g.global_position.distance_to(global_position) < 400.0:
		g.camera_rig.add_shake(amount)
		shakes += 1


func _dust_at(local: Vector3, f: float) -> void:
	if not is_inside_tree():
		return
	if DustBurst.puff(self, global_transform * local, 13.0 * f, 30, 7.0 * f, ROCK_DUST) != null:
		dust_raised += 1


# --------------------------------------------------------------------------- the meshes

## Old wrought iron, dark and rusted, rough (not the Hollow Titan's polished plate: in the open it read black).
static func iron_material() -> StandardMaterial3D:
	if _iron == null:
		_iron = StandardMaterial3D.new()
		_iron.albedo_color = Color(0.3, 0.27, 0.245)
		_iron.metallic = 0.35
		_iron.roughness = 0.72
	return _iron


## The bedrock the staple is driven into: the Hoarfell's grey stone (the Grey Spur's, a shade darker).
static func rock_material() -> StandardMaterial3D:
	if _stone == null:
		_stone = StandardMaterial3D.new()
		_stone.albedo_color = Color(0.36, 0.355, 0.345)
		_stone.roughness = 0.95
	return _stone


## The staple: two square legs `gap` apart driven into the rock from `foot`, the crossbar over them; along `up`, the
## legs' plane across `across`.
static func _staple(ab: HollowArmour, foot: Vector3, up: Vector3, across: Vector3, height: float, gap: float) -> void:
	up = up.normalized()
	across = across.normalized()
	var depth := across.cross(up).normalized()
	var bar := 2.2
	for side: float in [-1.0, 1.0]:
		var c := foot + across * side * gap * 0.5 + up * height * 0.5
		ab.box(c, across * bar, up * height * 0.5, depth * bar)
		# a band where the leg goes into the rock
		ab.box(foot + across * side * gap * 0.5 + up * 0.9, across * (bar + 0.35), up * 0.6, depth * (bar + 0.35))
	ab.box(foot + up * (height + bar * 0.5), across * (gap * 0.5 + bar), up * bar, depth * bar * 1.05)


static func fast_mesh() -> ArrayMesh:
	if _fast == null:
		var ab := HollowArmour.new()
		ab.tone = 0.38
		_staple(ab, Vector3(0, 0.5, 0), Vector3(0.0, 1.0, 0.06), Vector3.RIGHT, 16.5, 11.0)
		# the ring through the staple, drawn north toward the cleft under the strain
		ab.link(Vector3(0, 18.4, -2.6), Vector3(0, -0.1, -1.0).normalized(), 15.0, 10.0, 2.0, true)
		ab.chain(PackedVector3Array(PATH), LINK_LEN, LINK_W, LINK_WIRE)
		_fast = ab.mesh()
	return _fast


static func torn_mesh() -> ArrayMesh:
	if _torn == null:
		var ab := HollowArmour.new()
		ab.tone = 0.38
		# the staple torn out of the rock, lying on its side, its legs pointing south-west where it was dragged from
		_staple(ab, Vector3(-5.0, 2.4, -3.0), Vector3(-0.55, 0.1, 0.83), Vector3(0.83, 0.1, 0.55), 16.5, 11.0)
		ab.link(Vector3(-3.5, 2.6, -14.5), Vector3(0.15, -0.05, -1.0).normalized(), 15.0, 10.0, 2.0, false)
		ab.chain(PackedVector3Array([Vector3(-2.2, 2.0, -21.0), Vector3(0.0, 1.8, -27.0)]), LINK_LEN, LINK_W, LINK_WIRE)
		# the last link burst open: two halves of a link, sprung apart
		ab.link(Vector3(1.8, 1.5, -32.0), Vector3(0.4, 0.0, -1.0).normalized(), 7.5, 7.8, 1.45, true)
		ab.link(Vector3(5.0, 1.4, -35.5), Vector3(0.9, 0.1, -0.4).normalized(), 7.0, 7.6, 1.45, false)
		_torn = ab.mesh()
	return _torn


## The chain from the ring onward as it lay (the break whips this away into the cleft).
static func running_mesh() -> ArrayMesh:
	if _running == null:
		var ab := HollowArmour.new()
		ab.tone = 0.38
		var pts := PackedVector3Array([Vector3(6.0, 2.0, -38.0), Vector3(3.0, 12.0, -36.0)])
		for i in range(4, PATH.size()):
			pts.append(PATH[i])
		ab.chain(pts, LINK_LEN, LINK_W, LINK_WIRE)
		_running = ab.mesh()
	return _running


## E5: the bedrock the staple is driven into - a low shelf of broken, frost-weathered stone (the frost stone material:
## its colour from the vertex, snow on what faces up), boulders split off it lying round.
static func rock_mesh() -> ArrayMesh:
	if _rock_fast == null:
		var kit := RockKit.new(7140)
		var r := kit.rng()
		kit.crag(Vector3(0, -1.2, 0.4), 4.2, Vector3(12.5, 0, 9.0), Color(0.3, 0.295, 0.285), Vector3.ZERO, 9, 0.1, 0.8)
		for k in 6:
			var a := TAU * float(k) / 6.0 + 0.5
			var sz := r.randf_range(2.0, 3.6)
			kit.boulder(Vector3(cos(a) * 13.5, -sz * 0.3, sin(a) * 10.0), Vector3(sz, sz * 0.6, sz * 0.8), Color(0.42, 0.41, 0.39), 0.1)
		_rock_fast = kit.mesh()
	return _rock_fast


## The bedrock split where the staple came out: two halves of the shelf heaved apart, the stones round thrown out.
static func split_rock_mesh() -> ArrayMesh:
	if _rock_split == null:
		var kit := RockKit.new(7141)
		var r := kit.rng()
		kit.crag(Vector3(-6.5, -1.4, 0.6), 4.0, Vector3(6.2, 0, 8.4), Color(0.3, 0.295, 0.285), Vector3(-1.5, 0, 0), 7, 0.1, 0.8)
		kit.crag(Vector3(6.4, -1.6, 0.2), 3.6, Vector3(5.8, 0, 8.0), Color(0.29, 0.285, 0.275), Vector3(1.2, 0, 0), 7, 0.1, 0.8)
		for k in 9:
			var a := TAU * float(k) / 9.0 + 0.1
			var sz := r.randf_range(1.4, 3.4)
			kit.boulder(Vector3(cos(a) * r.randf_range(12.0, 17.0), -sz * 0.3, sin(a) * r.randf_range(9.0, 13.0) - 1.0),
				Vector3(sz, sz * 0.6, sz * 0.8), Color(0.42, 0.41, 0.39), 0.1)
		_rock_split = kit.mesh()
	return _rock_split
