class_name Hud
extends Control
## In-game HUD: health/stamina/essence/fury, the 8-slot hotbar plus ultimate (cost, cooldown,
## key binding, unavailable reason, and the selected target of projectile slots), crosshair,
## lock-on marker and target frame, messages, death overlay and the F1 controls overlay. Reads
## state; never changes gameplay.
##
## Hotbar reasons come from CombatController.preview_reason (P03), the same evaluation a request
## gets, so the HUD can never disagree with the controller. A player component may add request
## parameters for a slot (a grab's precheck, P07) with preview_params(slot_key, def, params);
## the HUD passes them to preview_reason.
##
## P16 (UX pass):
## - Glyphs follow the last input device (InputBindings.last_device_is_pad): each hotbar slot shows
##   that device's binding large and the other one small; the mode line, the lock hint and the
##   F1 overlay name the device's buttons; the "click the game" hint only shows for a mouse player.
## - The F1 controls overlay is built from the live loadout (help_rows: movement and combat, every
##   filled slot and the ultimate, interact, inventory, pause, the overlay itself) as a table with a
##   keyboard and a controller column, the column of the device in use highlighted.
## - Layout: layout_regions(view) lists every fixed HUD region (this node's and each widget's) for a
##   screen size; at 1280 x 720 and 1920 x 1080 none overlap except where designed (test_hud_layout).
##   While the boss bar shows, the target frame of another locked target sits below it.
## M4 gate: the edge overlays (threat arrows, objective marker) are the last widgets, so they draw
## over every panel (under the death and help overlays), and they slide along the screen edge clear
## of the panels drawn now (overlay_keep_out, HudEdge.clear_of).
##
## P27 (plan M6-M9 §2.14, §3.10; FOLLOWUPS: the HUD's draw calls):
## - Every part is drawn by HudKit's rules - panels and bars as rectangles, text with a drop shadow
##   and no outline in three sizes, nothing clipped, absolute z layers (the HUD itself on
##   HudKit.Z_BACK, so whatever its widgets add without a layer of their own joins the rectangles) -
##   so a view's HUD costs one batch of rectangles and one per text size, not about 120 draw calls.
## - The compass sits at the top centre (4..28; P39f: 4..34, its marks on a row of their own above the letters), so
##   the target frame and the boss bar sit 30 px lower
##   (44..104; 94..154 under the bar) and the ability notice at 162..200.
## - The lock line shows PlayerTargeting.lock_label() (P30): "Pike Regiment (8)" for a formation, a
##   drawn flag before "Banner of the Toll-Riders" for its banner (the label's "⚑" is not in the
##   HUD's font), else the target's name; with the distance.
## - track_next (T / D-pad Left) tracks the next active quest (Quests.track_next) and says which.
##
## M8 gate (F30, F44): the message line wraps. A message is MESSAGE_WIDTH wide at HudKit.BIG and
## wraps at words onto up to MESSAGE_MAX_LINES lines (it was one line trimmed with an ellipsis, which
## cut the guidance off most refusals: the Needle's pointer to the north ridge, how to burn a brood
## nest); the box holds MESSAGE_MAX_LINES lines in all, so a new message drops the oldest until it
## fits, and a message already shown is moved down instead of shown twice. A message stays for
## message_lifetime(): MESSAGE_LIFETIME, longer for a long one (READ_CHARS_PER_S, at most
## MESSAGE_MAX_LIFETIME). test_hud_messages shows every shipped refusal, size-gate and notice text.
##
## M8 screenshot pass (V2): the lock line is no longer blank. Its label sits in the centred line beside
## a banner's flag and trims a text too long for the frame with an ellipsis, and a trimming Label's
## minimum width is 1 px, so the line laid it out 1 px wide and it drew nothing: outside boss fights
## (whose bar names the boss) the player never saw what was locked or how far. _fit_lock_line() gives
## the label its text's width, at most the line's room (TARGET_FRAME_WIDTH less the panel's margins,
## and the flag while it shows), so the line stays centred and only a name too long for the frame is
## trimmed; the frame never grows (test_hud_layout).
##
## P39f (FOLLOWUPS, "From the M8 screenshot pass"):
## - While a modal screen is open (ScreenStack.any_open_in: pause, shrine, dialogue, the yield prompt, map,
##   journal, inventory, end screen...) the HUD is hidden. It stayed drawn round every menu: the stack's
##   footer hint printed over the hotbar's cost labels and red notes, the quest tracker, the TIP box and an
##   objective marker's distance showed beside and behind the shrine window, and the last message stuck out
##   under the end screen's buttons. A child that runs while the game is paused (MenuWatch) hides and shows
##   it; nothing in it changes meanwhile (the HUD is pausable), so it comes back as it was.
## - The hotbar's slots are SLOT_SIZE wide with SLOT_GAP between them and an ability's name may use the slot's
##   whole inner width (SLOT_TITLE_WIDTH): every shipped hotbar label fits it untrimmed (RAMPART, FOOTFALL
##   read "RAMPA", "FOOTF"). The row sits HOTBAR_BOTTOM above the screen's edge, so the red notes under the
##   slots end REASON_EDGE_PX above it (their letters' tails were cut by the edge).
## - (H5: the loot panel P39f put in the bottom right - the materials the giant carries - is gone at the owner's
##   word; what he picks up shows as the "+1 Iron Ingot" message over the hotbar and lands in the bag, I.)
## M9 gate (lane review): the hotbar's texts no longer collide.
## - A slot's cooldown timer and its title were both centred on the slot, so the timer printed over the
##   ability's name: the title hides while the timer shows (the slot's keys and cost still say which it is).
## - The cooldown shade was anchored to the box's 44 px content while P39f's title spills 6 px past it on each
##   side: it now covers the slot inside its border (SLOT_TITLE_WIDTH square), rising from the bottom.
## - A projectile slot's target label was 64 px wide on a 64 px pitch and named the lock ("» Shieldman", 66 px,
##   trimmed in every slot; two projectile slots side by side touched): it is the slot's width and says only
##   TARGET_LOCKED or TARGET_AIM - the locked target's name is the lock line's (the target frame), shown once.

const MESSAGE_LIFETIME := 2.6
## M8 gate (F30): the message box's width, the lines it holds (one message may use all of them), the
## reading speed a long message's lifetime allows for, and the longest lifetime.
const MESSAGE_WIDTH := 600.0
const MESSAGE_MAX_LINES := 3
const READ_CHARS_PER_S := 17.0
const MESSAGE_MAX_LIFETIME := 9.0
const MESSAGE_FADE_S := 0.5
## The target frame's top edge, and its top edge while the boss bar shows (below the bar's 88).
## P27: 30 px lower than P16's 14 / 64, under the compass.
const TARGET_FRAME_TOP := 44.0
const TARGET_FRAME_TOP_UNDER_BOSS := 94.0
const TARGET_FRAME_HEIGHT := 60.0
const TARGET_FRAME_WIDTH := 340.0
## The gap between a banner's flag and the name in the lock line.
const LOCK_LINE_SEPARATION := 6
const HELP_TITLE := "CONTROLS  (rebind in Pause > Controls)"
## The banner mark P30's lock_label() puts before a banner's name (drawn as a flag instead).
const BANNER_MARK := "⚑"
const BANNER_FLAG_COLOR := Color(0.95, 0.72, 0.30)
## P39f: the hotbar. Nine slots of SLOT_SIZE with SLOT_GAP between them (572 px; it was 58 + 6 = 570 px, where
## a 42 px title cut RAMPART and FOOTFALL); the row's bottom HOTBAR_BOTTOM above the screen's edge and its
## height HOTBAR_HEIGHT; a slot's title may span SLOT_TITLE_WIDTH (the slot inside its 1 px border, less 1 px
## a side); the red reason line starts REASON_GAP below the slot's content and ends REASON_EDGE_PX or more
## above the screen's edge.
const SLOT_SIZE := Vector2(60, 60)
## Play 1 (the owner: "add the G button stomp to the front bar as a permanent ability"): a tenth slot after the
## ultimate, always there and never empty - STOMP, the crush underfoot (CrushRules; the key crush_toggle, G): his
## footfalls, stomps and landings crush what a foot covers whole while it is on. It is a switch with no cooldown,
## so the slot shows ON (lit, the state in the cost line's place) or OFF (dimmed). The nine slots keep their place
## (centred, 572 px: the resources panel ends 28 px left of a centred 10-slot bar at 1280 x 720) and STOMP hangs
## right of the ultimate, STOMP_GAP further apart: 572 + 4 + 8 + 60 = 644 px.
## W1 (the owner: pick up and throw humans, "a HUD slot like the STOMP [G] slot"): an eleventh slot after STOMP, GRAB
## on the interact key (E): READY (lit) when a person or a staggered body is in reach, HOLD while holding one (then
## the interact prompt names put down and throw), STAGGER (dimmed) when what is in reach must be staggered first,
## dimmed and empty otherwise. 644 + 4 + 60 = 708 px.
const HOTBAR_SLOTS := 11
const STOMP_SLOT := 9
const GRAB_SLOT := 10
const GRAB_TITLE := "GRAB"
const GRAB_READY := Color(0.95, 0.82, 0.45)
const STOMP_TITLE := "STOMP"
const STOMP_ON := Color(0.55, 0.9, 0.55)
const STOMP_GAP := 8.0
const SLOT_GAP := 4
const HOTBAR_BOTTOM := 20.0
const HOTBAR_HEIGHT := 76.0
const SLOT_TITLE_WIDTH := 56.0
const REASON_GAP := 6.0
const REASON_EDGE_PX := 3.0
## GUIDE1: how long a slot's reason shows after a press it refused (the clean HUD; the full one always shows it).
const FLASH_S := 1.2
## GUIDE1: a clean slot that cannot be used now is greyed this far (its cooldown has its sweep instead).
const UNUSABLE := Color(0.45, 0.45, 0.45, 0.75)
## M9 gate (lane review): a projectile slot's target label - locked (the bolt flies to the lock, which the lock
## line names) or free aim at the crosshair.
const TARGET_LOCKED := "locked"
const TARGET_AIM := "aim"

