class_name PlayerTrees
extends PlayerComponent
## W1 (the owner: "at the correct size be able to walk through and knock trees out of the way"): the `trees`
## component of GiantPlayer.COMPONENTS. A tree in the giant's way that is no taller than his stage's
## tree_fell_height_m (growth profiles: none at stages 1-3; 9.5 m at 4, 13.5 at 5, 17.5 at 6, 22 at 7 ... about nine
## tenths of his height - the broadleaves from stage 4-5, the smaller pines from 5, most of the Greywood's from 6-7,
## all of them from 7) is pushed over in his
## walking direction and does not stop him.
##
## The follow-up (the owner: "a reason to be a Giant", "not clunky"): a tree taller than that but no taller than the
## stage's tree_push_height_m (about 1.65 of his height: 18 m at stage 4, 24 at 5, 31 at 6, 39 at 7 ...) is shouldered
## over: it gives way too, but he slows while he leans into it - SHOVE_MULT of his speed for SHOVE_S, both by the
## effort (0 just over tree_fell_height_m, 1 at tree_push_height_m), the speed coming back over the shove's last
## part - and the fall's presentation leans it slowly under his shoulder before it goes. Only a tree taller than
## tree_push_height_m stops him. The share of the world's trees each stage walks over and shoulders over is in
## docs/systems/W1.md (the Greywood's pines stand 15-24 m: a stage-5 giant shoulders most of them).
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
##
## POL2 (FEATS1's known limit: "felled trees stay down until their chunk reloads"): a felled tree grows back
## (regrow_step, every REGROW_CHECK_TICKS) REGROW_S after it fell, once it is out of the camera's view and the giant is
## more than REGROW_AWAY_M from it: its instances back as they stood (grown up from nothing over GROW_S, unseen) and
## its trunk solid again. A Tree Toppler stone hastens the trees of its wood (hasten: they grow back when the stone is
## ready again, in view too - the wood stands again for the next try). The setting "Trees grow back" (REGROW_SETTING,
## on) keeps them down as before when off.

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
## A shouldered tree: his speed is lerp(SHOVE_MULT.x, SHOVE_MULT.y, effort) of what it was for lerp(SHOVE_S.x,
## SHOVE_S.y, effort) s (a sprint's shove is SPRINT_SHOVE of that long: he hits it harder), the last SHOVE_EASE of it
## easing back to his full speed.
const SHOVE_MULT := Vector2(0.62, 0.24)
const SHOVE_S := Vector2(0.45, 1.15)
const SPRINT_SHOVE := 0.7
const SHOVE_EASE := 0.45
const SPEED_SOURCE := &"trees"
## Caches are dropped when they grow past these.
const INFO_CAP := 1024
const INDEX_CAP := 48
const VISUAL_CAP := 16
## A hidden instance's scale (it stays where it stood: see hide_instance).
const HIDDEN_SCALE := 0.0001
## POL2: felled trees grow back this long after they fell, out of view and away from the giant (see above).
const REGROW_SETTING := "trees_regrow"
const REGROW_S := 90.0
const REGROW_CHECK_TICKS := 30
const REGROW_AWAY_M := 35.0
const GROW_S := 1.5
## POL2: the most felled trees remembered for regrowing (the oldest grow back first; past this the oldest is dropped
## and stays down until its chunk reloads, as before).
const REGROW_CAP := 256

## Trees felled so far, and the last one ({"key", "height", "base", "dir", "tick"}).
var felled_count := 0
var last_felled: Dictionary = {}
## The trees he touched that were too tall to push over (tests, debug).
var blocked_count := 0
## Of felled_count, the trees he shouldered over (taller than tree_fell_height_m).
var shoved_count := 0
## The presentation of the falls (a FallingTrees under the giant).
var falling: FallingTrees = null

var _shape: CylinderShape3D
var _query: PhysicsShapeQueryParameters3D
var _info: Dictionary = {}       # CollisionShape3D instance id -> {} (not a tree) or the tree's info
var _indexes: Dictionary = {}    # Scenery node instance id -> {Vector2i cell: [[mmi, index, Transform3D], ...]}
var _owned: Dictionary = {}      # MultiMeshInstance3D instance id -> true (its MultiMesh is this level's copy)
var _visuals: Dictionary = {}    # tree key -> [[Mesh, Material, Transform3D (world)], ...] until FallingTrees takes it
var _shove_ticks := 0            # ticks of the current shove left (0: none)
## POL2: felled trees waiting to grow back: {"key", "shape", "base", "radius", "due" (tick), "parts": [[mmi, index,
## local Transform3D]]}; and those growing now: {"parts", "t0" (tick)}.
var _felled: Array = []
var _growing: Array = []
## POL2: trees grown back (tests, debug).
var regrown_count := 0
var _shove_total := 1
var _shove_mult := 1.0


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


