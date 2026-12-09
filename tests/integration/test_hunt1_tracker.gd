extends IntegrationSuite
## HUNT1 (docs/systems/HUNT1.md): the titan hunt in Quests - listed and tracked while a titan can be hunted, its
## objective the titan's lair (so the compass, the marker and the map point there), the tracker's first line; the
## story leads while none can be hunted, and whenever the player tracks it; the Hollow's lessons lead in the Hollow.

const Fx := preload("res://tests/support/quest_fixtures.gd")
const Tracker := preload("res://ui/hud/quest_tracker.gd")
const MAIN := "quest.test_hunt_main"

var _mode := 0
var _level := ""


func before_each() -> void:
	await super()
	_mode = GameSession.mode
	_level = GameSession.level_id


func after_each() -> void:
	GameSession.mode = _mode
	GameSession.level_id = _level
	Quests.tracked_quest_id = ""
	await super()


func _setup(stage: int, level := TitanHunt.LEVEL) -> GiantPlayer:
	Fx.install([Fx.quest(MAIN, [Fx.stage("story", Fx.flag_cond("test.flag.never"), 0,
		{"objective": "Do the story's thing"})], {"display_name": "The Story"})])
	Fx.activate([MAIN, TitanHunt.ID], [], MAIN)
	GameSession.mode = GameSession.Mode.VALLEY
	GameSession.level_id = level
	var p := spawn_player(Vector3(0, 0.1, 0))
	await TestWait.until(self, func() -> bool: return p.is_on_floor(), 120)
	await step_ticks(2)
	assert_true(bool(p.growth.debug_set_stage(stage).ok) or stage == 1, "grown to stage %d" % stage)
	Quests.start_quest(MAIN)
	Quests.invalidate_objectives()
	return p


func test_the_hunt_leads_once_a_titan_can_be_hunted() -> void:
	await _setup(4)
	await step_ticks(2)
	var ids := Quests.active_quest_ids()
	assert_eq(ids, PackedStringArray([MAIN, TitanHunt.ID]), "the story, then the hunt")
	assert_eq(Quests.tracked_id(), TitanHunt.ID, "the hunt leads")
	var o := Quests.tracked_objective()
	assert_eq(str(o.get("titan", "")), "titan.stoneback", "at Stoneback")
	assert_true((o.position as Vector3).is_finite(), "with a position for the compass and the map")
	var lines := Tracker.lines_for(Quests.objectives(), false, "", Quests.tracked_id())
	assert_eq(str(lines.main_text), "Hunt Stoneback in the quarry by Millford", "the tracker's first line")
	assert_eq(str(lines.side_text), "Do the story's thing", "the story under it")
	assert_eq(str(lines.main_need), "0 of 10 titans slain", "the count")
	assert_eq(str(CraftGuide.next_titan().get("id", "")), "titan.stoneback", "the forge's next titan agrees")
	# the player's choice wins
	assert_true(Quests.track(MAIN), "track the story")
	assert_eq(Quests.tracked_id(), MAIN, "the story leads while tracked")
	assert_eq(Quests.track_next(), TitanHunt.ID, "T cycles back to the hunt")


func test_the_story_leads_while_no_titan_can_be_hunted() -> void:
	await _setup(3)
	await step_ticks(2)
	assert_false(Quests.active_quest_ids().has(TitanHunt.ID), "no hunt at stage 3")
	assert_eq(Quests.tracked_id(), MAIN, "the story leads")
	WorldState.set_flag("boss.stoneback.defeated", true)
	assert_eq(Quests.quest_state(TitanHunt.ID), Quests.INACTIVE, "inactive")


func test_no_hunt_off_the_world() -> void:
	await _setup(4, "level.valley")
	await step_ticks(2)
	assert_eq(Quests.tracked_id(), MAIN, "the Valley's story leads")
