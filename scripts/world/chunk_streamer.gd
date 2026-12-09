class_name ChunkStreamer
extends Node
## Streams the chunks of a world level around a focus point (P24a; plan M6-M9 §2.8, decision 12,
## open_world_tech.md §3): the child "Streamer" of WorldRoot (group chunk_streamer,
## PROCESS_MODE_ALWAYS, so the starting ring keeps loading behind the paused loading screen).
##
## Hysteresis: chunks load within Chebyshev distance `load_ring` (1: the 3 x 3 ring) of the focus
## chunk, nearest first, and unload only at distance `unload_at` (3) or more, so at most 25 are
## loaded and walking along a border never reloads a chunk. A queued chunk that leaves the ring
## before its turn is dropped; one that is loading finishes (it stays until distance unload_at),
## unless it is already that far, when the load is abandoned.
##
## Work: one TerrainChunk step at a time (see terrain_chunk.gd) until the frame's budget is spent -
## `budget_ms` of wall time (a started step always finishes), or in deterministic streaming a fixed
## quota of `steps_per_frame_headless` steps and no clock, so headless runs and tests stream the same
## way every time. A heavy step (TerrainChunk.HEAVY_STEPS: a props sub-scene's dependency, its load,
## its instancing) runs alone in its frame, outside the loading screen's ring slices. An unload is two steps: chunk_unloading (also Events.world_chunk_unloading; the
## director despawns its members there) and the props freed, then the rest of the chunk freed and
## chunk_unloaded. Unloads go before loads. A threaded load that is not finished ends the frame's
## work (desktop); in deterministic streaming the load is taken at once.
##
## Thrash: a chunk loaded again within THRASH_WINDOW_S of its unload (the streamer's own clock: the
## sum of its frame deltas, deterministic under --fixed-fps). stats() reports it with the loads,
## unloads, steps, the most chunks ever loaded and the work per frame (p50 / p99 / max, frames that
## did work only).
##
## Navigation (P24b; plan M6-M9 §2.8, decision 13): the streamer owns the level's NavMaps (one map
## per layer of the world block's nav_layers; the gate_bits' regions join the titan map). Once a
## chunk's own steps are done, its NavigationLink3Ds (in its props sub-scenes) join their layer's map
## and each navmesh of its ChunkData.nav (bit -> res:// path, ascending) takes two steps in two
## frames: "nav_load" (deterministic: a synchronous load; else "nav_request", a threaded request,
## then "nav_load" taking it, "wait" meanwhile) and "nav_add" (its region on the layer's map) - each
## one alone in its frame (a navmesh load is up to 7.4 ms on the web, a region add rebuilds the map:
## brief §3.5), except in the loading screen's ring slices. Only then is the chunk loaded
## (chunk_loaded). is_ready() also waits until every map the chunk changed has synced past its last
## change (NavMaps.chunk_ready: one physics step in deterministic streaming, where every map and
## region syncs with async iterations off). An unload frees the chunk's regions with its props; an
## abandoned load frees what it added; the maps go with the streamer.

signal chunk_loaded(chunk_id: String)
## Before any node of the chunk is freed.
signal chunk_unloading(chunk_id: String)
signal chunk_unloaded(chunk_id: String)

const GROUP := "chunk_streamer"
const THRASH_WINDOW_S := 10.0
## The starting ring behind the loading screen: a slice is this many times the frame's quota
## (deterministic) or RING_SLICE_MS of work.
const RING_SLICE_STEPS_FACTOR := 4
const RING_SLICE_MS := 12.0
const MAX_WORK_SAMPLES := 200000
## A chunk whose load failed though its data exists: tried again after this long, this many times at most.
const LOAD_RETRY_S := 3.0
const LOAD_RETRIES := 3
## World-block defaults (plan §2.7; the level record's "world" overrides them).
const DEFAULTS := {"chunk_size_m": 256.0, "grid": [8, 8], "grid_min": [0, 0], "origin_m": [-1024.0, 0.0, -1024.0],
	"height_spacing_m": 4.0, "load_ring": 1, "unload_at": 3, "budget_ms": 4.0, "steps_per_frame_headless": 6,
	"chunk_dir": "", "nav_dir": ""}
