extends IntegrationSuite
## G1: the finale played through, end to end, in the real world by the bot - no step forced. The F1 fixture (the E4
## road's end: a stage-10 giant at level 20, the last chain torn out, saved at the Hornstone's shrine) is Continued
## through the title's own path and its level loaded as main.gd loads it; then:
##   * quest.worldbreaker is under way and he is crouched asleep at the cliff's foot east of the Hornstone;
##   * the giant walks from the shrine to him (the stick, toward his engage area) and wakes him: his intro first, the
##     boss engaged;
##   * the bot fights him in his real ground at the Horns' foot (TitanDuelBot, expert, seed 1: the duels' rules - his
##     fetters, the heave on his chain, his boulders, his breast and heart once he is down) to his kill, the giant's
##     health its own (no invulnerability); a giant that falls wakes at its checkpoint as the game's does (he walks
##     home whole and crouches again) and walks up again, at most PLAY_ATTEMPTS times;
##   * his fall: the defeated flag, quest.worldbreaker done, campaign.finale and the finale's end screen once; Continue
##     (the HUD's line) and the world goes on;
##   * the three epilogue talks: the giant goes to Brann at the King's barrow, Maera at Last Hearth and Ysolde at
##     Thornstead (their talkers stand there) and each speaks the word after his fall, ending the talk.
## Printed as a G1_PLAY line (the attempts, each fight's length and outcome, his health left). The probe
## --g1-play=<seed> runs it with another seed.

const SCENE := "res://scenes/world/world.tscn"
const FIXTURE := "res://tests/fixtures/saves/v3_m18_f1_worldbreaker_awake.json"
const WB_ID := "world.horns.worldbreaker"
const ENGAGE := Vector3(-300.0, 0.0, -1594.0)
const HORNSTONE := Vector2(-376.0, -1634.0)
const PLAY_ATTEMPTS := 3
const FIGHT_S := 480.0
## [talker ids (the one standing is gone to), dialogue, npc]: Ysolde stands at Thornstead once the Ashfell is cooled.
const TALKERS := [[["world.kingsward.brann_field_talk"], "dialogue.kingsward_brann", "world.hoarfell.brann"],
	[["world.hoarfell.maera_talk"], "dialogue.hearth_maera", "world.hoarfell.maera"],
	[["world.ashfell.ysolde_home_talk", "world.ashfell.ysolde_talk"], "dialogue.ashfell_ysolde", "world.ashfell.ysolde"]]
const PROBE := "--g1-play="
## Under --write-movie (a window, not --headless): the fight filmed through the giant's own camera, ending at the end
## screen (`xvfb-run ... tools/gd.sh --path . --rendering-driver opengl3 --fixed-fps 30 --write-movie <out>.avi
## res://tests/run_tests.tscn -- --no-user-settings --no-audio --gate --suite=res://tests/gate/test_g1_finale_play.gd
## --g1-film`).
const FILM := "--g1-film"

var level: Node3D = null


func after_each() -> void:
	get_tree().paused = false
	Quests.end_dialogue()
	for f in Formation.live():
		f.dissolve()
	if level != null and is_instance_valid(level):
		level.queue_free()
	level = null
	await get_tree().process_frame
	FactionState.reset_for_tests()
	WanderDirector.reset_for_tests()
	SaveSlots.delete_slot(true)
	GameSession.persist = false
	GameSession.expansion = ExpansionState.defaults()
	GameSession.finale_requested = false
	await super()


static func probe_seed() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(PROBE):
			return int(arg.substr(PROBE.length()))
	return 1


