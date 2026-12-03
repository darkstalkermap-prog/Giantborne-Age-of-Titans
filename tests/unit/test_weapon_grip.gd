extends TestSuite
## W1: the grip table (WeaponGrip) as rules - every weapon record's shape has hands on the weapon (shares within its
## length, the off fist behind the weapon fist on a swing), the two-handed weapons slide the lead hand up for the load
## and down against the rear hand for the strike, a weapon past its fit stage is held at its butt in one hand, and the
## brain's keys and the people's sword cuts are well formed.


func _records() -> Array:
	return GameData.records_of_type("weapon")


func test_every_shape_holds_the_weapon_within_its_length() -> void:
	for shape: String in WeaponGrip.SHAPES:
		for length: float in ([3.6, 7.5] if shape in ["tree", "pine"] else [0.95, 1.5, 1.9, 4.5]):
			var g := WeaponGrip.new()
			g.shape = shape
			g.length_m = length
			g.body_m = length
			g.spec = WeaponGrip.SHAPES[shape]
			for when: String in ["rest", "load", "strike", "block"]:
				var m := g.main_at(when)
				assert_true(m >= 0.0 and m <= 0.7, "%s %.2f m: the weapon fist within the haft at %s (%.3f)" % [shape, length, when, m])
			if g.ever_two_handed():
				var gap := WeaponGrip.FIST_GAP_M / length
				assert_true(g.off_at("strike") + gap <= g.main_at("strike") + 1e-4,
					"%s %.2f m: the off fist behind the weapon fist on the strike, a fist's breadth apart" % [shape, length])
				assert_true(g.main_at("load") >= g.main_at("strike"), "%s: the lead hand slid up for the load" % shape)


func test_the_two_handed_hafts_slide_the_lead_hand_and_strike_hands_together() -> void:
	for shape: String in ["hammer", "maul", "slag_maul", "axe"]:
		var g := WeaponGrip.new()
		g.shape = shape
		g.length_m = 1.9
		g.body_m = 1.9
		g.spec = WeaponGrip.SHAPES[shape]
		assert_true(g.two_handed_in("light") and g.two_handed_in("heavy"), "%s: both hands on every swing" % shape)
		assert_true(g.main_at("load") > 0.5, "%s: the lead hand near the head at the load (%.2f)" % [shape, g.main_at("load")])
		assert_near(g.main_at("strike"), g.off_at("strike") + WeaponGrip.FIST_GAP_M / 1.9, 1e-4,
			"%s: the lead hand down against the rear hand at the strike" % shape)
		assert_eq(g.carry(), "shoulder", "%s: carried on the shoulder" % shape)
		assert_eq(g.block_style(), "bar", "%s: blocks with the haft across the chest" % shape)
	var club := WeaponGrip.new()
	club.spec = WeaponGrip.SHAPES.club
	assert_false(club.two_handed_in("light"), "the club: one hand for the lights")
	assert_true(club.two_handed_in("heavy"), "the club: both hands for the heavy blow")
	var sword := WeaponGrip.new()
	sword.spec = WeaponGrip.SHAPES.sword
	sword.length_m = 1.6
	assert_false(sword.ever_two_handed(), "the sword: one hand")
	assert_near(sword.main_at("strike"), 0.15 / 1.6, 1e-4, "the sword: held just below the guard")
	assert_eq(sword.block_style(), "blade", "the sword: blocks with the blade")


