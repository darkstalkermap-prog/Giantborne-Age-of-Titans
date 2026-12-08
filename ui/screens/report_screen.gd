class_name ReportScreen
extends UiScreen
## REPORT1 (the owner: "a button or something where I can send a report and give you data"): the small panel the pause
## menu's "Send a report" opens over it (ScreenStack SCREENS["report"]; docs/systems/REPORT1.md). It pauses the game.
##
## A title, one plain line of what is sent, a text box "What happened? (optional)" (at most ReportBuilder.NOTE_CHARS
## characters) and Send and Back. Send makes the report (ReportBuilder.make: the last two minutes FrameRecorder kept)
## and sends it once (ReportSender): the line under the box says "Sending...", then "Sent. Thank you!" when the store
## took it, or that the report was copied for the chat instead (no store here, a refusal, a failure; a full store and
## too many reports say so first; outside the Web also where the file was saved). Send works once a panel: it stays
## off after the press, so a second press never sends again (the focus moves on to Back, which lets a press go for a
## moment: BACK_GUARD_MS). Back (or Esc / pad B) goes back to the pause menu, which puts the focus back on its "Send a
## report".
##
## Pad and keyboard (P16): the text box, then Send and Back in one row; the focus starts on Send (one press sends). On
## the box Enter (pad A) starts typing - and so does any letter typed - and Enter again moves on to Send; a mouse click
## types at once.

const TITLE := "Send a report"
const EXPLAIN := "This sends how smoothly the game ran in the last two minutes, your graphics settings and your computer's graphics card and browser names."
const NOTE_LABEL := "What happened? (optional)"
const SENDING_TEXT := "Sending..."
const SENT_TEXT := "Sent. Thank you!"
## The one line that names the chat the report is pasted into.
const COPIED_TEXT := "Could not send from here, so the report is copied. Paste it into your chat with Claude."
## Said before COPIED_TEXT when the store is full, and when too many reports were sent in a short time.
const FULL_TEXT := "The report box is full."
const BUSY_TEXT := "Too many reports were sent just now."
## Outside the Web, after COPIED_TEXT: where the report was saved.
const SAVED_TEXT := "It is also saved as %s"
## The store's codes (the page's status after "refused:" or "failed:") that FULL_TEXT and BUSY_TEXT name: the store is
## full; too many writes in a short time (rate_limited: a name some stores give it, which the page passes on as
## "failed:rate_limited").
const FULL_CODES := ["quota_exceeded"]
const BUSY_CODES := ["resource_exhausted", "rate_limited"]
## Send goes off once pressed, so the focus moves on to Back: a press of Back this soon after Send is the same press
## again (a double press, a hand still on the button), not a wish to leave, and is let go - the panel stays to say
## how the send went. Esc and pad B go back at once.
const BACK_GUARD_MS := 800

