extends IntegrationSuite
## MID1 (docs/systems/MID1.md): the middle and late game read by a new player - the titan hunt leads the journal's
## Main group with its titans as steps, a quest's hint is not a lock, the Titans page says which titan to hunt now and
## why the others wait, the hunt keeps its titan on a winding road, the pause card says how far the goal is, the map
## opens near the giant late in the game, plain words (no stage numbers, notes, "essence" or "fury") for moves and
## stats, one name a size, a forge label that fits, the gods' weapon's "you can make it stronger" once a tier, and an
## older save's moves caught up.

const WORLD := "level.world"


func before_each() -> void:
	await super()
	GameSession.expansion = ExpansionState.defaults()
	TitanHunt.sticky_id = ""


func after_each() -> void:
	GameSession.expansion = ExpansionState.defaults()
	TitanHunt.sticky_id = ""
	await super()


func _ctx(stage: int, pos := Vector3(0, 0, -1000), flags := {}) -> Dictionary:
	return {"flags": flags, "stage": stage, "level": WORLD, "pos": pos}


func _lair(id: String) -> Vector3:
	return TitanHunt.lair(CraftGuide.titan(id)).at


# --------------------------------------------------------------------------- the journal

func test_the_hunt_is_main_and_lists_its_titans() -> void:
	assert_eq(JournalScreen.group_of(TitanHunt.ID), "main", "the hunt is in the Main group (it leads the tracker)")
	assert_eq(JournalScreen.group_of("quest.woodcutters"), "side", "a side quest stays a side quest")
	var o := {"text": "Hunt the Frostbound on the Rimeglass"}
	var card := {"id": TitanHunt.ID, "steps": [], "more": 0, "reward": ""}
	WorldState.set_flag("boss.stoneback.defeated", true)
	WorldState.set_flag("boss.stoneback.outcome", "slain")
	JournalScreen._hunt_card(card, o)
	var steps: Array = card.steps
	assert_eq(str(steps[0].text), "Stoneback slain", "a titan slain is a ticked step by name")
	assert_eq(str(steps[0].state), "done", "ticked")
	assert_eq(str(steps[steps.size() - 1].text), "Hunt the Frostbound on the Rimeglass", "the hunted one is the step now")
	assert_eq(int(card.more), TitanHunt.total() - 2, "the titans still to come (all but the slain one and the hunted one)")
	assert_eq(str(card.reward), JournalScreen.HUNT_REWARD, "what each titan gives")


# --------------------------------------------------------------------------- the Titans page

func test_each_titan_card_says_what_the_hunt_says_of_him() -> void:
	var flags := {"act.two.begun": true}
	var pos := _lair("titan.frostbound") + Vector3(30, 0, 0)
	var ctx := _ctx(7, pos, flags)
	var target := str(TitanHunt.target(ctx).get("id", ""))
	assert_eq(target, "titan.frostbound", "at the Rimeglass the Frostbound is hunted")
	assert_eq(InfoPages.hunt_word("titan.frostbound", ctx, target), InfoPages.HUNT_NOW, "Hunt him now!")
	assert_eq(InfoPages.hunt_word("titan.stormcaller", ctx, target), InfoPages.HUNT_CAN, "another he can hunt")
	assert_eq(InfoPages.hunt_word("titan.cinder", ctx, target), InfoPages.HUNT_GROW, "the Cinder wants a bigger giant")
	assert_eq(InfoPages.hunt_word("titan.worldbreaker", ctx, target), InfoPages.HUNT_GROW, "so does the Worldbreaker")
	assert_true(InfoPages.hunt_detail("titan.frostbound", ctx, target).contains("pick him to see where"),
		"the words under the wall say how to see where")
	var early := _ctx(7, pos, {})
	assert_eq(InfoPages.hunt_word("titan.frostbound", early, ""), InfoPages.HUNT_LATER, "before act two: later")
	var six := _ctx(6, pos, flags)
	assert_eq(InfoPages.hunt_word("titan.frostbound", six, ""), InfoPages.HUNT_GROW,
		"his lair needs a colossus: grow first, not 'later'")
	flags["boss.frostbound.defeated"] = true
	flags["boss.frostbound.outcome"] = "slain"
	assert_eq(InfoPages.hunt_word("titan.frostbound", _ctx(7, pos, flags), ""), "", "a slain titan keeps \"Slain\"")
	var valley := {"flags": {}, "stage": 7, "level": "level.valley", "pos": pos}
	assert_eq(InfoPages.hunt_word("titan.stormcaller", valley, ""), "", "off the hunt's level: the seen words")


# --------------------------------------------------------------------------- the hunt keeps its titan

func test_the_hunt_keeps_its_titan_unless_another_is_much_nearer() -> void:
	var flags := {"act.two.begun": true}
	var frost := _lair("titan.frostbound")
	var cinder := _lair("titan.cinder")
	var mid := (frost + cinder) * 0.5
	var near_cinder := mid + (cinder - mid).normalized() * 40.0
	var ctx := _ctx(8, near_cinder, flags)
	assert_eq(str(TitanHunt.target(ctx).id), "titan.cinder", "the nearest first")
	ctx["prefer"] = "titan.frostbound"
	assert_eq(str(TitanHunt.target(ctx).id), "titan.frostbound", "the titan hunted until now is kept a little farther")
	ctx["pos"] = cinder + (cinder - frost).normalized() * 10.0
	assert_eq(str(TitanHunt.target(ctx).id), "titan.cinder", "but not when another is far nearer")
	ctx["prefer"] = "titan.hollow"
	ctx["pos"] = near_cinder
	assert_eq(str(TitanHunt.target(ctx).id), "titan.cinder", "a preferred titan he cannot hunt is ignored")