const DETERMINISTIC_ARG := "--deterministic-streaming"
## P24b: the layer the titan gate regions join (plan §2.2), and the steps that run alone in a frame
## besides TerrainChunk.HEAVY_STEPS.
const TITAN_LAYER := 16
const NAV_HEAVY_STEPS := ["nav_request", "nav_load", "nav_add"]
const TERRAIN_ROUGHNESS := 1.0
## DESK1: the ground's specular share on the Forward+ renderer (the desktop build): its sky reflections at a low
## angle drew the middle distance as a pale sheen the web's renderer never shows. 0.5 (Godot's default) elsewhere.
const TERRAIN_SPECULAR_FULL := 0.1
## C1b: the terrain's material where the level has a frost band (snow, scree and strata beyond the rim).
const FROST_SHADER := "res://assets/shaders/frost_ground.gdshader"
const NATURE_GROUND := "res://assets/world/nature/mat_ground.tres"
const WATER_COLOR := Color(0.2, 0.33, 0.42, 0.78)

## Fixed step quota per frame and no clock (headless runs, tests); P24b also turns navigation's
## async iterations off on every layer map and streamed region when this is set.
var deterministic := false:
	set(value):
		deterministic = value
		if nav_maps != null and value:
			nav_maps.set_deterministic(true)
## The level's navigation maps (P24b; null before configure()).
var nav_maps: NavMaps = null
var configured := false
var chunk_size := 256.0
var grid := Vector2i(8, 8)
## C1 (decision C1-6): the grid's first chunk. Chunk (0, 0)'s corner stays at `origin`; the land beyond the
## rim takes rows of negative z (grid_min [0, -3]: c0_-3 ... c7_-1), so every chunk of the Old Kingdom keeps
## its id, its file and its cell.
var grid_min := Vector2i.ZERO
var origin := Vector3(-1024.0, 0.0, -1024.0)
var load_ring := 1
var unload_at := 3
var budget_ms := 4.0
var steps_per_frame := 6
var chunk_dir := ""
var nav_dir := ""
## C1b: the level's frost band (its world block's "frost": {"from_z", "full_z"}; x = y: none, frost_band()).
## With one the terrain's material is the frost ground (FROST_SHADER), else the plain vertex-colour material.
var frost_z := Vector2.ZERO
## The render preset's distances (WorldRoot keeps them in step; 0 = no limit).
var terrain_visibility_end_m := 0.0
var scenery_visibility_end_m := 0.0
## The level's region list (the world index's region_ids): ChunkData.region_cells index it.
var region_ids := PackedStringArray()
var level_root: Node3D = null
var chunks_parent: Node3D = null

var loads := 0
var unloads := 0
var thrash := 0
var steps := 0
var aborted_loads := 0
var max_loaded := 0
## Chunk id -> how many times it was loaded.
var load_counts := {}

