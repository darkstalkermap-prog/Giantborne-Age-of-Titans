extends IntegrationSuite
## H4 (decisions H4-1..H4-5): the setting "Crush underfoot" (on by default; the key G; the settings page's Gameplay
## section; saved as the others are) switches every crush - a jump's landing (H3), the footfalls of his walk and his
## sprint, the stomps (Heavy Footfall, Titan Stomp; the low stamp and stomp) - and the measuring runs keep the
## footfalls and stomps off unless they ask (CrushRules.footfall_mode). With them on: the foot that comes down covers
## a body whole and its middle lies under it, or he walks into a body his foot covers (in his way: stepped on; beside
## him: stepped past). The H3 table, exemptions and the ordinary kill hold. And a body the player throws high dies where
## it lands (FallRules): a high throw of a soldier and of a wolf kills them as the player's kill, a low toss does not,
## and the unkillable and story foes are spared.

const WOLF := "res://scenes/enemies/wolf.tscn"
const OGRE := "res://scenes/enemies/ogre.tscn"
const VILLAGER := "res://scenes/npcs/villager.tscn"

var crushed: Array = []
var messages: Array[String] = []


func before_each() -> void:
	await super()
	crushed.clear()
	messages.clear()
	FactionState.reset_for_tests()
	FactionState.hub()
	Settings.set_value(CrushRules.SETTING, true, false)
	CrushRules.footfall_mode = 1
	Events.giant_crushed.connect(_on_crushed)
	Events.hud_message.connect(_on_message)


func after_each() -> void:
	for sig: Signal in [Events.giant_crushed, Events.hud_message]:
		for c: Dictionary in sig.get_connections():
			if (c.callable as Callable).get_object() == self:
				sig.disconnect(c.callable)
	CrushRules.footfall_mode = -1
	Settings.set_value(CrushRules.SETTING, true, false)
	await super()


func _on_crushed(_t: int, _by: String, id: String, _at: Vector3, kind: String) -> void:
	crushed.append([id, kind])


func _on_message(text: String, _kind: String) -> void:
	messages.append(text)


func _place(path: String, pos: Vector3, id: String) -> Node3D:
	var n := (load(path) as PackedScene).instantiate() as Node3D
	if "entity_id" in n:
		n.set("entity_id", id)
	if "ai_enabled" in n:
		n.set("ai_enabled", false)
	n.position = pos
	world.add_child(n)
	return n


func _giant(stage: int, pos := Vector3(0, 0.05, 0)) -> GiantPlayer:
	var p := spawn_player(pos)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	if stage > 1:
		assert_true((p.growth.debug_set_stage(stage) as Dictionary).ok, "stage %d" % stage)
		await step_ticks(20)
	return p


## The middle of the sole `s` (local, CrushRules.sole / sole_ahead) placed by his transform now (world).
static func _sole_middle(p: GiantPlayer, s: PackedVector2Array) -> Vector3:
	var c := CrushRules._centroid(s)
	var w := p.global_transform * Vector3(c.x, 0.0, c.y)
	return Vector3(w.x, 0.05, w.z)


## Where his `side` foot comes down at a walking footfall now.
static func _footfall_spot(p: GiantPlayer, side: int) -> Vector3:
	var k := PlayerGrowth.body_scale_for(p.profile)
	return _sole_middle(p, CrushRules.sole_ahead(side, k, CrushRules.LEAD_WALK_M))


## Two bodies that ignore each other's collision (as a body he has stepped past: PlayerMotor.walked_over).
static func _overlap_ok(p: GiantPlayer, body: PhysicsBody3D) -> void:
	p.add_collision_exception_with(body)
	body.add_collision_exception_with(p)


# --------------------------------------------------------------------------- the switch

