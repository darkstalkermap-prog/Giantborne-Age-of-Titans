class_name TitanWarmUp
extends Node3D
## The titans' shader programs made before one can be seen (the titans' PeopleWarmUp). The first frame a titan was
## drawn in made his shaders' programs: with no shader cache 1.6-8.3 s on a software GPU (llvmpipe at 640 x 360), and
## on the Web build 6.8 s then 5.6 s as the Cinder Titan spawned (24 programs at once). His shaders are kept for the
## session (TitanBody.kept_shader), so what is made once stays made; this node makes them before he is in view: each
## titan's model, built as his rig builds it, shrunk to a few centimetres (SHRINK, its lights' reach with it) and
## stood inside the giant's body - hidden by it, its shadow inside his - is drawn FRAMES frames under the level's own
## lights, fog and shadows, then freed.
##   * Behind the loading screen (Main.hold_until_drawn, beside PeopleWarmUp): the titans the level can show near the
##     giant - all of them in a level that is not streamed (the Valley: the Ogre King); in the streamed world those
##     whose encounter's chunk loads with the level (within the streamer's load ring of the giant's chunk).
##   * In the streamed world the node stays: each other titan is warmed in play as his chunk starts streaming in (the
##     giant comes within the load ring of it). His encounter runs on a loaded chunk only, with the giant within its
##     reach (160-300 m; he is at least a chunk, 256 m, from it then), so that chunk's load, spread over frames, lies
##     between the warm-up and the first frame he can be seen in. One titan a look (CHECK_S), shown a shader at a time
##     (_stagger), so a frame in play makes one shader's programs, not a titan's (all at once up to 5.6 s on that
##     software GPU; on the Web build the Cinder Titan's 39 programs in a frame of 6.8 s, six or seven of 5-13 now).
##     Warming those a ring further out behind the loading screen too cost a Continue at the Breach-top the Cinder
##     Titan's programs: +9 s natively, a frame of 8 s on the Web build (see AHEAD_RINGS).
## Only the titans the level can show (EncounterDirector.showable_spawns: not cleared, his flags allowing him now; in
## the world looked at again as they change), each once a process. With a display only (Main.warm_up_wanted).

## A titan's scene -> the script of the model his rig builds (TitanRig, OgreKingRig, ... _build_model).
const MODELS := {
	"res://scenes/enemies/stoneback.tscn": "res://scripts/presentation/stoneback_rig.gd",
	"res://scenes/enemies/ogre_king.tscn": "res://scripts/presentation/ogre_king_model.gd",
	"res://scenes/enemies/rootwarden.tscn": "res://scripts/presentation/rootwarden_model.gd",
	"res://scenes/enemies/bastion.tscn": "res://scripts/presentation/bastion_model.gd",
	"res://scenes/enemies/frostbound.tscn": "res://scripts/presentation/frostbound_model.gd",
	"res://scenes/enemies/stormcaller.tscn": "res://scripts/presentation/stormcaller_model.gd",
	"res://scenes/enemies/cinder.tscn": "res://scripts/presentation/cinder_model.gd",
	"res://scenes/enemies/hollow.tscn": "res://scripts/presentation/hollow_model.gd",
	"res://scenes/enemies/worldbreaker.tscn": "res://scripts/presentation/worldbreaker_model.gd",
}
## A warm model's scale: a 42 m titan is 2 cm, well inside the giant's body.
const SHRINK := 0.0005
## Frames a warm model is drawn before it is freed (its first one makes the programs).
const FRAMES := 3
## In the streamed world: how many chunks beyond the streamer's load ring a titan is warmed at (0: as his chunk starts
## streaming in; 1 put the Cinder Titan behind the Breach-top's loading screen: docs/PERFORMANCE.md, "A titan's first
## sight").
const AHEAD_RINGS := 0
## Seconds between two looks at the titans in play.
const CHECK_S := 0.5

## Titan scenes warmed in this process.
static var warmed := {}
## POL2 (the wake hitch): the warm models kept for their titan's first spawn - model script path -> the model, parked
## hidden under the level (POOL_NODE). A titan's rig takes his (take_model) instead of building one, so the frame he
## spawns in (his encounter waking as the giant comes near) neither loads his files nor builds his model: 0.7-1.1 s
## on that frame for the Hollow Titan and the Worldbreaker natively before (their files loaded again), 15-60 ms for
## the others (the build). At most POOL_MAX are kept (the oldest is freed first); they go with the level.
static var _pool := {}
const POOL_MAX := 3
const POOL_NODE := "TitanPool"

## Scene path -> the warm model being drawn.
var drawing := {}
var _level: Node = null
var _camera: Camera3D = null
var _frames_left := 0
var _check_in := 0.0
## True once the loading screen is gone (loaded): in play one titan is built a look, so no frame makes two titans'
## programs (behind the loading screen all those due are built at once).
var _in_play := false
## In play: the warm model's parts not shown yet, a shader at a time ([[GeometryInstance3D, its layers], ...] a wave,
## the next first; _stagger): each frame makes one shader's programs, not all of a titan's at once.
var _waves: Array = []


