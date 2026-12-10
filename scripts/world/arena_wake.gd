class_name ArenaWake
extends RefCounted
## FIX1 (GUIDE1's left-over: "a boss fight's respawn is still the last checkpoint, not the arena's gate"): where a
## giant who fell in a boss or titan fight wakes - a safe point just outside the fight's ground, on the side he came
## from, instead of the last checkpoint far away.
##
## The point is found at the moment he falls (GameSession._on_entity_died), while the arena and the ground round it
## are loaded, and used by the death's reload (GameSession.on_level_ready) only when it is nearer the fight than the
## checkpoint is. The entrance:
##   * a gated arena (its ArenaGate: the Ogre King's ring, the gated enclosures): the gate, stepped outward;
##   * else the edge of the fight's ground along the way home (the checkpoint's direction): a titan's territory
##     (TitanTerritory.territory_m: out of his sight, so he does not wake at once), an enclosure's floor rectangle,
##     or the ring (inner_radius_m) - plus OUTSIDE_M.
## A candidate is kept only when the world's ground is under it (a straight ray down from well above hits LAYER_WORLD
## first - not a size gate's wall, a blocker or a breakable), the ground is walkable (normal.y >= MIN_UP), his capsule
## fits there, and no living enemy other than the fight's own boss stands within ENEMY_CLEAR_M. A few headings either
## side of the way home and a few steps farther out are tried; none fits -> {} (the checkpoint, as before).
## Settings: Advanced > Saving, "After a boss beats you, wake by the fight" (`boss_respawn_near`, on).

const SETTING := "boss_respawn_near"
## How far beyond the fight's edge (m) the point lies, and how much farther each retry steps.
const OUTSIDE_M := 18.0
const STEP_M := 10.0
const STEPS := 3
## The headings tried either side of the way home (degrees).
const HEADINGS_DEG := [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0]
## A gated arena: how far outward of its gate.
const GATE_OUT_M := 14.0
## The ground must be at least this flat (the floor's normal.y); the ray starts this far above and below.
const MIN_UP := 0.72
const RAY_UP_M := 120.0
const RAY_DOWN_M := 200.0
## No living enemy but the boss within this of the point.
const ENEMY_CLEAR_M := 40.0
## The point must save at least this much of the way (m) against the checkpoint.
const MIN_GAIN_M := 25.0
## The layers a down ray must meet the world before: size gates (7-13), blockers (6), breakables (5).
const RAY_MASK := 1 | (1 << 4) | (1 << 5) | (1 << 6) | (1 << 7) | (1 << 8) | (1 << 9) | (1 << 10) | (1 << 11) | (1 << 12)
const MESSAGE := "You wake near the fight. Try again!"


static func enabled() -> bool:
	return not Settings.values.has(SETTING) or bool(Settings.get_value(SETTING))


## The engaged BossArena whose fight `boss_id` is (null when none).
static func arena_of(tree: SceneTree, boss_id: String) -> BossArena:
	if tree == null or boss_id == "":
		return null
	for n in tree.get_nodes_in_group(BossArena.GROUP):
		var a := n as BossArena
		if a != null and a.is_inside_tree() and a.boss_id == boss_id:
			return a
	return null


## The wake point for a giant `player` who fell fighting in `arena`, whose checkpoint wakes him at `home`:
## {"transform": Transform3D (facing the fight), "boss_id", "distance" (to the fight's centre)} or {}.
static func spot(arena: BossArena, player: GiantPlayer, home: Vector3) -> Dictionary:
	if arena == null or player == null or not arena.is_inside_tree() or not player.is_inside_tree():
		return {}
	var centre := arena.global_position
	var home_d := _flat(home - centre).length() if home.is_finite() else INF
	var way := _flat(home - centre) if home.is_finite() else _flat(player.global_position - centre)
	if way.length() < 1.0:
		way = Vector2(0, 1)
	way = way.normalized()
	var radius := capsule_radius(player)
	var space := arena.get_world_3d().direct_space_state
	var candidates: Array = []
	if arena.gate != null and arena.gate.is_inside_tree():
		var g := arena.gate.global_position
		var out := _flat(g - centre)
		out = out.normalized() if out.length() > 0.5 else way
		for k in STEPS:
			var d := GATE_OUT_M + radius * 2.0 + STEP_M * k
			candidates.append(Vector2(g.x, g.z) + out * d)
	for deg: float in HEADINGS_DEG:
		var dir := way.rotated(deg_to_rad(deg))
		var edge := edge_m(arena, dir)
		for k in STEPS:
			var d := edge + OUTSIDE_M + radius * 2.0 + STEP_M * k
			candidates.append(Vector2(centre.x, centre.z) + dir * d)
	for c: Vector2 in candidates:
		var dist := (c - Vector2(centre.x, centre.z)).length()
		if dist + MIN_GAIN_M > home_d:
			continue   # the checkpoint is as near the fight: no gain
		var ground := ground_at(space, c, centre.y)
		if ground.is_empty():
			continue
		var at: Vector3 = ground.position
		if not fits(space, at, player) or not clear_of_enemies(arena, at):
			continue
		var face := Vector2(centre.x - at.x, centre.z - at.z)
		var yaw := atan2(-face.x, -face.y)   # the giant's forward is -Z
		return {"transform": Transform3D(Basis(Vector3.UP, yaw), at), "boss_id": arena.boss_id, "distance": dist}
	return {}


