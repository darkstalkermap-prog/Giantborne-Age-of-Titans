extends IntegrationSuite
## F2 (decision F2-5): the world after the Worldbreaker's fall - an epilogue of three people the story already has,
## each a new node behind boss.worldbreaker.defeated: Brann on the high grazing (the Horns quiet, the songs need a new
## end), Maera at Last Hearth (the pilgrims saw him fall; the rim is no wall now; an offended Hearth still asks its
## price first) and Ysolde at Thornstead (the ground jumped once; a place at their fire). Before his fall each says what
## it said in E3-E4; a talk each of them still owes the story (Ysolde's on the Cinder Titan's fall) comes first.

const FALLEN := {"boss.worldbreaker.defeated": true}


func _start(id: String, flags: Dictionary) -> String:
	var d := GameData.get_record(id)
	var ctx := QuestConditions.empty_context()
	ctx.flags = flags
	return DialogueSession.start_node(d, ctx)


func _the_road_to_him() -> Dictionary:
	return {"boss.hollow.defeated": true, "world.kingsward.hollow_told": true, "lead.worldbreaker.heard": true,
		"world.horns.last_chain_broken": true, "lead.worldbreaker.awake": true, "boss.cinder.defeated": true,
		"world.ashfell.cinder_told": true, "boss.stormcaller.defeated": true, "world.last_hearth.storm_told": true}


func test_brann_after_his_fall() -> void:
	var before := _the_road_to_him()
	assert_eq(_start("dialogue.kingsward_brann", before), "awake", "before: what was under the Horns is awake")
	var after := before.duplicate()
	after.merge(FALLEN)
	assert_eq(_start("dialogue.kingsward_brann", after), "finale", "after: the Horns are quiet")
	var n := DialogueSession.node_record(GameData.get_record("dialogue.kingsward_brann"), "finale")
	assert_true(str(n.text).contains("Horns"), "of the Horns")


func test_maera_after_his_fall() -> void:
	var before := _the_road_to_him()
	assert_true(_start("dialogue.hearth_maera", before) != "finale", "before: her own words")
	var after := before.duplicate()
	after.merge(FALLEN)
	assert_eq(_start("dialogue.hearth_maera", after), "finale", "after: the pilgrims saw him fall")
	var offended := after.duplicate()
	offended["faction.hearthfolk.hostile"] = true
	assert_eq(_start("dialogue.hearth_maera", offended), "hostile", "an offended Hearth asks its price first")


func test_ysolde_after_his_fall() -> void:
	var before := _the_road_to_him()
	assert_eq(_start("dialogue.ashfell_ysolde", before), "after", "before: Thornstead rebuilding")
	var after := before.duplicate()
	after.merge(FALLEN)
	assert_eq(_start("dialogue.ashfell_ysolde", after), "finale", "after: the ground jumped once")
	var untold := after.duplicate()
	untold.erase("world.ashfell.cinder_told")
	assert_eq(_start("dialogue.ashfell_ysolde", untold), "fallen", "the Cinder Titan's word still comes first")


func test_each_ends_the_talk() -> void:
	for id: String in ["dialogue.kingsward_brann", "dialogue.hearth_maera", "dialogue.ashfell_ysolde"]:
		var n := DialogueSession.node_record(GameData.get_record(id), "finale")
		assert_false(n.is_empty(), "%s: its finale" % id)
		assert_eq((n.choices as Array).size(), 1, "%s: one answer" % id)
		assert_eq(str((n.choices[0] as Dictionary).next), "", "%s: it ends the talk (no flag, no reward)" % id)
		assert_false((n.choices[0] as Dictionary).has("effects"), "%s: nothing changes in the world" % id)
