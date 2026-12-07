extends RefCounted
## Schema module for "growth_profile" records (one per growth stage).
## Loaded by DataValidator's registry (see data_validator.gd for the module contract).
##
## Anchors: a package listed below adds its fields under its own anchor in fields() and its
## checks under its own anchor in semantic(), and edits nothing else in this file.

const U := preload("res://scripts/core/schemas/schema_util.gd")


static func fields() -> Dictionary:
	var f := {
		"stage": U.int_field(1, 10, true),
		"required_level": U.int_field(1, 20, true),
		"height_m": U.pos(true),
		"capsule_radius_m": U.pos(true),
		"capsule_total_height_m": U.pos(true),
		"walk_speed_mps": U.pos(true),
		"melee_reach_m": U.pos(true),
		"camera_distance_m": U.pos(true),
		"camera_zoom_min_m": U.pos(true),
		"camera_zoom_max_m": U.pos(true),
		"camera_pivot_height_m": U.pos(true),
		"camera_shoulder_offset_m": U.num(null, null, true),
		"eye_height_ratio": {"t": "number", "gt": 0.0, "max": 1.0, "req": true},
		"acceleration_mps2": U.pos(true),
		"turn_rate_deg_s": U.pos(true),
		"step_height_m": U.num(0.0, null, true),
		"jump_velocity_mps": U.num(0.0, null, true),
		"dodge_distance_m": U.pos(true),
		"lock_range_m": U.pos(true),
		"lock_half_angle_deg": {"t": "number", "gt": 0.0, "max": 180.0, "req": true},
		"weapon_pivot_m": {"t": "vec3", "req": true},
		"attack_origin_m": {"t": "vec3", "req": true},
		"arm_length_m": U.pos(true),
		"interaction_permissions": {"t": "array", "items": "string", "items_enum": DataValidator.INTERACTION_PERMISSIONS},
		"unlocks": {"t": "array", "items": "string", "items_ref": "action"},
	}
	## @anchor P05
	# Growth stages 1-3 (plan §2.8.2, values in §4.8). All optional; code defaults in brackets.
	f.merge({
		# Scale of the weapon's length and hit radius at this stage [1]; P08 caps it at the
		# weapon's fit stage.
		"weapon_scale": U.pos(),
		# Grab reach (melee reach + 0.5 m) and the lunge of the grab windup [0] (P07 uses them).
		"grab_reach_m": U.pos(),
		"grab_lunge_m": U.num(0.0),
		# The heaviest mass class this stage can grab [small] and the attachment profiles it
		# supports [torso_fist, scruff].
		"grab_capacity": U.str_field(false, DataValidator.MASS_CLASSES),
		"grab_attach": U.enum_array(DataValidator.GRAB_ATTACH),
		# Extra maxima over the player record's resources, e.g. {"health": 150, "stamina": 10}.
		"resource_bonus": {"t": "dict", "keys_enum": ["health", "stamina", "essence"], "values": U.num(0.0)},
		# Downward tilt of the player's weapon arcs, in both the sweep and the rig [0] ...
		"arc_pitch_offset_deg": U.num(-40.0, 0.0),   # D3: stage 9 tilts -33
		# ... and per-action exceptions, {action id: degrees -30..0}, e.g. a horizontal sweep
		# that must dip further to reach a wolf at a big giant's feet while an overhead chop
		# keeps the base tilt (its reach shrinks the deeper it ends).
		"arc_pitch_offsets_deg": {"t": "dict", "values": U.num(-30.0, 0.0)},
		# roll (stage 1) or sidestep (a slower lateral rig pose; same timing) [roll].
		"dodge_style": U.str_field(false, DataValidator.DODGE_STYLES),
		# Multiplies the lock-on camera's orbit distances [1].
		"camera_orbit_scale": U.pos(),
		# Navigation layers of this stage: 8 small giant (4 m alleys), 4 giant [4].
		"nav_layers": U.int_field(1, 255),
		# Camera shake added on each footfall, scaled by the camera_shake setting [0].
		"footstep_shake": U.num(0.0, 1.0),
	})

	# M6-M9 (written by P20, plan M6-M9 §1.5).
	## @anchor P26
	# Growth stages 4-6 and size gates (P26, plan M6-M9 §2.2, §2.9). Optional; PlayerGrowth computes
	# the same values from the stage when a profile has none.
	f.merge({
		# The size-gate physics layers this stage still collides with: layers 7-9 (64 size_gate_4,
		# 128 size_gate_5, 256 size_gate_6) and, since C1, 10-13 (512 ... 4096: size_gate_7..10) of
		# every gate above the stage - stages 1-3: 8128, stage 4: 8064, ... stage 10: 0
		# (PlayerGrowth.size_gate_mask_for_stage). The giant's collision mask is ACTOR_MASK | size_gate_mask.
		"size_gate_mask": U.int_field(0, 8128),
		# The titan navigation layer's query mask in the world: 16 | 32 (stage >= 4) | 64 (>= 5) |
		# 128 (>= 6) | since C1 256 (>= 7) ... 2048 (>= 10) (PlayerGrowth.nav_query_mask; the world
		# bot and P24b's queries).
		"nav_query_mask": U.int_field(1, 4095),
	})

	## @anchor W1
	# W1 (the owner: "at the correct size be able to walk through and knock trees out of the way"): a tree no taller
	# than this (m) that the giant walks into is pushed over in his way and does not stop him (PlayerTrees); a taller
	# one stops him as before. 0 or absent: none (stages 1-3).
	f["tree_fell_height_m"] = U.num(0.0, 200.0)
	# W1 (the follow-up): a tree taller than tree_fell_height_m but no taller than this (m) is shouldered over: it
	# gives way, but he slows while he leans into it - the more, the nearer it is to this height (PlayerTrees.effort).
	# Above it a tree stops him. 0 or absent: no tree is shouldered over (only tree_fell_height_m's walk over).
	f["tree_push_height_m"] = U.num(0.0, 300.0)

	## @anchor C1
	# C1 (decision C1-3): what a growth to this stage asks beyond its level and the shrine's own conditions,
	# whichever shrine grows it - the approved story's "each stage is earned by beating that stage's titan" as
	# data: `conditions` (quest conditions, every one must hold), `texts` (each condition's refusal),
	# `track_text` (the Character menu's growth track: what it asks, told without the story's spoilers) and
	# `placeholder` (a note naming what a later milestone replaces: stage 7's and 8's titans come in D).
	f["growth_requirement"] = {"t": "dict", "fields": {
		"conditions": {"t": "array", "req": true, "items": "dict"},
		"texts": {"t": "array", "req": true, "items": "string"},
		"track_text": U.str_field(true),
		"placeholder": U.str_field(),
	}}

	## @anchor P30
	# P30 (plan M6-M9 §2.9, decision 19): how lock-on treats groups at this stage. formation_lock
	# folds each formation's rank-and-file into one lock candidate (its banner stays a candidate of
	# its own); PlayerTargeting reads it (stages 4-6).
	f["target_rules"] = {"t": "dict", "fields": {"formation_lock": U.bool_field()}}

	## @anchor H2
	# H2 (decision H2-1): the jump scales with the giant. jump_velocity_mps (above) is the launch speed at this
	# stage; gravity_mps2 is the pull on him in the air at this stage [22] (a bigger giant falls harder, so his
	# leap reads heavy, not floaty; PlayerMotor adds FALL_GRAVITY_MULT on the way down), and jump_crouch_s the
	# anticipation crouch before he leaves the ground [0.08].
	f["gravity_mps2"] = U.pos()
	f["jump_crouch_s"] = {"t": "number", "min": 0.0, "max": 0.5}

	return f


