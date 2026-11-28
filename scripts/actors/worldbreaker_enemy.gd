class_name WorldbreakerEnemy
extends HeirEnemy
## F1: the Worldbreaker (enemy.worldbreaker, 60 m) - the first titan, chained under the mountains by the first giants and
## the old kings until the rock grew over him; the last chain torn out at the Hornstone woke him. A signature titan
## (TitanEnemy: his plates, phases, the circling and the hug answers, a phase's arena hazard, the topple on his fetters)
## who carries the last chain on his left wrist: HeirEnemy's chain - thrown round the giant's legs (his cast: the
## action's `fetter` "hook", PlayerFetter), hauled in (the haul) and, on a giant it holds, the Grasp (heir.breaker). What
## he adds is his size and his heart (decision F1-3; his record's `worldbreaker`):
##
## * **His heart** (worldbreaker.heart_region): a knot of cold crystal in his breast, the one place a blow truly hurts
##   him (PlateSet.region_mults: heart_mult). The breaststone over it (heart_cover) holds its hurtbox and lock anchor
##   out of the world until it breaks; his last phase's Sundering tears it off. It stands over a stage-10 giant's head
##   while he stands: bring him down to strike it.
## * **Pulled off his feet.** The giant his chain holds tears it as PlayerFetter says (a pull or a heave). A heave
##   (a heavy blow begun while bound) by a giant of the first giants' height (heave_stage: 140 ft) while he hauls on the chain or reaches for the giant with the Grasp - his weight
##   is on the chain then - pulls him down onto his knee for heave_down_s (a down of his topple's kneel and rise: the
##   heart comes down with his breast); any other tear (or a heave while he is not leaning on it) only rocks him
##   (pull_stagger_s).
## * **His boulders.** The Heave's boulder lies where it lands (Events.projectile_impact of his own projectile), up to
##   boulder_max at once, for boulder_keep_s: a giant of boulder_stage or more lifts it (WorldbreakerBoulder, the
##   interact) and hurls it back (hurl_boulder): it strikes him boulder_flight_s later as the giant's own blow
##   (boulder_action) - on the breaststone (it cracks it), in the heart once it is bare.
## Everything is decided from the sim's clock, the projectiles' impacts and his brain's RNG, so a seeded fight repeats.

const PULLED_DOWN := "pulled_down"

var wb: Dictionary = {}
## The breaststone off: his heart bare.
var heart_open := false
## Boulder id -> {"p": Vector3, "since": tick, "node": WorldbreakerBoulder or null}.
var boulders: Dictionary = {}
## Tallies this attempt (tests, the duel report).
var pulled_down := 0
var rocked := 0
var boulders_landed := 0
var boulders_hurled := 0
var heart_hits := 0
var heart_damage := 0.0
var sundered := false
var _heart_boxes: Array[Hurtbox] = []
var _cover_boxes: Array[Hurtbox] = []
var _heart_anchor: Node3D = null
var _heart_layer := HitQueryAdapter.LAYER_HURTBOX
var _my_projectiles := {}
var _flights: Array = []
var _next_boulder := 1
var _heaves_seen := {}
var _haul_due := false


func _ready() -> void:
	super()
	wb = record.get("worldbreaker", {}) if typeof(record.get("worldbreaker")) == TYPE_DICTIONARY else {}
	var region := heart_region()
	var cover_region := ""
	if entity.plates != null:
		cover_region = str(entity.plates.plate(heart_cover()).get("region", ""))
	for n in find_children("*", "Hurtbox", true, false):
		var hb := n as Hurtbox
		if hb != null and hb.region == region:
			_heart_boxes.append(hb)
		elif hb != null and cover_region != "" and hb.region == cover_region:
			_cover_boxes.append(hb)
	_heart_anchor = get_node_or_null(NodePath("Anchors/" + str(wb.get("heart_anchor", "PlateHeart")))) as Node3D
	if entity.plates != null:
		entity.plates.region_mults[region] = [float(wb.get("heart_mult", 2.6)), float(wb.get("heart_poise_mult", 1.0))]
	for pair: Array in [[Events.projectile_spawned, _on_projectile_spawned], [Events.projectile_impact, _on_projectile_impact],
			[Events.hit_resolved, _on_any_hit_f1]]:
		if not (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).connect(pair[1])
	controller.phase_entered.connect(_on_wb_phase)
	_set_heart(false)


func _exit_tree() -> void:
	super()
	for pair: Array in [[Events.projectile_spawned, _on_projectile_spawned], [Events.projectile_impact, _on_projectile_impact],
			[Events.hit_resolved, _on_any_hit_f1]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])
	_free_boulder_nodes()


