class_name GrowOverlay
extends Control
## GROW1 (docs/systems/GROW1.md): the moments of growing and gearing up, over the HUD and under the screens (main.gd
## adds it beside the HUD; it is active only in a played campaign with a display: never headless, with the autopilot or
## in the sandbox - `active`):
##
##   * the gods' gift: on a New Game (Events.level_entered "new_game") while no weapon was given (GodWeapons), the gift
##     screen opens once nothing else is on screen (after the opening's golden descent); a save from before the gift
##     gets the same choice on Continue;
##   * a level-up: "LEVEL 7!" in large gold with a glow (the level-up sound is the cue router's), then - out of combat -
##     the reward cards (LevelUpScreen). In a fight the choice waits: a small "Choose your reward" shows and the cards
##     open once the fight is over. Settings "level_up_choices" automatic: the reward is taken at once (LevelCards).
##     A save from before this with more than MAX_WAITING choices takes the extra ones automatically on load;
##   * growth: when a shrine can grow the giant (GrowGuide.best, polled every POLL_S), "You can GROW!" in large letters,
##     the shrine's mark on the compass (compass_target) and a column of golden light over that shrine
##     (Shrine.set_grow_light). At the shrine, holding the interact key HOLD_S grows him at once (no menu); a tap opens
##     the shrine (Rest, Grow, Look); a blocker is one plain line ("Finish the fight first");
##   * after a growth, one card of what got better and what the new size opens (LATE1: GrowGuide.card_lines -
##     "Taller: 96 ft -> 116 ft", "New move: Skyfall Leap (key 6)", "You can now climb the highest passes").
## Read API (tests): active, banner_text(), prompt_text(), news_text(), hold_progress(), compass_target.

const POLL_S := 1.0
const BANNER_S := 2.8
const GROW_BANNER_S := 3.6
const NEWS_DELAY_S := 2.5
const NEWS_S := 9.0
const HOLD_S := 0.7
const CALM_S := 1.2
const GIFT_QUIET_S := 0.6
## A save from before the cards with more choices than this takes the rest automatically.
const MAX_WAITING := 3
const GOLD := Color(1.0, 0.84, 0.45)

## The one overlay in the tree (the shrines ask it for the hold), or null.
static var instance: GrowOverlay = null
## Where the compass points for growing (world space; INF = nowhere).
static var compass_target := Vector3.INF

var active := false
var _player: GiantPlayer
var _poll := 0.0
var _best: Dictionary = {}
var _lit_shrine := ""
var _banner: Control
var _banner_label: Label
var _banner_sub: Label
var _banner_left := 0.0
var _banner_total := 1.0
var _prompt: PanelContainer
var _prompt_label: Label
var _news: PanelContainer
var _news_title: Label
var _news_lines: Label
var _news_left := 0.0
var _news_wait := -1.0
var _hold: PanelContainer
var _hold_label: Label
var _hold_bar: ProgressBar
var _hold_shrine: Shrine = null
var _hold_t := 0.0
var _hold_note_left := 0.0
var _calm := 0.0
var _quiet := 0.0
var _gift_due := false
var _dismissed := false
var _backlog_done := false


func _ready() -> void:
	instance = self
	compass_target = Vector3.INF
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_banner()
	_build_prompt()
	_build_news()
	_build_hold()
	Events.level_changed.connect(_on_level_changed)
	Events.level_entered.connect(_on_level_entered)
	Events.growth_changed.connect(_on_growth_changed)


func _exit_tree() -> void:
	if instance == self:
		instance = null
		compass_target = Vector3.INF
	for pair: Array in [[Events.level_changed, _on_level_changed], [Events.level_entered, _on_level_entered],
			[Events.growth_changed, _on_growth_changed]]:
		if (pair[0] as Signal).is_connected(pair[1]):
			(pair[0] as Signal).disconnect(pair[1])


## Active in a played campaign with a display: not headless, not under the autopilot, not the sandbox.
static func should_be_active(has_autopilot: bool) -> bool:
	return DisplayServer.get_name() != "headless" and not has_autopilot and GameSession.is_campaign()


# --------------------------------------------------------------------------- building