static func semantic(d: Dictionary, ctx: String, out: Dictionary) -> void:
	if U.is_number(d.get("capsule_total_height_m")) and U.is_number(d.get("capsule_radius_m")):
		if float(d.capsule_total_height_m) < 2.0 * float(d.capsule_radius_m):
			out.errors.append("%s: capsule_total_height_m must be at least twice capsule_radius_m" % ctx)
	if U.is_number(d.get("camera_zoom_min_m")) and U.is_number(d.get("camera_zoom_max_m")) \
			and U.is_number(d.get("camera_distance_m")):
		if not (float(d.camera_zoom_min_m) <= float(d.camera_distance_m)
				and float(d.camera_distance_m) <= float(d.camera_zoom_max_m)):
			out.errors.append("%s: camera_distance_m must lie between camera_zoom_min_m and camera_zoom_max_m" % ctx)
	## @anchor P05
	var per_action: Variant = d.get("arc_pitch_offsets_deg")
	if typeof(per_action) == TYPE_DICTIONARY:
		for key: Variant in per_action:
			# The keys are action ids: checked against the loaded records like any reference.
			out.refs.append({"ctx": "%s.arc_pitch_offsets_deg" % ctx, "id": str(key), "type": "action"})

	# M6-M9 (written by P20, plan M6-M9 §1.5).
	## @anchor P26
	# Only the size-gate layers (7-9) in size_gate_mask, and the titan layer (16) with its gate bits
	# (32, 64, 128) in nav_query_mask. Whether they match the stage is GameData's cross-record check.
	if U.is_number(d.get("size_gate_mask")) and (int(d.size_gate_mask) & ~8128) != 0:
		out.errors.append("%s.size_gate_mask: only the size-gate layers 64 ... 4096 (got %d)" % [ctx,
			int(d.size_gate_mask)])
	if U.is_number(d.get("nav_query_mask")) and ((int(d.nav_query_mask) & ~4080) != 0 \
			or (int(d.nav_query_mask) & 16) == 0):
		out.errors.append("%s.nav_query_mask: the titan layer 16 with its gate bits 32 ... 2048 (got %d)" % [
			ctx, int(d.nav_query_mask)])

	## @anchor P30

	## @anchor C1
	var req: Variant = d.get("growth_requirement")
	if typeof(req) == TYPE_DICTIONARY and typeof(req.get("conditions")) == TYPE_ARRAY and typeof(req.get("texts")) == TYPE_ARRAY \
			and (req.conditions as Array).size() != (req.texts as Array).size():
		out.errors.append("%s.growth_requirement: one text for each condition (%d conditions, %d texts)" % [ctx,
			(req.conditions as Array).size(), (req.texts as Array).size()])


static func required_ids() -> Dictionary:
	return {}
