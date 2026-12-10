extends IntegrationSuite
## BAL1: the Hard difficulty, and the Ogre King's blind back.
##   * Hard (Settings > Difficulty): the giant takes x1.4 from every enemy's and titan's blow (status.hard_mode), their
##     windups run 15 % shorter (never under CombatController.MIN_TIMED_SHARE of the record's), they press on sooner
##     between strikes and notice the giant sooner (EnemyBrain.pause_scale, notice_scale), titans and bosses take x0.9
##     (status.hard_titan), and the death screen offers "Make this fight easier?" a death later. Story and Normal keep
##     their numbers; a fight made Story for itself is Story, not Hard.
##   * the Ogre King's keg hides what stands behind him (his record's back_blind): a giant behind him is turned on only
##     after back_blind.delay_s while the keg is whole; once it is broken he turns at once.

const SLASH := "ability.soldier_slash"
const KING := "res://scenes/enemies/ogre_king.tscn"


func after_each() -> void:
	Settings.values = Settings.DEFAULTS.duplicate(true)
	Difficulty.reset()
	await super()


func _diff(level: String) -> void:
	Settings.set_value(Difficulty.SETTING, level, false)


# --------------------------------------------------------------------------- the setting

func test_hard_is_a_choice_and_normal_stays_the_default() -> void:
	assert_eq(Settings.DEFAULTS.get(Difficulty.SETTING), Difficulty.NORMAL, "Normal by default")
	assert_eq(Settings.ENUMS.get(Difficulty.SETTING, []), [Difficulty.STORY, Difficulty.NORMAL, Difficulty.HARD],
		"Story, Normal and Hard can be chosen")
	var labels := {}
	for o: Array in Difficulty.OPTIONS:
		labels[o[0]] = o[1]
	assert_eq(str(labels.get(Difficulty.HARD, "")), "Hard (enemies hit harder and faster)", "the row names what Hard does")
	assert_eq(str(labels.get(Difficulty.NORMAL, "")), "Normal", "Normal's label as it was")
	var grid := GridContainer.new()
	add_child(grid)
	_diff(Difficulty.HARD)
	var row := SettingsPages.difficulty_row(grid)
	assert_eq(row.item_count, 3, "three choices on the Settings row")
	assert_eq(row.get_item_text(row.selected), "Hard (enemies hit harder and faster)", "the row shows Hard chosen")
	assert_true(row.tooltip_text.contains("Hard:"), "its tooltip says what Hard does")
	row.item_selected.emit(1)
	assert_eq(str(Settings.get_value(Difficulty.SETTING)), Difficulty.NORMAL, "choosing Normal on the row sets it")
	grid.queue_free()


func test_the_multipliers_by_difficulty() -> void:
	var want := {Difficulty.STORY: [1.3, 1.0, 1.0], Difficulty.NORMAL: [1.0, 1.0, 1.0], Difficulty.HARD: [0.85, 0.8, 0.6]}
	for level: String in want:
		_diff(level)
		var got := [Difficulty.windup_scale(), Difficulty.pause_scale(), Difficulty.notice_scale()]
		for i in 3:
			assert_near(float(got[i]), float(want[level][i]), 1e-6, "%s: [windup, pause, notice] %s" % [level, str(got)])
		assert_eq(Difficulty.hard_now(), level == Difficulty.HARD, "%s: Hard in effect only on Hard" % level)
	_diff(Difficulty.HARD)
	Difficulty.story_fight = "boss:test.bal1"
	assert_false(Difficulty.hard_now(), "a fight made Story for itself is not Hard")
	assert_near(Difficulty.windup_scale(), 1.3, 1e-6, "it is Story's windups")
	assert_near(Difficulty.pause_scale(), 1.0, 1e-6, "and Story's pauses")


func test_hard_hits_the_giant_harder_story_and_normal_unchanged() -> void:
	var st := GameData.get_record(Difficulty.HARD_STATUS)
	assert_near(float((st.get("modifiers", {}) as Dictionary).get("damage_taken_mult", 0.0)), 1.4, 1e-6, "Hard: x1.4 taken")
	assert_true(bool(st.get("hidden", false)), "hidden from the HUD")
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(2)
	var base := p.entity.combatant.damage_taken_mult()
	assert_near(base, 1.0, 1e-6, "Normal: the giant takes blows as recorded")
	_diff(Difficulty.HARD)
	Difficulty.keep(p)
	assert_true(p.entity.combatant.statuses.has(Difficulty.HARD_STATUS), "Hard: the giant takes the hard status")
	assert_near(p.entity.combatant.damage_taken_mult(), 1.4, 1e-6, "x1.4 from every blow")
	assert_false(p.entity.combatant.statuses.has(Difficulty.STATUS), "and not Story's")
	_diff(Difficulty.STORY)
	Difficulty.keep(p)
	assert_false(p.entity.combatant.statuses.has(Difficulty.HARD_STATUS), "Story: Hard's status comes off")
	assert_near(p.entity.combatant.damage_taken_mult(), 0.3, 1e-6, "Story's x0.3 as before")
	_diff(Difficulty.NORMAL)
	Difficulty.keep(p)
	assert_near(p.entity.combatant.damage_taken_mult(), 1.0, 1e-6, "Normal again: as recorded")