var player: GiantPlayer
var _bars: Dictionary = {}
var _bar_labels: Dictionary = {}
var _slots: Array[Dictionary] = []
var _crosshair: Control
var _capture_hint: PanelContainer
var _marker: Control
var _target_frame: PanelContainer
var _target_name: Label
var _lock_line_fitted := ""               ## the text and flag _fit_lock_line() last measured (V2)
var _target_flag: Control
var _target_bar: ProgressBar
var _target_hint: Label
var _messages: VBoxContainer
var _death: Control
var _death_hint: Label
## GUIDE1: the death screen's cause and hint lines, its buttons (Try again, then the two easier choices), the offer's
## box and the chosen button.
var _death_cause: Label
var _death_tip: Label
var _death_buttons: Array = []
var _death_offer: Control
var _death_selected := 0
## GUIDE1: a death screen button was clicked ("again", "easier_fight", "easier_always"); main.gd acts on it.
signal death_choice_made(choice: String)
const DEATH_TRY_AGAIN := "Try again"
const DEATH_OFFER_TEXT := "Make this fight easier?"
const DEATH_EASIER_FIGHT := "Yes, this fight"
const DEATH_EASIER_ALWAYS := "Yes, always (Story)"
const DEATH_BUTTON_BG := Color(0.10, 0.06, 0.06, 0.92)
const DEATH_BUTTON_ON := Color(0.32, 0.20, 0.08, 0.96)
var _help: PanelContainer
var _help_label: Label
var _help_grid: GridContainer
var _help_rows: Array = []                 ## the rows shown now (help_rows())
var _help_signature := ""                  ## _help_key() when the overlay was built
var _bindings_rev := 0                     ## counts Settings.changed("bindings") (the help's key, not the bindings)
var _mode_label: Label
var _hotbar: HBoxContainer
var _resources_panel: PanelContainer
## D1: the frost meter over the resources (PlayerRime's rime; shown while there is rime on him), "FROZEN" over it.
var _frost := {}   ## {panel, bar, label} (_build_meter)
const FROST_COLOR := Color(0.62, 0.80, 0.95)
## E2: the heat meter in the frost meter's place (never both: the rime is the Frostbound's, the heat the Cinder
## Titan's) (PlayerHeat: the heat on him; "ABLAZE" while he burns; shown while there is heat on him).
var _heat := {}   ## {panel, bar, label} (_build_meter)
const HEAT_COLOR := Color(0.95, 0.52, 0.18)
const HEAT_WARN_COLOR := Color(1.0, 0.35, 0.2)
## D2: the water meter over the resources (PlayerStorm: how deep he stands in the Stormcaller's water while the storm
## is awake near him), its warning while a bolt is coming down on the water he stands in.
var _water := {}   ## {panel, bar, label} (_build_meter)
const WATER_COLOR := Color(0.45, 0.70, 0.85)
## E1: the chain meter in the water meter's place (never both: the storm's water is the Stormstair's, the chains the Moot's) (PlayerFetter: the chains on him, the tautest one's strain as a bar;
## "PINNED" in its warning colour while three hold him).
var _chain := {}   ## {panel, bar, label} (_build_meter)
const CHAIN_COLOR := Color(0.78, 0.66, 0.50)
const WATER_WARN_COLOR := Color(1.0, 0.82, 0.35)
var _labels_dirty := true
var _device_serial := -1
var _slot_states: Array[Dictionary] = []   ## per slot: {"id", "reason_code", "reason", "target"}
var _last_message := ""
var _last_message_time := -10.0
var _time := 0.0


## OPEN1: the clean HUD (Settings "hud_style", default "clean"; "full" is every number and label as before):
## - the resource bars show no numbers and fade out (BAR_FADE_S) once nothing has changed for BAR_HOLD_S, unless the
##   giant is in combat (pools.in_combat()) or his health is under BAR_LOW (bars_shown); the XP bar fades with them;
## - the mode line under the bars is hidden (its text is still worked out: mode_line_text());
## - only the filled hotbar slots show, centred: an empty slot and the STOMP switch hide, GRAB shows while it can
##   pick up or holds (slot_shown); the row's region is unchanged;
## - the level's world signs (its "Signs" node of Label3Ds) hide, as do the far place marks (HudPlaceMarker), the
##   quest tracker shows one line, and the TIP is a short centred line that fades after a while (their widgets).
const HUD_STYLE := "hud_style"
const BAR_HOLD_S := 3.0
const BAR_FADE_S := 0.6
const BAR_LOW := 0.35
## The level node whose Label3D signs the clean HUD hides.
const SIGNS_NODE := "Signs"

var _bar_last: Dictionary = {}
var _bar_changed_at := -100.0
var _bars_alpha := 1.0
var _signs_for: Node = null


## True while the HUD is the clean one (Settings "hud_style" is not "full").
static func clean() -> bool:
	return str(Settings.get_value(HUD_STYLE)) != "full"


## OPEN1: whether the resource bars show in the clean HUD: something changed under `hold_s` ago, the giant is in
## combat, or his health is low; the full HUD always shows them.
static func bars_shown(is_clean: bool, since_change_s: float, in_combat: bool, health_frac: float,
		hold_s := BAR_HOLD_S) -> bool:
	if not is_clean:
		return true
	return in_combat or since_change_s < hold_s or health_frac < BAR_LOW


## OPEN1: whether hotbar slot `index` shows: every slot in the full HUD; in the clean one a slot with an ability,
## and GRAB while it can pick up or holds (`grab_state` "ready" / "hold"), never the STOMP switch.
static func slot_shown(is_clean: bool, index: int, filled: bool, grab_state := "") -> bool:
	if not is_clean:
		return true
	if index == STOMP_SLOT:
		return false
	if index == GRAB_SLOT:
		return grab_state in ["ready", "hold"]
	return filled


## How opaque the resource bars are now (1 shown .. 0 faded; tests).
func bars_alpha() -> float:
	return _bars_alpha


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# P27: the HUD's base layer; every child that names no layer of its own draws with the rectangles.
	HudKit.set_z(self, HudKit.Z_BACK)
	_build_resources()
	_build_hotbar()
	_build_center()
	_build_target_frame()
	_build_messages()
	# Widgets from ui/hud/ (HudWidgets.WIDGETS; missing files skipped), under the death and
	# help overlays.
	HudWidgets.create_all(self)
	_build_death()
	_build_help()
	# P39f: hidden while a modal screen is open; the watch runs while the screens pause the game.
	var watch := MenuWatch.new()
	watch.name = "MenuWatch"
	watch.hud = self
	add_child(watch)
	Events.hud_message.connect(show_message)
	Events.loot_awarded.connect(_on_loot)
	Events.object_destroyed.connect(_on_object_destroyed)
	Events.camera_mode_changed.connect(_on_camera_mode_changed)
	Events.growth_changed.connect(_on_growth_changed)
	Events.action_rejected.connect(_on_action_rejected)
	Settings.changed.connect(_on_settings_changed)


## P27: track_next (T / D-pad Left without LT) follows the next active quest and says which.
func _unhandled_input(event: InputEvent) -> void:
	if not InputMap.has_action("track_next") or not event.is_action_pressed("track_next"):
		return
	var text := track_next_now()
	if text != "":
		get_viewport().set_input_as_handled()


## Tracks the next active quest (Quests.track_next) and shows "Tracking: <quest>" (only one quest:
## "Tracking: <quest> (no other quest)"). Returns the line shown ("" when no quest is active).
func track_next_now() -> String:
	if not Quests.is_active():
		return ""
	var before := Quests.tracked_id()
	var id := Quests.track_next()
	if id == "":
		return ""
	var title := str(Quests.quest_record(id).get("display_name", id))
	var text := "Tracking: %s" % title + ("" if id != before else " (no other quest)")
	show_message(text, "info")
	return text


func _on_settings_changed(key: String) -> void:
	if key == HUD_STYLE:
		_apply_style()
	if key == "bindings":
		_bindings_rev += 1
		_labels_dirty = true
		_refresh_mode_label()


func _on_object_destroyed(_tick: int, world_id: String, _by: String) -> void:
	show_message("Destroyed: %s" % destroyed_name(world_id), "info")


## The name a destroyed prop's message shows (P18): its record's display name ("Practice Gate"),
## else the last part of its world id ("valley.forest.fence_pen" -> "fence pen"). The M1 text took
## the id's second part, which in the Valley is the district ("Destroyed: ruins").
func destroyed_name(world_id: String) -> String:
	for n in get_tree().get_nodes_in_group("breakables"):
		if str(n.get("world_id")) == world_id:
			var rec: Variant = n.get("record")
			if rec is Dictionary and str((rec as Dictionary).get("display_name", "")) != "":
				return str((rec as Dictionary).display_name)
	return world_id.get_slice(".", world_id.get_slice_count(".") - 1).replace("_", " ")


func _on_camera_mode_changed(_mode: int) -> void:
	_refresh_mode_label()


func _on_growth_changed(_tick: int, _entity_id: String, _old_stage: int, _new_stage: int) -> void:
	_refresh_mode_label()


## Notices for the rejection reasons GiantPlayer does not announce itself (it covers stamina,
## cooldown, empty slots and growth locks).
func _on_action_rejected(_tick: int, actor_id: String, action_id: String, reason: String) -> void:
	if player == null or not is_instance_valid(player) or actor_id != player.entity.entity_id:
		return
	var def := GameData.get_action(action_id)
	var label := def.display_name if def != null else action_id
	_flash_slot(action_id, reason, def)
	match reason:
		"essence":
			show_message("Not enough magic for %s" % label, "warn")
		"fury":
			show_message("%s needs %d rage" % [label, int(def.fury_cost) if def != null else 100], "warn")
		"level_locked":
			show_message("%s unlocks at level %d" % [label, def.unlock_level if def != null else 1], "warn")
		"out_of_range":
			show_message("%s: the target is out of range (%d m)" % [label,
				roundi(float(Projectile.spec_for(def).range_m)) if def != null else 0], "warn")
		"no_target":
			show_message("No target for %s" % label, "warn")


func _build_resources() -> void:
	var p := HudKit.panel()
	p.position = Vector2(16, 0)
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_top = -150
	p.offset_bottom = -16
	p.offset_left = 16
	p.offset_right = 340
	add_child(p)
	_resources_panel = p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	p.add_child(v)
	for spec: Array in [["health", "Health", UiKit.HEALTH, 18], ["stamina", "Stamina", UiKit.STAMINA, 14],
			["essence", "Magic", UiKit.ESSENCE, 10], ["fury", "Rage", UiKit.FURY, 10]]:   # GUIDE1: plain words
		var row := HBoxContainer.new()
		var name_label := HudKit.label(spec[1], HudKit.TEXT, UiKit.MUTED)
		name_label.custom_minimum_size = Vector2(62, 0)
		row.add_child(name_label)
		var stack := Control.new()
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.custom_minimum_size = Vector2(0, spec[3])
		var b := HudKit.bar(spec[2], spec[3])
		b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.add_child(b)
		var value := HudKit.label("", HudKit.SMALL)
		value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		stack.add_child(value)
		row.add_child(stack)
		v.add_child(row)
		_bars[spec[0]] = b
		_bar_labels[spec[0]] = value
	_mode_label = HudKit.label("", HudKit.SMALL, UiKit.MUTED)
	_mode_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(_mode_label)
	_apply_style()
	_frost = _build_meter("Rime", Color(0.05, 0.07, 0.10, 0.72), FROST_COLOR, -232, 340)
	_water = _build_meter("Water", Color(0.05, 0.07, 0.10, 0.72), WATER_COLOR, -268, 380)
	_chain = _build_meter("Chains", Color(0.05, 0.07, 0.10, 0.72), CHAIN_COLOR, -268, 430)
	_heat = _build_meter("Heat", Color(0.10, 0.06, 0.04, 0.72), HEAT_COLOR, -232, 340)