func test_the_setting_its_default_its_key_and_its_row() -> void:
	assert_true(bool(Settings.DEFAULTS[CrushRules.SETTING]), "on by default")
	CrushRules.footfall_mode = -1
	assert_true(CrushRules.underfoot_on(), "the landing's crush follows the setting")
	assert_false(CrushRules.footfalls_on(), "a measuring run (--no-user-settings) keeps the footfalls off")
	CrushRules.footfall_mode = 1
	assert_true(CrushRules.footfalls_on(), "unless it asks")
	Settings.set_value(CrushRules.SETTING, false, false)
	assert_false(CrushRules.footfalls_on() or CrushRules.underfoot_on(), "off is off for everything")
	CrushRules.footfall_mode = 0
	Settings.set_value(CrushRules.SETTING, true, false)
	assert_false(CrushRules.footfalls_on(), "footfall_mode 0 keeps them off")
	CrushRules.footfall_mode = 1
	# saved as the others are: it is in the file's values and a saved value is read back
	assert_true(Settings.values.has(CrushRules.SETTING), "kept in the settings' values (the file)")
	Settings._merge({CrushRules.SETTING: false})
	assert_false(bool(Settings.get_value(CrushRules.SETTING)), "a saved 'off' is read back")
	Settings._merge({CrushRules.SETTING: "yes"})
	assert_false(bool(Settings.get_value(CrushRules.SETTING)), "a wrong type is ignored")
	Settings.set_value(CrushRules.SETTING, true, false)
	# the key: G by default, rebindable as every action, and the help overlay names it
	var defaults: Dictionary = GameData.get_record("input.default").get("actions", {})
	assert_eq(defaults.get("crush_toggle"), [{"key": "G"}], "G by default")
	assert_true(InputBindings.ACTIONS.has("crush_toggle") and InputBindings.LABELS.has("crush_toggle"),
		"a rebindable action with its label")
	var used := {}
	for a: String in defaults:
		if a == "crush_toggle":
			continue
		for ev: Dictionary in defaults[a]:
			if ev.has("key"):
				used[str(ev.key)] = a
	assert_false(used.has("G"), "G was free (%s)" % str(used.get("G", "")))
	var help := ""
	for r: Array in Hud.help_rows_for({}):
		help += "%s: %s\n" % [r[0], r[1]]
	assert_true(help.contains("Crush underfoot on / off: G"), "the help overlay lists it")
	var launcher := FileAccess.get_file_as_string("res://web/launcher.html")
	assert_true(launcher.contains("Crush underfoot on / off") and launcher.contains("<kbd>G</kbd>"),
		"the launcher's controls list it")
	# the settings page: the Gameplay section's last row, a check box that switches it
	var pages := SettingsPages.new()
	var page := pages.build_settings()
	add_child(page)
	var rows := pages.settings_rows()
	var box := rows[rows.size() - 1][0] as CheckBox
	assert_true(box != null and box.button_pressed, "the last row is its check box, on")
	box.button_pressed = false
	assert_false(CrushRules.underfoot_on(), "the box switches it off")
	box.button_pressed = true
	assert_true(CrushRules.underfoot_on(), "and on")
	page.queue_free()
	# in play: the key's edge switches it and the HUD says so
	var p := await _giant(1)
	p.router.inject_edge(&"crush_toggle")
	await step_ticks(1)
	assert_false(CrushRules.underfoot_on(), "the key: off")
	assert_true(messages.has("Crush underfoot: off"), "the toast says off (%s)" % [messages])
	p.router.inject_edge(&"crush_toggle")
	await step_ticks(1)
	assert_true(CrushRules.underfoot_on(), "the key again: on")
	assert_true(messages.has("Crush underfoot: on"), "the toast says on")


# --------------------------------------------------------------------------- footfalls

## The footfalls keep time with the ground he covers: one each STEP_M x k, the feet in turn, the same in two runs.
func test_the_footfalls_keep_time_with_his_steps() -> void:
	var counts: Array = []
	for run in 2:
		var p := await _giant(5, Vector3(run * 40.0 - 20.0, 0.05, 40))
		var f0 := p.motor.footfalls
		var z0 := p.global_position.z
		p.router.set_injected_move(Vector2(0, 1))
		await step_ticks(150)
		p.router.set_injected_move(Vector2.ZERO)
		await step_ticks(30)
		var walked := absf(p.global_position.z - z0)
		var k := PlayerGrowth.body_scale_for(p.profile)
		var n := p.motor.footfalls - f0
		assert_true(absi(n - int(walked / (CrushRules.STEP_M * k))) <= 1,
			"%d footfalls over %.1f m (a step of %.2f m)" % [n, walked, CrushRules.STEP_M * k])
		counts.append([n, snappedf(walked, 0.001)])
		p.queue_free()
		await step_ticks(2)
	assert_eq(counts[0], counts[1], "the same footfalls in the same walk")


