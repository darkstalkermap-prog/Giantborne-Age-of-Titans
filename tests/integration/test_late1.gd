extends IntegrationSuite
## LATE1 (docs/systems/LATE1.md): the late game's three owner decisions.
##   * A: one new move at stage 9 (Skyfall Leap) and one at stage 10 (Wrath of the Heavens) - in the library, learned
##     with the size, taking an outgrown move's key on a full hotbar (and only with the setting on), the leap landing
##     short of its target, the moves' spectacle drawn (the fissure, the bolts); the growth card's plain lines;
##   * C: every act-two titan pays titan iron, enough for the gods' weapon's top tier by the last titan; Last Hearth's
##     smith forge opens once the hold is found and steps aside once the Hearth's own forge is raised;
##   * E: the Castle in the Cloud is the giant's home - given at his first titan (or the climb), standing even after
##     the stalk is cut down, the trophy hall showing every earned trophy (an older save's too), wear / put back from
##     a plinth, rest at his hearth, home and back down, the pause menu's "Go home".

const TROPHY_PATH := "res://ui/screens/trophy_screen.gd"
const FULL_BAR := {"slot_1": "ability.earthquake", "slot_2": "ability.formation_sweep", "slot_3": "ability.stone_skin",
	"slot_4": "ability.rampart_grip", "slot_5": "ability.crag_hurl", "slot_6": "ability.runic_bolt",
	"slot_7": "ability.ancestral_mend", "slot_8": "ability.titan_roar"}

var _holder: Node3D = null


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()


func after_each() -> void:
	if _holder != null and is_instance_valid(_holder):
		_holder.queue_free()
	_holder = null
	GameSession.expansion = ExpansionState.defaults()
	Settings.values.erase(Progression.NEW_MOVES_SETTING)
	await super()


func _giant(stage: int, level: int) -> GiantPlayer:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	await step_ticks(1)
	assert_true(bool(p.growth.debug_set_stage(stage).ok), "stage %d" % stage)
	p.progression.gated = true
	p.progression.level = level
	p.controller.level = level
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	await step_ticks(2)
	return p


func _full_bar(p: GiantPlayer) -> void:
	for k: String in FULL_BAR:
		if not p.known_abilities.has(str(FULL_BAR[k])):
			p.known_abilities.append(str(FULL_BAR[k]))
		p.ensure_action(str(FULL_BAR[k]))
		p.set_loadout_slot(k, str(FULL_BAR[k]))


# --------------------------------------------------------------------------- A: the new moves

func test_the_new_moves_are_stage_moves_in_the_library() -> void:
	var lib := Progression.library()
	for id: String in ["ability.skyfall_leap", "ability.heavens_wrath"]:
		assert_true(lib.has(id), "%s in the library" % id)
		assert_true(Progression.is_stage_move(id), "%s is a stage move" % id)
		var def := GameData.get_action(id)
		assert_true(def != null and def.unlock_level <= 20, "%s within the level cap" % id)
		assert_true(SkillPictureAtlas.INDEX.has(id.trim_prefix("ability.")), "%s has a picture" % id)
		assert_false(IconBook.ABILITIES.get(id, []).is_empty(), "%s has an icon" % id)
	assert_eq(GameData.get_action("ability.skyfall_leap").unlock_stage, 9, "the leap at stage 9")
	assert_eq(GameData.get_action("ability.heavens_wrath").unlock_stage, 10, "the wrath at stage 10")
	assert_eq(GiantMoveFx.fx_of("ability.skyfall_leap"), "fissure", "the leap splits the ground")
	assert_eq(GiantMoveFx.fx_of("ability.heavens_wrath"), "sky_bolts", "the wrath calls the sky's bolts")
	assert_eq(Progression.outgrown_slot(FULL_BAR), "slot_6", "a full bar: Runic Bolt gives way first")
	var free := FULL_BAR.duplicate()
	free["slot_4"] = ""
	assert_eq(Progression.outgrown_slot(free), "", "a free key: nothing gives way")


