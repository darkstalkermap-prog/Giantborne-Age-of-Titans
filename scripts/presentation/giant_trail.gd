class_name GiantTrail
extends Node3D
## W1 (the owner: "foot prints starting at stage 3 as a giant walks", "water making waves if a giant walks through
## water proportionate to depth"): what the giant's feet leave behind. Presentation only - nothing in the simulation
## reads it, it never touches the gameplay RNG, and it costs two draw calls at most (one MultiMesh each, empty ones
## hidden).
##
## Footprints (giant_footprint.gdshader): on every footfall of his rig (ActorRig.footfall: the walk cycle's heel
## strikes, which the skinned clips are timed to) from stage PRINT_MIN_STAGE, a print of the foot that came down -
## the one further forward, from the skeleton's foot bones (else the sides alternate) - laid on the ground under it
## (a ray on the world layer: its height and slope), turned with his facing and a little toe-out, FOOT_LENGTH of his
## height long and deeper by stage; on soft and wet ground only (Audio.surface_at: not on the hard ground of
## stone, roads and floors; not in water - there the foot makes a ring). A bare foot shows its toes, a shod one a
## sole (the wardrobe's feet slot). PRINT_CAP prints in a ring buffer: they press in, last PRINT_LIFE_S and fade.
##
## Wading (wade_ripple.gdshader): while a leg stands in water (the world's water_at, the storm's pools, a level's
## Water_* planes), rings spread from it across the surface: standing still, slow gentle rings; walking, a ring every
## few tenths of a metre of the leg's travel, which overlap into a wake, wider and stronger the deeper he stands
## (ankle-deep small, thigh-deep a strong wake) and the faster he goes; with a bow ring ahead of each leg once he is
## knee-deep and moving, and always a collar of short white rings close round each leg where it breaks the surface. A footfall in water sends a wider ring, and a sprint's or a deep one throws spray (a pooled
## burst). RIPPLE_CAP rings in a ring buffer, each dying away by its own life.
## The follow-up (ankle-deep rings were faint, by a bank and in bright light most): every footfall in water also
## slaps down a splat of churned white water round the foot (a ring of kind 1) and, while the water is shallower
## than CROWN_SHARE, throws a crown of drops up and out round it (a pooled burst of drop.png, its height by his
## size and speed); the rings' crests are never thinner than CREST_MIN of his height and are framed by dark bands,
## and the shallow rings are stronger than they were - still weaker, smaller and shorter-lived than knee- and
## thigh-deep wading's, which keep their bow waves and spray.
##
## Textures (assets/w1/, drawn by tools/textures/build_w1_textures.py): the prints' height maps and the grounds'
## grain - a print takes the look of its ground (ground_kind: grass, bare earth, mud, snow, sand) - the rings' foam
## and the spray's drops. Sounds (bank_world_w1): from stage RUMBLE_MIN_STAGE a dry footfall rumbles, louder each
## stage; a footfall in water splashes, sloshes or surges by its depth, louder the faster he goes.

const PRINT_SHADER := "res://assets/shaders/giant_footprint.gdshader"
const RIPPLE_SHADER := "res://assets/shaders/wade_ripple.gdshader"
## The textures (tools/textures/build_w1_textures.py): the prints' height maps, the grounds' grain, the foam, the spray.
const TEX_DIR := "res://assets/w1/"
## The ground a print is pressed into (the shader's palette and grain): GRASS by default, SOIL on a bare slope,
## MUD on wet ground, SNOW in a frost band's snow, SAND on a shore.
enum Ground { GRASS, SOIL, MUD, SNOW, SAND }
## A shore: water within this share of his height (plus SHORE_M) of the print.
const SHORE_SHARE := 0.35
const SHORE_M := 4.0
## Snow lies past the middle of a frost band (ChunkStreamer.frost_z) from this height (m) up, as frost_ground draws it.
const SNOW_FROM_M := 240.0
## A slope steeper than this (its normal's y) shows bare earth, not grass.
const SOIL_SLOPE := 0.9
const PRINT_CAP := 48
const RIPPLE_CAP := 160
const SPLASH_POOL := 4
const PRINT_MIN_STAGE := 3
const PRINT_LIFE_S := 40.0
## The print's length (of his height) and the quad's width (of its length: the foot is 0.38 as wide as long).
const FOOT_LENGTH := 0.155
const QUAD_WIDTH := 0.46
const TOE_OUT_DEG := 6.0
const PRINT_SURFACES := ["soft", "wet"]
## Water shallower than this (m) leaves no ring (a puddle, a wet bank).
const MIN_WADE_M := 0.05
## From this stage a dry footfall also rumbles (sfx.w1.rumble, louder and lower each stage).
const RUMBLE_MIN_STAGE := 5
## A footfall in water sounds by the depth as a share of half his height: a splash below SPLASH_SHARE, a slosh below
## SLOSH_SHARE, a surge above (sfx.w1.water.*), louder the faster he goes.
const SPLASH_SHARE := 0.15
const SLOSH_SHARE := 0.35
const FOAM := Color(0.86, 0.9, 0.9)
## A footfall in water shallower than this share of half his height throws a crown of drops.
const CROWN_SHARE := 0.28
const CROWN_POOL := 4
## The rings' crests are never thinner than this share of his height (the shader's crest_min_m).
const CREST_MIN := 0.01
## A ring's kind (the shader's INSTANCE_CUSTOM.a whole part).
const RING := 0
const SPLAT := 1

