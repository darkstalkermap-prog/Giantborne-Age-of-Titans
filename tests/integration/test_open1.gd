extends IntegrationSuite
## OPEN1 (docs/systems/OPEN1.md): a new player's first two minutes.
## - The opening (cutscene.descent): due on a New Game in the Valley only (never on a Continue, never twice in a game,
##   never with cutscenes off); it plays over the level (the world paused, its own camera, a column of golden light,
##   the narration), any key skips it at once, and it hands the game back - the play camera current, the world
##   running, the gameplay input - having moved its camera onto the play camera over its last ticks (handover).
## - New Game skips the creator (the starter giant); the creator stays one entry away, and the pause menu offers
##   "Change your look" in play.
## - The debug "PROTOTYPE PACING" sign is gone from the Valley.
## - The clean HUD's rules: the bars carry no numbers and fade out once nothing changes (back on a change, in combat
##   or at low health), only the filled hotbar slots show, the world signs hide, the tip fades after a while, the
##   tracker is one line - and "HUD style: Full" brings every part back.
## - The title's 3D backdrop: the giant in his light, a camera of its own.

const FLOW := "res://scenes/test/flow_test_level.tscn"
const VALLEY_SCENE := "res://scenes/world/valley.tscn"
const LAYOUT := "res://tools/data/valley_layout.json"

var level: Node3D
var stack: ScreenStack
var _cutscenes_were := true


func before_each() -> void:
	await super()
	_cutscenes_were = GameSession.cutscenes_on
	var layer := CanvasLayer.new()
	layer.layer = 10
	world.add_child(layer)
	stack = ScreenStack.new()
	layer.add_child(stack)
	GameSession.expansion = ExpansionState.defaults()
	await get_tree().process_frame


func after_each() -> void:
	GameSession.cutscenes_on = _cutscenes_were
	GameSession.descent_due = false
	GameSession.intro_due = false
	GameSession.loading_gate = null
	if is_instance_valid(stack):
		stack.close_all()
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	GameSession.expansion = ExpansionState.defaults()
	Settings.set_value(Hud.HUD_STYLE, Settings.DEFAULTS[Hud.HUD_STYLE], false)
	TitleBackdrop.force = false
	await super()


## Presses and lets go of `code`, so no key stays held for the suites that run after this one.
static func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)


# --------------------------------------------------------------------------- the opening

func test_the_descent_record_tells_the_story_in_a_few_lines() -> void:
	var rec := GameData.get_record(GameSession.DESCENT_ID)
	assert_false(rec.is_empty(), "cutscene.descent exists")
	assert_eq(str(rec.get("level", "")), GameSession.VALLEY_LEVEL_ID, "it plays in the Valley")
	var seconds := float(CutsceneRules.ticks_of(rec)) / 60.0
	assert_true(seconds >= 20.0 and seconds <= 40.0, "20-40 s long (%.1f s)" % seconds)
	var lines: Array = rec.get("lines", [])
	assert_true(lines.size() >= 2 and lines.size() <= 4, "2-4 narration lines (%d)" % lines.size())
	var story := " ".join(lines.map(func(l: Dictionary) -> String: return str(l.get("text", ""))))
	assert_true(story.contains("gods") and story.contains("golden light"), "the gods sent him down in golden light: %s" % story)
	assert_true((rec.get("beams", []) as Array).size() == 1, "one column of light")
	assert_true(int(rec.get("handover", 0)) > 0, "it hands over to the play camera")


