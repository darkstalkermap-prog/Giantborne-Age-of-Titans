class_name FallingTrees
extends Node3D
## W1: the trees a giant pushes over (presentation only; PlayerTrees decides, deterministically, in the simulation).
## On Events.tree_felled the felled tree's own scenery meshes (PlayerTrees.take_visual) are put on a pooled pivot at
## its foot, and it falls as a trunk does: a toppling rod about its foot (angular acceleration 3g / 2L x sin of its
## lean), pushed off by the giant's stride (a sprint pushes harder: it goes over sooner), so it leans and creaks a
## moment, then goes over faster and faster in the way he walks, hits the ground (a thud, dust along the trunk, a
## small shake of the camera and the pad), bounces once a little and lies there. After LIE_S it sinks into the ground
## over SINK_S and its pivot goes back to the pool. CAP trees at most: a new fall takes the oldest lying one.
## A tree he shoulders over (taller than he walks over: PlayerTrees.effort) is first pressed over slowly under his
## shoulder (SHOVE_ANGLE over the shove's length), groaning, its roots tearing out of the ground in a spray of earth,
## before it is let go; its trunk splits with a bigger crack and more splinters.
## Sounds (bank_world_w1): the wood creaks and the crown rustles as it starts to lean (sfx.w1.tree.creak,
## sfx.w1.tree.rustle; a shouldered one strains, sfx.w1.tree.strain), the trunk snaps once it is past SNAP_ANGLE
## (sfx.w1.tree.snap, with the world bank's sfx.crack.wood; a shouldered one splits too, sfx.w1.tree.split), and it
## lands with a crash of wood and branches (sfx.w1.tree.crash) over the thud of the trunk (sfx.impact.tree_trunk) and
## the leaves again. Pitched by its height: a tall tree sounds deeper.
## Bits (pooled CPUParticles3D, textured from assets/w1/ - tools/textures/build_w1_textures.py), every one sized,
## counted, spread and timed by burst_scale() - the tree's height and the giant's own, so a fall reads as clearly
## from a stage-10 camera as from a stage-4 one: leaves - or a pine's needles - shaken from the crown as it goes and
## thrown up again where it lands, then drifting down for a few seconds; pale splinters of torn wood from its foot as
## it snaps; earth and dust where a shouldered tree's roots tear; a burst of dust along the trunk where it lands and a
## cloud of it that hangs over the fallen tree, rising and spreading, for several seconds.

const CAP := 16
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
const DUST := Color(0.66, 0.61, 0.52)
const CLOUD := Color(0.8, 0.75, 0.66)
const SOIL := Color(0.36, 0.28, 0.2)
const SHAKE_NEAR := 0.06
const SHAKE_LAND := 0.12
const TEX_DIR := "res://assets/w1/"
## The bursts' pools (each a one-shot CPUParticles3D, restarted).
const LEAF_POOL := 4
const DRIFT_POOL := 3
const SPLINTER_POOL := 3
const DUST_POOL := 4
const CLOUD_POOL := 3
const CLOD_POOL := 2
const LEAF := Color(0.42, 0.52, 0.2)
const NEEDLE := Color(0.3, 0.42, 0.22)
const WOOD := Color(0.9, 0.8, 0.6)
## Past this lean (rad) the trunk's last fibres snap.
const SNAP_ANGLE := 0.3
## A tree he shoulders over (PlayerTrees: taller than he walks over) leans under his shoulder first: over the shove's
## length (last_felled.shove_s) it is pressed from upright to SHOVE_ANGLE (+ SHOVE_ANGLE_EFFORT x the effort), easing
## in, the wood groaning and the roots tearing at its foot; then it is let go and falls as a felled one does, from
## the speed it was leaning at.
const SHOVE_ANGLE := 0.14
const SHOVE_ANGLE_EFFORT := 0.08
## The lingering cloud over a fallen tree and the leaves drifting down after it (s).
const CLOUD_LIFE_S := 7.0
const DRIFT_LIFE_S := 3.6

