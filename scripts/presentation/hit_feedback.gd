class_name HitFeedback
extends Node3D
## Presentation-only reactions to combat events: floating damage and heal numbers, hit
## flashes, camera shake, wall-clank sparks, the Heavy Footfall shock ring, and the M2 ability
## effects (P03): the Sweeping Blow sector, the Thunder Roar ring, a rising ring for self buffs,
## sparks for casts and projectile impacts, a ground ring at a predicted landing point (kind
## "aim_preview", which P07 emits during Boulder Hurl's windup), and status tints on actor rigs
## (Stone Skin, slow, Mend, Titan Surge). Listens to Events; never changes gameplay state. Every
## effect respects the comfort settings. Projectile meshes themselves belong to the
## ProjectileSystem.

const NUMBER_POOL := 24
const NUMBER_LIFETIME := 0.9
const SECTOR_LIFETIME := 0.35
const ROAR_LIFETIME := 0.55
const BUFF_LIFETIME := 0.6
## The landing ring stays this long after the last aim_preview, so a sender that emits every
## windup tick keeps it up and it disappears soon after the throw.
const AIM_PREVIEW_HOLD := 0.2
## Status id -> rig tint (alpha = strength), in priority order: the first active one shows.
## P09: the mage's barrier (a ward on an enemy outranks its slow).
const STATUS_TINTS := [
	["status.titan_surge", Color(1.0, 0.55, 0.2, 0.30)],
	["status.stone_skin", Color(0.62, 0.58, 0.50, 0.45)],
	["status.barrier", Color(0.78, 0.58, 1.0, 0.45)],
	["status.slow", Color(0.45, 0.70, 1.0, 0.35)],
	["status.mend", Color(0.45, 1.0, 0.50, 0.30)],
	# B4 (the milestone B gate): the Rootwarden's snare - B3 gave its two seconds a HUD label only, so the bound giant
	# read as nothing but the hit's white flash (the capture tour's still of the bind was a white giant)
	["status.rooted", Color(0.36, 0.27, 0.14, 0.50)],
	["status.frozen_fast", Color(0.86, 0.94, 1.0, 0.70)],   # D1: frozen fast: white with rime
]

var _labels: Array[Label3D] = []
var _ages: Array[float] = []
var _velocity: Array[Vector3] = []
var _next := 0
var _sparks: Array[MeshInstance3D] = []
var _spark_ages: Array[float] = []
var _ring: MeshInstance3D
var _ring_age := 99.0
var _ring_radius := 3.0
var _sector: MeshInstance3D
var _sector_age := 99.0
var _fan_meshes: Dictionary = {}   ## rounded arc degrees -> ArrayMesh (unit radius)
var _roar: MeshInstance3D
var _roar_age := 99.0
var _roar_radius := 6.0
var _buff: MeshInstance3D
var _buff_age := 99.0
var _buff_origin := Vector3.ZERO
var _buff_height := 3.66
var _aim: MeshInstance3D
var _aim_age := 99.0


func _ready() -> void:
	for i in NUMBER_POOL:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = 0.0022
		l.font_size = 30
		l.outline_size = 8
		l.visible = false
		add_child(l)
		_labels.append(l)
		_ages.append(99.0)
		_velocity.append(Vector3.ZERO)
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.18
	spark_mesh.height = 0.36
	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(1.0, 0.85, 0.4)
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 6:
		var s := MeshInstance3D.new()
		s.mesh = spark_mesh
		s.material_override = spark_mat
		s.visible = false
		add_child(s)
		_sparks.append(s)
		_spark_ages.append(99.0)
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	_ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.85, 0.75, 0.55, 0.8)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = ring_mat
	_ring.visible = false
	add_child(_ring)
	_sector = MeshInstance3D.new()
	_sector.material_override = _effect_material(Color(1.0, 0.88, 0.55, 0.55))
	_sector.visible = false
	add_child(_sector)
	_roar = _make_ring(Color(0.70, 0.85, 1.0, 0.85), 0.92)
	_buff = _make_ring(Color(1.0, 0.85, 0.40, 0.85), 0.85)
	_aim = _make_ring(Color(1.0, 0.62, 0.25, 0.80), 0.86)
	Events.hit_resolved.connect(_on_hit_resolved)
	Events.attack_clanked.connect(_on_clank)
	Events.area_pulse.connect(_on_area_pulse)
	Events.ability_effect.connect(_on_ability_effect)
	Events.projectile_impact.connect(_on_projectile_impact)
	Events.healed.connect(_on_healed)
	Events.status_applied.connect(_on_status_applied)
	Events.rime_changed.connect(_on_rime_changed)   # D1: the rime frosting him over as it builds
	Events.status_expired.connect(_on_status_expired)


