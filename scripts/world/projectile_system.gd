class_name ProjectileSystem
extends Node
## Every projectile of the level in flight (plan §2.7.4, §3.3): Runic Bolt, Boulder Hurl (P07),
## arrows and mage bolts (P09). One per level, created lazily by instance() and parented to the
## level ("level_root" node, otherwise the current scene), so it is freed with the level and
## no projectile survives a reload. Group "projectile_system".
##
## Stepped by Sim in the POST_ACTORS phase (order 100): after every actor moved and before hit
## resolution, so its hits resolve on the same tick. Per projectile and tick: exact kinematics,
## the first world contact on the way (a sphere cast on WORLD | BREAKABLE) stops it, hurtboxes
## on the way are swept with HitQueryAdapter.sweep_sphere and queued through HitFactory with
## the impact point as attacker_position, from_projectile = true and pulse id = projectile id.
## A non-piercing projectile ends at its first hit; an impact with impact_radius_m > 0 adds a
## splash (a cylinder pulse, pulse id = id + SPLASH_PULSE_OFFSET, area_effect) built from the
## same action, so it keeps the action's category, tags and on-hit statuses. Projectiles end at
## the range (straight shots), after 5 s, below the world, or when their owner is freed.
##
## Presentation: pooled meshes per visual kind (bolt, boulder, arrow; thrown_body has none: P07
## moves the body itself). Events: projectile_spawned, projectile_impact; the splash also emits
## area_pulse. Local signals let later packages follow a projectile without editing this file
## (P07: a thrown body rides it).

signal projectile_moved(projectile: Projectile)
## reason: impact | range | timeout | fell | owner_gone | cleared
signal projectile_ended(projectile: Projectile, reason: String)

const GROUP := "projectile_system"
const HOOK_ORDER := 100
const SPLASH_PULSE_OFFSET := 1000000

## Projectile ids are unique for the whole run (never reused across levels).
static var _next_id := 1

var _active: Array[Projectile] = []
var _visuals: Dictionary = {}     ## projectile id -> MeshInstance3D
var _pool: Dictionary = {}        ## visual kind -> Array of hidden MeshInstance3D
var _materials: Dictionary = {}   ## visual kind -> Material


## The level's projectile system, created on first use. Its parent is the "level_root" node
## when there is one (LevelRoot, P10a), otherwise tree.current_scene (the sandbox's main
## scene), so it is freed with the level.
static func instance(tree: SceneTree) -> ProjectileSystem:
	var parent := parent_for(tree)
	for n in tree.get_nodes_in_group(GROUP):
		var s := n as ProjectileSystem
		if s != null and s.get_parent() == parent and _usable(s):
			return s
	var system := ProjectileSystem.new()
	system.name = "ProjectileSystem"
	if parent != null:
		parent.add_child(system)
	return system


## Where a new system goes: the first "level_root" node, else the current scene, else the root.
static func parent_for(tree: SceneTree) -> Node:
	var level := tree.get_first_node_in_group("level_root")
	if level != null and _usable(level):
		return level
	if tree.current_scene != null:
		return tree.current_scene
	return tree.root


## In the tree and not on its way out (neither it nor an ancestor is queued for deletion).
static func _usable(n: Node) -> bool:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree():
		return false
	var cur := n
	while cur != null:
		if cur.is_queued_for_deletion():
			return false
		cur = cur.get_parent()
	return true


func _enter_tree() -> void:
	add_to_group(GROUP)
	add_to_group("debug_info_providers")
	Sim.remove_hooks(self)
	Sim.add_hook(Sim.Hook.POST_ACTORS, self, _step, HOOK_ORDER)


func _exit_tree() -> void:
	Sim.remove_hooks(self)