func heart_region() -> String:
	return str(wb.get("heart_region", "heart"))


func heart_cover() -> String:
	return str(wb.get("heart_cover", "breaststone"))


func sim_step(tick: int, dt: float) -> void:
	_f1_step(tick)
	super(tick, dt)


func _f1_step(tick: int) -> void:
	if entity == null:
		return
	_flights_step(tick)
	if not entity.is_alive():
		return
	_haul_step_f1()
	var open := entity.plates != null and entity.plates.is_broken(heart_cover())
	if open != heart_open:
		_set_heart(open)
	var keep := ActionDef.seconds_to_ticks(float(wb.get("boulder_keep_s", 40.0)))
	for id: String in boulders.keys():
		if tick - int(boulders[id].since) > keep:
			_drop_boulder(id)


# --------------------------------------------------------------------------- the heart

func _set_heart(open: bool) -> void:
	heart_open = open
	for hb in _heart_boxes:
		if is_instance_valid(hb):
			hb.collision_layer = _heart_layer if open else 0
	for hb in _cover_boxes:
		if is_instance_valid(hb):
			hb.collision_layer = 0 if open else _heart_layer
	if is_inside_tree() and entity != null:
		Events.knot_exposed.emit(Sim.tick, entity.entity_id, open)


## The lock's candidates, and his heart while it is bare and within the giant's reach (it frames it first).
func lock_candidates(viewer_height: float) -> Array:
	var out := super(viewer_height)
	if not heart_open or _heart_anchor == null or not is_instance_valid(_heart_anchor):
		return out
	var viewer := _lock_viewer()
	if viewer == null or viewer_height <= 0.0:
		return out
	var at := _heart_anchor.global_position
	var reach := viewer_height * LOCK_REACH_SHARE + LOCK_REACH_SLACK_M
	if at.y - global_position.y > reach:
		return out
	var viewer_pos := viewer.global_position + Vector3.UP * viewer_height * 0.75
	var comfortable := at.y - global_position.y <= viewer_height * LOCK_COMFORT_SHARE
	var score := at.distance_to(viewer_pos) - LOCK_WEAK_BONUS_M * 2.0 + (0.0 if comfortable else LOCK_HIGH_PENALTY_M)
	out.append({"id": heart_region(), "at": at, "score": score, "high": comfortable, "broken": true})
	return out


func heart_point() -> Vector3:
	return _heart_anchor.global_position if _heart_anchor != null and is_instance_valid(_heart_anchor) else Vector3.INF


func _on_any_hit_f1(_tick: int, r: HitResult) -> void:
	if r == null or r.event == null or not is_instance_valid(self) or entity == null:
		return
	if r.event.target_id == entity.entity_id and r.outcome == HitResult.Outcome.HIT and r.event.region == heart_region():
		heart_hits += 1
		heart_damage += r.health_damage


# --------------------------------------------------------------------------- his chain: pulled off his feet

## The chain wrapped round the giant: he hauls at once (no pause between the cast and the haul: they are one move).
func _on_fetter_bound(tick: int, entity_id: String, anchor_id: String, kind: String, count: int) -> void:
	super(tick, entity_id, anchor_id, kind, count)
	if entity != null and anchor_id == entity.entity_id:
		_haul_due = true


## The haul forced as soon as the cast's recovery is over (at any range: the chain is his reach), while it holds.
func _haul_step_f1() -> void:
	if not _haul_due:
		return
	var hb := heir_brain()
	var f := _target_fetter()
	if f == null or not f.holds(entity.entity_id) or is_down() or controller.state == CombatController.State.STAGGERED:
		_haul_due = false
		return
	var a := controller.action
	if a != null and a.id != str(heir.get("hook", "")):
		return
	if a != null and controller.phase() != ActionDef.Phase.RECOVERY:
		return
	var haul := GameData.get_action(str(heir.get("haul", "")))
	if haul == null:
		_haul_due = false
		return
	if a != null:
		controller.call("_finish_action", true)
	controller.force_action(haul)
	_haul_due = false
	if hb != null:
		hb.set("_answer", "")
		hb.set("_answer_kind", "")
		hb.strike_ready_tick = maxi(hb.strike_ready_tick, Sim.tick + haul.windup_ticks + haul.active_ticks + haul.recovery_ticks)

## Whether his weight is on the chain now: the haul running, or the Grasp's reach.
func leaning_on_chain() -> bool:
	var a := controller.action
	if a == null:
		return false
	if a.id == str(heir.get("haul", "")):
		return true
	return a.id == str(heir.get("breaker", "")) and controller.phase() == ActionDef.Phase.WINDUP