func _effect_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _make_ring(color: Color, inner: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = 1.0
	mi.mesh = torus
	mi.material_override = _effect_material(color)
	mi.visible = false
	add_child(mi)
	return mi


func _player_rig() -> CameraRig:
	var p := get_tree().get_first_node_in_group("player") as GiantPlayer
	return p.camera_rig if p != null else null


func _on_hit_resolved(_tick: int, r: HitResult) -> void:
	var target := Sim.get_entity(r.event.target_id)
	if target == null:
		return
	var text := ""
	var color := Color.WHITE
	match r.outcome:
		HitResult.Outcome.HIT:
			text = str(r.health_damage)
			color = Color(1.0, 0.85, 0.3) if r.crit else Color.WHITE
			if r.crit:
				text += "!"
			if r.event.action_id == NaturalAbilities.ACTION_ID:
				text = NaturalAbilities.LABEL   # N1: a person eaten
				color = Color(1.0, 0.85, 0.45)
			elif r.event.action_id == CrushRules.ACTION_ID or r.event.action_id == FallRules.ACTION_ID:
				# H4 (H3's follow-up): a crush or a fatal fall reads as what it is, not as its tens of thousands
				text = CrushRules.LABEL if r.event.action_id == CrushRules.ACTION_ID else FallRules.LABEL
				color = Color(1.0, 0.55, 0.35)
			elif r.health_damage == 0 and r.event.power <= 0.0:
				text = ""   # a pure status / morale hit (Thunder Roar): the tint shows it
			elif r.event.plate_state == PlateRules.STATE_ARMOURED:
				# A2: a titan's intact plate took it - grey, and how much stone is left of a breakable one
				var left := int(round(100.0 * float(r.plate.get("left", 0.0)) / maxf(1.0,
					float(target.plates.plate(r.event.plate_id).get("health", 0.0))))) if target.plates != null else 0
				text = "ARMOURED %d" % r.health_damage
				if r.event.guarded:
					# C2: his guard caught it on his shield (how full the guard's meter is now)
					text = "GUARDED %d  (guard %d%%)" % [r.health_damage, int(round(100.0 * float(r.plate.get("meter", 0.0))))]
					if bool(r.plate.get("guard_broken", false)):
						text = "GUARD BROKEN"
				if bool(r.plate.get("broken", false)):
					text = "PLATE BROKEN"
				elif not r.event.guarded and target.plates != null \
						and bool(target.plates.plate(r.event.plate_id).get("breakable", false)):
					text += "  (stone %d%%)" % left
				color = Color(0.72, 0.72, 0.70)
			elif r.event.plate_state == PlateRules.STATE_WEAK:
				text = "WEAK POINT %d" % r.health_damage
				color = Color(1.0, 0.55, 0.2)
		HitResult.Outcome.BLOCKED:
			text = "BLOCK %d" % r.health_damage
			color = Color(0.6, 0.8, 1.0)
		HitResult.Outcome.PARRIED:
			text = "PARRY"
			color = Color(1.0, 0.8, 0.2)
		HitResult.Outcome.GUARD_BROKEN:
			text = "GUARD BREAK %d" % r.health_damage
			color = Color(1.0, 0.4, 0.3)
		HitResult.Outcome.EVADED:
			text = "EVADE"
			color = Color(0.7, 0.9, 0.7)
		HitResult.Outcome.IMMUNE:
			text = "IMMUNE" if r.notes != "not_permitted" else ""
			color = Color(0.7, 0.7, 0.7)
	if r.killed and not (r.event.action_id in [CrushRules.ACTION_ID, FallRules.ACTION_ID, NaturalAbilities.ACTION_ID]):
		text += "  KO"
	if text != "" and Settings.get_value("damage_numbers"):
		# (N1: a body held in a giant's fist - a crush - is drawn there, not at its simulated place: the number on it as
		# drawn; a mouthful's stays at the simulation's mouth, where first person sees it)
		var at := target.anchor_position()
		if r.event.action_id != NaturalAbilities.ACTION_ID:
			at = SkinnedRig.drawn_point(target.actor, at)
		_spawn_number(at + Vector3.UP * 0.6, text, color)
	if r.outcome in [HitResult.Outcome.HIT, HitResult.Outcome.BLOCKED, HitResult.Outcome.GUARD_BROKEN] \
			and target.actor.has_method("flash"):
		var strength := 0.9 if r.outcome == HitResult.Outcome.HIT else 0.45
		target.actor.flash(strength)
		if r.event.action_id != NaturalAbilities.ACTION_ID:   # (N1: a body eaten goes, it is not knocked away)
			_flinch(target.actor, r.event, strength, recoil_strength(r, target))
	if r.event.attacker_id == "player" and r.outcome in [HitResult.Outcome.HIT, HitResult.Outcome.BLOCKED,
			HitResult.Outcome.GUARD_BROKEN] and not (r.event.action_id in [CrushRules.ACTION_ID, NaturalAbilities.ACTION_ID]):
		_impact_burst(r, target)
	var rig := _player_rig()
	if rig == null:
		return
	if target.team == CombatEntity.Team.PLAYER and r.health_damage > 0:
		rig.add_shake(clampf(0.25 + r.health_damage / 120.0, 0.25, 0.7))
		_rumble(0.35, 0.6, 0.18)
	elif r.event.attacker_id == "player" and r.health_damage > 0 and r.event.action_id != NaturalAbilities.ACTION_ID:
		# (N1: a mouthful does not shake the view) C3b (decision C3b-4): a bigger giant's blow shakes the view more (up to 2.2 x at stage 8); Play 1: and a
		# heavier weapon's (WeaponFeel: a hammer's 1.2 x an axe's, fists' 0.75 x)
		var size := clampf((float(rig.profile.get("height_m", 3.66)) - 3.66) / 25.6, 0.0, 1.0)
		rig.add_shake((0.35 if r.event.has_tag("Heavy") else 0.15) * (1.0 + 1.2 * size) * _player_weapon_weight())
		_rumble(0.2, 0.45 if r.event.has_tag("Heavy") else 0.15, 0.1)
	elif r.outcome == HitResult.Outcome.PARRIED and target.team == CombatEntity.Team.PLAYER:
		_rumble(0.5, 0.2, 0.12)


## P50 (plan M11 §2.3): a skinned rig flinches from the side the hit came from (the attacker's place in the
## actor's own frame), weighted by the flash's strength; the rig refuses it during an attack's ACTIVE phase.
## Play 1: every other body (people, brutes, wolves, titans: ActorRig.recoil, QuadrupedRig.recoil) is knocked away
## from the blow at `recoil` (recoil_strength), a killing blow too (its fall goes on from there).
## Presentation only: the rig reads it, nothing reads it back.
func _flinch(actor: Node, event: HitEvent, strength: float, recoil := 0.0) -> void:
	if actor == null or not actor is Node3D:
		return
	var rig: Variant = actor.get("rig") if "rig" in actor else null
	if not rig is Node or not ((rig as Node).has_method("flinch") or (rig as Node).has_method("recoil")):
		rig = actor.get_node_or_null("Visual")
	if not rig is Node:
		return
	var a := actor as Node3D
	var from := event.attacker_position if event.attacker_position != Vector3.ZERO else event.hit_point
	var local := a.global_transform.basis.orthonormalized().inverse() * (from - a.global_position)
	if (rig as Node).has_method("flinch"):
		(rig as Node).call("flinch", local, strength)
	elif (rig as Node).has_method("recoil") and recoil > 0.0:
		(rig as Node).call("recoil", local, recoil)


## Play 1: the weapon's weight of the giant's blows (WeaponFeel; 1 without a giant).
func _player_weapon_weight() -> float:
	var p := get_tree().get_first_node_in_group("player") as GiantPlayer
	return WeaponFeel.weight_of(p) if p != null else 1.0


## Play 1: how hard a hit knocks its body back (0..RECOIL_MAX): a blocked or guard-broken blow half a hit's; a heavy
## (or a blow over HEAVY_POWER) 1.6 x a light's, a heavier weapon more (WeaponFeel); less on a body much bigger than
## its attacker (a titan hardly rocks under a man's sword).
const RECOIL_LIGHT := 0.6
const RECOIL_MAX := 1.4
const HEAVY_POWER := 50.0


static func recoil_strength(r: HitResult, target: CombatEntity) -> float:
	if r == null or r.event == null or target == null:
		return 0.0
	var s := RECOIL_LIGHT if r.outcome == HitResult.Outcome.HIT else RECOIL_LIGHT * 0.5
	var def := GameData.get_action(r.event.action_id)
	if r.event.has_tag("Heavy") or (def != null and (def.kind == "heavy" or def.power > HEAVY_POWER)):
		s *= 1.6
	var attacker := Sim.get_entity(r.event.attacker_id)
	if attacker != null:
		s *= WeaponFeel.weight_of(attacker.actor) if def != null and def.hit_shape == "weapon_arc" else 1.0
		var ratio := attacker.combatant.height_m / maxf(target.combatant.height_m, 0.1) if attacker.combatant != null \
			and target.combatant != null else 1.0
		s *= clampf(ratio, 0.15, 1.0)
	if r.killed:
		s *= 1.25
	return clampf(s, 0.0, RECOIL_MAX)


## Play 1: where the giant's blow lands, a burst of what it struck - sparks off armour, a guard or a titan's plate, and
## from BURST_FROM_K x stage 1's height a cloud of grit and dust as big as the giant and his weapon's weight.
## Presentation only.
const BURST_DUST := Color(0.66, 0.6, 0.52)
const BURST_FROM_K := 3.0


func _impact_burst(r: HitResult, target: CombatEntity) -> void:
	var p := get_tree().get_first_node_in_group("player") as GiantPlayer
	if p == null or target == null or target.actor == null or not (target.actor as Node).is_inside_tree():
		return
	var at := r.event.hit_point if r.event.hit_point != Vector3.ZERO else target.anchor_position()
	var k := float(p.profile.get("height_m", 3.6576)) / 3.6576
	var w := WeaponFeel.weight_of(p) * (1.4 if r.event.has_tag("Heavy") else 1.0)
	var hard := r.outcome != HitResult.Outcome.HIT or r.event.plate_state == PlateRules.STATE_ARMOURED \
		or (target.combatant != null and target.combatant.armor_total() >= 20.0)
	if hard:
		_spark(at)
	if k >= BURST_FROM_K:
		# (a man's-size puff reads as dark specks, not dust: from a giant this big the blow throws up a cloud)
		DustBurst.puff(p.get_parent(), at, (0.35 + 0.25 * k) * w, 5 + int(3.0 * w), (1.2 + 0.6 * k) * w, BURST_DUST)


## Controller rumble, scaled by the vibration setting (0 disables it).
func _rumble(weak: float, strong: float, seconds: float) -> void:
	var scale := float(Settings.get_value("vibration"))
	if scale <= 0.0:
		return
	for device in Input.get_connected_joypads():
		Input.start_joy_vibration(device, clampf(weak * scale, 0.0, 1.0), clampf(strong * scale, 0.0, 1.0), seconds)


func _spawn_number(pos: Vector3, text: String, color: Color) -> void:
	var i := _next
	_next = (_next + 1) % NUMBER_POOL
	var l := _labels[i]
	l.text = text
	l.modulate = color
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.global_position = pos
	l.visible = true
	_ages[i] = 0.0
	var jitter := float((i * 37) % 11 - 5) * 0.08
	_velocity[i] = Vector3(jitter, 1.6, 0.0)


func _on_clank(_tick: int, _actor_id: String, _instance: int, point: Vector3) -> void:
	_spark(point)


func _on_area_pulse(_tick: int, _actor_id: String, action_id: String, center: Vector3, radius: float) -> void:
	var a := GameData.get_action(action_id)
	if a != null and float(a.param("morale_damage", 0.0)) > 0.0:
		return   # a roar: its own ring (ability_effect "roar")
	_ring.global_position = center + Vector3.UP * 0.1
	_ring_radius = radius
	_ring_age = 0.0
	_ring.visible = true
	var rig := _player_rig()
	if rig != null:
		rig.add_shake(0.55)


# --------------------------------------------------------------------------- M2 ability effects (P03)

func _on_ability_effect(_tick: int, actor_id: String, _action_id: String, kind: String,
		center: Vector3, radius: float, yaw: float, arc_deg: float) -> void:
	var rig := _player_rig()
	var by_player := actor_id == "player"
	match kind:
		"sector":
			_sector.mesh = _fan_mesh(arc_deg)
			_sector.global_position = center + Vector3.UP * 0.12
			_sector.rotation = Vector3(0.0, yaw, 0.0)
			_sector.scale = Vector3(radius, 1.0, radius)
			_sector_age = 0.0
			_sector.visible = true
			if rig != null and by_player:
				rig.add_shake(0.3)
		"roar":
			_roar.global_position = center + Vector3.UP * 0.4
			_roar_radius = radius
			_roar_age = 0.0
			_roar.visible = true
			if rig != null:
				rig.add_shake(0.4)
			_rumble(0.4, 0.2, 0.2)
		"self_buff":
			var e := Sim.get_entity(actor_id)
			_buff_height = e.combatant.height_m if e != null else 3.66
			_buff_origin = center
			_buff_age = 0.0
			_buff.visible = true
		"cast":
			_spark(center)
		"aim_preview":
			# A ground ring at the predicted landing point, `radius` wide (the splash; 1 m when
			# 0). Each emit moves it and keeps it up for AIM_PREVIEW_HOLD.
			var r := radius if radius > 0.0 else 1.0
			_aim.global_position = center + Vector3.UP * 0.1
			_aim.scale = Vector3(r, 1.0, r)
			_aim_age = 0.0
			_aim.visible = true


## Whether the effect of an ability_effect `kind` ("sector", "roar", "self_buff",
## "aim_preview"), or "pulse" (the Footfall ring), is showing now (tests, debug).
func effect_visible(kind: String) -> bool:
	match kind:
		"sector":
			return _sector.visible
		"roar":
			return _roar.visible
		"self_buff":
			return _buff.visible
		"aim_preview":
			return _aim.visible
		"pulse":
			return _ring.visible
	return false


func _on_projectile_impact(_tick: int, _projectile_id: int, point: Vector3, _hit_entity_id: String) -> void:
	_spark(point)


func _on_healed(_tick: int, entity_id: String, amount: float, _source_id: String) -> void:
	var e := Sim.get_entity(entity_id)
	if e == null or amount <= 0.0 or not Settings.get_value("damage_numbers"):
		return
	_spawn_number(e.anchor_position() + Vector3.UP * 0.9, "+%d" % roundi(amount), Color(0.5, 1.0, 0.55))


func _on_status_applied(_tick: int, entity_id: String, _status_id: String, _source_id: String,
		_duration_s: float) -> void:
	_refresh_tint(entity_id)


func _on_status_expired(_tick: int, entity_id: String, _status_id: String) -> void:
	_refresh_tint(entity_id)


## The first STATUS_TINTS entry the entity has, on the rig tint_target() finds (actors without
## one: none).
func _refresh_tint(entity_id: String) -> void:
	var e := Sim.get_entity(entity_id)
	if e == null or e.actor == null or not is_instance_valid(e.actor):
		return
	var rig := tint_target(e.actor)
	if rig == null:
		return
	var tint := Color(0.0, 0.0, 0.0, 0.0)
	for entry: Array in STATUS_TINTS:
		if e.combatant.statuses.has(str(entry[0])):
			tint = entry[1]
			break
	if tint.a <= 0.0:
		tint = rime_tint(e)
	rig.call("set_status_tint", tint)


## D1: the rime's frost on a giant (PlayerRime): a pale ice-white over him, stronger as it builds (none without).
static func rime_tint(e: CombatEntity) -> Color:
	var r: Variant = e.actor.get("rime") if e.actor != null and "rime" in e.actor else null
	if r == null or not (r is Object) or float(r.get("rime")) <= 0.5:
		return Color(0.0, 0.0, 0.0, 0.0)
	return Color(0.84, 0.93, 1.0, 0.5 * clampf(float(r.get("rime")) / 100.0, 0.0, 1.0))


func _on_rime_changed(_tick: int, entity_id: String, _rime: float) -> void:
	_refresh_tint(entity_id)


## The rig that shows an actor's status tint: its `rig` (an ActorRig: the giant, soldiers,
## archers, mages) or else its Visual child when that rig has set_status_tint() - the wolf's
## QuadrupedRig is not an ActorRig (FOLLOWUPS, M2 gate: wolves showed no tint). Null when none.
static func tint_target(actor: Node) -> Object:
	var rig: Variant = actor.get("rig")
	if rig is Object and is_instance_valid(rig) and (rig as Object).has_method("set_status_tint"):
		return rig
	var visual := actor.get_node_or_null("Visual")
	if visual != null and visual.has_method("set_status_tint"):
		return visual
	return null


func _spark(point: Vector3) -> void:
	for i in _sparks.size():
		if _spark_ages[i] > 0.25:
			_sparks[i].global_position = point
			_sparks[i].visible = true
			_spark_ages[i] = 0.0
			return


## A flat fan of `arc_deg` around local -Z with radius 1 (scaled by the sector radius).
func _fan_mesh(arc_deg: float) -> ArrayMesh:
	var key := int(roundf(arc_deg))
	if _fan_meshes.has(key):
		return _fan_meshes[key]
	var segments := maxi(6, int(arc_deg / 6.0))
	var half := deg_to_rad(arc_deg * 0.5)
	var verts := PackedVector3Array()
	for i in segments:
		var a0 := lerpf(-half, half, float(i) / segments)
		var a1 := lerpf(-half, half, float(i + 1) / segments)
		verts.append(Vector3.ZERO)
		verts.append(Vector3(-sin(a0), 0.0, -cos(a0)))
		verts.append(Vector3(-sin(a1), 0.0, -cos(a1)))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_fan_meshes[key] = mesh
	return mesh


func _process(delta: float) -> void:
	_process_ability_effects(delta)
	for i in _labels.size():
		if _ages[i] >= NUMBER_LIFETIME:
			continue
		_ages[i] += delta
		var l := _labels[i]
		l.global_position += _velocity[i] * delta
		var fade := clampf(1.0 - (_ages[i] / NUMBER_LIFETIME), 0.0, 1.0)
		l.modulate.a = fade
		l.outline_modulate.a = fade * 0.85
		if _ages[i] >= NUMBER_LIFETIME:
			l.visible = false
	for i in _sparks.size():
		if _spark_ages[i] < 0.25:
			_spark_ages[i] += delta
			var k := 1.0 + _spark_ages[i] * 6.0
			_sparks[i].scale = Vector3.ONE * k
			if _spark_ages[i] >= 0.25:
				_sparks[i].visible = false
	if _ring_age < 0.45:
		_ring_age += delta
		var t := clampf(_ring_age / 0.45, 0.0, 1.0)
		var s := lerpf(0.4, 1.0, t) * _ring_radius
		_ring.scale = Vector3(s, 1.0, s)
		var mat := _ring.material_override as StandardMaterial3D
		mat.albedo_color.a = 0.8 * (1.0 - t)
		if _ring_age >= 0.45:
			_ring.visible = false


func _process_ability_effects(delta: float) -> void:
	if _sector_age < SECTOR_LIFETIME:
		_sector_age += delta
		var t := clampf(_sector_age / SECTOR_LIFETIME, 0.0, 1.0)
		(_sector.material_override as StandardMaterial3D).albedo_color.a = 0.55 * (1.0 - t)
		if _sector_age >= SECTOR_LIFETIME:
			_sector.visible = false
	if _roar_age < ROAR_LIFETIME:
		_roar_age += delta
		var t := clampf(_roar_age / ROAR_LIFETIME, 0.0, 1.0)
		var s := lerpf(0.2, 1.0, 1.0 - (1.0 - t) * (1.0 - t)) * _roar_radius
		_roar.scale = Vector3(s, 1.0, s)
		(_roar.material_override as StandardMaterial3D).albedo_color.a = 0.85 * (1.0 - t)
		if _roar_age >= ROAR_LIFETIME:
			_roar.visible = false
	if _buff_age < BUFF_LIFETIME:
		_buff_age += delta
		var t := clampf(_buff_age / BUFF_LIFETIME, 0.0, 1.0)
		var r := 0.4 * _buff_height
		_buff.global_position = _buff_origin + Vector3.UP * (_buff_height * t)
		_buff.scale = Vector3(r, 1.0, r)
		(_buff.material_override as StandardMaterial3D).albedo_color.a = 0.85 * (1.0 - t)
		if _buff_age >= BUFF_LIFETIME:
			_buff.visible = false
	if _aim.visible:
		_aim_age += delta
		if _aim_age >= AIM_PREVIEW_HOLD:
			_aim.visible = false