## A footfall crushes what its sole covers where it comes down; the other foot's spot is not under it; the H3 table.
func test_a_footfall_crushes_what_its_sole_comes_down_on() -> void:
	for c: Array in [[10, "soldier", true], [5, "soldier", true], [4, "soldier", false], [5, "wolf", false],
			[6, "wolf", true]]:
		crushed.clear()
		var stage: int = c[0]
		var p := await _giant(stage)
		var at := _footfall_spot(p, 1)
		var id := "test.ff_%d_%s" % [stage, c[1]]
		var n: Node3D = spawn_soldier(at, 0.0, id) if c[1] == "soldier" else _place(WOLF, at, id)
		await step_ticks(2)
		var left := p.motor.footfall(-1)
		assert_eq(left, [], "s%d %s: the left foot does not come down on him" % [stage, c[1]])
		var right := p.motor.footfall(1)
		await step_ticks(2)
		if bool(c[2]):
			assert_eq(right, [[id, "body"]], "s%d: the right foot crushes the %s" % [stage, c[1]])
			assert_true(deaths.has(id), "s%d: dead" % stage)
			var h := hits_on(id)
			assert_true(h.size() == 1 and h[0].event.action_id == CrushRules.ACTION_ID
				and h[0].event.attacker_id == p.entity.entity_id and h[0].killed, "s%d: one crush hit, a kill" % stage)
		else:
			assert_eq(right, [], "s%d: his foot does not cover the %s" % [stage, c[1]])
			assert_false(deaths.has(id), "s%d: alive" % stage)
		p.queue_free()
		if is_instance_valid(n):
			n.queue_free()
		await step_ticks(2)


## Walking into a soldier his foot covers: in his way, he steps on him (a kill with its XP); with the setting off he
## is stopped by him as before; at stage 4 (the foot too small) he is stopped too.
func test_walking_into_a_soldier_steps_on_him_only_with_the_setting_on() -> void:
	for c: Array in [[10, true, true], [10, false, false], [4, true, false]]:
		crushed.clear()
		var stage: int = c[0]
		Settings.set_value(CrushRules.SETTING, bool(c[1]), false)
		var p := await _giant(stage)
		var xp0: int = p.progression.xp
		var id := "test.walk_%d_%s" % [stage, str(c[1])]
		var r := float(p.profile.get("capsule_radius_m", 0.85))
		var s := spawn_soldier(Vector3(0, 0.05, -(r + 6.0)), 0.0, id)
		await step_ticks(2)
		p.router.set_injected_move(Vector2(0, 1))
		await step_ticks(150)
		p.router.set_injected_move(Vector2.ZERO)
		await step_ticks(3)
		var what := "s%d, %s" % [stage, "on" if c[1] else "off"]
		if bool(c[2]):
			assert_eq(crushed, [[id, "body"]], "%s: stepped on" % what)
			assert_true(deaths.has(id), "%s: dead" % what)
			assert_true(p.progression.xp > xp0, "%s: the kill's XP" % what)
			assert_true(p.motor.footfall_crushes >= 1, "%s: a footfall's crush" % what)
			assert_true(p.global_position.z < s.global_position.z if is_instance_valid(s) else true,
				"%s: he walked on past where he stood" % what)
		else:
			assert_eq(crushed, [], "%s: no crush" % what)
			assert_false(deaths.has(id), "%s: alive" % what)
			assert_eq(p.motor.footfall_crushes, 0, "%s: none counted" % what)
		p.queue_free()
		if is_instance_valid(s):
			s.queue_free()
		await step_ticks(2)


