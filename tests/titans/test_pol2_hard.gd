extends IntegrationSuite
## POL2: every titan on Hard (docs/systems/POL2.md, item 3). BAL1 measured Hard on one duel (the Ogre King's, stage 2);
## this suite fights each signature titan in his own balance suite's arena, with that suite's start and the expert bot
## with the titans' rules (as test_g2_outgrown sets them), on Normal and on Hard, at the stage his suite calls "won
## with effort" (BASE) and one stage bigger (BASE + 1; the Worldbreaker's stage 10 is the last stage, so his is 10).
## The claims, at BASE + 1 (seed 1, one attempt, no respawn):
##   * Hard is still winnable: the bot wins on Hard;
##   * Hard is harder: it takes longer or costs more of the giant's health than the same duel on Normal.
## Each titan's own Hard scale (Difficulty.titan_hard_scale: the record's "hard_damage_taken_mult", else BAL1's 0.9) is
## data; Normal is untouched.
##
## The duels run as child processes, three at a time (ChildRuns: the same suite with --pol2-duel=..., each printing a
## POL2_HARD line). One duel alone (a probe while tuning):
##   tools/run_tests.sh --titans --suite=res://tests/titans/test_pol2_hard.gd --pol2-duel=<titan>:<normal|hard>:<stage>:<seed>[:<max s>]
## The whole table (both stages, seeds 1-3, not run by the tier): --pol2-table.

const PROBE := "--pol2-duel="
const TABLE := "--pol2-table"
const LINE := "POL2_HARD "
const AT_ONCE := 3
const MAX_S := 600.0
## Each titan as his balance suite (and test_g2_outgrown) sets him: the arena, his node, where the giant starts (z),
## whether the bot sees the arena's obstacles, how he is woken, and his suite's "won with effort" stage.
const TITANS := {
	"ogre_king": {"arena": "res://scenes/test/boss_arena_test.tscn", "node": "OgreKing", "z": -10.0, "see": false,
		"start": "engage", "base": 2, "round_to_back": false},
	"stoneback": {"arena": "res://scenes/test/quarry_test.tscn", "node": "Stoneback", "z": 22.0, "see": false,
		"start": "engage", "base": 5},
	"rootwarden": {"arena": "res://scenes/test/grove_test.tscn", "node": "Rootwarden", "z": 30.0, "see": true,
		"start": "engage", "base": 5},
	"bastion": {"arena": "res://scenes/test/bastion_test.tscn", "node": "Bastion", "z": 26.0, "see": true,
		"start": "engage", "base": 5},
	"frostbound": {"arena": "res://scenes/test/frostbound_test.tscn", "node": "Frostbound", "z": 30.0, "see": true,
		"start": "engage", "base": 7},
	"stormcaller": {"arena": "res://scenes/test/stormcaller_test.tscn", "node": "Stormcaller", "z": 30.0, "see": true,
		"start": "engage", "base": 8},
	"orrik": {"arena": "res://scenes/test/throne_test.tscn", "node": "Orrik", "z": 36.0, "see": true, "start": "engage",
		"base": 8, "branch": "vengeance"},
	"cinder": {"arena": "res://scenes/test/cinder_test.tscn", "node": "Cinder", "z": 60.0, "see": true, "start": "wake",
		"base": 9},
	"hollow": {"arena": "res://scenes/test/hollow_test.tscn", "node": "Hollow", "z": 60.0, "see": true, "start": "wake",
		"base": 9},
	"worldbreaker": {"arena": "res://scenes/test/worldbreaker_test.tscn", "node": "Worldbreaker", "z": 53.0, "see": true,
		"start": "wake", "base": 10},
}


func after_each() -> void:
	Settings.values = Settings.DEFAULTS.duplicate(true)
	Difficulty.reset()
	await super()


static func probe_arg() -> PackedStringArray:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(PROBE):
			return arg.substr(PROBE.length()).split(":")
	return PackedStringArray()


## The stage this suite's claims are made at: one bigger than the suite's "won with effort" (10 at most).
static func top_stage(key: String) -> int:
	return mini(int((TITANS[key] as Dictionary).base) + 1, 10)