# --------------------------------------------------------------------------- words

func test_player_words_have_no_stage_numbers_notes_or_old_pool_names() -> void:
	assert_eq(TextUtil.player_words("Stamp the ground within 3 m (4 / 5 / 6.5 / 8 / 9.5 m at stages 2-6)"),
		"Stamp the ground within 3 m", "the stage table in brackets goes")
	assert_eq(TextUtil.player_words("Crushing Grip grown with you (P32, plan M6-M9 section 5.12; evolves at stage 6 into its slot): seize"),
		"Crushing Grip grown with you: seize", "a development note goes")
	assert_eq(TextUtil.player_words("Spend 100 fury: +25% damage"), "Spend 100 rage: +25% damage", "rage, as the HUD says")
	assert_eq(TextUtil.player_words("costs essence"), "costs magic", "magic, as the HUD says")
	assert_eq(TextUtil.player_words("A bolt (Intellect) that flies 25 m"), "A bolt (Intellect) that flies 25 m",
		"other brackets stay")
	for id: String in GameData.get_record("progression.default").get("ability_library", []):
		var words := CharacterScreen.material_text(GameData.get_record(id))
		for bad: String in ["stage ", "stages ", "P3", "plan ", "docs/", " fury", " essence"]:
			assert_false(words.contains(bad), "%s reads plainly (%s): %s" % [id, bad, words])
	assert_eq(Talents.modifier_lines({"fury_on_kill_add": 6}), PackedStringArray(["Rage per kill +6"]), "talent words")


func test_every_size_has_its_own_name() -> void:
	var seen := {}
	for n in range(1, 11):
		var name := PlayerGrowth.size_name(n)
		assert_false(seen.has(name), "stage %d's name \"%s\" is not another size's (%s)" % [n, name, seen.get(name, "")])
		seen[name] = n
	assert_eq(PlayerGrowth.size_name(10), "Titan", "the last size is the Titan")


func test_a_forge_that_works_many_things_says_so_briefly() -> void:
	var f := Forge.new()
	f.set("works", PackedStringArray(["titan_stone", "ogre_trophy", "warden_wood", "warden_stone", "frost_ice"]))
	var line := HudPlaceMarker.forge_state(f)
	assert_true(line.ends_with("works every titan's remains"), "a short label (%s)" % line)
	assert_true(line.length() < 70, "it fits beside the anvil")
	f.free()


# --------------------------------------------------------------------------- the pause card and the map

func test_the_goal_says_how_far_and_which_way() -> void:
	assert_eq(NextGoal.where(Vector3.ZERO, Vector3(380, 0, 0)), "380 m east", "the words")
	assert_eq(NextGoal.goal_where(Vector3.INF), "", "nowhere known: nothing")


func test_the_map_opens_near_the_giant_and_his_goal_late_in_the_game() -> void:
	var fit := Rect2(Vector2(-1000, -1700), Vector2(2000, 2700))
	var v := MapScreen.near_view(fit, [Vector2(-78, -1460), Vector2(-700, -1460), Vector2.INF])
	assert_eq(int(v.get("zoom", 0)), 1, "the next zoom")
	assert_true((v.center as Vector2).is_equal_approx(Vector2(-389, -1460)), "between him and his goal")
	assert_true(MapScreen.near_view(fit, [Vector2(-900, -1600), Vector2(900, 900)]).is_empty(), "too far apart: all")
	assert_true(MapScreen.near_view(fit, [Vector2(0, 0)]).is_empty(), "no goal: all")


# --------------------------------------------------------------------------- the gods' weapon

func test_the_weapon_says_once_a_tier_when_the_bag_holds_its_upgrade() -> void:
	WorldState.set_flag(GodWeapons.FLAG_WEAPON, "weapon.gods_club")
	WorldState.set_flag(GodWeapons.FLAG_TIER, 0)
	assert_false(GodWeapons.upgrade_ready(), "an empty bag")
	assert_eq(GodWeapons.ready_notice(), "", "nothing to say")
	WorldState.add_item("item.iron_ingot", 2)
	WorldState.add_item("item.wood_scrap", 2)
	assert_true(GodWeapons.upgrade_ready(), "+1's cost in the bag")
	var line := GodWeapons.ready_notice()
	assert_true(line.contains("stronger") and line.contains("town forge"), "said: %s" % line)
	assert_eq(GodWeapons.ready_notice(), "", "once a tier")
	WorldState.set_flag(GodWeapons.FLAG_TIER, 1)
	WorldState.add_item("item.iron_ingot", 3)
	WorldState.add_item("item.wood_scrap", 3)
	assert_true(GodWeapons.ready_notice() != "", "and again for the next tier")
	WorldState.set_flag(GodWeapons.FLAG_TIER, GodWeapons.MAX_TIER)
	assert_false(GodWeapons.upgrade_ready(), "nothing past +5")


# --------------------------------------------------------------------------- an older save's moves

func test_an_older_saves_moves_are_caught_up() -> void:
	var p := spawn_player(Vector3(0, 0.05, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 60)
	await step_ticks(1)
	assert_true(bool(p.growth.debug_set_stage(8).ok), "a great colossus")
	var prog: PlayerProgression = p.progression
	prog.gated = true
	prog.level = 15
	p.known_abilities.erase("ability.colossus_stride")
	assert_false(p.known_abilities.has("ability.colossus_stride"), "a save from before Colossus Stride")
	var learned: Array = prog.catch_up_abilities()
	assert_true(learned.has("ability.colossus_stride"), "learned on load (%s)" % [learned])
	assert_true(p.known_abilities.has("ability.colossus_stride"), "known now")
	assert_eq(prog.catch_up_abilities(), [], "nothing more to learn")