## How far from the fight's centre its ground ends along `dir` (a unit x/z vector): a titan's sight
## (territory_m), an enclosure's floor rectangle, else the ring.
static func edge_m(arena: BossArena, dir: Vector2) -> float:
	if arena is TitanTerritory:
		return maxf((arena as TitanTerritory).territory_m, arena.inner_radius_m)
	var r := arena.floor_rect
	if r.size.x > 0.0 and r.size.y > 0.0:
		# the ray from the arena's origin (local x/z; the node's own yaw turns it) out of the rectangle
		var basis := arena.global_transform.basis if arena.is_inside_tree() else arena.transform.basis
		var local := Vector3(dir.x, 0.0, dir.y) * basis
		var l := Vector2(local.x, local.z).normalized()
		var best := INF
		for axis in 2:
			var v := l[axis]
			if absf(v) < 1e-4:
				continue
			var bound := r.end[axis] if v > 0.0 else r.position[axis]
			var t := bound / v
			if t > 0.0:
				best = minf(best, t)
		if is_finite(best):
			return best
	return arena.inner_radius_m


## The world's ground under (x, z) ({"position", "normal"}), or {} when the first thing a straight ray down meets is
## not the world, or the ground there is too steep.
static func ground_at(space: PhysicsDirectSpaceState3D, xz: Vector2, near_y: float) -> Dictionary:
	if space == null:
		return {}
	var q := PhysicsRayQueryParameters3D.create(Vector3(xz.x, near_y + RAY_UP_M, xz.y),
		Vector3(xz.x, near_y - RAY_DOWN_M, xz.y), RAY_MASK)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return {}
	var body := hit.get("collider") as CollisionObject3D
	if body == null or (body.collision_layer & HitQueryAdapter.LAYER_WORLD) == 0:
		return {}
	var n: Vector3 = hit.normal
	if n.y < MIN_UP:
		return {}
	return {"position": hit.position, "normal": n}


## True when the giant's capsule stands free at `at` (nothing of the world, a blocker or a size gate inside it).
static func fits(space: PhysicsDirectSpaceState3D, at: Vector3, player: GiantPlayer) -> bool:
	var shape := player.body_shape.shape if player.body_shape != null else null
	if shape == null:
		return true
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	var lift := player.body_shape.position + Vector3(0, 0.4, 0)
	params.transform = Transform3D(Basis(), at + lift)
	params.collision_mask = RAY_MASK
	return space.intersect_shape(params, 1).is_empty()


## True when no living enemy but the fight's boss stands within ENEMY_CLEAR_M of `at`.
static func clear_of_enemies(arena: BossArena, at: Vector3) -> bool:
	for n in arena.get_tree().get_nodes_in_group("enemies"):
		var enemy := n as Node3D
		if enemy == null or not enemy.is_inside_tree():
			continue
		if str(enemy.get("entity_id")) == arena.boss_id:
			continue
		var e: Variant = enemy.get("entity")
		if e is CombatEntity and not (e as CombatEntity).is_alive():
			continue
		if _flat(enemy.global_position - at).length() <= ENEMY_CLEAR_M:
			return false
	return true


static func capsule_radius(player: GiantPlayer) -> float:
	var c := player.body_shape.shape as CapsuleShape3D if player.body_shape != null else null
	return c.radius if c != null else 0.85


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