## Launches one projectile of action `a` owned by `owner` from `origin` with `velocity`.
## `ctx` is the shooter's attack context (AttackRunner.context()); the projectile keeps a
## snapshot with its own registry and the outgoing multipliers frozen. Returns the id.
func spawn(owner: CombatEntity, a: ActionDef, origin: Vector3, velocity: Vector3, ctx: AttackContext) -> int:
	var spec := Projectile.spec_for(a)
	var p := Projectile.new()
	p.id = _next_id
	_next_id += 1
	p.owner = owner
	p.owner_id = owner.entity_id if owner != null else ""
	p.action = a
	p.position = origin
	p.velocity = velocity
	p.gravity = float(spec.gravity_mps2)
	p.radius = float(spec.radius_m)
	p.range_m = float(spec.range_m)
	p.visual = str(spec.visual)
	p.impact_radius = float(spec.impact_radius_m)
	p.impact_height = float(spec.impact_height_m)
	p.pierce = bool(spec.pierce)
	p.spawn_tick = Sim.tick
	var snap := ctx.snapshot() if ctx != null else AttackContext.new()
	if snap.entity == null:
		snap.entity = owner
	snap.registry = p.registry
	snap.from_projectile = true
	snap.projectile_id = p.id
	snap.area_effect = false
	if owner != null and owner.combatant != null:
		snap.outgoing_damage_mult = owner.combatant.outgoing_damage_mult()
		snap.outgoing_poise_mult = owner.combatant.outgoing_poise_mult()
	p.ctx = snap
	_p36_note_target(p)   # M8 gate (F12): a siege engine's shot may strike the prop it bombards
	_active.append(p)
	_show_visual(p)
	Events.projectile_spawned.emit(Sim.tick, p.id, p.owner_id, a.id if a != null else "",
		origin, velocity, p.visual)
	return p.id


func active_count() -> int:
	return _active.size()


## The projectiles in flight, in launch order (tests, debug).
func projectiles() -> Array[Projectile]:
	return _active.duplicate()


func get_projectile(projectile_id: int) -> Projectile:
	for p in _active:
		if p.id == projectile_id:
			return p
	return null


## Removes every projectile without impacts (tests, tools).
func clear() -> void:
	for p in _active.duplicate():
		_end(p, "cleared")
	_active.clear()


func debug_lines() -> PackedStringArray:
	return PackedStringArray(["Projectiles: %d in flight" % _active.size()])


# --------------------------------------------------------------------------- stepping

## Sim POST_ACTORS hook: every projectile in launch order, except the ones launched this tick
## (they start moving on the next one, whether or not the system already existed).
func _step(tick: int) -> void:
	if _active.is_empty():
		return
	for p in _active.duplicate():
		if p.ended or p.spawn_tick >= tick:
			continue
		if p.owner == null or not is_instance_valid(p.owner) or not p.owner.is_inside_tree():
			_end(p, "owner_gone")
			continue
		_advance(p, tick)
	_active = _active.filter(func(p: Projectile) -> bool: return not p.ended)


func _advance(p: Projectile, tick: int) -> void:
	var dt := Sim.DT
	var from := p.position
	var to := p.next_position(dt)
	var space := p.owner.get_viewport().find_world_3d().direct_space_state
	var contact := HitQueryAdapter.sphere_contact(space, from, to, p.radius)
	var stop := to if contact.is_empty() else (contact.position as Vector3)
	var lifted := _p36_lift_target(p)
	var cands := HitQueryAdapter.sweep_sphere(space, p.owner, from, stop, p.radius)
	_p36_drop_target(lifted)
	HitFactory.sort_candidates(cands)
	var first_substep := -1
	var impact := Vector3.INF
	var hit_id := ""
	for c: Dictionary in cands:
		if not p.pierce and first_substep >= 0 and int(c.substep) != first_substep:
			break
		var target: CombatEntity = c.entity
		if p.hit_entities.has(target.entity_id) or not target.is_alive():
			continue   # one hit per projectile and target; a corpse never stops a shot
		p.ctx.attacker_position = c.point
		p.ctx.area_effect = false
		if HitFactory.queue(p.ctx, p.action, [c], p.id, tick) > 0:
			p.hit_entities.append(target.entity_id)
			if first_substep < 0:
				first_substep = int(c.substep)
				impact = c.point
				hit_id = target.entity_id
	if impact != Vector3.INF and not p.pierce:
		_impact(p, impact, hit_id, tick)
		return
	if not contact.is_empty():
		_impact(p, stop, "", tick)
		return
	p.advance_to(to, dt)
	_move_visual(p)
	projectile_moved.emit(p)
	var why := p.expiry_reason()
	if why != "":
		_end(p, why)