func test_a_stage_move_takes_an_outgrown_key_on_a_full_bar() -> void:
	var p := await _giant(9, 16)
	_full_bar(p)
	p.known_abilities.erase("ability.skyfall_leap")
	var learned: Array = p.progression.catch_up_abilities()
	assert_true(learned.has("ability.skyfall_leap"), "Skyfall Leap learned at stage 9, level 16 (%s)" % [learned])
	assert_eq(str(p.controller.loadout.get("slot_6", "")), "ability.skyfall_leap", "on Runic Bolt's key")
	assert_true(p.known_abilities.has("ability.runic_bolt"), "Runic Bolt is still known")
	var gave := ""
	for e: Dictionary in p.progression.learned:
		if str(e.id) == "ability.skyfall_leap":
			gave = str(e.get("gave_way", ""))
	assert_eq(gave, "ability.runic_bolt", "the learning says which move gave way")


func test_with_the_setting_off_a_new_move_waits_in_the_giant_screen() -> void:
	Settings.values[Progression.NEW_MOVES_SETTING] = false
	var p := await _giant(10, 18)
	_full_bar(p)
	p.known_abilities.erase("ability.heavens_wrath")
	p.known_abilities.erase("ability.skyfall_leap")
	p.progression.catch_up_abilities()
	assert_true(p.known_abilities.has("ability.heavens_wrath"), "Wrath of the Heavens learned at stage 10, level 18")
	assert_true(p.known_abilities.has("ability.skyfall_leap"), "and Skyfall Leap")
	# (an evolution still takes its base's key - Earthquake's grown form - as it always has)
	for k: String in FULL_BAR:
		assert_false(str(p.controller.loadout.get(k, "")) in ["ability.heavens_wrath", "ability.skyfall_leap"],
			"%s: no new move pushed onto it" % k)
	assert_eq(str(p.controller.loadout.get("slot_6", "")), "ability.runic_bolt", "Runic Bolt keeps its key")


func test_skyfall_leap_lands_short_of_its_target() -> void:
	var p := await _giant(9, 16)
	var foe := spawn_soldier(Vector3(45, 0.05, 0))
	await step_ticks(3)
	p.lock.target_id = foe.entity.entity_id
	var v: Dictionary = GameData.get_action("ability.skyfall_leap").param("vault")
	var plan: Dictionary = p.motor.plan_leap(v)
	assert_true(bool(plan.ok), "the leap plans (%s)" % plan)
	var land: Vector3 = plan.land
	var gap := Vector2(land.x - foe.global_position.x, land.z - foe.global_position.z).length()
	assert_true(land.x > 15.0, "it lands toward him (%.1f m)" % land.x)
	assert_true(gap >= PlayerMotor.LEAP_GAP_M, "short of him, not on him (%.1f m)" % gap)
	assert_true(absf(wrapf(p.facing_yaw - atan2(-1.0, 0.0), -PI, PI)) < 0.05, "turned to face him")
	p.lock.target_id = ""


func test_the_leap_and_the_wrath_are_seen() -> void:
	var p := await _giant(10, 18)
	assert_true(p.move_fx != null, "the giant carries his moves' spectacle")
	Events.area_pulse.emit(Sim.tick, p.entity.entity_id, "ability.skyfall_leap", p.global_position, 20.0)
	assert_eq(p.move_fx.fissures_drawn, 1, "the leap's landing splits the ground")
	Events.area_pulse.emit(Sim.tick, "someone_else", "ability.skyfall_leap", p.global_position, 20.0)
	assert_eq(p.move_fx.fissures_drawn, 1, "not another's")
	if not p.known_abilities.has("ability.heavens_wrath"):
		p.progression.learn_ability("ability.heavens_wrath", "test")
	var foes: Array = []
	for i in 3:
		foes.append(spawn_soldier(Vector3(-20.0 + 20.0 * i, 0.05, -25.0), 0.0, "late1_soldier_%d" % i))
	await step_ticks(3)
	p.entity.combatant.pools.essence = p.entity.combatant.pools.essence_max
	p.controller.force_action(GameData.get_action("ability.heavens_wrath"))
	await step_ticks(150)
	var hit := 0
	for f: Variant in foes:
		if hits.any(func(r: HitResult) -> bool: return r.event.target_id == (f as SoldierEnemy).entity.entity_id \
				and r.event.action_id == "ability.heavens_wrath"):
			hit += 1
	assert_eq(hit, 3, "the wrath strikes every foe in reach")
	assert_true(p.move_fx.bolts_drawn >= 3 + GiantMoveFx.SPARE_BOLTS, "a bolt for each, and the sky's own (%d)"
		% p.move_fx.bolts_drawn)


