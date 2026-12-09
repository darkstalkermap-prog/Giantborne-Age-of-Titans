extends IntegrationSuite
## GROW1 (docs/systems/GROW1.md): growing and gearing up without bookkeeping.
##   * the gods' gift: three weapons offered once (GiftScreen); the one taken is held, owned in place of the starter club,
##     fits at every stage, and a town forge raises it +1..+5 (Forge.upgrade -> GodWeapons.apply_upgrade) for the
##     costs of GodWeapons.TIERS; the forges outside towns are retired;
##   * level-up cards: the waiting choices come from the unspent points (LevelCards.pending), two plain cards each,
##     taking one spends its points (and learns its talent); "automatic" takes them all; the LevelUpScreen;
##   * growth: plain blocker lines and what a new size opens (GrowGuide); the shrine's buttons are Rest, Grow, Look;
##   * the Giant screen's reward button while choices wait.

const FORGE := "res://scenes/world/forge.tscn"
const SHRINE := "res://scenes/world/shrine.tscn"

var stack: ScreenStack


func after_each() -> void:
	if stack != null and is_instance_valid(stack):
		stack.close_all()
	get_tree().paused = false
	Settings.values.erase(LevelCards.SETTING)
	await super()


func _grounded_player(pos := Vector3(0, 0.05, 0)) -> GiantPlayer:
	var p := spawn_player(pos)
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 30)
	await step_ticks(1)
	return p


func _stack() -> ScreenStack:
	var layer := CanvasLayer.new()
	world.add_child(layer)
	stack = ScreenStack.new()
	layer.add_child(stack)
	return stack


func _forge(pos: Vector3, world_id := "test.town_forge") -> Forge:
	var f := (load(FORGE) as PackedScene).instantiate() as Forge
	f.world_id = world_id
	f.position = pos
	f.rotation.y = PI
	world.add_child(f)
	return f


# --------------------------------------------------------------------------- the gods' weapons

func test_the_gift_gives_one_weapon_that_fits_every_stage() -> void:
	var p := await _grounded_player()
	assert_true(GodWeapons.gift_pending(), "no gift taken yet")
	assert_eq(GodWeapons.cards().size(), 3, "three weapons offered")
	var names: Array = GodWeapons.cards().map(func(c: Dictionary) -> String: return str(c.name))
	assert_eq(names, ["Club", "Blade", "Hammer"], "a club, a blade and a hammer")
	for c: Dictionary in GodWeapons.cards():
		assert_true(str(c.line) != "" and str(c.line).length() <= 32, "one short line: %s" % c.line)
	_stack()
	await get_tree().process_frame
	var gift := stack.open("gift", {"player": p}) as GiftScreen
	assert_true(gift != null, "the gift screen opens")
	if gift == null:
		return
	assert_eq(gift.cards().size(), 3, "three big cards")
	gift.cancel()
	assert_true(stack.is_open("gift"), "Esc does not skip the gift")
	gift.choose(2)
	await get_tree().process_frame
	assert_false(stack.is_open("gift"), "a choice closes it")
	assert_eq(GodWeapons.chosen(), "weapon.gods_hammer", "the hammer was chosen")
	assert_false(GodWeapons.gift_pending(), "the gift is taken")
	assert_eq(p.equipment.weapon_id(), "weapon.gods_hammer", "and held")
	assert_false(p.equipment.owns(GodWeapons.STARTER), "the starter club leaves the bag")
	for stage in [3, 6, 8]:
		assert_true(p.growth.debug_set_stage(stage).ok, "grown to stage %d" % stage)
		assert_false(p.equipment.is_too_small(), "the gods' weapon fits at stage %d" % stage)


func test_a_town_forge_upgrades_the_gods_weapon_to_plus_five() -> void:
	var p := await _grounded_player()
	GodWeapons.choose(p, "weapon.gods_club")
	var f := _forge(Vector3(10, 0, 0))
	await step_ticks(2)
	var base := float(GameData.get_record("weapon.gods_club").get("damage_multiplier", 1.0))
	var o := f.can_upgrade(p)
	assert_true(bool(o.get("god", false)), "the offer is the gods' weapon's")
	assert_eq(str(o.reason), "missing_items", "not without iron and wood")
	assert_eq(GodWeapons.cost_words(GodWeapons.cost_of(1)), "2 iron, 2 wood", "the button's words")
	for t in range(1, GodWeapons.MAX_TIER + 1):
		for c: Dictionary in GodWeapons.cost_of(t):
			WorldState.add_item(str(c.item), int(c.count), "test")
		var r := f.upgrade(p)
		assert_true(r.ok, "upgrade to +%d (%s)" % [t, r.get("message", "")])
		assert_eq(GodWeapons.tier(), t, "tier %d" % t)
		assert_eq(p.equipment.weapon_id(), "weapon.gods_club", "the same weapon")
		assert_true(p.equipment.weapon_name().ends_with("+%d" % t), "named +%d (%s)" % [t, p.equipment.weapon_name()])
	assert_near(GodWeapons.tiered(GameData.get_record("weapon.gods_club")).damage_multiplier, base * 1.8, 1e-6,
		"+5 hits 1.8 times as hard")
	var more := f.can_upgrade(p)
	assert_false(more.ok, "no +6")
	assert_true(ForgeScreen.info_text_for(more).contains("as strong as a forge can make it"), "and it says so")
	for id: String in Forge.RETIRED:
		assert_true(Forge.is_retired(id), "%s is retired (only town forges)" % id)
	assert_false(Forge.is_retired("test.town_forge"), "a town forge is not")


