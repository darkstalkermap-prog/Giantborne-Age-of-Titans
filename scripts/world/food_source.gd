class_name FoodSource
extends Interactable
## HUNT1 (docs/systems/HUNT1.md; the audit's finding 16): what a giant eats when the setting "What your giant eats"
## is "Sheep and food" (NaturalAbilities.DIET_FOOD, the default): a flock of sheep grazing on a farm's pasture, or a
## settlement's food store (sacks, barrels, a side of meat). E ("Eat a sheep" / "Eat from the stores") brings his hand
## to his mouth - the eat ability's own move, ability.eat_held, its cooldown shared - and gives back HEAL_FRACTION of
## his health: a meal, not N1's mouthful. A sheep eaten is gone from the flock for REGROW_S, a store refills its
## portions over the same time. Offered only while the diet is food and he is hurt (no prompt at full health, so the
## bots and a healthy giant never meet it). Built from plain shapes here (no model of a sheep exists in the project);
## placed by place_all() when a level is ready (GameSession.on_level_ready): Millford's pasture and a store beside
## every settlement's board on the level.

const KIND_FLOCK := "flock"
const KIND_STORE := "store"
## The share of his maximum health one meal gives back (N1's mouthful is 3.5 %).
const HEAL_FRACTION := 0.25
## Seconds before an eaten sheep is back on the pasture, or a store's portion refilled.
const REGROW_S := 90.0
const FLOCK_SIZE := 6
const STORE_PORTIONS := 3
## The fixed pastures: level -> [[world position, kind]] (Millford's farm: its sheep are heard there, SOUND1).
const SPOTS := {"level.world": [[Vector3(-445.0, 8.0, 575.0), "flock"], [Vector3(-470.0, 8.0, 600.0), "flock"]]}
## Where a store stands from its settlement's board (m, world axes).
const STORE_OFFSET := Vector3(9.0, 0.0, 6.0)
const GROUP := &"hunt1_food"
const WOOL := Color(0.9, 0.88, 0.82)
const DARK := Color(0.16, 0.14, 0.13)
## FEATS1 (HUNT1's known limit: "they graze in place; they do not flee"): a sheep the giant comes within
## SCARE_M + SCARE_PER_M x his height of runs off from him at RUN_MPS, bleating (the recorded amb.sheep, at most one
## bleat a flock every BLEAT_GAP_S), staying within ROAM_M of the flock's middle; once he is gone it wanders back home
## at WALK_MPS after CALM_S. The sheep "Eat a sheep" would take is ringed in gold while that is the prompt.
const SCARE_M := 6.0
const SCARE_PER_M := 0.7
const RUN_MPS := 4.5
const WALK_MPS := 0.6
const ROAM_M := 12.0
const CALM_S := 4.0
const BLEAT_GAP_S := 1.4
const BLEAT_CUE := "amb.sheep"
const RING := Color(1.0, 0.8, 0.3)
## POL2 (FEATS1's "the ring is small and hard to see"): the ring grows with the giant - RING_GROW of its size for each
## time the giant is taller than a stage-1 giant, at most RING_MAX times - so it reads from his camera at every size,
## and the meal itself wears a soft gold glow (a shell round its shapes seen as a gold rim, GLOW, gently pulsing) so the
## one he will eat stands out of the flock even when the ring takes in a neighbour.
const RING_GROW := 0.6
const RING_MAX := 3.5
const GLOW := Color(1.0, 0.74, 0.2, 0.6)
const GLOW_GROW_M := 0.12
## The glow shell, shared by every flock (one material: its pulse is the same everywhere).
static var _glow_mat: StandardMaterial3D = null

