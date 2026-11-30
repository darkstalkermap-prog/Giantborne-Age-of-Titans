extends IntegrationSuite
## G2 (decision G2-1): the titans outgrown - a 140 ft (stage-10) giant who left a titan for later fights him in his own
## test arena (the arena, the start and the bot of that titan's balance suite: TitanDuel.prepare at stage 10, level 20,
## the highforged club; TitanDuelBot, the expert with the titans' rules), one attempt each, his AI on. A giant bigger than
## a titan should feel it (docs/BALANCE_LOG.md "G2"). The titans' tier's claims, the Cinder Titan's (the one that was not
## outgrown: F2-6):
##   * stage 10 wins every duel of three, each in roughly a minute or two (OUTGROWN_MIN_S..OUTGROWN_MAX_S), losing less
##     than OUTGROWN_LOST of its health; his fire still reaches it (his blows land).
## The earlier titans' stage-10 duels (Stoneback, the Rootwarden, the Broken Warden, the Frostbound, the Stormcaller, Orrik
## the Fetterer, the Hollow Titan) are probes for the BALANCE_LOG's table, not run by the tier:
##   tools/run_tests.sh --titans --suite=res://tests/titans/test_g2_outgrown.gd --g2-duel=<titan>:<seed>[:<max s>[:<stage>]]
## (<titan> a key of TITANS; prints one G2_DUEL line), or all of them three at a time with --g2-table.

const SEEDS := [1, 2, 3]
const PROBE := "--g2-duel="
const TABLE := "--g2-table"
const FILM := "--g2-film"
const LINE := "G2_DUEL "
const AT_ONCE := 3
const STAGE := 10
## The Cinder Titan outgrown: each stage-10 duel won within these seconds, losing less than this share of its health.
const OUTGROWN_MIN_S := 45.0
const OUTGROWN_MAX_S := 130.0
const OUTGROWN_LOST := 0.40
## Each titan's duel as its own balance suite sets it: the test arena, his node, where the giant starts (z m before him),
## whether the bot sees the arena's obstacles, how he is woken ("engage": the arena; "wake": his own wake).
const TITANS := {
	"stoneback": {"arena": "res://scenes/test/quarry_test.tscn", "node": "Stoneback", "z": 22.0, "see": false, "start": "engage"},
	"rootwarden": {"arena": "res://scenes/test/grove_test.tscn", "node": "Rootwarden", "z": 30.0, "see": true, "start": "engage"},
	"bastion": {"arena": "res://scenes/test/bastion_test.tscn", "node": "Bastion", "z": 26.0, "see": true, "start": "engage"},
	"frostbound": {"arena": "res://scenes/test/frostbound_test.tscn", "node": "Frostbound", "z": 30.0, "see": true, "start": "engage"},
	"stormcaller": {"arena": "res://scenes/test/stormcaller_test.tscn", "node": "Stormcaller", "z": 30.0, "see": true, "start": "engage"},
	"orrik": {"arena": "res://scenes/test/throne_test.tscn", "node": "Orrik", "z": 36.0, "see": true, "start": "engage",
		"branch": "vengeance"},
	"cinder": {"arena": "res://scenes/test/cinder_test.tscn", "node": "Cinder", "z": 60.0, "see": true, "start": "wake"},
	"hollow": {"arena": "res://scenes/test/hollow_test.tscn", "node": "Hollow", "z": 60.0, "see": true, "start": "wake"},
}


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


func _duel(key: String, seed_value: int, max_s: float, stage := STAGE) -> Dictionary:
	var spec: Dictionary = TITANS[key]
	await TestWait.duel_start(self)
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()
	var level := (load(str(spec.arena)) as PackedScene).instantiate() as Node3D
	level.set("stage", 0)
	var arena := level.get_node("BossArena") as BossArena
	if spec.has("branch"):
		arena.set("branch_override", str(spec.branch))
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
	bot.setup(p, t, "expert", seed_value, true)
	hits.clear()
	var start := Sim.tick
	var limit := int(max_s * Sim.TICK_RATE)
	var giant_hp := p.entity.combatant.pools.health_max
	var died_at := -1
	var killed_at := -1
	while Sim.tick - start < limit:
		bot.step(Sim.tick)
		await step_ticks(1)
		if not p.entity.is_alive():
			died_at = Sim.tick - start
			break
		if not t.entity.is_alive():
			killed_at = Sim.tick - start
			break
	bot.teardown()
	var blows := 0
	var by_action := {}
	for r in hits:
		if r.event.target_id == p.entity.entity_id and r.health_damage > 0:
			blows += 1
			var k := r.event.action_id.trim_prefix("ability.")
			by_action[k] = int(by_action.get(k, 0)) + r.health_damage
	var out := {"titan": key, "stage": stage, "seed": seed_value, "level": int(prep.level), "weapon": str(prep.weapon),
		"giant_health": giant_hp, "giant_died_s": snappedf(died_at / 60.0, 0.1) if died_at >= 0 else -1.0,
		"titan_killed_s": snappedf(killed_at / 60.0, 0.1) if killed_at >= 0 else -1.0,
		"titan_left": snappedf(t.entity.combatant.pools.ratio("health"), 0.001), "blows_taken": blows, "hit_by": by_action,
		"plates": Array(t.plates().ever_broken), "topples": t.topples,
		"damage_taken": int(giant_hp - p.entity.combatant.pools.health) if p.entity.is_alive() else int(giant_hp)}
	if t is CinderEnemy:
		var c := t as CinderEnemy
		out["ignitions"] = p.heat.ignitions
		out["trodden"] = c.patches_trodden
		out["quenches"] = c.quenches
	out["lost"] = snappedf(float(out.damage_taken) / maxf(1.0, giant_hp), 0.001)
	print(LINE + JSON.stringify(out))
	WorldState.clear()
	GameSession.expansion = ExpansionState.defaults()
	level.get_parent().queue_free()
	await step_ticks(2)
	return out