func _write_text(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## The fixture Continued and its level loaded as main.gd loads it (the giant at its respawn, the ring streamed in).
func _continue() -> GiantPlayer:
	GameSession.persist = true
	_write_text(SaveSlots.path(), FileAccess.get_file_as_string(FIXTURE))
	var r := GameSession.continue_valley()
	assert_true(r.ok, "the F1 fixture Continues (%s)" % r.message)
	WanderDirector.view_probe = func(_p: Vector3) -> bool: return false
	level = (load(GameSession.scene_for_level(GameSession.level_id)) as PackedScene).instantiate() as Node3D
	world.add_child(level)
	var w := level as WorldRoot
	w.streamer.deterministic = true
	var p := w.player()
	p.router.use_injection = true
	GameSession.on_level_ready(level, p)
	await _stream(w, p.global_position)
	return p


func _stream(w: WorldRoot, at: Vector3) -> void:
	var guard := 0
	while not w.streamer.ring_ready(at) and guard < 900:
		w.streamer.load_ring_slice(at)
		await step_ticks(1)
		guard += 1


## The giant set down at `xz` (a fast travel's arrival: the ring streamed in first).
func _place(xz: Vector2) -> void:
	var w := level as WorldRoot
	var p := w.player()
	var at := Vector3(xz.x, 300.0, xz.y)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.global_position = at
	await _stream(w, at)
	var y := w.height_at(at)
	p.global_position = Vector3(xz.x, (y if not is_nan(y) else 100.0) + 0.3, xz.y)
	p.velocity = Vector3.ZERO
	p.process_mode = Node.PROCESS_MODE_INHERIT
	await step_ticks(20)


func _him() -> WorldbreakerEnemy:
	var d := get_tree().get_first_node_in_group(EncounterDirector.GROUP) as EncounterDirector
	return d.spawned(WB_ID) as WorldbreakerEnemy if d != null else null


func _named(id: String) -> Node:
	var found := get_tree().root.find_children(id.validate_node_name(), "", true, false)
	return found[0] if not found.is_empty() else null


## The giant walks to his engage area (the stick toward it) until he wakes; false when he never does.
func _walk_up(p: GiantPlayer, t: WorldbreakerEnemy, bot: TitanDuelBot) -> bool:
	var guard := 0
	while t.dormant and guard < 60 * 90:
		var to := ENGAGE - p.global_position
		to.y = 0.0
		bot.steer_world(to.normalized() if to.length() > 1.0 else Vector3.ZERO, to.length() > 40.0)
		await step_ticks(1)
		guard += 1
	bot.stop_moving()
	return not t.dormant


## One attempt: up from the giant's place, the walk, the wake, the fight. {"woke", "outcome" ("kill", "death",
## "time"), "fight_s", "left", "walk_s"}.
func _attempt(p: GiantPlayer, seed_value: int) -> Dictionary:
	var t := _him()
	if t == null:
		await TestWait.until(self, func() -> bool: return _him() != null, 900)
		t = _him()
	if t == null:
		return {"woke": false, "outcome": "absent"}
	await TestWait.until(self, func() -> bool: return t.dormant and t.entity.is_alive(), 1800)
	var bot := TitanDuelBot.new()
	bot.see_obstacles = true
	bot.setup(p, t, "expert", seed_value, true)
	t.brain.rng.seed = seed_value
	var walk_from := Sim.tick
	var woke := await _walk_up(p, t, bot)
	var out := {"woke": woke, "walk_s": snappedf((Sim.tick - walk_from) / 60.0, 0.1), "outcome": "time"}
	if not woke:
		bot.teardown()
		return out
	out["intro"] = t.controller.action_id()
	var start := Sim.tick
	while Sim.tick - start < int(FIGHT_S * Sim.TICK_RATE):
		bot.step(Sim.tick)
		await step_ticks(1)
		if not p.entity.is_alive():
			out.outcome = "death"
			break
		if not t.entity.is_alive():
			out.outcome = "kill"
			break
	bot.teardown()
	out["fight_s"] = snappedf((Sim.tick - start) / 60.0, 0.1)
	out["left"] = snappedf(t.entity.combatant.pools.ratio("health"), 0.001)
	out["giant_left"] = snappedf(p.entity.combatant.pools.ratio("health"), 0.001)
	out["topples"] = t.topples
	out["pulled_down"] = t.pulled_down
	out["heart_hits"] = t.heart_hits
	return out


## A fallen giant wakes at its checkpoint as the game's reload does: whole, at its respawn, and he is home, whole and
## crouched again (his territory: a giant that dies reloads its checkpoint).
func _wake_at_checkpoint(p: GiantPlayer) -> void:
	await step_ticks(120)
	var tr := GameSession.respawn_transform(GameSession.respawn_checkpoint())
	p.entity.combatant.pools.health = p.entity.combatant.pools.health_max
	p.entity.combatant.pools.stamina = p.entity.combatant.pools.stamina_max
	if p.has_method("revive"):
		p.call("revive")
	if tr.origin.is_finite():
		await _place(Vector2(tr.origin.x, tr.origin.z))
	var t := _him()
	if t != null and t.has_method("_p34_reset"):
		t.call("_p34_reset")


func test_the_finale_played_through() -> void:
	var seed_value := probe_seed()
	var p := await _continue()
	await step_ticks(120)
	assert_eq(p.current_growth_stage(), 10, "a stage-10 giant")
	assert_true(Quests.stage_of("quest.worldbreaker") != "", "quest.worldbreaker under way")
	var flat0 := Vector2(p.global_position.x, p.global_position.z)
	assert_true(flat0.distance_to(HORNSTONE) < 120.0, "the giant wakes by the Hornstone (%.0f m)" % flat0.distance_to(HORNSTONE))
	await TestWait.until(self, func() -> bool: return _him() != null, 900)
	var t := _him()
	assert_true(t != null and t.dormant, "he is crouched asleep at the cliff's foot")
	if t == null:
		return
	var engaged := []
	var on_engaged := func(_tick: int, boss_id: String) -> void: engaged.append(boss_id)
	Events.boss_engaged.connect(on_engaged)
	var opened: Array = []
	var on_screen := func(screen: String, a: Dictionary) -> void:
		if screen == "end":
			opened.append(a)
	Events.ui_screen_requested.connect(on_screen)
	var attempts: Array = []
	var killed := false
	for i in PLAY_ATTEMPTS:
		var a := await _attempt(p, seed_value + i)
		attempts.append(a)
		if i == 0:
			assert_true(bool(a.get("woke", false)), "walking up to him wakes him (%.0f s)" % float(a.get("walk_s", 0.0)))
			assert_eq(str(a.get("intro", "")), "ability.worldbreaker_wake", "his intro first")
			assert_true(engaged.has(WB_ID), "the boss engaged")
		if str(a.outcome) == "kill":
			killed = true
			break
		if str(a.outcome) == "death":
			await _wake_at_checkpoint(p)
		else:
			break
	Events.boss_engaged.disconnect(on_engaged)
	print("G1_PLAY " + JSON.stringify({"seed": seed_value, "attempts": attempts}))
	assert_true(killed, "the bot brings him down (%s)" % str(attempts))
	if not killed:
		Events.ui_screen_requested.disconnect(on_screen)
		return
	await TestWait.until(self, func() -> bool: return not opened.is_empty(), int((GameSession.FINALE_DELAY_S + 4.0) * 60))
	Events.ui_screen_requested.disconnect(on_screen)
	assert_true(QuestConditions.truthy(WorldState.get_flag("boss.worldbreaker.defeated")), "his defeated flag")
	assert_eq(opened.size(), 1, "the finale's end screen, once")
	if not opened.is_empty():
		assert_true(bool(opened[0].get("finale", false)), "the finale's")
	assert_true(QuestConditions.truthy(WorldState.get_flag("campaign.finale")), "campaign.finale")
	if OS.get_cmdline_user_args().has(FILM):
		return   # (the film: the walk up, the fight and his fall through the giant's camera, to the end screen)
	await step_ticks(30)
	assert_true(Quests.is_complete("quest.worldbreaker"), "quest.worldbreaker done")
	assert_true(int(p.progression.level) <= 20, "no level beyond 20")
	# Continue: the world goes on (the end screen's own Continue and its HUD line)
	var screen := EndScreen.new()
	screen.args = GameSession.finale_summary()
	add_child(screen)
	screen.on_open()
	var hints: Array = []
	var on_hud := func(text: String, _kind: String) -> void: hints.append(text)
	Events.hud_message.connect(on_hud)
	screen.press_continue()
	Events.hud_message.disconnect(on_hud)
	assert_true(hints.has(EndScreen.FINALE_CONTINUE_HINT), "Continue: the world is the giant's to roam")
	screen.queue_free()
	await step_ticks(30)
	assert_true(p.entity.is_alive(), "the giant plays on")
	# the three epilogue talks
	for spec: Array in TALKERS:
		var stood: Node3D = null
		for id: String in spec[0]:
			var at := Vector2.INF
			for el: Dictionary in _talker_specs():
				if str(el.id) == id:
					at = Vector2(float(el.pos[0]), float(el.pos[1]))
			if not at.is_finite():
				continue
			await _place(at + Vector2(14.0, 14.0))
			var talker := _named(id) as Node3D
			if talker != null and talker.is_visible_in_tree():
				stood = talker
				break
		assert_true(stood != null, "%s stands at a talker (%s)" % [spec[2], str(spec[0])])
		var ds := DialogueSession.new()
		assert_true(ds.begin(GameData.get_record(str(spec[1])), str(spec[2])), "%s speaks" % spec[2])
		assert_eq(ds.node_id, "finale", "%s: the word after his fall" % spec[2])
		var n := DialogueSession.node_record(GameData.get_record(str(spec[1])), "finale")
		assert_eq((n.choices as Array).size(), 1, "%s: one answer" % spec[2])
		assert_eq(str((n.choices[0] as Dictionary).next), "", "%s: it ends the talk" % spec[2])


## The talkers' layout elements (tools/data/world/hoarfell.json) by id: their places.
func _talker_specs() -> Array:
	var out: Array = []
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/data/world/hoarfell.json"))
	if typeof(doc) != TYPE_DICTIONARY:
		return out
	for el: Dictionary in (doc as Dictionary).get("elements", []):
		if str(el.get("kind", "")) == "talker":
			out.append(el)
	return out