## A body beside his path that he brushes is stepped past (the two ignore each other until he is clear of it), not
## crushed; the exemptions in his way are neither crushed nor stepped past (they stop him as before).
func test_beside_him_he_steps_past_and_the_spared_stop_him() -> void:
	var p := await _giant(10)
	var r := float(p.profile.get("capsule_radius_m", 0.85))
	var side_id := "test.beside"
	var s := spawn_soldier(Vector3(r + 0.4, 0.05, -1.0), 0.0, side_id)
	await step_ticks(2)
	# he walks on (-Z) and brushes the soldier at his right: the contact as a slide collision would bring it
	p.move_velocity = Vector3(0, 0, -5.0)
	assert_true(p.motor.walk_into(s), "the soldier at his side no longer stops him")
	var seen := p.motor.walked_over.has(side_id)
	assert_true(p.get_collision_exceptions().has(s) and s.get_collision_exceptions().has(p), "each ignores the other")
	p.router.set_injected_move(Vector2(0, 1))
	await step_ticks(200)
	p.router.set_injected_move(Vector2.ZERO)
	await step_ticks(2)
	assert_true(seen, "the soldier at his side was stepped past")
	assert_false(deaths.has(side_id), "and lives")
	assert_false(p.motor.walked_over.has(side_id), "the walk past ends once he is clear (%.1f m on)"
		% (s.global_position.z - p.global_position.z))
	assert_false(p.get_collision_exceptions().has(s), "his collision with it is back")
	p.queue_free()
	await step_ticks(2)
	# (H6: a plain townsman is crushable now - test_h6_crush; a protected talker is still spared)
	for c: String in ["talker", "boss", "unkillable"]:
		crushed.clear()
		var q := await _giant(10, Vector3(0, 0.05, 30))
		var id := "test.way_" + c
		var at := Vector3(0, 0.05, 30 - (r + 5.0))
		var n: Node3D = _place(VILLAGER, at, id) if c == "talker" else spawn_soldier(at, 0.0, id)
		await step_ticks(2)
		if c == "talker":
			var trec := (n.get("record") as Dictionary).duplicate(true)
			trec["protected"] = true
			n.set("record", trec)
		elif c == "boss":
			var rec := (n.get("record") as Dictionary).duplicate(true)
			rec["boss_outcome"] = {"flag": "test.flag"}
			n.set("record", rec)
		elif c == "unkillable":
			(n.get("entity") as CombatEntity).combatant.unkillable = true
		q.router.set_injected_move(Vector2(0, 1))
		await step_ticks(120)
		q.router.set_injected_move(Vector2.ZERO)
		await step_ticks(2)
		assert_eq(crushed, [], "%s: not crushed" % c)
		assert_true((n.get("entity") as CombatEntity).is_alive(), "%s: alive" % c)
		assert_false(q.motor.walked_over.has(id), "%s: not stepped past either" % c)
		q.queue_free()
		n.queue_free()
		await step_ticks(2)
	assert_eq(FactionState.hub().history.size(), 0, "no offence: nothing was harmed")


# --------------------------------------------------------------------------- the stomps

## Heavy Footfall at stage 10 with an ogre under the right foot (one he stepped past): crushed with the setting on;
## with it off, the stamp's ring only.
func test_heavy_footfall_crushes_what_its_foot_covers() -> void:
	for on: bool in [true, false]:
		crushed.clear()
		Settings.set_value(CrushRules.SETTING, on, false)
		var p := await _giant(10, Vector3(0 if on else 40, 0.05, 0))
		var k := PlayerGrowth.body_scale_for(p.profile)
		var at := _sole_middle(p, CrushRules.sole(1, k))
		var id := "test.stomp_ogre_%s" % str(on)
		var ogre := _place(OGRE, at, id) as PhysicsBody3D
		_overlap_ok(p, ogre)
		await step_ticks(2)
		assert_eq(str(p.controller.loadout.get("slot_1", "")), "ability.heavy_footfall", "slot 1 is Heavy Footfall")
		p.router.inject_edge(&"slot_1")
		await TestWait.until(self, func() -> bool: return started.has("player:ability.heavy_footfall"), 30)
		await step_ticks(60)
		var crush_hits := 0
		for h: HitResult in hits_on(id):
			if h.event.action_id == CrushRules.ACTION_ID:
				crush_hits += 1
		if on:
			assert_eq(crushed, [[id, "body"]], "on: the ogre under his foot is crushed")
			assert_eq(crush_hits, 1, "on: by one crush hit")
			assert_true(deaths.has(id), "on: dead")
			assert_eq(p.motor.stomp_crushes, 1, "on: one stomp crush")
		else:
			assert_eq(crushed, [], "off: nothing crushed")
			assert_eq(crush_hits, 0, "off: no crush hit (the ring's hit only)")
		p.queue_free()
		if is_instance_valid(ogre):
			ogre.queue_free()
		await step_ticks(2)