## The tallest tree (m) this stage shoulders over (never below fell_height()).
func push_height() -> float:
	return maxf(float(player.profile.get("tree_push_height_m", 0.0)), fell_height())


## How hard a tree `h` m tall is to push over at this stage: 0 (walked over, or just over tree_fell_height_m) .. 1 (at
## tree_push_height_m); -1 for a tree he walks over, 2 for one too tall.
func effort(h: float) -> float:
	var fell := fell_height()
	var push := push_height()
	if h <= fell + 1e-4:
		return -1.0
	if h > push + 1e-4:
		return 2.0
	return clampf((h - fell) / maxf(push - fell, 0.01), 0.0, 1.0)


## The shove's speed multiplier and length (s) for an effort 0..1.
static func shove_for(e: float, sprinting: bool) -> Vector2:
	return Vector2(lerpf(SHOVE_MULT.x, SHOVE_MULT.y, e), lerpf(SHOVE_S.x, SHOVE_S.y, e) * (SPRINT_SHOVE if sprinting else 1.0))


## How far into a shove he is leaning now (0 none .. 1 full; the rig leans him into it).
func shove_lean() -> float:
	if _shove_ticks <= 0:
		return 0.0
	var left := float(_shove_ticks) / float(maxi(_shove_total, 1))
	return clampf(left / SHOVE_EASE, 0.0, 1.0) * clampf((1.0 - _shove_mult) / (1.0 - SHOVE_MULT.y), 0.3, 1.0)


## True while he is leaning into a tree.
func shoving() -> bool:
	return _shove_ticks > 0


## PlayerMotor, before the tick's move: the trees his capsule sweeps this tick that he out-sizes go over.
func clear_way(dt: float) -> void:
	_shove_step()
	var limit := push_height()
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
		var e := effort(float(info.height))
		if e > 1.0:
			blocked_count += 1
			continue
		if e >= 0.0:
			_shove(e, dt)
		_fell(info, dir, e)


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
		out["trees"] = "fells <= %.1f m, shoulders <= %.1f m: %d felled (%d shouldered), %d too tall%s" % [fell_height(),
			push_height(), felled_count, shoved_count, blocked_count, " - shoving" if shoving() else ""]


# --------------------------------------------------------------------------- the shove

## He leans into a tree of effort `e`: his speed drops at once to the shove's share and stays there, easing back over
## its last SHOVE_EASE (a harder tree than one he is already shoving takes over).
func _shove(e: float, dt: float) -> void:
	var s := shove_for(e, player.sprinting)
	var ticks := maxi(1, roundi(s.y / maxf(dt, 1e-3)))
	if _shove_ticks > 0 and s.x >= _shove_mult:
		_shove_ticks = maxi(_shove_ticks, ticks)
		_shove_total = maxi(_shove_total, _shove_ticks)
		return
	_shove_mult = s.x
	_shove_ticks = ticks
	_shove_total = ticks
	shoved_count += 1
	# the jolt of meeting the trunk: this tick's step is already slowed
	player.move_velocity.x *= s.x
	player.move_velocity.z *= s.x
	player.velocity.x *= s.x
	player.velocity.z *= s.x
	_apply_mult()


func _shove_step() -> void:
	if _shove_ticks <= 0:
		return
	_shove_ticks -= 1
	_apply_mult()


## The motor's speed multiplier for the shove now (1 once it is over).
func _apply_mult() -> void:
	if player.motor == null:
		return
	if _shove_ticks <= 0:
		player.motor.set_speed_mult(SPEED_SOURCE, 1.0)
		return
	var left := float(_shove_ticks) / float(maxi(_shove_total, 1))
	var m := lerpf(1.0, _shove_mult, clampf(left / SHOVE_EASE, 0.0, 1.0))
	player.motor.set_speed_mult(SPEED_SOURCE, m)


# --------------------------------------------------------------------------- felling