## Splash (when the action has one), the impact event, then removal.
func _impact(p: Projectile, point: Vector3, hit_id: String, tick: int) -> void:
	p.position = point
	if p.impact_radius > 0.0:
		var space := p.owner.get_viewport().find_world_3d().direct_space_state
		var lifted := _p36_lift_target(p)
		var cands := HitQueryAdapter.cylinder_pulse(space, p.owner, point, p.impact_radius,
			p.impact_height, point)
		_p36_drop_target(lifted)
		var others: Array = []
		for c: Dictionary in cands:
			if not p.hit_entities.has((c.entity as CombatEntity).entity_id):
				others.append(c)
		p.ctx.attacker_position = point
		p.ctx.area_effect = true
		HitFactory.queue(p.ctx, p.action, others, p.id + SPLASH_PULSE_OFFSET, tick)
		Events.area_pulse.emit(tick, p.owner_id, p.action.id if p.action != null else "", point,
			p.impact_radius)
	Events.projectile_impact.emit(tick, p.id, point, hit_id)
	_end(p, "impact")


func _end(p: Projectile, reason: String) -> void:
	if p.ended:
		return
	p.ended = true
	_p36_targets.erase(p.id)
	_hide_visual(p)
	projectile_ended.emit(p, reason)


# --------------------------------------------------------------------------- visuals

func _show_visual(p: Projectile) -> void:
	if p.visual == "thrown_body" or not is_inside_tree():
		return
	var list: Array = _pool.get(p.visual, [])
	var mi: MeshInstance3D = list.pop_back() if not list.is_empty() else _make_visual(p.visual)
	_visuals[p.id] = mi
	mi.visible = true
	_move_visual(p)
	# H3: moved in the simulation's ticks, so drawn between them; a pooled mesh starts where it is put
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	MotionSmoothing.teleported(mi)


func _move_visual(p: Projectile) -> void:
	var mi: MeshInstance3D = _visuals.get(p.id)
	if mi == null or not mi.is_inside_tree():
		return
	var basis := Basis.from_scale(Vector3.ONE * p.radius)
	if p.velocity.length_squared() > 1e-6 and p.visual in ["bolt", "arrow"]:
		var dir := p.velocity.normalized()
		basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT) \
			* Basis.from_scale(Vector3(p.radius, p.radius, p.radius * (2.5 if p.visual == "bolt" else 1.0)))
	basis = _p31_visual_basis(p, basis)   # P31: the rune lance and the storm bolt fly along their path
	basis = _p32_visual_basis(p, basis)   # P32: the ballista bolt flies point first, the stone tumbles
	if p.visual == "tree_trunk":
		basis = Basis(Vector3.RIGHT, float(p.age_ticks) * 0.05) * Basis.from_scale(Vector3.ONE * p.radius)   # B3: it tumbles
	elif p.visual == "boulder":
		basis = Basis(Vector3(1.0, 0.0, 0.4).normalized(), float(p.age_ticks) * 0.04) * basis   # C1: a thrown rock tumbles
	elif p.visual == "ice_shard" and p.velocity.length_squared() > 1e-6:
		# D1: the Frostbound's serac flies point first, turning slowly about its length
		var dir := p.velocity.normalized()
		basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT) \
			* Basis(Vector3.BACK, float(p.age_ticks) * 0.03) * Basis.from_scale(Vector3.ONE * p.radius)
	mi.global_transform = Transform3D(basis, p.position)


func _hide_visual(p: Projectile) -> void:
	var mi: MeshInstance3D = _visuals.get(p.id)
	_visuals.erase(p.id)
	if mi == null or not is_instance_valid(mi):
		return
	mi.visible = false
	var list: Array = _pool.get(p.visual, [])
	list.append(mi)
	_pool[p.visual] = list


## C1: the thrown boulder's mesh - a low sphere (about 1.8 x 1.6 x 1.7 m at radius 1, the box it replaces) with its
## corners pushed in and out by their position (the same at every shared corner, so no crack), flat-shaded: a rock.
static func rock_mesh() -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 0.9
	sphere.height = 1.6
	sphere.radial_segments = 7
	sphere.rings = 4
	var st := SurfaceTool.new()
	st.create_from(sphere, 0)
	st.deindex()
	var arrays := st.commit_to_arrays()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var q := v[i].snappedf(0.001)
		var n := absf(sin(q.x * 12.9898 + q.y * 78.233 + q.z * 37.719) * 43758.5453)
		v[i] = q * Vector3(1.0, 1.0, 0.95) * (0.82 + 0.3 * (n - floorf(n)))
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.set_smooth_group(-1)   # (flat: each face its own normal)
	for p: Vector3 in v:
		out.add_vertex(p)
	out.generate_normals()
	return out.commit()


