extends IntegrationSuite
## F1: the balance evidence for the Worldbreaker (docs/BALANCE_LOG.md, "F1"): bot duels in the Horns' foot test arena
## (scenes/test/worldbreaker_test.tscn: frost-bitten ground in a ring of rock under a cliff), his AI on, a giant readied
## for each stage (TitanDuel.prepare: the stage's required level, the bots' attribute spending, the campaign's weapon:
## the highforged club at 10) and played by TitanDuelBot - the expert's fighting with the titans' rules and the
## Worldbreaker's (his fetters first, his breaststone once he is down, his heart whenever it is bare; a heave on his chain
## while he hauls it or reaches with the Grasp, which pulls him down; his boulders hurled back into his face). One attempt
## each, no respawn. The finale's claims:
##   * stage 9: deadly - the giant dies in every duel (a stage-9 giant never meets him in the game: the Hornstone's
##     growth comes first; the duel shows the size is the fight);
##   * stage 10 (level 20, the guaranteed path's): won with effort - every duel (F2: it was two of three), each a fight
##     of nearly two minutes or more (100 s; G1: at 80 m he is brought down sooner and struck harder there) in which
##     his blows landed and took at least 35 % of the giant's health, he was
##     brought down and his heart was struck.
## And the fight repeats: the same seed fights the same first 100 s tick for tick, another seed differs.
##
## The duels run as child processes, three at a time (ChildRuns: the same suite with --f1-duel=..., each printing its
## F1_DUEL line). One duel alone (a probe while tuning):
##   tools/run_tests.sh --titans --suite=res://tests/titans/test_f1_balance.gd --f1-duel=<stage>:<seed>[:<max s>[:trace]]

## F2 (decision F2-7): the other seed's record of the seeded-repeat check is this long (it only has to differ).
const OTHER_SEED_S := 30.0
const ARENA := "res://scenes/test/worldbreaker_test.tscn"
const SEEDS := [1, 2, 3]
const PROBE := "--f1-duel="
const FILM := "--f1-film"
const LINE := "F1_DUEL "
const AT_ONCE := 3


static func probe_arg() -> PackedStringArray:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(PROBE):
			return arg.substr(PROBE.length()).split(":")
	return PackedStringArray()


func _film(host: SubViewport) -> void:
	host.size = Vector2i(1280, 720)
	host.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var layer := CanvasLayer.new()
	layer.name = "DuelFilm"
	var view := TextureRect.new()
	view.texture = host.get_texture()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(view)
	host.get_parent().add_child(layer)


func _setup(stage: int, seed_value: int) -> Dictionary:
	await TestWait.duel_start(self)
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()
	var level := (load(ARENA) as PackedScene).instantiate() as Node3D
	level.set("stage", 0)
	var arena := level.get_node("BossArena") as BossArena
	arena.disengage_s = 1.0e9   # (the duel is one attempt)
	var host := TestWait.duel_host(world)
	host.add_child(level)
	if OS.get_cmdline_user_args().has(FILM):
		_film(host)
	var p := level.get_node("Player") as GiantPlayer
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	TitanDuel.prepare(p, stage)
	await TestWait.until(self, func() -> bool: return Sim.tick % 60 == 59, 70)
	Sim.reseed(Sim.DEFAULT_SEED)
	TitanDuel.prepare(p, stage)
	var t := level.get_node("Worldbreaker") as WorldbreakerEnemy
	t.brain.rng.seed = seed_value
	p.global_position = Vector3(0, 0.05, 53)   # (G1: 133 m before him, as F1's 100 m against his 60)
	t.wake("duel")
	var bot := TitanDuelBot.new()
	bot.see_obstacles = true
	bot.setup(p, t, "expert", seed_value, true)
	return {"level": level, "player": p, "titan": t, "bot": bot, "arena": arena}


