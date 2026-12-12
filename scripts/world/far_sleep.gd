class_name FarSleep
extends Node
## PERF5 (docs/systems/PERF5.md): places far from the giant go to sleep and wake before he gets there - the useful part
## of a game of zones, with no loading screen and no border. A runtime node of the world level (LevelRoot.RUNTIME_NODES
## "FarSleep"), run in Sim's PRE_ACTORS phase (HOOK_ORDER, before the encounter director): every CHECK_TICKS ticks it
## looks where the giant is, and once he has moved MOVE_M since the last check (a step, a fast travel, a load), or
## every IDLE_CHECK_TICKS ticks while he stands, it measures each sleeper's flat distance to him and puts it to sleep
## or wakes it.
##
## The rule: a sleeper is awake within wake_m() of the giant - its base (WAKE_M unless it names its own) times the
## square root of his distance scale (CrowdRenderer's, 1 .. 5.2, the same as the people's pose distances: a grown giant
## sees farther and walks faster) - and goes to sleep only beyond SLEEP_K times that, so nothing flickers between the
## two at the edge. WAKE_M lies beyond the farthest scenery the presets draw (300 m at medium): what sleeps is out of
## sight, or a speck. The giant walks at most 11 m a second: between two checks he moves MOVE_M, far less than the
## 80 m or more of the hysteresis. A sleeper may hold itself awake (far_sleep_hold(), asked only when it would fall
## asleep: a feat that runs, a sheep still on her way home, a beam still fading); one that must run while it sleeps
## wakes itself (FarSleep.wake: a waystone whose state changed far off).
##
## Two kinds of sleeper:
##   * group GROUP: a node with set_far_asleep(asleep: bool, slept_s: float) does its own sleeping (it stops its
##     _process / _physics_process and whatever else runs for it) and, on waking, catches up the slept_s seconds of
##     play it missed (the seconds of the Sim's clock between the two, not wall time: a pause is not slept). Optional:
##     far_sleep_hold() -> bool, and the meta BASE_META (its own base wake distance, m).
##   * group PARTICLE_GROUP: a CPUParticles3D that stands far from the giant runs at FAR_PARTICLE_FPS (its fixed_fps:
##     the particles still move and still emit, at a quarter of the work; nothing freezes) and at its own rate again
##     once he is near. A particle system's meta RADIUS_META (m) is how far its particles spread from its origin (a
##     town's chimney smoke): the distance is measured to that circle's edge.
## Only things nothing far can depend on sleep: the titans, chasing foes, quests, escorts, carried loads, projectiles,
## the weather, the encounter director's members (which already rest beyond their encounters' radii) and the siege
## engines (they may bombard a wall the giant is not near) are not sleepers. Nothing a save keeps is changed here.

const HOOK_ORDER := 5
const GROUP := &"far_sleepers"
const PARTICLE_GROUP := &"far_particles"
## The wake distance (m) at the giant's first size, before the growth's square root.
const WAKE_M := 320.0
## Asleep only beyond this many times the wake distance (the hysteresis).
const SLEEP_K := 1.25
## Where the giant is, every CHECK_TICKS; a check once he has moved MOVE_M (m) since the last one, else every
## IDLE_CHECK_TICKS (a sleeper that stopped holding itself awake goes to sleep then).
const CHECK_TICKS := 10
const MOVE_M := 8.0
const IDLE_CHECK_TICKS := 60
## A far particle system's rate (its fixed_fps; 0, every frame, near).
const FAR_PARTICLE_FPS := 15
const RADIUS_META := &"far_radius_m"
const BASE_META := &"far_base_m"
const ASLEEP_META := &"far_asleep_tick"
const FPS_META := &"far_fps"

## Tests and tools: false wakes every sleeper at the next check and keeps them awake.
static var enabled := true

## Sleepers put to sleep and woken since the level started (tests, the frame probe).
var slept := 0
var woken := 0
var _check_pos := Vector3.INF
var _check_tick := -1000000
var _look_tick := -1000000


func _ready() -> void:
	name = "FarSleep"
	Sim.add_hook(Sim.Hook.PRE_ACTORS, self, _on_tick, HOOK_ORDER)


func _exit_tree() -> void:
	Sim.remove_hooks(self)