@export var kind := KIND_FLOCK
var _ready_at: Array = []     # per sheep / portion: the Sim tick it is back (0 = here)
var _parts: Array = []        # per sheep / portion: its Node3D
var _grounded := false
var _t := 0.0
var _home: Array = []         # FEATS1: per sheep, its grazing spot (local)
var _scared: Array = []       # FEATS1: per sheep, seconds since it last ran (INF = calm)
var _bleat_at := 0.0
var _ring: MeshInstance3D     # FEATS1: the gold ring under the sheep (or portion) E would take
var _glowing: Node3D = null   # POL2: the part whose shapes wear the glow now


func _init() -> void:
	priority = 70   # every other use of E near it wins (a board, a talker, a load)
	radius_m = 14.0


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(FarSleep.GROUP)
	var n := FLOCK_SIZE if kind == KIND_FLOCK else STORE_PORTIONS
	_ready_at.resize(n)
	_ready_at.fill(0)
	if interact_id == "":
		interact_id = "hunt1.food.%s.%d.%d" % [kind, int(global_position.x), int(global_position.z)]
	_build()


## Places the food of `level` (`level_id`): the fixed pastures and a store by each settlement's board. Idempotent.
static func place_all(level: Node, level_id: String) -> Array:
	var out: Array = []
	if level == null or not level.is_inside_tree():
		return out
	for n: Node in level.get_tree().get_nodes_in_group(GROUP):
		n.queue_free()
	var spots: Array = (SPOTS.get(level_id, []) as Array).duplicate()
	var idx := WorldIndex.for_level(level_id)
	for rec: Dictionary in SettlementRules.records():
		if str(rec.get("level", "")) != level_id or str(rec.get("board", "")) == "" or idx == null:
			continue
		var at := idx.position_of(str(rec.board))
		if at.is_finite():
			spots.append([at + STORE_OFFSET, KIND_STORE])
	for s: Array in spots:
		var f := FoodSource.new()
		f.kind = str(s[1])
		f.name = "Food_%s_%d" % [f.kind, out.size()]
		level.add_child(f)
		f.global_position = s[0]
		out.append(f)
	return out


func offered(player: GiantPlayer) -> bool:
	if NaturalAbilities.diet() != NaturalAbilities.DIET_FOOD or player == null or player.entity == null:
		return false
	var pools := player.entity.combatant.pools
	return pools.health < pools.health_max * 0.99 and left() > 0


func prompt_text(_player: GiantPlayer) -> String:
	return "Eat a sheep" if kind == KIND_FLOCK else "Eat from the stores"


func can_interact(player: GiantPlayer) -> bool:
	return offered(player) and player.grab != null and not player.grab.is_holding() \
		and (player.haul == null or not player.haul.is_carrying())


func blocked_reason(player: GiantPlayer) -> String:
	if player != null and player.grab != null and player.grab.is_holding():
		return "Your hand is full."
	if player != null and player.haul != null and player.haul.is_carrying():
		return "Your arms are full."
	return ""


## The sheep (or portions) here now.
func left() -> int:
	var n := 0
	for t: int in _ready_at:
		if t <= Sim.tick:
			n += 1
	return n


## E: the hand to the mouth (ability.eat_held, whose cooldown says "You are still full"), a sheep or a portion gone,
## his health back. True when he ate.
func interact(player: GiantPlayer) -> void:
	eat(player)


func eat(player: GiantPlayer) -> bool:
	if not can_interact(player):
		return false
	player.ensure_action(NaturalAbilities.EAT_ID)
	var v: int = player.controller.request(&"attack", {"action_id": NaturalAbilities.EAT_ID,
		"precheck": func() -> String: return ""})
	if v != CombatController.Verdict.ACCEPT:
		return false
	var i := _take_one(player.global_position)
	var pools := player.entity.combatant.pools
	player.entity.heal(HEAL_FRACTION * pools.health_max, NaturalAbilities.ACTION_ID)
	Events.hud_message.emit(meal_text(kind), "good")
	if i >= 0 and is_instance_valid(_parts[i]):
		(_parts[i] as Node3D).visible = false
	return true