var _focus := Vector3.INF
var _focus_cell := Vector2i(-1000000, -1000000)
var _loaded := {}                 # id -> TerrainChunk (finished)
var _loading: TerrainChunk = null
var _queue := PackedStringArray() # ids to load, nearest first
var _unloading: Array = []        # [{"id", "node", "stage"}]
var _missing := {}                # ids without chunk data (reported once)
## Chunks whose load failed though their data exists (a threaded load that came back empty: possible on the Web),
## before they count as missing: id -> [the _clock it may be queued again from (-1: due now), the failures so far].
var _retry := {}
var _meshes := {}                 # shared mesh path -> Mesh
var _kept := {}                   # props dependencies kept for the level's life (path -> Resource)
var _terrain_material: Material = null
var _water_material: StandardMaterial3D = null
var _clock := 0.0
var _unloaded_at := {}            # id -> _clock at its last unload
var _work_us := PackedInt64Array()
var _step_us := {}                # step name -> [count, total us, max us]
var _dirty := true
## P24b: the loading chunk's navigation steps once its own are done ([{"bit", "path", "mesh",
## "requested"}], ascending bits; null while its own steps run).
var _nav_jobs: Variant = null


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Reads the level record's world block (`cfg`, merged over DEFAULTS) and the node chunks join
## (`root`'s child "Chunks", made when missing). Deterministic streaming starts on in headless runs
## (and with --deterministic-streaming); tests may set `deterministic` afterwards.
func configure(cfg: Dictionary, root: Node3D) -> void:
	var c := DEFAULTS.duplicate(true)
	c.merge(cfg, true)
	chunk_size = float(c.chunk_size_m)
	var g: Variant = c.grid
	grid = Vector2i(int(g[0]), int(g[1])) if typeof(g) == TYPE_ARRAY and (g as Array).size() == 2 else Vector2i(8, 8)
	var gm: Variant = c.grid_min
	grid_min = Vector2i(int(gm[0]), int(gm[1])) if typeof(gm) == TYPE_ARRAY and (gm as Array).size() == 2 else Vector2i.ZERO
	var o: Variant = c.origin_m
	origin = Vector3(float(o[0]), float(o[1]), float(o[2])) if typeof(o) == TYPE_ARRAY and (o as Array).size() == 3 \
		else Vector3.ZERO
	load_ring = maxi(0, int(c.load_ring))
	unload_at = maxi(load_ring + 1, int(c.unload_at))
	budget_ms = maxf(0.1, float(c.budget_ms))
	steps_per_frame = maxi(1, int(c.steps_per_frame_headless))
	chunk_dir = str(c.chunk_dir)
	nav_dir = str(c.nav_dir)
	frost_z = frost_band(c)
	_terrain_material = null
	level_root = root
	chunks_parent = root.get_node_or_null("Chunks") as Node3D if root != null else null
	if chunks_parent == null and root != null:
		chunks_parent = Node3D.new()
		chunks_parent.name = "Chunks"
		root.add_child(chunks_parent)
	if nav_maps != null:
		nav_maps.free_all()
	nav_maps = NavMaps.new()
	var gates: Array = []
	var gb: Variant = c.get("gate_bits", {})
	if typeof(gb) == TYPE_DICTIONARY:
		gates = (gb as Dictionary).values()
	var nl: Variant = c.get("nav_layers", [])
	var det := DisplayServer.get_name() == "headless" or OS.get_cmdline_user_args().has(DETERMINISTIC_ARG)
	nav_maps.setup(nl if typeof(nl) == TYPE_ARRAY else [], gates, TITAN_LAYER, det)
	deterministic = det
	configured = true
	_dirty = true


# --------------------------------------------------------------------------- the grid

## The chunk cell holding `pos` (may lie outside the grid).
func cell_at(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor((pos.x - origin.x) / chunk_size)), int(floor((pos.z - origin.z) / chunk_size)))


func in_grid(c: Vector2i) -> bool:
	return c.x >= grid_min.x and c.y >= grid_min.y and c.x < grid_min.x + grid.x and c.y < grid_min.y + grid.y


## The id of the chunk holding `pos` ("" outside the grid).
func chunk_at(pos: Vector3) -> String:
	var c := cell_at(pos)
	return ChunkData.id_for(c) if in_grid(c) else ""


## The world position of a chunk's centre (y 0).
func chunk_center(id: String) -> Vector3:
	var c := ChunkData.coords_for(id)
	return origin + Vector3((c.x + 0.5) * chunk_size, 0.0, (c.y + 0.5) * chunk_size)