func _build_banner() -> void:
	_banner = Control.new()
	_banner.name = "Banner"
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -420
	_banner.offset_right = 420
	# (between the compass strip and the HUD's notices at 162 px: the HUD keeps its own lines readable)
	_banner.offset_top = 38
	_banner.offset_bottom = 158
	_banner.pivot_offset = Vector2(420, 60)
	add_child(_banner)
	var glow := ChoiceCards.glow(Vector2(840, 120), 0.55)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner.add_child(glow)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(v)
	_banner_label = UiKit.label("", 64, GOLD)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_color_override("font_outline_color", Color(0.22, 0.12, 0.02))
	_banner_label.add_theme_constant_override("outline_size", 10)
	v.add_child(_banner_label)
	_banner_sub = UiKit.label("", 22, UiKit.TEXT)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner_sub.add_theme_constant_override("outline_size", 6)
	v.add_child(_banner_sub)
	_banner.visible = false


func _pill(color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.border_color = GOLD
	b.set_border_width_all(2)
	b.set_corner_radius_all(10)
	b.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", b)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _build_prompt() -> void:
	_prompt = _pill(Color(0.10, 0.08, 0.04, 0.88))
	_prompt.name = "RewardPrompt"
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_prompt.offset_left = -270
	_prompt.offset_right = -16
	_prompt.offset_top = -110
	_prompt.offset_bottom = -66
	add_child(_prompt)
	_prompt_label = UiKit.label("", 17, GOLD)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt.add_child(_prompt_label)
	_prompt.visible = false


func _build_news() -> void:
	_news = _pill(Color(0.07, 0.07, 0.06, 0.93))
	_news.name = "GrowthNews"
	_news.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_news.offset_left = -330
	_news.offset_right = 330
	_news.offset_top = -400
	_news.offset_bottom = -150
	add_child(_news)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	_news.add_child(v)
	_news_title = UiKit.label("", 28, GOLD)
	_news_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_news_title)
	_news_lines = UiKit.label("", 19, UiKit.TEXT)
	_news_lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_news_lines.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_news_lines)
	_news.visible = false


func _build_hold() -> void:
	_hold = _pill(Color(0.08, 0.07, 0.04, 0.9))
	_hold.name = "HoldToGrow"
	_hold.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_hold.offset_left = -190
	_hold.offset_right = 190
	_hold.offset_top = 150
	_hold.offset_bottom = 222
	add_child(_hold)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_hold.add_child(v)
	_hold_label = UiKit.label("", 20, GOLD)
	_hold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_hold_label)
	_hold_bar = UiKit.bar(GOLD, 10)
	_hold_bar.max_value = 1.0
	v.add_child(_hold_bar)
	_hold.visible = false


# --------------------------------------------------------------------------- reading

func banner_text() -> String:
	return _banner_label.text if _banner.visible else ""


func prompt_text() -> String:
	return _prompt_label.text if _prompt.visible else ""


func news_text() -> String:
	return ("%s\n%s" % [_news_title.text, _news_lines.text]) if _news.visible else ""


func hold_progress() -> float:
	return _hold_t / HOLD_S if _hold_shrine != null else 0.0


## The shrine that can grow the giant now ({} when none): GrowGuide.best's.
func best_now() -> Dictionary:
	return _best


func _player_now() -> GiantPlayer:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		_player = get_tree().get_first_node_in_group("player") as GiantPlayer if is_inside_tree() else null
	return _player


func _stack() -> ScreenStack:
	return get_tree().get_first_node_in_group(ScreenStack.GROUP) as ScreenStack if is_inside_tree() else null


func _screen_open() -> bool:
	var s := _stack()
	return s != null and s.any_open()


func _loading() -> bool:
	var m := get_tree().current_scene if is_inside_tree() else null
	return m != null and m.has_method("is_loading") and bool(m.call("is_loading"))


# --------------------------------------------------------------------------- shows

## The big banner: `title` ("LEVEL 7!") and `sub`, for `seconds`.
func show_banner(title: String, sub: String, seconds := BANNER_S) -> void:
	_banner_label.text = title
	_banner_sub.text = sub
	_banner_sub.visible = sub != ""
	_banner_left = seconds
	_banner_total = seconds
	_banner.visible = true
	_banner.modulate.a = 0.0
	_banner.scale = Vector2.ONE * 0.7