func test_a_weapon_past_its_fit_is_held_at_its_butt_in_one_hand() -> void:
	var g := WeaponGrip.new()
	g.spec = WeaponGrip.SHAPES.hammer
	g.length_m = 1.5
	g.body_m = 1.5
	assert_true(g.main_at("rest") > 0.3, "fitted: the carry's hand up the haft")
	g.fit = 0.29   # (a stage-2 weapon at stage 6)
	for when: String in ["rest", "load", "strike", "block"]:
		assert_near(g.main_at(when), 0.0, 1e-6, "past its fit: at the butt (%s)" % when)
	assert_false(g.two_handed_in("heavy"), "past its fit: one hand")
	# W2: and handled as a light one-handed weapon (a hatchet): carried at the side, blocking upright in the fist
	assert_true(g.light(), "past its fit: light")
	assert_eq(g.carry(), "low", "past its fit: carried at the side, not shouldered")
	assert_eq(g.block_style(), "blade", "past its fit: blocks upright in one hand")
	g.fit = 0.7
	assert_false(g.light(), "past its fit but above FIT_BUTT: one hand, still carried and guarded as before")
	g.fit = 0.8
	assert_true(g.two_handed_in("heavy"), "a little past its fit: still both hands")
	assert_false(g.light(), "a little past its fit: not light")
	assert_eq(g.carry(), "shoulder", "a little past its fit: still shouldered")
	assert_eq(g.block_style(), "bar", "a little past its fit: still the bar")


func test_every_weapon_record_has_a_grip() -> void:
	var recs := _records()
	assert_true(recs.size() > 20, "the weapon records (%d)" % recs.size())
	for rec: Dictionary in recs:
		var g := WeaponGrip.of(rec)
		assert_true(g.length_m > 0.0, "%s: a length" % str(rec.get("id", "")))
		assert_true(g.main_at("strike") >= 0.0 and g.main_at("strike") < 1.0, "%s: the fist on the weapon" % str(rec.get("id", "")))
	var none := WeaponGrip.of({})
	assert_eq(none.shape, "none", "no weapon: no shape")
	assert_false(none.ever_two_handed(), "no weapon: no two-handed swing")


func test_the_keyed_poses_are_well_formed() -> void:
	for key: Dictionary in [PoseBrainModifier.CARRY_SHOULDER, PoseBrainModifier.CARRY_UPRIGHT, PoseBrainModifier.BLOCK_BAR,
			PoseBrainModifier.BLOCK_BAR_LONG, PoseBrainModifier.BLOCK_BLADE, PoseBrainModifier.LOAD_OVERHEAD,
			PoseBrainModifier.LOAD_RIGHT, PoseBrainModifier.LOAD_LEFT]:
		for k: String in ["fist", "weapon", "hand", "edge"]:
			assert_true(key.has(k), "a key has its %s" % k)
		assert_true((key.fist as Vector3).length() < 1.0, "the key's fist within the arm's reach (%s)" % [key.fist])
		assert_true((key.weapon as Vector3).length() > 0.5, "the key's weapon direction is a direction")
	assert_true(PoseBrainModifier.LOAD_SHARE > 0.5 and PoseBrainModifier.LOAD_SHARE < 1.0, "the windup loads, then releases")


func test_the_soldiers_cuts_draw_back_and_release_onto_the_tested_swing() -> void:
	for id: String in ["ability.soldier_slash", "ability.soldier_chop"]:
		var act := GameData.get_action(id)
		assert_true(act != null, "%s exists" % id)
		var arc: Dictionary = act.arc
		var start := Vector2(float(arc.get("yaw_start_deg", 0.0)), float(arc.get("pitch_start_deg", 0.0)))
		var top := PersonRig.strike_key(act, ActionDef.Phase.WINDUP, 1.0 - PersonRig.RELEASE_SHARE)
		var end := PersonRig.strike_key(act, ActionDef.Phase.WINDUP, 1.0)
		assert_true(float((top.r as Array)[1]) < 0.6, "%s: drawn back, the elbow bent (%.2f of the reach)" % [id, float((top.r as Array)[1])])
		assert_true((top.w as Vector2).x > 120.0, "%s: the blade back over the shoulder or the head" % id)
		assert_true(((end.r as Array)[0] as Vector2).distance_to(start) < 1.0, "%s: the windup ends on the tested swing's start" % id)
		assert_true((end.w as Vector2).distance_to(start) < 1.0, "%s: the blade along it" % id)
		var before := PersonRig.strike_key(act, ActionDef.Phase.WINDUP, 0.0)
		assert_true(((before.r as Array)[0] as Vector2).y < -40.0, "%s: from the low carry" % id)
