extends TestSuite
## H2 (decision H2-4): the cape's cloth (CapeCloth) without a scene. The same motion of the body - a start, a run, a
## turn, a stop - at 60 fps, 30 fps, 144 fps and the Web's uneven frames comes out the same (fixed steps); no link
## ever stretches; running lifts the cape behind him and it settles after the stop; the body's capsules push it out;
## it never swings in front of its drape; a giant ten times larger swings the same shape, slower.

const ROWS := 4
const SEG := 0.216


## Three columns, 0.25 m apart, hanging from y 2.85 behind the back (-Z is his front... here +Z is behind him).
static func _rest(k := 1.0) -> Array:
	var out: Array = []
	for c in 3:
		var col := PackedVector3Array()
		for r in ROWS:
			col.append(Vector3((float(c) - 1.0) * 0.25, 2.85 - SEG * float(r), 0.28) * k)
		out.append(col)
	return out


## The drape carried by a body at `pos` facing -Z (targets: the rest moved).
static func _targets(rest: Array, pos: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	for col: PackedVector3Array in rest:
		for p: Vector3 in col:
			out.append(p + pos)
	return out


## The body's path at time t (s): still for 0.5 s, then a run along -Z at 7.5 m/s for 2 s, then a stop.
static func _pos(t: float) -> Vector3:
	if t < 0.5:
		return Vector3.ZERO
	var run := clampf(t - 0.5, 0.0, 2.0)
	return Vector3(0.0, 0.0, -7.5 * run)


func _simulate(deltas: Array, k := 1.0) -> Dictionary:
	var rest := _rest(k)
	var cloth := CapeCloth.new()
	cloth.setup(_rest(1.0))
	var t := 0.0
	var worst_stretch := 0.0
	var lift := 0.0
	cloth.reset(_targets(rest, _pos(0.0)))
	for d: float in deltas:
		t += d
		cloth.advance(d, _targets(rest, _pos(t)), k, 22.0 * pow(k, 0.25), Vector3.FORWARD, [])
		for c in cloth.columns:
			for r in cloth.rows - 1:
				var l := cloth.x[cloth.index(c, r)].distance_to(cloth.x[cloth.index(c, r + 1)])
				worst_stretch = maxf(worst_stretch, l / (SEG * k) - 1.0)
		if t > 1.5 and t < 2.5:
			var top := cloth.x[cloth.index(1, 0)]
			var tip := cloth.x[cloth.index(1, ROWS - 1)]
			lift = maxf(lift, rad_to_deg(Vector3.DOWN.angle_to(tip - top)))
	return {"x": cloth.x, "stretch": worst_stretch, "lift": lift, "t": t, "cloth": cloth}


static func _frames(rate: float, seconds: float) -> Array:
	var out: Array = []
	for i in int(seconds * rate):
		out.append(1.0 / rate)
	return out


static func _uneven(seconds: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var out: Array = []
	var t := 0.0
	while t < seconds - 0.05:
		var d := rng.randf_range(0.008, 0.05)
		out.append(d)
		t += d
	out.append(seconds - t)
	return out


static func _gap(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var worst := 0.0
	for i in a.size():
		worst = maxf(worst, a[i].distance_to(b[i]))
	return worst


func test_the_same_motion_at_any_frame_rate() -> void:
	var base := _simulate(_frames(60.0, 3.0))
	for name: String in ["30", "144", "web"]:
		var deltas: Array = _uneven(3.0) if name == "web" else _frames(float(name), 3.0)
		var r := _simulate(deltas)
		assert_near(float(r.t), 3.0, 1e-3, "%s: three seconds" % name)
		var gap := _gap(base.x, r.x)
		assert_true(gap < 0.03, "%s fps: within 3 cm of 60 fps after a start, a run and a stop (%.3f m)" % [name, gap])
		assert_true(float(r.stretch) < 1e-3, "%s: no link stretched (%.5f)" % [name, r.stretch])
	assert_true(float(base.stretch) < 1e-3, "60 fps: no link stretched")


func test_running_lifts_it_and_the_stop_settles_it() -> void:
	var r := _simulate(_frames(60.0, 5.0))
	assert_true(float(r.lift) > 12.0 and float(r.lift) < 70.0, "the run lifts the cape behind him (%.1f deg)" % r.lift)
	var cloth: CapeCloth = r.cloth
	var top := cloth.x[cloth.index(1, 0)]
	var tip := cloth.x[cloth.index(1, ROWS - 1)]
	var hang := rad_to_deg(Vector3.DOWN.angle_to(tip - top))
	assert_true(hang < 14.0, "2.5 s after the stop it hangs again (%.1f deg from straight down; the breeze)" % hang)
	for i in cloth.x.size():
		assert_true(cloth.x[i].is_finite(), "finite")


func test_it_never_swings_in_front_of_its_drape() -> void:
	# the body runs backwards (+Z): the air throws the cape forward; the plane through its top stops it
	var rest := _rest()
	var cloth := CapeCloth.new()
	cloth.setup(rest)
	cloth.reset(_targets(rest, Vector3.ZERO))
	var worst := -1.0
	for i in 120:
		var pos := Vector3(0.0, 0.0, 6.0 * float(i) / 60.0)
		cloth.advance(1.0 / 60.0, _targets(rest, pos), 1.0, 22.0, Vector3.FORWARD, [])
		for c in cloth.columns:
			var top := cloth.x[cloth.index(c, 0)]
			for r in range(1, ROWS):
				var d := cloth.x[cloth.index(c, r)] - top
				var reach := d.length()
				# ahead of the drape (which hangs straight down here): its forward share past the slack
				worst = maxf(worst, d.dot(Vector3.FORWARD) - tan(deg_to_rad(CapeCloth.FRONT_SLACK_DEG)) * reach)
	assert_true(worst <= 1e-3, "never past FRONT_SLACK_DEG in front (%.4f m)" % worst)


func test_the_body_pushes_it_out() -> void:
	var rest := _rest()
	var cloth := CapeCloth.new()
	cloth.setup(rest)
	cloth.reset(_targets(rest, Vector3.ZERO))
	# a hip capsule right where the cape hangs: every free particle ends on its surface or outside
	var cap := [Vector3(-0.3, 2.3, 0.2), Vector3(0.3, 2.3, 0.2), 0.2]
	for i in 30:
		cloth.advance(1.0 / 60.0, _targets(rest, Vector3.ZERO), 1.0, 22.0, Vector3.FORWARD, [cap])
	for c in cloth.columns:
		for r in range(1, ROWS):
			var p := cloth.x[cloth.index(c, r)]
			var q := Vector3(clampf(p.x, -0.3, 0.3), 2.3, 0.2)
			assert_true(p.distance_to(q) >= 0.2 + CapeCloth.MARGIN - 0.02, "outside the hip (%.3f m)" % p.distance_to(q))


func test_a_bigger_giant_swings_the_same_shape_slower() -> void:
	var small := _simulate(_frames(60.0, 3.0), 1.0)
	var big := _simulate(_frames(60.0, 3.0), 10.0)
	assert_true(float(big.stretch) < 1e-3, "no stretch at k 10")
	assert_true(float(big.lift) > 3.0, "the run still lifts a big cape (%.1f deg)" % big.lift)
	assert_true(float(big.lift) < float(small.lift), "less than a small one at the same speed (%.1f < %.1f)" % [
		big.lift, small.lift])


## H3: a body that bends into the cloth carries it out and does not throw it - at stage 10 the push of a back bent 7
## cm (stage-1 metres) into the cape in one step was a velocity of 80 m/s and the cape stood up over his head.
func test_a_push_carries_it_out_and_does_not_throw_it() -> void:
	var k := 11.67
	var rest := _rest(k)
	var cloth := CapeCloth.new()
	cloth.setup(_rest(1.0))
	cloth.reset(_targets(rest, Vector3.ZERO))
	for i in 20:
		cloth.advance(1.0 / 60.0, _targets(rest, Vector3.ZERO), k, 40.7, Vector3.FORWARD, [])
	# a back capsule appears 7 cm (x k) into the hanging cloth, then stays
	var cap := [Vector3(-0.3, 2.5, 0.28 - 0.13) * k, Vector3(0.3, 2.5, 0.28 - 0.13) * k, 0.2 * k]
	var worst := 0.0
	for i in 60:
		cloth.advance(1.0 / 60.0, _targets(rest, Vector3.ZERO), k, 40.7, Vector3.FORWARD, [cap])
		for c in cloth.columns:
			var top := cloth.x[cloth.index(c, 0)]
			var tip := cloth.x[cloth.index(c, ROWS - 1)]
			worst = maxf(worst, rad_to_deg(Vector3.DOWN.angle_to(tip - top)))
	assert_true(worst < 60.0, "pushed out and draped over it, never thrown up (worst %.0f degrees)" % worst)
	assert_true(worst <= CapeCloth.MAX_SWING_DEG + 0.5, "and never past its swing limit")