## The four slim status meters over the resources (D1 frost, D2 water, E1 chains, E2 heat): each a panel with its
## name, a bar and a centred label; hidden until it has something to show. The water and chain meters share one place
## (never both: the storm's water is the Stormstair's, the chains the Moot's), as do the frost and heat meters.
func _build_meter(title: String, tint: Color, color: Color, top: int, right: int) -> Dictionary:
	var p := HudKit.panel(tint)
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_top = top   # (Dgate: 32 px, the bar and its label's height; it was laid out 28 and drew 32)
	p.offset_bottom = top + 32
	p.offset_left = 16
	p.offset_right = right
	add_child(p)
	var row := HBoxContainer.new()
	p.add_child(row)
	var name_label := HudKit.label(title, HudKit.TEXT, color)
	name_label.custom_minimum_size = Vector2(62, 0)
	row.add_child(name_label)
	var stack := Control.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.custom_minimum_size = Vector2(0, 12)
	var bar := HudKit.bar(color, 12)
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_child(bar)
	var label := HudKit.label("", HudKit.SMALL)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stack.add_child(label)
	row.add_child(stack)
	p.visible = false
	return {"panel": p, "bar": bar, "label": label}


func _build_hotbar() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", SLOT_GAP)
	h.anchor_left = 0.5
	h.anchor_right = 0.5
	h.anchor_top = 1.0
	h.anchor_bottom = 1.0
	# P39f: 9 slots of 60 px and 8 gaps of 4 px: 572 px (P16's 9 x 58 + 8 x 6 = 570; Play 1: ten, 636 px), HOTBAR_BOTTOM above the
	# screen's edge (the red notes under the slots were cut by it at 16).
	var half := (9.0 * SLOT_SIZE.x + 8.0 * SLOT_GAP) * 0.5
	h.offset_left = -half
	h.offset_right = half + SLOT_GAP + STOMP_GAP + SLOT_SIZE.x + SLOT_GAP + SLOT_SIZE.x   # (W1: GRAB after STOMP)
	h.offset_top = -HOTBAR_BOTTOM - HOTBAR_HEIGHT
	h.offset_bottom = -HOTBAR_BOTTOM
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.alignment = BoxContainer.ALIGNMENT_CENTER   # OPEN1: the clean HUD's filled slots, centred (all of them fill it)
	add_child(h)
	_hotbar = h
	for i in HOTBAR_SLOTS:
		var slot := _make_slot(i)
		if i == STOMP_SLOT:
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(STOMP_GAP - SLOT_GAP, 0) if STOMP_GAP > SLOT_GAP else Vector2.ZERO
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(gap)
		h.add_child(slot.root)
		_slots.append(slot)
		_slot_states.append({"id": "", "reason_code": "", "reason": "", "target": "", "key": "", "alt_key": ""})


func _make_slot(index: int) -> Dictionary:
	var root := PanelContainer.new()
	root.custom_minimum_size = SLOT_SIZE
	var box := HudKit.box(UiKit.BG)
	root.add_theme_stylebox_override("panel", box)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	HudKit.set_z(root, HudKit.Z_BACK)
	var stack := Control.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stack)
	# M9 gate (lane review): the shade covers the slot inside its border (inset as the title, SLOT_TITLE_WIDTH
	# wide - the box's content is 44 px) and rises from its bottom to its top as the cooldown runs (_shade).
	var spill := (SLOT_TITLE_WIDTH - (SLOT_SIZE.x - box.content_margin_left - box.content_margin_right)) * 0.5
	var inset := (SLOT_SIZE.x - SLOT_TITLE_WIDTH) * 0.5
	# U1: the ability's picture under the slot's box (SkillPictures.hotbar_texture: one atlas, one batch on its own
	# layer just under Z_BACK); the box's fill is thinned over it (_set_picture) so it shows, darkened, under the words.
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = -box.content_margin_left + 1.0
	pic.offset_right = box.content_margin_right - 1.0
	pic.offset_top = -box.content_margin_top + 1.0
	pic.offset_bottom = box.content_margin_bottom - 1.0
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	HudKit.set_z(pic, HudKit.Z_BACK - 1)
	stack.add_child(pic)
	var cooldown := HudKit.rect(Color(0, 0, 0, 0.6))
	cooldown.anchor_right = 1.0
	cooldown.anchor_top = 1.0
	cooldown.anchor_bottom = 1.0
	cooldown.offset_left = -spill
	cooldown.offset_right = spill
	cooldown.offset_bottom = box.content_margin_bottom - inset
	cooldown.offset_top = cooldown.offset_bottom
	stack.add_child(cooldown)
	var key := HudKit.label("", HudKit.SMALL, UiKit.TEXT)
	key.position = Vector2(0, -4)
	stack.add_child(key)
	var pad := HudKit.label("", HudKit.SMALL, UiKit.MUTED)
	pad.anchor_left = 1.0
	pad.anchor_right = 1.0
	pad.offset_left = -40
	pad.offset_top = -4
	pad.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stack.add_child(pad)
	var title := HudKit.label("", HudKit.SMALL)
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# P39f: the name may use the slot's whole inner width (SLOT_TITLE_WIDTH), past the box's side margins.
	title.offset_left = -spill
	title.offset_right = spill
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(title)
	var cost := HudKit.label("", HudKit.SMALL, UiKit.STAMINA)
	cost.anchor_top = 1.0
	cost.anchor_bottom = 1.0
	cost.anchor_right = 1.0
	cost.offset_top = -14
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(cost)
	var timer := HudKit.label("", HudKit.BIG)
	timer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stack.add_child(timer)
	var reason := HudKit.label("", HudKit.SMALL, UiKit.BAD)
	reason.anchor_top = 1.0
	reason.anchor_bottom = 1.0
	reason.anchor_right = 1.0
	# P39f: one line of SMALL text (its font's height), starting REASON_GAP below the slot's content - it
	# ends REASON_EDGE_PX or more above the screen's edge (test_hud_layout).
	reason.offset_top = REASON_GAP
	reason.offset_bottom = REASON_GAP + _small_line_height()
	reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# P16: a reason wider than the slot ("Out of range") grows to both sides, staying centred.
	reason.grow_horizontal = Control.GROW_DIRECTION_BOTH
	stack.add_child(reason)
	# Selected target of projectile slots (TARGET_LOCKED when locked, otherwise TARGET_AIM), above the slot.
	# M9 gate (lane review): as wide as the slot (it was 64 px on a 64 px pitch), so two never touch.
	var target := HudKit.label("", HudKit.SMALL, UiKit.TEXT)
	target.anchor_right = 1.0
	target.offset_left = -box.content_margin_left
	target.offset_right = box.content_margin_right
	target.offset_top = -16
	target.offset_bottom = -4
	target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	target.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stack.add_child(target)
	return {"root": root, "cooldown": cooldown, "key": key, "pad": pad, "title": title, "cost": cost,
		"timer": timer, "reason": reason, "target": target, "index": index, "pic": pic, "box": box,
		"shade_top": box.content_margin_top - inset, "shade_bottom": box.content_margin_bottom - inset}


## M9 gate (lane review): a slot's cooldown shade `frac` full (1 right after the cast): from the slot's inner bottom
## up to that fraction of its inner height (anchored to the box's content, whatever height the row gives it).
static func _shade(slot: Dictionary, frac: float) -> void:
	var shade := slot.cooldown as ColorRect
	var top := float(slot.shade_top)
	var bottom := float(slot.shade_bottom)
	# PERF3: set only on a change (a Control's anchor and offset setters resize it and redraw it even when unchanged)
	var anchor := 1.0 - frac
	var offset := bottom - frac * (top + bottom)
	if shade.anchor_top != anchor:
		shade.anchor_top = anchor
	if shade.offset_top != offset:
		shade.offset_top = offset


func _build_center() -> void:
	_capture_hint = HudKit.panel(Color(0.05, 0.06, 0.08, 0.85))
	_capture_hint.anchor_left = 0.5
	_capture_hint.anchor_right = 0.5
	_capture_hint.anchor_top = 0.5
	_capture_hint.anchor_bottom = 0.5
	_capture_hint.offset_left = -190
	_capture_hint.offset_right = 190
	_capture_hint.offset_top = 40
	_capture_hint.offset_bottom = 84
	var hint := HudKit.label("Click the game to control the camera", HudKit.BIG)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_capture_hint.add_child(hint)
	_capture_hint.visible = false
	add_child(_capture_hint)
	_crosshair = Crosshair.new()
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair)
	_marker = LockMarker.new()
	_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marker.visible = false
	add_child(_marker)


func _build_target_frame() -> void:
	_target_frame = HudKit.panel()
	_target_frame.anchor_left = 0.5
	_target_frame.anchor_right = 0.5
	_target_frame.offset_left = -TARGET_FRAME_WIDTH * 0.5
	_target_frame.offset_right = TARGET_FRAME_WIDTH * 0.5
	_target_frame.offset_top = TARGET_FRAME_TOP
	_target_frame.offset_bottom = TARGET_FRAME_TOP + TARGET_FRAME_HEIGHT
	_target_frame.visible = false
	add_child(_target_frame)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	_target_frame.add_child(v)
	# P27: the lock line - a drawn flag before a banner's name (BannerFlag), then the label.
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", LOCK_LINE_SEPARATION)
	v.add_child(line)
	_target_flag = BannerFlag.new()
	_target_flag.custom_minimum_size = Vector2(12, 16)
	_target_flag.visible = false
	line.add_child(_target_flag)
	_target_name = HudKit.label("", HudKit.TEXT)
	_target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_target_name.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	line.add_child(_target_name)
	_target_bar = HudKit.bar(UiKit.HEALTH, 10)
	v.add_child(_target_bar)
	_target_hint = HudKit.label("", HudKit.SMALL, UiKit.MUTED)
	_target_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(_target_hint)


## M8 gate (F30): 90 px tall (it was 84, two short of three one-line messages), from 514 to 604 at
## 720 px: MESSAGE_MAX_LINES lines of HudKit.BIG however they split between messages; it stays below
## the interact prompt (460..496) and above the hotbar, and should it ever need more it grows upward.
func _build_messages() -> void:
	_messages = VBoxContainer.new()
	_messages.anchor_left = 0.5
	_messages.anchor_right = 0.5
	_messages.anchor_top = 1.0
	_messages.anchor_bottom = 1.0
	_messages.offset_left = -MESSAGE_WIDTH * 0.5
	_messages.offset_right = MESSAGE_WIDTH * 0.5
	_messages.offset_top = -206
	_messages.offset_bottom = -116
	_messages.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_messages.alignment = BoxContainer.ALIGNMENT_END
	_messages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_messages)


