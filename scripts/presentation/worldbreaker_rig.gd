class_name WorldbreakerRig
extends StormcallerRig
## The Worldbreaker in play (F1): his model (WorldbreakerModel: his own body on the Stormcaller's skeleton, scaled to
## 80 m: G1-1) under his actor (WorldbreakerEnemy, enemy.worldbreaker), posed from the actor's state on the frame clock - his
## actions name his own clips (WorldbreakerClips: every clip his own) - and his signs drawn (presentation only: nothing in
## the simulation reads it back):
##   * the last chain: hanging from the manacle on his left wrist and trailing on the ground beside him (a MultiMesh of
##     links, one draw call); while it holds the giant, FetterChains draws it to the giant's leg and his hangs no more;
##   * his boulders: torn out of the ground in his hands (the Heave), lying where they landed (WorldbreakerEnemy.
##     boulders), flying back into him when the giant hurls one;
##   * his heart: dark under the breaststone, bare and burning once it is off (set_heart_bare); his wrath (his second
##     and last phases, his roars): the cold light in his seams;
##   * his blows' dust and the ground's shake; his fall: down onto his knees and his hands, the light going out of him.

const CLIPS := {"wake": "wake", "hammer": "hammer", "backhand": "backhand", "stomp": "stomp", "heave": "heave",
	"cast": "cast", "haul": "haul", "grasp": "grasp", "rupture": "rupture", "wrath": "roar", "sunder": "sunder"}
const LIFE_FADE_S := 6.0
## (world metres, carried up with him: WorldbreakerModel.SIZE over F1's 60 m)
const LINK_M := 2.9 * WorldbreakerModel.SIZE
const BOULDER_R := 6.5 * WorldbreakerModel.SIZE
## G1: the gait's run starts at a speed carried up as his speeds were (by the square root of his size: a bigger body
## strides longer at a slower cadence)
const WB_RUN_FROM := 6.0 * 1.1547
const HELD_FROM := 1.0
const HELD_TO := 2.35
const Z := WorldbreakerModel.SIZE

var chain_mm: MultiMeshInstance3D = null
var chain_links := 0
var boulders_drawn: Dictionary = {}
var flights_drawn := 0
var held_boulder: MeshInstance3D = null
var heart_shown := false
var _boulder_mesh: Mesh = null
var _life := 1.0
var _wrath := 0.0
var _flight_nodes: Array = []
var _stomped := -1
var _tore := -1


func _build_model() -> void:
	if model != null or body == null:
		return
	var m := TitanWarmUp.take_model(WorldbreakerModel) as WorldbreakerModel   # POL2: the warm-up's model when it kept one
	m.name = MODEL_NAME
	body.add_child(m)
	if m.model == null:
		m.queue_free()
		return
	model = m
	model.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * WorldbreakerModel.SCALE), Vector3.ZERO)
	skinned = true
	_keys = WorldbreakerClips.KEYS.duplicate()
	for g: String in ["walk", "run"]:
		_stride[g] = WorldbreakerClips.stride(g) * WorldbreakerModel.SCALE
	var proxy := get_node_or_null("LodProxy") as GeometryInstance3D
	if proxy != null:
		proxy.visible = false
	for c in body.get_children():
		if c != model and c is GeometryInstance3D:
			(c as GeometryInstance3D).visible = false
	chain_mm = MultiMeshInstance3D.new()
	chain_mm.name = "LastChain"
	chain_mm.top_level = true
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var lb := WorldbreakerBody.new(false)
	lb.link_at(Vector3.ZERO, Vector3.BACK, Vector3.RIGHT, LINK_M, LINK_M * 0.12)
	lb.link_at(Vector3(0, 0, LINK_M * 0.78), Vector3.BACK, Vector3.UP, LINK_M, LINK_M * 0.12)
	mm.mesh = lb.mesh()
	mm.instance_count = 48
	mm.visible_instance_count = 0
	chain_mm.multimesh = mm
	chain_mm.material_override = m.skin_material
	add_child(chain_mm)
	var bb := WorldbreakerBody.new(false)
	bb.crag(Vector3.ZERO, Basis().scaled(Vector3(1.0, 0.8, 0.9)), 909, {}, 0.45, 16)
	_boulder_mesh = bb.mesh()
	held_boulder = MeshInstance3D.new()
	held_boulder.name = "HeldBoulder"
	held_boulder.mesh = _boulder_mesh
	held_boulder.material_override = m.skin_material
	held_boulder.top_level = true
	held_boulder.visible = false
	add_child(held_boulder)