static func meal_text(k: String) -> String:
	return "GULP! A whole sheep. You feel much better." if k == KIND_FLOCK \
		else "GULP! A side of mutton and a sack of bread. You feel much better."


func _take_one(from: Vector3) -> int:
	var best := target_index(from)   # FEATS1: the one ringed
	if best >= 0:
		_ready_at[best] = Sim.tick + int(REGROW_S * Sim.TICK_RATE)
	return best


func _physics_process(delta: float) -> void:
	_t += delta
	if not _grounded and Engine.get_physics_frames() % 15 == 0:
		_ground()
	for i in _parts.size():
		var p := _parts[i] as Node3D
		if not is_instance_valid(p):
			continue
		var back := int(_ready_at[i]) <= Sim.tick
		if back != p.visible:
			p.visible = back
		if kind == KIND_FLOCK and back:   # grazing: a slow turn and a nod
			p.rotation.y += sin(_t * 0.3 + i) * 0.002
			var head := p.get_child(1) as Node3D
			head.position.y = 0.55 + sin(_t * 1.3 + i * 1.7) * 0.12
	if kind == KIND_FLOCK:
		_flee(delta)
	_mark_target()


## PERF5: far from the giant a flock or a store sleeps (FarSleep): no _physics_process. A flock stays awake until
## every sheep is calm and home again; what was eaten comes back by the Sim's tick (_ready_at), so a store or a flock
## woken after a long while shows what has grown back on its first tick.
func far_sleep_hold() -> bool:
	for i in mini(_parts.size(), mini(_home.size(), _scared.size())):
		var s := _parts[i] as Node3D
		if not is_instance_valid(s) or not s.visible:
			continue
		var home: Vector3 = _home[i]
		if float(_scared[i]) <= CALM_S or Vector2(s.position.x - home.x, s.position.z - home.z).length() > 0.2:
			return true
	return false


func set_far_asleep(asleep: bool, slept_s: float) -> void:
	if asleep:
		set_physics_process(false)
		if _ring != null:
			_ring.visible = false
		_glow(null)
		return
	_t += slept_s
	set_physics_process(true)
	if not _grounded:
		_ground()


func _ground() -> void:
	var w := get_parent() as WorldRoot
	var y := NAN
	if w != null:
		y = w.height_at(global_position)
	else:
		var space := get_world_3d().direct_space_state if is_inside_tree() else null
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 300.0,
				global_position + Vector3.DOWN * 300.0)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				y = (hit.position as Vector3).y
	if not is_nan(y):
		global_position.y = y
		_grounded = true


# --------------------------------------------------------------------------- FEATS1: the flock's life

## The sheep near the giant run off from him (bleating), the others graze or wander home.
func _flee(delta: float) -> void:
	var p := GameSession.player() if is_inside_tree() else null
	var from := Vector3.INF
	var scare := 0.0
	if p != null and is_instance_valid(p) and p.is_inside_tree():
		from = to_local(p.global_position)
		scare = SCARE_M + SCARE_PER_M * float(p.profile.get("height_m", 3.66))
	var dt := minf(delta, 0.1)
	for i in mini(_parts.size(), _home.size()):
		var s := _parts[i] as Node3D
		if not is_instance_valid(s) or not s.visible:
			continue
		var at := Vector3(s.position.x, 0.0, s.position.z)
		var away := Vector3.ZERO
		if from.is_finite():
			away = at - Vector3(from.x, 0.0, from.z)
		var step := Vector3.ZERO
		if from.is_finite() and away.length() < scare:
			if float(_scared[i]) > 1.0 and _t >= _bleat_at:   # a fresh fright: a bleat
				_bleat_at = _t + BLEAT_GAP_S
				Audio.play(BLEAT_CUE, s.global_position, {"reason": "sheep"})
			_scared[i] = 0.0
			var dir := away.normalized() if away.length() > 0.01 else Vector3(cos(i), 0.0, sin(i))
			var next := at + dir * RUN_MPS * dt
			if next.length() > ROAM_M:   # the flock's edge: run along it instead
				var side := Vector3(-at.z, 0.0, at.x).normalized()
				if side.dot(dir) < 0.0:
					side = -side
				next = (at + side * RUN_MPS * dt).limit_length(ROAM_M)
			step = next - at
		else:
			_scared[i] = float(_scared[i]) + dt
			if float(_scared[i]) > CALM_S:
				var home: Vector3 = _home[i]
				var back := Vector3(home.x, 0.0, home.z) - at
				if back.length() > 0.2:
					step = back.normalized() * minf(WALK_MPS * dt, back.length())
		if step.length() > 0.0001:
			s.position += step
			s.rotation.y = atan2(-step.x, -step.z)   # the head (-z of its body) leads
			if Engine.get_physics_frames() % 6 == i % 6:
				_ground_sheep(s)