var player: GiantPlayer = null
## Counters (tests, the stills, the debug panel).
var prints_made := 0
var prints_skipped := 0
var rings_made := 0
## The collar's short rings round the legs (not in rings_made).
var collars_made := 0
var splashes := 0
## Crowns of drops thrown by shallow footfalls, and splats laid (not in rings_made).
var crowns := 0
var splats := 0
## The last print laid: {"at", "side", "yaw", "length", "surface"}.
var last_print: Dictionary = {}
## The last ring spread: {"at", "radius", "life", "strength"}.
var last_ring: Dictionary = {}
## The node whose water_at and Water_* planes count (tests); null: the loaded level (Audio.level_node).
var level_override: Node = null
## The water under each leg the last frame (m; 0 dry): [left, right].
var leg_depth := [0.0, 0.0]
## The water cue the last footfall in water asked for ("" none yet; tests).
var last_water_cue := ""

var prints: MultiMeshInstance3D = null
var ripples: MultiMeshInstance3D = null
var _print_mat: ShaderMaterial = null
var _ripple_mat: ShaderMaterial = null
var _now := 0.0
var _print_next := 0
var _ripple_next := 0
var _side := 1
var _pending: Array = []
var _leg_timer := [0.0, 0.0]
var _collar_timer := [0.0, 0.0]
var _rand := 12345
var _splash: Array = []
var _splash_next := 0
var _crown: Array = []
var _crown_next := 0
var _water_level_id := 0
var _water_planes: Array = []   # [Rect2, surface y]
var _feet_bones := Vector2i(-1, -1)
var _feet_skeleton_id := 0
# The clock time (on `_now`) the last live print and ring die at: past it every instance has faded to nothing, so the
# MultiMesh is hidden rather than drawn (and shaded) at alpha 0.
var _print_live_until := 0.0
var _ring_live_until := 0.0
var _level_frame := -1
var _level_cached_id := 0
# The crest width last sent to the ring shader (NaN none yet).
var _crest_min_sent := NAN


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_print_mat = ShaderMaterial.new()
	_print_mat.shader = load(PRINT_SHADER) as Shader
	_print_mat.set_shader_parameter(&"life", PRINT_LIFE_S)
	_print_mat.set_shader_parameter(&"print_bare", load(TEX_DIR + "print_bare.png"))
	_print_mat.set_shader_parameter(&"print_shod", load(TEX_DIR + "print_shod.png"))
	_print_mat.set_shader_parameter(&"grain_tex", load(TEX_DIR + "ground_grain.png"))
	_print_mat.render_priority = -1
	prints = _multimesh("Footprints", PRINT_CAP, _print_mat)
	_ripple_mat = ShaderMaterial.new()
	_ripple_mat.shader = load(RIPPLE_SHADER) as Shader
	_ripple_mat.render_priority = 2   # after the water's own transparent surface, which would veil it
	_ripple_mat.set_shader_parameter(&"foam_tex", load(TEX_DIR + "foam.png"))
	ripples = _multimesh("Ripples", RIPPLE_CAP, _ripple_mat)
	for i in SPLASH_POOL:
		var p := _make_splash()
		add_child(p)
		_splash.append(p)
	for i in CROWN_POOL:
		var c := _make_crown()
		add_child(c)
		_crown.append(c)
	if player != null and player.rig != null and player.rig.has_signal(&"footfall"):
		player.rig.footfall.connect(_on_footfall)


