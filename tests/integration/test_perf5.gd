extends IntegrationSuite
## PERF5 (docs/systems/PERF5.md): far places sleep and wake before the giant gets there. The rule (awake within the
## wake distance x the square root of his distance scale, asleep only beyond SLEEP_K of it: no flicker at the edge);
## a sleeper told how long it slept; the wake distance beyond everything the presets draw, and a sleeper woken before
## a giant walking at his fastest is within it; what must stay awake (a running feat, a frightened flock, a fading
## beam) stays awake, and nothing that matters far (titans, foes, quests, escorts, loads, projectiles, the weather,
## siege engines) is a sleeper at all; far particles keep moving at a quarter of the work; the encounter director
## passes over the encounters far from the giant and still activates a far one a quest asks for.

const BAILEY := "res://scenes/test/bailey_test.tscn"
const MONUMENT := "res://scenes/world/waystone_monument.tscn"
const FAR_ENC := "encounter.test_perf5_far"
const FAR_ID := "test.perf5.far_1"


class Sleeper extends Node3D:
	var calls: Array = []
	var hold := false

	func _ready() -> void:
		add_to_group(FarSleep.GROUP)

	func far_sleep_hold() -> bool:
		return hold

	func set_far_asleep(asleep: bool, slept_s: float) -> void:
		calls.append([asleep, slept_s])


func after_each() -> void:
	FarSleep.enabled = true
	GiantFeat.active = null
	TestFixtures.restore_all()
	await super()


func _manager() -> FarSleep:
	var m := FarSleep.new()
	world.add_child(m)
	return m


func _sleeper(at: Vector3) -> Sleeper:
	var s := Sleeper.new()
	world.add_child(s)
	s.global_position = at
	return s


func test_the_rule_and_its_margin() -> void:
	var w := FarSleep.WAKE_M
	assert_true(FarSleep.next_awake(false, w - 1.0, w, 1.0), "asleep, within the wake distance: wakes")
	assert_false(FarSleep.next_awake(false, w + 1.0, w, 1.0), "asleep, just beyond it: stays asleep")
	assert_true(FarSleep.next_awake(true, w + 1.0, w, 1.0), "awake, just beyond it: stays awake (the margin)")
	assert_true(FarSleep.next_awake(true, w * FarSleep.SLEEP_K - 1.0, w, 1.0), "awake, inside the margin: awake")
	assert_false(FarSleep.next_awake(true, w * FarSleep.SLEEP_K + 1.0, w, 1.0), "awake, beyond the margin: sleeps")
	var k := sqrt(5.2)
	assert_near(FarSleep.wake_m(w, k), w * k, 0.01, "a grown giant wakes things from farther")
	assert_true(FarSleep.next_awake(false, w * 2.0, w, k), "at twice the base distance a full-grown giant wakes it")
	assert_true(FarSleep.SLEEP_K * w - w >= 60.0, "a margin of %.0f m at least" % (FarSleep.SLEEP_K * w - w))


func test_the_giants_distance_factor_follows_his_growth() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	assert_near(FarSleep.scale_k(p), 1.0, 0.01, "stage 1: the base distances")
	assert_true(p.growth.debug_set_stage(5).ok, "stage 5")
	await step_ticks(2)
	var h := float(p.profile.get("height_m", 0.0))
	assert_near(FarSleep.scale_k(p), sqrt(h / CrowdRenderer.REFERENCE_HEIGHT_M), 0.01,
		"a stage-5 giant (%.1f m): the square root of his height over the first size's" % h)
	assert_true(FarSleep.scale_k(p) > 1.9, "about twice the distances")
	p.queue_free()