func test_the_forge_screen_opens_on_the_weapon_with_one_upgrade_button() -> void:
	var p := await _grounded_player()
	GodWeapons.choose(p, "weapon.gods_blade")
	var f := _forge(Vector3(0, 0, -5))
	_stack()
	await step_ticks(2)
	var screen := stack.open("forge", {"forge": f, "player": p}) as ForgeScreen
	assert_eq(screen.current_tab(), "Weapon", "it opens on the Weapon tab")
	screen.select(0)
	assert_eq(screen.reforge_button.text, "Upgrade (needs 2 iron, 2 wood)", "one button, with its cost")
	assert_true(screen.reforge_button.disabled, "disabled without them")
	WorldState.add_item("item.iron_ingot", 2, "test")
	WorldState.add_item("item.wood_scrap", 2, "test")
	screen.refresh()
	screen.select(0)
	assert_false(screen.reforge_button.disabled, "enabled with them")
	assert_true(screen.press_reforge().ok, "Upgrade")
	assert_eq(GodWeapons.tier(), 1, "+1")


# --------------------------------------------------------------------------- level-up cards

func test_level_up_cards_spend_the_points_in_plain_choices() -> void:
	var p := await _grounded_player()
	var prog: PlayerProgression = p.progression
	prog.unspent_attribute_points = 7
	assert_eq(LevelCards.pending(prog), 2, "7 points: two choices")
	var cards := LevelCards.offer(prog)
	assert_eq(cards.size(), 2, "two cards")
	for c: Dictionary in cards:
		assert_true(str(c.title) != "" and not str(c.title).contains("+"), "a plain title: %s" % c.title)
	var attr: Dictionary = cards.filter(func(c: Dictionary) -> bool: return str(c.kind) == "attribute")[0]
	var before := int(prog.attributes().get(str(attr.attribute), 0))
	assert_true(LevelCards.take(prog, attr).ok, "take %s" % attr.title)
	assert_eq(int(prog.attributes().get(str(attr.attribute), 0)), before + 3, "three points in it")
	assert_eq(prog.unspent_attribute_points, 4, "four left")
	assert_eq(LevelCards.points_now(prog), 4, "the last choice spends every point left")
	_stack()
	await get_tree().process_frame
	var screen := stack.open("level_up", {"player": p}) as LevelUpScreen
	assert_true(screen != null and screen.cards().size() == 2, "the level-up screen: two cards")
	if screen != null:
		screen.take(0)
		await get_tree().process_frame
	assert_eq(prog.unspent_attribute_points, 0, "every point spent")
	Settings.values[LevelCards.SETTING] = "automatic"
	prog.unspent_attribute_points = 9
	LevelCards.auto_take(prog)
	assert_eq(prog.unspent_attribute_points, 0, "automatic: spent for him")


func test_the_giant_screen_shows_the_reward_button_while_choices_wait() -> void:
	var p := await _grounded_player()
	p.progression.unspent_attribute_points = 3
	_stack()
	await get_tree().process_frame
	var ps := stack.open("player", {"player": p}) as PlayerScreen
	assert_eq(Array(ps.tab_names()), ["Bag", "Skills", "Titans", "Map"], "four tabs")
	assert_true(ps.reward_button.visible, "Choose your reward shows")
	var cards := ps.open_rewards() as LevelUpScreen
	assert_true(cards != null, "it opens the cards")
	if cards != null:
		cards.take(0)
		await get_tree().process_frame
	assert_false(ps.reward_button.visible, "and goes once nothing waits")


# --------------------------------------------------------------------------- growth

func test_growth_words_are_plain() -> void:
	assert_eq(GrowGuide.blocker_line({"reason": "combat"}), "Finish the fight first", "a fight")
	assert_true(" ".join(GrowGuide.news_lines(3, 4)).contains("Wend"), "stage 4 wades the Wend")
	assert_true(" ".join(GrowGuide.news_lines(3, 4)).contains("gates"), "and breaks gates")
	for s in range(2, 11):
		assert_false(GrowGuide.news_lines(s - 1, s).is_empty(), "stage %d says what it opens" % s)


func test_the_shrine_is_rest_grow_look() -> void:
	var s: Shrine = (load(SHRINE) as PackedScene).instantiate()
	s.world_id = "test.grow1_shrine"
	s.shrine_id = "shrine.sandbox"
	s.position = Vector3(0, 0, -8)
	world.add_child(s)
	var p := await _grounded_player()
	_stack()
	await get_tree().process_frame
	var screen := stack.open("shrine", {"shrine": s, "player": p}) as ShrineScreen
	var shown: Array = screen.tab_buttons().filter(func(b: Button) -> bool: return b.visible) \
		.map(func(b: Button) -> String: return b.text.trim_suffix(" (new)"))
	assert_eq(shown, ["Rest", "Grow", "Look"], "Rest, Grow, Look")
	screen.show_tab(1)
	var g := screen.tab("Grow")
	assert_false(g.find_children("*", "Label", true, false).any(
		func(l: Label) -> bool: return l.text.begins_with("[ ]") or l.text.begins_with("[x]")), "no checklist")
