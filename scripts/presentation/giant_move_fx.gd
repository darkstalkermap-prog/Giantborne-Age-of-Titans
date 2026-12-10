class_name GiantMoveFx
extends Node3D
## LATE1 (docs/systems/LATE1.md, decision A): the spectacle of the giant's two late moves, drawn where they strike.
## Presentation only (nothing in the simulation reads it); a child of the giant (GiantPlayer._ready).
##
##   * "fissure" (Skyfall Leap): as he lands (Events.area_pulse of an action whose giant_fx is "fissure"), the ground
##     splits round him - FISSURE_CRACKS jagged cracks running out from his feet to the blow's edge, dark with a
##     glowing core, laid on the ground by rays - with a ring of dust and a shock ring; they close over FISSURE_S.
##   * "sky_bolts" (Wrath of the Heavens): every foe the move strikes (Events.hit_resolved of the giant's hit) is struck
##     by a bolt from the sky - a titan (a body with plates) by TITAN_BOLTS, one after another - and, as he roars,
##     a few more bolts fall on the open ground round him (SPARE_BOLTS) so the sky itself answers.
## Counters for tests: fissures_drawn, bolts_drawn.

const FISSURE_CRACKS := 9
const FISSURE_S := 7.0
const CRACK_DARK := Color(0.10, 0.08, 0.07)
const CRACK_GLOW := Color(0.95, 0.42, 0.12)
const TITAN_BOLTS := 3
const SPARE_BOLTS := 6
const BOLT_SKY_M := 150.0
const BOLT_GAP_S := 0.14

var player: GiantPlayer = null
var fissures_drawn := 0
var bolts_drawn := 0
## Bolts waiting their turn: [[seconds left, ground point, seed]].
var _queue: Array = []
var _fading: Array = []   ## [[MeshInstance3D, StandardMaterial3D, seconds left]]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 9091
	top_level = true
	Events.area_pulse.connect(_on_area_pulse)
	Events.hit_resolved.connect(_on_hit_resolved)


func _exit_tree() -> void:
	for pair: Array in [[Events.area_pulse, _on_area_pulse], [Events.hit_resolved, _on_hit_resolved]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])


## The giant_fx of action `id` ("" = none).
static func fx_of(id: String) -> String:
	var a := GameData.get_action(id)
	return str(a.param("giant_fx", "")) if a != null else ""


func _mine(actor_id: String) -> bool:
	return player != null and is_instance_valid(player) and player.entity != null and actor_id == player.entity.entity_id


func _on_area_pulse(_tick: int, actor_id: String, action_id: String, center: Vector3, radius: float) -> void:
	if not _mine(actor_id):
		return
	match fx_of(action_id):
		"fissure":
			fissure(center, radius)
		"sky_bolts":
			for i in SPARE_BOLTS:
				var a := _rng.randf() * TAU
				var r := _rng.randf_range(0.35, 0.95) * radius
				_queue.append([0.05 + float(i) * BOLT_GAP_S * 1.5, center + Vector3(cos(a) * r, 0.0, sin(a) * r),
					_rng.randi()])


func _on_hit_resolved(_tick: int, result: HitResult) -> void:
	if result == null or result.event == null or not _mine(result.event.attacker_id):
		return
	if fx_of(result.event.action_id) != "sky_bolts":
		return
	var t := Sim.get_entity(result.event.target_id)
	var at := result.event.hit_point
	var n := 1
	if t != null and t.actor is Node3D:
		at = (t.actor as Node3D).global_position
		n = TITAN_BOLTS if t.plates != null else 1
	for i in n:
		_queue.append([float(i) * BOLT_GAP_S, at + Vector3(_rng.randf_range(-2, 2), 0.0, _rng.randf_range(-2, 2)),
			_rng.randi()])


## The ground split round `center` out to `radius`: cracks laid on the ground, dust and a shock ring.
func fissure(center: Vector3, radius: float) -> void:
	fissures_drawn += 1
	if not is_inside_tree():
		return
	var mesh := _crack_mesh(center, radius)
	if mesh != null:
		var mi := MeshInstance3D.new()
		mi.name = "Fissure"
		mi.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		add_child(mi)
		mi.global_transform = Transform3D.IDENTITY
		_fading.append([mi, mat, FISSURE_S])
	DustBurst.puff(self, center, radius * 0.45, 26, radius * 0.45)
	for k in 6:
		var a := TAU * float(k) / 6.0 + _rng.randf_range(-0.3, 0.3)
		DustBurst.puff(self, center + Vector3(cos(a), 0.0, sin(a)) * radius * 0.75, radius * 0.25, 10, radius * 0.25)
	StormFx.shock_ring(self, center, radius, 0.8)


