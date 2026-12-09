extends IntegrationSuite
## GUIDE1 (the new-player audit: readable, friendly guidance and progress that is hard to lose):
##   * every tip has a short form (8 words or fewer) and neither form is ever cut - each fits its box on both devices;
##   * every quest step fits the clean tracker's two lines, with no "..." anywhere;
##   * the clean hotbar names no reason unless a press of an unusable slot flashes it; plain words (Magic, Rage);
##   * Difficulty: Story / Normal, the giant's story status, the death screen's offer after two deaths in one fight,
##     its "what beat you" line and a hint for every titan and boss;
##   * "Saved 2 min ago"; the confirm box; the developer tools hidden by default; Settings' Basic and Advanced pages;
##   * the clean compass's fewer marks; the map's fit and its lock words; the pause menu's "What to do next" card.

const PromptScript := preload("res://ui/hud/tutorial_prompt.gd")
const TrackerScript := preload("res://ui/hud/quest_tracker.gd")

var stack: ScreenStack
var _made: Array[Node] = []


func before_each() -> void:
	await super()
	Difficulty.reset()
	var layer := CanvasLayer.new()
	layer.layer = 10
	world.add_child(layer)
	stack = ScreenStack.new()
	stack.name = "ScreenStack"
	layer.add_child(stack)
	await get_tree().process_frame


func after_each() -> void:
	if is_instance_valid(stack):
		stack.close_all()
	for n in _made:
		if is_instance_valid(n):
			n.queue_free()
	_made.clear()
	get_tree().paused = false
	InputRouter.set_context(InputRouter.Context.GAMEPLAY)
	Difficulty.reset()
	Settings.set_value(Difficulty.SETTING, Difficulty.NORMAL, false)
	Settings.set_value(DevFlags.SETTING, false, false)
	await super()


func _keep(n: Node) -> Node:
	_made.append(n)
	return n


# --------------------------------------------------------------------------- tips

func test_every_tip_has_a_short_form() -> void:
	var tips := GameData.records_of_type("tutorial_prompt")
	assert_true(tips.size() >= 40, "every tip is checked (%d)" % tips.size())
	var bad := PackedStringArray()
	for rec: Dictionary in tips:
		var short := str(rec.get("short", ""))
		if short == "":
			bad.append("%s: no short form" % rec.id)
		elif TutorialText.word_count(short) > TutorialText.SHORT_MAX_WORDS:
			bad.append("%s: %d words" % [rec.id, TutorialText.word_count(short)])
		for p in TutorialText.placeholders_in(short):
			if not TutorialText.is_known(p):
				bad.append("%s: unknown {%s}" % [rec.id, p])
	assert_eq(bad, PackedStringArray(), "every tip has a short form of 8 words or fewer")
	assert_eq(TutorialText.text_of({"text": "long words", "short": "short"}, true), "short", "the clean HUD: the short form")
	assert_eq(TutorialText.text_of({"text": "long words", "short": "short"}, false), "long words", "the full HUD: all of it")
	assert_eq(TutorialText.text_of({"text": "long words"}, true), "long words", "no short form: the text")


## Every tip, both forms, both devices: the panel holds all its lines inside its region (never cut, never over).
func test_no_tip_is_ever_cut() -> void:
	var prompt := _keep(PromptScript.new()) as Control
	add_child(prompt)
	await get_tree().process_frame
	var label := prompt.get("_label") as Label
	var panel := prompt.get("_panel") as PanelContainer
	var font := label.get_theme_font("font")
	var flags := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var over := PackedStringArray()
	var measured := 0
	for clean: bool in [true, false]:
		prompt.call("_place", clean)
		var width: float = PromptScript.text_width(clean)
		var size: int = PromptScript.font_size(clean)
		var limit: float = prompt.call("max_clean_height") if clean else PromptScript.FULL_MAX_H
		for rec: Dictionary in GameData.records_of_type("tutorial_prompt"):
			for pad: bool in [false, true]:
				var text := TutorialText.resolve(TutorialText.text_of(rec, clean), pad)
				var lines := roundi(font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size, -1,
					flags).y / font.get_height(size))
				label.text = text
				prompt.call("_fit")
				var h := panel.get_combined_minimum_size().y
				measured += 1
				if clean and lines > PromptScript.CLEAN_LINES:
					over.append("%s (clean, %s): %d lines" % [rec.id, "pad" if pad else "keys", lines])
				if h > limit + 0.5:
					over.append("%s (%s, %s): %.0f px > %.0f" % [rec.id, "clean" if clean else "full",
						"pad" if pad else "keys", h, limit])
	assert_true(measured > 160, "every tip measured in both styles on both devices (%d)" % measured)
	assert_eq(over, PackedStringArray(), "no tip overflows its box")
	assert_eq(label.max_lines_visible, -1, "and the label never hides a line")