func test_the_light_grows_lands_and_draws_back_up() -> void:
	var rec := GameData.get_record(GameSession.DESCENT_ID)
	var beam: Dictionary = (rec.beams as Array)[0]
	var a := int(beam.start)
	assert_false(bool(CutsceneRules.beam_at(beam, a - 1).visible), "not before it starts")
	var early := CutsceneRules.beam_at(beam, a + 10)
	var grown := CutsceneRules.beam_at(beam, a + int(beam.grow))
	assert_true(float(early.reach) < float(grown.reach) and is_equal_approx(float(grown.reach), 1.0),
		"it reaches down from the sky (%.2f, then %.2f)" % [float(early.reach), float(grown.reach)])
	assert_true(bool(CutsceneRules.beam_at(beam, int(beam.impact)).impact), "the ring on his landing")
	var lifted := CutsceneRules.beam_at(beam, int(beam.lift_start) + int(beam.lift))
	assert_true(is_equal_approx(float(lifted.lift), 1.0), "then the column draws back up into the sky")
	assert_eq(float(CutsceneRules.beam_at(beam, int(beam.lift_start) - 1).lift), 0.0, "not before")
	var ticks := CutsceneRules.ticks_of(rec)
	assert_eq(CutsceneRules.handover_at(rec, ticks - int(rec.handover) - 1), 0.0, "the camera is its own until the handover")
	assert_true(CutsceneRules.handover_at(rec, ticks - 1) > 0.97, "and on the play camera at the end")
	assert_true(CutsceneRules.dim_at(rec, 200) > 0.5 and CutsceneRules.dim_at(rec, ticks - 1) == 0.0,
		"the day darkens under the opened sky and comes back")


func test_the_descent_is_due_on_a_new_game_in_the_valley_only() -> void:
	var was_level := GameSession.level_id
	GameSession.cutscenes_on = true
	GameSession.level_id = GameSession.VALLEY_LEVEL_ID
	GameSession._check_intro("new_game")
	assert_true(GameSession.descent_due, "a New Game in the Valley")
	GameSession._check_intro("continue")
	assert_false(GameSession.descent_due, "not on a Continue")
	ExpansionState.note_seen(GameSession.expansion, GameSession.DESCENT_ID)
	GameSession._check_intro("new_game")
	assert_false(GameSession.descent_due, "not twice in a game")
	GameSession.expansion = ExpansionState.defaults()
	GameSession.cutscenes_on = false
	GameSession._check_intro("new_game")
	assert_false(GameSession.descent_due, "not with cutscenes off (headless, tool runs, --no-cutscenes)")
	GameSession.cutscenes_on = true
	GameSession.level_id = GameSession.WORLD_LEVEL_ID
	GameSession._check_intro("new_game")
	assert_false(GameSession.descent_due, "not in the world")
	GameSession.level_id = was_level
	GameSession.intro_due = false


func test_the_descent_plays_skips_on_any_key_and_hands_control_over() -> void:
	level = (load(FLOW) as PackedScene).instantiate() as Node3D
	world.add_child(level)
	await get_tree().process_frame
	var p := get_tree().get_first_node_in_group("player") as GiantPlayer
	assert_true(p != null, "the flow level's giant")
	var play_camera := get_viewport().get_camera_3d()
	GameSession.descent_due = true
	var played := GameSession.cutscenes_played.size()
	GameSession._on_level_entered_cutscene(Sim.tick, GameSession.VALLEY_LEVEL_ID, "new_game")
	for i in 3:
		await get_tree().process_frame
	assert_false(GameSession.descent_due, "due no more")
	assert_eq(GameSession.cutscenes_played.size(), played + 1, "the opening plays on entering the Valley")
	var s := stack.top() as CutsceneScreen
	assert_true(s != null and s.cutscene_id == GameSession.DESCENT_ID, "the descent, over the level")
	if s == null:
		return
	assert_true(get_tree().paused, "the world waits")
	assert_true(s.camera != null and s.camera.is_current(), "its own camera")
	assert_eq(s.beams.size(), 1, "the column of golden light stands in the world")
	for i in 90:
		await get_tree().physics_frame
	assert_true(s.tick > 40, "it runs (tick %d)" % s.tick)
	assert_true(s.subtitle() != "", "the narration speaks: %s" % s.subtitle())
	assert_true(CutsceneScreen.is_skip_press(_click()), "a click skips")
	_key(KEY_W)   # any key, not only Enter or Esc
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(stack.any_open(), "any key skips it at once")
	assert_true(s == null or not is_instance_valid(s) or s.skipped, "skipped")
	assert_false(get_tree().paused, "the world runs again")
	assert_true(ExpansionState.seen(GameSession.expansion, GameSession.DESCENT_ID), "seen: never again this game")
	assert_eq(get_viewport().get_camera_3d(), play_camera, "control handed back: the play camera")
	assert_true(p.visible, "the giant stands in the world again")
	assert_eq(InputRouter.context, InputRouter.Context.GAMEPLAY, "and the input is the game's")


static func _click() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev


# --------------------------------------------------------------------------- New Game, the pause menu

func test_new_game_skips_the_creator_with_a_ready_made_giant() -> void:
	var look := TitleScreen.starter_appearance()
	assert_eq(str(look.get("preset", "")), TitleScreen.STARTER_PRESET, "the starter preset")
	assert_true(Appearance.structure_errors(look).is_empty(), "a whole record: %s" % [Appearance.structure_errors(look)])
	GameSession.mode = GameSession.Mode.TITLE
	var title := stack.open("title") as TitleScreen
	title.button("New Game").pressed.emit()
	assert_false(stack.is_open("creator"), "New Game opens no creator")
	assert_true(bool(GameSession.last_mode_result.get("ok", false)), "it starts at once")
	assert_eq(str((GameSession.character.get("appearance", {}) as Dictionary).get("preset", "")), TitleScreen.STARTER_PRESET,
		"as the starter giant")
	stack.close_all()


func test_the_pause_menu_changes_the_look_in_play() -> void:
	var menu := stack.open("pause") as PauseMenu
	assert_false(menu.item_labels().has(PauseMenu.CHANGE_LOOK), "no giant, no look to change")
	stack.close_all()
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	await get_tree().process_frame
	menu = stack.open("pause") as PauseMenu
	assert_true(menu.item_labels().has(PauseMenu.CHANGE_LOOK), "in play: Change your look")
	menu.item(PauseMenu.CHANGE_LOOK).pressed.emit()
	var c := stack.top() as CreatorScreen
	assert_true(c != null and c.screen_name == "creator", "the character creator opens over the menu")
	if c != null:
		assert_eq(c.context, "shrine", "as a shrine opens it: free changes to the giant in play")
	assert_true(p != null, "the giant is still there")
	stack.close_all()


# --------------------------------------------------------------------------- the debug label, the clean HUD

func test_the_prototype_pacing_sign_is_gone() -> void:
	var scene := FileAccess.get_file_as_string(VALLEY_SCENE)
	assert_true(scene.length() > 0, "the Valley scene")
	assert_false(scene.to_upper().contains("PROTOTYPE PACING"), "no debug sign in the Valley")
	assert_false(FileAccess.get_file_as_string(LAYOUT).to_upper().contains("PROTOTYPE PACING"), "nor in its layout")


func test_the_bars_rules() -> void:
	assert_true(Hud.bars_shown(false, 99.0, false, 1.0), "the full HUD always shows them")
	assert_false(Hud.bars_shown(true, 99.0, false, 1.0), "clean: nothing changed for a while - faded")
	assert_true(Hud.bars_shown(true, 0.5, false, 1.0), "a change shows them")
	assert_true(Hud.bars_shown(true, 99.0, true, 1.0), "in combat")
	assert_true(Hud.bars_shown(true, 99.0, false, 0.2), "at low health")
	assert_true(Hud.slot_shown(false, 3, false), "full: every slot")
	assert_false(Hud.slot_shown(true, 3, false), "clean: an empty slot hides")
	assert_true(Hud.slot_shown(true, 0, true), "a filled one shows")
	assert_false(Hud.slot_shown(true, Hud.STOMP_SLOT, true), "no STOMP switch")
	assert_false(Hud.slot_shown(true, Hud.GRAB_SLOT, true, ""), "GRAB only when it can pick up")
	assert_true(Hud.slot_shown(true, Hud.GRAB_SLOT, true, "ready"), "ready")