func _fell(info: Dictionary, heading: Vector3, e: float) -> void:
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
	var stood: Array = []   # POL2: [mmi, index, local transform] to grow back
	for part: Array in info.parts:
		var mmi := part[0] as MultiMeshInstance3D
		if not is_instance_valid(mmi) or mmi.multimesh == null:
			continue
		_own(mmi)
		stood.append([mmi, int(part[1]), instance_transform(mmi.multimesh, int(part[1]))])
		# WORLD1: a far LOD (drawn only from afar) and a shadow-only twin go with the tree but do not fall with it
		if mmi.visibility_range_begin <= 0.0 and mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			look.append([mmi.multimesh.mesh, mmi.material_override, part[2]])
		hide_instance(mmi.multimesh, int(part[1]))
	var key := str(info.key)
	if _felled.size() >= REGROW_CAP:
		_felled.pop_front()
	_felled.append({"key": key, "shape": cs, "base": base, "radius": float(info.radius), "parts": stood,
		"due": Sim.tick + int(REGROW_S * Sim.TICK_RATE), "hastened": false})
	if _visuals.size() >= VISUAL_CAP:
		_visuals.clear()
	_visuals[key] = look
	felled_count += 1
	# effort: -1 walked over, 0..1 shouldered (FallingTrees leans it slowly under his shoulder for "shove_s" first)
	last_felled = {"key": key, "height": float(info.height), "base": base, "dir": dir, "tick": Sim.tick,
		"effort": e, "shove_s": shove_for(e, player.sprinting).y if e >= 0.0 else 0.0}
	Events.tree_felled.emit(Sim.tick, player.entity.entity_id, key, base, dir, float(info.height))


## POL2: the trees felled within `radius` m of `center` (flat) grow back `seconds` from now, in view or not (a Tree
## Toppler stone: its wood stands again when the stone is ready). Returns how many were hastened.
func hasten(center: Vector3, radius: float, seconds: float) -> int:
	var n := 0
	var due := Sim.tick + int(seconds * Sim.TICK_RATE)
	for f: Dictionary in _felled:
		var b: Vector3 = f.base
		if Vector2(b.x - center.x, b.z - center.z).length() <= radius:
			f.due = mini(int(f.due), due)
			f.hastened = true
			n += 1
	return n


## POL2: the felled trees waiting to grow back (tests, debug).
func felled_waiting() -> int:
	return _felled.size()


## POL2: every tick (PlayerMotor): the growing trees grown a step; every REGROW_CHECK_TICKS the felled trees that are
## due, out of view (or hastened) and clear of the giant start growing back, their trunks solid again.
func regrow_step() -> void:
	if not _growing.is_empty():
		_grow_step()
	if _felled.is_empty() or Sim.tick % REGROW_CHECK_TICKS != 0 or not player.is_inside_tree():
		return
	if not (not Settings.values.has(REGROW_SETTING) or bool(Settings.get_value(REGROW_SETTING))):
		return
	var cam := player.get_viewport().get_camera_3d() if player.get_viewport() != null else null
	var me := player.global_position
	var cap := float(player.profile.get("capsule_radius_m", 0.85))
	var keep: Array = []
	for f: Dictionary in _felled:
		if not is_instance_valid(f.shape):
			continue   # its chunk went: it stands again when the chunk comes back
		var cs := f.shape as CollisionShape3D
		var b: Vector3 = f.base
		var flat := Vector2(b.x - me.x, b.z - me.z).length()
		var clear := flat > float(f.radius) + cap + 1.0
		var unseen := flat > REGROW_AWAY_M and (cam == null or not cam.is_position_in_frustum(b + Vector3.UP * 2.0))
		if Sim.tick < int(f.due) or not clear or not (unseen or bool(f.hastened)):
			keep.append(f)
			continue
		cs.disabled = false
		_growing.append({"parts": f.parts, "t0": Sim.tick})
		_indexes.clear()   # (the scenery's index skipped it: built again on the next touch)
		regrown_count += 1
	_felled = keep


func _grow_step() -> void:
	var still: Array = []
	var writes := {}   # MultiMesh -> [[index, stood, k], ...]: each buffer read and written once a tick
	for g: Dictionary in _growing:
		var k := clampf(float(Sim.tick - int(g.t0)) / (GROW_S * Sim.TICK_RATE), 0.0, 1.0)
		var e := maxf(1.0 - pow(1.0 - k, 3.0), 0.02)   # eases out: it shoots up, then settles
		for part: Array in g.parts:
			if is_instance_valid(part[0]) and (part[0] as MultiMeshInstance3D).multimesh != null:
				var mm := (part[0] as MultiMeshInstance3D).multimesh
				if not writes.has(mm):
					writes[mm] = []
				(writes[mm] as Array).append([int(part[1]), part[2], e])
		if k < 1.0:
			still.append(g)
	_growing = still
	for mm: MultiMesh in writes:
		_set_instances(mm, writes[mm])


