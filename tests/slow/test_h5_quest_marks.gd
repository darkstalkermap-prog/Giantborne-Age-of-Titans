extends IntegrationSuite
## H5 (the owner: "show an ! For quest givers and ? When quests are complete"): the quest marks follow the quests as
## they stand, read from the shipped quests and dialogues (QuestMarks), over real people of the open world
## (HudQuestGiverMarks on the HUD):
##   - Reeve Tamsin (the Barrow Fields) and quarryman Bram (the Stoneback) at Millford wear a "!" while their quests
##     wait, and lose it once those quests are started;
##   - Edda at Brannock wears nothing before the March's oath is sworn to her ("I will free the March's roads" is
##     its first stage, not its start) - once the oath quest runs she wears a "?" (talking to her completes its
##     stage), and after the conversation that hands the stage in, no mark;
##   - the marks are drawn over their heads on the screen of a stage-1 giant near them and of a stage-10 giant 70 m
##     off, GLYPH_PX tall either way, and vanish while a conversation runs.

const SCENE := "res://scenes/world/world.tscn"
## The three givers: their entities in the open world and their conversations.
const TAMSIN := "world.crownmarch.reeve_tamsin"
const BRAM := "world.crownmarch.quarryman_bram"
const EDDA := "world.crownmarch.edda"
const DIALOGUES := {TAMSIN: "dialogue.reeve_tamsin", BRAM: "dialogue.quarryman_bram", EDDA: "dialogue.edda"}
## Where they stand (the ring around it is loaded before their talkers are looked for).
const PLACES := {TAMSIN: Vector3(-386, 0, 655), BRAM: Vector3(-396, 0, 628), EDDA: Vector3(56, 0, 496)}

var w: WorldRoot = null


func after_each() -> void:
	w = null
	await super()


static func _mark(npc: String) -> Dictionary:
	return QuestMarks.explain(GameData.get_record(DIALOGUES[npc]), Quests.condition_context(), QuestMarks.quest_view())


## Talks to `npc` and takes the choice `text` as a player would (a real DialogueSession), then lets the quests
## evaluate. False when the choice was not offered.
func _talk(npc: String, text: String) -> bool:
	var s := Quests.start_dialogue(DIALOGUES[npc], npc)
	if s == null:
		return false
	var picked := false
	for i in 4:   # the choice may be a node or two in
		for c: Dictionary in s.choices():
			if str(c.text) == text:
				s.choose(int(c.index))
				picked = true
				break
		if picked or not s.active:
			break
		var first: Array = s.choices()
		if first.is_empty():
			break
		s.choose(int((first[0] as Dictionary).index))
	Quests.end_dialogue()
	Quests.evaluate_now()
	return picked


## The rule on the shipped data, no world: three givers, a start each and a turn-in, through real conversations.
func test_the_marks_follow_three_real_givers_quests() -> void:
	Quests.test_active = true
	var t := _mark(TAMSIN)
	var b := _mark(BRAM)
	var e := _mark(EDDA)
	assert_eq(str(t.mark), "!", "Reeve Tamsin offers a quest (%s)" % t)
	assert_eq(str(b.mark), "!", "quarryman Bram offers a quest (%s)" % b)
	assert_eq(str(e.mark), "", "Edda has nothing to hand in or start before the oath runs (%s)" % e)
	# taking their quests in conversation takes the "!" away
	for pair: Array in [[TAMSIN, t], [BRAM, b]]:
		var why: Dictionary = pair[1]
		assert_true(_talk(str(pair[0]), str(why.choice)), "%s offers '%s'" % [pair[0], why.choice])
		assert_true(Quests.quest_state(str(why.quest)) != Quests.INACTIVE, "%s started (%s)" % [why.quest,
			Quests.quest_state(str(why.quest))])
		var now := _mark(str(pair[0]))
		assert_true(str(now.quest) != str(why.quest), "no mark for %s's started quest now (%s)" % [pair[0], now])
	# the March's oath at its first stage: Edda takes it in
	Quests.start_quest("quest.oath_march")
	var first := Quests.stage_of("quest.oath_march")
	assert_true(first != "", "the oath at its first stage (%s)" % first)
	e = _mark(EDDA)
	assert_eq(str(e.mark), "?", "Edda: a stage to hand in (%s)" % e)
	assert_eq(str(e.quest), "quest.oath_march", "the oath's stage")
	# the conversation hands it in: the choice the mark names
	assert_true(_talk(EDDA, str(e.choice)), "Edda offers '%s'" % e.choice)
	assert_true(Quests.stage_of("quest.oath_march") != first, "the stage was handed in (%s)" % Quests.stage_of("quest.oath_march"))
	assert_true(str(_mark(EDDA).mark) != "?", "nothing more to hand in to Edda yet (%s)" % _mark(EDDA))