func _on_tick(tick: int) -> void:
	if tick - _look_tick < CHECK_TICKS and tick >= _look_tick:
		return
	_look_tick = tick
	var p := GameSession.player()
	if p == null or not is_instance_valid(p) or not p.is_inside_tree() or not is_inside_tree():
		return
	var at := p.global_position
	var since := tick - _check_tick
	if since >= IDLE_CHECK_TICKS or since < 0 or not _check_pos.is_finite() or _flat(at, _check_pos) >= MOVE_M:
		check(at, scale_k(p))


## One pass over the sleepers with the giant at `at` and his distance factor `k` (scale_k). Returns the sleepers awake.
func check(at: Vector3, k: float) -> int:
	_check_pos = at
	_check_tick = Sim.tick
	var awake := 0
	for n: Node in get_tree().get_nodes_in_group(GROUP):
		var s := n as Node3D
		if s == null or s.is_queued_for_deletion():
			continue
		var was_awake := not s.has_meta(ASLEEP_META)
		var d := _flat(at, s.global_position)
		var want := not enabled or next_awake(was_awake, d, float(s.get_meta(BASE_META, WAKE_M)), k)
		if not want and was_awake and s.has_method("far_sleep_hold") and bool(s.call("far_sleep_hold")):
			want = true
		if want != was_awake:
			set_asleep(s, not want)
		if want:
			awake += 1
	for n: Node in get_tree().get_nodes_in_group(PARTICLE_GROUP):
		var c := n as CPUParticles3D
		if c == null:
			continue
		var d := maxf(0.0, _flat(at, c.global_position) - float(c.get_meta(RADIUS_META, 0.0)))
		var was_near := not c.has_meta(FPS_META)
		var near := not enabled or next_awake(was_near, d, WAKE_M, k)
		if near != was_near:
			set_particles_far(c, not near)
	return awake


## Puts sleeper `s` to sleep (asleep true) or wakes it, telling it how long it slept.
func set_asleep(s: Node, asleep: bool) -> void:
	if asleep:
		if s.has_meta(ASLEEP_META):
			return
		s.set_meta(ASLEEP_META, Sim.tick)
		slept += 1
		s.call("set_far_asleep", true, 0.0)
	else:
		if wake(s):
			woken += 1


## Wakes sleeper `s` now (a sleeper that must run at once calls it on itself: a feat started, a stone's state changed).
## Returns true when it was asleep.
static func wake(s: Node) -> bool:
	if s == null or not s.has_meta(ASLEEP_META):
		return false
	var since := int(s.get_meta(ASLEEP_META))
	s.remove_meta(ASLEEP_META)
	s.call("set_far_asleep", false, maxf(0.0, float(Sim.tick - since) * Sim.DT))
	return true


static func is_asleep(s: Node) -> bool:
	return s != null and s.has_meta(ASLEEP_META)


## A far particle system at FAR_PARTICLE_FPS (far true), or at its own rate again.
static func set_particles_far(c: CPUParticles3D, far: bool) -> void:
	if far:
		if c.has_meta(FPS_META):
			return
		c.set_meta(FPS_META, c.fixed_fps)
		if c.fixed_fps == 0 or c.fixed_fps > FAR_PARTICLE_FPS:
			c.fixed_fps = FAR_PARTICLE_FPS
	elif c.has_meta(FPS_META):
		c.fixed_fps = int(c.get_meta(FPS_META))
		c.remove_meta(FPS_META)


static func is_particles_far(c: CPUParticles3D) -> bool:
	return c != null and c.has_meta(FPS_META)


## True when a sleeper awake now (`awake`) at `d` m from the giant stays or becomes awake, for its `base` wake distance
## and the giant's distance factor `k`: within base x k it is awake; beyond base x k x SLEEP_K asleep; between the two
## it keeps what it was.
static func next_awake(awake: bool, d: float, base: float, k: float) -> bool:
	var wake_at := base * maxf(k, 1.0)
	return d <= (wake_at * SLEEP_K if awake else wake_at)


## The wake distance (m) of a sleeper whose base is `base` for the giant's distance factor `k`.
static func wake_m(base: float, k: float) -> float:
	return base * maxf(k, 1.0)


## The giant's distance factor: the square root of his distance scale (1 at his first size, about 2.3 at his last).
static func scale_k(giant: Node3D) -> float:
	return sqrt(CrowdRenderer._distance_scale(giant))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