func wb_model() -> WorldbreakerModel:
	return model as WorldbreakerModel


## The manacle's eye on his left wrist, where the last chain leaves him (WorldbreakerEnemy.chain_point).
## G1: while his left fist holds the chain (the cast's swing, the haul) the chain runs out of the fist (chain_grip).
func chain_eye() -> Vector3:
	var m := wb_model()
	if m == null:
		return Vector3.ZERO
	var g := m.chain_grip()
	return g if g.is_finite() else m.chain_eye()


func palm_global(left: bool) -> Vector3:
	var m := wb_model()
	return m.palm(left) if m != null else Vector3.ZERO


func clip_kind(a: ActionDef) -> String:
	if a == null:
		return ""
	var k := a.id.get_slice(".", 1)
	k = k.substr(k.find("_") + 1)
	return str(CLIPS.get(k, k))


func _len(clip: String) -> float:
	return model.clip_length(clip) if model != null else 1.0


func _process(delta: float) -> void:
	super(delta)
	var m := wb_model()
	if m == null or actor == null or not actor.has_method("get_rig_state"):
		return
	var s := rig_state()
	var dead := bool(s.get("dead", false))
	var open := bool(s.get("heart_open", false))
	if open != heart_shown:
		heart_shown = open
		m.set_heart_bare(open)
		if open:
			var at := m.piece_centre("breaststone")
			_dust(at, 6.0 * Z, 18, 6.0 * Z, DUST)
	var want: float = [0.0, 0.45, 0.8][clampi(int(s.get("phase_index", 0)), 0, 2)]
	if _clip in ["roar", "sunder"]:
		want = maxf(want, 0.9)
	elif _clip == "wake":
		want = maxf(want, 0.35)
	_wrath = move_toward(_wrath, want, delta * 0.6)
	m.set_wrath(_wrath)
	if dead:
		_life = maxf(0.0, _life - delta / LIFE_FADE_S)
	else:
		_life = 1.0
	m.set_life(_life)
	_chain_step(s)
	_boulders_step(s)
	_held_step()


# --------------------------------------------------------------------------- the clips