## The probe: one duel (--g2-duel=titan:seed[:max s[:stage]]); the other tests do nothing while it is given.
func test_probe_duel() -> void:
	var a := probe_arg()
	if a.is_empty():
		return
	await _duel(a[0], int(a[1]) if a.size() > 1 else 1, float(a[2]) if a.size() > 2 else 600.0,
		int(a[3]) if a.size() > 3 else STAGE)


## `keys` ("titan:seed") as child processes, AT_ONCE at a time: {key: its G2_DUEL record ({} when it failed)}.
func _children(keys: Array, max_s: float) -> Dictionary:
	var out := {}
	var i := 0
	while i < keys.size():
		var lists: Array = []
		var batch: Array = keys.slice(i, i + AT_ONCE)
		for k: String in batch:
			lists.append(PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
				"--fixed-fps", "60", "res://tests/run_tests.tscn", "--", "--no-user-settings", "--no-audio", "--titans",
				"--suite=res://tests/titans/test_g2_outgrown.gd", PROBE + k + ":%d" % int(max_s)]))
		var results := ChildRuns.run_all(lists)
		for j in batch.size():
			var text := str((results[j] as Dictionary).output)
			var duel := {}
			for line in text.split("\n"):
				if line.begins_with(LINE):
					duel = JSON.parse_string(line.substr(LINE.length()))
			if duel.is_empty():
				print("G2_CHILD_FAILED %s code %d\n%s" % [batch[j], int((results[j] as Dictionary).code), text.right(2000)])
			else:
				print(LINE + JSON.stringify(duel))
			out[batch[j]] = duel
		i += AT_ONCE
	return out


## The Cinder Titan outgrown at stage 10: every duel won, in a minute or two, losing less than OUTGROWN_LOST.
func test_the_cinder_titan_is_outgrown() -> void:
	if not probe_arg().is_empty() or OS.get_cmdline_user_args().has(TABLE):
		return
	var keys: Array = []
	for seed_value: int in SEEDS:
		keys.append("cinder:%d" % seed_value)
	var all := await _children(keys, 300.0)
	var won := 0
	for seed_value: int in SEEDS:
		var d: Dictionary = all.get("cinder:%d" % seed_value, {})
		assert_false(d.is_empty(), "seed %d: the duel ran" % seed_value)
		if d.is_empty():
			continue
		if float(d.titan_killed_s) > 0.0:
			won += 1
			assert_true(float(d.titan_killed_s) >= OUTGROWN_MIN_S and float(d.titan_killed_s) <= OUTGROWN_MAX_S,
				"stage 10 seed %d: won in a minute or two (%.1f s)" % [seed_value, float(d.titan_killed_s)])
			assert_true(float(d.lost) < OUTGROWN_LOST, "stage 10 seed %d: losing less than %.0f %% (%.0f %%)" % [
				seed_value, OUTGROWN_LOST * 100.0, float(d.lost) * 100.0])
		assert_true(int(d.blows_taken) >= 3, "stage 10 seed %d: his fire still reaches it (%d blows)" % [seed_value,
			int(d.blows_taken)])
	assert_eq(won, 3, "stage 10: the Cinder Titan outgrown - three wins of three (%d)" % won)


## --g2-table: every titan's three stage-10 duels (the BALANCE_LOG's table; not run by the tier).
func test_the_table() -> void:
	if not OS.get_cmdline_user_args().has(TABLE):
		return
	var keys: Array = []
	for key: String in TITANS:
		for seed_value: int in SEEDS:
			keys.append("%s:%d" % [key, seed_value])
	await _children(keys, 600.0)