func test_the_growth_card_says_what_got_better() -> void:
	var lines := GrowGuide.card_lines(8, 9)
	var text := " | ".join(lines)
	assert_true(lines[0].begins_with("Taller: ") and lines[0].contains(" ft -> ") and lines[0].ends_with(" ft"), lines[0])
	assert_true(text.contains("More health: +"), "health (%s)" % text)
	assert_true(text.contains("New move: Skyfall Leap"), "the new move (%s)" % text)
	assert_true(text.contains("You can now climb the highest passes"), "what it opens (%s)" % text)
	assert_true(" ".join(GrowGuide.card_lines(9, 10)).contains("Wrath of the Heavens"), "stage 10's move")
	assert_true(" ".join(GrowGuide.card_lines(6, 7)).contains("You can now enter"), "stage 7: you can now enter ...")
	for s in range(2, 11):
		for l: String in GrowGuide.card_lines(s - 1, s):
			assert_false(l.contains("stage"), "plain words, no stage numbers (%s)" % l)


# --------------------------------------------------------------------------- C: titan iron and the hold's forge

func test_every_act_two_titan_pays_titan_iron_for_the_top_tier() -> void:
	var iron := 0
	var titan_iron := 0
	for t: Dictionary in ExpansionState.roster():
		if int(t.get("act", 1)) != 2 or str(t.id) == "titan.worldbreaker":
			continue
		var table := GameData.get_record(str(GameData.get_record(str(t.enemy)).get("loot_table", "")))
		var got := 0
		for g: Dictionary in table.get("guaranteed", []):
			if str(g.item) == "item.titan_iron":
				got += int(g.count)
			elif str(g.item) == "item.iron_ingot":
				iron += int(g.count)
		assert_true(got >= 1 and got <= 2, "%s pays 1-2 titan iron (%d)" % [t.id, got])
		titan_iron += got
	var need_titan := 0
	var need_iron := 0
	for tier in range(3, GodWeapons.MAX_TIER + 1):
		for c: Dictionary in GodWeapons.cost_of(tier):
			if str(c.item) == "item.titan_iron":
				need_titan += int(c.count)
			elif str(c.item) == "item.iron_ingot":
				need_iron += int(c.count)
	assert_true(titan_iron >= need_titan, "the titans before the last pay %d titan iron, +3..+5 need %d" % [titan_iron, need_titan])
	assert_true(iron >= need_iron, "and %d iron, +3..+5 need %d" % [iron, need_iron])


func test_the_hold_forge_opens_once_last_hearth_is_found() -> void:
	var f := HoldForge.new()
	world.add_child(f)
	await step_ticks(1)
	assert_false(f.is_open(), "not before the hold is found")
	WorldState.set_flag(HoldForge.OPEN_FLAG, true)
	assert_true(f.is_open(), "open once Last Hearth is found")
	assert_eq(f.tier, "titan", "a titan forge")
	assert_true(Array(f.works).has("frost_ice") and Array(f.works).has("hollow_gilt"), "it works the act-two titans' parts")
	WorldState.set_flag(HoldForge.RAISED_FLAG, true)
	assert_false(f.is_open(), "the Hearth's own forge raised: the smith moves there")
	f.queue_free()