func test_the_tips_setting_and_the_journal_keep_them() -> void:
	assert_eq(Settings.DEFAULTS.get(PromptScript.SHOW_SETTING), true, "tips show by default")
	var flags := {}
	var light := GameData.get_record("tutorial.light")
	if light.is_empty():
		light = GameData.records_of_type("tutorial_prompt")[0]
	flags[TutorialDirector.seen_flag(str(light.id))] = true
	var seen := JournalScreen.seen_tips(flags, false)
	assert_eq(seen.size(), 1, "the journal lists the tips seen (%s)" % [seen])
	assert_true(str(seen).contains(TutorialText.resolve(str(light.text), false).substr(0, 12)),
		"with their whole text: %s" % [seen])
	assert_eq(JournalScreen.seen_tips({}, false).size(), 0, "none seen: none listed")


# --------------------------------------------------------------------------- the quest tracker

func test_every_quest_step_fits_the_clean_tracker() -> void:
	var probe := _keep(HudKit.label("", HudKit.TEXT)) as Label
	add_child(probe)
	var font := probe.get_theme_font("font")
	var flags := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var over := PackedStringArray()
	var steps := 0
	for rec: Dictionary in GameData.records_of_type("quest"):
		for st: Dictionary in rec.get("stages", []):
			var t := str(st.get("objective", ""))
			if t == "":
				continue
			steps += 1
			var n := roundi(font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, TrackerScript.TEXT_WIDTH,
				HudKit.TEXT, -1, flags).y / font.get_height(HudKit.TEXT))
			if n > TrackerScript.CLEAN_LINES:
				over.append("%s: %s (%d lines)" % [rec.id, t, n])
			if t.contains("...") or t.contains("…"):
				over.append("%s: an ellipsis in %s" % [rec.id, t])
	assert_true(steps > 60, "every step measured (%d)" % steps)
	assert_eq(over, PackedStringArray(), "every step fits two clean lines whole")
	var tut := str(GameData.get_record("quest.tutorial").get("stages", []))
	assert_false(tut.contains("Heavy Footfall") or tut.contains("x3"), "the tutorial's steps in plain words")
	assert_eq(TrackerScript.xp_text(60, false), "+60 XP", "XP gains read +60 XP")
	assert_false(TrackerScript.xp_text(60, false).contains("rototype"), "no pacing words for players")


# --------------------------------------------------------------------------- the hotbar's words

func test_the_clean_hotbar_names_no_reason_unless_a_press_flashes_it() -> void:
	assert_eq(Hud.clean_reason("Rage", false), "", "no reason words on the clean hotbar")
	assert_eq(Hud.clean_reason("Rage", true), "Rage", "a press of an unusable slot flashes it")
	assert_eq(Hud.reason_text("essence", null), "Magic", "plain words: Magic")
	assert_eq(Hud.reason_text("fury", null), "Rage", "and Rage")


# --------------------------------------------------------------------------- difficulty and the death screen

