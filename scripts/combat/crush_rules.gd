class_name CrushRules
extends RefCounted
## H3 (decision H3-1): a giant coming down from a jump crushes what lies under one of his feet when that foot is big
## enough to cover the whole of its body - the owner's rule: "if a Giant is large enough proportionate to where the
## Giants foot covers the full body of the person/animal or object will kill or destroy it".
##
## By measurement, not by name:
##   * the foot: SOLE, the giant model's own sole (the convex outline of the body mesh's vertices within 6 cm of the
##     ground in the rest pose, the right foot, stage-1 metres in the giant's frame: x his right, z his back; toes at
##     -z), scaled by his stage (PlayerGrowth.body_scale_for: the model is scaled whole). The left foot is its mirror.
##     test_crush_rules re-measures the model and holds SOLE to it.
##   * the body: its footprint on the ground (footprint()) - the circles and outlines of its collision shapes seen
##     from above: an upright capsule or a sphere is its circle, a box or a lying capsule its outline. A person is
##     their capsule (the torso and head boxes lie inside it), a wolf its capsule with its head and body boxes ahead
##     and behind (a quadruped's length), a prop the outline of its blocking shapes and hurtboxes.
##   * covers: the body, in the best of its turns about its middle (COVER_TURNS) and at the best place on the sole,
##     fits inside it - the size rule (proportion), the same at every landing whichever way he faces; under: the
##     middle of its footprint lies inside a sole where the foot came down. Both together crush.
##
## What it never crushes (eligible()): a titan (plates), a boss or a story foe (a record with `boss` or
## `boss_outcome`), a rival giant, a training post, anything unkillable (a yield floor, a protected talker), a body
## held in a hand, a target the player's area effects skip (HitFactory.skip_candidate: allies - decision 17: an
## accident never harms them; a deliberate blow still does, as before) - but, since H6, not a faction's townsfolk
## (townsfolk(): their crush is an offence as a blow is). A prop refuses as it
## refuses any blow (BreakableProp._special_hit_reason: indestructible, protected, a stage or permission it needs,
## melee not accepted).
##
## A crush is an ordinary hit (crush_hit): the player's, melee, CRUSH_POWER (more than any body it can cover has),
## through Sim's hit queue with the tick's other hits - so the kill's XP, loot, quests, world state, morale, awe, faction
## offences and the save follow exactly as a weapon's kill. Unblockable, unparryable and unavoidable (a roll does not
## take a body out from under a 6 m foot), never a crit.

## The right sole, stage-1 metres (the model's own; the left is mirrored in x). 13 points, convex, the outline of the
## mesh's 930 sole vertices within 1 % of its area.
const SOLE := [
	Vector2(0.247, -0.278), Vector2(0.258, -0.374), Vector2(0.279, -0.410), Vector2(0.339, -0.410),
	Vector2(0.371, -0.393), Vector2(0.433, -0.336), Vector2(0.445, -0.298), Vector2(0.451, -0.201),
	Vector2(0.415, 0.007), Vector2(0.386, 0.094), Vector2(0.343, 0.128), Vector2(0.310, 0.120),
	Vector2(0.286, 0.085),
]
## The height the sole was measured within (stage-1 metres above the ground).
const SOLE_HEIGHT_M := 0.06
const ACTION_ID := "crush"
const CRUSH_POWER := 99999.0
const TAGS := ["Melee", "Crush", "Unblockable", "Unparryable", "Unavoidable"]
## The body is tried in this many turns about its middle (every 15 degrees over half a turn).
const COVER_TURNS := 12
## Records of these archetypes are never crushed (titans, rival giants, bosses: their own fights; a training post).
const EXCLUDED_ARCHETYPES := ["titan", "rival_giant", "boss", "training"]
## Bodies are looked for under the feet down to this share of the giant's height below his soles (he may come down
## on a head) and this far above them (stage-1 metres, scaled).
const BELOW_SHARE := 0.25
const ABOVE_M := 0.3


# --------------------------------------------------------------------------- H4: the switch, the footfalls, the stomps

