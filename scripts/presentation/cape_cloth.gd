class_name CapeCloth
extends RefCounted
## H2 (decision H2-4): the cape's cloth - a small fixed-step verlet sheet (presentation only). The cape's leaf
## chains (`cape_l`, `cape_c`, `cape_r`: three bones each under spine_03) are its columns, a particle at each joint
## and one at each tip; the top row is pinned where the body carries it. Every particle feels:
##   * gravity - the giant's own pull in the air (his stage's gravity_mps2 x CAPE_GRAVITY_MULT), so the cloth falls
##     with him when he jumps and rides up a little as he comes down harder (PlayerMotor.FALL_GRAVITY_MULT);
##   * the air: drag toward the wind (AIR_DRAG; a breeze with slow gusts, WIND_MPS) - running lifts the cape;
##   * the cloth's own damping of its motion against the body (REL_DAMP): a swing settles, the run's lift does not;
##   * a soft pull toward the drape the body carries it in (SHAPE_K): it keeps its line on the back and follows a lean.
## Then, a few times a step: the joints' lengths (no stretch, ever: the last pass is exact from the pinned top), the
## rows' widths (the cloth neither tears apart nor stretches across; it may bunch), the body's capsules (the back,
## the hips, the thighs, the calves: pushed out to their surface) and a plane through the top it may not swing in
## front of (FRONT_SLACK_DEG past its drape).
##
## Framerate-independent: the cloth steps at STEP_HZ whatever the frame rate (60 fps, the Web's uneven frames, 144
## Hz), the pinned row and the drape moved within each frame by its share of the frame, and what a frame leaves
## over carried to the next; at most MAX_STEPS a frame (a hitch is not caught up). Scaled with the giant: lengths and
## radii are his (the skeleton's scale k), and every rate by his own time (k^-TIME_POW: a stage-10 cape swings as
## slowly as a bigger cloth would, not as a toy's). A step costs a few microseconds: 12 particles.

const STEP_HZ := 120.0
const MAX_STEPS := 12
const ITERATIONS := 3
const CAPE_GRAVITY_MULT := 1.15
## The share of the body's own move (the pinned row's) the cloth feels as inertia; the rest carries it along. A game
## giant starts, stops and bobs harder than a body could (stage 1 reaches a sprint in a quarter second): the whole of
## it would throw the cape to its limits on every step.
const INERTIA := 0.45
## ... and of its rise and fall (a run's bob, a jump's launch and landing: the cloth falls with him under the same
## pull, so less of it reads truer).
const INERTIA_UP := 0.15
## Stage-1 rates (1 / s, and 1 / s^2 for the shape's pull), scaled by k^-TIME_POW (k^-2 TIME_POW for SHAPE_K).
const AIR_DRAG := 1.6
const REL_DAMP := 7.0
const SHAPE_K := 14.0
const TIME_POW := 0.375
## The breeze (m/s, world) and how much its gusts add or take (a share, slow: GUST_HZ).
const WIND_MPS := 1.2
const WIND_DIR := Vector3(0.8, 0.0, 0.6)
const GUST := 0.25
const GUST_HZ := 0.13
## Rows may bunch to this share of their rest width and stretch to WIDTH_MAX of it.
const WIDTH_MIN := 0.55
const WIDTH_MAX := 1.04
## A column's reach over two links keeps at least this share of its rest (about 40 degrees of bend at a joint).
const BEND_MIN := 0.94
## How far past its drape a joint may swing toward the front (degrees about the top).
const FRONT_SLACK_DEG := 6.0
## The cloth's thickness off a collider (stage-1 metres).
const MARGIN := 0.035

## columns x rows of particles (a column a chain, root to tip).
var columns := 0
var rows := 0
var x := PackedVector3Array()      ## world positions now
var xp := PackedVector3Array()     ## ... a step ago
var seg := PackedFloat64Array()    ## per column, per link: rest length (stage-1 metres)
var width := PackedFloat64Array()  ## per row, per column pair (c, c+1): rest width (stage-1 metres)
var bend := PackedFloat64Array()   ## per column, per joint r: rest reach from r to r + 2 (stage-1 metres)
var steps := 0
var frames := 0
var _acc := 0.0
var _time := 0.0
var _prev_targets := PackedVector3Array()
var _ready := false


