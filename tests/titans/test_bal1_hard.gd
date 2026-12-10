extends IntegrationSuite
## BAL1: a seeded titan fight on Hard (docs/systems/BAL1.md). The Ogre King's aimed duel (test_ogre_king_fairness's
## expert: a stage-2 giant readied as the Valley readies it, the titans' rules, one attempt, 240 s, seed 1) fought on
## Normal and on Hard: on Hard the giant still wins - Hard is hard, not a wall - but the fight costs it more of its
## health or takes longer (his blows x1.4 on the giant, his windups 15 % shorter, his pauses shorter, the King x0.9
## from each blow). Its line: BAL1_HARD.

const ARENA := "res://scenes/test/boss_arena_test.tscn"
const STAGE := 2
const SEED := 1


func after_each() -> void:
	Settings.values = Settings.DEFAULTS.duplicate(true)
	Difficulty.reset()
	await super()


func _duel(level_name: String, max_s: float) -> Dictionary:
	Settings.set_value(Difficulty.SETTING, level_name, false)
	await TestWait.duel_start(self)
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()
	var level := (load(ARENA) as PackedScene).instantiate() as Node3D
	TestWait.duel_host(world).add_child(level)
	var p := level.get_node("Player") as GiantPlayer
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	TitanDuel.prepare(p, STAGE)
	await TestWait.until(self, func() -> bool: return Sim.tick % 60 == 59, 70)
	Sim.reseed(Sim.DEFAULT_SEED)
	TitanDuel.prepare(p, STAGE)
	var t := level.get_node("OgreKing") as TitanEnemy
	t.brain.rng.seed = SEED
	p.global_position = Vector3(0, 0.05, -10)
	(level.get_node("BossArena") as BossArena).engage()
	var bot := TitanDuelBot.new()
	bot.round_to_back = false
	bot.setup(p, t, "expert", SEED, true)
	hits.clear()
	var start := Sim.tick
	var giant_hp := p.entity.combatant.pools.health_max
	var killed_at := -1
	var died_at := -1
	while Sim.tick - start < int(max_s * Sim.TICK_RATE):
		if (Sim.tick - start) % Difficulty.KEEP_TICKS == 0:
			Difficulty.keep(p)
		bot.step(Sim.tick)
		await step_ticks(1)
		if not p.entity.is_alive():
			died_at = Sim.tick - start
			break
		if not t.entity.is_alive():
			killed_at = Sim.tick - start
			break
	bot.teardown()
	var out := {"difficulty": level_name, "seed": SEED, "giant_health": giant_hp,
		"giant_hard": p.entity.combatant.statuses.has(Difficulty.HARD_STATUS),
		"king_hard": t.entity.combatant.statuses.has(Difficulty.HARD_TITAN_STATUS),
		"giant_died_s": snappedf(died_at / 60.0, 0.1) if died_at >= 0 else -1.0,
		"king_killed_s": snappedf(killed_at / 60.0, 0.1) if killed_at >= 0 else -1.0,
		"king_left": snappedf(t.entity.combatant.pools.ratio("health"), 0.001),
		"damage_taken": int(giant_hp - p.entity.combatant.pools.health) if p.entity.is_alive() else int(giant_hp)}
	print("BAL1_HARD " + JSON.stringify(out))
	GameSession.expansion = ExpansionState.defaults()
	level.get_parent().queue_free()
	await step_ticks(2)
	return out


func test_hard_is_won_with_more_effort() -> void:
	var normal := await _duel(Difficulty.NORMAL, 240.0)
	var hard := await _duel(Difficulty.HARD, 240.0)
	assert_false(bool(normal.giant_hard) or bool(normal.king_hard), "Normal: no Hard statuses")
	assert_true(bool(hard.giant_hard) and bool(hard.king_hard), "Hard: the giant's and the King's statuses on")
	assert_true(float(normal.king_killed_s) > 0.0, "Normal: the aimed expert wins (%.1f s)" % float(normal.king_killed_s))
	assert_true(float(hard.king_killed_s) > 0.0, "Hard: still won - hard, not a wall (%s)" % str(hard))
	var harder := float(hard.damage_taken) > float(normal.damage_taken) or float(hard.king_killed_s) > float(normal.king_killed_s)
	assert_true(harder, "Hard costs more health (%d against %d) or takes longer (%.1f s against %.1f s)" % [
		int(hard.damage_taken), int(normal.damage_taken), float(hard.king_killed_s), float(normal.king_killed_s)])
