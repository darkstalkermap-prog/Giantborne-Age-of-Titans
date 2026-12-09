extends IntegrationSuite
## HUNT1 (docs/systems/HUNT1.md): the titan hunt's rewards and helps - every titan's trophy (granted at his kill, owed
## to an older save, "Equip now" wears it), the trophy wall's screen, the victory band's words, the "+1 Iron" pop,
## the weak point's one-verb prompt, the settings "What your giant eats" (sheep and food: a meal from a flock) and
## the older "Eat people" box's migration.

# (loaded where used: a preloaded UI script held by the suite outlives the run)
const TROPHY_PATH := "res://ui/screens/trophy_screen.gd"
const MOMENT_PATH := "res://ui/hud/hunt_moment.gd"
const PROMPT_PATH := "res://ui/hud/weak_point_prompt.gd"
const POP_PATH := "res://ui/hud/pickup_pop.gd"


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()


func after_each() -> void:
	GameSession.expansion = ExpansionState.defaults()
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_FOOD, false)
	await super()


func test_every_titan_has_a_trophy_given_once() -> void:
	var eq: Dictionary = GameSession.expansion.equipment
	for t: Dictionary in ExpansionState.roster():
		var tr := TitanTrophy.of(str(t.id))
		assert_false(tr.is_empty(), "%s: a trophy" % t.id)
		assert_true(str(tr.plain).length() > 0 and str(tr.plain).split(" ").size() <= 8, "%s: a short plain gift (%s)"
			% [t.id, tr.plain])
		assert_true(TitanTrophy.grant(eq, str(t.id)), "%s: given" % t.id)
		assert_false(TitanTrophy.grant(eq, str(t.id)), "%s: once" % t.id)
	var fresh: Dictionary = ExpansionState.defaults().equipment
	var owed := TitanTrophy.give_owed(fresh, {"boss.stoneback.defeated": true, "boss.stoneback.outcome": "slain"})
	assert_eq(owed, PackedStringArray(["titan.stoneback"]), "an older save is owed Stoneback's")
	assert_eq(TitanTrophy.give_owed(fresh, {"boss.stoneback.defeated": true}), PackedStringArray(), "and only once")


func test_equip_now_wears_the_trophy() -> void:
	var eq: Dictionary = GameSession.expansion.equipment
	var t := TitanTrophy.of("titan.stoneback")
	assert_eq(TitanTrophy.replaces(eq, "titan.stoneback"), "", "an empty slot: it replaces nothing")
	assert_true(TitanTrophy.equip(eq, "titan.stoneback"), "worn")
	assert_eq(str(eq.slots[str(t.slot)]), str(t.piece), "in its slot")
	assert_true(TitanTrophy.replaces(eq, "titan.bastion") != "", "the Bastion's (the same slot) would replace it")


func test_the_trophy_screen_lights_the_new_one() -> void:
	var trophy_gd: GDScript = load(TROPHY_PATH)
	WorldState.set_flag("boss.stoneback.defeated", true)
	WorldState.set_flag("boss.stoneback.outcome", "slain")
	TitanTrophy.grant(GameSession.expansion.equipment, "titan.stoneback")
	var s: UiScreen = trophy_gd.new()
	s.args = {"titan": "titan.stoneback"}
	add_child(s)
	await get_tree().process_frame
	assert_eq(s.portraits.size(), 10, "ten titans on the wall")
	assert_true(s.new_portrait != null, "the new one found")
	assert_true(s.new_portrait.reveal < 1.0, "it is still filling in")
	s.finish_reveal()
	assert_eq(s.new_portrait.reveal, 1.0, "then whole")
	assert_true(s.equip_button.visible and s.equip_button.text.contains("Equip"), "Equip now offered")
	assert_eq(trophy_gd.title_text("titan.stoneback"), "Stoneback slain!", "the title")
	s.equip_now()
	assert_true(s.equipped, "worn from the screen")
	s.queue_free()
	await get_tree().process_frame


func test_the_victory_band_and_the_pop_say_it_plainly() -> void:
	var moment_gd: GDScript = load(MOMENT_PATH)
	var pop_gd: GDScript = load(POP_PATH)
	var lines: PackedStringArray = moment_gd.banner_lines("titan.stoneback",
		{"boss.stoneback.defeated": true, "boss.stoneback.outcome": "slain"})
	assert_eq(lines[0], "STONEBACK SLAIN", "the band")
	assert_eq(lines[1], "1 of 10 titans slain  -  his trophy is yours", "its line")
	assert_eq(pop_gd.pop_text("item.iron_ingot", 1), "+1 Iron Ingot", "the pop")


func test_the_weak_point_prompt_is_one_verb() -> void:
	var prompt_gd: GDScript = load(PROMPT_PATH)
	assert_eq(prompt_gd.prompt_for("shin_l"), "Hit his knee!", "a shin: his knee")
	assert_eq(prompt_gd.prompt_for("knot"), "Hit the knot!", "the Rootwarden's knot")
	assert_eq(prompt_gd.prompt_for("nowhere"), "Hit him now!", "otherwise: now")
	assert_true(bool(Settings.DEFAULTS[prompt_gd.SETTING]), "titan hints on by default")
	assert_true(is_equal_approx(WeakPointGlow.size_for(40.0), 6.4), "the glow is sized to the titan")


func test_the_diet_setting_and_its_migration() -> void:
	assert_eq(str(Settings.DEFAULTS[NaturalAbilities.DIET_SETTING]), NaturalAbilities.DIET_FOOD, "sheep and food by default")
	assert_true(bool(Settings.DEFAULTS[CrushRules.GENTLE_SETTING]), "gentle with townsfolk by default")
	assert_eq(Settings.ENUMS[NaturalAbilities.DIET_SETTING], ["food", "people", "off"], "the three choices")
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_FOOD, false)
	assert_false(NaturalAbilities.eat_on(), "food: no eating people")
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_PEOPLE, false)
	assert_true(NaturalAbilities.eat_on(), "people: as before")


## A hurt giant at a flock: "Eat a sheep" is offered, E brings his hand to his mouth (the eat ability), a sheep is
## gone and a quarter of his health is back; at full health or with another diet nothing is offered.
func test_a_sheep_is_a_meal() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	var f := FoodSource.new()
	f.kind = FoodSource.KIND_FLOCK
	add_child(f)
	f.global_position = Vector3(0, 0, -4)
	await step_ticks(2)
	var pools := p.entity.combatant.pools
	assert_false(f.offered(p), "not offered at full health")
	pools.health = pools.health_max * 0.5
	assert_true(f.offered(p), "offered when hurt")
	assert_eq(f.prompt_text(p), "Eat a sheep", "its prompt")
	var before := pools.health
	assert_true(f.eat(p), "eaten")
	assert_true(pools.health - before >= pools.health_max * FoodSource.HEAL_FRACTION - 0.5, "a quarter back")
	assert_eq(f.left(), FoodSource.FLOCK_SIZE - 1, "one sheep gone")
	assert_eq(str(p.controller.action.id) if p.controller.action != null else "", NaturalAbilities.EAT_ID,
		"the hand to the mouth")
	await step_ticks(60)
	pools.health = pools.health_max * 0.5
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_OFF, false)
	assert_false(f.offered(p), "off: not offered")
	Settings.set_value(NaturalAbilities.DIET_SETTING, NaturalAbilities.DIET_PEOPLE, false)
	assert_false(f.offered(p), "people: not offered")
	f.queue_free()
	p.queue_free()
	await step_ticks(2)
