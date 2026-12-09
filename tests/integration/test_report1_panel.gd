extends IntegrationSuite
## REPORT1: the pause menu's "Send a report" and its panel (ReportScreen), with a pad and keys as P16 asks. The item
## sits after "Restart sandbox" and before "Quit to title", in the menu's items and in its focus walk; A opens the panel
## over the menu (the game stays paused) with the focus on Send; up reaches the text box, right from Send reaches Back;
## Back and pad B go back to the menu with the focus on "Send a report" again. A letter typed on the box starts the
## typing, Enter moves on to Send. Send outside the Web makes the report, copies it (the copy hook stands in for the
## clipboard) and saves the same text under user://reports/, and says so; a second press (and a second send() call)
## sends nothing more. A send in flight is the one send() returns; a late answer changes nothing; the panel opened again
## while one is in flight waits for it. Main makes the recorder in every mode, and the stack's screens are events of
## its record.

const MainScript := preload("res://scripts/main.gd")

var stack: ScreenStack
var copies: Array[String] = []
var _shared_before: FrameLog = null
var _reports_before := PackedStringArray()
var _made: Array[Node] = []
var _mode_before := 0


func before_each() -> void:
	await super()
	_mode_before = GameSession.mode
	copies.clear()
	ReportSender.copy_hook = func(text: String) -> void: copies.append(text)
	ReportSender.save_dir = ReportSender.SAVE_DIR
	ReportSender._current = null
	_shared_before = FrameRecorder.shared
	FrameRecorder.shared = FrameLog.new()
	_reports_before = _report_files()
	InputBindings.reset_device()
	# GUIDE1: the pause menu's item shows with the developer tools on (else it sits in Settings > Advanced > About)
	Settings.set_value(DevFlags.SETTING, true, false)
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
	InputBindings.reset_device()
	# the reports this suite saved go; the folder too when it was not there before
	for f in _report_files():
		if not _reports_before.has(f):
			DirAccess.remove_absolute(ReportSender.SAVE_DIR.path_join(f))
	if _reports_before.is_empty() and DirAccess.dir_exists_absolute(ReportSender.SAVE_DIR) \
			and DirAccess.get_files_at(ReportSender.SAVE_DIR).is_empty():
		DirAccess.remove_absolute(ReportSender.SAVE_DIR)
	ReportSender.copy_hook = Callable()
	ReportSender.save_dir = ReportSender.SAVE_DIR
	Settings.set_value(DevFlags.SETTING, false, false)
	ReportSender._current = null
	FrameRecorder.shared = _shared_before
	GameSession.mode = _mode_before
	await super()


# --------------------------------------------------------------------------- helpers

static func _report_files() -> PackedStringArray:
	if not DirAccess.dir_exists_absolute(ReportSender.SAVE_DIR):
		return PackedStringArray()
	return DirAccess.get_files_at(ReportSender.SAVE_DIR)


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = pressed
		e.device = 0
		Input.parse_input_event(e)
		await get_tree().process_frame
	await get_tree().process_frame


## A key pressed and released; `text` is the character it types ("" for none).
func _key(keycode: Key, text := "") -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = keycode
		k.physical_keycode = keycode
		k.unicode = text.unicode_at(0) if text != "" else 0
		k.pressed = pressed
		Input.parse_input_event(k)
		await get_tree().process_frame
	await get_tree().process_frame


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _name(c: Control) -> String:
	if c == null:
		return "<none>"
	return (c as Button).text if c is Button else str(c.name)


func _open_pause() -> PauseMenu:
	var menu := stack.open("pause") as PauseMenu
	await get_tree().process_frame
	await get_tree().process_frame
	return menu


## The pause menu, then its "Send a report" pressed with pad A: the panel on top.
func _open_panel() -> ReportScreen:
	var menu := await _open_pause()
	if menu == null:
		return null
	menu.item("Send a report").grab_focus()
	await _pad(JOY_BUTTON_A)
	await get_tree().process_frame
	return stack.top() as ReportScreen


# --------------------------------------------------------------------------- the pause menu

func test_the_pause_menu_has_it_in_its_items_and_its_focus_walk() -> void:
	var menu := await _open_pause()
	assert_true(menu != null, "the pause menu opens")
	if menu == null:
		return
	var labels := Array(menu.item_labels())
	var at := labels.find("Send a report")
	assert_true(at > 0, "an item of the main page (%s)" % [labels])
	assert_eq(labels[at - 1] if at > 0 else "", "Restart sandbox", "after Restart sandbox")
	assert_eq(labels[at + 1] if at > 0 and at + 1 < labels.size() else "", "Quit to title", "before Quit to title")
	assert_eq(_name(_focus()), "Resume", "Resume has the focus")
	var walk: Array = []
	for i in 4:
		await _pad(JOY_BUTTON_DPAD_DOWN)
		walk.append(_name(_focus()))
	assert_eq(walk, ["Character", "Restart sandbox", "Send a report", "Quit to title"], "down walks to it and past it")
	await _pad(JOY_BUTTON_DPAD_UP)
	assert_eq(_name(_focus()), "Send a report", "and up comes back to it")