func _ground_sheep(s: Node3D) -> void:
	var w := get_parent() as WorldRoot
	if w == null:
		return
	var y := w.height_at(position + basis * Vector3(s.position.x, 0.0, s.position.z))
	if not is_nan(y):
		s.position.y = y - position.y


## The part (sheep or portion) eat() would take from `from` now (-1 when none is here).
func target_index(from: Vector3) -> int:
	var best := -1
	var best_d := INF
	for i in _ready_at.size():
		if int(_ready_at[i]) > Sim.tick or i >= _parts.size():
			continue
		var d: float = (_parts[i] as Node3D).global_position.distance_to(from)
		if d < best_d:
			best_d = d
			best = i
	return best


## The gold ring under the part E would take, while "Eat ..." is the giant's prompt here.
func _mark_target() -> void:
	var p := GameSession.player() if is_inside_tree() else null
	var i := -1
	if p != null and is_instance_valid(p) and p.interact != null and p.interact.current_candidate().get("node") == self:
		i = target_index(p.global_position)
	if i < 0:
		if _ring != null:
			_ring.visible = false
		_glow(null)
		return
	if _ring == null:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.72   # POL2: a broader band (FEATS1: 0.75 - 0.95)
		tm.outer_radius = 1.0
		tm.rings = 24
		tm.ring_segments = 6
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = RING
		# POL2: the meal is mostly at the giant's feet, behind his own body from his camera - the ring shows through
		# him (drawn last, over what stands in front), a little see-through so it stays gentle
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.85
		m.no_depth_test = true
		m.render_priority = 1
		_ring = MeshInstance3D.new()
		_ring.name = "TargetRing"
		_ring.mesh = tm
		_ring.material_override = m
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.scale = Vector3(1.0, 0.15, 1.0)
		add_child(_ring)
	var part := _parts[i] as Node3D
	_ring.visible = true
	var size := ring_size(p)
	_ring.position = Vector3(part.position.x, part.position.y + 0.1 * size, part.position.z)   # (above the grass)
	var k := (1.0 + 0.12 * sin(_t * TAU * 1.5)) * size
	_ring.scale = Vector3(k, 0.35 * size, k)
	_glow(part)
	if _glow_mat != null:
		_glow_mat.albedo_color.a = GLOW.a * (0.75 + 0.25 * sin(_t * TAU * 0.8))


## POL2: the ring's size for `p` (1 for a stage-1 giant, RING_GROW more for each time he is taller, at most RING_MAX).
static func ring_size(p: GiantPlayer) -> float:
	var h := float(p.profile.get("height_m", 3.6576)) if p != null else 3.6576
	return clampf(1.0 + RING_GROW * (h / 3.6576 - 1.0), 1.0, RING_MAX)


