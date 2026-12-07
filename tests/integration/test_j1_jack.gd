extends TestSuite
## J1 (docs/systems/J1.md): Jack and the beanstalk, from the records, the real quest engine (Quests, scoped to the nine
## chapters), the real conversations (DialogueSession) and the site node (BeanstalkSite) made in code:
##   * the data validates: the chapters, the gifts, Jack, the woodcutters, the sounds' bank, every stage's marker in
##     the world index (its supplement) - and the story's rules agree with the quests;
##   * a scripted run starts and finishes every chapter in order through Jack's own conversation (each offered only
##     once the one before is done), the stalk's stage following each titan's fall;
##   * a late start (every titan down before chapter 1) runs straight through, each chapter's last stage passing at
##     once - and a titan beaten in the middle of his chapter never holds it up;
##   * a save made mid-chapter loads to the same stage, flags, gifts and stalk;
##   * the site shows the stage the flags say (near mesh, far LOD from stage 3, collision, the castle from stage 6),
##     and the ending: left standing (garlands, the egg) or felled (a stump, no castle, no climb), saved and loaded;
##   * Jack is one of Millford's quest givers (the Settlements tab), with his "!" while a chapter is open;
##   * the gifts' passives count while carried and stop when dropped; chapter 8's fires never take the climb away.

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


# --------------------------------------------------------------------------- helpers

func _talk_jack(outcome: String) -> bool:
	return _talk("dialogue.jack", outcome)


func _talk(dialogue_id: String, outcome: String) -> bool:
	var s := DialogueSession.new()
	if not s.begin(GameData.get_record(dialogue_id), "test"):
		return false
	var i := s.find_choice(outcome)
	if i < 0:
		s.end()
		return false
	s.choose(i)
	s.end()
	Quests.evaluate_now()
	return true


func _jack_node() -> String:
	var ctx := QuestConditions.empty_context()
	ctx.flags = WorldState.flags
	ctx.inventory = WorldState.inventory
	ctx.deltas = WorldState.deltas
	return DialogueSession.start_node(GameData.get_record("dialogue.jack"), ctx)


func _do_errand(n: int) -> void:
	if n == 2:
		for id: String in JackStory.FENCES:
			WorldState.record_destroyed(id, 1)
	if n == 3:
		assert_true(_talk("dialogue.woodcutter_boss", "gone"), "chapter 3: Hobb can be scared off")
	if n == 5:
		WorldState.add_item(JackStory.ITEM_COALS, 1, "test")
		Quests.evaluate_now()
		assert_eq(Quests.stage_of("quest.jack_5"), "warm", "chapter 5: the coals carried, then laid")
		WorldState.remove_item(JackStory.ITEM_COALS, 1, "test")
	var fl := JackStory.errand_flags(n)
	for f: String in fl:
		WorldState.set_flag(f, fl[f])
	Quests.evaluate_now()


func _titan(n: int) -> void:
	WorldState.set_flag(str(JackStory.chapter(n).flag), true)
	Quests.evaluate_now()


func _make_site() -> BeanstalkSite:
	site = BeanstalkSite.new()
	add_child(site)
	site.refresh(false)
	return site


## Plays chapter n from Jack's offer to its end (its titan falls after the tell).
func _play(n: int) -> void:
	assert_eq(_jack_node(), "offer_%d" % n, "chapter %d: Jack offers it" % n)
	assert_true(_talk_jack("start_%d" % n), "chapter %d: started from Jack's conversation" % n)
	assert_eq(Quests.quest_state("quest.jack_%d" % n), Quests.ACTIVE, "chapter %d is active" % n)
	_do_errand(n)
	if n == 9:
		assert_eq(Quests.stage_of("quest.jack_9"), "worldbreaker", "chapter 9: the gift taken, the last fight waits")
		assert_eq(WorldState.count_of("item.jack_kings_horn"), 1, "the horn is the giant's")
		_titan(9)
		assert_eq(_jack_node(), "choose", "after the Worldbreaker Jack asks what to do")
		assert_true(_talk_jack("kept"), "the choice: leave it standing")
		return
	assert_eq(Quests.stage_of("quest.jack_%d" % n), "tell", "chapter %d: the errand done, back to Jack" % n)
	assert_eq(_jack_node(), "tell_%d" % n, "chapter %d: Jack hears how it went" % n)
	assert_true(_talk_jack("told_%d" % n), "chapter %d: told" % n)
	if not JackStory.chapter_done(WorldState.flags, n):
		assert_eq(Quests.stage_of("quest.jack_%d" % n), "wait", "chapter %d waits for its titan" % n)
		assert_eq(JackStory.stalk_stage(WorldState.flags), n - 1, "the stalk waits for the titan too")
		_titan(n)
	assert_true(JackStory.chapter_done(WorldState.flags, n), "chapter %d done" % n)


