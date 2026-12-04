class_name PlayerTrees
extends PlayerComponent
## W1 (the owner: "at the correct size be able to walk through and knock trees out of the way"): the `trees`
## component of GiantPlayer.COMPONENTS. A tree in the giant's way that is no taller than his stage's
## tree_fell_height_m (growth profiles: none at stages 1-3; 9.5 m at 4, 13.5 at 5, 17.5 at 6, 22 at 7 ... about nine
## tenths of his height - the broadleaves from stage 4-5, the smaller pines from 5, most of the Greywood's from 6-7,
## all of them from 7) is pushed over in his
## walking direction and does not stop him; a taller one stops him as before.
##
## Every tick he moves (PlayerMotor.update_movement, before move_and_slide) clear_way() asks the physics for the
## world-layer shapes his capsule sweeps this tick (one cylinder query; nothing below stage 4). A tree is a trunk: a
## CylinderShape3D no wider than TerrainChunk.TRUNK_MAX_D_M, in a chunk's trunk body (TerrainChunk.TRUNKS_GROUP: the
## world's forests) or a level's "Tree###" shape (the Valley). Its look is the scenery MultiMesh instances standing on
## that trunk (the "Scenery" node beside its body; a grid index per Scenery node, built once), its height their top.
## A tree he out-sizes is felled: its trunk shape is disabled (nothing collides with it again - the AI's navmesh still
## goes round where it stood, so nobody is stuck on a fallen trunk), its instances are hidden (the MultiMesh is made
## the level's own copy first, so a reloaded scene shows its trees again), and Events.tree_felled hands the fall to
## FallingTrees (presentation: a pooled tree that leans, cracks, falls, lies and sinks away). Deterministic: the
## simulation's position and velocity, the level's own shapes and buffers, keys sorted; no RNG.
##
## Not remembered: a chunk that streams out and back in, a reloaded level or a loaded save stands its trees again.

const TRUNK_MAX_R_M := TerrainChunk.TRUNK_MAX_D_M * 0.5
## Shapes a query may return (the ground, rocks and walls count too).
const QUERY_MAX := 24
## Below this flat speed (m/s) he leans on a tree without pushing it over.
const MIN_SPEED_MPS := 0.5
## The query reaches this far past his capsule (x k) and starts this high over his feet (x k).
const REACH_PAD_M := 0.35
const LIFT_M := 0.5
## A scenery instance standing within this of a trunk's axis (flat, or the trunk's radius if wider) is that tree's.
const MATCH_M := 0.6
const INDEX_CELL_M := 2.0
## How far a felled tree's fall turns from his heading toward "away from him" (the trunk is pushed off his flank).
const AWAY_WEIGHT := 0.6
## Caches are dropped when they grow past these.
const INFO_CAP := 1024
const INDEX_CAP := 48
const VISUAL_CAP := 16
## A hidden instance's transform.
const HIDDEN_SCALE := 0.0001
const HIDDEN_AT := Vector3(0.0, -10000.0, 0.0)

## Trees felled so far, and the last one ({"key", "height", "base", "dir", "tick"}).
var felled_count := 0
var last_felled: Dictionary = {}
## The trees he touched that were too tall to push over (tests, debug).
var blocked_count := 0
## The presentation of the falls (a FallingTrees under the giant).
var falling: FallingTrees = null

var _shape: CylinderShape3D
var _query: PhysicsShapeQueryParameters3D
var _info: Dictionary = {}       # CollisionShape3D instance id -> {} (not a tree) or the tree's info
var _indexes: Dictionary = {}    # Scenery node instance id -> {Vector2i cell: [[mmi, index, Transform3D], ...]}
var _owned: Dictionary = {}      # MultiMeshInstance3D instance id -> true (its MultiMesh is this level's copy)
var _visuals: Dictionary = {}    # tree key -> [[Mesh, Material, Transform3D (world)], ...] until FallingTrees takes it


func setup(p: GiantPlayer) -> void:
	super(p)
	_shape = CylinderShape3D.new()
	_query = PhysicsShapeQueryParameters3D.new()
	_query.shape = _shape
	_query.collision_mask = HitQueryAdapter.LAYER_WORLD
	_query.collide_with_areas = false
	_query.collide_with_bodies = true
	_query.exclude = [player.get_rid()]
	falling = FallingTrees.new()
	falling.name = "FallingTrees"
	falling.player = player
	player.add_child.call_deferred(falling)


