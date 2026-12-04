class_name FallingTrees
extends Node3D
## W1: the trees a giant pushes over (presentation only; PlayerTrees decides, deterministically, in the simulation).
## On Events.tree_felled the felled tree's own scenery meshes (PlayerTrees.take_visual) are put on a pooled pivot at
## its foot, and it falls as a trunk does: a toppling rod about its foot (angular acceleration 3g / 2L x sin of its
## lean), pushed off by the giant's stride (a sprint pushes harder: it goes over sooner), so it leans and creaks a
## moment, then goes over faster and faster in the way he walks, hits the ground (a thud, dust along the trunk, a
## small shake of the camera and the pad), bounces once a little and lies there. After LIE_S it sinks into the ground
## over SINK_S and its pivot goes back to the pool. CAP trees at most: a new fall takes the oldest lying one.
## Sounds (bank_world_w1): the wood creaks and the crown rustles as it starts to lean (sfx.w1.tree.creak,
## sfx.w1.tree.rustle), the trunk snaps once it is past SNAP_ANGLE (sfx.w1.tree.snap, with the world bank's
## sfx.crack.wood), and it lands with a crash of wood and branches (sfx.w1.tree.crash) over the thud of the trunk
## (sfx.impact.tree_trunk) and the leaves again. Pitched by its height: a tall tree sounds deeper.
## Bits (pooled CPUParticles3D, textured from assets/w1/ - tools/textures/build_w1_textures.py): leaves - or a pine's
## needles - shaken from the crown as it goes and thrown up again where it lands, fluttering down; pale splinters of
## torn wood from its foot as it snaps; a cloud of dust along the trunk where it lands.

const CAP := 8
const PARTS_MAX := 4
const LIE_S := 60.0
const SINK_S := 6.0
const GRAVITY := 9.8
## The lean it starts from (rad) and the push of the giant's stride: an angular speed of PUSH x his speed / its height.
const START_LEAN := 0.04
const PUSH := 1.1
## Where it comes to rest: the ground under 85 % of its height out along the fall (a slope down lets it lie past
## flat), at least MIN_REST and at most MAX_REST from upright.
const REST_REACH := 0.85
const MIN_REST := 1.25
const MAX_REST := 1.85
const BOUNCE := 0.16
const SETTLE_RATE := 6.0
const DUST := Color(0.5, 0.47, 0.4)
const SHAKE_NEAR := 0.06
const SHAKE_LAND := 0.12
const TEX_DIR := "res://assets/w1/"
## The bursts' pools (each a one-shot CPUParticles3D, restarted).
const LEAF_POOL := 4
const SPLINTER_POOL := 2
const DUST_POOL := 4
const LEAF := Color(0.36, 0.45, 0.17)
const NEEDLE := Color(0.2, 0.3, 0.14)
const WOOD := Color(0.86, 0.74, 0.55)
## Past this lean (rad) the trunk's last fibres snap.
const SNAP_ANGLE := 0.3

enum Phase { FREE, FALLING, LYING, SINKING }

var player: GiantPlayer = null
## Falls started and landed so far (tests, the stills).
var started := 0
var landed := 0

var _slots: Array = []   # each: {"root": Node3D, "parts": [MeshInstance3D], "phase", "t", "angle", "omega", ...}
var _queued: Array = []  # falls waiting for _physics_process (their ground is read there)
var _leaves: Array = []
var _splinters: Array = []
var _dusts: Array = []
var _next := {"leaf": 0, "splinter": 0, "dust": 0}
## Bursts thrown so far (tests, the stills).
var bursts := 0
var _leaf_tex: Texture2D = null
var _needles_tex: Texture2D = null


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in CAP:
		var root := Node3D.new()
		root.name = "Tree%d" % i
		root.visible = false
		add_child(root)
		var parts: Array = []
		for j in PARTS_MAX:
			var mi := MeshInstance3D.new()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			parts.append(mi)
		_slots.append({"root": root, "parts": parts, "phase": Phase.FREE, "t": 0.0, "age": 0.0})
	_leaf_tex = load(TEX_DIR + "leaf.png")
	_needles_tex = load(TEX_DIR + "needles.png")
	for i in LEAF_POOL:
		_leaves.append(_make_burst("Leaves", "leaf.png", 28, 3.6))
	for i in SPLINTER_POOL:
		_splinters.append(_make_burst("Splinters", "splinter.png", 22, 1.6))
	for i in DUST_POOL:
		_dusts.append(_make_burst("Dust", "dust.png", 14, 2.6))
	Events.tree_felled.connect(_on_tree_felled)