var note_box: LineEdit
var send_button: Button
var back_button: Button
var status_label: Label
## The send of this panel (null until Send).
var sender: ReportSender = null
## The report this panel made (tests).
var report: Dictionary = {}
var _sent_ms := -1000000


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var frame := UiKit.panel(Color(0.08, 0.09, 0.11, 1.0))   # opaque: the pause menu's items do not read through it
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.custom_minimum_size = Vector2(600, 0)
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	frame.grow_horizontal = Control.GROW_DIRECTION_BOTH   # it grows round the centre to fit its text
	frame.grow_vertical = Control.GROW_DIRECTION_BOTH
	var margins := frame.get_theme_stylebox("panel") as StyleBoxFlat
	if margins != null:
		margins.content_margin_left = 24
		margins.content_margin_right = 24
		margins.content_margin_top = 18
		margins.content_margin_bottom = 18
	add_child(frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	frame.add_child(v)
	var title := UiKit.label(TITLE, 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(UiKit.body(EXPLAIN, UiKit.BODY_PX, UiKit.MUTED))
	v.add_child(UiKit.label(NOTE_LABEL, UiKit.BODY_PX))
	note_box = LineEdit.new()
	note_box.name = "Note"
	note_box.max_length = ReportBuilder.NOTE_CHARS
	note_box.custom_minimum_size = Vector2(0, 40)
	note_box.add_theme_font_size_override("font_size", UiKit.BODY_PX)
	note_box.focus_mode = Control.FOCUS_ALL
	note_box.gui_input.connect(_on_note_input)
	note_box.text_submitted.connect(_on_note_submitted)
	v.add_child(note_box)
	status_label = UiKit.body("", UiKit.BODY_PX, UiKit.TEXT)
	status_label.name = "Status"
	status_label.custom_minimum_size = Vector2(0, 44)   # room for two lines: the panel does not jump when it speaks
	v.add_child(status_label)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	v.add_child(buttons)
	send_button = UiKit.button("Send", 20)
	send_button.custom_minimum_size = Vector2(150, 0)
	send_button.pressed.connect(send)
	buttons.add_child(send_button)
	back_button = UiKit.button("Back", 20)
	back_button.custom_minimum_size = Vector2(150, 0)
	back_button.pressed.connect(_on_back)
	buttons.add_child(back_button)


## A send still in flight (this panel was closed while it was sending) is shown again until it answers.
func on_open() -> void:
	var busy := ReportSender.in_flight()
	if busy != null:
		_wait_for(busy)


func first_focus() -> Control:
	return send_button if UiNav.focusable(send_button) else back_button


## The text box, then Send and Back (P16).
func focus_rows() -> Array:
	return [[note_box], [send_button, back_button]]


## Send: makes the report and sends it, once (the button stays off afterwards).
func send() -> void:
	if sender != null:
		return
	_sent_ms = Time.get_ticks_msec()
	send_button.disabled = true
	note_box.editable = false
	_say(SENDING_TEXT, UiKit.TEXT)
	report = ReportBuilder.make(get_tree(), note_box.text)
	_wait_for(ReportSender.send(report, get_tree()))
	refresh_focus()


## The line under the box now (tests).
func status_text() -> String:
	return status_label.text if status_label != null else ""


func _wait_for(s: ReportSender) -> void:
	sender = s
	send_button.disabled = true
	note_box.editable = false
	if s.busy:
		_say(SENDING_TEXT, UiKit.TEXT)
		if not s.finished.is_connected(_on_finished):
			s.finished.connect(_on_finished, CONNECT_ONE_SHOT)
	else:
		_on_finished(s.outcome)


func _on_finished(outcome: Dictionary) -> void:
	_say(outcome_text(outcome), UiKit.GOOD if str(outcome.get("status", "")) == "sent" else UiKit.TEXT)
	refresh_focus()


## What the panel says of an outcome (ReportSender.outcome).
static func outcome_text(outcome: Dictionary) -> String:
	if str(outcome.get("status", "")) == "sent":
		return SENT_TEXT
	var lines := PackedStringArray()
	var code := str(outcome.get("detail", "")).get_slice(":", 1)
	if FULL_CODES.has(code):
		lines.append(FULL_TEXT)
	elif BUSY_CODES.has(code):
		lines.append(BUSY_TEXT)
	lines.append(COPIED_TEXT)
	var file := str(outcome.get("file", ""))
	if file != "":
		lines.append(SAVED_TEXT % ProjectSettings.globalize_path(file))
	return " ".join(lines)


func _say(text: String, color: Color) -> void:
	status_label.text = text
	status_label.add_theme_color_override("font_color", color)


## Any letter typed on the box starts the typing (Godot's box only types once Enter or a click started it).
func _on_note_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or note_box.is_editing() or not note_box.editable or k.unicode < 32 \
			or k.ctrl_pressed or k.alt_pressed or k.meta_pressed:
		return
	note_box.edit()
	note_box.insert_text_at_caret(String.chr(k.unicode))
	note_box.accept_event()


## The Back button (BACK_GUARD_MS).
func _on_back() -> void:
	if Time.get_ticks_msec() - _sent_ms < BACK_GUARD_MS:
		return
	cancel()


## Enter in the box: on to Send.
func _on_note_submitted(_text: String) -> void:
	if UiNav.focusable(send_button):
		send_button.grab_focus()