func _multimesh(node_name: String, cap: int, mat: Material) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	mm.mesh = quad
	mm.instance_count = cap
	mm.visible_instance_count = 0
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-5000, -1000, -5000), Vector3(10000, 3000, 10000))
	mmi.visible = false
	add_child(mmi)
	return mmi


## The clock the prints' and rings' births are on (s).
func now() -> float:
	return _now


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_now += delta
	_print_mat.set_shader_parameter(&"now", _now)
	_ripple_mat.set_shader_parameter(&"now", _now)
	var crest := CREST_MIN * height()
	if crest != _crest_min_sent:
		_crest_min_sent = crest
		_ripple_mat.set_shader_parameter(&"crest_min_m", crest)
	_wade(delta)
	prints.visible = _now < _print_live_until
	ripples.visible = _now < _ring_live_until


func _physics_process(_delta: float) -> void:
	if _pending.is_empty():
		return
	for f: Array in _pending:
		_footfall_at(int(f[0]), f[1] as Vector3)
	_pending.clear()


# --------------------------------------------------------------------------- footfalls

func _on_footfall() -> void:
	if player == null or not player.is_inside_tree():
		return
	var feet := feet_positions()
	var fwd := forward()
	var side := _side
	var posed := false
	if not feet.is_empty():
		# the foot that came down is the one ahead (when the clip has the feet apart; else the sides alternate)
		var ahead := (feet[1] as Vector3).dot(fwd) - (feet[0] as Vector3).dot(fwd)
		if absf(ahead) > 0.04 * height():
			side = 1 if ahead > 0.0 else -1
			posed = true
	_side = -side
	var foot: Vector3 = (feet[1] if side > 0 else feet[0]) if posed else \
		player.global_position + right() * side * 0.1 * height() + fwd * 0.14 * height()
	_pending.append([side, foot])


## The left and right ankles in the world ([] without a skinned skeleton).
func feet_positions() -> Array:
	var sk: Skeleton3D = player.rig.call("skeleton") if player.rig != null and player.rig.has_method("skeleton") else null
	if sk == null or not sk.is_inside_tree():
		return []
	if sk.get_instance_id() != _feet_skeleton_id:
		_feet_skeleton_id = sk.get_instance_id()
		_feet_bones = Vector2i(sk.find_bone("foot_l"), sk.find_bone("foot_r"))
	if _feet_bones.x < 0 or _feet_bones.y < 0:
		return []
	var g := sk.global_transform
	return [g * sk.get_bone_global_pose(_feet_bones.x).origin, g * sk.get_bone_global_pose(_feet_bones.y).origin]


func height() -> float:
	return float(player.profile.get("height_m", 3.6576))


func forward() -> Vector3:
	return Basis(Vector3.UP, player.rotation.y) * Vector3.FORWARD


func right() -> Vector3:
	return Basis(Vector3.UP, player.rotation.y) * Vector3.RIGHT