## The low stamp's foot (C3b) on its point crushes what it covers, and nothing with the setting off.
func test_the_low_stamp_crushes_on_its_point() -> void:
	var p := await _giant(10)
	var at := p.global_position + Vector3(2.0, 0.0, -9.0)
	spawn_soldier(at, 0.0, "test.stamped")
	await step_ticks(2)
	Settings.set_value(CrushRules.SETTING, false, false)
	assert_eq(p.motor.crush_stamp(at, "r"), [], "off: nothing")
	Settings.set_value(CrushRules.SETTING, true, false)
	assert_eq(p.motor.crush_stamp(at, "r"), [["test.stamped", "body"]], "on: the stamped soldier")
	await step_ticks(2)
	assert_true(deaths.has("test.stamped"), "dead")


## H3's landing follows the setting: off, a stage-10 landing on a soldier leaves him standing.
func test_the_landing_follows_the_setting() -> void:
	Settings.set_value(CrushRules.SETTING, false, false)
	CrushRules.footfall_mode = -1   # (as every measuring run: the landing alone)
	var p := await _giant(10)
	var spot := Vector3(0, 0.05, -40)
	spawn_soldier(spot, 0.0, "test.land_off")
	await step_ticks(2)
	p.router.inject_edge(&"jump")
	var left := false
	var moved := false
	for i in 240:
		await step_ticks(1)
		if p.motor.jumping:
			left = true
			if not moved and p.velocity.y <= 0.0:
				moved = true
				var k := PlayerGrowth.body_scale_for(p.profile)
				var off := _sole_middle(p, CrushRules.sole(1, k)) - p.global_position
				p.global_position = Vector3(spot.x - off.x, p.global_position.y, spot.z - off.z)
		elif left:
			break
	await step_ticks(3)
	assert_true(p.motor.landings > 0, "he landed")
	assert_eq(crushed, [], "off: no crush")
	assert_false(deaths.has("test.land_off"), "the soldier lives")


## A crush shows "CRUSHED" over the body, not its damage.
func test_a_crush_shows_its_label() -> void:
	var fb := HitFeedback.new()
	world.add_child(fb)
	var p := await _giant(10)
	var at := _footfall_spot(p, 1)
	spawn_soldier(at, 0.0, "test.label")
	await step_ticks(2)
	p.motor.footfall(1)
	await step_ticks(2)
	var texts: Array[String] = []
	for l: Label3D in fb._labels:
		if l.visible and l.text != "":
			texts.append(l.text)
	assert_true(texts.has(CrushRules.LABEL), "the label reads CRUSHED (%s)" % [texts])
	for t: String in texts:
		assert_false(t.contains("99999") or t.contains("KO"), "no damage number or KO (%s)" % t)


# --------------------------------------------------------------------------- thrown from high

func _stagger_and_grab(p: GiantPlayer, e: EnemyActor) -> bool:
	e.entity.stagger(3.0, "test")
	if p.grab.try_grab() != CombatController.Verdict.ACCEPT:
		return false
	return await TestWait.until(self, func() -> bool: return p.grab.is_holding(), 40)


## A throw with the camera at `pitch_deg` (up: a high throw, down: a toss at his feet); returns once it is down.
func _throw(p: GiantPlayer, e: EnemyActor, pitch_deg: float) -> bool:
	await TestWait.until(self, func() -> bool:
		return p.controller.state == CombatController.State.LOCOMOTION and p.controller.action == null, 90)
	p.camera_rig.pitch = deg_to_rad(pitch_deg)
	p.router.inject_light_attack()
	if not await TestWait.until(self, func() -> bool: return not p.grab.is_holding(), 40):
		return false
	var down: bool = await TestWait.until(self, func() -> bool: return not e.is_held(), 300)
	await step_ticks(3)
	return down