## D1: the serac the Frostbound tears from his back: a long faceted shard (5 faces, about 0.8 x 0.7 x 4 m at radius 1:
## pointing down -Z, the way Basis.looking_at aims), flat-shaded.
static func shard_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var ring: Array[Vector3] = []
	for k in 5:
		var a := TAU * float(k) / 5.0
		var r := 0.42 + 0.12 * float((k * 3) % 2)
		ring.append(Vector3(cos(a) * r, sin(a) * r * 0.85, 0.6))
	var tip := Vector3(0.05, 0.02, -3.2)
	var butt := Vector3(-0.04, 0.0, 1.1)
	for k in 5:
		var a := ring[k]
		var b := ring[(k + 1) % 5]
		for tri: Array in [[a, b, tip], [b, a, butt]]:
			for v: Vector3 in tri:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## A unit-sized mesh of one visual kind (scaled by the projectile radius when shown).
func _make_visual(kind: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	match kind:
		"boulder":
			mi.mesh = rock_mesh()   # (C1: a faceted rock, not a box - Mountain Hurl's is a house's size)
		"arrow":
			var shaft := BoxMesh.new()
			shaft.size = Vector3(0.25, 0.25, 3.0)
			mi.mesh = shaft
		"ice_shard":
			mi.mesh = shard_mesh()
		"tree_trunk":
			# B3: the Rootwarden's hurled dead tree (scaled by its radius: about 2 m thick, 11 m long), tumbling
			var trunk := CylinderMesh.new()
			trunk.top_radius = 0.28
			trunk.bottom_radius = 0.55
			trunk.height = 5.5
			trunk.radial_segments = 8
			trunk.rings = 1
			mi.mesh = trunk
		_:
			var ball := SphereMesh.new()
			ball.radius = 1.0
			ball.height = 2.0
			ball.radial_segments = 12
			ball.rings = 6
			mi.mesh = ball
	_p31_visual(mi, kind)   # P31: rune_lance, storm_bolt
	_p32_visual(mi, kind)   # P32: ballista_bolt, catapult_stone, engine (the engine itself rides it)
	mi.material_override = _material(kind)
	add_child(mi)
	return mi


func _material(kind: String) -> Material:
	if _materials.has(kind):
		return _materials[kind]
	var m := StandardMaterial3D.new()
	match kind:
		"boulder":
			m.albedo_color = Color(0.45, 0.42, 0.38)
		"arrow":
			m.albedo_color = Color(0.45, 0.32, 0.18)
		"tree_trunk":
			m.albedo_color = Color(0.40, 0.37, 0.33)
			m.roughness = 0.95
		"ice_shard":
			m.albedo_color = Color(0.66, 0.78, 0.86)
			m.roughness = 0.2
			m.emission_enabled = true
			m.emission = Color(0.10, 0.20, 0.30)
		_:
			m.albedo_color = Color(0.55, 0.85, 1.0)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.emission_enabled = true
			m.emission = Color(0.4, 0.75, 1.0)
	_materials[kind] = m
	return m


# --------------------------------------------------------------------------- package extensions
# Later packages add their members directly below their own anchor (plan §1.5): P07 thrown
# bodies riding a projectile (held_entity_id) and Boulder Hurl; P09 enemy volleys.

## @anchor P07
# --- thrown bodies (P07) -------------------------------------------------------------------------
# A throw (ability.throw_held, visual thrown_body) launches an ordinary projectile from the held
# body's centre; PlayerGrab then hands the body over with carry_body(). The projectile carries
# held_entity_id: every tick the body rides it (centred on it, tumbling head over heels), the
# body itself is never one of the throw's hits (it is listed in hit_entities, so neither the
# sweep nor the splash touches it), and the throw's hits on whatever it meets are ordinary
# HitFactory hits. When the projectile ends the body is released at a validated spot where it
# came down (EnemyActor.on_released "thrown", with fallbacks stepping back along the flight to
# the throw), and an impact also queues the landing hit on the body (pulse id + LANDING_PULSE_OFFSET).

## Pulse id offset of the landing hit on the thrown body (direct hits use the projectile id, the
## splash SPLASH_PULSE_OFFSET).
const LANDING_PULSE_OFFSET := 2000000
## How fast a flying body tumbles (degrees per second).
const THROWN_SPIN_DEG_S := 420.0
## Release fallbacks step back along the flight this far apart, this many times.
const LANDING_STEP_BACK_M := 0.5
const LANDING_STEPS_BACK := 6
## The projectile is at least this much wider than the body it carries.
const CARRY_RADIUS_MARGIN_M := 0.25

var _carried: Dictionary = {}   ## projectile id -> {"origin": Vector3, "holder": String}


## Makes projectile `projectile_id` carry the held body of entity `entity_id`, thrown by
## `holder_id` (EnemyActor.carry / on_released). The body is kept out of the projectile's own
## hits, and the projectile is at least as wide as the body. False when either is unknown.
func carry_body(projectile_id: int, entity_id: String, holder_id: String) -> bool:
	var p := get_projectile(projectile_id)
	var e := Sim.get_entity(entity_id)
	if p == null or p.ended or e == null or not is_instance_valid(e.actor) or not _carriable(e.actor):
		return false
	p.held_entity_id = entity_id
	if not p.hit_entities.has(entity_id):
		p.hit_entities.append(entity_id)
	p.radius = maxf(p.radius, EnemyActor.entity_radius(e) + CARRY_RADIUS_MARGIN_M)
	_carried[p.id] = {"origin": p.position, "holder": holder_id, "apex": p.position.y}
	if not projectile_moved.is_connected(_on_carried_moved):
		projectile_moved.connect(_on_carried_moved)
	if not projectile_ended.is_connected(_on_carried_ended):
		projectile_ended.connect(_on_carried_ended)
	_place_carried(p)
	return true


## How many projectiles carry a body now (tests, debug).
func carried_count() -> int:
	return _carried.size()


## Ends a projectile at once without an impact, hits or events beyond projectile_ended
## ("discarded"): a throw whose body slipped out of the hand before it left.
func discard(projectile_id: int) -> void:
	var p := get_projectile(projectile_id)
	if p != null:
		_end(p, "discarded")


func _on_carried_moved(p: Projectile) -> void:
	if p.held_entity_id != "":
		var info: Dictionary = _carried.get(p.id, {})
		if not info.is_empty():
			info["apex"] = maxf(float(info.get("apex", p.position.y)), p.position.y)   # H4: the flight's top
		_place_carried(p)


## The body rides the projectile: its centre on the projectile, facing along the flight and
## turning head over heels.
func _place_carried(p: Projectile) -> void:
	var actor := _carried_actor(p)
	if actor == null:
		return
	var spin := deg_to_rad(THROWN_SPIN_DEG_S) * p.age_ticks * Sim.DT
	var basis := Basis(Vector3.UP, _flight_yaw(p, actor)) * Basis(Vector3.RIGHT, -spin)
	actor.call("carry", p.position, basis, actor.call("body_centre_local"))


func _on_carried_ended(p: Projectile, reason: String) -> void:
	if p.held_entity_id == "":
		return
	var info: Dictionary = _carried.get(p.id, {})
	_carried.erase(p.id)
	var actor := _carried_actor(p)
	if actor == null:
		return
	var e: CombatEntity = actor.get("entity")
	var centre: Vector3 = actor.call("body_centre_local")
	var yaw := _flight_yaw(p, actor)
	actor.call("carry", p.position, Basis(Vector3.UP, yaw), centre)   # upright, facing along the flight
	actor.call("on_released", "thrown", _landing_fallbacks(p, info, actor.global_position, centre))
	if reason == "discarded":
		return
	if _fatal_fall(p, e, info, actor, centre, Sim.tick):   # H4: thrown high, it lands dead
		return
	if reason == "impact":
		_landing_hit(p, e, info, Sim.tick)


## The actor riding projectile `p` (an EnemyActor, or - W1 - a Civilian: any actor with the grab hooks), or null.
static func _carried_actor(p: Projectile) -> Node3D:
	var e := Sim.get_entity(p.held_entity_id)
	if e == null or not is_instance_valid(e.actor) or not _carriable(e.actor):
		return null
	return e.actor as Node3D


## W1: a thrown body is any actor with the grab hooks a carry and a landing use.
static func _carriable(actor: Object) -> bool:
	return actor is EnemyActor or (actor is Node3D and actor.has_method("carry") and actor.has_method("on_released") \
		and actor.has_method("body_centre_local") and actor.has_method("floor_below"))


static func _flight_yaw(p: Projectile, actor: Node3D) -> float:
	var flat := Vector3(p.velocity.x, 0.0, p.velocity.z)
	return TargetingRules.yaw_of(flat) if flat.length_squared() > 1e-6 else actor.rotation.y


## Release spots after the landing point: back along the flight, then where it was thrown from,
## then the thrower's own position (always outside the world's walls).
func _landing_fallbacks(p: Projectile, info: Dictionary, root: Vector3, centre: Vector3) -> Array:
	var out: Array = []
	var back := -Vector3(p.velocity.x, 0.0, p.velocity.z)
	if back.length_squared() > 1e-6:
		back = back.normalized()
		for i in range(1, LANDING_STEPS_BACK + 1):
			out.append(root + back * LANDING_STEP_BACK_M * i)
	if info.has("origin"):
		out.append((info.origin as Vector3) - centre)
	var holder := Sim.get_entity(str(info.get("holder", "")))
	if holder != null and is_instance_valid(holder.actor):
		out.append(holder.actor.global_position)
	return out


## The landing: the throw's own action hits the body it carried (an ordinary HitFactory hit with
## the projectile's frozen context), coming from where it was thrown, so any knockback carries
## it on along the flight.
func _landing_hit(p: Projectile, e: CombatEntity, info: Dictionary, tick: int) -> void:
	if not e.is_alive() or p.ctx == null or p.action == null or p.owner == null \
			or not is_instance_valid(p.owner):
		return
	p.ctx.attacker_position = info.get("origin", p.position)
	p.ctx.area_effect = false
	HitFactory.queue(p.ctx, p.action, [{"entity": e, "hurtbox": null, "point": e.anchor_position(),
		"substep": 0, "distance": 0.0, "weak_point": false}], p.id + LANDING_PULSE_OFFSET, tick)

## H4 (decision H4-4, FallRules): the fall of a thrown body - from the top of its flight (its middle's highest, less
## the middle's height over its feet) to its feet where it is set down - and, when that is a lethal fall for its height
## and the throw was the player's, the fatal landing: FallRules.fall_hit in place of the throw's landing hit. Returns
## whether it fell to its death. The last fall measured is kept for the tests and the debug panel.
var last_fall: Dictionary = {}


func _fatal_fall(p: Projectile, e: CombatEntity, info: Dictionary, actor: Node3D, centre: Vector3,
		tick: int) -> bool:
	if e == null or not e.is_alive():
		return false
	var apex_feet := float(info.get("apex", p.position.y)) - centre.y
	var ground: Vector3 = actor.call("floor_below", actor.global_position)   # (set down in the air, it drops onto that floor)
	var fall := apex_feet - (ground.y if ground != Vector3.INF else actor.global_position.y)
	var holder := Sim.get_entity(str(info.get("holder", "")))
	var why := FallRules.refusal(holder, e, fall)
	last_fall = {"id": e.entity_id, "fall_m": fall, "lethal_m": FallRules.lethal_fall_m(FallRules.height_of(e)),
		"refusal": why, "tick": tick}
	if why != "":
		return false
	var stage := p.ctx.growth_stage if p.ctx != null else 1
	Sim.queue_hit(FallRules.fall_hit(holder, e.entity_id, Sim.new_instance_id(), stage,
		info.get("origin", p.position), e.anchor_position()))
	return true

## @anchor P09


# --------------------------------------------------------------------------- package anchors (M6-M9)
# Written by P20 (plan M6-M9 §1.5): a package adds its code directly below its own anchor.

## @anchor P31
## P31 (plan M6-M9 §5.12): Rune Lance's long violet lance and Storm Call's falling lightning streak,
## unit meshes stretched along the flight path (scaled by the projectile radius when shown).
const P31_VISUALS := {
	"rune_lance": {"size": Vector3(1.2, 1.2, 10.0), "albedo": Color(0.72, 0.55, 1.0), "emission": Color(0.55, 0.35, 1.0)},
	"storm_bolt": {"size": Vector3(1.0, 1.0, 14.0), "albedo": Color(0.95, 0.97, 1.0), "emission": Color(0.75, 0.85, 1.0)},
}


## Gives a P31 visual kind its mesh and (once) its glowing material; other kinds are left as made.
func _p31_visual(mi: MeshInstance3D, kind: String) -> void:
	var spec: Dictionary = P31_VISUALS.get(kind, {})
	if spec.is_empty():
		return
	var box := BoxMesh.new()
	box.size = spec.size
	mi.mesh = box
	if not _materials.has(kind):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = spec.albedo
		m.emission_enabled = true
		m.emission = spec.emission
		_materials[kind] = m


## A P31 visual points along the projectile's velocity (the lance flies point first; the bolt falls
## as a streak); other kinds keep `basis`.
func _p31_visual_basis(p: Projectile, basis: Basis) -> Basis:
	if not P31_VISUALS.has(p.visual) or p.velocity.length_squared() < 1e-6:
		return basis
	var dir := p.velocity.normalized()
	return Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT) * Basis.from_scale(Vector3.ONE * p.radius)