## H4 (decisions H4-1..H4-3): the player's setting "Crush underfoot" (Settings.crush_underfoot, on by default; the
## key G and the Gameplay section of the settings switch it). Off, nothing is crushed: no landing (H3), no footfall,
## no stomp. On, a jump's landing crushes as H3 made it, and so do his footfalls as he walks or sprints, the stamp of
## Heavy Footfall and Titan Stomp, and the low stamp and stomp (C3b) - each by the same cover rule (covers(), under(),
## refusal()).
const SETTING := "crush_underfoot"
## The footfalls and the stomps change what a fight does, so the runs that measure fights - the tests, the bots, the
## soaks: every run with --no-user-settings (Settings.persist false) - keep them off unless they ask
## (footfall_mode 1); the landing's crush (H3, which their baselines have) follows the setting alone. -1: the default
## (on in a player's game while the setting is on); 0: off; 1: on while the setting is on (tests, films).
static var footfall_mode := -1
## The ground he covers between two footfalls, stage-1 metres (x k): the walk clip's half stride as the rig plays it
## (the presentation's walk stride, 1.45 m; one footfall each, the feet in turn: a measure, the rig is never read).
const STEP_M := 1.45
## Where the foot comes down at a footfall: the gait's heel strike, ahead of where it stands at mid-stance by half the
## ground a planted foot passes under him (the clips' duty x the step: the walk 0.55, the sprint 0.29).
const LEAD_WALK_M := 0.55 * STEP_M
const LEAD_SPRINT_M := 0.29 * STEP_M
## A body he walks into is in his way when its middle lies within this angle of his motion (the foot coming down on
## it; one beside him he steps past instead).
const WAY_COS := 0.5
## The player's stomps whose foot is planted where it stood (the stomp_r clip: lifted, held and put down in place).
## H6 (decision H6-1): Earthquake and Shattering Tread, the line's later evolutions, too - their legs now play the
## same stomp (in the presentation: the right foot lifted through the windup and planted as the crack starts), and
## that one planted foot crushes what it covers on the first active tick, as Heavy Footfall's does; the crack ahead
## (30 m, 48 m) is the shockwave's hit, never a crush.
const STOMP_ACTIONS := ["ability.heavy_footfall", "ability.titan_stomp", "ability.earthquake",
	"ability.shattering_tread"]


## True when the player's setting "Crush underfoot" is on (the landing's crush follows it).
static func underfoot_on() -> bool:
	return bool(Settings.get_value(SETTING))


## True when footfalls and stomps crush now: the setting, and not a measuring run unless it asked (footfall_mode).
static func footfalls_on() -> bool:
	if footfall_mode == 0 or not underfoot_on():
		return false
	return footfall_mode == 1 or Settings.persist


## HUNT1: the player's setting "Gentle with townsfolk" (Settings.gentle_townsfolk, on by default). On, a faction's
## townsfolk (townsfolk()) step aside from under his feet instead of being crushed - a landing, a footfall, a stomp -
## so an accident never turns a town against him; a deliberate blow at them is still an offence (FactionState).
## Off, H6 holds: their crush is an offence as a blow is.
const GENTLE_SETTING := "gentle_townsfolk"
## How far (m, plus the giant's capsule) a townsperson steps aside, and how long the step takes (s).
const ASIDE_M := 1.2
const ASIDE_S := 0.35


static func gentle_on() -> bool:
	return bool(Settings.get_value(GENTLE_SETTING))


## True when the setting spares `target` from his feet (a townsperson while "Gentle with townsfolk" is on).
static func spared_underfoot(target: CombatEntity) -> bool:
	return gentle_on() and townsfolk(target)


## refusal() for his feet: also "gentle" for a townsperson the setting spares.
static func underfoot_refusal(attacker: CombatEntity, target: CombatEntity) -> String:
	var why := refusal(attacker, target)
	if why == "" and spared_underfoot(target):
		return "gentle"
	return why


## Where a townsperson at `at` steps to, out from under a giant at `giant` (capsule radius `radius_m`) moving along
## `heading` (flat; zero = straight away): to the side of his path it already stands on, clear of his body.
static func aside_point(at: Vector3, giant: Vector3, radius_m: float, heading: Vector2) -> Vector3:
	var to := Vector2(at.x - giant.x, at.z - giant.z)
	var away := to.normalized() if to.length() > 1e-3 else Vector2(1, 0)
	if heading.length() > 1e-3:
		var side := Vector2(-heading.y, heading.x).normalized()
		if side.dot(to) < 0.0:
			side = -side
		away = (side * 0.8 + away * 0.2).normalized()
	var dist := radius_m + ASIDE_M
	var d := maxf(dist - to.length(), ASIDE_M)
	return at + Vector3(away.x, 0.0, away.y) * d


