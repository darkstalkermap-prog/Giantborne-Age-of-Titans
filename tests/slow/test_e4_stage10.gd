extends IntegrationSuite
## E4: stage 10 and the last chain without a world (slow tier: the default tier's budget is full) - the stage-10
## profile's framing and numbers against the curve (a 140 ft body), the growth's requirement (the Hollow Titan's fall,
## level 20) and the Hornstone that grows it, the last chain (stage 10 only), quest.last_chain (on Brann's word, no XP),
## the XP ledger (level 20 at Brann's word, nothing past it from E4), the saves (E3's fixture and E4's: an E3 save at its
## end starts the last chain's quest and can grow), what fits a stage-10 giant (armour, the highforged and the titans'
## weapons), the clan giants' break before him, a stage-10 giant's state through a save, the growth moment's length,
## Brann after the chain and the look's meshes.

const FIXTURES := "res://tests/fixtures/saves/"
const E4_FIXTURE := "v3_m17_e4_hornstone_road.json"
const LEVEL_20_XP := 34950


func _profile(stage: int) -> Dictionary:
	return PlayerGrowth.find_profile(GameData.records_of_type("growth_profile"), stage)


func test_stage_10_frames_a_140_ft_body() -> void:
	var g9 := _profile(9)
	var g10 := _profile(10)
	var h := float(g10.height_m)
	assert_near(h, 140.0 * 0.3048, 1e-3, "140 ft is 42.67 m")
	assert_eq(int(g10.required_level), 20, "level 20, the last")
	var k := 140.0 / 116.0
	for key: String in ["capsule_radius_m", "melee_reach_m", "camera_pivot_height_m", "step_height_m", "arm_length_m",
			"grab_reach_m", "grab_lunge_m", "weapon_scale", "camera_orbit_scale"]:
		assert_near(float(g10[key]) / float(g9[key]), k, 0.01, "%s carried on by 140/116" % key)
	assert_near(float(g10.weapon_scale), h / CombatRules.REFERENCE_HEIGHT_M, 1e-3, "its weapons scale with it")
	assert_near(float(g10.capsule_radius_m) / h, float(g9.capsule_radius_m) / float(g9.height_m), 0.005,
		"the giant's proportions kept (the body scales uniformly)")
	var arm_ratio := float(g10.camera_distance_m) / h
	assert_true(arm_ratio >= 1.1 and arm_ratio <= float(g9.camera_distance_m) / float(g9.height_m) + 1e-3,
		"the default arm %.2f heights back: no farther than stage 9's" % arm_ratio)
	assert_true(float(g10.camera_zoom_max_m) <= CameraRig.MAX_ARM_M + 1e-3, "the rig's arm reaches the zoom's far end")
	assert_near(CameraRig.MAX_ARM_M, 70.0, 1e-3, "the arm's limit 70 m")
	for key: String in ["walk_speed_mps", "lock_range_m", "dodge_distance_m", "jump_velocity_mps"]:   # H2: the leap scales
		assert_true(float(g10[key]) > float(g9[key]), "%s rises" % key)
	for key: String in ["turn_rate_deg_s", "acceleration_mps2", "lock_half_angle_deg"]:
		assert_true(float(g10[key]) < float(g9[key]), "%s falls" % key)
	assert_near(CombatRules.size_multiplier(h), 3.02, 0.01, "the size multiplier x3.02 (C1-4's curve, under its 3.1 cap)")
	assert_true(int(g10.resource_bonus.health) > int(g9.resource_bonus.health), "more health than stage 9")
	assert_eq(int(g10.size_gate_mask), 0, "no size gate stops him")
	assert_eq(int(g10.nav_query_mask), PlayerGrowth.ALL_TITAN_BITS, "every gate bit")
	var stride: Dictionary = GameData.get_action("ability.colossus_stride").param("vault")
	assert_near(h * float(stride.get("max_height_ratio", 0.5)), 21.34, 0.05, "Colossus Stride clears 21.3 m")
	assert_near(GrowthMoment.duration_s(10), 3.6, 1e-3, "the swell's 3.6 s, the longest")
	var bank: Dictionary = JsonIO.read_file("res://data/audio/bank_world_steps.json").data
	var cues: Dictionary = bank.get("cues", bank)
	for st: String in ["sfx.step.giant_s10", "sfx.step.giant_s10.hard", "sfx.step.giant_s10.wade"]:
		assert_true(JSON.stringify(cues).contains('"%s"' % st), "%s registered (stage 6's steps re-pitched)" % st)


