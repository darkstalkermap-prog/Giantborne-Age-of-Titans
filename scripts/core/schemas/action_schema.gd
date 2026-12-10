extends RefCounted
## Schema module for "action" records (attacks, abilities, dodge, block, jump, sprint).
## Loaded by DataValidator's registry (see data_validator.gd for the module contract).
##
## Anchors: a package listed below adds its fields under its own anchor in fields() and its
## checks under its own anchor in semantic(), and edits nothing else in this file.

const U := preload("res://scripts/core/schemas/schema_util.gd")


static func fields() -> Dictionary:
	var f := {
		"kind": U.str_field(true, DataValidator.ACTION_KINDS),
		"hotbar_label": U.str_field(),
		"power": U.num(0.0),
		"damage_type": U.str_field(false, DataValidator.DAMAGE_TYPES),
		"damage_split": {"t": "dict", "keys_enum": DataValidator.DAMAGE_TYPES, "values": U.num(0.0, 1.0)},
		"ability_multiplier": U.num(0.0),
		"stamina_cost": U.num(0.0),
		"essence_cost": U.num(0.0),
		"fury_cost": U.num(0.0),
		"cooldown_s": U.num(0.0),
		"windup_s": U.num(0.0),
		"active_s": U.num(0.0),
		"recovery_s": U.num(0.0),
		"poise_damage": U.num(0.0),
		"max_hits_per_target": U.int_field(1),
		"tags": {"t": "array", "items": "string", "items_enum": DataValidator.TAGS},
		"category": U.str_field(false, DataValidator.ATTACK_CATEGORIES),
		"uses_weapon": {"t": "bool"},
		"crit_eligible": {"t": "bool"},
		"size_policy": U.str_field(false, DataValidator.SIZE_POLICIES),
		"flat_penetration": U.num(0.0),
		"chain_next": U.ref("action", false, true),
		"chain_window_s": U.num(0.0),
		"hit_shape": U.str_field(false, DataValidator.HIT_SHAPES),
		"radius_m": U.pos(),
		"height_m": U.pos(),
		"arc": {"t": "dict", "fields": {
			"windup_yaw_deg": U.num(-180.0, 180.0, true),
			"windup_pitch_deg": U.num(-89.0, 89.0, true),
			"yaw_start_deg": U.num(-180.0, 180.0, true),
			"yaw_end_deg": U.num(-180.0, 180.0, true),
			"pitch_start_deg": U.num(-89.0, 89.0, true),
			"pitch_end_deg": U.num(-89.0, 89.0, true),
		}},
		"cancels": {"t": "array", "items": "dict", "item_fields": {
			"into": {"t": "array", "req": true, "items": "string", "items_enum": DataValidator.CANCEL_INTO},
			"phase": U.str_field(true, DataValidator.PHASES),
			"after_s": U.num(0.0),
		}},
		"movement": {"t": "dict", "fields": {
			"windup_speed_mult": U.num(0.0),
			"active_speed_mult": U.num(0.0),
			"recovery_speed_mult": U.num(0.0),
		}},
		"knockback_impulse": U.num(0.0),
		"knockback_max_speed": U.num(0.0),
		"tracking_fraction": U.num(0.0, 1.0),
		"soft_target_max_deg": U.num(0.0, 45.0),
		"unlock_stage": U.int_field(1, 10),
		# Character level needed to use the action (CombatController.level; 99 = gating off).
		"unlock_level": U.int_field(1, 20),
		"interrupt_policy": U.str_field(false, DataValidator.INTERRUPT_POLICIES),
		"duration_s": U.pos(),
		"move_s": U.pos(),
		"iframe_start_s": U.num(0.0),
		"iframe_end_s": U.num(0.0),
		"distance_m": U.num(0.0),
		"parry_window_s": U.pos(),
		"parry_extra_stamina": U.num(0.0),
		"parry_poise_damage": U.num(0.0),
		"coverage_deg": U.num(0.0, 360.0),
		"physical_reduction": U.num(0.0, 1.0),
		"elemental_reduction": U.num(0.0, 1.0),
		"impact_stamina_factor": U.num(0.0),
		"guard_break_damage_fraction": U.num(0.0, 1.0),
		"guard_break_stagger_s": U.num(0.0),
		"move_speed_mult": U.num(0.0),
		"velocity_mps": U.num(0.0),
		"drain_per_s": U.num(0.0),
		"speed_mult": U.pos(),
		"resume_threshold": U.num(0.0),
	}
	## @anchor P03
	f.merge({
		# Sector pulse: a cylinder pulse kept to |yaw delta| <= sector_deg / 2 of the facing.
		"sector_deg": {"t": "number", "gt": 0.0, "max": 360.0},
		# Pulse radius: "fixed" (radius_m / radius_by_stage_m) or the profile's melee_reach_m.
		"radius_from": U.str_field(false, ["fixed", "melee_reach"]),
		# Pulse radius per growth stage (index = stage - 1; the last entry beyond the list).
		"radius_by_stage_m": {"t": "array", "items": "number"},
		# Statuses the actor gives itself when the action enters ACTIVE.
		"self_statuses": {"t": "array", "items": "dict", "item_fields": {
			"status": U.ref("status_effect", true),
			"magnitude": U.num(),
			"duration_s": U.pos(),
		}},
		# Statuses a HIT applies (on BLOCKED only the entries with on_blocked).
		"on_hit_statuses": {"t": "array", "items": "dict", "item_fields": {
			"status": U.ref("status_effect", true),
			"magnitude": U.num(),
			"duration_s": U.pos(),
			"on_blocked": U.bool_field(),
		}},
		# Morale the defender loses on HIT or BLOCKED (actor.on_morale_delta).
		"morale_damage": U.num(0.0),
		# Required for hit_shape "projectile". launch_offset_m is stage-1 local (scaled by k).
		"projectile": {"t": "dict", "fields": {
			"speed_mps": U.pos(true),
			"radius_m": U.pos(true),
			"range_m": U.pos(true),
			"gravity_mps2": U.num(0.0),
			"aim": U.str_field(false, DataValidator.AIM_MODES),
			"arc_to_target": U.bool_field(),
			"launch_offset_m": U.vec3(),
			"visual": U.str_field(false, DataValidator.PROJECTILE_VISUALS),
			"impact_radius_m": U.num(0.0),
			"impact_height_m": U.pos(),
			"pierce": U.bool_field(),
		}},
	})

	## @anchor P04
	# Scripted actor motion during one phase (wolf lunge, boss charge, grab lunge), the
	# telegraph EnemyActor announces on WINDUP, and the range band brains pick attacks by
	# (measured from the target's capsule surface).
	f.merge({
		"motion": {"t": "dict", "fields": {
			"phase": U.str_field(true, DataValidator.PHASES),
			"speed_mps": U.pos(true),
			"max_distance_m": U.pos(),
			"stop_on_wall": U.bool_field(),
			"on_wall_action": U.ref("action", false, true),
			"steer_deg_s": U.num(0.0),
			"approach_stop_m": U.num(0.0)}},
		"telegraph": {"t": "dict", "fields": {
			"shape": U.str_field(true, DataValidator.TELEGRAPH_SHAPES),
			"radius_m": U.pos(),
			"length_m": U.pos(),
			"width_m": U.pos(),
			"arc_deg": {"t": "number", "gt": 0.0, "max": 360.0}}},
		"ai_min_range_m": U.num(0.0),
		"ai_max_range_m": U.pos(),
	})
	# M2 gate: the pitch at the middle of a weapon arc (AttackGeometry.arc_point: the quadratic
	# through start, middle and end), so the stage-1 light chain dips low enough for a wolf at
	# the giant's feet while its far ends still reach a soldier.
	(f.arc.fields as Dictionary)["pitch_mid_deg"] = U.num(-89.0, 89.0)

	## @anchor P07
	# Grab actions (hit_shape "grab", run in EXECUTING; PlayerGrab): "hold" lifts the target,
	# "crush" also squeezes it with the action's hit, then lets go when release_after is set.
	# max_mass caps what this action works on below the stage's grab_capacity (Crushing Grip:
	# small, so a stage-3 giant can lift an ogre but not crush it).
	f.merge({
		"grab": {"t": "dict", "fields": {
			"mode": U.str_field(true, ["hold", "crush"]),
			"release_after": U.bool_field(),
			"max_mass": U.str_field(false, DataValidator.MASS_CLASSES)}},
	})

	## @anchor P09
	# A cast on an ally (the mage's barrier, plan §3.9): it has no hit (hit_shape "none"); when it
	# enters ACTIVE its on_hit_statuses land on the ally the caster's brain picked, or on the
	# caster itself (EnemyActor.apply_ally_cast).
	f.merge({"targets_ally": U.bool_field()})

	## @anchor P11a

	# M6-M9 (written by P20, plan M6-M9 §1.5).
	## @anchor P26
	# P26 (plan M6-M9 §2.9): a projectile's range per growth stage (index = stage - 1; the last entry
	# beyond the list), in place of projectile.range_m: Boulder Hurl reaches 25 m at stages 1-3 and
	# 32 / 38 / 44 m at stages 4-6 (PlayerAttack's range check and launch).
	f.merge({"range_by_stage_m": {"t": "array", "items": "number"}})

	## @anchor P31
	# P31 (plan M6-M9 §2.11, §5.12): stage evolutions, talent and ancestry abilities, Earthquake's
	# line of pulses, Storm Call's strike from above its target, and the casts' own effects.
	f.merge({
		# The ability this one evolves from: learned on reaching its unlock_stage (at or above its
		# unlock_level), it takes the base's slot and its place in the known list; the base stays
		# known (listed, no longer slotted). Cooldowns stay per id.
		"evolves_from": U.ref("action"),
		# Where an ability comes from: "talent" or "ancestry" abilities are learned only through
		# their grant (P33), never by a level-up or a growth.
		"granted_by": U.str_field(false, ["", "talent", "ancestry"]),
		# A multiplier on radius_from "melee_reach" (Titan Stomp 0.9, Formation Sweep 1.2).
		"radius_scale": U.pos(),
		# hit_shape "line_pulse" (Earthquake): `count` cylinder pulses of `radius_m` along the
		# facing, the first `start_m` ahead and the last `length_m` ahead, `interval_s` apart from
		# the first active tick (rounded to ticks), each its own pulse id (1..count).
		"line": {"t": "dict", "fields": {
			"count": U.int_field(1, 32, true),
			"length_m": U.pos(true),
			"start_m": U.num(0.0),
			"interval_s": U.num(0.0),
			"radius_m": U.pos(true),
			"height_m": U.pos()}},
		# Fury the caster gains when the cast enters ACTIVE (Wild Surge +30).
		"fury_on_cast": U.num(0.0),
		# A heal over time sized by the caster's maximum health (Primal Regrowth: 20 % over 6 s):
		# `status` (heal_per_tick is its magnitude key) gets max_health_fraction x the maximum,
		# spread over its periodic ticks.
		"heal_over_time": {"t": "dict", "fields": {
			"status": U.ref("status_effect", true),
			"max_health_fraction": {"t": "number", "gt": 0.0, "max": 1.0, "req": true}}},
		# The caster's statuses with any of these tags end when the cast enters ACTIVE (Primal
		# Regrowth clears slows).
		"clears_status_tags": U.enum_array(DataValidator.STATUS_TAGS),
		# A fixed-length stagger on every target of these archetypes the action hits (Thunderhead:
		# 1.5 s on humans); an empty list = every target.
		"on_hit_stagger": {"t": "dict", "fields": {
			"seconds": U.pos(true),
			"archetypes": U.enum_array(DataValidator.ARCHETYPES)}},
	})
	# Projectiles may start above their aim point (Storm Call's bolt falls on its target) ...
	(f.projectile.fields as Dictionary).merge({
		"launch_from": U.str_field(false, ["actor", "above_target"]),
		"launch_height_m": U.pos(),
	})
	# ... and a player's telegraph may lie at its target instead of at the caster (Storm Call).
	(f.telegraph.fields as Dictionary)["at"] = U.str_field(false, ["actor", "target"])

	## @anchor P32
	# P32 (plan M6-M9 §2.10, decision 21): the size override - poise, knockback and the stagger length
	# treat this action's hits as coming from an attacker this tall (siege engines 8.0, the cavalry's
	# charge 4.0; HitFactory). Damage keeps the action's size_policy, which must be "none" with an
	# override (the override never scales damage). Rampart Grip's grab mode "rampart" (PlayerGrab): a
	# small body is crushed and dropped, a medium one or a siege engine lifted and thrown at once.
	f["attacker_height_override_m"] = U.pos()
	(((f.grab.fields as Dictionary).mode as Dictionary).enum as Array).append("rampart")
	# W1: a hold grab may pick a person up as it is (its poise whole) when the giant is at least this many times its
	# height (PlayerGrab.is_pickup; ability.grab_hold: 3).
	(f.grab.fields as Dictionary)["pickup_height_ratio"] = U.num(0.0, 20.0)

	## @anchor P34
	# P34 (plan M6-M9 §2.10, §5.13): an enemy's lobbed throw (a rival giant's boulder) is `indirect`: its
	# circle telegraph lies at the landing point, committed when the windup begins, and stays there
	# through the flight with the incoming whistle (P28's router and P32's landing circle). An
	# `arena_hazard` is a brain's arena effect, not a blow of the actor's own body (Harrok's falling
	# stones): every interval_s the brain keeps `count` hazards going, each a circle of radius_m placed
	# distance_m from its target (at least min_gap_m from the others), telegraphed for telegraph_s and
	# then striking with this action's numbers - credited to the actor, a cylinder pulse of height_m.
	f.merge({
		"indirect": U.bool_field(),
		"arena_hazard": {"t": "dict", "fields": {
			"count": U.int_field(1, 8, true),
			"interval_s": U.pos(true),
			"telegraph_s": U.pos(true),
			"radius_m": U.pos(true),
			"distance_m": {"t": "array", "items": "number"},
			"min_gap_m": U.num(0.0)}},
	})

	## @anchor A2
	# A2: a titan's shock line (hit shape titan_shock: Stoneback's trunk-club smash) reads the `line` block as
	# line_pulse does, with impact_radius_m the first pulse's radius (the club's impact), and strikes each target
	# once for the whole line (TitanEnemy._run_shock).
	((f.line as Dictionary).fields as Dictionary).merge({"impact_radius_m": U.pos()})
	# A2: versus_size_exponent - the blow's raw damage x (the attacker's height / the target's) ^ this
	# (CombatRules.versus_size_multiplier: a titan crushes a small giant and glances off a big one).
	f["versus_size_exponent"] = U.num(0.0, 3.0)
	## @anchor B3
	# B3: a titan's snare (hit shape titan_snare: the Rootwarden's roots bursting under the giant) - one pulse of
	# snare.radius_m and snare.height_m at the point its indirect windup committed (TitanEnemy._run_snare).
	f["snare"] = {"t": "dict", "fields": {"radius_m": U.pos(true), "height_m": U.pos(true)}}
	## @anchor C2
	# C2: the phases of a titan's action in which his guard is down (TitanEnemy.guard_raised: the Broken Warden's
	# shield lowered as his bar comes down over it, while he reels).
	f["guard_open"] = {"t": "array", "items": "string", "items_enum": DataValidator.PHASES}
	## @anchor D1
	# D1 (the Frostbound Titan): `rime` - the rime each hit of the action adds to the giant it strikes (PlayerRime:
	# half when blocked, scaled by the giant's stage and armour); `ice_crack` - how many steps its area pulses weaken a
	# frozen tarn's ice (IceSheet: 1 by default); `breath` - a titan's breath (hit shape titan_breath: a cone from his
	# feet swept across his front over the active phase, a pulse every interval_s: TitanEnemy._run_breath).
	f["rime"] = U.num(0.0, 100.0)
	f["ice_crack"] = U.int_field(0, 2)
	f["breath"] = {"t": "dict", "fields": {"radius_m": U.pos(true), "arc_deg": U.num(1.0, 360.0, true),
		"sweep_deg": U.num(0.0, 180.0), "interval_s": U.pos(), "height_m": U.pos(), "start_m": U.num(0.0, 30.0)}}
	## @anchor D2
	# D2 (the Stormcaller): `bolts` - a titan's called lightning (hit shape titan_bolts: TitanEnemy._run_bolts) - count
	# bolts struck with `action` (an arena_hazard action), each telegraphed telegraph_s and interval_s after the one
	# before, by `pattern`: "target" (round the giant's feet: distance_m [min, max], min_gap_m apart, lead_s of its
	# motion ahead), "ring" (radius_m round himself) or "line" (out toward the giant from start_m every step_m);
	# `storm_bolt` - a bolt whose strike runs on through the storm's water (TitanEnemy.storm_strike); `storm_shock` -
	# the shock the water carries (its power scaled by the struck body's wet share: PlayerStorm); `gale` - a blow of
	# wind (its knockback is the point; PlayerStorm counts the gusts that moved the giant).
	f["bolts"] = {"t": "dict", "fields": {"action": U.ref("action", true), "count": U.int_field(1, 24),
		"pattern": U.str_field(false, ["target", "ring", "line", "pillars"]), "telegraph_s": U.pos(), "interval_s": U.num(0.0, 5.0),
		"distance_m": {"t": "array", "items": "number"}, "min_gap_m": U.num(0.0, 80.0), "lead_s": U.num(0.0, 3.0),
		"radius_m": U.pos(), "start_m": U.num(0.0, 80.0), "step_m": U.pos(),
		# G2 (decision G2-3): `once` - a body is struck by one bolt of the call at most (the Worldbreaker's Rupture: the
		# ground splits under a giant once, whatever length of the line it stands on)
		"once": U.bool_field()}}
	f["storm_bolt"] = U.bool_field()
	f["storm_shock"] = U.bool_field()
	f["gale"] = U.num(0.0, 10.0)
	## @anchor E1
	# E1 (Harrok's return): `fetter` - a hit of the action binds a chain from its attacker to the giant's leg (PlayerFetter:
	# "winch" a fetter-winch's harpoon, "hook" Orrik's chain-hook); `haul` - Orrik hauls on his hook's chain (HeirEnemy:
	# the chain shortens by metres over the active phase, down to min_m); `pinned_only` - the action is for a giant held
	# by at least this many chains (HeirEnemy's brain picks it then and only then: the Throne-breaker).
	f["fetter"] = U.str_field(false, ["winch", "hook"])
	f["haul"] = {"t": "dict", "fields": {"metres": U.pos(true), "min_m": U.num(0.0, 80.0)}}
	f["pinned_only"] = U.int_field(1, 3)
	## @anchor E2
	# E2 (the Cinder Titan): `heat` - the heat each hit of the action adds to the giant it strikes (PlayerHeat: half when
	# blocked, scaled by the giant's stage and armour); `burn` - the burning ground it lays as it strikes (CinderEnemy):
	# "line" along his facing (count patches from start_m every step_m), "arc" round his front (count at at_m over
	# arc_deg), "feet" round himself (count at at_m), "strike" where a hazard of it lands - each radius_m wide, burning
	# life_s; `remelt` - the action melts his quenched crust at once (his second phase's roar).
	f["heat"] = U.num(0.0, 100.0)
	f["burn"] = {"t": "dict", "fields": {"pattern": U.str_field(true, ["line", "arc", "feet", "strike"]),
		"count": U.int_field(1, 24), "start_m": U.num(0.0, 80.0), "step_m": U.pos(), "at_m": U.num(0.0, 80.0),
		"arc_deg": U.num(1.0, 360.0), "radius_m": U.pos(true), "life_s": U.num(0.0, 600.0)}}
	f["remelt"] = U.bool_field()
	## @anchor E3
	# E3 (the Hollow Titan: HollowEnemy): `draw` - the oath-chains lashed out of his shell (hit shape hollow_draw: on the
	# first active tick every giant within range_m of him and arc_deg of his facing is struck, then dragged toward him at
	# speed_mps for at most drag_s until its capsule's edge is min_m from his; `then` the action he answers it with). The
	# hit shape hollow_echo is a ring of force round him (radius_m, height_m) whose power his echo scales
	# (HollowEnemy.echo_mult). The bolts' pattern "pillars": the circles lie along the lines from each standing oath-stone
	# to him (count on each), round his feet when none stands (radius_m).
	f["draw"] = {"t": "dict", "fields": {"range_m": U.pos(true), "arc_deg": U.num(1.0, 360.0, true),
		"speed_mps": U.pos(true), "min_m": U.num(0.0, 60.0), "drag_s": U.pos(true), "then": U.ref("action")}}
	## @anchor C1
	# C1 (decision C1-5): a colossus's vault (Colossus Stride: PlayerMotor's run_vault) - during `phase` the giant is
	# carried on an arc `distance_height_ratio` x its height ahead, over anything no taller than `max_height_ratio` x
	# its height (cleared by `clear_m`), onto open ground; a wall above that, a size gate for a greater stage, a
	# blocker or no ground to land on refuses the vault before it leaves the ground (the action still stamps).
	f["vault"] = {"t": "dict", "fields": {
		"phase": U.str_field(true, DataValidator.PHASES),
		"distance_height_ratio": U.pos(true),
		"max_height_ratio": {"t": "number", "gt": 0.0, "max": 1.0, "req": true},
		"clear_m": U.num(0.0),
		# LATE1: Skyfall Leap - the leap goes toward the lock target (else the point under the crosshair), landing
		# short of it, at most distance_height_ratio x the height away; `lands_anyway` tries shorter leaps when the
		# far one has nowhere to land, and else slams where he stands (no refusal line).
		"to_target": U.bool_field(),
		"lands_anyway": U.bool_field()}}
	## @anchor LATE1
	# LATE1 (decision A): a move the giant earns by growing (stages 9 and 10). With the setting new_moves_take_a_key on,
	# a stage move learned on a full hotbar takes the key of an outgrown move (Progression.outgrown_slot). `giant_fx`:
	# the move's own spectacle (GiantMoveFx): "fissure" the ground split round where he lands, "sky_bolts" lightning
	# from the sky onto everything the move strikes.
	f["stage_move"] = U.bool_field()
	f["giant_fx"] = U.str_field(false, ["fissure", "sky_bolts"])
	## @anchor C3b
	# C3b (decision C3b-1): the giant's low strike (hit shape foot_stamp: PlayerAttack's stamp and stomp, put in place
	# of a light or a heavy whose arc would pass over what it aims at) - a foot driven down where the target stands,
	# at most reach_share x the giant's height from his middle (beyond: as far as that), striking once on the first
	# active tick in a vertical cylinder radius_share x his height wide (and at least radius_min_m) and height_share
	# x his height tall (at least height_min_m).
	f["stamp"] = {"t": "dict", "fields": {
		"reach_share": {"t": "number", "gt": 0.0, "max": 1.0, "req": true},
		"min_share": U.num(0.0, 1.0),
		"radius_share": {"t": "number", "gt": 0.0, "max": 1.0, "req": true},
		"radius_min_m": U.num(0.0),
		"height_share": {"t": "number", "gt": 0.0, "max": 1.0, "req": true},
		"height_min_m": U.num(0.0)}}
	## @anchor Swing2
	# Swing 2: a player's swing's cancel point - the share of its recovery from which the next light or heavy, a dodge or
	# a block may cut its tail short (ActionDef.cancel_point; a light's or a heavy's only).
	f["cancel_point"] = U.num(0.0, 1.0)

	return f