## The warm-up for `level`, seen by `camera`: the titans it can show near the giant built now (null when the level
## has no titans left to warm - none it can show, all warmed already - no camera or level, or where the titans' rigs
## draw no model: PersonRig.layers_enabled(), as for PeopleWarmUp).
static func place(camera: Camera3D, level: Node) -> TitanWarmUp:
	if camera == null or level == null or _director(level) == null or not PersonRig.layers_enabled():
		return null
	var w := TitanWarmUp.new()
	w.name = "TitanWarmUp"
	w._level = level
	w._camera = camera
	level.add_child(w)
	var left := w._check()
	if w.drawing.is_empty() and not (left and _streamer(level) != null):
		w.queue_free()
		return null
	return w


## After the loading screen's frames: the models drawn there freed (warmed); the node stays to warm the others in
## play in a streamed level, else it is freed.
static func loaded(w: TitanWarmUp) -> void:
	if w == null or not is_instance_valid(w):
		return
	w._done()
	w._in_play = true
	if not w.watching():
		w.queue_free()


## True while the node warms titans in play: a streamed level with titans it may show not warmed yet (one whose flags
## do not allow him yet too: act two brings the Stormcaller).
func watching() -> bool:
	if _streamer(_level) == null:
		return false
	var d := _director(_level)
	if d == null:
		return false
	for s: Dictionary in d.showable_spawns(MODELS):
		if not warmed.has(str(s.scene)):
			return true
	return false


## True when a titan whose encounter stands in `titan_cell` is warmed with the giant in `giant_cell`: within
## `load_ring` + AHEAD_RINGS chunks of it.
static func due(giant_cell: Vector2i, titan_cell: Vector2i, load_ring: int) -> bool:
	return ChunkStreamer.chebyshev(giant_cell, titan_cell) <= load_ring + AHEAD_RINGS


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # it stands where it is put, every frame


func _process(delta: float) -> void:
	if not drawing.is_empty():
		_stand()
		if not _waves.is_empty():
			_next_wave()
			return
		_frames_left -= 1
		if _frames_left <= 0:
			_done()
		return
	_check_in -= delta
	if _check_in > 0.0:
		return
	_check_in = CHECK_S
	if not _check() and drawing.is_empty():
		queue_free()   # every titan the level may show is warm


## Builds the model of each titan due now: one the level can show now, not warmed, not being drawn, and in a streamed
## level near enough (due). True while a titan the level may show is left to warm after these.
func _check() -> bool:
	var d := _director(_level)
	if d == null:
		return false
	var s := _streamer(_level)
	var giant := _giant()
	var left := false
	for spawn: Dictionary in d.showable_spawns(MODELS):
		var path := str(spawn.scene)
		if warmed.has(path) or drawing.has(path):
			continue
		if not bool(spawn.allowed) or (s != null and (giant == null or not due(s.cell_at(giant.global_position),
				s.cell_at(spawn.center as Vector3), s.load_ring))):
			left = true
			continue
		if _in_play and not drawing.is_empty():
			left = true   # (one a look in play: the next look builds him)
			continue
		var m := _build(path)
		if m == null:
			warmed[path] = true   # (no model to draw: his rig draws none either)
			continue
		drawing[path] = m
		if _in_play:
			_waves = _stagger(m)
			_next_wave()
	if not drawing.is_empty():
		_frames_left = FRAMES
		_stand()
	return left


## Hides the drawn parts of `m` (layers 0: no camera and no light draws them) and returns them as waves to show, one a
## frame: the parts drawing with one set of shaders (shader_key) a wave, in the order found.
static func _stagger(m: Node3D) -> Array:
	var by_key := {}
	for gi: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
		var k := shader_key(gi)
		if not by_key.has(k):
			by_key[k] = []
		(by_key[k] as Array).append([gi, gi.layers])
		gi.layers = 0
	return by_key.values()


## Shows the next wave of parts; the model is drawn FRAMES frames after the last one.
func _next_wave() -> void:
	if _waves.is_empty():
		return
	for pair: Array in _waves.pop_front():
		if is_instance_valid(pair[0]):
			(pair[0] as GeometryInstance3D).layers = int(pair[1])
	_frames_left = FRAMES


## The shaders a part draws with (their instance ids; "std" for a built-in material), as one key.
static func shader_key(gi: GeometryInstance3D) -> String:
	var ids := PackedStringArray()
	var mats: Array = [gi.material_override, gi.material_overlay]
	if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
		for si in (gi as MeshInstance3D).mesh.get_surface_count():
			mats.append((gi as MeshInstance3D).get_active_material(si))
	for mt: Variant in mats:
		var mat := mt as Material
		while mat != null:
			var sh := (mat as ShaderMaterial).shader if mat is ShaderMaterial else null
			var id := str(sh.get_instance_id()) if sh != null else "std"
			if not ids.has(id):
				ids.append(id)
			mat = mat.next_pass
	ids.sort()
	return ",".join(ids)


