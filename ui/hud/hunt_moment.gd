extends HudWidget
## HUNT1 (docs/systems/HUNT1.md): the victory moment after a titan falls. On Events.boss_defeated for a signature
## titan (ExpansionState.titan_for) a banner across the upper middle of the screen - "STONEBACK SLAIN" and under it
## "3 of 10 titans slain - his trophy is yours" - for BANNER_S, then the trophy wall (ScreenStack's "trophy" screen:
## the new portrait fills in, "Equip now?") once no other screen is open (waiting at most WAIT_S; a finale or a
## cutscene that takes the screen first wins, and the wall stays in the Titans tab). The wall opens only where
## cutscenes play (GameSession.cutscenes_on: never in a tool run, headless or with --no-cutscenes), so the bots and
## the soak never meet a pausing screen; the banner shows everywhere. An overlay: it reports no layout region.
## Read API: visible_text(), pending_titan().

const BANNER_S := 3.2
const FADE_S := 0.6
const WAIT_S := 12.0
const MAX_FRAME_S := 0.1
const TOP := 0.24
const GOLD := Color(1.0, 0.84, 0.42)

## Opens the wall after the banner (tests turn it on in a headless run).
var opens_wall := true
var _band: ColorRect
var _title: Label
var _sub: Label
var _left := 0.0
var _titan := ""
var _wait := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	opens_wall = GameSession.cutscenes_on and not GameSession.cinematic_only
	_band = HudKit.rect(Color(0.03, 0.03, 0.04, 0.66))
	_band.anchor_left = 0.0
	_band.anchor_right = 1.0
	_band.anchor_top = TOP
	_band.anchor_bottom = TOP
	_band.offset_top = -6
	_band.offset_bottom = 70
	_band.visible = false
	add_child(_band)
	_title = HudKit.label("", HudKit.TITLE, GOLD)
	HudKit.set_font_size(_title, 40)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_title.offset_top = 0
	_title.offset_bottom = 46
	_band.add_child(_title)
	_sub = HudKit.label("", HudKit.BIG, UiKit.TEXT)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_sub.offset_top = 46
	_sub.offset_bottom = 70
	_band.add_child(_sub)
	Events.boss_defeated.connect(_on_boss_defeated)


## The banner's two lines for titan `id`: ["STONEBACK SLAIN", "3 of 10 titans slain - his trophy is yours"].
static func banner_lines(id: String, flags: Dictionary) -> PackedStringArray:
	var t := CraftGuide.titan(id)
	var name := str(t.get("display_name", "A titan")).to_upper()
	var sub := TitanHunt.count_text(flags)
	if not TitanTrophy.of(id).is_empty():
		sub += "  -  his trophy is yours"
	return PackedStringArray(["%s SLAIN" % name, sub])


func _on_boss_defeated(_tick: int, boss_id: String) -> void:
	var id := ExpansionState.titan_for(boss_id)
	if id == "":
		return
	show_titan(id)


## Shows the moment for titan `id` now (also what boss_defeated does).
func show_titan(id: String) -> void:
	var lines := banner_lines(id, WorldState.flags)
	_title.text = lines[0]
	_sub.text = lines[1]
	_titan = id
	_wait = WAIT_S
	_left = BANNER_S + FADE_S
	_band.modulate.a = 1.0
	_band.visible = true


func _process(delta: float) -> void:
	var dt := minf(delta, MAX_FRAME_S)
	if _left > 0.0:
		_left = HudWidget.fade_step(_band, _left, dt, FADE_S, MAX_FRAME_S)
		return
	if _titan == "":
		return
	if not opens_wall:
		_titan = ""
		return
	_wait -= dt
	var stack := get_tree().get_first_node_in_group(ScreenStack.GROUP) as ScreenStack if is_inside_tree() else null
	if stack != null and stack.top() == null:
		Events.ui_screen_requested.emit("trophy", {"titan": _titan, "player": player()})
		_titan = ""
	elif _wait <= 0.0:
		_titan = ""


## The titan whose wall is still to open ("" when none).
func pending_titan() -> String:
	return _titan


func visible_text() -> String:
	return "%s\n%s" % [_title.text, _sub.text] if _band.visible else ""