func _footfall_at(side: int, ankle: Vector3) -> void:
	var h := height()
	var fwd := forward()
	var length := FOOT_LENGTH * h
	var centre := ankle + fwd * (0.3 * length)
	var depth := water_depth(centre, player.global_position.y)
	if depth > MIN_WADE_M:
		_footfall_ring(centre, depth)
		return
	if player.growth_stage >= RUMBLE_MIN_STAGE and player.is_on_floor():
		# the ground answers a big giant's step: a low rumble under the footstep, louder stage by stage
		_sound("sfx.w1.rumble", centre, {"volume_db": -9.0 + 2.0 * float(player.growth_stage - RUMBLE_MIN_STAGE),
			"pitch": clampf(1.15 - 0.05 * float(player.growth_stage - RUMBLE_MIN_STAGE), 0.8, 1.15)})
	if player.growth_stage < PRINT_MIN_STAGE:
		return
	var surface := _surface(centre)
	if not PRINT_SURFACES.has(surface):
		prints_skipped += 1
		return
	var q := PhysicsRayQueryParameters3D.create(centre + Vector3.UP * (0.4 * h), centre + Vector3.DOWN * (0.6 * h),
		HitQueryAdapter.LAYER_WORLD)
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		prints_skipped += 1
		return
	var n: Vector3 = hit.normal
	if n.y < 0.6:
		prints_skipped += 1   # a wall or a cliff, not ground
		return
	var yaw := player.rotation.y - deg_to_rad(TOE_OUT_DEG) * side
	var f := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	f = (f - n * f.dot(n)).normalized()
	var z := -f
	var x := n.cross(z).normalized()
	var basis := Basis(x * (QUAD_WIDTH * length), n, z * length)
	var i := _print_next
	_print_next = (_print_next + 1) % PRINT_CAP
	var mm := prints.multimesh
	mm.set_instance_transform(i, Transform3D(basis, hit.position as Vector3))
	var stage := player.growth_stage
	var ground := ground_kind(hit.position as Vector3, surface, n)
	var deep := clampf(0.5 + 0.06 * float(stage - PRINT_MIN_STAGE), 0.5, 0.95) * \
		(1.15 if ground == Ground.MUD or ground == Ground.SNOW else 1.0)
	mm.set_instance_custom_data(i, Color(_now, minf(deep, 1.0), (1.0 if side > 0 else 0.0) + 2.0 * float(ground),
		_next_rand() * 0.98 + (1.0 if _bare() else 0.0)))
	mm.visible_instance_count = mini(PRINT_CAP, maxi(mm.visible_instance_count, i + 1))
	_print_live_until = maxf(_print_live_until, _now + PRINT_LIFE_S)
	prints.visible = true
	prints_made += 1
	last_print = {"at": hit.position, "side": side, "yaw": yaw, "length": length, "surface": surface, "normal": n,
		"ground": ground}


## The ground a print at `p` is pressed into (Ground), from its footfall surface, the slope (`n`), a frost band's
## snow and the water near it.
func ground_kind(p: Vector3, surface: String, n: Vector3) -> int:
	if surface == "wet":
		return Ground.MUD
	var lv := _level()
	if lv != null and p.y >= SNOW_FROM_M:
		var streamer: Variant = lv.get("streamer")
		if streamer is Object and (streamer as Object).get("frost_z") is Vector2:
			var fz: Vector2 = (streamer as Object).get("frost_z")
			var ash := LandSettings.ASH_RECT
			var in_ash := p.x > ash.x and p.x < ash.z and p.z > ash.y and p.z < ash.w
			if fz.x != fz.y and not in_ash and clampf((p.z - fz.x) / (fz.y - fz.x), 0.0, 1.0) >= 0.5:
				return Ground.SNOW
	var reach := SHORE_M + SHORE_SHARE * height()
	for k in 4:
		var a := float(k) * PI * 0.5
		var q := p + Vector3(cos(a), 0.0, sin(a)) * reach
		var w := water_surface(q)
		if not is_nan(w) and w > p.y - 1.5:
			return Ground.SAND
	return Ground.SOIL if n.y < SOIL_SLOPE else Ground.GRASS


## True when the giant goes barefoot (no item in the wardrobe's feet slot).
func _bare() -> bool:
	if player.appearance == null or not player.appearance.has_method("record"):
		return true
	var rec: Dictionary = player.appearance.call("record")
	var outfit: Variant = rec.get("outfit", (rec.get("appearance", {}) as Dictionary).get("outfit", {}))
	if typeof(outfit) != TYPE_DICTIONARY:
		return true
	var feet: Variant = ((outfit as Dictionary).get("slots", {}) as Dictionary).get("feet", {})
	return typeof(feet) != TYPE_DICTIONARY or str((feet as Dictionary).get("item", "")) == ""


func _surface(p: Vector3) -> String:
	if level_override != null and is_instance_valid(level_override) and level_override.has_method("surface_at"):
		return str(level_override.call("surface_at", p))
	var audio := get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("surface_at"):
		var s := str(audio.call("surface_at", p))
		return s if s != "" else "soft"
	return "soft"


# --------------------------------------------------------------------------- water

