class_name CharacterPage
extends ScrollContainer
## H1: the player screen's Character tab - the attributes to spend (the AttributePanel: plan points with + and -, see
## what they make in the stats panel's green differences, Confirm), the ancestry and the talents learned (chosen at a
## shrine), the growth track (stages 1-10: reached, next and what it needs, to come: CharacterScreen.growth_track) and,
## in the open world, "Watch the intro" (A5's replay, out of a fight). Attribute points are spent anywhere, as the
## old Attributes screen spent them (the rule is PlayerProgression.allocate's).

const GOLD := Color(1.0, 0.86, 0.45)

var screen: UiScreen
var player: GiantPlayer
var stats: StatsPanel
var panel_ui: AttributePanel
var intro_button: Button
var _summary: Label
var _track: VBoxContainer
var _lines: PackedStringArray = []


func setup(p_screen: UiScreen, p: GiantPlayer, p_stats: StatsPanel) -> void:
	screen = p_screen
	player = p
	stats = p_stats


func _ready() -> void:
	name = "Character"
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(v)
	_summary = UiKit.label("", 16)
	v.add_child(_summary)
	v.add_child(UiKit.label("Attributes", 18, GOLD))
	if player != null and player.progression != null:
		panel_ui = AttributePanel.new()
		panel_ui.setup(player)
		panel_ui.allocated.connect(func(_r: Dictionary) -> void: _changed())
		panel_ui.refreshed.connect(_on_panel_refreshed)
		v.add_child(panel_ui)
	else:
		v.add_child(UiKit.label("No giant in play.", 14, UiKit.MUTED))
	v.add_child(UiKit.label("Growth", 18, GOLD))
	_track = VBoxContainer.new()
	_track.add_theme_constant_override("separation", 1)
	v.add_child(_track)
	intro_button = UiKit.button(CharacterScreen.WATCH_INTRO, 15)
	intro_button.name = "WatchIntro"
	intro_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	intro_button.pressed.connect(_on_watch_intro)
	v.add_child(intro_button)


func on_shown() -> void:
	refresh()


func refresh() -> void:
	if _summary == null:
		return
	var g := CharacterScreen.giant_info(player)
	_summary.text = "Level %d    %s    %s, %d ft (%.1f m)" % [int(g.level), str(g.xp_text),   # FIX1: no stage number
		str(g.stage_name), int(g.height_ft), float(g.height_m)]
	_lines = PackedStringArray([_summary.text])
	if panel_ui != null:
		panel_ui.refresh()
	for c in _track.get_children():
		_track.remove_child(c)
		c.queue_free()
	for r: Dictionary in CharacterScreen.growth_track(player):
		var color := UiKit.GOOD if str(r.state) == "reached" else (GOLD if str(r.state) == "next" else UiKit.MUTED)
		var text := "%s   %d ft   level %d   %s" % [PlayerGrowth.size_name(int(r.stage)), int(r.height_ft), int(r.level),
			str(r.text)]   # FIX1: the size's name, not its stage number
		if str(r.get("natural", "")) != "":
			text += "   (you can %s)" % str(r.natural)   # N1: a natural ability that comes with this size
		var l := UiKit.label(text, 13, color)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_track.add_child(l)
		_lines.append(text)
	intro_button.visible = CharacterScreen.intro_place_ok()
	var blocked := CharacterScreen.intro_blocked() != "" if intro_button.visible else true
	intro_button.disabled = blocked
	intro_button.text = CharacterScreen.WATCH_INTRO_BLOCKED if blocked and intro_button.visible else CharacterScreen.WATCH_INTRO


func _on_panel_refreshed() -> void:
	if stats != null and panel_ui != null:
		if panel_ui.pending.is_empty():
			stats.clear_delta()
		else:
			stats.show_delta(StatsPanel.snapshot(player, null, "", panel_ui.pending),
				"With the %d point%s planned:" % [panel_ui.planned_total(), "" if panel_ui.planned_total() == 1 else "s"])
	if screen != null and is_instance_valid(screen) and screen.is_inside_tree() and is_visible_in_tree():
		screen.refresh_focus()


func _changed() -> void:
	if stats != null:
		stats.clear_delta()
		stats.refresh()
	refresh()


func _on_watch_intro() -> void:
	if not CharacterScreen.intro_place_ok() or CharacterScreen.intro_blocked() != "":
		refresh()
		return
	if screen != null and screen.stack != null:
		screen.stack.close_all()
	GameSession.play_cutscene(ExpansionState.INTRO_ID)


func first_focus() -> Control:
	var f := panel_ui.first_focus() if panel_ui != null else null
	if UiNav.focusable(f):
		return f
	return intro_button if UiNav.focusable(intro_button) else null


func focus_rows() -> Array:
	var rows: Array = panel_ui.focus_rows() if panel_ui != null else []
	rows.append([intro_button])
	return rows


func nav_hint(pad: bool) -> String:
	if pad:
		return "A: + / - a point     LB / RB: tabs     B: close"
	return "Plan points with + and -, then Confirm     Q / E or 1-4: tabs     Esc: close"


## The tab as text (tests).
func lines() -> PackedStringArray:
	return _lines
