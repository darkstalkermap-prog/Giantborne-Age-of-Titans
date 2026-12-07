extends TestSuite
## J1's look pass (docs/systems/J1.md, "The look"): what the story shows, checked on the real records and builders:
##   * the beanstalk's ten stages grow monotonically - each taller, thicker, wider and leafier than the one before,
##     its far LOD too - and the late stages are thick enough for the giant who reaches them to climb;
##   * while a chapter waits on its titan Jack has the quiet "..." mark (QuestMarks.WAIT; on the map and the
##     mini-map too) and the tracker's line says so plainly; an open chapter's "!" and a hand-in's "?" still win;
##   * the errands' gold marks stand on what the current errand wants (and nowhere once it is done);
##   * the millpond is a pond a giant wades in (JackPond.wade_surface), not storm water;
##   * the castle is stone and props with no words floating in it, its carving shapes and not text.

const QUESTS := ["quest.jack_1", "quest.jack_2", "quest.jack_3", "quest.jack_4", "quest.jack_5", "quest.jack_6",
	"quest.jack_7", "quest.jack_8", "quest.jack_9"]
const Fx := preload("res://tests/support/quest_fixtures.gd")

var site: BeanstalkSite = null


func before_each() -> void:
	WorldState.clear()
	Fx.activate(QUESTS)


func after_each() -> void:
	if site != null:
		site.queue_free()
		site = null
	Quests.test_active = false
	WorldState.clear()
	await get_tree().process_frame


func _talk_jack(outcome: String) -> bool:
	var s := DialogueSession.new()
	if not s.begin(GameData.get_record("dialogue.jack"), "test"):
		return false
	var i := s.find_choice(outcome)
	if i < 0:
		s.end()
		return false
	s.choose(i)
	s.end()
	Quests.evaluate_now()
	return true


func _errand(n: int) -> void:
	if n == 2:
		for id: String in JackStory.FENCES:
			WorldState.record_destroyed(id, 1)
	var fl := JackStory.errand_flags(n)
	for f: String in fl:
		WorldState.set_flag(f, fl[f])
	Quests.evaluate_now()


func _jack_mark() -> String:
	return QuestMarks.mark_for_dialogue(GameData.get_record("dialogue.jack"), Quests.condition_context(),
		QuestMarks.quest_view())


# --------------------------------------------------------------------------- the stalk

func test_the_stages_grow_monotonically() -> void:
	var prev := BeanstalkModel.silhouette(1)
	assert_true(float(prev.height) > 0.5 and float(prev.girth) > 0.0, "stage 1 is a sprout you can see")
	for s in range(2, 10):
		var now := BeanstalkModel.silhouette(s)
		assert_true(float(now.height) > float(prev.height) * 1.12, "stage %d is clearly taller than %d" % [s, s - 1])
		assert_true(float(now.girth) > float(prev.girth) * 1.1, "stage %d is clearly thicker than %d" % [s, s - 1])
		assert_true(float(now.spread) > float(prev.spread), "stage %d spreads wider than %d" % [s, s - 1])
		assert_true(int(now.leaves) > int(prev.leaves), "stage %d has more leaves than %d" % [s, s - 1])
		prev = now
	var far_h := 0.0
	for s in range(3, 10):
		var far := BeanstalkModel.far(s)
		assert_true(far != null, "stage %d has its far LOD" % s)
		var h := far.get_aabb().end.y
		assert_true(h > far_h, "stage %d's far LOD is taller than the one before" % s)
		var near_h := BeanstalkModel.near(s).get_aabb().end.y
		assert_near(h, near_h, near_h * 0.12, "stage %d: the far LOD stands as tall as the near mesh" % s)
		far_h = h
	assert_eq(BeanstalkModel.far(2), null, "no far LOD below stage 3")


func test_the_climbing_stages_fit_their_giant() -> void:
	# the giant's growth stage when each titan falls (the stalk's stage n is reached as chapter n's titan falls)
	var giant_at := [0, 3, 3, 4, 5, 5, 6, 7, 8, 9]
	for s in range(JackStory.CLIMB_STAGE, 10):
		var gh := float(GameData.get_record("growth.%02d" % giant_at[s]).get("height_m", 0.0))
		assert_true(BeanstalkModel.girth(s) > gh * 0.25, "stage %d: thick enough for a %.0f m giant to climb" % [s, gh])
		assert_true(BeanstalkModel.height(s) > JackStory.CASTLE_RISE_M, "stage %d reaches the castle" % s)


# --------------------------------------------------------------------------- Jack waits