func test_the_wake_distance_lies_beyond_what_the_presets_draw() -> void:
	var rec := GameData.get_record("level.world")
	var farthest := 0.0
	for q: String in (rec.get("render", {}) as Dictionary):
		farthest = maxf(farthest, float((rec.render[q] as Dictionary).get("scenery_visibility_end_m", 0.0)))
	assert_true(farthest > 0.0, "the presets name their scenery distance")
	assert_true(FarSleep.WAKE_M > farthest, "%.0f m beyond the farthest scenery drawn (%.0f m)" % [FarSleep.WAKE_M, farthest])
	# a giant walking straight at a sleeper at his fastest, looked at every CHECK_TICKS, checked every MOVE_M
	var m := _manager()
	var s := _sleeper(Vector3(0, 0, 0))
	m.check(Vector3(2000, 0, 0), 1.0)
	assert_true(FarSleep.is_asleep(s), "2 km off: asleep")
	var step := 11.1 * float(FarSleep.CHECK_TICKS) / Sim.TICK_RATE
	var x := 2000.0
	var since := 0.0
	var woke_at := -1.0
	while x > 0.0:
		x -= step
		since += step
		if since >= FarSleep.MOVE_M:
			since = 0.0
			m.check(Vector3(x, 0, 0), 1.0)
			if not FarSleep.is_asleep(s) and woke_at < 0.0:
				woke_at = x
	assert_true(woke_at > farthest, "woken %.0f m off, before it can be drawn (%.0f m)" % [woke_at, farthest])


func test_a_sleeper_sleeps_far_wakes_near_and_hears_how_long_it_slept() -> void:
	var m := _manager()
	var s := _sleeper(Vector3(0, 0, 0))
	assert_eq(m.check(Vector3(100, 0, 0), 1.0), 1, "100 m off: awake")
	assert_eq(s.calls.size(), 0, "nothing to tell it")
	m.check(Vector3(900, 0, 0), 1.0)
	assert_true(FarSleep.is_asleep(s), "900 m off: asleep")
	assert_eq(s.calls, [[true, 0.0]], "told once")
	await step_ticks(30)
	m.check(Vector3(200, 0, 0), 1.0)
	assert_false(FarSleep.is_asleep(s), "200 m off: awake again")
	assert_eq(s.calls.size(), 2, "told it woke")
	assert_near(float(s.calls[1][1]), 0.5, 0.05, "with the half second of play it slept")
	assert_eq(m.slept, 1, "one sleep")
	assert_eq(m.woken, 1, "one waking")


func test_nothing_flickers_at_the_edge() -> void:
	var m := _manager()
	var s := _sleeper(Vector3(0, 0, 0))
	var w := FarSleep.WAKE_M
	for i in 20:   # walking to and fro across the wake distance, inside the margin
		m.check(Vector3(w + (30.0 if i % 2 == 0 else -30.0), 0, 0), 1.0)
	assert_eq(s.calls.size(), 0, "never put to sleep inside the margin")
	m.check(Vector3(w * FarSleep.SLEEP_K + 10.0, 0, 0), 1.0)
	assert_true(FarSleep.is_asleep(s), "beyond it: asleep")
	for i in 20:
		m.check(Vector3(w + (40.0 if i % 2 == 0 else 10.0), 0, 0), 1.0)
	assert_eq(s.calls.size(), 1, "never woken outside the wake distance")


func test_a_sleeper_holding_itself_awake_stays_awake_and_the_switch_wakes_all() -> void:
	var m := _manager()
	var s := _sleeper(Vector3(0, 0, 0))
	s.hold = true
	m.check(Vector3(2000, 0, 0), 1.0)
	assert_false(FarSleep.is_asleep(s), "held: awake 2 km off")
	s.hold = false
	m.check(Vector3(2000, 0, 0), 1.0)
	assert_true(FarSleep.is_asleep(s), "let go: asleep")
	FarSleep.enabled = false
	m.check(Vector3(2000, 0, 0), 1.0)
	assert_false(FarSleep.is_asleep(s), "the switch off: everything awake")
	assert_true(FarSleep.wake(s) == false, "waking an awake sleeper does nothing")


func test_a_running_feat_stays_awake_and_an_idle_one_sleeps() -> void:
	var m := _manager()
	var f := GiantFeat.new()
	f.site_id = "test.perf5.feat"
	f.kind = "boulders"
	f.display_name = "A test feat"
	world.add_child(f)
	f.global_position = Vector3(0, 0, 0)
	f.running = true
	m.check(Vector3(1500, 0, 0), 1.0)
	assert_false(FarSleep.is_asleep(f), "running: awake however far the giant is (it finishes itself as he leaves)")
	f.running = false
	(f._targets[0] as Dictionary).state = 1
	m.check(Vector3(1500, 0, 0), 1.0)
	assert_false(FarSleep.is_asleep(f), "a tower still coming back: awake")
	(f._targets[0] as Dictionary).state = 0
	m.check(Vector3(1500, 0, 0), 1.0)
	assert_true(FarSleep.is_asleep(f), "idle and far: asleep")
	assert_false(f.is_physics_processing(), "no physics step while asleep")
	m.check(Vector3(100, 0, 0), 1.0)
	assert_false(FarSleep.is_asleep(f), "the giant near: awake")
	assert_true(f.is_physics_processing(), "its physics step back")
	f.late = true
	f.set_meta(FarSleep.BASE_META, GiantFeat.LATE_WAKE_M)
	m.check(Vector3(GiantFeat.HIDE_M + 20.0, 0, 0), 1.0)
	assert_false(FarSleep.is_asleep(f), "a late site sleeps only beyond its own build and hide distances")
	f.queue_free()