func test_thrown_high_a_soldier_and_a_wolf_die_where_they_land_and_a_low_toss_does_not() -> void:
	var system := ProjectileSystem.instance(get_tree())
	for c: Array in [["soldier", 40.0, true], ["wolf", 40.0, true], ["soldier", -25.0, false], ["wolf", -25.0, false]]:
		var p := await _giant(1, Vector3(0.0 if c[2] else 30.0, 0.05, 0))
		var xp0: int = p.progression.xp
		var id := "test.thrown_%s_%s" % [c[0], "high" if c[2] else "low"]
		var at := p.global_position + Vector3(0, 0, -3.0)
		var e: EnemyActor = (spawn_soldier(at, PI, id) if c[0] == "soldier" else _place(WOLF, at, id)) as EnemyActor
		await step_ticks(2)
		assert_true(await _stagger_and_grab(p, e), "%s: grabbed" % id)
		assert_true(await _throw(p, e, float(c[1])), "%s: thrown and down" % id)
		var fall: Dictionary = system.last_fall
		assert_eq(str(fall.get("id", "")), id, "%s: its fall was measured" % id)
		var lethal := FallRules.lethal_fall_m(FallRules.height_of(e.entity))
		print("[h4] %s: a fall of %.2f m (lethal from %.2f m)" % [id, float(fall.get("fall_m", 0.0)), lethal])
		var falls := []
		for h: HitResult in hits_on(id):
			if h.event.action_id == FallRules.ACTION_ID:
				falls.append(h)
		if bool(c[2]):
			assert_true(float(fall.fall_m) >= lethal, "%s: a fall of %.1f m, lethal from %.1f m" % [id, fall.fall_m, lethal])
			assert_true(deaths.has(id), "%s: dead" % id)
			assert_true(falls.size() == 1 and (falls[0] as HitResult).killed
				and (falls[0] as HitResult).event.attacker_id == p.entity.entity_id, "%s: by one fall hit, the player's" % id)
			assert_true(p.progression.xp > xp0, "%s: the kill's XP (%d -> %d)" % [id, xp0, p.progression.xp])
		else:
			assert_true(float(fall.fall_m) < lethal, "%s: a toss of %.1f m, under %.1f m" % [id, fall.fall_m, lethal])
			assert_eq(falls.size(), 0, "%s: no fall hit" % id)
			assert_false(deaths.has(id), "%s: alive (the landing hit only)" % id)
		p.queue_free()
		if is_instance_valid(e):
			e.queue_free()
		await step_ticks(2)


func test_the_unkillable_and_story_foes_survive_a_high_throw() -> void:
	var system := ProjectileSystem.instance(get_tree())
	for c: String in ["unkillable", "boss"]:
		var p := await _giant(1, Vector3(0 if c == "boss" else 30, 0.05, 0))
		var id := "test.spared_" + c
		var e := spawn_soldier(p.global_position + Vector3(0, 0, -3.0), PI, id)
		await step_ticks(2)
		if c == "boss":
			var rec := (e.get("record") as Dictionary).duplicate(true)
			rec["boss_outcome"] = {"flag": "test.flag"}
			e.set("record", rec)
		else:
			e.entity.combatant.unkillable = true
		assert_true(await _stagger_and_grab(p, e), "%s: grabbed" % c)
		assert_true(await _throw(p, e, 40.0), "%s: thrown high" % c)
		var fall: Dictionary = system.last_fall
		assert_true(float(fall.get("fall_m", 0.0)) >= float(fall.get("lethal_m", 1e9)), "%s: a lethal height" % c)
		assert_eq(str(fall.get("refusal", "")), c, "%s: refused as %s" % [c, c])
		assert_true(e.entity.is_alive(), "%s: alive" % c)
		for h: HitResult in hits_on(id):
			assert_true(h.event.action_id != FallRules.ACTION_ID, "%s: no fall hit" % c)
		p.queue_free()
		e.queue_free()
		await step_ticks(2)


func test_the_fall_rule_by_numbers() -> void:
	assert_near(FallRules.lethal_fall_m(1.8), 7.2, 1e-6, "a soldier: 7.2 m")
	assert_near(FallRules.lethal_fall_m(0.9), 4.0, 1e-6, "a wolf: 4 m (the least)")
	assert_near(FallRules.lethal_fall_m(5.5), 22.0, 1e-6, "a troll: 22 m")
	var s := spawn_soldier(Vector3(0, 0.05, -5), 0.0, "test.rule")
	var p := await _giant(1)
	await step_ticks(2)
	assert_eq(FallRules.refusal(p.entity, s.entity, 3.0), "short", "a short fall")
	assert_eq(FallRules.refusal(p.entity, s.entity, 8.0), "", "a lethal one")
	assert_eq(FallRules.refusal(s.entity, p.entity, 80.0), "not_player", "only the player's throws")