func show_news(old_stage: int, new_stage: int) -> void:
	var p := _player_now()
	var lines := GrowGuide.card_lines(old_stage, new_stage, p)   # LATE1: what got better, with the numbers
	var pname := str(p.profile.get("display_name", "")) if p != null else ""
	_news_title.text = ("You grew! You are a %s now." % pname.get_slice(" (", 0)) if pname != "" else "You grew!"
	_news_lines.text = "\n".join(lines) if not lines.is_empty() else "Everything is smaller now."
	_news_left = NEWS_S
	_news.visible = true
	_news.modulate.a = 1.0


func _on_level_changed(_tick: int, old_level: int, new_level: int) -> void:
	if not active or new_level <= old_level:
		return
	_dismissed = false
	var p := _player_now()
	if LevelCards.automatic() and p != null and p.progression != null:
		LevelCards.auto_take.call_deferred(p.progression)
		show_banner("LEVEL %d!" % new_level, "You got stronger")
	else:
		show_banner("LEVEL %d!" % new_level, "Choose your reward")


func _on_level_entered(_tick: int, _level_id: String, reason: String) -> void:
	# a New Game; or a save from before the gods' gift (Continue): the choice comes on entering
	if active and reason in ["new_game", "continue"] and GodWeapons.gift_pending():
		_gift_due = true


func _on_growth_changed(_tick: int, entity_id: String, old_stage: int, new_stage: int) -> void:
	var p := _player_now()
	if not active or p == null or entity_id != p.entity.entity_id or new_stage <= old_stage:
		return
	_news_wait = NEWS_DELAY_S
	_news_from = old_stage
	_news_to = new_stage
	_best = {}
	_set_target({})


var _news_from := 0
var _news_to := 0


# --------------------------------------------------------------------------- the frame

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	_step_banner(delta)
	_step_news(delta)
	if not active:
		_prompt.visible = false
		return
	var p := _player_now()
	if p == null or p.progression == null or _loading():
		_prompt.visible = false
		return
	var open := _screen_open()
	var fighting := p.entity.combatant.pools.in_combat() or not p.entity.is_alive()
	_calm = 0.0 if fighting or open else _calm + delta
	_quiet = 0.0 if open else _quiet + delta
	_step_hold(delta, p)
	# the gods' gift first
	if _gift_due and not GodWeapons.gift_pending():
		_gift_due = false
	if _gift_due and _quiet >= GIFT_QUIET_S and p.entity.is_alive():
		_gift_due = false
		_open("gift", p)
		return
	# a save from before the cards: the choices past MAX_WAITING are taken for the giant
	var prog: PlayerProgression = p.progression
	if not _backlog_done:
		_backlog_done = true
		var waiting := LevelCards.pending(prog)
		if LevelCards.automatic():
			LevelCards.auto_take(prog)
		elif waiting > MAX_WAITING:
			LevelCards.auto_take(prog, waiting - MAX_WAITING)
	var pending := LevelCards.pending(prog) if not LevelCards.automatic() else 0
	if LevelCards.automatic() and LevelCards.pending(prog) > 0 and not fighting:
		LevelCards.auto_take(prog)
	_prompt.visible = pending > 0 and not open and (fighting or _dismissed)
	_prompt_label.text = "Choose your reward" if fighting else "Choose your reward: Giant screen (%s)" \
		% InputBindings.describe_action("inventory", InputBindings.last_device_is_pad())
	if pending > 0 and not _dismissed and _calm >= CALM_S and not _gift_due and not GodWeapons.gift_pending() \
			and _banner_left <= _banner_total * 0.45:
		var s := _open("level_up", p)
		if s != null:
			s.closed.connect(func(r: Dictionary) -> void:
				if bool(r.get("cancelled", false)):
					_dismissed = true)
		return
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL_S
		_poll_growth(p)


func _open(screen: String, p: GiantPlayer) -> UiScreen:
	var s := _stack()
	if s == null or s.any_open():
		return null
	return s.open(screen, {"player": p})