# --------------------------------------------------------------------------- the panel

func test_the_panel_opens_over_the_menu_and_goes_back() -> void:
	var panel := await _open_panel()
	assert_true(panel != null, "A on the item opens the report panel on top")
	if panel == null:
		return
	assert_eq(stack.count(), 2, "over the pause menu")
	assert_true(get_tree().paused, "the game stays paused")
	assert_eq(_focus(), panel.send_button, "the focus starts on Send")
	var texts: Array = []
	for l: Node in panel.find_children("*", "Label", true, false):
		texts.append((l as Label).text)
	for t: String in [ReportScreen.TITLE, ReportScreen.EXPLAIN, ReportScreen.NOTE_LABEL]:
		assert_true(texts.has(t), "it says: %s" % t)
	assert_eq(ReportScreen.EXPLAIN, "This sends how smoothly the game ran in the last two minutes, your graphics " +
		"settings and your computer's graphics card and browser names.", "the line of what is sent")
	assert_eq([panel.send_button.text, panel.back_button.text], ["Send", "Back"], "its buttons")
	assert_eq(panel.status_text(), "", "nothing said yet")
	await _pad(JOY_BUTTON_DPAD_UP)
	assert_eq(_focus(), panel.note_box, "up: the text box")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	assert_eq(_focus(), panel.send_button, "down: Send")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	assert_eq(_focus(), panel.back_button, "right: Back")
	await _pad(JOY_BUTTON_A)
	await get_tree().process_frame
	assert_true(stack.top() is PauseMenu, "Back goes back to the pause menu")
	assert_eq(_name(_focus()), "Send a report", "with the focus on its item again")
	assert_true(get_tree().paused, "still paused")
	await _pad(JOY_BUTTON_A)
	await get_tree().process_frame
	assert_true(stack.top() is ReportScreen, "A opens it again")
	await _pad(JOY_BUTTON_B)
	await get_tree().process_frame
	assert_true(stack.top() is PauseMenu, "pad B goes back too")
	assert_eq(_name(_focus()), "Send a report", "to the item")
	assert_true(copies.is_empty() and _report_files() == _reports_before, "nothing sent on the way")


func test_a_letter_starts_the_typing_and_enter_moves_on_to_send() -> void:
	var panel := await _open_panel()
	if panel == null:
		fail("no panel")
		return
	await _pad(JOY_BUTTON_DPAD_UP)
	assert_eq(_focus(), panel.note_box, "up from Send: the box")
	assert_false(panel.note_box.is_editing(), "reached by the pad, it has the focus but is not typing")
	await _key(KEY_I, "I")
	await _key(KEY_T, "t")
	await _key(KEY_SPACE, " ")
	await _key(KEY_Q, "q")
	assert_eq(panel.note_box.text, "It q", "the letters typed (Q switches no page while typing)")
	assert_true(stack.top() == panel, "the panel is still on top")
	await _key(KEY_ENTER)
	assert_eq(_focus(), panel.send_button, "Enter: on to Send")
	assert_eq(panel.note_box.text, "It q", "the note kept")
	assert_true(copies.is_empty(), "Enter sent nothing")