enum Phase { FREE, FALLING, LYING, SINKING }

var player: GiantPlayer = null
## Falls started and landed so far (tests, the stills).
var started := 0
var landed := 0
## Bursts thrown so far, and the last one's {"kind", "size", "amount", "radius", "lifetime"} (tests, the stills).
var bursts := 0
var last_burst: Dictionary = {}

var _slots: Array = []   # each: {"root": Node3D, "parts": [MeshInstance3D], "phase", "t", "angle", "omega", ...}
var _queued: Array = []  # falls waiting for _physics_process (their ground is read there)
var _pools := {}         # kind -> [CPUParticles3D]
var _next := {}          # kind -> the next one to use
var _leaf_tex: Texture2D = null
var _needles_tex: Texture2D = null
var _solid: Dictionary = {}   # a standing tree's material (instance id) -> the same look without the scenery fade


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
	for spec: Array in [["leaf", LEAF_POOL, "leaf.png"], ["drift", DRIFT_POOL, "leaf.png"],
			["splinter", SPLINTER_POOL, "splinter.png"], ["dust", DUST_POOL, "dust.png"],
			["cloud", CLOUD_POOL, "dust_cloud.png"], ["clod", CLOD_POOL, "clod.png"]]:
		var pool: Array = []
		for i in int(spec[1]):
			pool.append(_make_burst(str(spec[0]), str(spec[2])))
		_pools[spec[0]] = pool
		_next[spec[0]] = 0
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


## A slot's state (tests, the stills): {"phase", "angle", "rest", "shove_s"}.
func slot_state(i: int) -> Dictionary:
	var s: Dictionary = _slots[i]
	return {"phase": int(s.phase), "angle": float(s.get("angle", 0.0)), "rest": float(s.get("rest", 0.0)),
		"shove_s": float(s.get("shove_s", 0.0)), "t": float(s.get("t", 0.0))}


## The scale (m) a fall's bits are drawn at: the geometric mean of the tree's height and the giant's, so a bigger
## tree throws bigger bits and a bigger giant - whose camera stands further off - sees them as clearly.
func burst_scale(tree_h: float) -> float:
	var g := float(player.profile.get("height_m", 10.97)) if player != null and is_instance_valid(player) else 10.97
	return sqrt(maxf(tree_h, 1.0) * maxf(g, 1.0))


func _giant_h() -> float:
	return float(player.profile.get("height_m", 10.97)) if player != null and is_instance_valid(player) else 10.97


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
	var effort := -1.0
	var shove_s := 0.0
	if player.trees != null and str(player.trees.last_felled.get("key", "")) == key:
		effort = float(player.trees.last_felled.get("effort", -1.0))
		shove_s = float(player.trees.last_felled.get("shove_s", 0.0))
	_queued.append({"at": at, "dir": dir, "height": maxf(height_m, 1.0), "look": look, "speed": speed,
		"needles": needles, "effort": effort, "shove_s": shove_s})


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
			mi.material_override = _unfaded(piece[1] as Material)
			if mi.material_override == null and mi.mesh != null:
				# (the world's trees carry their fade material on the mesh's surfaces)
				for k in mi.mesh.get_surface_count():
					mi.set_surface_override_material(k, _unfaded(mi.mesh.surface_get_material(k)))
			else:
				for k in mi.get_surface_override_material_count():
					mi.set_surface_override_material(k, null)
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
	s.effort = float(q.get("effort", -1.0))
	s.shove_s = float(q.get("shove_s", 0.0)) if float(s.effort) >= 0.0 else 0.0
	s.shove_to = SHOVE_ANGLE + SHOVE_ANGLE_EFFORT * maxf(float(s.effort), 0.0)
	if float(s.shove_s) > 0.0:
		s.angle = 0.0
		s.omega = 0.0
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
	if float(s.shove_s) > 0.0:
		# the trunk groaning under his shoulder, its roots tearing out of the ground on the far side
		_sound("sfx.w1.tree.strain", at + Vector3.UP * minf(h * 0.2, 5.0), h)
		_roots(s)
		# the crown, pressed over, sheds a steady fall of leaves
		_drift(at + dir * h * 0.15 + Vector3.UP * h * 0.75, h, bool(s.needles), 0.6)
	_shake(at, SHAKE_NEAR * clampf(h / 15.0, 0.4, 1.5) * (1.4 if float(s.shove_s) > 0.0 else 1.0))