func _exit_tree() -> void:
	if Events.tree_felled.is_connected(_on_tree_felled):
		Events.tree_felled.disconnect(_on_tree_felled)


## How many trees are falling, lying or sinking now.
func busy() -> int:
	var n := 0
	for s: Dictionary in _slots:
		if int(s.phase) != Phase.FREE:
			n += 1
	return n


## A slot's state (tests, the stills): {"phase", "angle", "rest"}.
func slot_state(i: int) -> Dictionary:
	var s: Dictionary = _slots[i]
	return {"phase": int(s.phase), "angle": float(s.get("angle", 0.0)), "rest": float(s.get("rest", 0.0))}


func _on_tree_felled(_tick: int, holder_id: String, key: String, at: Vector3, dir: Vector3, height_m: float) -> void:
	if player == null or not is_instance_valid(player) or holder_id != player.entity.entity_id:
		return
	var look: Array = player.trees.take_visual(key) if player.trees != null else []
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var needles := false
	for piece: Array in look:
		var mesh := piece[0] as Mesh
		if mesh != null and (mesh.resource_path.contains("pine") or mesh.resource_path.contains("conifer")):
			needles = true
	_queued.append({"at": at, "dir": dir, "height": maxf(height_m, 1.0), "look": look, "speed": speed,
		"needles": needles})


func _physics_process(_delta: float) -> void:
	if _queued.is_empty():
		return
	for q: Dictionary in _queued:
		_start(q)
	_queued.clear()


func _start(q: Dictionary) -> void:
	var s := _free_slot()
	var root: Node3D = s.root
	var at: Vector3 = q.at
	var dir: Vector3 = q.dir
	var h := float(q.height)
	var look: Array = q.look
	var parts: Array = s.parts
	for j in parts.size():
		var mi: MeshInstance3D = parts[j]
		if j < look.size():
			var piece: Array = look[j]
			mi.mesh = piece[0]
			mi.material_override = piece[1]
			mi.transform = Transform3D(Basis(), at).affine_inverse() * (piece[2] as Transform3D)
			mi.visible = true
		else:
			mi.mesh = null
			mi.visible = false
	s.phase = Phase.FALLING
	s.t = 0.0
	s.age = 0.0
	s.base = at
	s.dir = dir
	s.axis = Vector3.UP.cross(dir).normalized()
	s.height = h
	s.angle = START_LEAN
	s.omega = PUSH * float(q.speed) / h
	s.rest = _rest_angle(at, dir, h)
	s.bounced = false
	s.snapped = false
	s.needles = bool(q.get("needles", false))
	s.sink = 0.0
	root.visible = not look.is_empty()
	_pose(s)
	started += 1
	_sound("sfx.w1.tree.creak", at + Vector3.UP * minf(h * 0.3, 6.0), h)
	_sound("sfx.w1.tree.rustle", at + Vector3.UP * h * 0.75, h)
	_leaf_burst(at + Vector3.UP * h * 0.7, h, bool(s.needles), 0.5)
	_shake(at, SHAKE_NEAR * clampf(h / 15.0, 0.4, 1.5))


## A free slot, else the one lying (or sinking) longest, else the one that started falling first.
func _free_slot() -> Dictionary:
	var best: Dictionary = {}
	var best_score := -INF
	for s: Dictionary in _slots:
		if int(s.phase) == Phase.FREE:
			return s
		var score := float(s.age) + (1000000.0 if int(s.phase) >= Phase.LYING else float(s.t))
		if score > best_score:
			best_score = score
			best = s
	return best


## The angle from upright where it comes to rest: the ground under REST_REACH of its height out along the fall.
func _rest_angle(at: Vector3, dir: Vector3, h: float) -> float:
	var reach := h * REST_REACH
	var tip := at + dir * reach
	var drop := 0.0
	var ground := _ground_y(tip, at.y + h)
	if not is_nan(ground):
		drop = at.y - ground
	return clampf(PI * 0.5 + atan2(drop, reach), MIN_REST, MAX_REST)