func test_the_hornstone_grows_stage_10_once_the_empty_king_is_at_rest() -> void:
	var g10 := _profile(10)
	var flags := {"act.two.begun": true}
	var ctx := {"flags": flags, "stage": 9, "level": 20}
	var r := PlayerGrowth.requirement_gate(g10, ctx)
	assert_eq([r.ok, r.reason], [false, "requirement"], "the Hollow Titan keeping his watch: refused")
	assert_eq(str(r.message), "The Hornstone will not answer while the empty king keeps his watch in the Kingsward. Bring him down first.",
		"saying what is still needed")
	flags["boss.hollow.defeated"] = true
	assert_true(bool(PlayerGrowth.requirement_gate(g10, ctx).ok), "his fall: stage 10")
	assert_eq(PlayerGrowth.level_gate(g10, 19).message, "Reach level 20 to grow bigger.", "and the level's refusal (FIX1: plain words)")
	var stone := GameData.get_record("shrine.world_hornstone")
	assert_eq(int(stone.max_stage), 10, "the Hornstone grows stage 10")
	assert_true(bool(stone.allows_growth) and bool(stone.checkpoint), "a growth stone, a checkpoint")
	assert_eq(int(GameData.get_record("shrine.world_rimstone").max_stage), 9, "the Rimstone keeps 7-9")
	var poi := GameData.get_record("poi.hornstone")
	assert_eq(int(poi.xp), 0, "the Hornstone found: no XP (decision E4-5)")


func test_the_last_chain_is_a_140_ft_giants_to_break() -> void:
	var rec := GameData.get_record("prop.last_chain")
	assert_eq(int(rec.min_growth_stage), 10, "stage 10 only")
	assert_eq(str(rec.requires_permission), "heave", "heaved")
	assert_true(bool((rec.on_destroyed_flags as Dictionary).get("world.horns.last_chain_broken", false)), "its flag")
	assert_true(str(rec.locked_message).ends_with("Grow bigger."), "a smaller giant told to grow (FIX1: plain words)")
	assert_eq(str(rec.heave_prompt), "Tear out the last chain", "its own words")
	assert_eq(int(rec.get("xp_reward", 0)), 0, "no XP")
	for m: ArrayMesh in [LastChainLook.fast_mesh(), LastChainLook.torn_mesh(), LastChainLook.running_mesh(),
			LastChainLook.rock_mesh(), LastChainLook.split_rock_mesh(), LastChainLook.link_mesh()]:
		assert_true(m != null and m.get_surface_count() > 0, "the look's meshes are made")


func test_the_quest_follows_brann_and_pays_nothing() -> void:
	var q := GameData.get_record("quest.last_chain")
	var qctx := QuestConditions.empty_context()
	assert_false(QuestConditions.all_hold(q.start_conditions, qctx), "it waits for Brann's word")
	qctx.flags = {"lead.worldbreaker.heard": true}
	assert_true(QuestConditions.all_hold(q.start_conditions, qctx), "and starts on it")
	var ids: Array = []
	var xp := 0
	for s: Dictionary in q.stages:
		ids.append(str(s.id))
		xp += int(s.get("xp", 0)) + int(s.get("xp_floor_level", 0))
	assert_eq(ids, ["horns", "grow10", "break"], "go to the Horns, grow, break the chain")
	assert_eq(xp, 0, "no XP, no floor")
	assert_true(bool((q.on_complete_flags as Dictionary).get("lead.worldbreaker.awake", false)), "he wakes")
	var brann := GameData.get_record("dialogue.kingsward_brann")
	var ctx := QuestConditions.empty_context()
	ctx.flags = {"boss.hollow.defeated": true, "world.kingsward.hollow_told": true}
	assert_eq(DialogueSession.start_node(brann, ctx), "after", "after the barrow")
	assert_true(JSON.stringify(DialogueSession.node_record(brann, "after").choices).contains("horns"), "he tells of the Horns")
	ctx.flags["world.horns.last_chain_broken"] = true
	assert_eq(DialogueSession.start_node(brann, ctx), "awake", "and after the chain: what was under the Horns is awake")


func test_the_ledger_stays_at_level_20() -> void:
	assert_eq(Progression.level_for_xp(LEVEL_20_XP), 20, "34,950 XP: level 20 (E3-5)")
	var e4 := 0
	for id: String in ["quest.last_chain"]:
		for s: Dictionary in GameData.get_record(id).stages:
			e4 += int(s.get("xp", 0))
	e4 += int(GameData.get_record("poi.hornstone").xp) + int(GameData.get_record("prop.last_chain").get("xp_reward", 0))
	assert_eq(e4, 0, "E4 adds no XP to the guaranteed path")
	var ch := {"level": 20, "xp": LEVEL_20_XP}
	var out := Progression.add_xp(ch, 5000)
	assert_eq([int(ch.level), int(out.new_level), int(out.attribute_points)], [20, 20, 0],
		"XP past the cap is kept but buys no level")