## The Chebyshev distance between two cells.
static func chebyshev(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


## The ids of the chunks within `ring` of the cell holding `pos` (in the grid), nearest first.
func ring_ids(pos: Vector3, ring := -1) -> PackedStringArray:
	var r := load_ring if ring < 0 else ring
	var c := cell_at(pos)
	var out: Array = []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cc := c + Vector2i(dx, dz)
			if in_grid(cc):
				out.append(ChunkData.id_for(cc))
	return _sorted_by_distance(PackedStringArray(out), pos)


func chunk_path(id: String) -> String:
	return chunk_dir.path_join(id + ".res")


# --------------------------------------------------------------------------- state

## Moves the focus (WorldRoot calls it every frame with the player's position).
func focus(pos: Vector3) -> void:
	if not pos.is_finite():
		return
	_focus = pos
	var c := cell_at(pos)
	if c != _focus_cell:
		_focus_cell = c
		_dirty = true


## True when the chunk's terrain, ground body, scenery, solids and props are in the tree.
func is_loaded(chunk_id: String) -> bool:
	var n: Variant = _loaded.get(chunk_id)
	return n != null and is_instance_valid(n)


## M9 gate (integration): true while the chunk waits in the unload queue and its chunk_unloading has not
## fired yet - it left the loaded set when the focus moved (_refresh), and its members are despawned at its
## first unload step, after the unloads queued before it (one step at a time).
func unload_pending(chunk_id: String) -> bool:
	for u: Dictionary in _unloading:
		if str(u.id) == chunk_id:
			return int(u.stage) == 0
	return false


## True when the chunk is loaded and usable: every nav region added (it is loaded only then) and
## every map it changed synced past that change (P24b).
func is_ready(chunk_id: String) -> bool:
	return is_loaded(chunk_id) and (nav_maps == null or nav_maps.chunk_ready(chunk_id))


## The loaded chunk's node (null when it is not loaded).
func chunk_node(chunk_id: String) -> TerrainChunk:
	var n: Variant = _loaded.get(chunk_id)
	return n as TerrainChunk if n != null and is_instance_valid(n) else null


## The loaded chunk's data (null when it is not loaded).
func chunk_data(chunk_id: String) -> ChunkData:
	var n := chunk_node(chunk_id)
	return n.data if n != null else null


## The data of the loaded chunk holding `pos` (null when that chunk is not loaded).
func data_at(pos: Vector3) -> ChunkData:
	return chunk_data(chunk_at(pos))


## The ids of the loaded chunks, sorted.
func loaded_chunks() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in _loaded:
		if is_loaded(id):
			out.append(id)
	out.sort()
	return out


## The id of the chunk being loaded ("" when none).
func loading_chunk() -> String:
	return _loading.chunk_id if _loading != null and is_instance_valid(_loading) else ""


## The ids waiting to load, in order.
func queued_chunks() -> PackedStringArray:
	return _queue.duplicate()


## One slice of the starting ring around `pos` behind the loading screen (a larger slice than a
## frame's work). Returns the ring's progress, 0..1.
func load_ring_slice(pos: Vector3) -> float:
	focus(pos)
	update(true)
	return ring_progress(pos)


## The ring around `pos`: 0..1 of its chunks ready (a loading chunk counts by its steps).
func ring_progress(pos: Vector3) -> float:
	var ids := ring_ids(pos)
	if ids.is_empty():
		return 1.0
	var sum := 0.0
	for id in ids:
		if is_ready(id):
			sum += 1.0
		elif _loading != null and is_instance_valid(_loading) and _loading.chunk_id == id:
			sum += _loading.progress()
	return clampf(sum / float(ids.size()), 0.0, 1.0)


## True when every chunk of the ring around `pos` is ready.
func ring_ready(pos: Vector3) -> bool:
	for id in ring_ids(pos):
		if not is_ready(id):
			return false
	return true


## Loads, unloads, thrash, the steps run, the loaded count (now and at most), the queue and the
## work per frame that did work (ms: p50, p99, max; P39f: "work_ms_over_budget", the frames whose work
## outran budget_ms - the streaming hitches tools/web/world_check.mjs reports; a wall-time count, named
## with "_ms_" like the other wall-time fields so that comparisons of two runs leave it out, as
## tests/gate/test_world_determinism.gd does).
func stats() -> Dictionary:
	var sorted := _work_us.duplicate()
	sorted.sort()
	var n := sorted.size()
	var over := n - sorted.bsearch(int(budget_ms * 1000.0), false) if n > 0 else 0
	return {"loads": loads, "unloads": unloads, "thrash": thrash, "steps": steps, "aborted": aborted_loads,
		"loaded": loaded_chunks().size(), "max_loaded": max_loaded, "queue": _queue.size(),
		"loading": loading_chunk(), "work_frames": n, "budget_ms": budget_ms, "work_ms_over_budget": over,
		"work_ms_p50": snappedf(sorted[int(n * 0.5)] / 1000.0, 0.001) if n > 0 else 0.0,
		"work_ms_p99": snappedf(sorted[int((n - 1) * 0.99)] / 1000.0, 0.001) if n > 0 else 0.0,
		"work_ms_max": snappedf(sorted[n - 1] / 1000.0, 0.001) if n > 0 else 0.0,
		"deterministic": deterministic, "steps_by_kind": step_breakdown(),
		"nav": nav_maps.stats() if nav_maps != null else {}}


## Per step kind: {"n", "total_ms", "max_ms"} (the work's breakdown; the heaviest single steps).
func step_breakdown() -> Dictionary:
	var out := {}
	for k: String in _step_us:
		var row: Array = _step_us[k]
		out[k] = {"n": int(row[0]), "total_ms": snappedf(int(row[1]) / 1000.0, 0.01),
			"max_ms": snappedf(int(row[2]) / 1000.0, 0.01)}
	return out


## Forgets the work samples and the counters (a scenario's measured part starts).
func reset_stats() -> void:
	_work_us = PackedInt64Array()
	_step_us = {}
	loads = 0
	unloads = 0
	thrash = 0
	steps = 0
	aborted_loads = 0
	max_loaded = loaded_chunks().size()
	load_counts = {}


## The streamer's clock (seconds: the sum of its frame deltas).
func clock_s() -> float:
	return _clock


# --------------------------------------------------------------------------- shared resources

## The shared terrain material (vertex colours).
## C1b: a level world block's frost band (Vector2(from_z, full_z)), zero without one.
static func frost_band(world: Dictionary) -> Vector2:
	var f: Variant = world.get("frost", {})
	if typeof(f) != TYPE_DICTIONARY or not (f as Dictionary).has("from_z") or not (f as Dictionary).has("full_z"):
		return Vector2.ZERO
	return Vector2(float(f.from_z), float(f.full_z))


func terrain_material() -> Material:
	if _terrain_material == null:
		var shader := load(FROST_SHADER) as Shader if frost_z.x != frost_z.y else null
		if shader != null:
			# (C1b: south of the band it draws the vertex colours exactly as the plain material below)
			var sm := ShaderMaterial.new()
			sm.shader = shader
			sm.set_shader_parameter("roughness", TERRAIN_ROUGHNESS)
			if LevelRoot.full_renderer():
				sm.set_shader_parameter("specular", TERRAIN_SPECULAR_FULL)
			sm.set_shader_parameter("frost_z", frost_z)
			# (E5: the Ashfell's burned ground - its snow gone, ash and soot; LandSettings.ASH_RECT)
			sm.set_shader_parameter("ash_rect", LandSettings.ASH_RECT)
			# WORLD1: the textured ground outside the band
			var ground := nature_ground()
			if ground != null:
				sm.set_shader_parameter("textured", true)
				sm.set_shader_parameter("ground_albedo", ground.get_shader_parameter("ground_albedo"))
				sm.set_shader_parameter("ground_normal", ground.get_shader_parameter("ground_normal"))
			_terrain_material = sm
		elif nature_ground() != null:
			# WORLD1: the textured ground (its surfaces from the vertex colours)
			_terrain_material = nature_ground()
		else:
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
			m.roughness = TERRAIN_ROUGHNESS
			if LevelRoot.full_renderer():
				m.metallic_specular = TERRAIN_SPECULAR_FULL
			_terrain_material = m
	return _terrain_material


## WORLD1: the nature builder's world ground (assets/world/nature/mat_ground.tres: nature_ground.gdshader on the vertex
## surfaces), or null when it was not built.
static func nature_ground() -> ShaderMaterial:
	return load(NATURE_GROUND) as ShaderMaterial if ResourceLoader.exists(NATURE_GROUND) else null


func water_material() -> Material:
	if _water_material == null:
		_water_material = StandardMaterial3D.new()
		_water_material.albedo_color = WATER_COLOR
		_water_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_water_material.roughness = 0.2
		_water_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _water_material


## A shared scenery mesh by its res:// path (loaded once per streamer; null when missing).
func shared_mesh(path: String) -> Mesh:
	if _meshes.has(path):
		return _meshes[path] as Mesh
	var m: Mesh = null
	if ResourceLoader.exists(path):
		m = load(path) as Mesh
	if m == null:
		push_warning("ChunkStreamer: scenery mesh %s is missing" % path)
	_meshes[path] = m
	return m


## Keeps a props scene's dependency (a building's scene, a script) loaded for the level's life, so a
## chunk that streams in again does not parse it again.
func keep_resource(path: String, res: Resource) -> void:
	if res != null:
		_kept[path] = res


# --------------------------------------------------------------------------- work

func _process(delta: float) -> void:
	_clock += delta
	if configured:
		update()


## One frame's work: the wanted and unwanted chunks are worked out from the focus, then steps run
## until the budget is spent (ring: a loading-screen slice). Returns the steps run.
func update(ring := false) -> int:
	if not configured:
		return 0
	_retry_due()
	_refresh()
	var quota := steps_per_frame * (RING_SLICE_STEPS_FACTOR if ring else 1)
	var budget_us := int((RING_SLICE_MS if ring else budget_ms) * 1000.0)
	var t0 := Time.get_ticks_usec()
	var n := 0
	while true:
		if deterministic:
			if n >= quota:
				break
		elif n > 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
		# A heavy step (a props sub-scene's dependency, load or instancing) runs alone in a frame.
		if n > 0 and not ring and _next_is_heavy():
			break
		var s0 := Time.get_ticks_usec()
		var what := _one_step()
		if what == "" or what == "wait":
			break
		var us := Time.get_ticks_usec() - s0
		var row: Array = _step_us.get(what, [0, 0, 0])
		_step_us[what] = [int(row[0]) + 1, int(row[1]) + us, maxi(int(row[2]), us)]
		n += 1
		if not ring and (TerrainChunk.HEAVY_STEPS.has(what) or NAV_HEAVY_STEPS.has(what)):
			break
	if n > 0:
		steps += n
		if _work_us.size() < MAX_WORK_SAMPLES:
			_work_us.append(Time.get_ticks_usec() - t0)
	return n


## Works out the queue and the unloads from the focus cell.
func _refresh() -> void:
	if not _dirty or not _focus.is_finite():
		return
	_dirty = false
	var fc := _focus_cell
	# Unloads: loaded chunks at unload_at or more (hysteresis: nothing between load_ring and it).
	var gone: Array = []
	for id: String in _loaded:
		if chebyshev(ChunkData.coords_for(id), fc) >= unload_at:
			gone.append(id)
	gone.sort()
	for id: String in gone:
		_unloading.append({"id": id, "node": _loaded[id], "stage": 0})
		_loaded.erase(id)
	# A load in progress that is already that far is abandoned (with the regions it added).
	if _loading != null and is_instance_valid(_loading) \
			and chebyshev(ChunkData.coords_for(_loading.chunk_id), fc) >= unload_at:
		_abandon_nav(_loading.chunk_id)
		_loading.abort()
		_loading = null
		aborted_loads += 1
	# The queue: the ring's chunks that are neither loaded nor loading, nearest first.
	var wanted: Array = []
	for dz in range(-load_ring, load_ring + 1):
		for dx in range(-load_ring, load_ring + 1):
			var c := fc + Vector2i(dx, dz)
			if not in_grid(c):
				continue
			var id := ChunkData.id_for(c)
			if _loaded.has(id) or _missing.has(id) or (_retry.has(id) and float(_retry[id][0]) >= 0.0) or (_loading != null and is_instance_valid(_loading) and _loading.chunk_id == id):
				continue
			wanted.append(id)
	_queue = _sorted_by_distance(PackedStringArray(wanted), _focus)


## `ids` sorted by the distance from `pos` to their chunk centres (ties by id).
func _sorted_by_distance(ids: PackedStringArray, pos: Vector3) -> PackedStringArray:
	var rows: Array = []
	for id in ids:
		var c := chunk_center(id)
		rows.append([Vector2(c.x - pos.x, c.z - pos.z).length_squared(), id])
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and str(a[1]) < str(b[1])))
	var out := PackedStringArray()
	for r: Array in rows:
		out.append(str(r[1]))
	return out


