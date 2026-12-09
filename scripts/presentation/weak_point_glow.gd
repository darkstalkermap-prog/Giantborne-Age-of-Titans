class_name WeakPointGlow
extends Node3D
## HUNT1 (docs/systems/HUNT1.md, finding 9): a titan's weak point glowing while his opening lasts - a soft gold halo
## and a bright core, billboards drawn over the body (no depth test, so a plate behind his shin's edge still shows),
## pulsing (PULSE_HZ). Presentation only: ui/hud/weak_point_prompt.gd places it each frame at the plate's anchor
## (TitanEnemy.hunt1_opening) and sizes it to the titan (size_for). No model or texture of the titan is touched.

const PULSE_HZ := 2.2
const HALO := Color(1.0, 0.72, 0.22, 0.75)
const CORE := Color(1.0, 0.95, 0.7, 0.95)

var _halo: MeshInstance3D
var _core: MeshInstance3D
var _t := 0.0
var _size := 2.0


func _ready() -> void:
	_halo = _quad(HALO, 1.0)
	_core = _quad(CORE, 0.38)
	add_child(_halo)
	add_child(_core)
	visible = false


static func _texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.55))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _quad(color: Color, scale_k: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * scale_k
	m.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true   # (the pulse scales the node)
	mat.no_depth_test = true
	mat.albedo_color = color
	mat.albedo_texture = _texture()
	mat.render_priority = 10
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## The glow's width for a titan `height_m` tall: a plate and its rim, about a sixth of him (at least 2.5 m).
static func size_for(height_m: float) -> float:
	return maxf(2.5, height_m * 0.16)


## Shows the glow at `at` (world space), `size_m` wide; hide() takes it away.
func show_at(at: Vector3, size_m: float) -> void:
	global_position = at
	_size = size_m
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_t += minf(delta, 0.1)
	var k := 0.5 + 0.5 * sin(_t * TAU * PULSE_HZ)
	_halo.scale = Vector3.ONE * _size * (1.0 + 0.25 * k)
	_core.scale = Vector3.ONE * _size * (0.9 + 0.2 * k)
	(_halo.material_override as StandardMaterial3D).albedo_color.a = HALO.a * (0.6 + 0.4 * k)


## The pulse's phase now (0..1; tests).
func pulse() -> float:
	return 0.5 + 0.5 * sin(_t * TAU * PULSE_HZ)