# --------------------------------------------------------------------------- data

func test_the_data_validates() -> void:
	var mine := Array(GameData.errors).filter(func(e: String) -> bool: return e.contains("jack") or e.contains("j1") \
		or e.contains("woodcutter"))
	assert_eq(mine, [], "the story's records validate")
	assert_eq(GameData.errors.size(), 0, "no data errors at all")
	for q: String in QUESTS:
		assert_false(GameData.get_record(q).is_empty(), "%s exists" % q)
	for id: String in JackStory.GIFTS + [JackStory.ITEM_COALS]:
		assert_false(GameData.get_record(id).is_empty(), "%s exists" % id)
	for id: String in ["npc.jack", "npc.woodcutter_boss", "npc.woodcutter", "dialogue.jack", "dialogue.woodcutter_boss",
			"encounter.crownmarch_jack", "encounter.crownmarch_jack_woodcutters", "audio_bank.world_j1"]:
		assert_false(GameData.get_record(id).is_empty(), "%s exists" % id)
	var idx := WorldIndex.for_level("level.world")
	assert_true(idx != null, "the world's index loads")
	for q: String in QUESTS:
		for s: Dictionary in GameData.get_record(q).stages:
			var m := str(s.get("marker", ""))
			if m != "":
				assert_true(idx.position_of(m) != Vector3.INF, "%s/%s: its marker %s is in the index" % [q, s.id, m])
	for id: String in JackStory.FENCES:
		assert_true(idx.position_of(id) != Vector3.INF, "the fence %s is in the index" % id)
	# the rules' chapters are the quests', in order, each waiting for its titan's flag last
	for c: Dictionary in JackStory.CHAPTERS:
		var rec := GameData.get_record(str(c.quest))
		assert_true(JSON.stringify(rec.stages).contains(str(c.flag)), "%s waits for %s" % [c.quest, c.flag])
	# Jack stands within Millford's reach, off the main thread's markers
	var mill := GameData.get_record("settlement.millford")
	var centre := SettlementWatch.centre_of(mill)
	assert_true(Vector2(JackPlaces.JACK.x - centre.x, JackPlaces.JACK.z - centre.z).length() <= float(mill.get("settle_m", 150.0)),
		"Jack stands within Millford's reach")


func test_jack_is_a_millford_quest_giver() -> void:
	var givers := SettlementCards.quest_givers(GameData.get_record("settlement.millford"))
	var jack: Dictionary = {}
	for g: Dictionary in givers:
		if str(g.id) == BeanstalkSite.JACK_ID:
			jack = g
	assert_false(jack.is_empty(), "Jack is in Millford's quest givers")
	assert_eq(str(jack.get("name", "")), "Jack", "by his name")
	assert_eq(str(jack.get("mark", "")), "!", "with the \"!\" of the first chapter")
	var marks := QuestMarks.world_marks("level.world")
	var on_map := false
	for m: Dictionary in marks:
		on_map = on_map or str(m.id) == BeanstalkSite.JACK_ID
	assert_true(on_map, "his mark is on the map and the mini-map (QuestMarks.world_marks)")


# --------------------------------------------------------------------------- the story played