## True when the next step is a heavy one (the loading chunk's, when no unload goes first; every
## navigation step is).
func _next_is_heavy() -> bool:
	if not _unloading.is_empty():
		return false
	if _loading == null or not is_instance_valid(_loading):
		return false
	return _nav_jobs != null or _loading.next_is_heavy()


## Runs one step: an unload first, else the loading chunk's next step, else the next queued
## chunk's first. "" when there is nothing to do, "wait" while a threaded load is not finished.
func _one_step() -> String:
	if not _unloading.is_empty():
		return _unload_step()
	if _loading == null or not is_instance_valid(_loading):
		_loading = null
		while not _queue.is_empty():
			var id := _queue[0]
			_queue.remove_at(0)
			if not ResourceLoader.exists(chunk_path(id)):
				if not _missing.has(id):
					push_error("ChunkStreamer: no chunk data for %s (%s)" % [id, chunk_path(id)])
				_missing[id] = true
				continue
			_loading = TerrainChunk.new()
			_loading.begin(id, chunk_path(id), self, chunks_parent)
			break
		if _loading == null:
			return ""
	var chunk := _loading
	if _nav_jobs != null:
		# P24b: the chunk's own steps are done; its navigation follows, one step at a time.
		var nav_what := _nav_step(chunk)
		if (_nav_jobs as Array).is_empty():
			_nav_jobs = null
			_finish_load(chunk)
		return nav_what if nav_what != "" else "done"
	var what := chunk.step()
	if chunk.done:
		_nav_begin(chunk)
		if (_nav_jobs as Array).is_empty():
			_nav_jobs = null
			_finish_load(chunk)
		return what if what != "" else "done"
	if chunk.aborted:
		_loading = null
		_load_failed(chunk.chunk_id)
		chunk.abort()
		return "aborted"
	return what


