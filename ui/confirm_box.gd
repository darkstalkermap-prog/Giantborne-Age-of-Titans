class_name ConfirmBox
extends PanelContainer
## GUIDE1 (the new-player audit, finding 12: saves were easy to lose): a small "are you sure?" box a menu shows over
## itself before something that loses play - the pause menu's "Load last checkpoint" and "Quit to title" in a fight,
## the title's New Game over a saved game. ask() shows the question and the two answers ("Yes" first, the safe
## "No" focused); the screen shows only them in its focus rows while it is open (rows()), and Esc / pad B answer No
## (the screen's cancel calls answer(false)). `answered(yes)` reports the answer; the callable given to ask() runs on
## Yes.

signal answered(yes: bool)

var question: Label
var yes_button: Button
var no_button: Button
var _on_yes := Callable()


func _init() -> void:
	add_theme_stylebox_override("panel", UiKit.box(Color(0.10, 0.11, 0.14, 0.99)))
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	question = UiKit.label("", 19)
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.custom_minimum_size = Vector2(380, 0)
	v.add_child(question)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	v.add_child(row)
	yes_button = UiKit.button("Yes", 18)
	yes_button.custom_minimum_size = Vector2(150, 0)
	yes_button.pressed.connect(answer.bind(true))
	row.add_child(yes_button)
	no_button = UiKit.button("No", 18)
	no_button.custom_minimum_size = Vector2(150, 0)
	no_button.pressed.connect(answer.bind(false))
	row.add_child(no_button)


## Shows `text` with the answers `yes_text` / `no_text`; `on_yes` runs when Yes is chosen. The focus goes to No.
func ask(text: String, on_yes: Callable, yes_text := "Yes", no_text := "No") -> void:
	question.text = text
	yes_button.text = yes_text
	no_button.text = no_text
	_on_yes = on_yes
	visible = true
	if no_button.is_inside_tree():
		no_button.grab_focus()


## Answers the open question (Yes runs its callable). Nothing while it is closed.
func answer(yes: bool) -> void:
	if not visible:
		return
	visible = false
	var run := _on_yes
	_on_yes = Callable()
	answered.emit(yes)
	if yes and run.is_valid():
		run.call()


## The box's focus rows while it is open: [[Yes, No]].
func rows() -> Array:
	return [[yes_button, no_button]]