## @anchor P32
# --- the siege engines' shots and a thrown engine (P32, plan M6-M9 §2.10, §3.16) -------------------
# Visuals: ballista_bolt (a long dark bolt with an iron head, flying point first), catapult_stone (a
# rough grey stone, tumbling) and engine (no mesh: the thrown engine itself rides the projectile).
# p32_carry_engine: a giant's throw of a seized engine (PlayerGrab) launches an ordinary projectile of
# visual "engine"; the engine rides it like a thrown body (P07's carry, here for a SiegeEngine): it is
# never one of the throw's own hits, the projectile is at least as wide as the engine, it tumbles slowly
# along the flight, and when the projectile ends the engine comes down there
# (SiegeEngine.p32_thrown_landed: set down and smashed by its thrower), with fallbacks back along the
# flight, to the throw's start and to the thrower.

const P32_VISUALS := {
	"ballista_bolt": {"size": Vector3(0.7, 0.7, 7.5), "albedo": Color(0.30, 0.22, 0.14)},
	"catapult_stone": {"size": Vector3(1.9, 1.6, 1.8), "albedo": Color(0.47, 0.45, 0.41)},
	# E1: a fetter-winch's barbed harpoon and Orrik's thrown chain-hook (blackened iron, flying point first)
	"fetter_harpoon": {"size": Vector3(0.9, 0.9, 12.0), "albedo": Color(0.17, 0.16, 0.15)},
	"chain_hook": {"size": Vector3(1.6, 1.6, 4.0), "albedo": Color(0.20, 0.19, 0.18)},
}
## E1: the visuals that fly point first along their velocity.
const P32_POINTED := ["ballista_bolt", "fetter_harpoon", "chain_hook"]
## A thrown engine tumbles this fast (degrees per second; slower than a thrown body).
const P32_ENGINE_SPIN_DEG_S := 160.0
## The projectile is at least this wide when it carries an engine.
const P32_ENGINE_RADIUS_M := 1.6