func test_send_outside_the_web_copies_and_saves_the_report_once() -> void:
	var panel := await _open_panel()
	if panel == null:
		fail("no panel")
		return
	panel.note_box.text = "The river   "
	assert_eq(_focus(), panel.send_button, "Send has the focus")
	await _pad(JOY_BUTTON_A)
	assert_true(panel.sender != null and not panel.sender.busy, "sent (outside the Web the answer comes at once)")
	assert_eq(copies.size(), 1, "copied once")
	var new_files: Array = Array(_report_files()).filter(func(f: String) -> bool: return not _reports_before.has(f))
	assert_eq(new_files.size(), 1, "saved once under user://reports/")
	if copies.size() != 1 or new_files.size() != 1:
		return
	var path := ReportSender.SAVE_DIR.path_join(str(new_files[0]))
	assert_true(str(new_files[0]).begins_with("report_") and path.ends_with(".json"), "as report_<date>_<time>.json")
	assert_eq(FileAccess.get_file_as_string(path), copies[0], "the file holds the text copied")
	assert_eq(panel.sender.outcome.get("status"), "copied", "the outcome: copied")
	assert_eq(panel.sender.outcome.get("detail"), "no_store", "there is no store here")
	assert_eq(panel.sender.outcome.get("file"), path, "and where it was saved")
	var parsed: Variant = JSON.parse_string(copies[0])
	assert_true(parsed is Dictionary, "the copy is JSON")
	if parsed is Dictionary:
		var r := parsed as Dictionary
		for key: String in ["report", "game", "version", "build", "time_utc", "session_s", "note", "settings", "device",
				"now", "summary", "seconds", "hitches", "events"]:
			assert_true(r.has(key), "the report has %s" % key)
		assert_eq(r.get("note"), "The river", "with the note")
		assert_eq(r.get("game"), ReportBuilder.GAME, "the game's name")
		assert_false(r.has("page"), "no page outside the Web")
		assert_true(str(r.get("time_utc")).ends_with("Z"), "the time in UTC")
		assert_true(r.get("now", {}).get("screen") == "report", "sent from the report panel")
	var want := "%s %s" % [ReportScreen.COPIED_TEXT, ReportScreen.SAVED_TEXT % ProjectSettings.globalize_path(path)]
	assert_eq(panel.status_text(), want, "the panel says it was copied, and where it was saved")
	assert_true(panel.send_button.disabled, "Send stays off")
	assert_false(panel.note_box.editable, "and so does the box")
	assert_eq(_focus(), panel.back_button, "the focus moved on to Back")
	await _pad(JOY_BUTTON_A)
	assert_true(stack.top() == panel, "A again at once: the same press, let go - the panel stays to say how it went")
	panel.send()
	panel.send_button.pressed.emit()
	await get_tree().process_frame
	assert_eq(copies.size(), 1, "a second press sends nothing")
	new_files = Array(_report_files()).filter(func(f: String) -> bool: return not _reports_before.has(f))
	assert_eq(new_files.size(), 1, "nor saves")
	panel._sent_ms -= ReportScreen.BACK_GUARD_MS + 100
	await _pad(JOY_BUTTON_A)
	await get_tree().process_frame
	assert_true(stack.top() is PauseMenu, "a moment later Back goes back")
	assert_eq(_name(_focus()), "Send a report", "to the item")
	assert_eq(copies.size(), 1, "still one report")


func test_one_send_in_flight_and_its_answers() -> void:
	var s := ReportSender.new()
	s.busy = true
	s.json_text = "{\"report\":1}"
	ReportSender._current = s
	assert_true(ReportSender.send({"report": 2}, get_tree()) == s, "send() while one is in flight returns that one")
	assert_true(ReportSender.in_flight() == s, "in flight")
	var heard: Array = []
	s.finished.connect(func(o: Dictionary) -> void: heard.append(o))
	s._finish("sent:abc123")
	assert_eq(s.outcome, {"status": "sent", "detail": "sent:abc123", "id": "abc123"}, "the page's answer: sent")
	assert_eq(heard.size(), 1, "finished once")
	assert_true(copies.is_empty(), "nothing copied")
	s._finish("failed:timeout")
	assert_eq(heard.size(), 1, "a late answer changes nothing")
	assert_eq(s.outcome.status, "sent", "still sent")
	assert_true(ReportSender.in_flight() == null, "none in flight")
	assert_eq(ReportScreen.outcome_text(s.outcome), ReportScreen.SENT_TEXT, "the panel says: sent")
	var codes := {
		"refused:quota_exceeded": ReportScreen.FULL_TEXT + " " + ReportScreen.COPIED_TEXT,
		"refused:resource_exhausted": ReportScreen.BUSY_TEXT + " " + ReportScreen.COPIED_TEXT,
		"failed:rate_limited": ReportScreen.BUSY_TEXT + " " + ReportScreen.COPIED_TEXT,
		"refused:not_granted": ReportScreen.COPIED_TEXT,
		"failed:unavailable": ReportScreen.COPIED_TEXT,
		"no_store": ReportScreen.COPIED_TEXT,
	}
	for code: String in codes:
		assert_eq(ReportScreen.outcome_text({"status": "copied", "detail": code}), codes[code], "said for %s" % code)
	var t := ReportSender.new()
	t.busy = true
	t.json_text = "{\"report\":3}"
	ReportSender.save_dir = "user://test_tmp_report1"
	t._finish("refused:not_granted")
	ReportSender.save_dir = ReportSender.SAVE_DIR
	assert_eq(copies, ["{\"report\":3}"], "a refusal copies the report")
	var saved := str(t.outcome.get("file", ""))
	assert_true(saved.begins_with("user://test_tmp_report1/") and FileAccess.file_exists(saved), "and saves it here")
	if FileAccess.file_exists(saved):
		DirAccess.remove_absolute(saved)
	DirAccess.remove_absolute("user://test_tmp_report1")