func _build_death() -> void:
	_death = ColorRect.new()
	(_death as ColorRect).color = Color(0.15, 0.0, 0.0, 0.55)
	_death.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.visible = false
	HudKit.set_z(_death, HudKit.Z_DEATH)
	add_child(_death)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.offset_left = -330
	v.offset_right = 330
	v.offset_top = -150
	v.offset_bottom = 150
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 12)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.add_child(v)
	# GUIDE1 (the new-player audit, finding 7): what beat him, a one-line hint, a big "Try again" (a click, Enter or
	# pad A), and after DEATH_OFFER deaths in one fight "Make this fight easier?" (Difficulty).
	_death_cause = HudKit.label("You fell", HudKit.TITLE + 8, UiKit.BAD, HudKit.Z_DEATH_TEXT)
	_death_cause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_cause.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_death_cause.custom_minimum_size = Vector2(640, 0)
	v.add_child(_death_cause)
	_death_tip = HudKit.label("", HudKit.BIG, UiKit.TEXT, HudKit.Z_DEATH_TEXT)
	_death_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_death_tip.custom_minimum_size = Vector2(640, 0)
	v.add_child(_death_tip)
	_death_buttons.clear()
	var again := _death_button(DEATH_TRY_AGAIN, HudKit.TITLE, Vector2(300, 64))
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(again)
	_death_offer = VBoxContainer.new()
	_death_offer.add_theme_constant_override("separation", 6)
	_death_offer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ask := HudKit.label(DEATH_OFFER_TEXT, HudKit.BIG, UiKit.WARN, HudKit.Z_DEATH_TEXT)
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_offer.add_child(ask)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_death_button(DEATH_EASIER_FIGHT, HudKit.BIG, Vector2(230, 44)))
	row.add_child(_death_button(DEATH_EASIER_ALWAYS, HudKit.BIG, Vector2(230, 44)))
	_death_offer.add_child(row)
	v.add_child(_death_offer)
	_death_hint = HudKit.label(death_hint(false, OS.is_debug_build()), HudKit.TEXT, UiKit.MUTED, HudKit.Z_DEATH_TEXT)
	_death_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_death_hint)
	_select_death(0)