func test_jack_waits_with_a_quiet_mark() -> void:
	WorldState.set_flag("world.ogre_king.defeated", true)
	assert_eq(_jack_mark(), QuestMarks.GIVE, "chapter 1 open: his \"!\"")
	assert_true(_talk_jack("start_1"), "talked: start_1")
	_errand(1)
	assert_eq(_jack_mark(), QuestMarks.TURN_IN, "the beans in: his \"?\"")
	assert_true(_talk_jack("told_1"), "talked: told_1")
	assert_true(JackStory.chapter_done(WorldState.flags, 1), "the Ogre King down already: chapter 1 done")
	assert_eq(_jack_mark(), QuestMarks.GIVE, "chapter 2 open")
	assert_true(_talk_jack("start_2"), "talked: start_2")
	_errand(2)
	assert_true(_talk_jack("told_2"), "talked: told_2")
	assert_eq(Quests.stage_of("quest.jack_2"), "wait", "chapter 2 waits on Stoneback")
	assert_eq(_jack_mark(), QuestMarks.WAIT, "waiting: the quiet \"...\" over Jack")
	var on_map := ""
	for m: Dictionary in QuestMarks.world_marks("level.world"):
		if str(m.id) == BeanstalkSite.JACK_ID:
			on_map = str(m.mark)
	assert_eq(on_map, QuestMarks.WAIT, "and on the map and the mini-map")
	Quests.track("quest.jack_2")
	var o := Quests.tracked_objective()
	assert_true(str(o.get("text", "")).begins_with("Jack is waiting. Beat Stoneback first"),
		"the tracker says it plainly: %s" % str(o.get("text", "")))
	assert_true(str(o.get("waiting_text", "")).contains("Stoneback"), "and the journal")
	assert_true(HudQuestGiverMarks.GLYPHS.has(QuestMarks.WAIT), "the HUD can draw it")
	WorldState.set_flag("boss.stoneback.defeated", true)
	Quests.evaluate_now()
	assert_eq(_jack_mark(), QuestMarks.GIVE, "Stoneback down: chapter 3's \"!\" again")


# --------------------------------------------------------------------------- the errands' marks, the pond, the castle

func test_the_errand_marks_follow_the_errand() -> void:
	WorldState.set_flag("world.ogre_king.defeated", true)
	site = BeanstalkSite.new()
	add_child(site)
	site.refresh(false)
	assert_true(site.cues.is_empty(), "nothing marked before Jack asks")
	_talk_jack("start_1")
	site.refresh(false)
	assert_eq(site.cues.keys(), ["beans"], "chapter 1: the bean patch")
	site.press_beans()
	Quests.evaluate_now()
	site.refresh(false)
	assert_true(site.cues.is_empty(), "pressed in: no mark")
	_talk_jack("told_1")
	_talk_jack("start_2")
	site.refresh(false)
	assert_eq(site.cues.keys(), ["pond"], "chapter 2: the millpond's edge")
	WorldState.set_flag(JackStory.WATER_HELD, true)
	site.refresh(false)
	assert_eq(site.cues.keys(), ["root"], "carrying water: the sprout")
	site.water_sprout()
	Quests.evaluate_now()
	site.refresh(false)
	assert_eq(site.cues.size(), 3, "the fence: each panel")
	WorldState.record_destroyed(JackStory.FENCES[0], 1)
	site.refresh(false)
	assert_eq(site.cues.size(), 2, "one down, two marked")


func test_the_millpond_is_a_pond_to_wade_in() -> void:
	site = BeanstalkSite.new()
	add_child(site)
	site.refresh(false)
	var pond := site.pond as JackPond
	assert_true(pond != null, "the millpond is a JackPond")
	assert_true(pond.is_in_group(JackPond.WADE_GROUP), "a giant wades in it (GiantTrail asks it)")
	assert_false(pond.is_in_group(StormWater.GROUP), "and it is no storm water")
	var c := JackPlaces.POND
	assert_false(is_nan(pond.wade_surface(c)), "water in its middle")
	assert_true(is_nan(pond.wade_surface(c + Vector3(JackPlaces.POND_RADIUS_M * 2.0, 0, 0))), "none out in the field")
	var r0 := pond.outline(0.0)
	var spread := 0.0
	for k in 16:
		spread = maxf(spread, absf(pond.outline(TAU * float(k) / 16.0) - r0))
	assert_true(spread > JackPlaces.POND_RADIUS_M * 0.1, "its outline wanders (no disc)")
	assert_true(StormWater.depth_at(get_tree(), c) > -0.001, "(the storm's water reads nothing there)")
	assert_eq(StormWater.depth_at(get_tree(), c), 0.0, "no storm rules in the millpond")


func test_the_castle_has_no_floating_words() -> void:
	var castle := CloudCastle.new()
	add_child(castle)
	assert_true(castle.find_children("*", "Label3D", true, false).is_empty(), "no words floating in the hall")
	assert_true(castle.horn != null and castle.harp != null and castle.nest != null, "the horn, the harp, the nest")
	assert_true(castle.stone_mesh != null and castle.stone_mesh.mesh.get_aabb().size.x > 140.0, "a hall for giants")
	var mat := castle.stone_mesh.material_override as ShaderMaterial
	assert_true(mat != null and mat.get_shader_parameter("scan") != null, "its stone from the project's scan")
	assert_false(castle.clouds.is_empty(), "it stands in its cloud")
	castle.queue_free()
	await get_tree().process_frame