func _hud(p: GiantPlayer) -> Hud:
	var layer := CanvasLayer.new()
	world.add_child(layer)
	var hud := Hud.new()
	layer.add_child(hud)
	hud.player = p
	return hud


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func test_the_clean_hud_fades_the_bars_and_shows_only_filled_slots() -> void:
	assert_eq(str(Settings.get_value(Hud.HUD_STYLE)), "clean", "the clean HUD by default")
	assert_eq(str(Settings.DEFAULTS.minimap), "off", "the mini-map off by default")
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	var hud := _hud(p)
	await _frames(2)
	var res: Control = hud.layout_controls().resources
	var labels: Array = (hud.get("_bar_labels") as Dictionary).values()
	assert_false((labels[0] as Label).visible, "no numbers on the bars")
	assert_false(hud.mode_line_text() != "" and (hud.get("_mode_label") as Label).visible, "no mode line")
	# nothing changes: after BAR_HOLD_S and the fade the bars are gone
	var frames := int((Hud.BAR_HOLD_S + Hud.BAR_FADE_S) * 60.0) + 30
	await _frames(frames)
	assert_true(hud.bars_alpha() < 0.05 and res.modulate.a < 0.05, "faded out while nothing changes (%.2f)" % hud.bars_alpha())
	p.entity.combatant.pools.stamina -= 30.0
	await _frames(int(Hud.BAR_FADE_S * 60.0) + 10)
	assert_true(hud.bars_alpha() > 0.95, "a change shows them again (%.2f)" % hud.bars_alpha())
	# the hotbar: the new giant's two abilities, no empty slot, no STOMP switch
	var shown := 0
	for i in Hud.HOTBAR_SLOTS:
		var root := (hud.get("_slots") as Array)[i].root as Control
		if root.visible:
			shown += 1
			assert_true(i == Hud.GRAB_SLOT or str(hud.slot_state(i).id) != "", "slot %d shows: it is filled" % i)
	var filled := 0
	for i in 9:
		if str(hud.slot_state(i).id) != "":
			filled += 1
	assert_true(shown >= filled and shown <= filled + 1, "only the filled slots show (%d of %d)" % [shown, filled])
	# HUD style Full brings every part back
	Settings.set_value(Hud.HUD_STYLE, "full", false)
	await _frames(2)
	assert_true((labels[0] as Label).visible, "full: the numbers")
	assert_true(hud.bars_alpha() >= 0.99, "full: the bars always show")
	var all := 0
	for i in Hud.HOTBAR_SLOTS:
		if ((hud.get("_slots") as Array)[i].root as Control).visible:
			all += 1
	assert_eq(all, Hud.HOTBAR_SLOTS, "full: every slot")


func test_the_clean_hud_hides_the_world_signs() -> void:
	var root := Node3D.new()
	root.add_to_group(LevelRoot.GROUP)
	var signs := Node3D.new()
	signs.name = Hud.SIGNS_NODE
	root.add_child(signs)
	world.add_child(root)
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	_hud(p)
	await _frames(2)
	assert_false(signs.visible, "clean: the level's signs hide")
	Settings.set_value(Hud.HUD_STYLE, "full", false)
	await _frames(2)
	assert_true(signs.visible, "full: they show")


func test_the_tip_is_brief_and_centred_and_fades() -> void:
	var Tip := load("res://ui/hud/tutorial_prompt.gd")
	var p := spawn_player(Vector3(0, 0.05, 0), 0.0)
	var hud := _hud(p)
	await _frames(2)
	var tip := hud.get_node("TutorialPrompt")
	var panel: Control = tip.layout_controls().tutorial_prompt
	var r := HudWidget.anchored_rect(panel, Vector2(1280, 720))
	assert_true(absf(r.get_center().x - 640.0) < 1.0, "centred (%s)" % r)
	assert_true(r.position.y < 360.0, "above the crosshair, under the top banners (%s)" % r)
	# the light-attack prompt, the first, is an action verb
	var first := GameData.get_record("tutorial.light")
	assert_true(str(first.get("text", "")).begins_with("Smash"), "the first tip is a verb: %s" % first.get("text", ""))
	assert_true(Tip != null and Tip.SHOW_S <= 10.0, "it shows for a few seconds")


# --------------------------------------------------------------------------- the title's backdrop

func test_the_title_backdrop_shows_the_giant_in_his_light() -> void:
	TitleBackdrop.force = true
	assert_true(TitleBackdrop.wanted(), "forced for the test (a display has it)")
	var b := TitleBackdrop.new()
	world.add_child(b)
	await _frames(2)
	assert_true(b.giant != null and is_instance_valid(b.giant), "the giant")
	assert_true(b.light != null and is_instance_valid(b.light), "in his column of light")
	assert_true(b.camera != null and b.camera.is_current(), "its own camera")
	var at := b.camera.global_position
	await _frames(30)
	assert_true(b.camera.global_position.distance_to(at) > 0.0001, "the camera drifts")
	assert_true(b.people.size() >= 2, "people at his feet")
	b.queue_free()
	await _frames(1)