func test_difficulty_story_and_normal() -> void:
	assert_eq(Settings.DEFAULTS.get(Difficulty.SETTING), Difficulty.NORMAL, "Normal by default")
	assert_true(Settings.ENUMS.get(Difficulty.SETTING, []).has(Difficulty.STORY), "Story can be chosen")
	var st := GameData.get_record(Difficulty.STATUS)
	assert_false(st.is_empty(), "the story status exists")
	assert_true(float(st.get("modifiers", {}).get("damage_taken_mult", 1.0)) <= 0.5, "and makes hits much softer")
	assert_false(Difficulty.story_now(), "Normal: no story")
	Settings.set_value(Difficulty.SETTING, Difficulty.STORY, false)
	assert_true(Difficulty.story_now(), "Story chosen")
	var p := spawn_player(Vector3.ZERO)
	await step_ticks(1)
	Difficulty.keep(p)
	assert_true(p.entity.combatant.statuses.has(Difficulty.STATUS), "the giant takes the story status")
	queue_hit("tester", "player", Vector3(0, 0, -2), 20.0)
	await step_ticks(2)
	var soft := p.entity.combatant.pools.health_max - p.entity.combatant.pools.health
	Settings.set_value(Difficulty.SETTING, Difficulty.NORMAL, false)
	Difficulty.keep(p)
	assert_false(p.entity.combatant.statuses.has(Difficulty.STATUS), "Normal again: it comes off")
	var before := p.entity.combatant.pools.health
	queue_hit("tester", "player", Vector3(0, 0, -2), 20.0)
	await step_ticks(2)
	var full := before - p.entity.combatant.pools.health
	assert_true(soft > 0.0 and full > soft * 2.0, "Story hits much softer (%.1f vs %.1f)" % [soft, full])


func test_two_deaths_in_one_fight_offer_an_easier_fight() -> void:
	var boss := ""
	for roster: Dictionary in GameData.records_of_type("titan_roster"):
		boss = str(roster.titans[0].boss_ids[0])
	assert_true(boss != "", "a titan's boss fight")
	Difficulty.note_death("player", "", PackedStringArray([boss]))
	var info := Difficulty.last_death
	assert_true(str(Difficulty.cause_line(info)).ends_with(" got you"), "what beat him: %s" % Difficulty.cause_line(info))
	assert_true(str(info.hint) != "" and str(info.hint) != Difficulty.BOSS_HINT, "the titan's own hint: %s" % info.hint)
	assert_false(Difficulty.offer_easier(), "one death: no offer yet")
	Difficulty.note_death("player", "", PackedStringArray([boss]))
	assert_true(Difficulty.offer_easier(), "the second death in the fight: the offer")
	Difficulty.make_fight_easier()
	assert_true(Difficulty.story_now(), "Story for this fight")
	assert_false(Difficulty.offer_easier(), "and no offer again while it lasts")
	Difficulty.fight_ended(boss)
	assert_false(Difficulty.story_now(), "the fight over: Normal again")
	assert_eq(Difficulty.cause_line({}), "You fell", "nothing struck him")
	Settings.set_value(Difficulty.SETTING, Difficulty.STORY, false)
	Difficulty.note_death("player", "", PackedStringArray([boss]))
	Difficulty.note_death("player", "", PackedStringArray([boss]))
	assert_false(Difficulty.offer_easier(), "Story already: no offer")


func test_every_titan_and_boss_has_a_death_hint() -> void:
	var missing := PackedStringArray()
	var enemies := {}
	for roster: Dictionary in GameData.records_of_type("titan_roster"):
		for t: Dictionary in roster.get("titans", []):
			enemies[str(t.get("enemy", ""))] = true
	for rec: Dictionary in GameData.records_of_type("enemy"):
		if rec.has("boss"):
			enemies[str(rec.id)] = true
	assert_true(enemies.size() >= 8, "the titans and bosses (%d)" % enemies.size())
	for id: String in enemies:
		var rec := GameData.get_record(id)
		var h := str(rec.get("death_hint", ""))
		if h == "":
			missing.append(id)
		elif TutorialText.word_count(h) > 14:
			missing.append("%s: %d words" % [id, TutorialText.word_count(h)])
	assert_eq(missing, PackedStringArray(), "a short death hint for each")