## POL2: the glow shell on `part`'s shapes (null: none), off the part that had it.
func _glow(part: Node3D) -> void:
	if part == _glowing:
		return
	if _glowing != null and is_instance_valid(_glowing):
		for mi: Node in _glowing.get_children():
			if mi is MeshInstance3D:
				(mi as MeshInstance3D).material_overlay = null
	_glowing = part
	if part == null:
		return
	if _glow_mat == null:
		_glow_mat = StandardMaterial3D.new()
		_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glow_mat.cull_mode = BaseMaterial3D.CULL_FRONT
		_glow_mat.grow = true
		_glow_mat.grow_amount = GLOW_GROW_M
		_glow_mat.albedo_color = GLOW
	for mi: Node in part.get_children():
		if mi is MeshInstance3D:
			(mi as MeshInstance3D).material_overlay = _glow_mat


## POL2: the part wearing the glow now (null: none; tests).
func glowing_part() -> Node3D:
	return _glowing if _glowing != null and is_instance_valid(_glowing) else null


## The part ringed now (-1 when none: tests).
func marked_index() -> int:
	if _ring == null or not _ring.visible:
		return -1
	for i in _parts.size():
		var part := _parts[i] as Node3D
		if Vector2(part.position.x - _ring.position.x, part.position.z - _ring.position.z).length() < 0.01:
			return i
	return -1


# --------------------------------------------------------------------------- the look (plain shapes)

func _build() -> void:
	var wool := _mat(WOOL)
	var dark := _mat(DARK)
	if kind == KIND_FLOCK:
		for i in FLOCK_SIZE:
			var a := TAU * float(i) / FLOCK_SIZE + 0.4 * sin(i * 2.3)
			var r := 3.0 + 2.5 * fmod(i * 0.618, 1.0)
			var s := Node3D.new()
			s.position = Vector3(cos(a) * r, 0.0, sin(a) * r)
			s.rotation.y = a * 1.7
			add_child(s)
			_mesh(s, _sphere(0.42), Vector3(0, 0.7, 0), Vector3(1.0, 0.8, 1.45), wool)   # body
			_mesh(s, _sphere(0.17), Vector3(0, 0.55, -0.68), Vector3(0.9, 1.0, 1.3), dark)   # head
			for leg: Vector3 in [Vector3(0.2, 0.22, 0.35), Vector3(-0.2, 0.22, 0.35), Vector3(0.2, 0.22, -0.35),
					Vector3(-0.2, 0.22, -0.35)]:
				_mesh(s, _box(Vector3(0.09, 0.44, 0.09)), leg, Vector3.ONE, dark)
			_parts.append(s)
			_home.append(s.position)
			_scared.append(INF)
	else:
		var sack := _mat(Color(0.66, 0.56, 0.4))
		var wood := _mat(Color(0.42, 0.29, 0.18))
		var meat := _mat(Color(0.62, 0.24, 0.2))
		for i in STORE_PORTIONS:
			var s := Node3D.new()
			s.position = Vector3((i - 1) * 1.6, 0.0, 0.0)
			add_child(s)
			match i:
				0:
					_mesh(s, _cyl(0.45, 1.0), Vector3(0, 0.5, 0), Vector3.ONE, wood)   # a barrel
				1:
					_mesh(s, _sphere(0.5), Vector3(0, 0.45, 0), Vector3(1.0, 0.9, 0.8), sack)   # sacks
					_mesh(s, _sphere(0.42), Vector3(0.3, 1.05, 0.1), Vector3(1.0, 0.9, 0.8), sack)
				_:
					_mesh(s, _box(Vector3(0.15, 1.8, 0.15)), Vector3(0, 0.9, 0), Vector3.ONE, wood)   # a rack
					_mesh(s, _sphere(0.32), Vector3(0, 1.1, 0.25), Vector3(0.8, 1.4, 0.6), meat)   # a side of meat
			_parts.append(s)


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m


static func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 10
	m.rings = 6
	return m


static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func _cyl(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r * 0.9
	m.height = h
	m.radial_segments = 10
	return m


static func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, scale: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.scale = scale
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