## A chunk's own load failed: missing for good when it has no data (or failed LOAD_RETRIES times
## already), else tried again after LOAD_RETRY_S.
func _load_failed(id: String) -> void:
	var tries := int((_retry.get(id, [0.0, 0]) as Array)[1]) + 1
	if tries > LOAD_RETRIES or not ResourceLoader.exists(chunk_path(id)):
		_retry.erase(id)
		_missing[id] = true
		return
	_retry[id] = [_clock + LOAD_RETRY_S, tries]


## A failed chunk whose wait is over may be queued again (the queue is worked out afresh).
func _retry_due() -> void:
	for id: String in _retry:
		var row: Array = _retry[id]
		if float(row[0]) >= 0.0 and _clock >= float(row[0]):
			row[0] = -1.0
			_dirty = true


func _finish_load(chunk: TerrainChunk) -> void:
	_loading = null
	var id := chunk.chunk_id
	_loaded[id] = chunk
	_retry.erase(id)
	loads += 1
	load_counts[id] = int(load_counts.get(id, 0)) + 1
	if _unloaded_at.has(id) and _clock - float(_unloaded_at[id]) < THRASH_WINDOW_S:
		thrash += 1
	max_loaded = maxi(max_loaded, _loaded.size())
	_dirty = true
	LandSettings.on_chunk_loaded(chunk)
	chunk_loaded.emit(id)
	Events.world_chunk_loaded.emit(id)