static func semantic(d: Dictionary, ctx: String, out: Dictionary) -> void:
	var kind: String = str(d.get("kind", ""))
	U.check_tick_multiple(d, ["windup_s", "active_s", "recovery_s", "duration_s", "move_s",
		"iframe_start_s", "iframe_end_s", "parry_window_s", "chain_window_s"], ctx, out)
	if DataValidator.ATTACK_KINDS.has(kind):
		U.require(d, ["power", "damage_type", "ability_multiplier", "stamina_cost", "cooldown_s",
			"windup_s", "active_s", "recovery_s", "poise_damage", "max_hits_per_target", "tags",
			"hit_shape"], ctx, out, "attack kind '%s'" % kind)
		if U.is_number(d.get("active_s")) and float(d.active_s) <= 0.0:
			out.errors.append("%s: invalid timing: active_s must be > 0 for attacks" % ctx)
		var shape: String = str(d.get("hit_shape", ""))
		if shape == "weapon_arc" and not d.has("arc"):
			out.errors.append("%s: hit_shape 'weapon_arc' requires an 'arc'" % ctx)
		if shape == "cylinder_pulse":
			U.require(d, ["radius_m", "height_m"], ctx, out, "hit_shape 'cylinder_pulse'")
		if kind == "heavy" and typeof(d.get("cancels")) == TYPE_ARRAY:
			for rule: Variant in d.cancels:
				if typeof(rule) == TYPE_DICTIONARY and rule.get("phase") == "active":
					out.errors.append("%s: heavy attacks cannot be cancelled during their active strike" % ctx)
		if d.has("damage_split") and typeof(d.damage_split) == TYPE_DICTIONARY:
			var total := 0.0
			for k: Variant in d.damage_split:
				if U.is_number(d.damage_split[k]):
					total += float(d.damage_split[k])
			if absf(total - 1.0) > 0.001:
				out.errors.append("%s: damage_split portions must sum to 1.0 (got %s)" % [ctx, total])
	# Spec section 7: fury is gained by BasicAttack hits, so a light/heavy without the tag never
	# builds fury. Allowed (a deliberate design choice), but almost always a data mistake.
	if (kind == "light" or kind == "heavy") and typeof(d.get("tags")) == TYPE_ARRAY \
			and not (d.tags as Array).has("BasicAttack"):
		out.warnings.append("%s: %s action without the 'BasicAttack' tag never builds fury (spec 7)" % [ctx, kind])
	match kind:
		"dodge":
			U.require(d, ["stamina_cost", "duration_s", "move_s", "iframe_start_s", "iframe_end_s",
				"distance_m"], ctx, out, "dodge")
			if U.is_number(d.get("iframe_start_s")) and U.is_number(d.get("iframe_end_s")):
				if float(d.iframe_start_s) >= float(d.iframe_end_s):
					out.errors.append("%s: invalid timing: iframe_start_s must be < iframe_end_s" % ctx)
				if U.is_number(d.get("duration_s")) and float(d.iframe_end_s) > float(d.duration_s):
					out.errors.append("%s: invalid timing: iframe_end_s exceeds duration_s" % ctx)
			if U.is_number(d.get("move_s")) and U.is_number(d.get("duration_s")) \
					and float(d.move_s) > float(d.duration_s):
				out.errors.append("%s: invalid timing: move_s exceeds duration_s" % ctx)
		"block":
			U.require(d, ["stamina_cost", "parry_window_s", "parry_extra_stamina", "parry_poise_damage",
				"coverage_deg", "physical_reduction", "elemental_reduction", "impact_stamina_factor",
				"guard_break_damage_fraction", "guard_break_stagger_s", "move_speed_mult"], ctx, out, "block")
		"jump":
			pass   # H2 (decision H2-1): the launch speed is the growth stage's jump_velocity_mps (velocity_mps optional)
		"sprint":
			U.require(d, ["drain_per_s", "speed_mult", "resume_threshold"], ctx, out, "sprint")
	## @anchor P03
	var p03_shape: String = str(d.get("hit_shape", ""))
	if p03_shape == "sector_pulse":
		U.require(d, ["sector_deg"], ctx, out, "hit_shape 'sector_pulse'")
		if str(d.get("radius_from", "fixed")) == "fixed" and not d.has("radius_m") \
				and not d.has("radius_by_stage_m"):
			out.errors.append("%s: hit_shape 'sector_pulse' needs 'radius_m', 'radius_by_stage_m' or radius_from 'melee_reach'" % ctx)
	if p03_shape == "projectile":
		U.require(d, ["projectile"], ctx, out, "hit_shape 'projectile'")
	if typeof(d.get("radius_by_stage_m")) == TYPE_ARRAY:
		var p03_radii: Array = d.radius_by_stage_m
		if p03_radii.is_empty():
			out.errors.append("%s.radius_by_stage_m: must list at least one radius" % ctx)
		for p03_i in p03_radii.size():
			if U.is_number(p03_radii[p03_i]) and float(p03_radii[p03_i]) <= 0.0:
				out.errors.append("%s.radius_by_stage_m[%d]: must be > 0 (got %s)" % [ctx, p03_i, p03_radii[p03_i]])

	## @anchor P04
	if str(d.get("hit_shape", "")) == "body_sweep" and not d.has("motion"):
		out.errors.append("%s: hit_shape 'body_sweep' requires a 'motion'" % ctx)
	var telegraph: Variant = d.get("telegraph")
	if typeof(telegraph) == TYPE_DICTIONARY:
		match str(telegraph.get("shape", "")):
			"line":
				U.require(telegraph, ["length_m"], ctx + ".telegraph", out, "a line telegraph")
			"circle":
				U.require(telegraph, ["radius_m"], ctx + ".telegraph", out, "a circle telegraph")
			"cone":
				U.require(telegraph, ["radius_m", "arc_deg"], ctx + ".telegraph", out, "a cone telegraph")
	if U.is_number(d.get("ai_min_range_m")) and U.is_number(d.get("ai_max_range_m")) \
			and float(d.ai_min_range_m) > float(d.ai_max_range_m):
		out.errors.append("%s: ai_min_range_m must be <= ai_max_range_m" % ctx)

	## @anchor P07
	if str(d.get("hit_shape", "")) == "grab":
		U.require(d, ["grab"], ctx, out, "hit_shape 'grab'")
	elif d.has("grab"):
		out.errors.append("%s: a 'grab' block needs hit_shape 'grab'" % ctx)

	## @anchor P09
	if is_same(d.get("targets_ally", false), true):
		if str(d.get("hit_shape", "none")) != "none":
			out.errors.append("%s: a targets_ally cast has no hit: hit_shape must be 'none'" % ctx)
		var p09_statuses: Variant = d.get("on_hit_statuses")
		if typeof(p09_statuses) != TYPE_ARRAY or (p09_statuses as Array).is_empty():
			out.errors.append("%s: a targets_ally cast needs on_hit_statuses (what lands on the ally)" % ctx)

	## @anchor P11a

	# M6-M9 (written by P20, plan M6-M9 §1.5).
	## @anchor P26
	var p26_ranges: Variant = d.get("range_by_stage_m")
	if typeof(p26_ranges) == TYPE_ARRAY:
		var p26_list: Array = p26_ranges
		if p26_list.is_empty():
			out.errors.append("%s.range_by_stage_m: must list at least one range" % ctx)
		for p26_i in p26_list.size():
			if U.is_number(p26_list[p26_i]) and float(p26_list[p26_i]) <= 0.0:
				out.errors.append("%s.range_by_stage_m[%d]: must be > 0 (got %s)" % [ctx, p26_i, p26_list[p26_i]])
		if str(d.get("hit_shape", "")) != "projectile":
			out.errors.append("%s: range_by_stage_m is for projectiles (hit_shape 'projectile')" % ctx)

	## @anchor P31
	if str(d.get("hit_shape", "")) == "line_pulse":
		U.require(d, ["line"], ctx, out, "hit_shape 'line_pulse'")
		var p31_line: Variant = d.get("line")
		if typeof(p31_line) == TYPE_DICTIONARY and U.is_number(p31_line.get("length_m")) \
				and U.is_number(p31_line.get("start_m", 0.0)) \
				and float(p31_line.get("start_m", 0.0)) > float(p31_line.length_m):
			out.errors.append("%s.line: start_m must not be beyond length_m" % ctx)
	elif d.has("line") and str(d.get("hit_shape", "")) != "titan_shock":   # A2: the shock line reads it too
		out.errors.append("%s: a 'line' block needs hit_shape 'line_pulse'" % ctx)
	if typeof(d.get("evolves_from")) == TYPE_STRING and str(d.evolves_from) != "" \
			and str(d.evolves_from) == str(d.get("id", "")):
		out.errors.append("%s.evolves_from: an ability cannot evolve from itself" % ctx)
	if d.has("radius_scale") and str(d.get("radius_from", "fixed")) != "melee_reach":
		out.errors.append("%s: radius_scale scales radius_from 'melee_reach' only" % ctx)
	var p31_granted := str(d.get("granted_by", ""))
	if p31_granted != "" and str(d.get("evolves_from", "")) != "":
		out.errors.append("%s: a %s ability is granted, not evolved (evolves_from)" % [ctx, p31_granted])

	## @anchor P32
	if d.has("attacker_height_override_m") and str(d.get("size_policy", "attacker_growth")) == "attacker_growth":
		out.errors.append("%s: attacker_height_override_m changes poise and knockback only: give the action size_policy 'none' (decision 21)" % ctx)

	## @anchor P34
	# P34: an indirect action is a lobbed projectile telegraphed by a circle (at its landing point); an
	# arena hazard strikes with a cylinder pulse and announces a circle, its distances a [min, max] pair.
	if bool(d.get("indirect", false)):
		var p34_tel: Variant = d.get("telegraph")
		if not str(d.get("hit_shape", "")) in ["projectile", "titan_snare"] or typeof(p34_tel) != TYPE_DICTIONARY \
				or str((p34_tel as Dictionary).get("shape", "")) != "circle":
			out.errors.append("%s: an indirect action is a projectile (B3: or a titan's snare) with a circle telegraph (its landing point)" % ctx)
	var p34_hazard: Variant = d.get("arena_hazard")
	if typeof(p34_hazard) == TYPE_DICTIONARY:
		if str(d.get("hit_shape", "")) != "cylinder_pulse":
			out.errors.append("%s: an arena_hazard strikes as a cylinder_pulse" % ctx)
		var p34_dist: Variant = p34_hazard.get("distance_m")
		if typeof(p34_dist) == TYPE_ARRAY and ((p34_dist as Array).size() != 2 \
				or float(p34_dist[0]) > float(p34_dist[1]) or float(p34_dist[0]) < 0.0):
			out.errors.append("%s.arena_hazard.distance_m: give [min, max] with 0 <= min <= max" % ctx)

	## @anchor A2
	if str(d.get("hit_shape", "")) == "titan_shock":
		U.require(d, ["line"], ctx, out, "hit_shape 'titan_shock'")
	## @anchor C1
	if d.has("vault") and str(d.get("kind", "")) != "ability":
		out.errors.append("%s: a vault is a giant's ability's (kind 'ability')" % ctx)
	## @anchor B3
	if str(d.get("hit_shape", "")) == "titan_snare":
		U.require(d, ["snare"], ctx, out, "hit_shape 'titan_snare'")
		if not bool(d.get("indirect", false)):
			out.errors.append("%s: a titan's snare is indirect (its circle committed at the windup)" % ctx)
	## @anchor D1
	if str(d.get("hit_shape", "")) == "titan_breath":
		U.require(d, ["breath"], ctx, out, "hit_shape 'titan_breath'")
	## @anchor D2
	if str(d.get("hit_shape", "")) == "titan_bolts":
		U.require(d, ["bolts"], ctx, out, "hit_shape 'titan_bolts'")
	## @anchor E3
	if str(d.get("hit_shape", "")) == "hollow_draw":
		U.require(d, ["draw"], ctx, out, "hit_shape 'hollow_draw'")
	if str(d.get("hit_shape", "")) == "hollow_echo":
		U.require(d, ["radius_m", "height_m"], ctx, out, "hit_shape 'hollow_echo'")
	## @anchor C3b
	if str(d.get("hit_shape", "")) == "foot_stamp":
		U.require(d, ["stamp"], ctx, out, "hit_shape 'foot_stamp'")
	## @anchor Swing2
	if d.has("cancel_point") and not ActionDef.CANCEL_POINT_KINDS.has(kind):
		out.errors.append("%s: cancel_point is a player's swing's (kind light or heavy), not a '%s' action's" % [ctx, kind])


static func required_ids() -> Dictionary:
	return {"action.block": "action"}