func test_the_death_screen_buttons() -> void:
	var hud := _keep(Hud.new()) as Hud
	add_child(hud)
	await get_tree().process_frame
	Difficulty.last_death = {"key": "boss:x", "name": "the Stormcaller", "hint": "Leave the deep water.", "count": 2}
	hud.call("_fill_death")
	var s := hud.death_state()
	assert_eq(str(s.cause), "The Stormcaller got you", "what beat him")
	assert_eq(str(s.hint), "Leave the deep water.", "the hint")
	assert_true(bool(s.offer), "the offer after two deaths")
	assert_eq(hud.death_choice(), "again", "Try again is chosen first")
	hud.death_move(1)
	assert_eq(hud.death_choice(), "easier_fight", "then this fight easier")
	hud.death_move(1)
	assert_eq(hud.death_choice(), "easier_always", "then always Story")
	hud.death_move(1)
	assert_eq(hud.death_choice(), "again", "wrapping")
	Difficulty.last_death = {"key": "boss:x", "name": "the Stormcaller", "hint": "Leave the deep water.", "count": 1}
	hud.call("_fill_death")
	assert_false(bool(hud.death_state().offer), "one death: only Try again")
	hud.death_move(1)
	assert_eq(hud.death_choice(), "again", "nothing else to choose")
	const MainScript := preload("res://scripts/main.gd")
	Difficulty.last_death = {"key": "boss:x", "count": 2}
	MainScript.apply_death_choice("easier_fight")
	assert_eq(Difficulty.story_fight, "boss:x", "this fight made easier")
	MainScript.apply_death_choice("easier_always")
	assert_eq(str(Settings.get_value(Difficulty.SETTING)), Difficulty.STORY, "the setting switched to Story")


# --------------------------------------------------------------------------- saving

func test_saved_ago_words() -> void:
	assert_eq(GameSession.saved_ago_text(-1.0), "Not saved yet", "no save")
	assert_eq(GameSession.saved_ago_text(20.0), "Saved just now", "seconds ago")
	assert_eq(GameSession.saved_ago_text(130.0), "Saved 2 min ago", "minutes ago")
	assert_eq(GameSession.saved_ago_text(2.0 * 3600.0 + 10.0), "Saved 2 hr ago", "hours ago")
	assert_eq(Settings.DEFAULTS.get("autosave"), true, "autosave on by default")
	assert_true(GameSession.AUTOSAVE_S >= 60.0, "never more often than a minute (%.0f s)" % GameSession.AUTOSAVE_S)


func test_the_confirm_box() -> void:
	var box := _keep(ConfirmBox.new()) as ConfirmBox
	add_child(box)
	var said: Array = []
	box.ask("Sure?", func() -> void: said.append("yes"), "Go", "Stay")
	await get_tree().process_frame
	assert_true(box.visible, "it shows")
	assert_eq(box.yes_button.text, "Go", "its yes")
	assert_true(box.no_button.has_focus(), "No has the focus (a stray press is safe)")
	box.answer(false)
	assert_false(box.visible, "No closes it")
	assert_eq(said, [], "and does nothing")
	box.ask("Sure?", func() -> void: said.append("yes"))
	box.yes_button.pressed.emit()
	assert_eq(said, ["yes"], "Yes does it")


# --------------------------------------------------------------------------- the developer tools and Settings

func test_the_developer_tools_are_hidden_by_default() -> void:
	assert_eq(Settings.DEFAULTS.get(DevFlags.SETTING), false, "off by default")
	GameSession.mode = GameSession.Mode.TITLE
	var title := stack.open("title") as TitleScreen
	await get_tree().process_frame
	assert_false(title.button("Sandbox").visible, "no Sandbox on the title")
	assert_false((title.get("_version") as Control).visible, "no version on the title")
	stack.close_all()
	var menu := stack.open("pause") as PauseMenu
	await get_tree().process_frame
	assert_false(Array(menu.item_labels()).has("Send a report"), "no report item on the pause menu")
	var pages := menu.settings_pages()
	pages.show_sub_page("Advanced")
	assert_true(pages.report_button != null and pages.report_button.visible, "Send a report sits in Settings > Advanced")
	assert_true(DevFlags.version_line() != "", "and the version under About")
	stack.close_all()
	Settings.set_value(DevFlags.SETTING, true, false)
	title = stack.open("title") as TitleScreen
	await get_tree().process_frame
	assert_true(title.button("Sandbox").visible, "developer tools on: the Sandbox shows")
	stack.close_all()