func _ground_y(p: Vector3, from_y: float) -> float:
	if not is_inside_tree():
		return NAN
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, from_y, p.z), Vector3(p.x, from_y - 400.0, p.z),
		HitQueryAdapter.LAYER_WORLD)
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return float((hit.position as Vector3).y) if not hit.is_empty() else NAN


func _process(delta: float) -> void:
	for s: Dictionary in _slots:
		match int(s.phase):
			Phase.FALLING:
				_fall_step(s, minf(delta, 0.05))
			Phase.LYING:
				s.age = float(s.age) + delta
				if float(s.age) >= LIE_S:
					s.phase = Phase.SINKING
					s.t = 0.0
			Phase.SINKING:
				s.t = float(s.t) + delta
				s.sink = smoothstep(0.0, 1.0, float(s.t) / SINK_S) * (1.0 + 0.04 * float(s.height))
				_pose(s)
				if float(s.t) >= SINK_S:
					s.phase = Phase.FREE
					(s.root as Node3D).visible = false


func _fall_step(s: Dictionary, dt: float) -> void:
	var h := float(s.height)
	var rest := float(s.rest)
	s.t = float(s.t) + dt
	if not bool(s.bounced):
		# a toppling rod about its foot: alpha = 3 g / (2 L) sin(theta)
		var alpha := 1.5 * GRAVITY / h * sin(float(s.angle))
		s.omega = float(s.omega) + alpha * dt
		s.angle = float(s.angle) + float(s.omega) * dt
		if not bool(s.snapped) and float(s.angle) >= SNAP_ANGLE:
			s.snapped = true
			var foot: Vector3 = (s.base as Vector3) + Vector3.UP * minf(h * 0.15, 3.0)
			_sound("sfx.w1.tree.snap", foot, h)
			_sound("sfx.crack.wood", foot, h)
			_burst(_splinters, "splinter", foot, WOOD, clampf(h * 0.025, 0.25, 1.0), clampf(h * 0.06, 0.6, 2.5),
				sqrt(h) * 1.6, 1.0)
		if float(s.angle) >= rest:
			s.angle = rest
			s.omega = -float(s.omega) * BOUNCE
			s.bounced = true
			landed += 1
			_land(s)
	else:
		# one small bounce, eased back onto the ground
		s.omega = float(s.omega) + 1.5 * GRAVITY / h * dt * 2.0
		s.angle = minf(float(s.angle) + float(s.omega) * dt, rest)
		if float(s.angle) >= rest - 1e-3 and float(s.omega) > 0.0:
			s.angle = lerpf(float(s.angle), rest, 1.0 - exp(-SETTLE_RATE * dt))
			if float(s.t) > 0.5 and absf(float(s.angle) - rest) < 1e-3:
				s.angle = rest
				s.phase = Phase.LYING
				s.age = 0.0
	_pose(s)


func _land(s: Dictionary) -> void:
	var base: Vector3 = s.base
	var dir: Vector3 = s.dir
	var h := float(s.height)
	var mid := base + dir * h * 0.55 + Vector3.UP * 0.3
	_sound("sfx.impact.tree_trunk", mid, h)
	_sound("sfx.w1.tree.crash", mid, h)
	_sound("sfx.w1.tree.rustle", base + dir * h * 0.8, h)
	for f: float in [0.35, 0.75]:
		_burst(_dusts, "dust", base + dir * h * f, DUST, clampf(h * 0.35, 2.0, 9.0), clampf(h * 0.12, 1.0, 4.0),
			clampf(h * 0.25, 2.0, 6.0), 1.0)
	_leaf_burst(base + dir * h * 0.8 + Vector3.UP * 0.5, h, bool(s.get("needles", false)), 1.0)
	_shake(mid, SHAKE_LAND * clampf(h / 15.0, 0.4, 1.5))


# --------------------------------------------------------------------------- bursts

