class_name GrassField
extends Node3D
## WORLD1: grass, tufts and flowers round the camera (the Valley and the Old Kingdom; LevelRoot.RUNTIME_NODES makes
## one). Four MultiMeshes (the nature builder's grass, tufts, yellow and white flower cards: nature_grass.gdshader,
## which shrinks them away toward FADE_M so the edge never pops), filled from CELL_M cells within RADIUS_M of the
## camera and refilled only when the camera crosses into another cell (each cell's instances are made once and kept:
## a cell's place, seeded by its coordinates, is the same every time - the same grass stands where it stood).
## Where it grows: on the Valley, the grass of its ground mask (ValleyNature: none on roads, dirt, paving, less on the
## forest floor); in the world, the "soft" surface cells of the streamed chunks, not on steep ground, at the chunk's
## height. density (the render preset's nature.grass, LevelRoot._apply_nature) scales the count; 0 hides it all.

const GROUP := "grass_field"
const CELL_M := 8.0
const RADIUS_M := 40.0
## Clumps per square metre at density 1, and each kind's share.
const PER_M2 := 0.3
const KINDS := {"grass": 0.62, "tufts": 0.26, "flowers_yellow": 0.07, "flowers_white": 0.05}
const MESH_DIR := "res://assets/world/nature/meshes/"
const MASK_PATH := "res://assets/world/nature/valley/valley_mask.res"
## The mask's rectangle and texel (tools/world/valley_nature.gd MASK_RECT, MASK_PX_M; tests/unit/test_nature_look.gd
## keeps them equal).
const MASK_RECT := Rect2(-212, -212, 432, 424)
const MASK_PX_M := 1.0
## The most cells kept (a long walk drops the oldest).
const CACHE_CELLS := 600
## Ground steeper than this (rise per metre) grows none (the world).
const MAX_SLOPE := 0.55

var density := 0.0
## Grass everywhere on flat ground at height 0 (the title's backdrop), with no mask or world to ask.
var everywhere := false
var _mask: Image = null
var _world: Node = null
var _mmis := {}
var _cells := {}          # Vector2i -> {kind: PackedFloat32Array}
var _centre := Vector2i(1 << 30, 0)
var _dirty := true


func _ready() -> void:
	add_to_group(GROUP)
	var p := get_parent()
	if p != null and p.has_method("height_at") and p.has_method("surface_at"):
		_world = p
	elif ResourceLoader.exists(MASK_PATH):
		_mask = load(MASK_PATH) as Image
	for kind: String in KINDS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = load(MESH_DIR + kind + ".res") as Mesh
		var mmi := MultiMeshInstance3D.new()
		mmi.name = kind.to_pascal_case()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = RADIUS_M + CELL_M
		add_child(mmi)
		_mmis[kind] = mmi
	var applied: Variant = p.get("applied_graphics") if p != null else null
	if typeof(applied) == TYPE_DICTIONARY:
		set_density(float(((applied as Dictionary).get("nature", {}) as Dictionary).get("grass", 0.0)))
	else:
		set_density(density)


## The grass's density (0: none).
func set_density(d: float) -> void:
	if is_equal_approx(d, density) and not _dirty:
		return
	density = maxf(d, 0.0)
	_cells.clear()
	_dirty = true
	visible = density > 0.0
	set_process(density > 0.0)


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var p := cam.global_position
	var c := Vector2i(floori(p.x / CELL_M), floori(p.z / CELL_M))
	if c == _centre and not _dirty:
		return
	_centre = c
	_dirty = false
	# PERF3: at most NEW_CELLS_PER_FRAME new cells a frame (the rest on the next frames: the cells the camera comes
	# into lie at the field's faded edge); the first fill, with nothing made yet, all at once
	refill(p, -1 if _cells.is_empty() else NEW_CELLS_PER_FRAME)


## PERF3: the most cells refill() makes in one call from _process (each asks the ground's height and surface about
## 20-60 times: a row of 11 new cells as the camera crossed into a cell took 4-11 ms of one frame natively, the whole
## field after the cache was emptied 35 ms).
const NEW_CELLS_PER_FRAME := 4