func test_old_saves_and_the_e4_fixture() -> void:
	for f: String in ["v3_m17_e2_cinder_road.json", "v3_m17_e3_kingsward_road.json", E4_FIXTURE]:
		var d := SaveSlots.migrate(JsonIO.read_file(FIXTURES + f).data)
		assert_eq(SaveSlots.validate(d), PackedStringArray(), "%s validates" % f)
		assert_eq(int(d.schema_version), 3, "%s: schema 3 (no new schema)" % f)
	var doc := SaveSlots.migrate(JsonIO.read_file(FIXTURES + E4_FIXTURE).data)
	assert_eq(str(doc.build_version), "0.17.0-m17", "a 0.17 save at E3's end")
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(1)
	p.apply_character_state(CharacterState.normalize(doc.character))
	await step_ticks(2)
	assert_eq(p.growth_stage, 9, "a stage-9 giant")
	assert_eq(int(p.progression.level), 20, "level 20")
	assert_eq(int(p.progression.xp), LEVEL_20_XP, "its XP as saved")
	var flags: Dictionary = doc.world.flags
	var qctx := QuestConditions.empty_context()
	qctx.flags = flags
	assert_true(QuestConditions.all_hold(GameData.get_record("quest.last_chain").start_conditions, qctx),
		"quest.last_chain starts on the save's first load")
	var ctx := {"flags": flags, "stage": 9, "level": 20}
	assert_true(bool(PlayerGrowth.requirement_gate(_profile(10), ctx).ok), "and the Hornstone will grow it")
	var x := ExpansionState.from_doc(doc)
	assert_eq(str((x.titans["titan.hollow"] as Dictionary).state), ExpansionState.STATE_SLAIN, "the Hollow Titan slain")


func test_a_stage_10_giant_through_a_save() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(1)
	TitanDuel.prepare(p, 10)
	await step_ticks(2)
	assert_eq(p.growth_stage, 10, "stage 10")
	assert_eq(str(p.current_weapon().get("id", "")), "weapon.club_highforged", "with the highforged club (the duels')")
	var st := p.capture_character_state()
	TitanDuel.prepare(p, 9)
	await step_ticks(2)
	assert_eq(p.growth_stage, 9, "(shrunk to stage 9 to restore over)")
	var q := p
	q.apply_character_state(CharacterState.normalize(st))
	await step_ticks(2)
	assert_eq(q.growth_stage, 10, "restored at stage 10")
	assert_near(q.entity.combatant.height_m, 42.672, 1e-3, "140 ft")
	assert_false(q.equipment.is_too_small(), "the highforged club fits")


func test_what_fits_a_stage_10_giant() -> void:
	for rec: Dictionary in GameData.records_of_type("armour"):
		for key: String in ["fit_max_stage", "max_stage", "fit_stage"]:
			assert_false(rec.has(key), "%s has no stage cap: every armour piece is drawn at every stage" % rec.id)
	for id: String in ["weapon.oathblade", "weapon.cinder_maul", "weapon.club_highforged", "weapon.axe_highforged",
			"weapon.sword_highforged", "weapon.hammer_highforged", "weapon.fists_highforged"]:
		assert_eq(int(GameData.get_record(id).fit_max_stage), 10, "%s fits stage 10" % id)
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(1)
	TitanDuel.prepare(p, 10)
	await step_ticks(1)
	p.equipment.grant_weapon("weapon.club_greatforged", true)
	assert_true(p.equipment.is_too_small(), "the greatforged club is too small for a stage-10 hand")
	assert_near(p.equipment.effective_weapon_scale(), float(_profile(9).weapon_scale), 1e-4, "it keeps stage 9's size")
	p.equipment.grant_weapon("weapon.oathblade", true)
	assert_false(p.equipment.is_too_small(), "the Oathblade fits")
	assert_near(p.equipment.effective_weapon_scale(), float(_profile(10).weapon_scale), 1e-4, "at stage 10's size")


func test_the_clans_break_before_a_140_ft_giant() -> void:
	var h9 := float(_profile(9).height_m)
	var h10 := float(_profile(10).height_m)
	var rec := GameData.get_record("enemy.rival_giant")
	var b := EnemyBrain.new("test.rival", rec, 1)
	var own := float(rec.height_m)
	assert_false(b.awe_breaks_at(h9 / own), "a clan giant stands before a stage-9 giant (%.2fx)" % (h9 / own))
	assert_true(b.awe_breaks_at(h10 / own), "and breaks before a stage-10 giant (%.2fx)" % (h10 / own))
	for id: String in ["enemy.troll", "enemy.rimkin_giant", "enemy.dire_wolf"]:
		var r := GameData.get_record(id)
		var e := EnemyBrain.new("test." + id, r, 1)
		assert_true(e.awe_breaks_at(h10 / float(r.height_m)), "%s still breaks before stage 10" % id)
