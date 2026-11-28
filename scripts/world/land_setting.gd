class_name LandSetting
extends Node3D
## E5 (decisions E5-3, E5-5): a place's setting made at load (RockKit: no file, no world data) - rock, works and things
## of a man's size that the coarse terrain cannot draw, laid on the ground (WorldRoot.height_at) a group a frame once
## the chunks under it are loaded; the meshes are kept for the run (the same numbers every time). Nothing solid and
## nothing the simulation reads. A subclass names its GROUPS, the point its ground must be loaded at (PROBE) and
## builds each group (_build). LandSettings adds them where their chunk loads. Presentation only.

const STONE := Color(0.43, 0.42, 0.4)
const STONE_WARM := Color(0.45, 0.42, 0.38)
const DARK := Color(0.3, 0.3, 0.31)

static var _meshes: Dictionary = {}
static var _material: Material = null

var built: PackedStringArray = []
var _world: WorldRoot = null


func _ready() -> void:
	global_transform = Transform3D.IDENTITY
	_world = get_tree().get_first_node_in_group(WorldRoot.WORLD_GROUP) as WorldRoot


func groups() -> PackedStringArray:
	return PackedStringArray()


## The points whose ground must be loaded before the setting is laid.
func probes() -> Array:
	return []


func _process(_delta: float) -> void:
	for g: String in groups():
		if g in built:
			continue
		var key := "%s/%s" % [name, g]
		if not _meshes.has(key):
			if _world == null:
				return
			for p: Vector2 in probes():
				if is_nan(_ground(p)):
					return
			_meshes[key] = _build(g)
		_add(g, _meshes[key])
		built.append(g)
		return   # one group a frame
	set_process(false)


func done() -> bool:
	return built.size() == groups().size()


func _build(_g: String) -> ArrayMesh:
	return null


## How a group is drawn: (far, shadows) - a small group fades nearer and casts none if `shadow` is false.
func _style(_g: String) -> Array:
	return [1600.0, true]


func _add(g: String, mesh: ArrayMesh) -> void:
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = g.capitalize()
	mi.mesh = mesh
	mi.material_override = material()
	var st := _style(g)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(st[1]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = float(st[0])
	add_child(mi)


static func material() -> Material:
	if _material == null:
		_material = load("res://assets/world/shared/mat_frost_stone.tres") as Material
	return _material


func _ground(xz: Vector2) -> float:
	return _world.height_at(Vector3(xz.x, 0.0, xz.y)) if _world != null else NAN


func _h(x: float, z: float, fallback := 175.0) -> float:
	var h := _ground(Vector2(x, z))
	return fallback if is_nan(h) else h


## Where the ground first rises `rise` m over its height at `from` going from `from` along `dir` (at most `reach` m).
func _foot(from: Vector2, dir: Vector2, rise := 8.0, reach := 70.0) -> Vector2:
	var base := _h(from.x, from.y)
	var d := 0.0
	while d < reach:
		var p := from + dir * d
		if _h(p.x, p.y) > base + rise:
			return p
		d += 2.0
	return from + dir * reach