## Instances of `mm` as they stood ([[index, Transform3D before it fell, k], ...]), each scaled by k about its foot,
## through the buffer (read and written once).
static func _set_instances(mm: MultiMesh, list: Array) -> void:
	var buf := mm.buffer
	var stride := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	for w: Array in list:
		var i := int(w[0])
		var stood: Transform3D = w[1]
		var k := float(w[2])
		var t := Transform3D(stood.basis.scaled_local(Vector3.ONE * k) if k < 0.999 else stood.basis, stood.origin)
		var b := i * stride
		if buf.size() < b + 12:
			mm.set_instance_transform(i, t)
			continue
		buf[b] = t.basis.x.x
		buf[b + 1] = t.basis.y.x
		buf[b + 2] = t.basis.z.x
		buf[b + 3] = t.origin.x
		buf[b + 4] = t.basis.x.y
		buf[b + 5] = t.basis.y.y
		buf[b + 6] = t.basis.z.y
		buf[b + 7] = t.origin.y
		buf[b + 8] = t.basis.x.z
		buf[b + 9] = t.basis.y.z
		buf[b + 10] = t.basis.z.z
		buf[b + 11] = t.origin.z
	if not buf.is_empty():
		mm.buffer = buf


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
		var buf := mm.buffer   # (read once: each instance_transform() call copies the whole buffer)
		for i in mm.instance_count:
			var local := instance_transform(mm, i, buf)
			if local.basis.get_scale().length() < HIDDEN_SCALE * 10.0:
				continue   # felled already (hide_instance)
			var t := g * local
			var c := Vector2i(floori(t.origin.x / INDEX_CELL_M), floori(t.origin.z / INDEX_CELL_M))
			if not index.has(c):
				index[c] = []
			(index[c] as Array).append([mmi, i, t])
	_indexes[id] = index
	return index


## Hides instance `i` through the buffer, which every renderer keeps (the dummy renderer of headless runs ignores
## set_instance_transform): scaled to nothing where it stands. BUG2 (the owner: "I pushed over a tree and all other
## trees disappeared"): it used to be moved far below the world (y -10000). The renderer measures a MultiMesh's
## visibility range from the centre of its AABB, and that AABB then reached 10 km down - its centre some 5 km below
## the camera, past every scenery visibility_range_end - so every other tree of that MultiMesh (the chunk's or the
## Valley district's whole species, near cards, far hulls and shadow twins alike) was culled with it. Kept in place,
## the AABB stays where the trees are.
static func hide_instance(mm: MultiMesh, i: int) -> void:
	var buf := mm.buffer
	var stride := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var b := i * stride
	if buf.size() < b + 12:
		var at := mm.get_instance_transform(i).origin
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * HIDDEN_SCALE), at))
		return
	var o := Vector3(buf[b + 3], buf[b + 7], buf[b + 11])
	for j in 12:
		buf[b + j] = 0.0
	buf[b] = HIDDEN_SCALE
	buf[b + 5] = HIDDEN_SCALE
	buf[b + 10] = HIDDEN_SCALE
	buf[b + 3] = o.x
	buf[b + 7] = o.y
	buf[b + 11] = o.z
	mm.buffer = buf


## True when instance `i` is hidden (hide_instance: scaled to nothing).
static func instance_hidden(mm: MultiMesh, i: int) -> bool:
	return instance_transform(mm, i).basis.get_scale().length() < HIDDEN_SCALE * 10.0


## Instance `i`'s transform from the MultiMesh's buffer (12 floats a 3D instance, row-major, then its colour and
## custom data): the dummy renderer of headless runs answers get_instance_transform() with the identity.
## `buf`: the buffer read once by a caller that walks every instance (mm.buffer copies it each time).
static func instance_transform(mm: MultiMesh, i: int, buf := PackedFloat32Array()) -> Transform3D:
	if buf.is_empty():
		buf = mm.buffer
	var stride := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	var b := i * stride
	if buf.size() < b + 12:
		return mm.get_instance_transform(i)
	return Transform3D(Vector3(buf[b], buf[b + 4], buf[b + 8]), Vector3(buf[b + 1], buf[b + 5], buf[b + 9]),
		Vector3(buf[b + 2], buf[b + 6], buf[b + 10]), Vector3(buf[b + 3], buf[b + 7], buf[b + 11]))