## The cracks as one mesh in world space: each a jagged line from the giant's feet outwards, a dark wide strip with a
## glowing narrow one inside, each point dropped onto the ground under it.
func _crack_mesh(center: Vector3, radius: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := clampf(radius / 12.0, 0.8, 3.0)
	for k in FISSURE_CRACKS:
		var a := TAU * float(k) / float(FISSURE_CRACKS) + _rng.randf_range(-0.25, 0.25)
		var pts := PackedVector3Array()
		var steps := 14
		var reach := radius * _rng.randf_range(0.8, 1.15)
		for i in steps + 1:
			var f := float(i) / float(steps)
			var wob := a + _rng.randf_range(-0.12, 0.12) * f
			var r := lerpf(radius * 0.12, reach, f)
			pts.append(_ground(center + Vector3(cos(wob) * r, 0.0, sin(wob) * r), center.y))
		_strip(st, pts, w * 1.6, CRACK_DARK, 0.25)
		_strip(st, pts, w * 0.35, CRACK_GLOW, 0.3)
	return st.commit()


## `p` dropped onto the world under it (its own height `fallback` when nothing is there).
func _ground(p: Vector3, fallback: float) -> Vector3:
	if not is_inside_tree():
		return Vector3(p.x, fallback, p.z)
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, fallback + 30.0, p.z), Vector3(p.x, fallback - 40.0, p.z),
		HitQueryAdapter.LAYER_WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return Vector3(p.x, (hit.position as Vector3).y if not hit.is_empty() else fallback, p.z)


## A flat ribbon along `pts`, `width` wide at its start narrowing to a third, `lift` over the ground: one side
## vector per point (the mean of its two segments' sides), so the jagged line bends without gaps or overlaps.
static func _strip(st: SurfaceTool, pts: PackedVector3Array, width: float, c: Color, lift: float) -> void:
	var n := pts.size()
	if n < 2:
		return
	var sides: Array[Vector3] = []
	for i in n:
		var d0 := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		var d := Vector3(d0.x, 0.0, d0.z).normalized()
		var w := width * lerpf(1.0, 0.3, float(i) / float(n - 1)) * 0.5
		sides.append(Vector3(-d.z, 0.0, d.x) * w)
	for i in n - 1:
		var a := pts[i] + Vector3.UP * lift
		var b := pts[i + 1] + Vector3.UP * lift
		var v := [a + sides[i], a - sides[i], b - sides[i + 1], b + sides[i + 1]]
		st.set_color(c)
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v[idx])


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	for i in range(_queue.size() - 1, -1, -1):
		var q: Array = _queue[i]
		q[0] = float(q[0]) - delta
		if float(q[0]) <= 0.0:
			_queue.remove_at(i)
			_bolt(q[1] as Vector3, int(q[2]))
	for i in range(_fading.size() - 1, -1, -1):
		var f: Array = _fading[i]
		f[2] = float(f[2]) - delta
		var mi := f[0] as MeshInstance3D
		if not is_instance_valid(mi):
			_fading.remove_at(i)
			continue
		(f[1] as StandardMaterial3D).albedo_color.a = clampf(float(f[2]) / 2.0, 0.0, 1.0)
		if float(f[2]) <= 0.0:
			mi.queue_free()
			_fading.remove_at(i)


func _bolt(ground: Vector3, seed: int) -> void:
	bolts_drawn += 1
	var at := _ground(ground, ground.y)
	var top := at + Vector3(_rng.randf_range(-20.0, 20.0), BOLT_SKY_M, _rng.randf_range(-20.0, 20.0))
	StormFx.bolt(self, top, at, seed, 0.36, 6.0 if bolts_drawn % 3 == 0 else 0.0, 2.2)
	DustBurst.puff(self, at, 6.0, 12, 8.0)
