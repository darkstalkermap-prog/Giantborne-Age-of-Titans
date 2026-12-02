class_name MantleSway
extends Node
## H2 (decision H2-4): the Hollow Titan's mantle swings (presentation only). The mantle is one rigid sheet on his
## spine_03 (HollowModel._mantle); this node under it runs a damped pendulum of its hem in the mantle's own space -
## driven by the top's acceleration (his steps, turns, blows and his fall) and gravity's pull as he leans - and hands
## the shader (mantle_sway.gdshader) the hem's swing, which the cloth bends into from the top down. Fixed-step (STEP_HZ)
## so it swings alike at any frame rate; the hem never swings forward into his legs past FRONT_MAX (his front is +Z
## of the mantle's space), nor further than MAX_SWING anywhere.

const STEP_HZ := 60.0
const MAX_STEPS := 6
## The pendulum's natural frequency (rad/s), its damping ratio, and how much of the top's acceleration it feels.
const OMEGA := 2.2
const DAMPING := 0.45
const INERTIA := 0.6
## The hem's reach in the mesh's units: forward, and in every other way.
const FRONT_MAX := 0.6
const MAX_SWING := 5.0

var material: ShaderMaterial = null
var swing := Vector3.ZERO
var _vel := Vector3.ZERO
var _acc := 0.0
var _time := 0.0
var _prev_pos := Vector3.INF
var _prev_vel := Vector3.ZERO
var steps := 0


func _process(delta: float) -> void:
	var mi := get_parent() as MeshInstance3D
	if mi == null or material == null or not mi.is_inside_tree():
		return
	var xf := mi.global_transform
	var pos := xf.origin
	if not _prev_pos.is_finite() or pos.distance_to(_prev_pos) > 40.0:
		_prev_pos = pos
		_prev_vel = Vector3.ZERO
		swing = Vector3.ZERO
		_vel = Vector3.ZERO
	var h := 1.0 / STEP_HZ
	_acc = minf(_acc + maxf(delta, 0.0), h * MAX_STEPS)
	var n := int(floor(_acc / h))
	if n > 0:
		_acc -= float(n) * h
		var frame_vel := (pos - _prev_pos) / maxf(float(n) * h, 1e-4)
		var accel_world := (frame_vel - _prev_vel) / maxf(float(n) * h, 1e-4)
		_prev_vel = frame_vel
		_prev_pos = pos
		var inv := xf.basis.inverse()
		var scale := xf.basis.get_scale().x
		# into the mantle's own units: a move of the top backwards in space swings the hem forward, and gravity leans
		var drive := inv * (-accel_world * INERTIA) / maxf(scale, 1e-4) * 0.04
		var down := inv * Vector3.DOWN
		drive += Vector3(down.x, 0.0, down.z) * 6.0
		for i in n:
			_time += h
			var a := drive - swing * OMEGA * OMEGA - _vel * 2.0 * DAMPING * OMEGA
			_vel += a * h
			swing += _vel * h
			swing.y = 0.0
			swing.z = minf(swing.z, FRONT_MAX)
			swing = swing.limit_length(MAX_SWING)
			steps += 1
	material.set_shader_parameter("swing", swing)
	material.set_shader_parameter("ripple_time", _time)