## GUIDE1: one of the death screen's buttons - a HUD panel (the HUD's batching rules: no theme StyleBox) with its
## words, chosen by a click (death_choice_made), the arrows / D-pad (death_move) and Enter / pad A (death_choice).
func _death_button(text: String, size: int, min_size: Vector2) -> PanelContainer:
	var b := HudKit.panel(DEATH_BUTTON_BG)
	HudKit.set_z(b, HudKit.Z_DEATH)
	b.custom_minimum_size = min_size
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var l := HudKit.label(text, size, UiKit.TEXT, HudKit.Z_DEATH_TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(l)
	var index := _death_buttons.size()
	b.mouse_entered.connect(func() -> void:
		if _death_button_shown(index):
			_select_death(index))
	b.gui_input.connect(func(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _death_button_shown(index):
			_select_death(index)
			b.accept_event()
			death_choice_made.emit(_death_choice_name(index)))
	_death_buttons.append(b)
	return b


func _death_button_shown(index: int) -> bool:
	return index == 0 or (_death_offer != null and _death_offer.visible)


static func _death_choice_name(index: int) -> String:
	return ["again", "easier_fight", "easier_always"][clampi(index, 0, 2)]


func _select_death(index: int) -> void:
	_death_selected = index
	for i in _death_buttons.size():
		var box := (_death_buttons[i] as PanelContainer).get_theme_stylebox("panel") as HudKit.Box
		if box != null:
			box.bg = DEATH_BUTTON_ON if i == index else DEATH_BUTTON_BG
			box.border = Color(1.0, 0.86, 0.45, 0.9) if i == index else HudKit.BORDER
			(_death_buttons[i] as Control).queue_redraw()


## GUIDE1: the arrows / D-pad move the death screen's choice (only "Try again" until the offer shows).
func death_move(step: int) -> void:
	var count := 3 if _death_offer != null and _death_offer.visible else 1
	_select_death(posmod(_death_selected + step, count))


## GUIDE1: the chosen button of the death screen: "again", "easier_fight" or "easier_always".
func death_choice() -> String:
	return _death_choice_name(_death_selected)


## GUIDE1: what the death screen says now (tests): {"cause", "hint", "offer", "keys", "choice"}.
func death_state() -> Dictionary:
	return {"cause": _death_cause.text if _death_cause != null else "", "hint": _death_tip.text if _death_tip != null else "",
		"offer": _death_offer != null and _death_offer.visible, "keys": death_hint_text(), "choice": death_choice(),
		"shown": _death != null and _death.visible}


## GUIDE1: the death screen's words for the death just now (Difficulty.last_death).
func _fill_death() -> void:
	var info := Difficulty.last_death
	_death_cause.text = Difficulty.cause_line(info)
	_death_tip.text = str(info.get("hint", Difficulty.DEFAULT_HINT)) if not info.is_empty() else Difficulty.DEFAULT_HINT
	_death_offer.visible = Difficulty.offer_easier(info)
	_select_death(0)


## The death overlay's hint (P06; GUIDE1: "try again"): where checkpoints exist (the Valley, a test level) the
## confirm loads the last checkpoint, elsewhere it restarts the sandbox (main.gd handles the keys: Enter or pad A, and
## a click on the button).
static func death_hint(checkpoints: bool, debug_build: bool) -> String:
	if checkpoints:
		return "Click, Enter or A: try again"
	var text := "Click, Enter or A: start the sandbox again"
	if debug_build:
		text += "   |   F5 debug reset"
	return text


## The death overlay's hint text right now (tests).
func death_hint_text() -> String:
	return _death_hint.text if _death_hint != null else ""


func _build_help() -> void:
	_help = HudKit.panel(Color(0.05, 0.06, 0.08, 0.94))
	HudKit.set_z(_help, HudKit.Z_HELP)
	_help.anchor_left = 0.5
	_help.anchor_right = 0.5
	_help.anchor_top = 0.5
	_help.anchor_bottom = 0.5
	_help.offset_left = -330
	_help.offset_right = 330
	_help.offset_top = -270
	_help.offset_bottom = 270
	_help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help.grow_vertical = Control.GROW_DIRECTION_BOTH
	_help.visible = false
	add_child(_help)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_help.add_child(v)
	_help_label = HudKit.label(HELP_TITLE, HudKit.TEXT, UiKit.TEXT, HudKit.Z_HELP_TEXT)
	v.add_child(_help_label)
	_help_grid = GridContainer.new()
	_help_grid.columns = 3
	_help_grid.add_theme_constant_override("h_separation", 18)
	_help_grid.add_theme_constant_override("v_separation", 1)
	v.add_child(_help_grid)


func toggle_help() -> void:
	_help.visible = not _help.visible
	if _help.visible:
		_rebuild_help()


## True while the F1 controls overlay is open.
func help_visible() -> bool:
	return _help != null and _help.visible


## The controls overlay's rows for the current loadout (P16): [action label, keyboard / mouse,
## controller] (U1: an ability's row a fourth, its id - the overlay shows its picture). Movement and combat first, then interact, every filled slot and the ultimate, the
## inventory, pause and the overlay itself.
func help_rows() -> Array:
	var loadout: Dictionary = player.controller.loadout if player != null and is_instance_valid(player) else {}
	return help_rows_for(loadout)


## help_rows() for a controller loadout (slot_1..slot_8, ultimate -> action id).
static func help_rows_for(loadout: Dictionary) -> Array:
	var rows: Array = [
		["Move", _move_keys(), "Left stick"],
		["Look / aim", "Mouse", "Right stick"],
		_help_row("Light attack (3-hit chain)", "attack_light"),
		["Heavy attack", TutorialText.label_for("heavy_attack", false), TutorialText.label_for("heavy_attack", true)],
		_help_row("Block (tap to parry)", "block"),
		_dodge_help_row(),
		_help_row("Jump", "jump"),
		_help_row("Sprint", "sprint"),
		_help_row("Lock target", "lock_target"),
		["Switch target (locked)", "%s / %s" % [InputBindings.describe_action("target_prev", false),
			InputBindings.describe_action("target_next", false)], "Flick the right stick"],
		_help_row("Camera: first / third person", "camera_toggle"),
		_help_row("Crush underfoot on / off", "crush_toggle"),   # H4
		_help_row("Interact / grab / talk", "interact"),
		_help_row("Eat the person you hold (once you are big enough)", "eat"),   # N1 (FIX1: no stage number)
		_help_row("Throwing on / off", "toggle_throws"),   # BUG2: the quick toggles' keys
		_help_row("Trample townsfolk on / off", "toggle_trample"),
		_help_row("Eating on / off", "toggle_eating"),
	]
	for i in 8:
		var id := str(loadout.get("slot_%d" % (i + 1), ""))
		var def := GameData.get_action(id) if id != "" else null
		if def != null:
			rows.append(_help_row("%s (slot %d)" % [def.display_name, i + 1], "ability_%d" % (i + 1)) + [def.id])
	var ult_id := str(loadout.get("ultimate", ""))
	var ult := GameData.get_action(ult_id) if ult_id != "" else null
	rows.append(_help_row("Ultimate: %s (%d fury)" % [ult.display_name, int(ult.fury_cost)] if ult != null
		else "Ultimate (none equipped)", "ultimate") + ([ult.id] if ult != null else []))
	# H1: one screen for the giant - the bag, his character, talents, abilities, titans, journal, map, settlements - its
	# tabs by Q / E, the number keys or the pad's shoulders; the old screens' keys open it on their tab.
	rows.append(_help_row("Inventory (your giant's screen)", "inventory"))
	rows.append(["  its tabs / equip", "Q E, 1-8 / drag, right click", "LB RB / A then A"])
	rows.append(["  its Character / Map / Journal tab", "%s / %s / %s" % [InputBindings.describe_action("character", false),
		InputBindings.describe_action("map", false), InputBindings.describe_action("journal", false)],
		"%s / %s / %s" % [InputBindings.short_pad_label("character"), InputBindings.short_pad_label("map"),
		InputBindings.short_pad_label("journal")]])
	# P27: the map's pin and the tracked quest.
	rows.append(_help_row("Map: pin here / clear the pin", "map_pin"))
	rows.append(_help_row("Track the next quest", "track_next"))
	# U1: the mini-map's zoom (its size, or off, in Settings)
	rows.append(["Mini-map: zoom in / out", "%s / %s" % [InputBindings.describe_action("minimap_zoom_in", false),
		InputBindings.describe_action("minimap_zoom_out", false)], "%s / %s" % [InputBindings.describe_action(
		"minimap_zoom_in", true), InputBindings.describe_action("minimap_zoom_out", true)]])
	rows.append(_help_row("Pause / settings / rebind", "pause"))
	rows.append(_help_row("This overlay", "help"))
	return rows


static func _help_row(label: String, action_name: String) -> Array:
	return [label, InputBindings.describe_action(action_name, false), InputBindings.describe_action(action_name, true)]


## H2: the dodge's keys, and the double tap of a direction while it is on.
static func _dodge_help_row() -> Array:
	var row := _help_row("Dodge", "dodge")
	if InputRouter.double_tap_enabled():
		row[1] = "%s or double-tap a direction" % str(row[1])
	return row


static func _move_keys() -> String:
	var keys := PackedStringArray()
	for a: String in ["move_forward", "move_left", "move_back", "move_right"]:
		keys.append(InputBindings.describe_action(a, false))
	return " ".join(keys)


## The overlay as plain text, one row per line (tests, logs).
func help_text() -> String:
	var lines := PackedStringArray([HELP_TITLE])
	for r: Array in _help_rows:
		lines.append("%s: %s | %s" % [r[0], r[1], r[2]])
	return "\n".join(lines)


func _rebuild_help() -> void:
	_help_rows = help_rows()
	for c in _help_grid.get_children():
		_help_grid.remove_child(c)
		c.queue_free()
	var pad := InputBindings.last_device_is_pad()
	var on := UiKit.TEXT
	var off := UiKit.MUTED
	for h: Array in [["Action", on], ["Keyboard / mouse", off if pad else on], ["Controller", on if pad else off]]:
		_help_grid.add_child(HudKit.label(str(h[0]), HudKit.TEXT, Color(0.55, 0.85, 1.0) if h[1] == on else off,
			HudKit.Z_HELP_TEXT))
	for r: Array in _help_rows:
		var name_label := HudKit.label(str(r[0]), HudKit.TEXT, on, HudKit.Z_HELP_TEXT)
		var tex := SkillPictures.hotbar_texture(str(r[3])) if r.size() > 3 else null
		if tex == null:
			_help_grid.add_child(name_label)
		else:   # U1: an ability's row leads with its picture (the same as its hotbar slot's)
			var cell := HBoxContainer.new()
			cell.add_theme_constant_override("separation", 6)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pic := TextureRect.new()
			pic.texture = tex
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.custom_minimum_size = Vector2(20, 20)
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			HudKit.set_z(pic, HudKit.Z_HELP)
			cell.add_child(pic)
			cell.add_child(name_label)
			_help_grid.add_child(cell)
		_help_grid.add_child(HudKit.label(str(r[1]), HudKit.TEXT, off if pad else on, HudKit.Z_HELP_TEXT))
		_help_grid.add_child(HudKit.label(str(r[2]), HudKit.TEXT, on if pad else off, HudKit.Z_HELP_TEXT))
	var notes := PackedStringArray()
	if OS.is_debug_build():
		notes.append("Debug: F3 panel, F5 reset sandbox, F6 / F7 grow / shrink, F8 +100 XP, F9 reload checkpoint")
	if OS.has_feature("web"):
		notes.append("Browser: the first Esc frees the mouse and pauses; click the game to resume.")
	_help_label.text = HELP_TITLE + ("\n" + "\n".join(notes) if not notes.is_empty() else "")
	_help_signature = _help_key()


## What the open overlay depends on: the loadout, the saved bindings and the device the prompts
## follow.
func _help_key() -> String:
	# (read each frame while the help shows: the bindings by their change count, not turned into text each frame)
	var loadout: Dictionary = player.controller.loadout if player != null and is_instance_valid(player) else {}
	return "%s|%d|%d" % [str(loadout), _bindings_rev, InputBindings.device_serial]


func show_message(text: String, kind: String = "info") -> void:
	text = TextUtil.plain_growth(text)   # FIX1: no stage numbers in what the player reads
	if text == _last_message and _time - _last_message_time < 0.6:
		return
	_last_message = text
	_last_message_time = _time
	var color := UiKit.TEXT
	match kind:
		"warn":
			color = UiKit.WARN
		"bad":
			color = UiKit.BAD
		"good":
			color = UiKit.GOOD
	# M8 gate (F30): the same message again moves down (and lives on) instead of showing twice.
	for c in _messages.get_children():
		if c is Label and (c as Label).text == text:
			_messages.remove_child(c)
			c.queue_free()
	var lines := message_line_count(text)
	var l := HudKit.label(text, HudKit.BIG, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.max_lines_visible = MESSAGE_MAX_LINES
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS   # only past the last line it may show
	l.set_meta("born", _time)
	l.set_meta("life", message_lifetime(text))
	l.set_meta("lines", mini(lines, MESSAGE_MAX_LINES))
	_messages.add_child(l)
	# The oldest go until the box's lines hold the newest whole.
	while _messages.get_child_count() > 1 and _message_lines_shown() > MESSAGE_MAX_LINES:
		var old := _messages.get_child(0)
		_messages.remove_child(old)
		old.queue_free()


## M8 gate (F30): the lines `text` takes on the message line - wrapped at words at MESSAGE_WIDTH in
## HudKit.BIG, as its label wraps it (at least 1).
func message_line_count(text: String) -> int:
	var font := get_theme_font("font", "Label")
	if font == null or text == "":
		return 1
	var flags := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, MESSAGE_WIDTH, HudKit.BIG, -1,
		flags).y
	return maxi(1, roundi(h / maxf(font.get_height(HudKit.BIG), 1.0)))


## M8 gate (F30): how long a message stays: MESSAGE_LIFETIME, or for a long one the time to read it
## (READ_CHARS_PER_S after a second to notice it), at most MESSAGE_MAX_LIFETIME. Its last
## MESSAGE_FADE_S fade.
static func message_lifetime(text: String) -> float:
	return clampf(1.0 + text.length() / READ_CHARS_PER_S, MESSAGE_LIFETIME, MESSAGE_MAX_LIFETIME)


## The lines of the messages in the box now.
func _message_lines_shown() -> int:
	var n := 0
	for c in _messages.get_children():
		n += int(c.get_meta("lines", 1))
	return n


## The message lines on screen now, oldest first (tests).
func message_texts() -> PackedStringArray:
	var out := PackedStringArray()
	if _messages == null:
		return out
	for c in _messages.get_children():
		if c is Label and not c.is_queued_for_deletion():
			out.append((c as Label).text)
	return out


func _on_loot(_tick: int, _world_id: String, item_id: String, count: int, _who: String) -> void:
	if get_node_or_null("PickupPop") != null:
		return   # HUNT1: the small "+1 Iron" pop says it (ui/hud/pickup_pop.gd)
	var item := GameData.get_record(item_id)
	show_message("+%d %s" % [count, item.get("display_name", item_id)], "good")


func _refresh_mode_label() -> void:
	if player == null:
		return
	_mode_label.text = mode_line(player.camera_rig.is_first_person(), player.growth_stage,
		InputBindings.last_device_is_pad())


## The line under the resource bars (P16: the buttons of the device in use): "Third person  [V]
## Juvenile Giant   |   F1 / H: controls" on a keyboard, "Third person  [Up]   Juvenile Giant   |   Start:
## menu and controls" on a pad (the overlay has no pad button; the pause menu lists the controls).
static func mode_line(first_person: bool, stage: int, pad: bool) -> String:
	var camera := "First person" if first_person else "Third person"
	if pad:
		var toggle := InputBindings.short_pad_label("camera_toggle")
		var menu := InputBindings.short_pad_label("pause")
		return "%s  [%s]   %s   |   %s: menu and controls" % [camera, toggle if toggle != "" else "-",
			PlayerGrowth.size_name(stage), menu if menu != "" else "Start"]   # FIX1: the size's name, not its stage
	return "%s  [%s]   %s   |   %s: controls" % [camera, InputBindings.describe_action("camera_toggle", false),
		PlayerGrowth.size_name(stage), InputBindings.describe_action("help", false)]


## The mode line shown now (tests).
func mode_line_text() -> String:
	return _mode_label.text if _mode_label != null else ""


func _process(delta: float) -> void:
	_time += delta
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as GiantPlayer
		if player == null:
			return
		_refresh_mode_label()
	if InputBindings.device_serial != _device_serial:
		_device_serial = InputBindings.device_serial
		_labels_dirty = true
		_refresh_mode_label()
	_update_resources()
	_update_bars_fade(delta)
	_hotbar_frame += 1
	if _hotbar_due or _labels_dirty or _hotbar_frame % HOTBAR_FRAMES == 0:
		_update_hotbar()
	else:
		_update_cooldowns()
	_update_target()
	_update_messages()
	_update_signs()
	if _help.visible and _help_key() != _help_signature:
		_rebuild_help()
	var dead := player.controller.state == CombatController.State.DEAD
	if dead and not _death.visible:
		_death_hint.text = death_hint(GameSession.checkpoints_enabled(), OS.is_debug_build())
		_fill_death()
	_death.visible = dead
	_crosshair.visible = not _death.visible
	# Without a captured mouse there is no mouse look; tell the player how to get it back (P16:
	# not a controller player, whose right stick looks around anyway).
	_capture_hint.visible = not _death.visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
		and DisplayServer.get_name() != "headless" and not get_tree().paused \
		and not InputBindings.last_device_is_pad()


## The height of a line of HudKit.SMALL text in the HUD's font.
func _small_line_height() -> float:
	var font := get_theme_font("font", "Label")
	return font.get_height(HudKit.SMALL) if font != null else 16.0


## Updates the resource bars, hotbar and target frame from the current state right away
## (normally once per frame in _process; tests call it to read slot_state() for this tick).
func refresh() -> void:
	if player == null or not is_instance_valid(player):
		return
	_update_resources()
	_update_hotbar()
	_update_target()


## OPEN1: the clean HUD's parts that follow the setting at once (the numbers on the bars, the mode line).
func _apply_style() -> void:
	_hotbar_due = true   # PERF3: the slots follow on the next frame
	var is_clean := clean()
	for key: String in _bar_labels:
		(_bar_labels[key] as Label).visible = not is_clean
	if _mode_label != null:
		_mode_label.visible = not is_clean
	if not is_clean:
		_bars_alpha = 1.0
		if _resources_panel != null:
			_resources_panel.modulate.a = 1.0
	_signs_for = null   # the level's signs follow on the next frame


## OPEN1: the bars fade in on a change (or combat, or low health) and out BAR_HOLD_S after the last one.
func _update_bars_fade(delta: float) -> void:
	var p := player.entity.combatant.pools
	var now := [p.health, p.stamina, p.essence, p.fury, p.health_max, p.stamina_max, p.essence_max, p.fury_max]
	if not _bar_last.has("v") or not _same_values(_bar_last.v, now):
		_bar_last["v"] = now
		_bar_changed_at = _time
	var shown := bars_shown(clean(), _time - _bar_changed_at, p.in_combat(), p.health / maxf(p.health_max, 0.001))
	var step := minf(delta, 0.1) / BAR_FADE_S
	_bars_alpha = clampf(_bars_alpha + (step if shown else -step), 0.0, 1.0)
	_resources_panel.modulate.a = _bars_alpha


static func _same_values(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if absf(float(a[i]) - float(b[i])) > 0.05:
			return false
	return true


## OPEN1: the level's world signs (Label3Ds under its SIGNS_NODE) hide with the clean HUD.
func _update_signs() -> void:
	var level := get_tree().get_first_node_in_group(LevelRoot.GROUP)
	if level == _signs_for:
		return
	_signs_for = level
	var signs := level.get_node_or_null(SIGNS_NODE) as Node3D if level != null else null
	if signs != null:
		signs.visible = not clean()
		for s in signs.get_children():   # FIX1: a sign names no stage number either ("SEALED - STAGE 4" -> "SEALED")
			if s is Label3D:
				(s as Label3D).text = TextUtil.plain_growth((s as Label3D).text)


## PERF4: the pools the bars last showed (the bars and their numbers are set again only when one changed).
var _bars_shown := PackedFloat32Array()


func _update_resources() -> void:
	var p := player.entity.combatant.pools
	var now := PackedFloat32Array([p.health, p.health_max, p.stamina, p.stamina_max, p.essence, p.essence_max, p.fury,
		p.fury_max])
	if now != _bars_shown:
		_bars_shown = now
		_update_bars(p)
	_update_frost()
	_update_water()
	_update_chains()
	_update_heat()


func _update_bars(p: ResourcePool) -> void:
	var values := {"health": [p.health, p.health_max], "stamina": [p.stamina, p.stamina_max],
		"essence": [p.essence, p.essence_max], "fury": [p.fury, p.fury_max]}
	for key: String in values:
		var v: Array = values[key]
		(_bars[key] as ProgressBar).value = float(v[0]) / maxf(float(v[1]), 0.001)
		(_bar_labels[key] as Label).text = "%d / %d" % [ceili(v[0]) if key == "health" else floori(v[0]), int(v[1])]


## Shows meter `m` (or hides it when `show` is false) with bar value `value`, `text` in its label, in the warning colour
## `warn` when given (UiKit.TEXT, every HUD label's colour, otherwise). The colour is set only when it changes.
static func _set_meter(m: Dictionary, show: bool, value := 0.0, text := "", warn := Color(0, 0, 0, 0)) -> void:
	if m.is_empty():
		return
	(m.panel as Control).visible = show
	if not show:
		return
	(m.bar as ProgressBar).value = value
	(m.label as Label).text = text
	HudKit.set_font_color(m.label as Label, warn if warn.a > 0.0 else UiKit.TEXT)


## A meter's state (tests): {"visible", "value", "text"}; {} before the HUD is built.
static func _meter_state(m: Dictionary) -> Dictionary:
	if m.is_empty():
		return {}
	return {"visible": (m.panel as Control).visible, "value": (m.bar as ProgressBar).value, "text": (m.label as Label).text}


## D1: the frost meter follows the rime on him (hidden at none); "FROZEN" while it holds him fast.
func _update_frost() -> void:
	if _frost.is_empty():
		return
	var r = player.rime
	var show: bool = r != null and (float(r.rime) > 0.5 or r.is_frozen())
	if not show:
		_set_meter(_frost, false)
		return
	_set_meter(_frost, true, r.fraction(), "FROZEN - heavy blow!" if r.is_frozen() else ("%d%%%s" % [
		int(round(r.fraction() * 100.0)), "  (by the fire)" if bool(r.warm) else ""]))


## D2: the water meter follows the share of him under the storm's water (hidden dry or with no storm awake near him);
## its warning while a bolt is coming down on the water near him.
func _update_water() -> void:
	if _water.is_empty():
		return
	var st = player.storm
	var show: bool = st != null and bool(st.danger) and (st.in_water() or st.warned())
	if not show:
		_set_meter(_water, false)
		return
	var value := clampf(float(st.wet) * 2.0, 0.0, 1.0)
	if st.warned() and st.in_water():
		_set_meter(_water, true, value, "LIGHTNING ON THE WATER - get out!", WATER_WARN_COLOR)
	else:
		_set_meter(_water, true, value, "%.0f m deep - %d%% of you under it" % [float(st.depth_m),
			int(round(float(st.wet) * 100.0))])


## E1: the chain meter follows the chains on him (hidden while he is free): the tautest one's strain, and what to do.
func _update_chains() -> void:
	if _chain.is_empty():
		return
	var f = player.fetter
	var show: bool = f != null and f.count() > 0
	if not show:
		_set_meter(_chain, false)
		return
	var value := clampf(float(f.max_strain()), 0.0, 1.0)
	if f.is_pinned():
		_set_meter(_chain, true, value, "PINNED - heave (heavy) to tear free!", WATER_WARN_COLOR)
	elif f.is_bound():
		_set_meter(_chain, true, value, "%d chains - legs bound: heave or pull away" % int(f.count()), WATER_WARN_COLOR)
	else:
		_set_meter(_chain, true, value, "1 chain - pull away from it or heave (heavy)")


## E2: the heat meter follows the heat on him (hidden at none): "ABLAZE - into the water!" while he burns, the water's
## cooling while he stands in it.
func _update_heat() -> void:
	if _heat.is_empty():
		return
	var h = player.heat
	var show: bool = h != null and float(h.heat) > 0.5
	if not show:
		_set_meter(_heat, false)
		return
	if h.is_ablaze():
		_set_meter(_heat, true, h.fraction(), "ABLAZE - into the water!", HEAT_WARN_COLOR)
	else:
		_set_meter(_heat, true, h.fraction(), "%d%%%s" % [int(round(h.fraction() * 100.0)),
			"  (cooling in the water)" if bool(h.wading) else ""])


## E2: the heat meter's state (tests): {"visible", "value", "text"}.
func heat_meter() -> Dictionary:
	return _meter_state(_heat)


## E1: the chain meter's state (tests): {"visible", "value", "text"}.
func chain_meter() -> Dictionary:
	return _meter_state(_chain)


## D2: the water meter's state (tests): {"visible", "value", "text"}.
func water_meter() -> Dictionary:
	return _meter_state(_water)


## D1: the frost meter's state (tests): {"visible", "value", "text"}.
func frost_meter() -> Dictionary:
	return _meter_state(_frost)


func _update_hotbar() -> void:
	var c := player.controller
	var pools := player.entity.combatant.pools
	_update_slots(c, pools)
	_labels_dirty = false
	_hotbar_due = false


## PERF3: the frames between the hotbar's full passes - each slot's ability, its reason (CombatController.
## preview_reason with every component's parameters), key, cost and target line: about half a millisecond of script a
## frame in the browser. The cooldown sweeps and timers follow every frame (_update_cooldowns); a change of the input
## device, the HUD style or a press that flashes a reason brings the next full pass to the next frame.
## PERF4: 8 (was 3): a full pass cost about 0.3 ms natively in a town (a millisecond a frame in the browser).
const HOTBAR_FRAMES := 8
var _hotbar_frame := 0
var _hotbar_due := true


## PERF6: _update_cooldowns has nothing to change while every slot it (or the last full pass) showed was ready, no
## cooldown started or was cleared since (Cooldowns.revision: the cooldowns, their revision and the style it saw then,
## _cool_seen, at tick _cool_seen_tick) and the clock has not gone back.
var _cool_seen := []
var _cool_seen_tick := 0
var _cool_settled := false


## PERF3: between the hotbar's full passes, each filled slot's cooldown sweep, timer and name (shown while ready).
func _update_cooldowns() -> void:
	var c := player.controller
	if c == null or c.cooldowns == null:
		return
	var is_clean := clean()
	var seen := [c.cooldowns, c.cooldowns.revision, is_clean]
	if _cool_settled and seen == _cool_seen and Sim.tick >= int(_cool_seen_tick):
		return
	_cool_seen = seen
	_cool_seen_tick = Sim.tick
	_cool_settled = true
	for slot: Dictionary in _slots:
		var i: int = slot.index
		if i == STOMP_SLOT or i == GRAB_SLOT:
			continue
		var def := slot.get("cost_of") as ActionDef
		if def == null or i >= _slot_states.size() or str(_slot_states[i].get("id", "")) != def.id:
			continue
		var id := def.id
		var remaining := c.cooldowns.remaining_s(id, Sim.tick)
		if remaining > 0.0:
			_cool_settled = false
		_shade(slot, c.cooldowns.remaining_fraction(id, Sim.tick))
		(slot.timer as Label).text = ("%.1f" % remaining) if remaining > 0.0 and not is_clean else ""
		(slot.title as Label).visible = remaining <= 0.0 and not (is_clean and (slot.pic as TextureRect).visible)


## PERF6: the components that give preview_params, for the components they were found among.
var _providers: Array = []
var _providers_of: Array = []


func _update_slots(c: CombatController, _pools: ResourcePool) -> void:
	var comps: Array = player.components()
	if comps != _providers_of:
		_providers_of = comps.duplicate()
		_providers = []
		for comp in comps:
			if comp.has_method("preview_params"):
				_providers.append(comp)
	var providers := _providers
	for slot: Dictionary in _slots:
		var i: int = slot.index
		if i == STOMP_SLOT:
			_update_stomp_slot(slot)
			continue
		if i == GRAB_SLOT:
			_update_grab_slot(slot)
			continue
		var is_ultimate := i == 8
		var id := str(c.loadout.get("ultimate" if is_ultimate else "slot_%d" % (i + 1), ""))
		var def: ActionDef = c.library.get(id) if id != "" else null
		if _labels_dirty:
			var keys := slot_keys(i, InputBindings.last_device_is_pad())
			(slot.key as Label).text = keys[0]
			(slot.pad as Label).text = keys[1]
		var key_text := (slot.key as Label).text
		var alt_text := (slot.pad as Label).text
		var root: PanelContainer = slot.root
		root.visible = slot_shown(clean(), i, def != null)
		if def == null:
			(slot.title as Label).text = "ULT" if is_ultimate else ""
			(slot.title as Label).visible = true
			(slot.cost as Label).text = ""
			slot["cost_of"] = null
			(slot.timer as Label).text = ""
			(slot.reason as Label).text = ""
			(slot.target as Label).text = ""
			_shade(slot, 0.0)
			root.modulate = Color(1, 1, 1, 0.45)
			_set_picture(slot, "")
			_slot_states[i] = {"id": "", "reason_code": "", "reason": "", "target": "", "key": key_text,
				"alt_key": alt_text}
			continue
		var is_clean := clean()
		root.modulate = Color.WHITE
		_set_picture(slot, def.id)
		(slot.title as Label).text = def.hotbar_label
		if slot.get("cost_of") != def:   # (the cost line is the ability's: made again only when the slot's changes)
			slot["cost_of"] = def
			(slot.cost as Label).text = cost_text(def)
		var remaining := c.cooldowns.remaining_s(def.id, Sim.tick)
		if remaining > 0.0:
			_cool_settled = false   # PERF6: its sweep follows every frame
		var frac := c.cooldowns.remaining_fraction(def.id, Sim.tick)
		_shade(slot, frac)
		(slot.timer as Label).text = ("%.1f" % remaining) if remaining > 0.0 and not is_clean else ""
		# M9 gate (lane review): the timer, not the name over it. GUIDE1: the clean slot is its picture (the name only
		# when the ability has none), its key and the cooldown's sweep.
		var pictured := (slot.pic as TextureRect).visible
		(slot.title as Label).visible = remaining <= 0.0 and not (is_clean and pictured)
		var slot_key := "ultimate" if is_ultimate else "slot_%d" % (i + 1)
		var params := _preview_params(slot_key, def, providers)
		var code := c.preview_reason(&"ultimate" if is_ultimate else &"slot", params)
		var reason := reason_text(code, def)
		var flashing := float(slot.get("flash_until", -1.0)) > _time
		(slot.reason as Label).text = clean_reason(str(slot.get("flash_text", reason)), flashing) if is_clean else reason
		(slot.cost as Label).visible = not is_clean
		(slot.pad as Label).visible = not is_clean
		if is_clean and code != "" and code != "cooldown":
			root.modulate = UNUSABLE
		var target := ""
		if def.hit_shape == "projectile":
			var locked := player.locked_entity()
			target = TARGET_LOCKED if locked != null and locked.is_alive() else TARGET_AIM
		(slot.target as Label).text = target if not is_clean else ""
		_slot_states[i] = {"id": def.id, "reason_code": code, "reason": reason, "target": target,
			"key": key_text, "alt_key": alt_text}


## An ability's cost on its hotbar slot: "20 STA 10 MAG" ("" when it costs nothing).
static func cost_text(def: ActionDef) -> String:
	var costs := PackedStringArray()
	if def.stamina_cost > 0.0:
		costs.append("%d STA" % int(def.stamina_cost))
	if def.essence_cost > 0.0:
		costs.append("%d MAG" % int(def.essence_cost))   # GUIDE1: magic (the pool's id stays essence)
	if def.fury_cost > 0.0:
		costs.append("%d RAGE" % int(def.fury_cost))   # GUIDE1: rage (the pool's id stays fury)
	return " ".join(costs)


## U1: slot `slot`'s picture of ability `id` ("" none): the atlas tile under the box, whose fill thins over it.
func _set_picture(slot: Dictionary, id: String) -> void:
	var pic := slot.get("pic") as TextureRect
	if pic == null or str(pic.get_meta("for", "-")) == id:
		return
	pic.set_meta("for", id)
	pic.texture = SkillPictures.hotbar_texture(id) if id != "" else null
	pic.visible = pic.texture != null
	(slot.box as HudKit.Box).bg = Color(UiKit.BG, 0.38) if pic.visible else UiKit.BG
	(slot.root as Control).queue_redraw()


## Play 1: the STOMP slot - the crush underfoot's switch (G), ON or OFF; slot_state(STOMP_SLOT) reads
## {"id": "crush_underfoot", "reason_code": "", "reason": "", "target": "", "key", "alt_key", "on"}.
func _update_stomp_slot(slot: Dictionary) -> void:
	if _labels_dirty or (slot.key as Label).text == "":
		var keys := slot_keys(STOMP_SLOT, InputBindings.last_device_is_pad())
		(slot.key as Label).text = keys[0]
		(slot.pad as Label).text = keys[1]
	var on := CrushRules.underfoot_on()
	var title := slot.title as Label
	title.text = STOMP_TITLE
	title.visible = true
	var state := slot.cost as Label
	state.text = "ON" if on else "OFF"
	HudKit.set_font_color(state, STOMP_ON if on else UiKit.MUTED)
	(slot.timer as Label).text = ""
	(slot.reason as Label).text = ""
	(slot.target as Label).text = ""
	_shade(slot, 0.0)
	(slot.root as PanelContainer).modulate = Color.WHITE if on else Color(1, 1, 1, 0.6)
	(slot.root as PanelContainer).visible = slot_shown(clean(), STOMP_SLOT, true)
	_slot_states[STOMP_SLOT] = {"id": CrushRules.SETTING, "reason_code": "", "reason": "", "target": "",
		"key": (slot.key as Label).text, "alt_key": (slot.pad as Label).text, "on": on}


## W1: the GRAB slot - picking up, holding, throwing (the interact key); slot_state(GRAB_SLOT) reads
## {"id": "ability.grab_hold", "reason_code": "", "reason": "", "target": <name>, "key", "alt_key", "state"}.
func _update_grab_slot(slot: Dictionary) -> void:
	if _labels_dirty or (slot.key as Label).text == "":
		var keys := slot_keys(GRAB_SLOT, InputBindings.last_device_is_pad())
		(slot.key as Label).text = keys[0]
		(slot.pad as Label).text = keys[1]
	var st: Dictionary = player.grab.slot_state() if player != null and player.grab != null else {"state": "", "target": ""}
	var state := str(st.get("state", ""))
	var title := slot.title as Label
	title.text = GRAB_TITLE
	title.visible = true
	(slot.pad as Label).visible = not clean()   # GUIDE1: the clean slot names the device in use only
	var line := slot.cost as Label
	line.text = {"hold": "HOLD", "ready": "READY", "stagger": "STAGGER"}.get(state, "")
	HudKit.set_font_color(line, GRAB_READY if state in ["hold", "ready"] else UiKit.MUTED)
	(slot.timer as Label).text = ""
	(slot.reason as Label).text = ""
	(slot.target as Label).text = ""
	_shade(slot, 0.0)
	(slot.root as PanelContainer).modulate = Color.WHITE if state in ["hold", "ready"] else Color(1, 1, 1, 0.5)
	(slot.root as PanelContainer).visible = slot_shown(clean(), GRAB_SLOT, true, state)
	_slot_states[GRAB_SLOT] = {"id": PlayerGrab.GRAB_ID, "reason_code": "", "reason": "", "target": str(st.get("target", "")),
		"key": (slot.key as Label).text, "alt_key": (slot.pad as Label).text, "state": state}


## GUIDE1: a press of a slot that cannot be used now flashes its short reason under it for FLASH_S (the clean HUD
## shows no reason otherwise).
func _flash_slot(action_id: String, code: String, def: ActionDef) -> void:
	for slot: Dictionary in _slots:
		var i: int = slot.index
		if i == STOMP_SLOT or i == GRAB_SLOT or player == null or player.controller == null:
			continue
		if str(player.controller.loadout.get("ultimate" if i == 8 else "slot_%d" % (i + 1), "")) == action_id:
			slot["flash_until"] = _time + FLASH_S
			slot["flash_text"] = reason_text(code, def)
			_hotbar_due = true   # PERF3: shown on the next frame


## GUIDE1: whether slot text shows in the clean HUD: the reason only while it flashes after a press.
static func clean_reason(reason: String, flashing: bool) -> String:
	return reason if flashing else ""


## A hotbar slot's two key labels (P16): [the binding of the device the prompts follow (large,
## top left), the other device's (small, top right)]. index 0-7 = slots 1-8, 8 = the ultimate, (Play 1)
## STOMP_SLOT the crush underfoot's switch.
## Keyboard: ["6", "LT+Rt"]; pad: ["LT+Rt", "6"] (a slot without a pad binding keeps its key).
static func slot_keys(index: int, pad: bool) -> Array[String]:
	var action_name := "ultimate" if index == 8 else ("crush_toggle" if index == STOMP_SLOT else \
		("interact" if index == GRAB_SLOT else "ability_%d" % (index + 1)))
	var kb := InputBindings.describe_action(action_name, false)
	var combo := InputBindings.short_pad_label(action_name)
	if pad and combo != "":
		return [combo, kb] as Array[String]
	return [kb, combo] as Array[String]


## Request parameters for a slot's preview: {"slot": n} for slots 1-8, {} for the ultimate,
## plus whatever the player components in `providers` add through preview_params(slot_key,
## def, params).
func _preview_params(slot_key: String, def: ActionDef, providers: Array) -> Dictionary:
	var params := {} if slot_key == "ultimate" else {"slot": int(slot_key.substr(5))}
	for comp: Object in providers:
		comp.call("preview_params", slot_key, def, params)
	return params


## Hotbar text for a preview_reason code ("" = available): Dead, Stage N, Lv N, Cooldown,
## Stamina, Essence, Fury, Busy, No target, Out of range (P16: a projectile locked beyond its
## reach), and short texts for the grab codes (P16: P07's codes capitalised were too long for a
## slot); anything else is shown capitalised.
static func reason_text(code: String, def: ActionDef) -> String:
	match code:
		"":
			return ""
		"dead":
			return "Dead"
		"locked":
			return "Grow first"   # FIX1: plain words, no stage number
		"level_locked":
			return "Lv %d" % (def.unlock_level if def != null else 1)
		"cooldown":
			return "Cooldown"
		"stamina":
			return "Stamina"
		"essence":
			return "Magic"   # GUIDE1: plain words (the pool's id stays "essence")
		"fury":
			return "Rage"   # GUIDE1: plain words (the pool's id stays "fury")
		"busy", "airborne":
			return "Busy"
		"no_target", "no_grab_target", "nothing_in_reach":
			return "No target"
		"out_of_range":
			return "Out of range"
		"holding":
			return "Hands full"
		"not_holding":
			return "Hand empty"
		"not_staggered":
			return "Stagger it"
		"too_tall", "too_heavy_to_crush":
			return "Too big"
		"immune", "not_grabbable", "no_attach_profile":
			return "No grip"
		"no_los":
			return "No sight"
		"no_permission":
			return "Too small"
	return code.capitalize()


## What hotbar slot `index` (0-7 = slots 1-8, 8 = ultimate) shows now: {"id", "reason_code"
## (the preview_reason code), "reason" (its text), "target" (projectile slots: TARGET_LOCKED or TARGET_AIM)}.
func slot_state(index: int) -> Dictionary:
	if index < 0 or index >= _slot_states.size():
		return {}
	return _slot_states[index].duplicate()


func _update_target() -> void:
	var target := player.locked_entity()
	var cam := player.camera_rig.camera
	if target == null or not target.is_alive():
		_target_frame.visible = false
		_marker.visible = false
		return
	# P11a: while the boss bar shows the locked boss, its bar replaces the target frame. P16: while
	# it shows another (engaged) boss, the frame of the locked target sits below the bar.
	_target_frame.visible = not boss_bar_shows(target)
	var top := TARGET_FRAME_TOP_UNDER_BOSS if boss_bar_visible() else TARGET_FRAME_TOP
	if _target_frame.offset_top != top:
		_target_frame.offset_top = top
		_target_frame.offset_bottom = top + TARGET_FRAME_HEIGHT
	# P27: the lock line - PlayerTargeting.lock_label() (P30: a formation's name and count, a banner's
	# name after a drawn flag), else the target's name; then the distance.
	var line := lock_line(_lock_label(target))
	_target_flag.visible = bool(line.banner)
	_target_name.text = "%s   %d m" % [str(line.text), int(player.global_position.distance_to(target.actor.global_position))]
	_fit_lock_line()
	var p := target.combatant.pools
	_target_bar.value = p.health / maxf(p.health_max, 0.001)
	_target_hint.text = lock_hint(InputBindings.last_device_is_pad())
	# P11a: the marker sits on the lock point the camera frames (a knee of a much taller target).
	var anchor := target.lock_anchor_position(float(player.profile.get("height_m", 3.66))) \
		+ MotionSmoothing.drawn_offset(target.actor)   # H3: on the target where it is drawn
	if cam != null and not cam.is_position_behind(anchor):
		_marker.visible = true
		_marker.position = cam.unproject_position(anchor) - Vector2(16, 16)
	else:
		_marker.visible = false


## M8 screenshot pass (V2): the lock line's label as wide as its text (plus its drop shadow), at most
## the line's room - the frame's width less the panel's margins, and less the flag and its gap while
## the flag shows - so the centred line shows the name and the distance and trims only a text too long
## for the frame (a trimming Label's own minimum width is 1 px). Measured only when the text or the
## flag changes.
func _fit_lock_line() -> void:
	var key := "%s|%s" % [_target_name.text, _target_flag.visible]
	if key == _lock_line_fitted:
		return
	_lock_line_fitted = key
	var font := _target_name.get_theme_font("font")
	var need := 1.0
	if font != null:
		need = ceilf(font.get_string_size(_target_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			_target_name.get_theme_font_size("font_size")).x) + 1.0
	var room := TARGET_FRAME_WIDTH - _target_frame.get_theme_stylebox("panel").get_minimum_size().x
	if _target_flag.visible:
		room -= _target_flag.custom_minimum_size.x + LOCK_LINE_SEPARATION
	_target_name.custom_minimum_size.x = clampf(need, 1.0, maxf(room, 1.0))


## The lock label of the player's lock (PlayerTargeting.lock_label, P30), else `target`'s name.
func _lock_label(target: CombatEntity) -> String:
	if player.targeting != null and player.targeting.has_method("lock_label"):
		var label := str(player.targeting.call("lock_label"))
		if label != "":
			return label
	return target.display_name()


## The lock line for a lock label (P27): {"text", "banner"} - a banner's mark (BANNER_MARK) becomes
## a drawn flag ("banner": true) and leaves the text: "⚑ Banner of the Toll-Riders" ->
## {"text": "Banner of the Toll-Riders", "banner": true}.
static func lock_line(label: String) -> Dictionary:
	var t := label.strip_edges()
	if t.begins_with(BANNER_MARK):
		return {"text": t.trim_prefix(BANNER_MARK).strip_edges(), "banner": true}
	return {"text": t, "banner": false}


## The lock line shown now: {"text" (with the distance), "banner"} ({} while no frame shows; tests).
func lock_line_now() -> Dictionary:
	if _target_frame == null or not _target_frame.visible:
		return {}
	return {"text": _target_name.text, "banner": _target_flag.visible}


## True while the boss bar widget (ui/hud/boss_bar.gd, P11a) shows `target` (P11a: the target
## frame is hidden then, so the boss's health is not shown twice).
func boss_bar_shows(target: CombatEntity) -> bool:
	var bar := get_node_or_null("BossBar")
	return bar != null and bar.has_method("shows_entity") and bool(bar.call("shows_entity", target))


## True while the boss bar widget shows any boss (P16: the target frame then sits below it).
func boss_bar_visible() -> bool:
	var bar := get_node_or_null("BossBar")
	return bar != null and bar.has_method("bar_visible") and bool(bar.call("bar_visible"))


## The target frame's hint (P16: the device in use): "LOCKED  -  Wheel Up / Wheel Down to switch",
## "LOCKED  -  flick the right stick to switch".
static func lock_hint(pad: bool) -> String:
	if pad:
		return "LOCKED  -  flick the right stick to switch"
	return "LOCKED  -  %s / %s to switch" % [InputBindings.describe_action("target_prev", false),
		InputBindings.describe_action("target_next", false)]


## True while the lock-on target frame is showing (tests).
func target_frame_visible() -> bool:
	return _target_frame != null and _target_frame.visible


## The target frame's rect in this HUD (tests: it moves below the boss bar).
func target_frame_rect() -> Rect2:
	return _target_frame.get_rect() if _target_frame != null else Rect2()


## The HUD's fixed screen regions for a `view`-sized screen (P16 layout check): name -> Rect2,
## this node's (resources, hotbar with its key, target and reason lines, capture hint,
## messages, the target frame at both of its heights) and every widget's (HudWidget.layout_regions).
## Full-screen overlays that draw at points (crosshair, lock marker, threat arrows, objective
## marker), the death and help overlays and the F3 debug panel are not regions.
func layout_regions(view: Vector2) -> Dictionary:
	var out := {
		"resources": HudWidget.anchored_rect(_resources_panel, view),
		"hotbar": HudWidget.anchored_rect(_hotbar, view).grow_individual(10.0, 16.0, 10.0, 16.0),
		"capture_hint": HudWidget.anchored_rect(_capture_hint, view),
		"messages": HudWidget.anchored_rect(_messages, view),
		# Dgate: D1's frost meter and D2's water meter over the status row
		"frost_meter": HudWidget.anchored_rect(_frost.get("panel"), view),
		"water_meter": HudWidget.anchored_rect(_water.get("panel"), view),
		"chain_meter": HudWidget.anchored_rect(_chain.get("panel"), view),   # E1
		"heat_meter": HudWidget.anchored_rect(_heat.get("panel"), view),   # E2
	}
	var frame := HudWidget.anchored_rect(_target_frame, view)
	out["target_frame"] = Rect2(frame.position.x, TARGET_FRAME_TOP, frame.size.x, TARGET_FRAME_HEIGHT)
	out["target_frame_under_boss_bar"] = Rect2(frame.position.x, TARGET_FRAME_TOP_UNDER_BOSS, frame.size.x,
		TARGET_FRAME_HEIGHT)
	for c in get_children():
		if c is HudWidget:
			var regions: Dictionary = (c as HudWidget).layout_regions(view)
			for key: String in regions:
				out[key] = regions[key]
	return out


## The fixed panels drawn now - visible, with something in them - as rects on a `view`-sized screen
## (M4 gate): what the edge overlays (threat arrows, the off-screen objective marker) keep clear of
## through HudEdge.clear_of. Each is its layout region (layout_regions); the target frame's is where
## it is now (below the boss bar or not). An empty message stack or status row is none.
func overlay_keep_out(view: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var regions := layout_regions(view)
	var controls := layout_controls()
	for key: String in controls:
		var c := controls[key] as Control
		if c == null or not c.is_visible_in_tree() or not _shows_something(c):
			continue
		if key == "target_frame":
			out.append(HudWidget.anchored_rect(c, view))
		elif regions.has(key):
			out.append(regions[key])
	return out


## False for a label without text and a box without a visible child (nothing drawn there now).
static func _shows_something(c: Control) -> bool:
	if c is Label:
		return (c as Label).text != ""
	if c is BoxContainer:
		for child in c.get_children():
			if child is CanvasItem and (child as CanvasItem).visible:
				return true
		return false
	return true


## The Controls behind the regions that have one (tests compare their drawn rects with
## layout_regions at the real screen size): the HUD's panels and every widget's.
func layout_controls() -> Dictionary:
	var out := {"resources": _resources_panel, "hotbar": _hotbar,
		"capture_hint": _capture_hint, "messages": _messages, "target_frame": _target_frame,
		"frost_meter": _frost.get("panel"), "water_meter": _water.get("panel"), "chain_meter": _chain.get("panel"),
		"heat_meter": _heat.get("panel")}
	for c in get_children():
		if c is HudWidget:
			out.merge((c as HudWidget).layout_controls(), true)
	return out


## The screen point the lock marker is centred on (Vector2.INF while it is hidden; tests).
func lock_marker_point() -> Vector2:
	if _marker == null or not _marker.visible:
		return Vector2.INF
	return _marker.position + Vector2(16, 16)


func _update_messages() -> void:
	for child in _messages.get_children():
		var age := _time - float(child.get_meta("born", _time))
		var life := float(child.get_meta("life", MESSAGE_LIFETIME))
		(child as Label).modulate.a = clampf((life - age) / MESSAGE_FADE_S, 0.0, 1.0)
		if age > life:
			_messages.remove_child(child)
			child.queue_free()


## P39f: hides the HUD while a modal screen is open and shows it again when the last one closes. A plain Node
## (it draws nothing) that runs while the game is paused - the HUD itself is pausable.
class MenuWatch:
	extends Node

	var hud: Hud

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		if hud != null and is_instance_valid(hud):
			hud.sync_menu_hidden()


## P39f: hides the HUD while a screen stack in the tree has a screen open (ScreenStack.any_open_in), shows it
## when none has. Returns whether it is hidden now.
func sync_menu_hidden() -> bool:
	var open := is_inside_tree() and ScreenStack.any_open_in(get_tree())
	if visible == open:
		visible = not open
	return open


## True while the HUD is hidden behind an open screen (tests).
func menu_hidden() -> bool:
	return not visible


## P27: rectangles only (a dot and four ticks), so the crosshair joins the HUD's batch of rectangles
## (its circle and ring were two draw calls of their own every frame).
class Crosshair:
	extends Control

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var c := (size * 0.5).round()
		var shade := Color(0, 0, 0, 0.45)
		HudKit.draw_dot(self, c, 2.5, shade)
		HudKit.draw_dot(self, c, 1.5, Color(1, 1, 1, 0.9))
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var mid := c + d * 9.0
			var half := Vector2(absf(d.y), absf(d.x)) * 0.75 + Vector2(absf(d.x), absf(d.y)) * 2.0
			draw_rect(Rect2(mid - half, half * 2.0), shade)


## P27: the lock diamond as four turned rectangles and a dot (it was a polyline and a circle).
class LockMarker:
	extends Control

	func _ready() -> void:
		size = Vector2(32, 32)

	func _draw() -> void:
		var c := Vector2(16, 16)
		HudKit.draw_diamond_outline(self, c, 13.0, Color(1.0, 0.35, 0.25), 2.5)
		HudKit.draw_dot(self, c, 2.0, Color(1.0, 0.35, 0.25))


## P27: the banner's flag before its name on the lock line: a pole and a flag (two rectangles).
class BannerFlag:
	extends Control

	func _draw() -> void:
		var h := size.y
		draw_rect(Rect2(1, 1, 2, h - 2), Color(0.85, 0.8, 0.7))
		draw_rect(Rect2(3, 2, size.x - 4, h * 0.45), Hud.BANNER_FLAG_COLOR)
