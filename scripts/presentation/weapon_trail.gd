class_name WeaponTrail
extends MeshInstance3D
## Play 1: the giant's weapon leaves a faint smear through the blow - a ribbon over the weapon's outer part
## (from INNER of its length to the tip) through the places it passed in the last LIFE_S, fading toward the oldest,
## drawn while a weapon swing is in its blow (ACTIVE) and for TAIL of its recovery - so the speed through the hit
## reads. One ImmediateMesh, rebuilt only while there is something to draw. Presentation only: the tested sweep is
## the action's; nothing reads this.

const LIFE_S := 0.11
const MAX_SAMPLES := 14
const INNER := 0.45
const TAIL := 0.12
const COLOR := Color(0.98, 0.95, 0.88, 0.24)

var rig: SkinnedRig
var _im := ImmediateMesh.new()
var _samples: Array = []   ## [time s, inner point, tip] oldest first
var _clock := 0.0   ## game time (the frames' deltas: a slow frame or a pause ages nothing it should not)


func _init(p_rig: SkinnedRig = null) -> void:
	rig = p_rig
	name = "WeaponTrail"


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # DESK1: the colours are screen colours (Forward+ converts them)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material_override = m
	visible = false
	if rig != null:
		rig.posed.connect(_on_posed)


## True while the rig's swing is in its blow (or the first TAIL of its recovery).
static func swinging(s: Dictionary) -> bool:
	var action: ActionDef = s.get("action")
	if action == null or action.hit_shape != "weapon_arc":
		return false
	var phase := int(s.get("phase", ActionDef.Phase.NONE))
	return phase == ActionDef.Phase.ACTIVE or (phase == ActionDef.Phase.RECOVERY and float(s.get("phase_fraction", 1.0)) < TAIL)


## How many places the ribbon holds now (tests).
func sample_count() -> int:
	return _samples.size()


func _process(delta: float) -> void:
	_clock += delta


func _on_posed() -> void:
	var now := _clock
	if swinging(rig.rig_state()):
		var seg := rig.visible_weapon_segment()
		if seg.size() == 2:
			var grip: Vector3 = seg[0]
			var tip: Vector3 = seg[1]
			_samples.append([now, grip.lerp(tip, INNER), tip])
	while not _samples.is_empty() and (now - float(_samples[0][0]) > LIFE_S or _samples.size() > MAX_SAMPLES):
		_samples.pop_front()
	_rebuild(now)


func _rebuild(now: float) -> void:
	if _samples.size() < 2:
		if visible:
			_im.clear_surfaces()
			visible = false
		return
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _samples.size()
	for i in n:
		var smp: Array = _samples[i]
		var fade := clampf(1.0 - (now - float(smp[0])) / LIFE_S, 0.0, 1.0) * float(i) / float(n - 1)
		_im.surface_set_color(Color(COLOR.r, COLOR.g, COLOR.b, COLOR.a * fade * 0.35))   # (the inner edge, fainter)
		_im.surface_add_vertex(smp[1])
		_im.surface_set_color(Color(COLOR.r, COLOR.g, COLOR.b, COLOR.a * fade))
		_im.surface_add_vertex(smp[2])
	_im.surface_end()
	visible = true