# --------------------------------------------------------------------------- E: the giant's home

func _site() -> HomeSite:
	_holder = Node3D.new()
	world.add_child(_holder)
	var b := BeanstalkSite.new()
	_holder.add_child(b)
	b.refresh(false)
	var h := HomeSite.new()
	_holder.add_child(h)
	return h


func _slay(titan_flag: String) -> void:
	WorldState.set_flag(titan_flag, true)


func test_the_home_is_given_at_the_first_titan() -> void:
	assert_false(GiantHome.earned(WorldState.flags), "nothing yet")
	assert_false(GiantHome.give_if_earned(true), "not given")
	_slay("boss.stoneback.defeated")
	assert_true(GiantHome.earned(WorldState.flags), "a titan slain")
	assert_true(GiantHome.give_if_earned(true), "given")
	assert_true(GiantHome.given(WorldState.flags), "and saved in the flags")
	assert_false(GiantHome.give_if_earned(true), "once")
	WorldState.clear()
	WorldState.set_flag(JackStory.CASTLE_REACHED, true)
	assert_true(GiantHome.earned(WorldState.flags), "or the beanstalk climbed")
	assert_eq(GiantHome.plaque_name("The Frostbound Titan"), "Frostbound", "short plaques")
	assert_eq(GiantHome.plaque_name("Orrik the Fetterer"), "Orrik", "short plaques")


func test_the_castle_stays_as_his_home_when_the_stalk_is_cut() -> void:
	WorldState.set_flag(JackStory.ENDING, JackStory.ENDING_FELLED)
	var h := _site()
	await step_ticks(2)
	var b := _holder.get_node("BeanstalkSite") as BeanstalkSite
	assert_true(b.castle == null, "no home yet: the stalk cut, no castle")
	_slay("boss.stoneback.defeated")
	h.tick()
	assert_true(GiantHome.given(WorldState.flags), "the first titan: the home is given")
	assert_true(b.castle != null, "the castle stands on its cloud though the stalk is down")
	b.refresh(false)
	assert_true(b.castle != null, "and stays")
	assert_true(h.hall != null, "with the trophy hall in it")


func test_the_hall_fills_from_an_older_saves_trophies() -> void:
	# an older save: two titans down, their trophies owed, no home yet
	_slay("boss.stoneback.defeated")
	_slay("boss.frostbound.defeated")
	var eq: Dictionary = GameSession.expansion.equipment
	TitanTrophy.give_owed(eq, WorldState.flags)
	var h := _site()
	await step_ticks(2)
	assert_true(GiantHome.given(WorldState.flags), "given on its first load")
	assert_eq(h.hall.plinths.size(), 10, "ten plinths")
	assert_eq(h.hall.shown_count(), 2, "both trophies on their plinths")
	var rows := GiantHome.hall(WorldState.flags, eq)
	assert_eq(str(rows[0].name), "Stoneback", "the first plaque")
	assert_true(bool(rows[0].shown) and bool(rows[4].shown), "Stoneback's and the Frostbound's shown")
	assert_false(bool(rows[1].slain), "the Ogre King still to hunt")
	assert_eq((h.hall.plinths[1].plaque as Label3D).text, "?", "his plinth waits with a ?")
	assert_eq((h.hall.plinths[0].plaque as Label3D).text, "STONEBACK", "Stoneback's plaque")
	# worn: off its plinth, and the plaque says so
	assert_true(TitanTrophy.equip(eq, "titan.stoneback"), "worn")
	h.tick()
	# (HOME3: the relic leaves the plinth's foot; the head stays)
	assert_eq(h.hall.relic_count(), 1, "worn: off its plinth")
	assert_eq(h.hall.shown_count(), 2, "both heads still mounted")
	# (HOME2: the plaque keeps his name; the line under it says the trophy is on him)
	assert_eq((h.hall.plinths[0].sub as Label3D).text, HomeHall.WORN, "and the plaque says so")
	assert_true(GiantHome.put_back(eq, "titan.stoneback"), "put back")
	h.tick()
	assert_eq(h.hall.relic_count(), 2, "back on its plinth")