## WORLD1: the textured trees' shaders (nature_foliage, nature_bark: a scenery_fade_on switch).
const NATURE_SHADERS := "res://assets/shaders/nature_"

## The tree's own look without the scenery fade (scenery_fade.gdshader dithers a tree in the cone from the camera to
## the giant down to a ghost - right where the tree he pushes over stands): a StandardMaterial3D with the fade
## material's colour, roughness and vertex colours, made once per material. Any other material is kept.
func _unfaded(m: Material) -> Material:
	if m == null:
		return null
	var sm := m as ShaderMaterial
	if sm == null or sm.shader == null:
		return m
	var id := sm.get_instance_id()
	if _solid.has(id):
		return _solid[id]
	if sm.shader.resource_path.begins_with(NATURE_SHADERS) and _has_uniform(sm.shader, "scenery_fade_on"):
		# WORLD1: the textured trees' own material with the fade switched off
		var whole := sm.duplicate() as ShaderMaterial
		whole.set_shader_parameter(&"scenery_fade_on", false)
		_solid[id] = whole
		return whole
	if not sm.shader.resource_path.ends_with("scenery_fade.gdshader"):
		return m
	var out := StandardMaterial3D.new()
	var albedo: Variant = sm.get_shader_parameter(&"albedo")
	out.albedo_color = albedo if albedo is Color else (Color(albedo.x, albedo.y, albedo.z, 1.0) if albedo is Vector4 else Color.WHITE)
	var rough: Variant = sm.get_shader_parameter(&"roughness")
	out.roughness = float(rough) if rough != null else 0.95
	out.vertex_color_use_as_albedo = bool(sm.get_shader_parameter(&"vertex_color_albedo"))
	out.vertex_color_is_srgb = true
	out.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	_solid[id] = out
	return out


static func _has_uniform(shader: Shader, uniform: String) -> bool:
	for u: Dictionary in shader.get_shader_uniform_list():
		if str(u.get("name", "")) == uniform:
			return true
	return false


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
	if float(s.t) < float(s.shove_s):
		# pressed over under his shoulder: eased in, then steadily further
		var u := float(s.t) / float(s.shove_s)
		var was := float(s.angle)
		s.angle = float(s.shove_to) * (u * u * (3.0 - 2.0 * u) * 0.6 + u * 0.4)
		s.omega = (float(s.angle) - was) / maxf(dt, 1e-4)
		_pose(s)
		return
	if not bool(s.bounced):
		# a toppling rod about its foot: alpha = 3 g / (2 L) sin(theta)
		var alpha := 1.5 * GRAVITY / h * sin(float(s.angle))
		s.omega = float(s.omega) + alpha * dt
		s.angle = float(s.angle) + float(s.omega) * dt
		if not bool(s.snapped) and float(s.angle) >= SNAP_ANGLE:
			s.snapped = true
			_snap(s)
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


## The trunk's last fibres give: a crack and a spray of splinters from its foot (more, bigger, from a shouldered one).
func _snap(s: Dictionary) -> void:
	var h := float(s.height)
	var shoved := float(s.shove_s) > 0.0
	var foot: Vector3 = (s.base as Vector3) + Vector3.UP * minf(h * 0.12, 3.0)
	_sound("sfx.w1.tree.snap", foot, h)
	_sound("sfx.crack.wood", foot, h)
	if shoved:
		_sound("sfx.w1.tree.split", foot, h)
	var sc := burst_scale(h) * (1.25 if shoved else 1.0)
	_burst("splinter", foot, WOOD, clampf(0.032 * sc, 0.3, 1.6), roundi(clampf(26.0 + 1.6 * sc, 30.0, 96.0)),
		clampf(0.05 * h + 0.3, 0.5, 3.0), sqrt(h) * 1.7 + 0.12 * sc, 1.4 + 0.02 * sc, 1.0, s.dir)