## PlayerFetter: the giant tore his chain. A heave while he leans on it pulls him down onto his knee; else he rocks.
func chain_torn(by: Node3D) -> void:
	if not entity.is_alive() or yielded:
		return
	var f: PlayerFetter = by.get("fetter") as PlayerFetter if by != null else null
	var key := by.get_instance_id() if by != null else 0
	var heaves := f.torn_heave if f != null else 0
	var heaved := heaves > int(_heaves_seen.get(key, 0))
	_heaves_seen[key] = heaves
	yanks += 1
	_haul_left_m = 0.0
	var tall := by is GiantPlayer and (by as GiantPlayer).current_growth_stage() >= int(wb.get("heave_stage", 10))
	if heaved and tall and leaning_on_chain() and not is_down():
		var down := {"id": "chain", "region": "legs", "effect": PlateRules.EFFECT_TOPPLE,
			"down_s": float(wb.get("heave_down_s", 6.0))}
		if _topple("chain", down):
			pulled_down += 1
			return
	rocked += 1
	if controller.action != null:
		controller.call("_finish_action", true)
	controller.buffer.clear()
	entity.stagger(float(wb.get("pull_stagger_s", 2.4)), YANK_REASON)


## Where the last chain leaves him: the manacle on his left wrist (the rig's, when it is drawn).
func chain_point() -> Vector3:
	var v := get_node_or_null("Visual")
	if v != null and v.has_method("chain_eye") and v.is_inside_tree() and DisplayServer.get_name() != "headless":
		var p: Vector3 = v.call("chain_eye")
		if p.is_finite() and p != Vector3.ZERO:
			return p
	var h := float(record.get("height_m", 60.0))
	return global_position + global_transform.basis * Vector3(-0.18 * h, 0.33 * h, -0.1 * h)


# --------------------------------------------------------------------------- his boulders

func _on_projectile_spawned(_tick: int, projectile_id: int, owner_id: String, action_id: String, ...rest: Array) -> void:
	if entity != null and owner_id == entity.entity_id and action_id == "ability.worldbreaker_heave":
		_my_projectiles[projectile_id] = true


func _on_projectile_impact(tick: int, projectile_id: int, position: Vector3, _hit_entity_id: String) -> void:
	if not _my_projectiles.has(projectile_id):
		return
	_my_projectiles.erase(projectile_id)
	if entity == null or not entity.is_alive() or not is_inside_tree():
		return
	var at := position
	at.y = _ground_y(at, position.y)
	land_boulder(at, tick)


## A boulder of his lies at `at` (the oldest goes when boulder_max lie). Returns its id.
func land_boulder(at: Vector3, tick: int = -1) -> String:
	if tick < 0:
		tick = Sim.tick
	var most := int(wb.get("boulder_max", 3))
	while boulders.size() >= most and most > 0:
		var oldest := ""
		for id: String in boulders:
			if oldest == "" or int(boulders[id].since) < int(boulders[oldest].since):
				oldest = id
		_drop_boulder(oldest)
	var id := "b%d" % _next_boulder
	_next_boulder += 1
	boulders[id] = {"p": at, "since": tick, "node": null}
	boulders_landed += 1
	_spawn_boulder_node(id, at)
	return id


func boulder_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in boulders:
		out.append(id)
	out.sort()
	return out


## The giant `g` lifts boulder `id` and hurls it back at him: false when it does not lie within reach or the giant is not
## tall enough to lift it.
func hurl_boulder(id: String, g: GiantPlayer) -> bool:
	if not boulders.has(id) or g == null or not entity.is_alive() or g.entity == null or not g.entity.is_alive():
		return false
	if g.current_growth_stage() < int(wb.get("boulder_stage", 10)):
		return false
	var reach := float(wb.get("boulder_reach_m", 12.0)) + _giant_radius(g)
	if _flat(g.global_position, boulders[id].p) > reach + 1e-3:
		return false
	_drop_boulder(id)
	boulders_hurled += 1
	_flights.append({"due": Sim.tick + ActionDef.seconds_to_ticks(float(wb.get("boulder_flight_s", 0.8))),
		"giant": g.entity.entity_id, "from": g.global_position + Vector3.UP * float(g.entity.combatant.height_m) * 0.9})
	Events.shard_dealt.emit(Sim.tick, entity.entity_id, id, "hurled")
	return true