## The water over the ground at `p` for feet at `feet_y` (m; 0 dry): the streamed world's water_at, the storm's pools
## (StormWater) and a level's Water_* planes.
func water_depth(p: Vector3, feet_y: float) -> float:
	var surface := water_surface(Vector3(p.x, feet_y, p.z))
	return maxf(surface - feet_y, 0.0) if not is_nan(surface) else 0.0


## The water's surface height at `p` (NaN where there is none; `p.y` the ground's height there for the storm's pools).
func water_surface(p: Vector3) -> float:
	var lv := _level()
	var best := NAN
	if lv != null and lv.has_method("water_at"):
		var w: Variant = lv.call("water_at", p)
		if typeof(w) == TYPE_FLOAT and not is_nan(float(w)):
			best = float(w)
	for plane: Array in _planes(lv):
		if (plane[0] as Rect2).has_point(Vector2(p.x, p.z)):
			best = float(plane[1]) if is_nan(best) else maxf(best, float(plane[1]))
	# J1: a pond that is only a pond (JackPond: the millpond) - its water rings and splashes as any other
	if is_inside_tree() and get_tree().has_group(JackPond.WADE_GROUP):
		for n in get_tree().get_nodes_in_group(JackPond.WADE_GROUP):
			var w := float(n.call("wade_surface", p))
			if not is_nan(w):
				best = w if is_nan(best) else maxf(best, w)
	if is_nan(best) and is_inside_tree() and get_tree().has_group(StormWater.GROUP):
		var storm := StormWater.depth_at(get_tree(), p)
		if storm > 0.0:
			best = p.y + storm
	return best


func _level() -> Node:
	if level_override != null and is_instance_valid(level_override):
		return level_override
	# resolved once a frame: the wading legs, a footfall and a print's ground all ask several times
	var frame := Engine.get_process_frames()
	if frame == _level_frame and _level_cached_id != 0:
		var cached := instance_from_id(_level_cached_id) as Node
		if cached != null and cached.is_inside_tree():
			return cached
	var lv := _find_level()
	_level_frame = frame
	_level_cached_id = lv.get_instance_id() if lv != null else 0
	return lv


func _find_level() -> Node:
	var audio := get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("level_node"):
		var lv: Node = audio.call("level_node")
		if lv != null:
			return lv
	if not is_inside_tree():
		return null
	for g: String in ["level", "sandbox"]:
		var n := get_tree().get_first_node_in_group(g)
		if n != null:
			return n
	return null