func test_every_chapter_in_order() -> void:
	WorldState.set_flag("world.ogre_king.defeated", false)
	_make_site()
	for n in range(1, 10):
		# the next chapter is never offered early
		if n < 9:
			assert_false(_talk_jack("start_%d" % (n + 1)), "chapter %d is not offered before %d" % [n + 1, n])
		_play(n)
		site.refresh(false)
		assert_eq(site.stage_shown, JackStory.stalk_stage(WorldState.flags), "the site shows the stage the flags say")
		assert_eq(JackStory.stalk_stage(WorldState.flags), n if n < 9 else 9, "the stalk at stage %d" % n)
	for q: String in QUESTS:
		assert_true(Quests.is_complete(q), "%s complete" % q)
	assert_eq(JackStory.ending(WorldState.flags), JackStory.ENDING_STANDING, "the ending is saved as a flag")
	for id: String in JackStory.GIFTS:
		assert_eq(WorldState.count_of(id), 1, "%s given once" % id)
	assert_eq(_jack_node(), "after_standing", "Jack after the story")


func test_late_start_runs_through() -> void:
	for c: Dictionary in JackStory.CHAPTERS:
		WorldState.set_flag(str(c.flag), true)
	for n in range(1, 10):
		assert_eq(_jack_node(), "offer_%d" % n, "late: Jack offers chapter %d" % n)
		_talk_jack("start_%d" % n)
		_do_errand(n)
		if n < 9:
			_talk_jack("told_%d" % n)
			assert_true(JackStory.chapter_done(WorldState.flags, n), "late: chapter %d ends on the tell (its titan is down)" % n)
		else:
			assert_eq(Quests.stage_of("quest.jack_9"), "choose", "late: the Worldbreaker already down, Jack asks at once")
			_talk_jack("cut")
	assert_true(Quests.is_complete("quest.jack_9"), "late: the whole story finished")
	assert_eq(JackStory.ending(WorldState.flags), JackStory.ENDING_FELLED, "late: felled")


func test_a_titan_beaten_mid_chapter_holds_nothing_up() -> void:
	for n in [1, 2]:
		_play(n)
	_talk_jack("start_3")
	_titan(3)   # the Rootwarden falls while the woodcutters are still at the stalk
	assert_eq(Quests.stage_of("quest.jack_3"), "woodcutters", "the errand still stands")
	_do_errand(3)
	_talk_jack("told_3")
	assert_true(JackStory.chapter_done(WorldState.flags, 3), "and the chapter ends on the tell")
	assert_eq(_jack_node(), "offer_4", "the next chapter is offered")
	# titans beaten far ahead: every later wait passes at once
	for n in range(4, 10):
		_titan(n)
	for n in range(4, 9):
		_talk_jack("start_%d" % n)
		_do_errand(n)
		_talk_jack("told_%d" % n)
		assert_true(JackStory.chapter_done(WorldState.flags, n), "chapter %d done straight after the tell" % n)


func test_save_and_load_mid_chapter() -> void:
	for n in [1, 2, 3, 4]:
		_play(n)
	_talk_jack("start_5")
	WorldState.add_item(JackStory.ITEM_COALS, 1, "test")
	Quests.evaluate_now()
	assert_eq(Quests.stage_of("quest.jack_5"), "warm", "mid-chapter: the coals carried")
	var doc := WorldState.to_save_dict()
	var json := JSON.stringify(doc)
	WorldState.clear()
	assert_eq(JackStory.stalk_stage(WorldState.flags), 0, "(cleared)")
	var back: Variant = JSON.parse_string(json)
	assert_true(WorldState.from_save_dict(back as Dictionary), "the save loads")
	assert_eq(Quests.stage_of("quest.jack_5"), "warm", "loaded at the same stage")
	assert_eq(WorldState.count_of(JackStory.ITEM_COALS), 1, "with the coals in the bag")
	assert_eq(JackStory.stalk_stage(WorldState.flags), 4, "and the stalk at stage 4")
	assert_eq(JackStory.frost(WorldState.flags), 1.0, "still frosted")
	for id: String in ["item.jack_lucky_bean", "item.jack_vine_coil", "item.jack_felling_wedge", "item.jack_golden_egg"]:
		assert_eq(WorldState.count_of(id), 1, "%s kept" % id)
	_make_site()
	assert_eq(site.stage_shown, 4, "the site rebuilt at stage 4")
	# and the chapter goes on from there
	WorldState.remove_item(JackStory.ITEM_COALS, 1, "test")
	WorldState.set_flag(JackStory.COALS_LAID, true)
	Quests.evaluate_now()
	assert_eq(Quests.stage_of("quest.jack_5"), "tell", "the loaded chapter finishes")
	assert_eq(JackStory.frost(WorldState.flags), 0.0, "the frost gone")