## Its roots tear out on the side away from the push: clods of earth and a puff of dust at its foot.
func _roots(s: Dictionary) -> void:
	var h := float(s.height)
	var sc := burst_scale(h)
	var foot: Vector3 = (s.base as Vector3) - (s.dir as Vector3) * clampf(0.04 * h, 0.4, 1.5) + Vector3.UP * 0.2
	_burst("clod", foot, SOIL, clampf(0.026 * sc, 0.25, 1.2), roundi(clampf(18.0 + 1.0 * sc, 20.0, 60.0)),
		clampf(0.06 * h, 0.6, 2.5), clampf(0.25 * sqrt(h) + 0.06 * sc, 1.5, 6.0), 1.3, 1.0, -(s.dir as Vector3))
	_burst("dust", foot, DUST, clampf(0.22 * sc, 1.5, 8.0), roundi(clampf(10.0 + 0.4 * sc, 10.0, 28.0)),
		clampf(0.07 * h, 0.8, 3.0), clampf(0.08 * sc, 1.0, 3.5), 2.2 + 0.03 * sc, 1.0, Vector3.UP)


func _land(s: Dictionary) -> void:
	var base: Vector3 = s.base
	var dir: Vector3 = s.dir
	var h := float(s.height)
	var sc := burst_scale(h)
	# (never smaller than a share of the giant: from a big giant's camera a small tree's dust still shows)
	sc = maxf(sc, 0.75 * _giant_h())
	var mid := base + dir * h * 0.55 + Vector3.UP * 0.3
	_sound("sfx.impact.tree_trunk", mid, h)
	_sound("sfx.w1.tree.crash", mid, h)
	_sound("sfx.w1.tree.rustle", base + dir * h * 0.8, h)
	# the dust the trunk slaps up along its length, and the crown's
	for f: float in [0.3, 0.6, 0.85]:
		_burst("dust", base + dir * h * f + Vector3.UP * 0.4, DUST, clampf(0.42 * sc, 3.0, 18.0),
			roundi(clampf(14.0 + 0.8 * sc, 16.0, 48.0)), clampf(h * 0.13, 1.5, 6.0), clampf(0.16 * sc, 2.5, 9.0),
			2.4 + 0.04 * sc, 1.0, Vector3.UP)
	# a cloud of it that hangs over the fallen tree, rising and spreading as it thins
	_cloud(base + dir * h * 0.55 + Vector3.UP * clampf(0.04 * sc, 0.5, 2.0), dir, h, sc)
	_leaf_burst(base + dir * h * 0.8 + Vector3.UP * 0.5, h, bool(s.get("needles", false)), 1.0)
	# and the leaves thrown up by the crown come drifting down for a few seconds
	_drift(base + dir * h * 0.8 + Vector3.UP * clampf(0.12 * h, 1.5, 5.0), h, bool(s.get("needles", false)), 1.0)
	_shake(mid, SHAKE_LAND * clampf(h / 15.0, 0.4, 1.5))


# --------------------------------------------------------------------------- bursts