func _step_banner(delta: float) -> void:
	if not _banner.visible:
		return
	_banner_left -= delta
	if _screen_open():   # a screen over it (the reward cards say it again): the banner is done
		_banner_left = 0.0
	var t := _banner_total - _banner_left
	_banner.modulate.a = clampf(minf(t / 0.25, _banner_left / 0.6), 0.0, 1.0)
	var k := clampf(t / 0.3, 0.0, 1.0)
	_banner.scale = Vector2.ONE * lerpf(0.7, 1.0, 1.0 - pow(1.0 - k, 3.0))
	if _banner_left <= 0.0:
		_banner.visible = false


func _step_news(delta: float) -> void:
	if _news_wait >= 0.0 and not _screen_open():
		_news_wait -= delta
		if _news_wait < 0.0:
			show_news(_news_from, _news_to)
	if not _news.visible:
		return
	_news_left -= delta
	_news.modulate.a = clampf(_news_left / 0.6, 0.0, 1.0)
	if _news_left <= 0.0:
		_news.visible = false


# --------------------------------------------------------------------------- growth

func _poll_growth(p: GiantPlayer) -> void:
	var idx := Quests.level_index()
	var best := GrowGuide.best(p, idx, HudWidget.level_offset(self)) if GrowGuide.guide_on() else {}
	var was := str(_best.get("world_id", "")) + str(_best.get("target", ""))
	var now := str(best.get("world_id", "")) + str(best.get("target", ""))
	_best = best
	_set_target(best)
	if now != "" and was == "" and _hold_shrine == null:
		show_banner("You can GROW!", "Go to %s" % TextUtil.with_the(str(best.name)), GROW_BANNER_S)


func _set_target(best: Dictionary) -> void:
	compass_target = best.get("position", Vector3.INF) if not best.is_empty() else Vector3.INF
	var lit := str(best.get("world_id", ""))
	if lit == _lit_shrine or not is_inside_tree():
		return
	_lit_shrine = lit
	for n in get_tree().get_nodes_in_group(Shrine.GROUP):
		var s := n as Shrine
		if s != null:
			s.set_grow_light(s.world_id == lit and lit != "")


## A shrine asks before opening its screen: true when the giant can grow there (the hold starts instead).
static func wants_hold(shrine: Shrine, p: GiantPlayer) -> bool:
	if instance == null or not instance.active or shrine == null or p == null:
		return false
	return bool(GrowGuide.can_grow_at(shrine.record(), p).ok)


## The interact key went down at `shrine`: holding it HOLD_S grows the giant; letting go sooner opens the shrine.
func begin_hold(shrine: Shrine) -> void:
	_hold_shrine = shrine
	_hold_t = 0.0
	_hold_note_left = 0.0
	_hold.visible = true
	_hold_label.text = "Hold %s to grow" % InputBindings.describe_action("interact", InputBindings.last_device_is_pad())
	_hold_label.add_theme_color_override("font_color", GOLD)
	_hold_bar.value = 0.0


func _step_hold(delta: float, p: GiantPlayer) -> void:
	if _hold_note_left > 0.0:
		_hold_note_left -= delta
		if _hold_note_left <= 0.0:
			_hold.visible = false
	if _hold_shrine == null:
		return
	if not is_instance_valid(_hold_shrine) or _screen_open():
		_hold_shrine = null
		_hold.visible = false
		return
	if InputMap.has_action("interact") and Input.is_action_pressed("interact"):
		_hold_t += delta
		_hold_bar.value = clampf(_hold_t / HOLD_S, 0.0, 1.0)
		if _hold_t >= HOLD_S:
			var s := _hold_shrine
			_hold_shrine = null
			_grow_at(s, p)
		return
	# let go early: the shrine's own screen (Rest, Grow, Look)
	var s2 := _hold_shrine
	_hold_shrine = null
	_hold.visible = false
	s2.open_menu(p)


## Grows the giant at `shrine` now, or says in one plain line what stands in the way.
func _grow_at(shrine: Shrine, p: GiantPlayer) -> Dictionary:
	var target := p.growth_stage + 1
	var check := shrine.can_grow(p, target)
	if not bool(check.ok):
		_hold_label.text = GrowGuide.blocker_line(check)
		_hold_label.add_theme_color_override("font_color", UiKit.WARN)
		_hold_note_left = 2.5
		Events.growth_blocked.emit(Sim.tick, p.entity.entity_id, str(check.reason), _hold_label.text)
		return check
	_hold.visible = false
	return shrine.grow(p, target)