## A level's Water_* planes as [Rect2 (x, z), surface y], read once per level from their MultiMesh buffers.
func _planes(lv: Node) -> Array:
	if lv == null:
		return []
	if lv.get_instance_id() == _water_level_id:
		return _water_planes
	_water_level_id = lv.get_instance_id()
	_water_planes = []
	for n in lv.find_children("Water_*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
			continue
		var unit := mm.mesh.get_aabb()
		for i in mm.instance_count:
			var box: AABB = (mmi.global_transform * PlayerTrees.instance_transform(mm, i)) * unit
			_water_planes.append([Rect2(box.position.x, box.position.z, box.size.x, box.size.z), box.end.y])
	return _water_planes


## Rings from each leg standing in water, by its depth and his speed.
func _wade(delta: float) -> void:
	var h := height()
	var feet := feet_positions()
	var feet_y := player.global_position.y
	var v := Vector2(player.velocity.x, player.velocity.z)
	var speed := v.length()
	var walk := float(player.profile.get("walk_speed_mps", 5.0))
	var moving := speed > 0.25 * walk / 5.0 + 0.2
	var dir := Vector3(v.x, 0.0, v.y) / speed if speed > 1e-3 else forward()
	for leg in 2:
		var side := -1 if leg == 0 else 1
		var at: Vector3 = feet[leg] if not feet.is_empty() else player.global_position + right() * side * 0.1 * h
		var surface := water_surface(Vector3(at.x, feet_y, at.z))
		var depth := surface - feet_y if not is_nan(surface) else 0.0
		leg_depth[leg] = maxf(depth, 0.0)
		if depth <= MIN_WADE_M or not player.is_on_floor():
			_leg_timer[leg] = minf(float(_leg_timer[leg]), 0.0)
			_collar_timer[leg] = minf(float(_collar_timer[leg]), 0.0)
			continue
		var share := clampf(depth / (0.5 * h), 0.0, 1.0)   # ankle ~0.1, knee ~0.28, thigh ~0.5 of his height
		var leg_r := h * (0.025 + 0.035 * share)
		var on := Vector3(at.x, surface, at.z)
		# the collar: the water broken white where the leg stands in it, short rings close round it, always
		_collar_timer[leg] = float(_collar_timer[leg]) - delta
		if float(_collar_timer[leg]) <= 0.0:
			_collar_timer[leg] = 0.11 + 0.05 * _next_rand()
			_ring(on, leg_r * (1.7 + share) + (0.25 * speed if moving else 0.0), 0.55 + 0.3 * share,
				0.55 + 0.35 * share + (0.15 if moving else 0.0), true)
		_leg_timer[leg] = float(_leg_timer[leg]) - delta
		if float(_leg_timer[leg]) > 0.0:
			continue
		if moving:
			_leg_timer[leg] = clampf(0.7 * leg_r / maxf(speed, 0.1), 0.06, 0.45)
			_ring(on, leg_r * (2.0 + 5.0 * share) + speed * (0.35 + 0.5 * share), 1.6 + 1.6 * share,
				(0.55 + 0.45 * share) * clampf(0.6 + 0.4 * speed / walk, 0.6, 1.2))
			if share > 0.25:
				# the bow: the water heaped ahead of the leg
				_ring(on + dir * leg_r * 1.6, leg_r * (1.2 + 2.0 * share) + speed * 0.2, 0.9 + 0.6 * share,
					0.3 + 0.5 * share)
		else:
			_leg_timer[leg] = 1.0 + 0.6 * _next_rand()
			_ring(on, leg_r * (3.0 + 4.0 * share) + 0.4, 3.0 + 1.5 * share, 0.55 + 0.3 * share)


## A footfall in water: a wider, stronger ring; a sprint's, or one knee-deep or more, throws spray.
func _footfall_ring(at: Vector3, depth: float) -> void:
	var h := height()
	var share := clampf(depth / (0.5 * h), 0.0, 1.0)
	var surface := water_surface(Vector3(at.x, player.global_position.y, at.z))
	var on := Vector3(at.x, surface if not is_nan(surface) else at.y + depth, at.z)
	var leg_r := h * (0.025 + 0.035 * share)
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_ring(on, leg_r * (5.0 + 7.0 * share) + speed * 0.4, 2.4 + 1.4 * share, 0.85 + 0.15 * share)
	var walk := float(player.profile.get("walk_speed_mps", 5.0))
	# the white water churned round the foot as it slaps down
	_ring(on, leg_r * (4.0 + 3.0 * share) + speed * 0.15, 1.1 + 0.7 * share, 1.0, false, SPLAT)
	if share < CROWN_SHARE:
		# a crown of drops thrown up and out round the foot: higher the faster he goes
		var pace := clampf(speed / maxf(walk, 0.1), 0.0, 1.6)
		_throw_crown(on, leg_r, h * (0.03 + 0.025 * pace) * (1.3 if player.sprinting else 1.0))
	var cue := "sfx.w1.water.shallow" if share < SPLASH_SHARE else \
		("sfx.w1.water.slosh" if share < SLOSH_SHARE else "sfx.w1.water.surge")
	last_water_cue = cue
	_sound(cue, on, {"volume_db": -6.0 + 6.0 * clampf(speed / maxf(walk, 0.1), 0.0, 1.0) + (2.0 if player.sprinting else 0.0)})
	if player.sprinting or share > 0.28:
		_spray(on, h * (0.06 + 0.12 * share) * (1.3 if player.sprinting else 1.0), share)


func _ring(at: Vector3, radius: float, life: float, strength: float, collar := false, kind := RING) -> void:
	var i := _ripple_next
	_ripple_next = (_ripple_next + 1) % RIPPLE_CAP
	var mm := ripples.multimesh
	var lift := 0.02 + 0.004 * height()
	mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(radius, 1.0, radius)), at + Vector3.UP * lift))
	mm.set_instance_custom_data(i, Color(_now, life, clampf(strength, 0.0, 1.0), float(kind) + _next_rand() * 0.98))
	mm.visible_instance_count = mini(RIPPLE_CAP, maxi(mm.visible_instance_count, i + 1))
	_ring_live_until = maxf(_ring_live_until, _now + maxf(life, 0.01))   # the shader's own floor on a life
	ripples.visible = true
	if kind == SPLAT:
		splats += 1
		return
	if collar:
		collars_made += 1
		return
	rings_made += 1
	last_ring = {"at": at, "radius": radius, "life": life, "strength": strength}