func test_a_frightened_flock_stays_awake_and_what_was_eaten_grows_back_while_it_sleeps() -> void:
	var m := _manager()
	var f := FoodSource.new()
	f.kind = FoodSource.KIND_FLOCK
	world.add_child(f)
	f.global_position = Vector3(0, 0, 0)
	await step_ticks(2)
	f._scared[0] = 0.0
	m.check(Vector3(1500, 0, 0), 1.0)
	assert_false(FarSleep.is_asleep(f), "a sheep just frightened: awake")
	f._scared[0] = INF
	var home: Vector3 = f._home[1]
	(f._parts[1] as Node3D).position = home + Vector3(5, 0, 0)
	m.check(Vector3(1500, 0, 0), 1.0)
	assert_false(FarSleep.is_asleep(f), "a sheep not home yet: awake")
	(f._parts[1] as Node3D).position = home
	f._ready_at[2] = Sim.tick + 20
	(f._parts[2] as Node3D).visible = false
	m.check(Vector3(1500, 0, 0), 1.0)
	assert_true(FarSleep.is_asleep(f), "all calm and home: asleep")
	assert_eq(f.left(), FoodSource.FLOCK_SIZE - 1, "one eaten")
	await step_ticks(30)
	assert_eq(f.left(), FoodSource.FLOCK_SIZE, "grown back by the Sim's clock while it slept")
	m.check(Vector3(100, 0, 0), 1.0)
	await step_ticks(1)
	assert_true((f._parts[2] as Node3D).visible, "and there on its first tick awake")
	f.queue_free()


func test_a_far_waystone_still_fades_in_when_a_quest_opens_it() -> void:
	var m := _manager()
	var look := (load(MONUMENT) as PackedScene).instantiate() as WaystoneLook
	world.add_child(look)
	look.global_position = Vector3(0, 0, 0)
	m.check(Vector3(1500, 0, 0), 1.0)
	assert_true(FarSleep.is_asleep(look), "a shut stone far off: asleep")
	assert_false(look.is_processing(), "its process stopped")
	look.set_state(true, true)   # (a far quest's flag opens it, or the giant is told of it)
	assert_false(FarSleep.is_asleep(look), "its state changed: awake at once")
	m.check(Vector3(1500, 0, 0), 1.0)
	assert_false(FarSleep.is_asleep(look), "held awake while its beam fades in")
	await step_ticks(int((WaystoneLook.FADE_S + 0.2) * Sim.TICK_RATE))
	assert_near(look._beam, float(WaystoneLook.BEAM[WaystoneLook.State.KNOWN]), 0.001, "the beam faded in")
	m.check(Vector3(1500, 0, 0), 1.0)
	assert_true(FarSleep.is_asleep(look), "settled: asleep again")
	look.queue_free()


func test_far_particles_keep_moving_at_a_quarter_of_the_work() -> void:
	var m := _manager()
	var a := CPUParticles3D.new()
	a.add_to_group(FarSleep.PARTICLE_GROUP)
	world.add_child(a)
	var b := CPUParticles3D.new()
	b.fixed_fps = 30
	b.add_to_group(FarSleep.PARTICLE_GROUP)
	world.add_child(b)
	var c := CPUParticles3D.new()
	c.set_meta(FarSleep.RADIUS_META, 200.0)
	c.add_to_group(FarSleep.PARTICLE_GROUP)
	world.add_child(c)
	m.check(Vector3(500, 0, 0), 1.0)
	assert_eq(a.fixed_fps, FarSleep.FAR_PARTICLE_FPS, "far: %d frames a second" % FarSleep.FAR_PARTICLE_FPS)
	assert_eq(b.fixed_fps, FarSleep.FAR_PARTICLE_FPS, "an own rate of 30: 15 far")
	assert_eq(c.fixed_fps, 0, "a town's smoke spread 200 m round its origin: its nearest chimney is near")
	assert_true(a.emitting, "still emitting: nothing freezes")
	m.check(Vector3(50, 0, 0), 1.0)
	assert_eq(a.fixed_fps, 0, "near: every frame again")
	assert_eq(b.fixed_fps, 30, "and its own rate back")