var _p32_engines: Dictionary = {}   ## projectile id -> {"engine": WeakRef, "origin": Vector3, "holder": String}


func _p32_visual(mi: MeshInstance3D, kind: String) -> void:
	if kind == SiegeRules.THROW_VISUAL:
		mi.mesh = null   # the engine itself rides the projectile
		return
	var spec: Dictionary = P32_VISUALS.get(kind, {})
	if spec.is_empty():
		return
	var box := BoxMesh.new()
	box.size = spec.size
	mi.mesh = box
	if not _materials.has(kind):
		var m := StandardMaterial3D.new()
		m.albedo_color = spec.albedo
		m.roughness = 0.9
		_materials[kind] = m


## The bolt points along its velocity; the stone turns over as it flies (scaled by the radius).
func _p32_visual_basis(p: Projectile, basis: Basis) -> Basis:
	if not P32_VISUALS.has(p.visual):
		return basis
	var scale := Basis.from_scale(Vector3.ONE * p.radius)
	if p.visual in P32_POINTED and p.velocity.length_squared() > 1e-6:
		var dir := p.velocity.normalized()
		return Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT) * scale
	return Basis(Vector3.RIGHT, float(p.age_ticks) * 0.07) * scale


## Makes projectile `projectile_id` carry the seized engine `engine` (a SiegeEngine), thrown by
## `holder_id`. False when either is unknown or the engine is not held.
func p32_carry_engine(projectile_id: int, engine: Node3D, holder_id: String) -> bool:
	var p := get_projectile(projectile_id)
	if p == null or p.ended or engine == null or not is_instance_valid(engine) or not engine.has_method("p32_thrown_landed"):
		return false
	var e: Variant = engine.get("entity")
	if e is CombatEntity and not p.hit_entities.has((e as CombatEntity).entity_id):
		p.hit_entities.append((e as CombatEntity).entity_id)
	p.radius = maxf(p.radius, P32_ENGINE_RADIUS_M)
	_p32_engines[p.id] = {"engine": weakref(engine), "origin": p.position, "holder": holder_id}
	if not projectile_moved.is_connected(_p32_on_moved):
		projectile_moved.connect(_p32_on_moved)
	if not projectile_ended.is_connected(_p32_on_ended):
		projectile_ended.connect(_p32_on_ended)
	_p32_place(p, engine)
	return true