# --------------------------------------------------------------------------- spray

func _make_splash() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Spray"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 64
	p.lifetime = 1.1
	# (in the emitter's own frame: each burst is placed, then thrown; with world coordinates the bits thrown in the
	# first step after a move came out where the emitter had been)
	p.local_coords = true
	p.direction = Vector3.UP
	p.spread = 38.0
	p.lifetime_randomness = 0.5
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.0
	p.gravity = Vector3(0.0, -9.8, 0.0)
	p.angle_max = 360.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = load(TEX_DIR + "spray.png")
	quad.material = m
	p.mesh = quad
	var ramp := Gradient.new()
	ramp.set_color(0, Color(FOAM, 0.6))
	ramp.set_color(1, Color(FOAM, 0.0))
	p.color_ramp = ramp
	return p


func _spray(at: Vector3, size: float, share: float, counted := true) -> void:
	var p: CPUParticles3D = _splash[_splash_next]
	_splash_next = (_splash_next + 1) % SPLASH_POOL
	var mesh := p.mesh as QuadMesh
	mesh.size = Vector2.ONE * maxf(0.2, size * 0.2)
	p.emission_sphere_radius = size * 0.35
	p.initial_velocity_min = sqrt(2.0 * 9.8 * size) * 0.5
	p.initial_velocity_max = sqrt(2.0 * 9.8 * size) * (0.9 + 0.3 * share)
	p.global_position = at
	p.restart()
	p.emitting = true
	if counted:
		splashes += 1


## A crown's pooled burst: drops (drop.png) thrown from a ring round the foot, up and outward, falling back.
func _make_crown() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Crown"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 80
	p.lifetime = 0.8
	# (in the emitter's own frame: each burst is placed, then thrown; with world coordinates the bits thrown in the
	# first step after a move came out where the emitter had been)
	p.local_coords = true
	p.direction = Vector3.UP
	p.spread = 22.0
	p.lifetime_randomness = 0.35
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.0
	p.gravity = Vector3(0.0, -9.8, 0.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 1.0)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = load(TEX_DIR + "drop.png")
	quad.material = m
	p.mesh = quad
	var ramp := Gradient.new()
	ramp.set_color(0, Color(FOAM, 0.95))
	ramp.set_color(1, Color(FOAM, 0.0))
	ramp.add_point(0.7, Color(FOAM, 0.8))
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Throws a crown of drops `rise` m high from a ring round a foot of radius `leg_r` at `at` (and a little mist).
func _throw_crown(at: Vector3, leg_r: float, rise: float) -> void:
	var p: CPUParticles3D = _crown[_crown_next]
	_crown_next = (_crown_next + 1) % CROWN_POOL
	var h := height()
	var v := sqrt(2.0 * 9.8 * maxf(rise, 0.05))
	(p.mesh as QuadMesh).size = Vector2(0.5, 1.0) * maxf(0.09, 0.022 * h)
	p.emission_ring_radius = leg_r * 1.5
	p.emission_ring_inner_radius = leg_r * 1.1
	p.emission_ring_height = 0.02
	p.initial_velocity_min = v * 0.55
	p.initial_velocity_max = v
	p.radial_accel_min = v * 1.5
	p.radial_accel_max = v * 3.0
	p.lifetime = clampf(2.2 * v / 9.8, 0.35, 1.6)
	p.global_position = at
	p.restart()
	p.emitting = true
	crowns += 1
	_spray(at, rise * 0.9, 0.0, false)   # and a little mist with it


func _sound(cue: String, at: Vector3, opts: Dictionary) -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("play"):
		opts["priority"] = 40
		opts["reason"] = "w1"
		audio.call("play", cue, at, opts)


## A presentation-only pseudo-random 0..1 (never the gameplay RNG).
func _next_rand() -> float:
	_rand = (_rand * 1103515245 + 12345) & 0x7fffffff
	return float(_rand % 10000) / 10000.0