func _ground_y(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 900.0, at.z), Vector3(at.x, -100.0, at.z))
	q.collision_mask = HitQueryAdapter.LAYER_WORLD
	var hit := (w as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return float((hit.position as Vector3).y) if not hit.is_empty() else at.y


static func _profile_of_stage(stage: int) -> Dictionary:
	for rec: Dictionary in GameData.records_of_type("growth_profile"):
		if int(rec.get("stage", 0)) == stage:
			return rec
	return {}


func _talker(npc_id: String) -> NpcTalker:
	for n: Node in get_tree().get_nodes_in_group(NpcTalker.TALKER_GROUP):
		if (n as NpcTalker).resolved_npc_id() == npc_id:
			return n as NpcTalker
	return null


## Puts a giant of `stage` `back_m` from `npc_id`'s talker (south of it), looking at its head; returns the head.
func _look_at(p: GiantPlayer, npc_id: String, stage: int, back_m: float) -> Vector3:
	var at: Vector3 = PLACES[npc_id]
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.global_position = Vector3(at.x, 600.0, at.z)
	var guard := 0
	while not w.streamer.ring_ready(at) and guard < 900:
		w.streamer.load_ring_slice(at)
		await step_ticks(1)
		guard += 1
	var from := at + Vector3(0.0, 0.0, back_m)
	p.set_profile(_profile_of_stage(stage))
	GameSession.place_player(p, Transform3D(Basis(), Vector3(from.x, _ground_y(from) + 0.2, from.z)))
	p.process_mode = Node.PROCESS_MODE_INHERIT
	var t: NpcTalker = null
	for i in 600:   # the encounter brings its people in once the giant is near
		t = _talker(npc_id)
		if t != null:
			break
		await step_ticks(1)
	var ids := []
	for n: Node in get_tree().get_nodes_in_group(NpcTalker.TALKER_GROUP):
		if (n as Node3D).global_position.distance_to(at) < 300.0:
			ids.append((n as NpcTalker).resolved_npc_id())
	assert_true(t != null, "%s's talker is in the world (near: %s)" % [npc_id, ids])
	if t == null:
		return Vector3.ZERO
	at = t.global_position
	from = at + Vector3(0.0, 0.0, back_m)
	GameSession.place_player(p, Transform3D(Basis(), Vector3(from.x, _ground_y(from) + 0.2, from.z)))
	p.camera_rig.yaw = TargetingRules.yaw_of(at - from)
	for i in 40:
		await get_tree().process_frame
	return HudQuestGiverMarks.head_of(_talker(npc_id))


static func _shown_of(marks: HudQuestGiverMarks, npc_id: String) -> Dictionary:
	for s: Dictionary in marks.shown():
		if str(s.npc) == npc_id:
			return s
	return {}


func test_the_hud_draws_the_marks_over_real_people() -> void:
	Quests.test_active = true
	w = (load(SCENE) as PackedScene).instantiate() as WorldRoot
	world.add_child(w)
	w.streamer.deterministic = true
	TestSpawn.disable_all_ai(w)
	var p := w.player()
	p.router.use_injection = true
	p.entity.apply_status("status.debug_invulnerable", NAN, -1.0, "test")
	var layer := CanvasLayer.new()
	world.add_child(layer)
	var hud := Hud.new()
	layer.add_child(hud)
	hud.player = p
	var marks: HudQuestGiverMarks = null
	for c: Node in hud.find_children("*", "HudQuestGiverMarks", true, false):
		marks = c as HudQuestGiverMarks
	assert_true(marks != null, "the HUD has the quest marks")
	if marks == null:
		return
	var view := marks.get_viewport_rect().size
	# Millford, a stage-1 giant 16 m from the Reeve
	await _look_at(p, TAMSIN, 1, 16.0)
	var now := marks.marks_now()
	assert_eq(str(now.get(TAMSIN, "")), "!", "a '!' over the Reeve (%s)" % now)
	assert_eq(str(now.get(BRAM, "")), "!", "a '!' over quarryman Bram (%s)" % now)
	var s := _shown_of(marks, TAMSIN)
	assert_false(s.is_empty(), "the Reeve's mark is on the screen (%s)" % [marks.shown()])
	if not s.is_empty():
		assert_true(Rect2(Vector2.ZERO, view).has_point(s.screen), "inside the view")
		assert_near(float(s.height_px), HudQuestGiverMarks.GLYPH_PX * maxf(1.0, view.y / 720.0), 0.01, "full size")
	# a conversation hides the marks; its end brings them back
	assert_true(Quests.start_dialogue(DIALOGUES[TAMSIN], TAMSIN) != null, "the Reeve talks")
	await get_tree().process_frame
	assert_eq(marks.shown().size(), 0, "no marks while a conversation runs")
	Quests.end_dialogue()
	marks.recheck()
	await get_tree().process_frame
	assert_false(_shown_of(marks, TAMSIN).is_empty(), "the marks are back after it")
	# her quest started: her "!" goes
	var q := str(_mark(TAMSIN).quest)
	assert_true(_talk(TAMSIN, str(_mark(TAMSIN).choice)), "the Reeve gives her quest")
	marks.recheck()
	await get_tree().process_frame
	assert_true(str(marks.marks_now().get(TAMSIN, "")) + str(_mark(TAMSIN).quest) != "!" + q,
		"no '!' for the Reeve's started quest (%s)" % marks.marks_now())
	# Brannock: nothing over Edda; the oath started, a '?' a stage-10 giant sees from 70 m
	await _look_at(p, EDDA, 1, 16.0)
	assert_eq(str(marks.marks_now().get(EDDA, "")), "", "no mark over Edda before the oath")
	Quests.start_quest("quest.oath_march")
	await _look_at(p, EDDA, 10, 70.0)
	assert_eq(str(marks.marks_now().get(EDDA, "")), "?", "a '?' over Edda (%s)" % marks.marks_now())
	s = _shown_of(marks, EDDA)
	assert_false(s.is_empty(), "the stage-10 giant sees Edda's '?' from 70 m (%s)" % [marks.shown()])
	if not s.is_empty():
		assert_true(Rect2(Vector2.ZERO, view).has_point(s.screen), "inside the view")
	print("    test_h5_quest_marks: %s" % [marks.shown()])