func _unload_step() -> String:
	var u: Dictionary = _unloading[0]
	var id := str(u.id)
	var node: Variant = u.node
	if int(u.stage) == 0:
		u.stage = 1
		chunk_unloading.emit(id)
		Events.world_chunk_unloading.emit(id)
		if node != null and is_instance_valid(node):
			(node as TerrainChunk).free_props()
		if nav_maps != null:
			nav_maps.remove_chunk(id)   # P24b: the regions go with the props
		return "unload_props"
	_unloading.remove_at(0)
	if node != null and is_instance_valid(node):
		(node as TerrainChunk).leave_tree()   # (Dgate: its name free at once for a load of it this same frame)
		(node as Node).queue_free()
	unloads += 1
	_unloaded_at[id] = _clock
	_dirty = true
	chunk_unloaded.emit(id)
	Events.world_chunk_unloaded.emit(id)
	return "unload"


## The chunk being loaded is not in the tree until its mesh step: it goes with the streamer (a
## level leaving, the game quitting) instead of being left behind. P24b: so do the navigation maps
## and their regions (a navmesh load still in flight is taken first).
func _exit_tree() -> void:
	_settle_nav()
	if _loading != null and is_instance_valid(_loading) and not _loading.is_inside_tree():
		_loading.settle()
		_loading.free()
		_loading = null
	if nav_maps != null:
		nav_maps.free_all()   # P24b: the maps and every region go with the streamer


