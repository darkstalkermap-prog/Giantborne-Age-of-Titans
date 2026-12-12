extends HudWidget
## "[E] Talk": the interact prompt for the best candidate around the player (PlayerInteract),
## centred 100-136 px below the crosshair. The key label follows the device the prompts follow
## (P16: InputBindings.last_device_is_pad, fed by main.gd and the "Button prompts" setting): the
## key on a keyboard ("[E] Talk"), the pad button on a controller ("[X] Talk"). W1: holding a body it reads
## "[E] Put down    [Mouse Left] Throw". C5 fix-up: a candidate whose note_only() is true (a titan's remains not ready
## yet: "Ready again in about 4 minutes") shows its prompt without a key. N1: holding someone he may eat, "[Q] Eat"
## follows the throw (the panel widens to WIDE_HALF_W for the longer line).

## Half the panel's width: as it was, and N1's for the line with "Eat".
const HALF_W := 200.0
const WIDE_HALF_W := 270.0

var _panel: PanelContainer
var _label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = HudKit.panel(Color(0.05, 0.06, 0.08, 0.78))
	# P27: the 18 px line in its 36 px region (4 px margins, not 6)
	var box := _panel.get_theme_stylebox("panel")
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -200
	_panel.offset_right = 200
	_panel.offset_top = 100
	_panel.offset_bottom = 136
	add_child(_panel)
	_label = HudKit.label("", HudKit.BIG)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_panel.add_child(_label)
	_panel.visible = false


func _process(_delta: float) -> void:
	var text := prompt_for(player(), InputBindings.last_device_is_pad())
	_label.text = text
	_panel.visible = text != ""
	var half := WIDE_HALF_W if text.ends_with("] Eat") or text.contains("Hold [") else HALF_W   # N1, TALK1: longer lines
	_panel.offset_left = -half
	_panel.offset_right = half


## The text shown for `p` ("" = hidden): "[<interact binding>] <prompt>" - the key, or the pad
## button's short name with `pad` (the full name when it has no short one).
static func prompt_for(p: GiantPlayer, pad: bool) -> String:
	if p == null or p.interact == null or p.controller == null \
			or p.controller.state == CombatController.State.DEAD:
		return ""
	var prompt := p.interact.current_prompt()
	if prompt == "":
		return ""
	# C5 fix-up: a candidate with nothing to press now (a titan's remains not ready yet) shows its note without a key
	var node: Variant = p.interact.current_candidate().get("node")
	if node is Object and is_instance_valid(node) and (node as Object).has_method("note_only") \
			and bool((node as Object).call("note_only", p)):
		return prompt
	var text := "[%s] %s" % [key_label(pad), prompt]
	# TALK1: a person beside a quest giver (or anything else E uses): tap for that, hold to pick them up
	var hold := str(p.interact.current_candidate().get("hold_prompt", ""))
	if hold != "":
		text += "    Hold [%s] %s" % [key_label(pad), hold]
	# W1: holding someone, the prompt names both ways to let go - put down (interact) and throw (light attack, aimed
	# where the camera looks or at the locked target)
	if p.grab != null and p.grab.is_holding():
		text += "    [%s] Throw" % action_label("attack_light", pad)
		if p.grab.has_method("eat_offered") and bool(p.grab.call("eat_offered")):
			text += "    [%s] Eat" % action_label("eat", pad)   # N1
	return text


## The interact binding as the prompt names it: the key ("E") or the pad button ("X").
static func key_label(pad: bool) -> String:
	return action_label("interact", pad)


## W1: any action's binding as the prompt names it (the pad's short name when it has one).
static func action_label(action_name: String, pad: bool) -> String:
	if pad:
		var short := InputBindings.short_pad_label(action_name)
		if short != "":
			return short
	return InputBindings.describe_action(action_name, pad)


## What the widget shows right now ("" when hidden).
func visible_text() -> String:
	return _label.text if _panel != null and _panel.visible else ""


func layout_controls() -> Dictionary:
	return {"interact_prompt": _panel}