func test_the_site_follows_the_stage() -> void:
	_make_site()
	assert_eq(site.stage_shown, 0, "no stalk before the beans")
	assert_true(site.patch.visible, "the bean patch is there")
	for n in range(1, 10):
		_play(n)
		site.refresh(false)
		assert_eq(site.stage_shown, n, "stage %d shown" % n)
		assert_true(site.near_mi.mesh != null and site.near_mi.visible, "stage %d: the near mesh" % n)
		assert_eq(site.far_mi.mesh != null, n >= 3, "stage %d: a far LOD from stage 3" % n)
		if n >= 3:
			assert_true(site.far_mi.visibility_range_begin > 0.0 and site.near_mi.visibility_range_end > 0.0,
				"stage %d: the near mesh hands over to the far LOD" % n)
		assert_eq(site.castle != null, n >= JackStory.CLIMB_STAGE, "stage %d: the castle from stage %d" % [n, JackStory.CLIMB_STAGE])
	assert_true(site.garlands.visible, "left standing: garlands round its foot")
	assert_true((site.goose_nest.get_node("Egg") as Node3D).visible, "and the goose's golden egg in her nest")
	assert_true(JackStory.climbable(WorldState.flags), "the stalk can still be climbed")


func test_the_ending_persists_and_shows() -> void:
	for n in range(1, 9):
		_play(n)
	_talk_jack("start_9")
	_do_errand(9)
	_titan(9)
	assert_true(_talk_jack("cut"), "the choice: cut it down")
	assert_eq(JackStory.ending(WorldState.flags), JackStory.ENDING_FELLED, "felled")
	assert_true(Quests.is_complete("quest.jack_9"), "the story done")
	assert_false(_talk_jack("kept"), "the choice cannot be taken back")
	assert_eq(JackStory.ending(WorldState.flags), JackStory.ENDING_FELLED, "still felled")
	var json := JSON.stringify(WorldState.to_save_dict())
	WorldState.clear()
	WorldState.from_save_dict(JSON.parse_string(json) as Dictionary)
	assert_eq(JackStory.ending(WorldState.flags), JackStory.ENDING_FELLED, "felled after a load")
	assert_false(JackStory.climbable(WorldState.flags), "nothing left to climb")
	_make_site()
	assert_true(site.stump_mi.visible and not site.stalk.visible, "the world shows the stump")
	assert_true(site.castle == null, "the castle is gone from the sky")
	assert_eq(_jack_node(), "after_felled", "Jack remembers")
	var note := JournalScreen.done_note(GameData.get_record("quest.jack_9"))
	assert_true(note.contains("cut the beanstalk down"), "the journal's line (%s)" % note)


# --------------------------------------------------------------------------- rewards and safety