## Frees every chunk now (tests; a level leaving needs nothing: the chunks are its children).
func clear() -> void:
	for id: String in _loaded:
		var n: Variant = _loaded[id]
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_loaded.clear()
	for u: Dictionary in _unloading:
		if u.node != null and is_instance_valid(u.node):
			(u.node as Node).queue_free()
	_unloading.clear()
	if _loading != null and is_instance_valid(_loading):
		_abandon_nav(_loading.chunk_id)
		_loading.abort()
	_loading = null
	if nav_maps != null:
		nav_maps.remove_all_chunks()
	_queue = PackedStringArray()
	_focus = Vector3.INF
	_focus_cell = Vector2i(-1000000, -1000000)
	_dirty = true


# --------------------------------------------------------------------------- navigation (P24b)

## The loading chunk's own steps are done: its links join their layer's maps now, and its navmeshes
## (ChunkData.nav, ascending bits) become the jobs of the next steps.
func _nav_begin(chunk: TerrainChunk) -> void:
	var jobs: Array = []
	if nav_maps != null and nav_maps.has_maps() and chunk.data != null:
		if chunk.props_root != null and is_instance_valid(chunk.props_root):
			for n in chunk.props_root.find_children("*", "NavigationLink3D", true, false):
				nav_maps.assign_link(chunk.chunk_id, n as NavigationLink3D)
		var bits: Array = chunk.data.nav.keys()
		bits.sort()
		for b: Variant in bits:
			var bit := int(b)
			if nav_maps.layer_of(bit) > 0:
				jobs.append({"bit": bit, "path": str(chunk.data.nav[b]), "mesh": null, "requested": false})
	_nav_jobs = jobs


## One navigation step of the loading chunk: its next navmesh's load (or threaded request), else its
## region's add. "wait" while a threaded load runs.
func _nav_step(chunk: TerrainChunk) -> String:
	var jobs: Array = _nav_jobs
	if jobs.is_empty():
		return ""
	var job: Dictionary = jobs[0]
	var path := str(job.path)
	if job.mesh == null:
		if not ResourceLoader.exists(path):
			push_error("ChunkStreamer: %s names a missing navmesh %s" % [chunk.chunk_id, path])
			jobs.remove_at(0)
			return "nav_load"
		if deterministic:
			job.mesh = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE) as NavigationMesh
			if job.mesh == null:
				push_error("ChunkStreamer: %s is not a NavigationMesh" % path)
				jobs.remove_at(0)
			return "nav_load"
		if not bool(job.requested):
			job.requested = true
			if ResourceLoader.load_threaded_request(path, "", false, ResourceLoader.CACHE_MODE_REUSE) != OK:
				push_error("ChunkStreamer: cannot request navmesh %s" % path)
				jobs.remove_at(0)
			return "nav_request"
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return "wait"
		job.mesh = ResourceLoader.load_threaded_get(path) as NavigationMesh
		job.requested = false
		if job.mesh == null:
			push_error("ChunkStreamer: %s is not a NavigationMesh" % path)
			jobs.remove_at(0)
		return "nav_load"
	nav_maps.add_region(chunk.chunk_id, int(job.bit), job.mesh as NavigationMesh, Transform3D(Basis(), chunk.data.origin))
	jobs.remove_at(0)
	return "nav_add"


## Takes a threaded navmesh load still in flight (a load abandoned, the streamer leaving).
func _settle_nav() -> void:
	if _nav_jobs == null:
		return
	for job: Dictionary in _nav_jobs:
		if bool(job.requested) and ResourceLoader.load_threaded_get_status(str(job.path)) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(str(job.path))
			job.requested = false


## An abandoned load: its threaded navmesh load taken, its regions freed, no jobs left.
func _abandon_nav(chunk_id: String) -> void:
	_settle_nav()
	_nav_jobs = null
	if nav_maps != null:
		nav_maps.remove_chunk(chunk_id)

