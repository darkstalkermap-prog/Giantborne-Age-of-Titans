class_name LastChainLook
extends Node3D
## E4: the last chain as it is drawn (presentation only): the last chain of the first titan's binding, made fast at the
## Hornstone's foot to an iron staple as tall as a house driven into the bedrock, its ring through the staple and its
## links - each taller than a man - rising north into the cleft between the Sundered Horns, taut, into the dark. Made
## when it enters the tree (HollowArmour's links and plates: no file).
## `broken` false: fast (the prop's Intact stage); true: torn out (Broken) - the staple lying on its side in the split
## rock, the ring and a few links lying from it toward the cleft, the last link burst open; the rest is gone into the
## mountain. When the prop is broken in play (Events.object_destroyed, not a save's restore) the running chain is seen
## whipping up and away into the cleft, the ground shakes under the giant and dust comes off the cleft's sides.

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
	rock.material_override = rock_material()
	add_child(rock)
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


## The break in play: the running chain is shown where it lay and whips away into the cleft over BREAK_S.
const BREAK_S := 2.8


func begin_break() -> void:
	if _run == null:
		return
	_t = 0.0
	_run.visible = true
	_run.position = Vector3.ZERO
	_quake(0.7)
	_dust_at(Vector3(0, 0.5, -2), 1.0)
	set_process(true)


func _process(delta: float) -> void:
	if _t < 0.0:
		set_process(false)
		return
	var was := _t
	_t += delta
	# the slack end is drawn back along the chain's own path: slow, then faster as the weight in the cleft takes it
	var s := clampf(_t / BREAK_S, 0.0, 1.0)
	var pull := 95.0 * s * s
	_run.position = Vector3(0, pull * 0.62, -pull * 0.78)   # up and away into the cleft
	if was < 0.9 and _t >= 0.9:
		_dust_at(Vector3(0, 3.0, -22), 1.4)   # where it came off the ground
		_quake(0.45)
	if was < 1.8 and _t >= 1.8:
		for at: Vector3 in [Vector3(-14.0, 34.0, -34.0), Vector3(12.0, 40.0, -38.0), Vector3(0.0, 60.0, -46.0)]:
			_dust_at(at, 1.6)   # the cleft's sides shed their rock
		_quake(0.55)
	if _t >= BREAK_S:
		_run.visible = false
		_t = -1.0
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
	if DustBurst.puff(self, global_transform * local, 13.0 * f, 22, 7.0 * f) != null:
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


static func rock_mesh() -> ArrayMesh:
	if _rock_fast == null:
		var g := CinderGear.new(7140)
		var r := g.rng()
		g.lump(Vector3(0, 1.2, 0.4), Vector3(11.0, 3.2, 8.0), Basis(), 0.1, 8, 12)
		for k in 4:
			var a := TAU * float(k) / 4.0 + 0.5
			g.lump(Vector3(cos(a) * 10.0, 0.6, sin(a) * 7.0), Vector3(3.4, 1.8, 3.0) * r.randf_range(0.8, 1.2),
				Basis(Vector3.UP, r.randf() * TAU), 0.12, 6, 9)
		_rock_fast = g.mesh()
	return _rock_fast


static func split_rock_mesh() -> ArrayMesh:
	if _rock_split == null:
		var g := CinderGear.new(7141)
		var r := g.rng()
		g.lump(Vector3(-5.5, 0.9, 0.6), Vector3(5.5, 2.4, 6.6), Basis(Vector3.UP, 0.3), 0.12, 8, 12)
		g.lump(Vector3(5.4, 0.8, 0.2), Vector3(5.0, 2.2, 6.0), Basis(Vector3.UP, -0.4), 0.12, 8, 12)
		for k in 6:
			var a := TAU * float(k) / 6.0 + 0.1
			g.lump(Vector3(cos(a) * 11.0, 0.5, sin(a) * 8.0 - 1.0), Vector3(3.2, 1.8, 2.8) * r.randf_range(0.7, 1.3),
				Basis(Vector3.UP, r.randf() * TAU), 0.14, 6, 9)
		_rock_split = g.mesh()
	return _rock_split