func test_hard_windups_are_shorter_and_enemies_press_sooner() -> void:
	var rec := GameData.get_action(SLASH)
	var base := rec.windup_ticks
	_diff(Difficulty.HARD)
	var s := spawn_soldier(Vector3(0, 0.05, -6), 0.0, "test.bal1.soldier")
	await step_ticks(2)
	assert_near(s.controller.windup_scale, 0.85, 1e-6, "the enemy takes Hard's scale each tick")
	assert_near(s.brain.pause_scale, 0.8, 1e-6, "its pauses between strikes: shorter")
	assert_near(s.brain.notice_scale, 0.6, 1e-6, "it notices the giant sooner")
	s.controller.force_action(rec)
	var running := s.controller.action
	var want := maxi(ceili(base * CombatController.MIN_TIMED_SHARE), roundi(base * 0.85))
	assert_eq(running.windup_ticks, want, "its windup %d -> %d ticks" % [base, want])
	assert_true(running.windup_ticks < base, "shorter than the record's")
	assert_eq([running.active_ticks, running.recovery_ticks], [rec.active_ticks, rec.recovery_ticks], "the blow and the recovery as recorded")
	assert_eq(rec.windup_ticks, base, "the shared record is untouched")
	var c := CombatController.new("x", s.entity.combatant)
	c.windup_scale = 0.1
	assert_eq(c.timed_def(rec).windup_ticks, ceili(base * CombatController.MIN_TIMED_SHARE), "never under the floor")
	_diff(Difficulty.NORMAL)
	await step_ticks(1)
	assert_near(s.controller.windup_scale, 1.0, 1e-6, "Normal again: the records' windups")
	assert_near(s.brain.pause_scale, 1.0, 1e-6, "and pauses")


func test_hard_titans_take_less_from_each_blow() -> void:
	var st := GameData.get_record(Difficulty.HARD_TITAN_STATUS)
	assert_near(float((st.get("modifiers", {}) as Dictionary).get("damage_taken_mult", 0.0)), 0.9, 1e-6, "x0.9 taken")
	var king := TestSpawn.enemy(world, KING, Vector3(0, 0.05, -20), "test.bal1.king", false)
	var s := spawn_soldier(Vector3(10, 0.05, -6), 0.0, "test.bal1.soldier2")
	await step_ticks(Difficulty.KEEP_TICKS + 2)
	assert_near(king.entity.combatant.damage_taken_mult(), 1.0, 1e-6, "Normal: the King as recorded")
	_diff(Difficulty.HARD)
	await step_ticks(Difficulty.KEEP_TICKS + 2)
	assert_true(king.entity.combatant.statuses.has(Difficulty.HARD_TITAN_STATUS), "Hard: the King takes the titan status")
	assert_near(king.entity.combatant.damage_taken_mult(), 0.9, 1e-6, "x0.9 from every blow")
	assert_false(s.entity.combatant.statuses.has(Difficulty.HARD_TITAN_STATUS), "a soldier does not")
	_diff(Difficulty.NORMAL)
	await step_ticks(Difficulty.KEEP_TICKS + 2)
	assert_false(king.entity.combatant.statuses.has(Difficulty.HARD_TITAN_STATUS), "Normal again: it comes off")


func test_hard_offers_the_easier_fight_a_death_later() -> void:
	var info := {"key": "boss:test.bal1", "count": 2}
	assert_true(Difficulty.offer_easier(info), "Normal: offered from the second death")
	_diff(Difficulty.HARD)
	assert_false(Difficulty.offer_easier(info), "Hard: not yet at the second")
	info["count"] = 3
	assert_true(Difficulty.offer_easier(info), "Hard: from the third")
	_diff(Difficulty.STORY)
	assert_false(Difficulty.offer_easier(info), "Story: never (it is Story already)")


# --------------------------------------------------------------------------- the King's blind back

func _behind_turn(keg_broken: bool) -> Array:
	# (his AI off: the brain's face point - where it wants him to look - is set by hand to a giant behind him)
	var king := TestSpawn.enemy(world, KING, Vector3(0, 0.05, -20), "test.bal1.king_back", false)
	await step_ticks(2)
	if keg_broken:
		king.entity.plates.broken["keg"] = true
	var yaw0 := king.facing_yaw
	king.brain.face_point = king.global_position + Vector3(1.0, 0.0, 9.0)   # behind him: he faces -Z
	var turned_at := -1.0
	for i in 240:
		await step_ticks(1)
		if turned_at < 0.0 and absf(TargetingRules.yaw_delta(yaw0, king.facing_yaw)) > deg_to_rad(5.0):
			turned_at = (i + 1) / 60.0
	var out := [turned_at, absf(rad_to_deg(TargetingRules.yaw_delta(yaw0, king.facing_yaw)))]
	king.queue_free()
	await step_ticks(2)
	return out


func test_the_kings_keg_hides_a_giant_behind_him() -> void:
	var bb: Dictionary = GameData.get_record("enemy.ogre_king").get("back_blind", {})
	assert_eq(str(bb.get("plate", "")), "keg", "his keg is his blind spot")
	var whole := await _behind_turn(false)
	assert_true(float(whole[0]) >= float(bb.get("delay_s", 0.0)), "keg whole: he turns only after %.1f s (%.2f s)" % [
		float(bb.get("delay_s", 0.0)), float(whole[0])])
	assert_true(float(whole[1]) > 30.0, "then he turns on the giant (%.0f degrees)" % float(whole[1]))
	var broken := await _behind_turn(true)
	assert_true(float(broken[0]) >= 0.0 and float(broken[0]) < 1.0, "keg broken: he turns at once (%.2f s)" % float(broken[0]))