## The model of the titan of `path`, shrunk under this node (null when it does not build).
func _build(path: String) -> Node3D:
	var script := load(str(MODELS[path])) as Script
	var m := script.new() as Node3D if script != null else null
	if m == null:
		return null
	m.name = "Warm_" + path.get_file().get_basename()
	add_child(m)   # (its _ready builds it)
	if m.get("model") == null:
		m.free()
		return null
	m.scale = Vector3.ONE * SHRINK
	for l in m.find_children("*", "Light3D", true, false):
		if l is OmniLight3D:
			(l as OmniLight3D).omni_range *= SHRINK
		elif l is SpotLight3D:
			(l as SpotLight3D).spot_range *= SHRINK
	return m


## Stands the node inside the giant's body (the middle of his capsule), else a few metres before the camera.
func _stand() -> void:
	var giant := _giant()
	var shape := giant.get("body_shape") as Node3D if giant != null else null
	if shape != null and shape.is_inside_tree():
		global_position = shape.global_position
	elif _camera != null and is_instance_valid(_camera) and _camera.is_inside_tree():
		global_position = _camera.global_position - _camera.global_transform.basis.z * 5.0


## The models drawn kept for their titans' first spawns (_park; POL2) and their titans marked warmed.
func _done() -> void:
	for wave: Array in _waves:   # (parts not shown yet drawn again, as built)
		for pair: Array in wave:
			if is_instance_valid(pair[0]):
				(pair[0] as GeometryInstance3D).layers = int(pair[1])
	for path: String in drawing:
		warmed[path] = true
		var m := drawing[path] as Node3D
		if is_instance_valid(m):
			_park(path, m)
	drawing.clear()
	_waves.clear()
	_frames_left = 0


## POL2: keeps the warm model `m` of the titan of `path` for his first spawn: back to its own size and lights, parked
## hidden and still under the level (freed with it); the oldest parked model is freed when POOL_MAX are kept.
func _park(path: String, m: Node3D) -> void:
	var script_path := str(MODELS.get(path, ""))
	if script_path == "" or _level == null or not is_instance_valid(_level) or not _level.is_inside_tree():
		m.queue_free()
		return
	var holder := _level.get_node_or_null(POOL_NODE) as Node3D
	if holder == null:
		holder = Node3D.new()
		holder.name = POOL_NODE
		holder.visible = false
		holder.process_mode = Node.PROCESS_MODE_DISABLED
		_level.add_child(holder)
	m.scale = Vector3.ONE
	for l in m.find_children("*", "Light3D", true, false):
		if l is OmniLight3D:
			(l as OmniLight3D).omni_range /= SHRINK
		elif l is SpotLight3D:
			(l as SpotLight3D).spot_range /= SHRINK
	m.reparent(holder, false)
	m.transform = Transform3D.IDENTITY
	var old: Variant = _pool.get(script_path)
	if is_instance_valid(old) and old is Node and old != m:
		(old as Node).queue_free()
	_pool.erase(script_path)
	_pool[script_path] = m
	while _pool.size() > POOL_MAX:
		var first: String = _pool.keys()[0]
		var gone: Variant = _pool[first]
		_pool.erase(first)
		if is_instance_valid(gone) and gone is Node:
			(gone as Node).queue_free()


## POL2: the model of `script` for a titan's rig: his warm model parked by the warm-up (taken out of the pool, so it
## is used once), else a new one (built when it enters the tree, as before). The caller adds it under its body.
static func take_model(script: Script) -> Node3D:
	var path := script.resource_path
	var m: Variant = _pool.get(path)
	_pool.erase(path)
	if is_instance_valid(m) and m is Node3D and not (m as Node).is_queued_for_deletion() and (m as Node).get("model") != null:
		var n := m as Node3D
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.transform = Transform3D.IDENTITY
		n.visible = true
		return n
	return script.new() as Node3D


## POL2: models parked now (tests, the debug panel).
static func pooled() -> Array:
	var out: Array = []
	for k: String in _pool:
		if is_instance_valid(_pool[k]):
			out.append(k)
	return out


func _giant() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D if is_inside_tree() else null


static func _director(level: Node) -> EncounterDirector:
	if level == null or not is_instance_valid(level):
		return null
	return level.get_node_or_null("EncounterDirector") as EncounterDirector


static func _streamer(level: Node) -> ChunkStreamer:
	var s: Variant = level.get("streamer") if level != null and is_instance_valid(level) else null
	return s as ChunkStreamer if s is ChunkStreamer and (s as ChunkStreamer).configured else null