func _duel(stage: int, seed_value: int, max_s: float, trace := false) -> Dictionary:
	var s := await _setup(stage, seed_value)
	var p: GiantPlayer = s.player
	var t: WorldbreakerEnemy = s.titan
	var bot: TitanDuelBot = s.bot
	hits.clear()
	var start := Sim.tick
	var limit := int(max_s * Sim.TICK_RATE)
	var giant_hp := p.entity.combatant.pools.health_max
	var died_at := -1
	var killed_at := -1
	var open_ticks := 0
	while Sim.tick - start < limit:
		bot.step(Sim.tick)
		await step_ticks(1)
		if t.heart_open:
			open_ticks += 1
		if trace and (Sim.tick - start) % 60 == 0:
			var rel := p.global_position - t.global_position
			rel.y = 0.0
			print("F1_TRACE t=%.0f d=%.1f st=%.0f giant=%.0f him=%.0f act=%s heart=%s down=%s boulders=%d chains=%d phase=%d rule=%s lock=%s" % [
				(Sim.tick - start) / 60.0, rel.length(), p.entity.combatant.pools.stamina, p.entity.combatant.pools.health,
				t.entity.combatant.pools.health, t.controller.action_id(), "BARE" if t.heart_open else "cov",
				str(t.is_down()), t.boulders.size(), p.fetter.count() if p.fetter != null else -1, t.brain.boss_phase(),
				bot.last_rule, t.lock_choice])
		if not p.entity.is_alive():
			died_at = Sim.tick - start
			break
		if not t.entity.is_alive():
			killed_at = Sim.tick - start
			break
	bot.teardown()
	var blows := 0
	var dealt := 0
	var by_action := {}
	var by_region := {}
	for r in hits:
		if r.event.target_id == p.entity.entity_id and r.health_damage > 0:
			blows += 1
			var k := r.event.action_id.trim_prefix("ability.")
			by_action[k] = int(by_action.get(k, 0)) + r.health_damage
		elif r.event.target_id == t.entity_id and r.health_damage > 0:
			dealt += r.health_damage
			var key := "%s/%s" % [r.event.region, r.event.action_id.trim_prefix("ability.")]
			by_region[key] = int(by_region.get(key, 0)) + r.health_damage
	var out := {"stage": stage, "seed": seed_value, "giant_health": giant_hp,
		"giant_died_s": snappedf(died_at / 60.0, 0.1) if died_at >= 0 else -1.0,
		"titan_killed_s": snappedf(killed_at / 60.0, 0.1) if killed_at >= 0 else -1.0,
		"blows_taken": blows, "titan_left": snappedf(t.entity.combatant.pools.ratio("health"), 0.001),
		"plates": Array(t.plates().ever_broken), "phase": t.brain.boss_phase(), "dealt": dealt, "hit_by": by_action,
		"dealt_by_region": by_region, "heart_open_s": snappedf(open_ticks / 60.0, 0.1), "heart_hits": t.heart_hits,
		"topples": t.topples, "pulled_down": t.pulled_down, "rocked": t.rocked, "hooks": t.hooks_bit, "hauls": t.hauls,
		"heaves": bot.heaves, "boulders": t.boulders_landed, "hurled": t.boulders_hurled, "boulder_runs": bot.boulder_runs,
		"damage_taken": int(giant_hp - p.entity.combatant.pools.health) if p.entity.is_alive() else int(giant_hp)}
	print(LINE + JSON.stringify(out))
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()
	(s.level as Node).get_parent().queue_free()
	await step_ticks(2)
	return out


## The probe: one duel (--f1-duel=stage:seed[:max s[:trace]]); the other tests do nothing while it is given.
func test_probe_duel() -> void:
	var a := probe_arg()
	if a.is_empty():
		return
	await _duel(int(a[0]) if a.size() > 0 else 10, int(a[1]) if a.size() > 1 else 1,
		float(a[2]) if a.size() > 2 else 720.0, a.size() > 3 and a[3] == "trace")


static var _results: Dictionary = {}


func _all_duels() -> Dictionary:
	if not _results.is_empty():
		return _results
	var keys: Array = []
	for stage: int in [9, 10]:
		for seed_value: int in SEEDS:
			keys.append("%d:%d" % [stage, seed_value])
	var i := 0
	while i < keys.size():
		var lists: Array = []
		var batch: Array = keys.slice(i, i + AT_ONCE)
		for k: String in batch:
			lists.append(PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
				"--fixed-fps", "60", "res://tests/run_tests.tscn", "--", "--no-user-settings", "--no-audio", "--titans",
				"--suite=res://tests/titans/test_f1_balance.gd", PROBE + k + ":600"]))
		var results := ChildRuns.run_all(lists)
		for j in batch.size():
			var text := str((results[j] as Dictionary).output)
			var duel := {}
			for line in text.split("\n"):
				if line.begins_with(LINE):
					duel = JSON.parse_string(line.substr(LINE.length()))
			if duel.is_empty():
				print("F1_CHILD_FAILED %s code %d\n%s" % [batch[j], int((results[j] as Dictionary).code), text.right(2000)])
			else:
				print(LINE + JSON.stringify(duel))
			_results[batch[j]] = duel
		i += AT_ONCE
	return _results