func _play(s: Dictionary, delta: float) -> void:
	var player := model.player
	if player == null:
		return
	var action: ActionDef = s.get("action")
	var phase := int(s.get("phase", ActionDef.Phase.NONE))
	var f := clampf(float(s.get("phase_fraction", 0.0)), 0.0, 1.0)
	var speed := float(s.get("speed", 0.0))
	var dead := bool(s.get("dead", false))
	var staggered := bool(s.get("staggered", false))
	var dormant := bool(s.get("dormant", false))
	var clip := "idle"
	var t := -1.0
	if dead:
		_dead_t = maxf(_dead_t, 0.0) + delta
		clip = "death"
		t = minf(_dead_t, _len("death"))
	else:
		_dead_t = -1.0
		_fell_dead = false
	if staggered and not dead:
		_stagger_t += delta
	else:
		_stagger_t = 0.0
	var down: Dictionary = s.get("down", {})
	var kind := clip_kind(action)
	if dead:
		pass
	elif dormant:
		clip = "dormant"
	elif not down.is_empty():
		var dt := float(down.get("t", 0.0))
		var rise_from := float(down.get("total", 0.0)) - float(down.get("rise_s", 0.0))
		if dt < rise_from:
			clip = "kneel"
			t = minf(dt, _len("kneel"))
		else:
			clip = "rise"
			t = clampf((dt - rise_from) / maxf(float(down.get("rise_s", 1.0)), 1e-3), 0.0, 1.0) * _len("rise")
	elif staggered:
		clip = "reel"
		t = minf(_stagger_t, _len(clip))
	elif kind in WorldbreakerClips.STRIKES:
		clip = kind
		t = _strike(clip, phase, f)
	elif kind in ["wake", "roar", "sunder"]:
		clip = kind
		t = _len(clip) * TitanRig._action_share(action, phase, f)
	elif action != null and action.hit_shape == "none":
		clip = "reel"
		t = _len("reel") * TitanRig._action_share(action, phase, f)
	elif speed > 0.3:
		_gait += speed * delta
		clip = "run" if speed >= WB_RUN_FROM else "walk"
		t = fposmod(_gait / maxf(float(_stride[clip]), 0.1), 1.0) * _len(clip)
	if not _has(clip):
		clip = "idle"
		t = -1.0
	var full := StringName(String(WorldbreakerClips.LIBRARY) + "/" + clip)
	if clip != _clip:
		var first := _clip == ""
		_clip = clip
		player.play(full, 0.0 if first else FADE_S)
		_clip_t = 0.0
	if t < 0.0:
		_clip_t += delta
		t = fposmod(_clip_t, _len(clip))
	var loops := clip in WorldbreakerClips.LOOPS
	var length := _len(clip)
	var before := fposmod(t - delta, length) if loops else maxf(t - delta, 0.0)
	_feel(clip, t, before, length, s)
	player.seek(before, false)
	player.advance(delta if loops or t >= delta else t)
	model.clip = clip
	model.clip_time = t
	var wm := model as WorldbreakerModel
	if wm != null:
		wm.set_grip_for(clip, t)   # F2: his hands close round the boulder, the chain and in his blows


## His blows' dust and shake as their clips pass them, the stoop's torn ground, the footfalls, the kneel and his fall.
func _feel(clip: String, t: float, before: float, length: float, s: Dictionary) -> void:
	var m := wb_model()
	var ground := actor.global_position.y
	var hit := float((_keys.get(clip, [0, 0, -1.0]) as Array)[2]) if _keys.has(clip) and _keys[clip] is Array else -1.0
	if hit > 0.0 and t >= hit and before < hit + 0.25 and _struck_instance != _instance():
		_struck_instance = _instance()
		impacts += 1
		match clip:
			"hammer", "grasp":
				var at := (m.palm(true) + m.palm(false)) * 0.5
				at.y = ground
				_dust(at, 16.0 * Z, 40, 14.0 * Z, DUST)
				_chips(at, 16, GRIT_COLOR, 1.6 * Z)
				_shake_at(at, SMASH_SHAKE + 0.2)
			"stomp":
				var foot := m.bone_position("foot_r")
				foot.y = ground
				_dust(foot, 18.0 * Z, 44, 16.0 * Z, DUST)
				_shake_at(foot, STOMP_SHAKE + 0.2)
			"rupture":
				var fist := m.palm(false)
				fist.y = ground
				_dust(fist, 12.0 * Z, 30, 12.0 * Z, DUST)
				_chips(fist, 14, GRIT_COLOR, 1.4 * Z)
				_shake_at(fist, SMASH_SHAKE)
			"heave":
				_dust(m.palm(false), 6.0 * Z, 12, 8.0 * Z, DUST)
	if clip == "heave" and t >= HELD_FROM and before < HELD_FROM and _tore != _instance():
		_tore = _instance()
		var at := (m.palm(true) + m.palm(false)) * 0.5
		at.y = ground
		_dust(at, 12.0 * Z, 30, 9.0 * Z, DUST)
		_chips(at, 12, GRIT_COLOR, 1.3 * Z)
	var kh := float(_keys.get("kneel_hit", 0.6))
	if clip == "kneel" and t >= kh and before < kh + 0.25 and _knelt_instance != _down_count():
		_knelt_instance = _down_count()
		knee_impacts += 1
		var knee := m.bone_position("calf_r")
		knee.y = ground
		_dust(knee, 16.0 * Z, 40, 12.0 * Z, DUST)
		_chips(knee, 12, GRIT_COLOR, 1.4 * Z)
		_shake_at(knee, KNEEL_SHAKE + 0.2)
	if clip == "death" and not _fell_dead and t >= 3.5:
		_fell_dead = true
		var front := actor.global_position - actor.global_transform.basis.z * 20.0 * Z
		_dust(front, 26.0 * Z, 60, 16.0 * Z, DUST)
		_chips(front, 20, GRIT_COLOR, 1.6 * Z)
		_shake_at(front, FALL_SHAKE + 0.2)
	if clip in ["walk", "run"] and length > 0.0:
		var half := int(floor(t / length * 2.0))
		if _foot_phase >= 0 and half != _foot_phase:
			footfalls_shaken += 1
			var foot := m.bone_position("foot_l" if half == 1 else "foot_r")
			foot.y = ground
			_shake_at(foot, STEP_SHAKE + 0.1 if clip == "walk" else RUN_STEP_SHAKE + 0.1)
			_dust(foot, 7.0 * Z, 8, 5.0 * Z, DUST)
		_foot_phase = half
	else:
		_foot_phase = -1
	if clip == "stomp" and t >= 1.25 and before < 1.25 and _stomped != _instance():
		_stomped = _instance()