## How many projectiles carry an engine now (tests, debug).
func p32_carried_engines() -> int:
	return _p32_engines.size()


func _p32_engine_of(p: Projectile) -> Node3D:
	var info: Dictionary = _p32_engines.get(p.id, {})
	var ref: WeakRef = info.get("engine")
	var engine := ref.get_ref() as Node3D if ref != null else null
	return engine if engine != null and is_instance_valid(engine) else null


func _p32_on_moved(p: Projectile) -> void:
	var engine := _p32_engine_of(p)
	if engine != null:
		_p32_place(p, engine)


## The engine rides the projectile: its body centre on it, facing along the flight, turning over.
func _p32_place(p: Projectile, engine: Node3D) -> void:
	var spin := deg_to_rad(P32_ENGINE_SPIN_DEG_S) * p.age_ticks * Sim.DT
	var basis := Basis(Vector3.UP, _flight_yaw(p, engine)) * Basis(Vector3.RIGHT, -spin)
	engine.call("carry", p.position, basis, engine.call("body_centre_local"))


func _p32_on_ended(p: Projectile, _reason: String) -> void:
	if not _p32_engines.has(p.id):
		return
	var info: Dictionary = _p32_engines[p.id]
	_p32_engines.erase(p.id)
	var engine := _p32_engine_of_info(info)
	if engine == null:
		return
	var holder := Sim.get_entity(str(info.get("holder", "")))
	var thrower: Node3D = holder.actor if holder != null and is_instance_valid(holder.actor) else null
	var fallbacks: Array = []
	var back := -Vector3(p.velocity.x, 0.0, p.velocity.z)
	if back.length_squared() > 1e-6:
		back = back.normalized()
		for i in range(1, LANDING_STEPS_BACK + 1):
			fallbacks.append(p.position + back * LANDING_STEP_BACK_M * 2.0 * i)
	fallbacks.append(info.get("origin", p.position))
	if thrower != null:
		fallbacks.append(thrower.global_position)
	engine.call("p32_thrown_landed", p.position, thrower, fallbacks)