## The tallest tree (m) this stage pushes over (0: none).
func fell_height() -> float:
	return float(player.profile.get("tree_fell_height_m", 0.0))


## PlayerMotor, before the tick's move: the trees his capsule sweeps this tick that he out-sizes go over.
func clear_way(dt: float) -> void:
	var limit := fell_height()
	if limit <= 0.0 or not player.is_inside_tree():
		return
	var v := Vector2(player.velocity.x, player.velocity.z)
	var speed := v.length()
	if speed < MIN_SPEED_MPS:
		return
	var dir := Vector3(v.x, 0.0, v.y) / speed
	var k := PlayerGrowth.body_scale_for(player.profile)
	var r := float(player.profile.get("capsule_radius_m", 0.85))
	_shape.radius = r + REACH_PAD_M * k
	_shape.height = maxf(2.0, float(player.profile.get("capsule_total_height_m", 3.6)) * 0.5)
	_query.transform = Transform3D(Basis(), player.global_position + dir * (speed * dt)
		+ Vector3.UP * (LIFT_M * k + _shape.height * 0.5))
	var hits := player.get_world_3d().direct_space_state.intersect_shape(_query, QUERY_MAX)
	if hits.is_empty():
		return
	var trees: Array = []
	var seen := {}
	for hit: Dictionary in hits:
		var body := hit.get("collider") as CollisionObject3D
		if body == null:
			continue
		var owner_id := body.shape_find_owner(int(hit.get("shape", 0)))
		var cs := body.shape_owner_get_owner(owner_id) as CollisionShape3D if owner_id >= 0 else null
		if cs == null or cs.disabled:
			continue
		var info := tree_info(cs)
		if not info.is_empty() and not seen.has(info.key):
			seen[info.key] = true
			trees.append(info)
	trees.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.key) < str(b.key))
	for info: Dictionary in trees:
		if float(info.height) <= limit + 1e-4:
			_fell(info, dir)
		else:
			blocked_count += 1


## The tree a trunk shape belongs to: {"key", "shape", "base" (its foot), "radius", "height", "parts" ([[mmi, index,
## Transform3D]])}, or {} for a shape that is not a tree's trunk. Cached per shape.
func tree_info(cs: CollisionShape3D) -> Dictionary:
	var id := cs.get_instance_id()
	if _info.has(id):
		var cached: Dictionary = _info[id]
		if cached.is_empty() or is_instance_valid(cached.shape):
			return cached
	if _info.size() >= INFO_CAP:
		_info.clear()
	var out := {}
	var cyl := cs.shape as CylinderShape3D
	var body := cs.get_parent()
	if cyl != null and cyl.radius <= TRUNK_MAX_R_M + 1e-4 and body != null \
			and (body.is_in_group(TerrainChunk.TRUNKS_GROUP) or String(cs.name).begins_with("Tree")):
		var base := cs.global_position - Vector3.UP * (cyl.height * 0.5)
		var parts := _parts_at(body, base, cyl.radius)
		var top := base.y + cyl.height
		for part: Array in parts:
			var mmi := part[0] as MultiMeshInstance3D
			var aabb: AABB = (part[2] as Transform3D) * mmi.multimesh.mesh.get_aabb() if mmi.multimesh.mesh != null else AABB()
			top = maxf(top, aabb.end.y)
		out = {"key": "%.1f:%.1f" % [base.x, base.z], "shape": cs, "base": base, "radius": cyl.radius,
			"height": top - base.y, "parts": parts}
	_info[id] = out
	return out


## Hands the look of a felled tree to FallingTrees once: [[Mesh, Material, Transform3D (world)], ...].
func take_visual(key: String) -> Array:
	var v: Array = _visuals.get(key, [])
	_visuals.erase(key)
	return v


func debug_info(out: Dictionary) -> void:
	if fell_height() > 0.0:
		out["trees"] = "fells <= %.1f m: %d felled, %d too tall" % [fell_height(), felled_count, blocked_count]


# --------------------------------------------------------------------------- felling

