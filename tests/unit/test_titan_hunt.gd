extends TestSuite
## HUNT1 (docs/systems/HUNT1.md): the titan hunt's pure rules - which titan the hunt points at for the giant's size,
## act and place (TitanHunt.target), its objective's line and count, the story leading while no titan can be hunted,
## the Hollow's lessons leading in the Hollow (finding 13), and coming to a lair setting the flags a talk set before.

const WORLD := "level.world"


func before_each() -> void:
	WorldState.clear()


func after_each() -> void:
	WorldState.clear()


func _ctx(stage: int, pos := Vector3.INF, flags := {}) -> Dictionary:
	return {"flags": flags, "stage": stage, "level": WORLD, "pos": pos}


func _lair(id: String) -> Vector3:
	return TitanHunt.lair(CraftGuide.titan(id)).at


func test_no_titan_at_stage_three_so_the_story_leads() -> void:
	assert_true(TitanHunt.target(_ctx(3)).is_empty(), "nothing in the world is huntable at stage 3")
	assert_true(TitanHunt.story_leads(_ctx(3)), "the story leads (it grows the giant)")
	assert_true(TitanHunt.objective(_ctx(3)).is_empty(), "no hunt objective")


func test_stage_four_hunts_stoneback() -> void:
	var o := TitanHunt.objective(_ctx(4, Vector3(0, 0, 0)))
	assert_eq(str(o.get("titan", "")), "titan.stoneback", "Stoneback is the first titan a stage-4 giant can hunt")
	assert_eq(str(o.text), "Hunt Stoneback in the quarry by Millford", "one short line")
	assert_eq(str(o.progress), "0 of 10 titans slain", "the count")
	assert_true((o.position as Vector3).is_equal_approx(_lair("titan.stoneback")), "the position is his lair")
	assert_eq(str(o.quest_id), TitanHunt.ID, "the hunt's id")
	assert_true(str(o.title).begins_with("The Titan Hunt"), "its title")


func test_the_nearest_huntable_titan_and_beaten_ones_skipped() -> void:
	var flags := {"boss.stoneback.defeated": true, "boss.stoneback.outcome": "slain"}
	var near_keep := _lair("titan.bastion") + Vector3(10, 0, 0)
	assert_eq(str(TitanHunt.target(_ctx(5, near_keep, flags)).get("id", "")), "titan.bastion",
		"at stage 5 by the toll-keep: the Broken Warden")
	var near_grove := _lair("titan.rootwarden") + Vector3(10, 0, 0)
	assert_eq(str(TitanHunt.target(_ctx(5, near_grove, flags)).get("id", "")), "titan.rootwarden",
		"by the grove: the Rootwarden")
	assert_eq(TitanHunt.slain_count(flags), 1, "one slain")
	assert_eq(TitanHunt.count_text(flags), "1 of 10 titans slain", "the count text")


func test_act_two_titans_wait_for_act_two() -> void:
	var flags := {}
	for t: Dictionary in ExpansionState.roster():
		if int(t.get("act", 1)) == 1 and str(t.get("defeated_flag", "")) != "":
			flags[str(t.defeated_flag)] = true
	assert_true(TitanHunt.target(_ctx(7, Vector3.ZERO, flags)).is_empty(), "act one done, act two not begun: none")
	flags["act.two.begun"] = true
	var t := TitanHunt.target(_ctx(7, _lair("titan.frostbound"), flags))
	assert_eq(str(t.get("id", "")), "titan.frostbound", "act two begun, stage 7: the Frostbound")


func test_orrik_needs_no_talk_and_the_worldbreaker_waits_for_his_chain() -> void:
	var flags := {"act.two.begun": true}
	var at := _lair("titan.harrok")
	assert_eq(str(TitanHunt.target(_ctx(8, at, flags)).get("id", "")), "titan.harrok",
		"Orrik is huntable without Maera's word")
	assert_false(TitanHunt.huntable(CraftGuide.titan("titan.worldbreaker"), _ctx(10, at, flags)),
		"the Worldbreaker waits for the last chain")
	var set := TitanHunt.arrive(CraftGuide.titan("titan.harrok"), _ctx(8, at + Vector3(30, 0, 0), flags))
	assert_true(set.has("lead.harrok.hearth"), "coming to the Moot sets the lead his fight waits for")
	assert_true(QuestConditions.truthy(WorldState.get_flag("lead.harrok.hearth")), "the flag is set")
	var far := TitanHunt.arrive(CraftGuide.titan("titan.harrok"), _ctx(8, at + Vector3(900, 0, 0), flags))
	assert_true(far.is_empty(), "far off nothing is set")


func test_other_levels_and_the_hollow() -> void:
	var ctx := _ctx(4)
	ctx.level = "level.valley"
	assert_true(TitanHunt.target(ctx).is_empty(), "the hunt leads in the world only")
	var ids := PackedStringArray(["quest.main", "quest.tutorial"])
	assert_true(TitanHunt.hollow_leads("quest.main", {"quest.main": "leave_hollow"}, ids), "in the Hollow")
	assert_false(TitanHunt.hollow_leads("quest.main", {"quest.main": "wolves"}, ids), "past it the story")
	assert_false(TitanHunt.hollow_leads("quest.main", {"quest.main": "leave_hollow"}, PackedStringArray(["quest.main"])),
		"the lessons done: the story")


func test_every_titan_has_a_line_and_a_lair() -> void:
	for t: Dictionary in ExpansionState.roster():
		assert_true(TitanHunt.LINES.has(str(t.id)), "%s has a hunt line" % t.id)
		assert_true(TitanHunt.line_for(t).split(" ").size() <= 9, "%s's line is short" % t.id)
		assert_false(TitanHunt.lair(t).is_empty(), "%s has a lair" % t.id)


## The story leads at a beat that follows straight on (act two's council) and wherever its thing is in front of him.
func test_the_story_presses_at_its_beats_and_near_its_marker() -> void:
	var ctx := {"level": "level.world", "pos": Vector3(0, 0, 0)}
	assert_true(TitanHunt.story_presses("quest.act_two_main", "council", {}, ctx), "the council presses")
	assert_true(TitanHunt.story_presses("quest.main", "x", {"position": Vector3(100, 0, 100)}, ctx), "near: it presses")
	assert_false(TitanHunt.story_presses("quest.main", "x", {"position": Vector3(900, 0, 0)}, ctx), "far: the hunt leads")
	assert_false(TitanHunt.story_presses("quest.main", "x", {"position": Vector3.INF}, ctx), "no place: the hunt leads")