## Fills the MultiMeshes round `at` (the camera; tests call it), making at most `new_cells` cells not made yet (-1: every
## one, nearest first; the others wait for the next refill).
func refill(at: Vector3, new_cells := -1) -> void:
	var c := Vector2i(floori(at.x / CELL_M), floori(at.z / CELL_M))
	var reach := int(ceil(RADIUS_M / CELL_M))
	var bufs := {}
	for kind: String in KINDS:
		bufs[kind] = PackedFloat32Array()
	var pending := false
	var cells: Array = []
	var missing: Array = []
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var cell := c + Vector2i(dx, dz)
			var mid := (Vector2(cell) + Vector2(0.5, 0.5)) * CELL_M
			var d := mid.distance_to(Vector2(at.x, at.z))
			if d > RADIUS_M + CELL_M * 0.71:
				continue
			cells.append(cell)
			if not _cells.has(cell):
				missing.append([d, cell])
	missing.sort()
	var made_now := 0
	for pair: Array in missing:
		if new_cells >= 0 and made_now >= new_cells:
			pending = true   # (made on the next refill)
			break
		var made: Variant = cell_instances(pair[1])
		made_now += 1
		if made == null:
			pending = true   # (its chunk not loaded yet: asked again on the next refill)
			continue
		_cells[pair[1]] = made
	for cell: Vector2i in cells:
		var made: Variant = _cells.get(cell)
		if made == null:
			continue
		for kind: String in KINDS:
			# (packed arrays are copied on write: append to the dictionary's own)
			var buf: PackedFloat32Array = bufs[kind]
			buf.append_array((made as Dictionary)[kind])
			bufs[kind] = buf
	if _cells.size() > CACHE_CELLS:
		# PERF3: the cells far from the camera go (emptying them all made the whole field again in one frame)
		for cell: Vector2i in _cells.keys():
			if maxi(absi(cell.x - c.x), absi(cell.y - c.y)) > reach * 2:
				_cells.erase(cell)
		if _cells.size() > CACHE_CELLS:
			_cells.clear()
	for kind: String in KINDS:
		var mm := (_mmis[kind] as MultiMeshInstance3D).multimesh
		var buf: PackedFloat32Array = bufs[kind]
		mm.instance_count = 0
		mm.instance_count = buf.size() / 12
		if buf.size() > 0:
			mm.buffer = buf
	_dirty = pending


## One cell's instances per kind (TRANSFORM_3D buffers), or null when the world under it is not loaded.
func cell_instances(cell: Vector2i) -> Variant:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell) ^ 0x5eed
	var out := {}
	for kind: String in KINDS:
		out[kind] = PackedFloat32Array()
	var n := int(round(CELL_M * CELL_M * PER_M2 * density))
	for i in n:
		var x := (float(cell.x) + rng.randf()) * CELL_M
		var z := (float(cell.y) + rng.randf()) * CELL_M
		var pick := rng.randf()
		var yaw := rng.randf() * TAU
		var s := rng.randf_range(0.9, 1.6)
		var keep := rng.randf()
		var g: Variant = grows(x, z)
		if g == null:
			return null
		if keep >= float(g[0]):
			continue
		var kind := "grass"
		var acc := 0.0
		for k: String in KINDS:
			acc += float(KINDS[k])
			if pick <= acc:
				kind = k
				break
		if kind.begins_with("flowers") and float(g[0]) < 0.8:
			kind = "tufts"
		var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
		var arr: PackedFloat32Array = out[kind]
		arr.append_array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, float(g[1]), b.x.z, b.y.z, b.z.z, z])
		out[kind] = arr
	return out


## [how much grows at (x, z) (0..1), the ground's height], or null when the ground there is not known yet.
func grows(x: float, z: float) -> Variant:
	if _world != null:
		var pos := Vector3(x, 0.0, z)
		var h := float(_world.call("height_at", pos))
		if is_nan(h):
			return null
		if str(_world.call("surface_at", pos)) != "soft":
			return [0.0, h]
		var hx := float(_world.call("height_at", pos + Vector3(1.0, 0.0, 0.0)))
		var hz := float(_world.call("height_at", pos + Vector3(0.0, 0.0, 1.0)))
		if not is_nan(hx) and not is_nan(hz) and maxf(absf(hx - h), absf(hz - h)) > MAX_SLOPE:
			return [0.0, h]
		return [1.0, h]
	if _mask != null:
		var m := mask_at(_mask, x, z)
		var grass := clampf(1.0 - m.r - m.g - m.b - m.a, 0.0, 1.0)
		return [grass + m.b * 0.25, 0.0]
	return [1.0 if everywhere else 0.0, 0.0]


## The Valley mask's weights at (x, z): Color(road, dirt, forest, paving) (0 off the mask).
static func mask_at(img: Image, x: float, z: float) -> Color:
	var px := Vector2i(int(floor((x - MASK_RECT.position.x) / MASK_PX_M)), int(floor((z - MASK_RECT.position.y) / MASK_PX_M)))
	if img == null or px.x < 0 or px.y < 0 or px.x >= img.get_width() or px.y >= img.get_height():
		return Color(0, 0, 0, 0)
	return img.get_pixelv(px)