func test_settings_basic_and_advanced() -> void:
	var pages := SettingsPages.new()
	var page := _keep(pages.build_settings()) as Control
	add_child(page)
	await get_tree().process_frame
	assert_eq(pages.sub_page(), "Basic", "Basic first")
	var labels := func() -> Array:
		var out: Array = []
		for row: Array in pages.settings_rows().slice(1):
			var cell: Node = row[0]
			while cell != null and not (cell.get_parent() is GridContainer):
				cell = cell.get_parent()
			var l := cell.get_parent().get_child(cell.get_index() - 1) as Label if cell != null and cell.get_index() > 0 \
				else null
			out.append(l.text if l != null else "")
		return out
	var basic: Array = labels.call()
	for want: String in ["Difficulty", "Volume", "Graphics quality", "Show tips"]:
		assert_true(basic.any(func(t: String) -> bool: return t.begins_with(want)), "Basic has %s (%s)" % [want, basic])
	assert_true(basic.any(func(t: String) -> bool: return t.begins_with("Screen style")), "and the HUD style")
	assert_true(basic.size() <= 16, "a short page (%d rows)" % basic.size())
	pages.show_sub_page("Advanced")
	var advanced: Array = labels.call()
	assert_true(advanced.any(func(t: String) -> bool: return t.begins_with("Save by itself")), "Advanced has autosave")
	assert_true(advanced.any(func(t: String) -> bool: return t.begins_with("Developer tools")), "and the developer tools")
	assert_eq(pages.all_setting_rows().size(), basic.size() + advanced.size(), "every row on one of the two pages")


# --------------------------------------------------------------------------- the compass, the map, the card

func test_the_clean_compass_shows_fewer_marks() -> void:
	var marks := [
		{"kind": "objective", "id": "q", "distance": 300.0},
		{"kind": "unknown", "id": "a", "distance": 900.0},
		{"kind": "unknown", "id": "b", "distance": 100.0},
		{"kind": "unknown", "id": "c", "distance": 200.0},
		{"kind": "poi", "id": "known", "distance": 50.0},
		{"kind": "quest_giver", "id": "g", "distance": 80.0},
	]
	var kept := HudCompass.clean_markers(marks).map(func(m: Dictionary) -> String: return str(m.id))
	assert_eq(kept, ["q", "b", "c"], "the goal and the two nearest unfound places")


func test_the_map_fits_what_was_seen() -> void:
	var bounds := Rect2(-4000, -4000, 8000, 8000)
	var r := MapScreen.fit_rect(bounds, {}, {}, [Vector2(100, 100), Vector2(300, 200)])
	assert_true(r.has_point(Vector2(100, 100)) and r.has_point(Vector2(300, 200)), "the points inside")
	assert_true(r.size.x >= MapScreen.FIT_MIN_M and r.size.x < 2000.0, "fitted, not the whole world (%s)" % r)
	assert_eq(MapScreen.fit_rect(bounds, {}, {}, []), bounds, "nothing known: the whole map")
	assert_false(MapScreen.TOO_BIG.contains("stage"), "no stage numbers")


func test_the_pause_menus_what_to_do_next_card() -> void:
	var menu := stack.open("pause") as PauseMenu
	await get_tree().process_frame
	menu.refresh_next()
	assert_true(menu.next_text() != "" or not Quests.is_active(), "the card's text")
	assert_eq(PauseMenu.NEXT_TITLE, "What to do next", "its title")
	assert_true(menu.get("_saved") is Label, "the saved line")
	var saved := str((menu.get("_saved") as Label).text)
	assert_eq(saved, GameSession.saved_line(), "the saved line (none where there are no checkpoints)")
	stack.close_all()