func _duel(key: String, level_name: String, stage: int, seed_value: int, max_s: float) -> Dictionary:
	var spec: Dictionary = TITANS[key]
	Settings.set_value(Difficulty.SETTING, level_name, false)
	await TestWait.duel_start(self)
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()
	var level := (load(str(spec.arena)) as PackedScene).instantiate() as Node3D
	if key != "ogre_king":
		level.set("stage", 0)
	var arena := level.get_node("BossArena") as BossArena
	if spec.has("branch"):
		arena.set("branch_override", str(spec.branch))
	if key != "ogre_king":
		arena.disengage_s = 1.0e9   # (the duel is one attempt)
	var host := TestWait.duel_host(world)
	host.add_child(level)
	var p := level.get_node("Player") as GiantPlayer
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	TitanDuel.prepare(p, stage)
	await TestWait.until(self, func() -> bool: return Sim.tick % 60 == 59, 70)
	Sim.reseed(Sim.DEFAULT_SEED)
	var prep := TitanDuel.prepare(p, stage)
	var t := level.get_node(str(spec.node)) as TitanEnemy
	t.brain.rng.seed = seed_value
	p.global_position = Vector3(0, 0.05, float(spec.z))
	if str(spec.start) == "wake":
		t.wake("duel")
	else:
		arena.engage()
	var bot := TitanDuelBot.new()
	bot.see_obstacles = bool(spec.see)
	if spec.has("round_to_back"):
		bot.round_to_back = bool(spec.round_to_back)
	bot.setup(p, t, "expert", seed_value, true)
	hits.clear()
	var start := Sim.tick
	var limit := int(max_s * Sim.TICK_RATE)
	var giant_hp := p.entity.combatant.pools.health_max
	var died_at := -1
	var killed_at := -1
	while Sim.tick - start < limit:
		if (Sim.tick - start) % Difficulty.KEEP_TICKS == 0:
			Difficulty.keep(p)   # (GameSession does it in the game)
		bot.step(Sim.tick)
		await step_ticks(1)
		if not p.entity.is_alive():
			died_at = Sim.tick - start
			break
		if not t.entity.is_alive():
			killed_at = Sim.tick - start
			break
	bot.teardown()
	var out := {"titan": key, "difficulty": level_name, "stage": stage, "seed": seed_value, "level": int(prep.level),
		"giant_health": giant_hp, "giant_hard": p.entity.combatant.statuses.has(Difficulty.HARD_STATUS),
		"titan_hard": t.entity.combatant.statuses.has(Difficulty.HARD_TITAN_STATUS) or not t.entity.is_alive(),
		"titan_scale": Difficulty.titan_hard_scale(t),
		"giant_died_s": snappedf(died_at / 60.0, 0.1) if died_at >= 0 else -1.0,
		"titan_killed_s": snappedf(killed_at / 60.0, 0.1) if killed_at >= 0 else -1.0,
		"titan_left": snappedf(t.entity.combatant.pools.ratio("health"), 0.001),
		"damage_taken": int(giant_hp - p.entity.combatant.pools.health) if p.entity.is_alive() else int(giant_hp)}
	out["lost"] = snappedf(float(out.damage_taken) / maxf(1.0, giant_hp), 0.001)
	print(LINE + JSON.stringify(out))
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()
	level.get_parent().queue_free()
	await step_ticks(2)
	return out


## The probe: one duel (--pol2-duel=titan:difficulty:stage:seed[:max s]); the other tests do nothing while it is given.
func test_probe_duel() -> void:
	var a := probe_arg()
	if a.is_empty():
		return
	await _duel(a[0], a[1], int(a[2]), int(a[3]) if a.size() > 3 else 1, float(a[4]) if a.size() > 4 else MAX_S)


## `keys` ("titan:difficulty:stage:seed") as child processes, AT_ONCE at a time: {key: its record ({} when it failed)}.
func _children(keys: Array) -> Dictionary:
	var out := {}
	var i := 0
	while i < keys.size():
		var lists: Array = []
		var batch: Array = keys.slice(i, i + AT_ONCE)
		for k: String in batch:
			lists.append(PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
				"--fixed-fps", "60", "res://tests/run_tests.tscn", "--", "--no-user-settings", "--no-audio", "--titans",
				"--suite=res://tests/titans/test_pol2_hard.gd", PROBE + k + ":%d" % int(MAX_S)]))
		var results := ChildRuns.run_all(lists)
		for j in batch.size():
			var text := str((results[j] as Dictionary).output)
			var duel := {}
			for line in text.split("\n"):
				if line.begins_with(LINE):
					duel = JSON.parse_string(line.substr(LINE.length()))
			if duel.is_empty():
				print("POL2_CHILD_FAILED %s code %d\n%s" % [batch[j], int((results[j] as Dictionary).code), text.right(2000)])
			else:
				print(LINE + JSON.stringify(duel))
			out[batch[j]] = duel
		i += AT_ONCE
	return out


## Every titan at BASE + 1, seed 1: won on Hard, and Hard took longer or cost more than Normal.
func test_every_titan_is_won_on_hard_with_more_effort() -> void:
	if not probe_arg().is_empty() or OS.get_cmdline_user_args().has(TABLE):
		return
	var keys: Array = []
	for key: String in TITANS:
		for d: String in [Difficulty.NORMAL, Difficulty.HARD]:
			keys.append("%s:%s:%d:1" % [key, d, top_stage(key)])
	var all := await _children(keys)
	for key: String in TITANS:
		var n: Dictionary = all.get("%s:%s:%d:1" % [key, Difficulty.NORMAL, top_stage(key)], {})
		var h: Dictionary = all.get("%s:%s:%d:1" % [key, Difficulty.HARD, top_stage(key)], {})
		assert_false(n.is_empty() or h.is_empty(), "%s: both duels ran" % key)
		if n.is_empty() or h.is_empty():
			continue
		assert_true(bool(h.giant_hard) and bool(h.titan_hard), "%s: Hard's statuses on the giant and the titan" % key)
		assert_false(bool(n.giant_hard), "%s: no Hard status on Normal" % key)
		assert_true(float(h.titan_killed_s) > 0.0, "%s stage %d: still won on Hard (%s)" % [key, top_stage(key), str(h)])
		var harder := float(h.lost) > float(n.lost) or float(h.titan_killed_s) > float(n.titan_killed_s) \
			or float(n.titan_killed_s) <= 0.0
		assert_true(harder, "%s: Hard costs more (%.0f %% against %.0f %%) or takes longer (%.1f s against %.1f s)" % [
			key, float(h.lost) * 100.0, float(n.lost) * 100.0, float(h.titan_killed_s), float(n.titan_killed_s)])


## --pol2-table: every titan at BASE and BASE + 1, seeds 1-3, Normal and Hard (the doc's table; not run by the tier).
func test_the_table() -> void:
	if not OS.get_cmdline_user_args().has(TABLE):
		return
	var keys: Array = []
	for key: String in TITANS:
		var stages: Array = [int((TITANS[key] as Dictionary).base)]
		if top_stage(key) != stages[0]:
			stages.append(top_stage(key))
		for stage: int in stages:
			for seed_value: int in [1, 2, 3]:
				for d: String in [Difficulty.NORMAL, Difficulty.HARD]:
					keys.append("%s:%s:%d:%d" % [key, d, stage, seed_value])
	await _children(keys)