func test_gifts_help_while_carried() -> void:
	var none := JackStory.held_passives(WorldState.inventory)
	assert_true((none.modifiers as Dictionary).is_empty(), "nothing carried, nothing changes")
	WorldState.add_item("item.jack_lucky_bean", 1, "test")
	WorldState.add_item("item.jack_hearth_charm", 1, "test")
	WorldState.add_item("item.jack_hearth_charm", 1, "test")
	var p := JackStory.held_passives(WorldState.inventory)
	assert_near(float((p.modifiers as Dictionary).get("stamina_add", 0.0)), 15.0, 0.001, "the lucky bean: more stamina")
	assert_near(float((p.resistances as Dictionary).get("frost", 0.0)), 0.15, 0.001, "the charm counts once, however many")
	WorldState.remove_item("item.jack_lucky_bean", 1, "test")
	p = JackStory.held_passives(WorldState.inventory)
	assert_false((p.modifiers as Dictionary).has("stamina_add"), "dropped: no more")


func test_the_fire_never_locks_the_climb() -> void:
	for n in range(1, 8):
		_play(n)
	_talk_jack("start_8")
	assert_eq(JackStory.fires_alight(WorldState.flags).size(), 3, "three fires burn")
	assert_true(JackStory.climbable(WorldState.flags), "the stalk can still be climbed while they burn")
	assert_eq(JackStory.stalk_stage(WorldState.flags), 7, "and it stands at its stage")
	_make_site()
	assert_true(site.root_action() == "climb", "the foot's E still climbs")
	site.stamp_fire(0)
	Quests.evaluate_now()
	assert_eq(JackStory.fires_alight(WorldState.flags), [1, 2], "one stamped out")
	assert_eq(Quests.stage_of("quest.jack_8"), "fire", "two to go")
	site.stamp_fire(1)
	site.stamp_fire(2)
	Quests.evaluate_now()
	assert_eq(Quests.stage_of("quest.jack_8"), "tell", "all out: back to Jack")


func test_the_site_errands_set_what_the_quests_wait_for() -> void:
	_make_site()
	_talk_jack("start_1")
	site.press_beans()
	Quests.evaluate_now()
	assert_eq(Quests.stage_of("quest.jack_1"), "tell", "the beans pressed in")
	_talk_jack("told_1")
	_titan(1)
	_talk_jack("start_2")
	site.refresh(false)
	assert_eq(site.fences.size(), 3, "the fence stands round the sprout")
	WorldState.set_flag(JackStory.WATER_HELD, true)
	assert_eq(site.root_action(), "water", "carrying water: the sprout can be watered")
	site.water_sprout()
	assert_false(QuestConditions.truthy(WorldState.get_flag(JackStory.WATER_HELD)), "the water poured out")
	Quests.evaluate_now()
	assert_eq(Quests.stage_of("quest.jack_2"), "fence", "watered: now the fence")
	for id: String in JackStory.FENCES:
		WorldState.record_destroyed(id, 1)
	Quests.evaluate_now()
	assert_eq(Quests.stage_of("quest.jack_2"), "tell", "the fence down")


## A stand-in for Jack's body: a skeleton with a head and one person-shader mesh, under the entity Sim knows as Jack.
func _fake_jack() -> Node3D:
	var actor := Node3D.new()
	var sk := Skeleton3D.new()
	sk.add_bone("head")
	actor.add_child(sk)
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/person.gdshader") as Shader
	mi.material_override = m
	actor.add_child(mi)
	var e := CombatEntity.new()
	e.entity_id = BeanstalkSite.JACK_ID
	e.definition_id = "npc.jack"
	actor.set("entity_id", BeanstalkSite.JACK_ID)
	actor.add_child(e)
	add_child(actor)
	return actor


func _dressed(actor: Node3D) -> bool:
	var sk := actor.get_child(0) as Skeleton3D
	var mi := actor.get_child(1) as MeshInstance3D
	var m := mi.material_override as ShaderMaterial
	return sk.get_node_or_null("HatMount") != null and m != null and m.next_pass != null


func test_jack_is_dressed_again_after_a_respawn() -> void:
	_make_site()
	var first := _fake_jack()
	site.refresh(false)
	assert_true(_dressed(first), "Jack wears his clothes and hat")
	# the director frees him when the player walks away, and spawns a new body when the player comes back
	first.free()
	var second := _fake_jack()
	site.refresh(false)
	assert_true(_dressed(second), "the new body is dressed too")
	second.queue_free()