## The hurled boulders in flight (the rig draws them): [{"from", "to", "since", "due"}].
func boulder_flights() -> Array:
	var out: Array = []
	for f: Dictionary in _flights:
		out.append({"from": f.from, "due": f.due})
	return out


func _flights_step(tick: int) -> void:
	var i := 0
	while i < _flights.size():
		var f: Dictionary = _flights[i]
		if tick < int(f.due):
			i += 1
			continue
		_flights.remove_at(i)
		var e := Sim.get_entity(str(f.giant))
		if e == null or not is_instance_valid(e.actor) or not entity.is_alive():
			continue
		var g := e.actor as GiantPlayer
		var a := GameData.get_action(str(wb.get("boulder_action", "")))
		if g == null or a == null or g.attack == null:
			continue
		var ctx := g.attack.runner.context()
		ctx.instance_id = Sim.new_instance_id()
		ctx.registry = HitRegistry.new()
		ctx.area_effect = true
		var cover := entity.plates.plate(heart_cover()) if entity.plates != null else {}
		var at := heart_point() if heart_point().is_finite() else global_position + Vector3.UP * float(record.get("height_m", 60.0)) * 0.72
		var cand := {"entity": entity, "hurtbox": null, "point": at, "substep": 0,
			"distance": _flat(g.global_position, global_position)}
		var hit := HitFactory.build(ctx, a, cand, 1, tick)
		hit.region = heart_region() if heart_open else str(cover.get("region", "chest"))
		Sim.queue_hit(hit)


func _spawn_boulder_node(id: String, at: Vector3) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var n := WorldbreakerBoulder.new()
	n.name = "Boulder_%s_%s" % [entity.entity_id, id]
	n.titan = self
	n.boulder_id = id
	n.interact_id = "%s.boulder.%s" % [entity.entity_id, id]
	n.radius_m = float(wb.get("boulder_reach_m", 12.0))
	n.requires_stage = int(wb.get("boulder_stage", 10))
	n.stage_message = "Only a giant of the first giants' height can lift it. Grow to stage %d." % n.requires_stage
	parent.add_child(n)
	n.global_position = at
	boulders[id]["node"] = n


func _drop_boulder(id: String) -> void:
	if not boulders.has(id):
		return
	var n: Variant = boulders[id].get("node")
	if n != null and is_instance_valid(n):
		(n as Node).queue_free()
	boulders.erase(id)


func _free_boulder_nodes() -> void:
	for id: String in boulders.keys():
		_drop_boulder(id)


# --------------------------------------------------------------------------- his phases

## The Sundering (his last phase's entry, ACTIVE): the breaststone torn off, whole or not.
func _on_wb_phase(a: ActionDef, _instance_id: int, phase: int) -> void:
	if a == null or phase != ActionDef.Phase.ACTIVE or not entity.is_alive():
		return
	if a.id == "ability.worldbreaker_sunder":
		sunder()


func sunder() -> bool:
	if sundered or entity.plates == null:
		return false
	sundered = true
	var cover := heart_cover()
	if not entity.plates.is_broken(cover) and entity.plates.force_break(cover):
		plate_breaks.append(cover)
		Events.plate_broken.emit(Sim.tick, entity.entity_id, cover)
	return true


func _p34_reset_extra() -> void:
	super()
	_free_boulder_nodes()
	boulders.clear()
	_flights.clear()
	_my_projectiles.clear()
	_haul_due = false
	sundered = false
	pulled_down = 0
	rocked = 0
	boulders_landed = 0
	boulders_hurled = 0
	heart_hits = 0
	heart_damage = 0.0
	_set_heart(false)


func on_entity_died(killer_id: String) -> void:
	super(killer_id)
	_free_boulder_nodes()


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _giant_radius(g: GiantPlayer) -> float:
	var h := g.entity.combatant.height_m if g != null and g.entity != null else 10.0
	return h * 0.196


func get_rig_state() -> Dictionary:
	var s := super()
	var list := {}
	for id: String in boulders:
		list[id] = {"p": boulders[id].p, "since": boulders[id].since}
	s["boulders"] = list
	s["flights"] = boulder_flights()
	s["heart_open"] = heart_open
	s["pulled_down"] = is_down() and down_plate == "chain"
	s["phase_index"] = brain.phase_index if brain != null else 0
	return s


func get_debug_info() -> Dictionary:
	var d := super()
	d["worldbreaker"] = "heart %s, boulders %d (hurled %d), pulled down %d, rocked %d" % [
		"BARE" if heart_open else "covered", boulders.size(), boulders_hurled, pulled_down, rocked]
	return d