func _make_burst(kind: String, tex: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = kind.capitalize()
	p.emitting = false
	p.one_shot = true
	# every bit at once: the compatibility renderer draws a burst's bits that are not yet out as a black quad at
	# the emitter, so a staggered burst showed a black blot (spread in time comes from the bits' own speeds)
	p.explosiveness = 1.0
	p.amount = 16
	p.lifetime = 2.0
	p.lifetime_randomness = 0.35
	# (in the emitter's own frame: each burst is placed, then thrown; with world coordinates the bits thrown in the
	# first step after a move came out where the emitter had been)
	p.local_coords = true
	p.direction = Vector3.UP
	p.spread = 70.0
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	var soft := kind == "dust" or kind == "cloud"
	var quad := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if soft else BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	# unshaded: a billboard's lighting follows the camera, not the sun, and turned the dust black from the sun's side;
	# the colours below are the bits as daylight shows them
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = load(TEX_DIR + tex)
	if soft:
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = m
	p.mesh = quad
	var ramp := Gradient.new()
	match kind:
		"dust":
			ramp.set_color(0, Color(1, 1, 1, 0.0))
			ramp.set_color(1, Color(1, 1, 1, 0.0))
			ramp.add_point(0.1, Color(1, 1, 1, 0.85))
			ramp.add_point(0.45, Color(1, 1, 1, 0.45))
		"cloud":
			ramp.set_color(0, Color(1, 1, 1, 0.0))
			ramp.set_color(1, Color(1, 1, 1, 0.0))
			ramp.add_point(0.15, Color(1, 1, 1, 0.6))
			ramp.add_point(0.55, Color(1, 1, 1, 0.32))
		_:
			ramp.set_color(0, Color(1, 1, 1, 1))
			ramp.set_color(1, Color(1, 1, 1, 1))
	p.color_ramp = ramp
	if soft:
		# a puff grows as it spreads
		var grow := Curve.new()
		grow.add_point(Vector2(0.0, 0.45))
		grow.add_point(Vector2(0.35, 0.8))
		grow.add_point(Vector2(1.0, 1.0))
		p.scale_amount_curve = grow
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


## Leaves (or a pine's needles) shaken off at `at`, `share` of a full burst: they flutter down.
func _leaf_burst(at: Vector3, h: float, needles: bool, share: float) -> void:
	var sc := burst_scale(h)
	var p := _burst("leaf", at, NEEDLE if needles else LEAF, clampf(0.024 * sc, 0.25, 0.95),
		roundi(clampf((24.0 + 2.0 * sc) * (0.5 + 0.5 * share), 24.0, 110.0)), clampf(h * 0.18, 1.0, 6.0),
		clampf(h * 0.12, 1.0, 4.0) * clampf(share, 0.2, 1.0), 2.4 + 0.03 * sc, share, Vector3.UP)
	if p != null:
		((p.mesh as QuadMesh).material as StandardMaterial3D).albedo_texture = _needles_tex if needles else _leaf_tex


## Leaves drifting down from `at` over DRIFT_LIFE_S: thrown a little up and out, then falling slowly, turning.
func _drift(at: Vector3, h: float, needles: bool, share: float) -> void:
	var sc := burst_scale(h)
	var p := _burst("drift", at, (NEEDLE if needles else LEAF).lightened(0.08), clampf(0.022 * sc, 0.22, 0.85),
		roundi(clampf((30.0 + 2.2 * sc) * share, 20.0, 120.0)), clampf(h * 0.22, 1.5, 7.0),
		clampf(0.05 * sc, 0.8, 2.5), DRIFT_LIFE_S, 1.0, Vector3.UP)
	if p != null:
		((p.mesh as QuadMesh).material as StandardMaterial3D).albedo_texture = _needles_tex if needles else _leaf_tex


## The dust that hangs over a fallen tree: soft puffs along the trunk, rising slowly and spreading as they thin.
func _cloud(at: Vector3, dir: Vector3, h: float, sc: float) -> void:
	# (rising to about a fifth of the giant's height over its life: seen over his shoulders from his camera)
	var p := _burst("cloud", at, CLOUD, clampf(0.62 * sc, 5.0, 28.0), roundi(clampf(12.0 + 0.6 * sc, 16.0, 40.0)),
		0.0, clampf(0.06 * sc, 0.6, 2.4), CLOUD_LIFE_S, 1.0, Vector3.UP)
	if p == null:
		return
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(clampf(0.07 * h, 1.0, 3.0), clampf(0.02 * sc, 0.3, 1.2), h * 0.42)
	var z := -dir
	p.global_transform = Transform3D(Basis(Vector3.UP.cross(z).normalized(), Vector3.UP, z), at)
	p.restart()


## Restarts the next burst of `kind` at `at`: `amount` quads `size` m (the compatibility renderer draws a CPU
## particle at its mesh's size), spread over `radius` m, thrown out at up to `speed` m/s (times `share`: a lesser
## burst) toward `toward`, living about `life` s.
func _burst(kind: String, at: Vector3, color: Color, size: float, amount: int, radius: float, speed: float,
		life: float, share: float, toward: Vector3) -> CPUParticles3D:
	var pool: Array = _pools.get(kind, [])
	if pool.is_empty() or not is_inside_tree():
		return null
	var p: CPUParticles3D = pool[int(_next[kind])]
	_next[kind] = (int(_next[kind]) + 1) % pool.size()
	(p.mesh as QuadMesh).size = Vector2.ONE * size
	if p.amount != amount:
		p.amount = maxi(amount, 1)   # (a reallocation of the burst's few dozen bits, once a burst - never a frame)
	p.lifetime = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = maxf(radius, 0.01)
	p.color = color
	p.direction = toward.normalized() if toward.length_squared() > 1e-6 else Vector3.UP
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	match kind:
		"leaf":
			p.explosiveness = 1.0
			p.spread = 70.0
			p.gravity = Vector3(0.0, -1.6, 0.0)
			p.damping_min = 0.6
			p.damping_max = 1.4
			p.angular_velocity_min = -220.0
			p.angular_velocity_max = 220.0
		"drift":
			# each leaf falling at about a metre a second, turning, some drifting much longer than others
			p.explosiveness = 1.0
			p.spread = 150.0
			p.gravity = Vector3(0.0, -1.1, 0.0)
			p.damping_min = 0.5
			p.damping_max = 1.0
			p.angular_velocity_min = -160.0
			p.angular_velocity_max = 160.0
			p.lifetime_randomness = 0.5
		"splinter", "clod":
			p.explosiveness = 1.0
			p.spread = 55.0
			p.gravity = Vector3(0.0, -9.8, 0.0)
			p.damping_min = 0.0
			p.damping_max = 0.3
			p.angular_velocity_min = -540.0
			p.angular_velocity_max = 540.0
			p.scale_amount_min = 0.45
			p.scale_amount_max = 1.0
		"dust":
			p.explosiveness = 1.0
			p.spread = 75.0
			p.gravity = Vector3(0.0, 0.25, 0.0)
			p.damping_min = 1.5
			p.damping_max = 2.5
			p.scale_amount_min = 0.6
			p.scale_amount_max = 1.0
		"cloud":
			p.explosiveness = 1.0
			p.spread = 85.0
			p.gravity = Vector3(0.0, 0.08 + 0.006 * size, 0.0)
			p.damping_min = 0.15
			p.damping_max = 0.4
			p.scale_amount_min = 0.7
			p.scale_amount_max = 1.0
			p.angular_velocity_min = -12.0
			p.angular_velocity_max = 12.0
			p.lifetime_randomness = 0.2
	p.initial_velocity_min *= clampf(share, 0.2, 1.0)
	p.initial_velocity_max *= clampf(share, 0.2, 1.0)
	p.global_transform = Transform3D(Basis(), at)
	p.restart()
	p.emitting = true
	bursts += 1
	last_burst = {"kind": kind, "size": size, "amount": p.amount, "radius": radius, "lifetime": life}
	return p


## The bursts of `kind` flying now (tests, the stills).
func flying(kind: String) -> int:
	var n := 0
	for p: CPUParticles3D in _pools.get(kind, []):
		if p.emitting:
			n += 1
	return n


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