func test_the_panel_opened_again_waits_for_the_send_in_flight() -> void:
	var s := ReportSender.new()
	s.busy = true
	s.json_text = "{}"
	ReportSender._current = s
	var panel := await _open_panel()
	if panel == null:
		fail("no panel")
		return
	assert_eq(panel.status_text(), ReportScreen.SENDING_TEXT, "it says Sending...")
	assert_true(panel.send_button.disabled, "Send is off: one send at a time")
	assert_eq(_focus(), panel.back_button, "the focus on Back")
	s._finish("sent:xyz")
	assert_eq(panel.status_text(), ReportScreen.SENT_TEXT, "then: sent")
	assert_true(copies.is_empty(), "nothing copied")


## The page's side (web/launcher.html; tools/web/test_report_bridge.mjs runs it outside a browser): the function the
## game calls, its statuses, and the codes the panel names among the page's refusals.
func test_the_launcher_has_the_bridge_the_game_calls() -> void:
	var html := FileAccess.get_file_as_string("res://web/launcher.html")
	var from := html.find("// <report>")
	var to := html.find("// </report>")
	assert_true(from > 0 and to > from, "the launcher's report block")
	if not (from > 0 and to > from):
		return
	var block := html.substr(from, to - from)
	assert_true(block.contains("window.%s = Object.freeze({" % ReportSender.BRIDGE)
		and block.contains("send: function (jsonText) {"), "window.%s.send(jsonText)" % ReportSender.BRIDGE)
	for status: String in ["'sent:' + ref.id", "return 'no_store';", "'refused:' : 'failed:'", "'failed:timeout'",
			"'failed:bad_report'", "'failed:error'"]:
		assert_true(block.contains(status), "it answers %s" % status)
	assert_true(block.contains("db.collection(REPORTS).doc()") and block.contains("const REPORTS = 'reports';"),
		"one document in the reports collection")
	assert_true(block.contains("const host = window.claude;") and html.count("host.use('db')") == 1,
		"the one place that asks for the store")
	for code: String in ReportScreen.FULL_CODES + ["resource_exhausted"]:
		assert_true(block.contains("'%s'" % code), "the page refuses with %s" % code)
	assert_true(html.find("// <report>") < html.find("// <parts>"), "set up before the game can start")


# --------------------------------------------------------------------------- the recorder in the game

func test_main_makes_the_recorder_and_the_screens_are_events() -> void:
	FrameRecorder.shared = null
	GameSession.mode = GameSession.Mode.TITLE
	var main := MainScript.new() as Node
	_made.append(main)
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var found: Array = main.get_children().filter(func(n: Node) -> bool: return n is FrameRecorder)
	assert_eq(found.size(), 1, "Main makes one")
	if found.size() != 1:
		return
	var r := found[0] as FrameRecorder
	assert_true(r.is_processing() and r.process_mode == Node.PROCESS_MODE_ALWAYS, "always counting, paused too")
	assert_true(FrameRecorder.shared != null and r.record == FrameRecorder.shared, "it fills the game's record")
	if FrameRecorder.shared == null:
		return
	var whats: Array = FrameRecorder.shared.events.map(func(e: Array) -> String: return str(e[1]))
	assert_true(whats.has("scene"), "Main's start is an event")
	stack.open("pause")
	await get_tree().process_frame
	stack.close_all()
	whats = FrameRecorder.shared.events.map(func(e: Array) -> String: return "%s %s" % [e[1], e[2]])
	assert_true(whats.has("menu_open pause") and whats.has("menu_close pause"), "a screen opened and closed")
	r.add_frame(0.2)
	assert_eq(FrameRecorder.shared.hitches.size(), 1, "a long frame is a hitch")
	if FrameRecorder.shared.hitches.size() == 1:
		var ctx: Dictionary = FrameRecorder.shared.hitches[0].ctx
		for key: String in ["screen", "mode", "level", "camera", "people", "creatures", "enemies", "titans", "loading",
				"paused", "focused"]:
			assert_true(ctx.has(key), "its context has %s" % key)
		assert_eq(ctx.get("mode"), "title", "on the title")
	main.queue_free()
	await get_tree().process_frame
	assert_eq(FrameRecorder._feeder, 0, "gone with Main")