# --------------------------------------------------------------------------- the last chain

## The chain hangs from his left manacle and trails on the ground at his side - unless it holds the giant (FetterChains
## draws that run), or he is dead (it lies still where it fell).
func _chain_step(s: Dictionary) -> void:
	if chain_mm == null:
		return
	var m := wb_model()
	var holding := false
	var p := get_tree().get_first_node_in_group("player") as GiantPlayer if is_inside_tree() else null
	if p != null and p.get("fetter") != null:
		var f: PlayerFetter = p.get("fetter")
		holding = f != null and f.holds(str(actor.get("entity_id")))
	var kind := clip_kind(s.get("action") as ActionDef)
	var casting := kind == "cast" and int(s.get("phase", 0)) != ActionDef.Phase.WINDUP
	if holding or casting:
		# G1: from the manacle to the fist that holds it (FetterChains draws the run on from the fist)
		var grip := m.chain_grip()
		var n0 := 0
		if grip.is_finite():
			var from := m.chain_eye()
			var run := from.distance_to(grip)
			n0 = mini(chain_mm.multimesh.instance_count, int(run / (LINK_M * 0.78)))
			var dir0 := (grip - from).normalized() if run > 1e-3 else Vector3.DOWN
			var b0 := Basis.looking_at(-dir0, Vector3.UP if absf(dir0.y) < 0.95 else Vector3.RIGHT)
			for j in n0:
				var at0 := from.lerp(grip, (float(j) + 0.5) / float(maxi(n0, 1)))
				chain_mm.multimesh.set_instance_transform(j, Transform3D(b0.rotated(dir0, PI * 0.5 * float(j % 2)), at0))
		chain_mm.multimesh.visible_instance_count = n0
		chain_links = n0
		return
	var eye := m.chain_eye()
	var ground := actor.global_position.y + 0.6
	var back := actor.global_transform.basis.z
	var side := -actor.global_transform.basis.x
	var foot := Vector3(eye.x, ground, eye.z) + (side * 4.0 + back * 6.0) * Z
	var tail := foot + (back * 14.0 + side * 3.0) * Z
	var pts := PackedVector3Array()
	var drop := eye.y - ground
	var hang := maxi(2, int(ceil(drop / (LINK_M * 0.78))))
	for i in hang + 1:
		var u := float(i) / float(hang)
		var q := eye.lerp(foot, u)
		q.y = lerpf(eye.y, ground, u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65)
		pts.append(q)
	pts.append(tail)
	var total := 0.0
	for i in pts.size() - 1:
		total += pts[i].distance_to(pts[i + 1])
	var n := mini(chain_mm.multimesh.instance_count, int(total / (LINK_M * 1.56)))
	for j in n:
		var d := (float(j) + 0.5) / float(n) * total
		var at := WorldbreakerBody._along(pts, d)
		var ahead := WorldbreakerBody._along(pts, minf(d + 0.5, total)) - WorldbreakerBody._along(pts, maxf(d - 0.5, 0.0))
		var dir := ahead.normalized() if ahead.length() > 1e-3 else Vector3.DOWN
		var basis := Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		chain_mm.multimesh.set_instance_transform(j, Transform3D(basis.rotated(dir, 0.35 * j), at))
	chain_mm.multimesh.visible_instance_count = n
	chain_links = n