## Sizes the sheet from the rest pose (skeleton space, stage-1 metres): `rest[c][r]` the particles of column c.
func setup(rest: Array) -> void:
	columns = rest.size()
	rows = (rest[0] as PackedVector3Array).size() if columns > 0 else 0
	x.resize(columns * rows)
	xp.resize(columns * rows)
	seg.resize(columns * maxi(rows - 1, 0))
	width.resize(rows * maxi(columns - 1, 0))
	for c in columns:
		var col: PackedVector3Array = rest[c]
		for r in rows - 1:
			seg[c * (rows - 1) + r] = col[r].distance_to(col[r + 1])
	bend.resize(columns * maxi(rows - 2, 0))
	for c in columns:
		var col: PackedVector3Array = rest[c]
		for r in rows - 2:
			bend[c * (rows - 2) + r] = col[r].distance_to(col[r + 2])
	for r in rows:
		for c in columns - 1:
			width[r * (columns - 1) + c] = (rest[c] as PackedVector3Array)[r].distance_to((rest[c + 1] as PackedVector3Array)[r])
	_ready = false


func index(c: int, r: int) -> int:
	return c * rows + r


## Puts the cloth on its drape (`targets`, world), at rest.
func reset(targets: PackedVector3Array) -> void:
	x = targets.duplicate()
	xp = targets.duplicate()
	_prev_targets = targets.duplicate()
	_acc = 0.0
	_ready = true


## One frame of `delta` s: `targets` the drape the body carries the cloth in now (world, the top row pinned to it),
## `k` the giant's scale, `gravity` his pull (m/s^2), `front` his front (world, unit), `capsules` the body's
## [a, b, radius] (world). Returns the steps taken.
func advance(delta: float, targets: PackedVector3Array, k: float, gravity: float, front: Vector3, capsules: Array) -> int:
	if columns == 0 or rows < 2:
		return 0
	if not _ready or targets.size() != x.size():
		reset(targets)
		return 0
	frames += 1
	var h := 1.0 / STEP_HZ
	var dt := maxf(delta, 0.0)
	# the sim's clock runs up to `_acc` behind the frame's: a step at sim time t sees the drape interpolated (or a
	# little extrapolated back) between the last frame's and this frame's by t's place between their times
	_acc = minf(_acc + dt, h * MAX_STEPS)
	var n := int(floor(_acc / h + 1e-6))
	var behind0 := _acc   # how far the sim's clock is behind this frame's end before the steps
	_acc -= float(n) * h
	if n <= 0 or dt <= 0.0:
		_pin(targets)
		_lengths(k)
		_prev_targets = targets.duplicate()
		return 0
	var ts := pow(maxf(k, 0.01), -TIME_POW)
	var air := AIR_DRAG * ts
	var rel := REL_DAMP * ts
	var shape := SHAPE_K * ts * ts
	var g := Vector3(0.0, -gravity * CAPE_GRAVITY_MULT, 0.0)
	var cur := PackedVector3Array()
	cur.resize(x.size())
	var before := PackedVector3Array()
	before.resize(x.size())
	for s in n:
		# this step runs from sim time (behind0 - s h) to (behind0 - (s + 1) h) before the frame's end
		var f := 1.0 - (behind0 - float(s + 1) * h) / dt
		var f0 := 1.0 - (behind0 - float(s) * h) / dt
		_time += h
		var wind := WIND_DIR.normalized() * WIND_MPS * (1.0 + GUST * (0.6 * sin(TAU * GUST_HZ * _time)
			+ 0.4 * sin(TAU * GUST_HZ * 2.7 * _time + 1.3)))
		for i in x.size():
			cur[i] = _prev_targets[i].lerp(targets[i], f)
			before[i] = _prev_targets[i].lerp(targets[i], f0)
		# the body's own move this step (the pinned row's middle): all but INERTIA of it carries the cloth along
		var top_now := Vector3.ZERO
		var top_then := Vector3.ZERO
		for c in columns:
			top_now += cur[index(c, 0)]
			top_then += before[index(c, 0)]
		var body_move := (top_now - top_then) / float(columns)
		var shift := Vector3(body_move.x * (1.0 - INERTIA), body_move.y * (1.0 - INERTIA_UP), body_move.z * (1.0 - INERTIA))
		var shift_v := shift / h
		for c in columns:
			x[index(c, 0)] = cur[index(c, 0)]
			xp[index(c, 0)] = before[index(c, 0)]
			for r in range(1, rows):
				var i := index(c, r)
				x[i] += shift
				xp[i] += shift
				var v := (x[i] - xp[i]) / h
				var tv := (cur[i] - before[i]) / h - shift_v
				# the air sees his whole speed (v + shift_v); the cloth's damping its own swing against the drape
				var a := g + (wind - v - shift_v) * air - (v - tv) * rel + (cur[i] - x[i]) * shape
				xp[i] = x[i]
				x[i] = x[i] + v * h + a * h * h
		for it in ITERATIONS:
			_widths(k)
			_bends(k)
			_lengths(k)
			_collide(capsules, k)
			_front(cur, front)
			_cone(cur)
		steps += 1
	_lengths(k)   # exact from the pinned top: never stretched
	_prev_targets = targets.duplicate()
	return n