func test_nothing_that_matters_far_is_a_sleeper() -> void:
	# the sleepers are named here: a titan, a foe, a quest, an escort, a load, a projectile, the weather or a siege
	# engine joining them would have to be added on purpose
	var joined := {}
	for path: String in _scripts("res://scripts"):
		var text := FileAccess.get_file_as_string(path)
		if text.contains("add_to_group(FarSleep.GROUP)"):
			joined[path.get_file()] = true
	var expected := ["food_source.gd", "forge_look.gd", "giant_feat.gd", "waystone_look.gd"]
	var got := joined.keys()
	got.sort()
	assert_eq(got, expected, "the sleepers: the feats, the food, the forges' flicker, the waystones' look")
	for must: String in ["titan_enemy.gd", "enemy_actor.gd", "siege_engine.gd", "projectile_system.gd",
			"storm_weather.gd", "player_haul.gd", "quests.gd", "civilian.gd", "road_life.gd", "beanstalk_site.gd"]:
		assert_false(joined.has(must), "%s never sleeps" % must)


func _scripts(dir: String) -> Array:
	var out: Array = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out


static func _far_record() -> Dictionary:
	return {"schema_version": 1, "id": FAR_ENC, "type": "encounter", "level": "level.bailey_test",
		"display_name": "Test: a far encounter", "center_m": [0, 0, -300], "activate_radius_m": 60,
		"deactivate_radius_m": 900, "leash_radius_m": 0, "alert_group": false, "requires_flags": [],
		"forbids_flags": [], "counts_toward_budget": true,
		"spawns": [{"entity_id": FAR_ID, "definition": "enemy.soldier", "position_m": [0.0, 0.05, -300.0],
			"yaw_deg": 0, "ai_enabled": false, "persist_death": true}]}


func test_the_director_passes_over_far_encounters_and_still_wakes_one_a_quest_asks_for() -> void:
	TestFixtures.record_override(FAR_ENC, _far_record())
	var level := (load(BAILEY) as PackedScene).instantiate() as Node3D
	world.add_child(level)
	var p := level.get_node("Player") as GiantPlayer
	p.router.use_injection = true
	await step_ticks(2)
	var d := level.get_node("EncounterDirector") as EncounterDirector
	assert_true(d.encounter_ids().has(FAR_ENC), "the far encounter is the level's")
	p.global_position = Vector3(0, 0.05, 30)
	await step_ticks(2)
	d.update_now()
	var enc: EncounterDirector.Encounter = d._encounters[FAR_ENC]
	assert_eq(d.encounter_state(FAR_ENC), EncounterDirector.DORMANT, "330 m off: dormant")
	assert_true(d._sleeps(enc, p.global_position), "and passed over by the update")
	assert_true(enc.bodiless, "known to have nothing in the world")
	assert_eq(d.active_combatant_count(), 0, "nothing counted")
	d.force_activate(FAR_ENC)   # a quest asks for it far off
	assert_false(d._sleeps(enc, p.global_position), "a forced activation is never passed over")
	d.update_now()
	assert_eq(d.encounter_state(FAR_ENC), EncounterDirector.ACTIVE, "active though far")
	assert_eq(d.member_status(FAR_ID), EncounterDirector.SPAWNED, "its member in the world")
	assert_false(enc.bodiless, "a spawn clears the mark")
	assert_eq(d.active_combatant_count(), 1, "and counted")
	assert_false(d._sleeps(enc, p.global_position), "an active encounter is never passed over")
	d.despawn(FAR_ID)
	d._encounters[FAR_ENC].state = EncounterDirector.DORMANT
	d.update_now()
	p.global_position = Vector3(0, 0.05, -260)
	await step_ticks(2)
	d.update_now()
	assert_eq(d.encounter_state(FAR_ENC), EncounterDirector.ACTIVE, "the giant within its radius: it wakes as before")
	level.queue_free()