static func _p32_engine_of_info(info: Dictionary) -> Node3D:
	var ref: WeakRef = info.get("engine")
	var engine := ref.get_ref() as Node3D if ref != null else null
	return engine if engine != null and is_instance_valid(engine) else null


# --- M8 gate (F12): a siege line's bombardment strikes the prop it aims at --------------------------------
# The team rule (CombatEntity.can_damage) lets an ENEMY's hits reach only the PLAYER team, and Skarn's
# longhouses are NEUTRAL props: a siege engine's shot at one (P36's bombardment) was dropped by the sweep
# and the splash alike, so the siege of Skarn could never burn it. At launch the owner's actor names the
# prop its shot is aimed at (SiegeEngine.p36_shot_target()); for this projectile's own hurtbox queries -
# the sweep and the splash, nothing else - that one entity counts as the PLAYER team (as AttackRunner's
# provider_target does for a raider's blow on a house), then is NEUTRAL again. No other neutral prop and
# no civilian can be struck by an enemy's shot, and the hit's resolution is unchanged (the engine is not
# the giant: no offence against the prop's faction).

var _p36_targets: Dictionary = {}   ## projectile id -> entity id of the NEUTRAL prop its owner aims at


func _p36_note_target(p: Projectile) -> void:
	if p.owner == null or not is_instance_valid(p.owner.actor) or not p.owner.actor.has_method("p36_shot_target"):
		return
	var t: Variant = p.owner.actor.call("p36_shot_target")
	if t is CombatEntity:
		_p36_targets[p.id] = (t as CombatEntity).entity_id


## The prop projectile `p` was aimed at, made hittable for its next query (returned so the caller puts it
## back with _p36_drop_target); null when it has none, or when that prop is no longer a living neutral.
func _p36_lift_target(p: Projectile) -> CombatEntity:
	var id := str(_p36_targets.get(p.id, ""))
	if id == "":
		return null
	var t := Sim.get_entity(id)
	if t == null or not t.is_alive() or t.team != CombatEntity.Team.NEUTRAL:
		return null
	t.team = CombatEntity.Team.PLAYER
	return t


func _p36_drop_target(t: CombatEntity) -> void:
	if t != null and is_instance_valid(t):
		t.team = CombatEntity.Team.NEUTRAL


## The entity id of the prop a projectile in flight was aimed at ("" = none; tests).
func p36_target_of(projectile_id: int) -> String:
	return str(_p36_targets.get(projectile_id, ""))

## @anchor P34