## Moves `body` (a townsperson) aside from under the giant: a quick step (a tween), once at a time.
static func step_aside(body: Node3D, giant: Node3D, radius_m: float, heading: Vector2) -> void:
	if body == null or not is_instance_valid(body) or not body.is_inside_tree() or body.has_meta(&"hunt1_aside"):
		return
	var to := aside_point(body.global_position, giant.global_position, radius_m, heading)
	body.set_meta(&"hunt1_aside", true)
	var tw := body.create_tween()
	tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(body, "global_position", to, ASIDE_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(body):
			body.remove_meta(&"hunt1_aside"))


## The HUD's toast when the key switches the setting.
static func toast_text(on: bool) -> String:
	return "Crush underfoot: %s" % ("on" if on else "off")


## The short label a crush shows over the body instead of its damage (HitFeedback; H3's follow-up).
const LABEL := "CRUSHED"


## A sole moved `ahead` (stage-1 metres, toes' way) - the foot where it comes down at a footfall.
static func sole_ahead(side: int, k: float, ahead: float) -> PackedVector2Array:
	var out := sole(side, k)
	for i in out.size():
		out[i] = out[i] + Vector2(0.0, -ahead * k)
	return out


## A sole (local, as sole()) placed in the world by the giant's transform `xf`: world x / z.
static func place(s: PackedVector2Array, xf: Transform3D) -> PackedVector2Array:
	var w := PackedVector2Array()
	for p: Vector2 in s:
		var g := xf * Vector3(p.x, 0.0, p.y)
		w.append(Vector2(g.x, g.z))
	return w


# --------------------------------------------------------------------------- the foot