## The top row on the drape without a step (a frame shorter than a step).
func _pin(targets: PackedVector3Array) -> void:
	for c in columns:
		x[index(c, 0)] = targets[index(c, 0)]


func _lengths(k: float) -> void:
	for c in columns:
		for r in rows - 1:
			var i := index(c, r)
			var j := i + 1
			var d := x[j] - x[i]
			var l := d.length()
			if l < 1e-9:
				continue
			x[j] = x[i] + d * (seg[c * (rows - 1) + r] * k / l)


## A heavy cloth does not kink: two joints apart, a column keeps at least BEND_MIN of its rest reach (the lower one
## moved; the top row is pinned).
func _bends(k: float) -> void:
	for c in columns:
		for r in rows - 2:
			var i := index(c, r)
			var j := i + 2
			var d := x[j] - x[i]
			var l := d.length()
			var want := bend[c * maxi(rows - 2, 0) + r] * k * BEND_MIN
			if l >= want or l < 1e-9:
				continue
			if r == 0:
				x[j] = x[i] + d * (want / l)
			else:
				var corr := d * ((want - l) / l * 0.5)
				x[i] -= corr
				x[j] += corr


func _widths(k: float) -> void:
	for r in range(1, rows):
		for c in columns - 1:
			var i := index(c, r)
			var j := index(c + 1, r)
			var d := x[j] - x[i]
			var l := d.length()
			var w := width[r * (columns - 1) + c] * k
			if l < 1e-9:
				continue
			var want := clampf(l, w * WIDTH_MIN, w * WIDTH_MAX)
			if absf(want - l) < 1e-9:
				continue
			var corr := d * ((l - want) / l * 0.5)
			x[i] += corr
			x[j] -= corr


func _collide(capsules: Array, k: float) -> void:
	var margin := MARGIN * k
	for cap: Array in capsules:
		var a: Vector3 = cap[0]
		var b: Vector3 = cap[1]
		var rad: float = float(cap[2]) + margin
		var ab := b - a
		var ll := ab.length_squared()
		for c in columns:
			for r in range(1, rows):
				var i := index(c, r)
				var t := clampf((x[i] - a).dot(ab) / ll, 0.0, 1.0) if ll > 1e-12 else 0.0
				var q := a + ab * t
				var d := x[i] - q
				var dl := d.length()
				if dl < rad:
					var was := x[i]
					x[i] = q + (d / dl if dl > 1e-9 else Vector3.UP) * rad
					# H3: carried out, not thrown: the push moves the step-ago place too, so it adds no speed (in the
					# verlet step a push is a velocity of push / step: at stage 10 a back bending 7 cm into the cloth
					# threw it at 80 m/s, up over his shoulders for a frame or two at a jump's crouch and launch)
					xp[i] += x[i] - was


## H3: no joint swings further than MAX_SWING_DEG from its drape about the top of its column - a cape lifts behind a
## run or a fall, it never stands up over his head (a deep crouch's bent back pushed it there through the spine's
## capsule at stage 10; the leap then threw it up for a frame or two).
const MAX_SWING_DEG := 80.0


func _cone(cur: PackedVector3Array) -> void:
	var lim := deg_to_rad(MAX_SWING_DEG)
	for c in columns:
		var top := x[index(c, 0)]
		for r in range(1, rows):
			var i := index(c, r)
			var want := cur[i] - top
			var have := x[i] - top
			var lw := want.length()
			var lh := have.length()
			if lw < 1e-9 or lh < 1e-9:
				continue
			var ang := want.angle_to(have)
			if ang <= lim:
				continue
			var axis := want.cross(have)
			if axis.length_squared() < 1e-12:
				continue
			var held := top + (want / lw).rotated(axis.normalized(), lim) * lh
			xp[i] += held - x[i]   # held at the limit, not thrown back from it
			x[i] = held


## No joint swings in front of its drape by more than FRONT_SLACK_DEG about the top of its column.
func _front(cur: PackedVector3Array, front: Vector3) -> void:
	var slack := tan(deg_to_rad(FRONT_SLACK_DEG))
	for c in columns:
		var top := x[index(c, 0)]
		for r in range(1, rows):
			var i := index(c, r)
			var reach := (cur[i] - top).length()
			var limit := (cur[i] - top).dot(front) + slack * reach
			var ahead := (x[i] - top).dot(front)
			if ahead > limit:
				x[i] -= front * (ahead - limit)
				xp[i] -= front * (ahead - limit)   # H3: held back, not thrown back