func test_the_curve() -> void:
	if not probe_arg().is_empty():
		return
	var all := _all_duels()
	var died9 := 0
	var won10 := 0
	for seed_value: int in SEEDS:
		var d9: Dictionary = all.get("9:%d" % seed_value, {})
		var d10: Dictionary = all.get("10:%d" % seed_value, {})
		assert_false(d9.is_empty() or d10.is_empty(), "seed %d: the duels ran" % seed_value)
		if d9.is_empty() or d10.is_empty():
			continue
		died9 += 1 if float(d9.giant_died_s) > 0.0 else 0
		assert_true(int(d9.blows_taken) >= 4, "stage 9 seed %d: his blows land (%d)" % [seed_value, int(d9.blows_taken)])
		if float(d10.titan_killed_s) > 0.0:
			won10 += 1
			assert_true(float(d10.titan_killed_s) >= 100.0, "stage 10 seed %d: a fight of minutes (%.0f s)" % [seed_value,
				float(d10.titan_killed_s)])
			assert_true(int(d10.heart_hits) >= 1, "stage 10 seed %d: won through his heart (%d)" % [seed_value,
				int(d10.heart_hits)])
			assert_true(int(d10.topples) >= 1, "stage 10 seed %d: he was brought down (%d)" % [seed_value,
				int(d10.topples)])
			# F2: won, not trivially - his blows took a real share of the giant's health
			# G2: not on the edge either - G1's duels lost 48-98 %; the brief asks 45-75 % (a few points' slack each side)
			assert_true(float(d10.damage_taken) >= 0.42 * float(d10.giant_health), "stage 10 seed %d: won with effort (%.0f of %.0f lost)"
				% [seed_value, float(d10.damage_taken), float(d10.giant_health)])
			assert_true(float(d10.damage_taken) <= 0.80 * float(d10.giant_health), "stage 10 seed %d: not on the edge (%.0f of %.0f lost)"
				% [seed_value, float(d10.damage_taken), float(d10.giant_health)])
		assert_true(int(d10.blows_taken) >= 4, "stage 10 seed %d: his blows landed (%d)" % [seed_value, int(d10.blows_taken)])
	assert_eq(died9, 3, "stage 9: deadly - the giant dies in every duel (%d of 3)" % died9)
	assert_eq(won10, 3, "stage 10: won with effort - every duel (F2; %d of 3)" % won10)


## The same seed fights the same first 100 s (every hit, his sequence, his shards), another seed another.
func test_a_seeded_duel_repeats() -> void:
	if not probe_arg().is_empty():
		return
	var a := await _record(2)
	var b := await _record(2)
	var c := await _record(5, OTHER_SEED_S)   # F2-7: another seed differs within its first seconds
	assert_true((a.hits as Array).size() > 10, "a real fight (%d hits)" % (a.hits as Array).size())
	if a != b:
		for k: String in a:
			if a[k] != b[k]:
				print("F1_REPEAT_DIFF %s" % k)
				if typeof(a[k]) == TYPE_ARRAY:
					for i in mini((a[k] as Array).size(), (b[k] as Array).size()):
						if a[k][i] != b[k][i]:
							print("  first at %d: %s vs %s" % [i, str(a[k][i]), str(b[k][i])])
							break
	assert_eq(a, b, "the same seed: the same fight, tick for tick")
	assert_true(a.hits != c.hits or a.log != c.log, "another seed: another fight")


func _record(seed_value: int, window_s := 0.0) -> Dictionary:
	var s := await _setup(9, seed_value)
	var p: GiantPlayer = s.player
	var t: WorldbreakerEnemy = s.titan
	var bot: TitanDuelBot = s.bot
	hits.clear()
	var start := Sim.tick
	while Sim.tick - start < int((window_s if window_s > 0.0 else 100.0) * 60) and p.entity.is_alive() and t.entity.is_alive():
		bot.step(Sim.tick)
		await step_ticks(1)
	bot.teardown()
	var rec: Array = []
	for r in hits:
		rec.append([r.event.tick - start, r.event.attacker_id, r.event.action_id, r.event.target_id, r.event.region,
			r.event.plate_id, r.outcome, r.health_damage])
	var boulders: Array = []
	for id: String in t.boulder_ids():
		boulders.append([id, (t.boulders[id].p as Vector3).snapped(Vector3.ONE * 0.01), int(t.boulders[id].since) - start])
	var out := {"hits": rec, "plates": t.plates().snapshot(), "log": Array((t.brain as TitanBrain).sequence_log),
		"boulders": boulders, "downs": t.topples, "titan_at": t.global_position.snapped(Vector3.ONE * 0.001),
		"giant_at": p.global_position.snapped(Vector3.ONE * 0.001)}
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()
	(s.level as Node).get_parent().queue_free()
	await step_ticks(2)
	return out