## A sole at scale `k`: `side` +1 the right foot, -1 the left (local: x right, y = z, toes at -y).
static func sole(side: int, k: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in SOLE:
		out.append(Vector2(p.x * float(signi(side)), p.y) * k)
	if side < 0:
		out.reverse()   # keep the winding
	return out


## Both soles where a giant of scale `k` standing at `xf` (his body's transform) puts them, in world x / z.
static func soles_world(xf: Transform3D, k: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for side: int in [-1, 1]:
		out.append(place(sole(side, k), xf))
	return out


## The widest circle a sole of scale `k` holds (its diameter, m): the size of the largest upright body it covers.
static func sole_cover_diameter(k: float) -> float:
	var s := sole(1, k)
	var best := 0.0
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for p: Vector2 in s:
		lo = lo.min(p)
		hi = hi.max(p)
	var steps := 40
	for i in steps + 1:
		for j in steps + 1:
			var c := lo + (hi - lo) * Vector2(float(i) / steps, float(j) / steps)
			if Geometry2D.is_point_in_polygon(c, s):
				best = maxf(best, _inside_distance(c, s))
	return 2.0 * best


# --------------------------------------------------------------------------- the body

## The footprint of `body` (a CharacterBody3D actor or a prop) on the ground, world x / z: {"circles": [[centre,
## radius]], "polys": [PackedVector2Array], "centre": Vector2 (the middle of its outline's bounds), "bottom",
## "top" (world y), "size": Vector2 (the bounds' extent)}. From its own collision shapes and its hurtboxes'.
static func footprint(body: Node3D) -> Dictionary:
	var circles: Array = []
	var polys: Array = []
	var lo := Vector2.INF
	var hi := -Vector2.INF
	var bottom := INF
	var top := -INF
	for cs: CollisionShape3D in _shapes_of(body):
		var shape := cs.shape
		var xf := cs.global_transform
		var up := xf.basis.y.normalized()
		var s3 := xf.basis.get_scale()
		var r := 0.0
		var half_h := 0.0
		if shape is SphereShape3D:
			r = (shape as SphereShape3D).radius * maxf(s3.x, s3.z)
			half_h = r
		elif (shape is CapsuleShape3D or shape is CylinderShape3D) and absf(up.y) > 0.95:
			r = (shape.get("radius") as float) * maxf(s3.x, s3.z)
			half_h = (shape.get("height") as float) * 0.5 * s3.y
		if r > 0.0:
			var c := Vector2(xf.origin.x, xf.origin.z)
			circles.append([c, r])
			lo = lo.min(c - Vector2(r, r))
			hi = hi.max(c + Vector2(r, r))
			bottom = minf(bottom, xf.origin.y - half_h)
			top = maxf(top, xf.origin.y + half_h)
			continue
		var aabb := _local_aabb(shape)
		if aabb.size == Vector3.ZERO:
			continue
		var pts := PackedVector2Array()
		for i in 8:
			var g := xf * aabb.get_endpoint(i)
			pts.append(Vector2(g.x, g.z))
			bottom = minf(bottom, g.y)
			top = maxf(top, g.y)
		var hull := Geometry2D.convex_hull(pts)
		if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
			hull.remove_at(hull.size() - 1)
		polys.append(hull)
		for p: Vector2 in hull:
			lo = lo.min(p)
			hi = hi.max(p)
	if circles.is_empty() and polys.is_empty():
		return {}
	return {"circles": circles, "polys": polys, "centre": (lo + hi) * 0.5, "bottom": bottom, "top": top,
		"size": hi - lo}


## The collision shapes of a body: its own (an actor's capsule, a prop's Block* shapes) and its hurtboxes'.
static func _shapes_of(body: Node3D) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	for n: Node in body.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		if cs.disabled or cs.shape == null or not cs.is_inside_tree():
			continue
		var owner_body := cs.get_parent()
		if owner_body != body and not (owner_body is Hurtbox):
			continue
		out.append(cs)
	return out


static func _local_aabb(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		var size := (shape as BoxShape3D).size
		return AABB(-size * 0.5, size)
	if shape is CapsuleShape3D or shape is CylinderShape3D:
		var r := shape.get("radius") as float
		var h := shape.get("height") as float
		return AABB(Vector3(-r, -h * 0.5, -r), Vector3(2.0 * r, h, 2.0 * r))
	if shape is SphereShape3D:
		var rs := (shape as SphereShape3D).radius
		return AABB(-Vector3.ONE * rs, Vector3.ONE * 2.0 * rs)
	var mesh := shape.get_debug_mesh()
	return mesh.get_aabb() if mesh != null else AABB()


# --------------------------------------------------------------------------- the rule

## True when the sole `s` (convex; the stage's own, CrushRules.sole: the test is of size, not of place) covers
## footprint `fp` somewhere on it, in the best of COVER_TURNS
## turns: the foot is big enough for the whole body (the size rule). The body's middle is tried at the sole's
## COVER_SPOTS deepest points of a grid over it (the ball of the foot is its widest).
static func covers(s: PackedVector2Array, fp: Dictionary) -> bool:
	if fp.is_empty() or s.size() < 3:
		return false
	var c: Vector2 = fp.centre
	for mid: Vector2 in _spots(s):
		for t in COVER_TURNS:
			var ang := PI * float(t) / float(COVER_TURNS)
			if _fits(s, fp, c, mid, ang):
				return true
	return false


## The middle of a body is tried at this many points of the sole, the deepest first.
const COVER_SPOTS := 8
const SPOT_GRID := 12


static func _spots(s: PackedVector2Array) -> PackedVector2Array:
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for p: Vector2 in s:
		lo = lo.min(p)
		hi = hi.max(p)
	var cand: Array = [[_inside_distance(_centroid(s), s), _centroid(s)]]
	for i in SPOT_GRID + 1:
		for j in SPOT_GRID + 1:
			var q := lo + (hi - lo) * Vector2(float(i) / SPOT_GRID, float(j) / SPOT_GRID)
			if Geometry2D.is_point_in_polygon(q, s):
				cand.append([_inside_distance(q, s), q])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var out := PackedVector2Array()
	for e: Array in cand.slice(0, COVER_SPOTS):
		out.append(e[1])
	return out


## True when the middle of footprint `fp` lies inside the sole `s` (world x / z): the foot came down on it.
static func under(s: PackedVector2Array, fp: Dictionary) -> bool:
	return not fp.is_empty() and Geometry2D.is_point_in_polygon(fp.centre, s)


static func _fits(s: PackedVector2Array, fp: Dictionary, c: Vector2, mid: Vector2, ang: float) -> bool:
	for circ: Array in fp.circles:
		var p := mid + ((circ[0] as Vector2) - c).rotated(ang)
		if not Geometry2D.is_point_in_polygon(p, s) or _inside_distance(p, s) < float(circ[1]) - 1e-6:
			return false
	for poly: PackedVector2Array in fp.polys:
		for q: Vector2 in poly:
			var p2 := mid + (q - c).rotated(ang)
			if not Geometry2D.is_point_in_polygon(p2, s) and _inside_distance(p2, s) > 1e-6:
				return false
	return true


## The distance from `p` to the nearest edge of polygon `s`.
static func _inside_distance(p: Vector2, s: PackedVector2Array) -> float:
	var best := INF
	for i in s.size():
		var a := s[i]
		var b := s[(i + 1) % s.size()]
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best


static func _centroid(s: PackedVector2Array) -> Vector2:
	# the area's centroid (a convex polygon)
	var a2 := 0.0
	var c := Vector2.ZERO
	for i in s.size():
		var p := s[i]
		var q := s[(i + 1) % s.size()]
		var cr := p.cross(q)
		a2 += cr
		c += (p + q) * cr
	if absf(a2) < 1e-12:
		var m := Vector2.ZERO
		for p: Vector2 in s:
			m += p
		return m / float(maxi(s.size(), 1))
	return c / (3.0 * a2)


# --------------------------------------------------------------------------- who

## Why the giant (`attacker`, a CombatEntity) may not crush the actor `target` ("" = he may): see the class notes.
static func refusal(attacker: CombatEntity, target: CombatEntity) -> String:
	if target == null or not is_instance_valid(target) or target == attacker:
		return "none"
	if not target.is_alive() or target.combatant == null or target.combatant.dead:
		return "dead"
	if target.plates != null:
		return "titan"
	if target.combatant.unkillable:
		return "unkillable"
	var rec: Variant = target.actor.get("record") if target.actor != null and is_instance_valid(target.actor) else null
	if typeof(rec) == TYPE_DICTIONARY:
		var r := rec as Dictionary
		if EXCLUDED_ARCHETYPES.has(str(r.get("archetype", ""))):
			return "archetype"
		if r.has("boss") or r.has("boss_outcome"):
			return "boss"
		if bool(r.get("protected", false)):
			return "protected"
	if target.controller != null and target.controller.state == CombatController.State.GRABBED:
		return "held"
	if HitFactory.skip_candidate(attacker, target, true) and not townsfolk(target):
		return "spared"
	return ""


## H6 (decision H6-2; the owner: townsfolk crushable underfoot): a faction's own people - team NEUTRAL with a
## faction (a town's villagers and its guards), not a spectator (the clans' giants watching the Moot) - whom the
## area effects spare (decision 17) but a crush no longer does. A crush of one is a deliberate blow (crush_hit's
## area_effect false), so FactionState counts it as the offence any direct blow is: the town is warned, and a second
## within its window (30 s) turns it hostile. The talkers (protected) and the unkillable stay spared above; allies
## (the player's team) stay spared.
static func townsfolk(target: CombatEntity) -> bool:
	if target == null or not is_instance_valid(target) or target.team != CombatEntity.Team.NEUTRAL:
		return false
	if target.faction == "":
		return false
	return not (is_instance_valid(target.actor) and target.actor.get("spectator") == true)


## The giant's crush on `target_id` (an entity): one HitEvent, the player's (see the class notes).
static func crush_hit(attacker: CombatEntity, target_id: String, instance_id: int, stage: int, from: Vector3,
		at: Vector3) -> HitEvent:
	var e := HitEvent.new()
	e.tick = Sim.tick
	e.instance_id = instance_id
	e.attacker_id = attacker.entity_id
	e.target_id = target_id
	e.action_id = ACTION_ID
	e.power = CRUSH_POWER
	e.attacker_stat = 0.0
	e.ability_multiplier = 1.0
	e.size_policy = "none"
	e.damage_split = {"physical": 1.0}
	e.tags = PackedStringArray(TAGS)
	e.category = "melee"
	e.crit = false
	# H6: a townsperson's crush is a deliberate blow (an offence, FactionState); every other crush stays an area
	# effect as before
	e.area_effect = not townsfolk(Sim.get_entity(target_id))
	e.attacker_growth_stage = stage
	if attacker.combatant != null:
		e.attacker_height_m = attacker.combatant.height_m
	e.attacker_position = from
	e.hit_point = at
	e.distance = Vector2(at.x - from.x, at.z - from.z).length()
	return e