func _make_burst(node_name: String, tex: String, amount: int, lifetime: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = node_name
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = amount
	p.lifetime = lifetime
	p.lifetime_randomness = 0.4
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 70.0
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	var quad := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if tex != "dust.png" else BaseMaterial3D.TRANSPARENCY_ALPHA
	m.alpha_scissor_threshold = 0.4
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.albedo_texture = load(TEX_DIR + tex)
	quad.material = m
	p.mesh = quad
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0.0 if tex == "dust.png" else 1.0))
	if tex == "dust.png":
		ramp.add_point(0.15, Color(1, 1, 1, 0.55))
		ramp.set_color(0, Color(1, 1, 1, 0.0))
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Leaves (or a pine's needles) shaken off at `at`, `share` of a full burst: they flutter down slowly.
func _leaf_burst(at: Vector3, h: float, needles: bool, share: float) -> void:
	var p := _burst(_leaves, "leaf", at, NEEDLE if needles else LEAF, clampf(h * 0.02, 0.18, 0.7),
		clampf(h * 0.18, 1.0, 6.0), clampf(h * 0.12, 1.0, 4.0), share)
	if p != null:
		((p.mesh as QuadMesh).material as StandardMaterial3D).albedo_texture = _needles_tex if needles else _leaf_tex


## Restarts the next burst of `pool` at `at`: quads `size` m (the compatibility renderer draws a CPU particle at its
## mesh's size), spread over `radius` m, thrown out at `speed` m/s (times `share`: a lesser burst).
func _burst(pool: Array, kind: String, at: Vector3, color: Color, size: float, radius: float, speed: float,
		share: float) -> CPUParticles3D:
	if pool.is_empty() or not is_inside_tree():
		return null
	var p: CPUParticles3D = pool[int(_next[kind])]
	_next[kind] = (int(_next[kind]) + 1) % pool.size()
	(p.mesh as QuadMesh).size = Vector2.ONE * size
	p.emission_sphere_radius = radius
	p.color = color
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	match kind:
		"leaf":
			p.gravity = Vector3(0.0, -1.6, 0.0)
			p.damping_min = 0.6
			p.damping_max = 1.4
			p.angular_velocity_min = -220.0
			p.angular_velocity_max = 220.0
		"splinter":
			p.gravity = Vector3(0.0, -9.8, 0.0)
			p.angular_velocity_min = -540.0
			p.angular_velocity_max = 540.0
		"dust":
			p.gravity = Vector3(0.0, 0.25, 0.0)
			p.damping_min = 1.5
			p.damping_max = 2.5
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.0
	# (a CPU burst's count is fixed - changing it reallocates - so a lesser burst throws its bits less far instead)
	p.initial_velocity_min *= clampf(share, 0.2, 1.0)
	p.initial_velocity_max *= clampf(share, 0.2, 1.0)
	p.global_position = at
	p.restart()
	p.emitting = true
	bursts += 1
	return p


func _pose(s: Dictionary) -> void:
	var root: Node3D = s.root
	var base: Vector3 = s.base
	root.global_transform = Transform3D(Basis(s.axis as Vector3, float(s.angle)),
		base - Vector3.UP * float(s.get("sink", 0.0)))


func _sound(cue: String, at: Vector3, h: float) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("play"):
		# a tall tree sounds a little deeper than a sapling (a 12 m tree as the sounds were made)
		audio.call("play", cue, at, {"priority": 45, "reason": "tree", "pitch": clampf(pow(12.0 / maxf(h, 1.0), 0.2), 0.8, 1.15)})


## A shake of the giant's camera (and the pad) that falls off with distance (his own height counts as near).
func _shake(at: Vector3, amount: float) -> void:
	if player == null or not is_instance_valid(player) or player.camera_rig == null:
		return
	var reach := maxf(20.0, float(player.profile.get("height_m", 3.66)) * 3.0)
	var near := 1.0 - clampf(player.global_position.distance_to(at) / reach, 0.0, 1.0)
	if near <= 0.0:
		return
	player.camera_rig.add_shake(amount * near)
	var scale := float(Settings.get_value("vibration"))
	if scale > 0.0:
		for device in Input.get_connected_joypads():
			Input.start_joy_vibration(device, clampf(0.25 * near * scale, 0.0, 1.0), clampf(0.4 * near * scale, 0.0, 1.0), 0.15)