# --------------------------------------------------------------------------- his boulders

func _boulder_node(scale_m: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _boulder_mesh
	mi.material_override = wb_model().skin_material
	mi.top_level = true
	mi.scale = Vector3.ONE * scale_m
	add_child(mi)
	return mi


func _boulders_step(s: Dictionary) -> void:
	var list: Dictionary = s.get("boulders", {})
	for id: String in boulders_drawn.keys():
		if not list.has(id):
			(boulders_drawn[id] as Node).queue_free()
			boulders_drawn.erase(id)
	for id: String in list:
		if boulders_drawn.has(id):
			continue
		var mi := _boulder_node(BOULDER_R)
		var at: Vector3 = list[id].p
		mi.global_position = at + Vector3.UP * BOULDER_R * 0.45
		mi.rotation = Vector3(0.0, float(hash(id) % 628) * 0.01, 0.2)
		boulders_drawn[id] = mi
		_dust(at, 14.0 * Z, 30, 10.0 * Z, DUST)
		_chips(at, 12, GRIT_COLOR, 1.4 * Z)
	# the hurled ones: from the giant's hands into his face (or his bare heart)
	var flights: Array = s.get("flights", [])
	while _flight_nodes.size() < flights.size():
		_flight_nodes.append({"node": _boulder_node(BOULDER_R * 0.9), "t": 0.0})
		flights_drawn += 1
	while _flight_nodes.size() > flights.size():
		var gone: Dictionary = _flight_nodes.pop_front()
		var at := (gone.node as Node3D).global_position
		_dust(at, 10.0 * Z, 26, 10.0 * Z, DUST)
		_chips(at, 16, GRIT_COLOR, 1.4 * Z)
		(gone.node as Node).queue_free()
	var m := wb_model()
	var to := m.piece_centre("breaststone")
	for i in flights.size():
		var fl: Dictionary = flights[i]
		var rec: Dictionary = _flight_nodes[i]
		var left := float(int(fl.due) - Sim.tick) / float(Sim.TICK_RATE)
		var u := clampf(1.0 - left / 0.8, 0.0, 1.0)
		var from: Vector3 = fl.from
		var at := from.lerp(to, u) + Vector3.UP * sin(PI * u) * 8.0 * Z
		(rec.node as Node3D).global_position = at
		(rec.node as Node3D).rotate_x(0.08)


## The boulder in his hands from the moment he tears it out until he lets it fly.
func _held_step() -> void:
	if held_boulder == null:
		return
	var m := wb_model()
	var on := _clip == "heave" and m.clip_time >= HELD_FROM and m.clip_time < HELD_TO
	held_boulder.visible = on
	if on:
		var hb := m.held_boulder()   # G1: between his hands, sized to them
		var at: Vector3 = hb.at
		if m.clip_time > 1.9:
			at = m.palm(false) + Vector3.UP * 3.0 * Z
		held_boulder.global_position = at
		held_boulder.scale = Vector3.ONE * float(hb.r)