func _fell(info: Dictionary, heading: Vector3) -> void:
	var cs: CollisionShape3D = info.shape
	if not is_instance_valid(cs) or cs.disabled:
		return
	cs.disabled = true
	var base: Vector3 = info.base
	var away := Vector3(base.x - player.global_position.x, 0.0, base.z - player.global_position.z)
	var dir := heading + (away.normalized() * AWAY_WEIGHT if away.length_squared() > 1e-6 else Vector3.ZERO)
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 1e-6 else heading
	var look: Array = []
	for part: Array in info.parts:
		var mmi := part[0] as MultiMeshInstance3D
		if not is_instance_valid(mmi) or mmi.multimesh == null:
			continue
		_own(mmi)
		look.append([mmi.multimesh.mesh, mmi.material_override, part[2]])
		hide_instance(mmi.multimesh, int(part[1]))
	var key := str(info.key)
	if _visuals.size() >= VISUAL_CAP:
		_visuals.clear()
	_visuals[key] = look
	felled_count += 1
	last_felled = {"key": key, "height": float(info.height), "base": base, "dir": dir, "tick": Sim.tick}
	Events.tree_felled.emit(Sim.tick, player.entity.entity_id, key, base, dir, float(info.height))


## The level's own copy of a MultiMesh before an instance is hidden (a scene's MultiMesh is shared through its
## PackedScene: a reload would show the tree gone and its trunk back).
func _own(mmi: MultiMeshInstance3D) -> void:
	var id := mmi.get_instance_id()
	if _owned.has(id):
		return
	_owned[id] = true
	mmi.multimesh = mmi.multimesh.duplicate() as MultiMesh


# --------------------------------------------------------------------------- the scenery's index

## The scenery instances standing on the trunk at `base` (radius `r`): the Scenery node beside the trunk's body (its
## parent's, or its grandparent's ...), looked up in its grid index.
func _parts_at(body: Node, base: Vector3, r: float) -> Array:
	var n := body
	var scenery: Node = null
	for i in 4:
		n = n.get_parent()
		if n == null:
			break
		scenery = n.get_node_or_null("Scenery")
		if scenery != null:
			break
	var out: Array = []
	if scenery == null:
		return out
	var index := _index_of(scenery)
	var near := maxf(MATCH_M, r)
	var c := Vector2i(floori(base.x / INDEX_CELL_M), floori(base.z / INDEX_CELL_M))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for e: Array in index.get(c + Vector2i(dx, dz), []):
				var o: Vector3 = (e[2] as Transform3D).origin
				if Vector2(o.x - base.x, o.z - base.z).length() <= near and is_instance_valid(e[0]):
					out.append(e)
	return out


func _index_of(scenery: Node) -> Dictionary:
	var id := scenery.get_instance_id()
	if _indexes.has(id):
		return _indexes[id]
	if _indexes.size() >= INDEX_CAP:
		_indexes.clear()
	var index := {}
	for node in scenery.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := node as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
			continue
		var g := mmi.global_transform
		for i in mm.instance_count:
			var t := g * instance_transform(mm, i)
			var c := Vector2i(floori(t.origin.x / INDEX_CELL_M), floori(t.origin.z / INDEX_CELL_M))
			if not index.has(c):
				index[c] = []
			(index[c] as Array).append([mmi, i, t])
	_indexes[id] = index
	return index


## Hides instance `i` (scaled to nothing, far below) through the buffer, which every renderer keeps (the dummy
## renderer of headless runs ignores set_instance_transform).
static func hide_instance(mm: MultiMesh, i: int) -> void:
	var buf := mm.buffer
	var stride := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var b := i * stride
	if buf.size() < b + 12:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * HIDDEN_SCALE), HIDDEN_AT))
		return
	for j in 12:
		buf[b + j] = 0.0
	buf[b] = HIDDEN_SCALE
	buf[b + 5] = HIDDEN_SCALE
	buf[b + 10] = HIDDEN_SCALE
	buf[b + 3] = HIDDEN_AT.x
	buf[b + 7] = HIDDEN_AT.y
	buf[b + 11] = HIDDEN_AT.z
	mm.buffer = buf


## Instance `i`'s transform from the MultiMesh's buffer (12 floats a 3D instance, row-major, then its colour and
## custom data): the dummy renderer of headless runs answers get_instance_transform() with the identity.
static func instance_transform(mm: MultiMesh, i: int) -> Transform3D:
	var buf := mm.buffer
	var stride := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var b := i * stride
	if buf.size() < b + 12:
		return mm.get_instance_transform(i)
	return Transform3D(Vector3(buf[b], buf[b + 4], buf[b + 8]), Vector3(buf[b + 1], buf[b + 5], buf[b + 9]),
		Vector3(buf[b + 2], buf[b + 6], buf[b + 10]), Vector3(buf[b + 3], buf[b + 7], buf[b + 11]))