func test_a_plinth_opens_the_trophy_screen_to_wear_or_put_back() -> void:
	_slay("boss.stoneback.defeated")
	var eq: Dictionary = GameSession.expansion.equipment
	TitanTrophy.grant(eq, "titan.stoneback")
	var trophy_gd: GDScript = load(TROPHY_PATH)
	var s: UiScreen = trophy_gd.new()
	s.args = {"titan": "titan.stoneback", "hall": true}
	add_child(s)
	await get_tree().process_frame
	assert_eq(trophy_gd.hall_title("titan.stoneback"), "Stoneback's trophy", "the hall's title")
	assert_true(s.new_portrait == null, "no reveal in the hall")
	assert_true(s.equip_button.visible and s.equip_button.text == "Wear it", "Wear it")
	assert_false(s.put_back_button.visible, "nothing to put back")
	s.equip_now()
	assert_true(GiantHome.is_worn(eq, "titan.stoneback"), "worn")
	s.queue_free()
	await get_tree().process_frame
	s = trophy_gd.new()
	s.args = {"titan": "titan.stoneback", "hall": true}
	add_child(s)
	await get_tree().process_frame
	assert_false(s.equip_button.visible, "worn: no Wear it")
	assert_true(s.put_back_button.visible, "Put it back")
	s.put_back_now()
	assert_false(GiantHome.is_worn(eq, "titan.stoneback"), "back on its plinth")
	s.queue_free()
	await get_tree().process_frame


func test_he_goes_home_rests_and_goes_back_down() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	var h := _site()
	await step_ticks(2)
	assert_eq(h.blocked_reason(p), GiantHome.NO_HOME, "no home yet")
	_slay("boss.stoneback.defeated")
	h.tick()
	assert_eq(h.blocked_reason(p), "", "a home: he can go")
	var from := p.global_position
	assert_eq(h.go_home(p), "", "home")
	assert_true(h.at_home(p), "he stands in his castle")
	assert_true(p.global_position.y > JackPlaces.castle_floor_y() - 1.0, "above the clouds")
	assert_eq(h.menu_label(), HomeSite.DOWN_PROMPT, "the menu offers the way back down")
	var hearth := h.spots["home.hearth"] as JackSpot
	assert_true(hearth.offered(p), "his hearth offers rest")
	p.entity.combatant.pools.health = p.entity.combatant.pools.health_max * 0.5
	var r := h.rest_at_home(p)
	assert_true(bool(r.ok), "rested")
	assert_near(p.entity.combatant.pools.health, p.entity.combatant.pools.health_max, 0.01, "healed")
	assert_true((h.spots["home.way_down"] as JackSpot).offered(p), "the ring of light offers the way down")
	assert_true((h.spots["home.plinth_0"] as JackSpot).offered(p), "Stoneback's plinth offers his trophy")
	assert_false((h.spots["home.plinth_1"] as JackSpot).offered(p), "the Ogre King's does not")
	assert_eq(h.go_down(p), "", "back down")
	assert_false(h.at_home(p), "down")
	assert_true(p.global_position.distance_to(from) < 1.0, "where he was (%s)" % p.global_position)


func test_the_pause_menu_offers_go_home_once_given() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	var h := _site()
	await step_ticks(2)
	var menu := PauseMenu.new()
	add_child(menu)
	await get_tree().process_frame
	menu.refresh_items()
	assert_false(Array(menu.item_labels()).has("Go home"), "no home: no item")
	_slay("boss.stoneback.defeated")
	h.tick()
	menu.refresh_items()
	assert_true(Array(menu.item_labels()).has("Go home"), "Go home once the home is given")
	menu.queue_free()
	await get_tree().process_frame
