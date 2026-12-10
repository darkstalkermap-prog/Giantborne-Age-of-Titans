class_name HudQuickToggles
extends HudWidget
## BUG2 (the owner: "I want the option of putting permanent toggles to the right of my bar or going up the right side
## for throws, walking over people, and eating"): three always-shown switches for what the giant does on his own.
##
##   THROW    light / heavy while holding throws what he holds (Settings "throws"; PlayerGrab.throws_on). Off, it
##            stays in his hand (the interact key puts it down).
##   TRAMPLE  walking over people: on, his feet squash townsfolk as anyone else; off (the default, HUNT1's "Gentle
##            with townsfolk" on), they step aside from under his feet (CrushRules.GENTLE_SETTING, inverted).
##   EAT      eating on / off (Settings "giant_diet": off, or back to the diet chosen before - "giant_diet_kept" -
##            so the choice of sheep and food or people is kept).
##
## Each is a tile of HudKit rectangles: a picture drawn in square pixels, its name under it, its key in the corner,
## and ON / OFF in the other. On: a bright picture on a green-edged tile. Off: the picture greyed, crossed out in red,
## the tile dimmed. A click or a tap on a tile switches it (the mouse is free: the pointer lock is off, a phone's
## touch); so does its key (Z, X, N by default: InputBindings toggle_*). Every switch is the setting itself, saved
## with the settings, so the Settings page's rows say the same and a change there shows here at once.
##
## Settings "Quick toggles" (SETTING): "bar" - a row right of the hotbar (the default), "side" - a column up the
## right edge from the bottom corner, "off" - hidden (the keys still work). Both places are clear of the hotbar, the
## quest tracker, the mini-map, the messages and the tips at 1280 x 720 and every wider or taller screen (a phone's
## screen is one of those: the canvas keeps at least 1280 x 720), and above the frame-rate readout's bottom 29 px.

const SETTING := "quick_toggles"
const LAYOUTS := ["bar", "side", "off"]
const LAYOUT_NAMES := {"bar": "Next to the bar", "side": "Right side", "off": "Off"}
const DIET_KEPT := "giant_diet_kept"
const IDS := ["throws", "trample", "eat"]
const ACTIONS := {"throws": "toggle_throws", "trample": "toggle_trample", "eat": "toggle_eating"}
const NAMES := {"throws": "THROW", "trample": "TRAMPLE", "eat": "EAT"}
const TIPS := {
	"throws": "Throw: what you hold flies when you attack.\nOff: you keep holding it.",
	"trample": "Trample: walk over people and squash them.\nOff: townsfolk jump out of your way.",
	"eat": "Eat: your giant eats (%s).\nOff: he never eats.",
}
const SAID := {"throws": "Throwing", "trample": "Trampling townsfolk", "eat": "Eating"}
## A tile, the gap between tiles, and where the row and the column sit.
const TILE := Vector2(60.0, 64.0)
const GAP := 6.0
## The row starts this far right of the hotbar's right end (its layout region grows 10 px past it).
const BAR_GAP := 16.0
## Above the screen's bottom edge (the frame-rate readout takes the bottom 29 px of the right corner).
const BOTTOM := 32.0
const SIDE_RIGHT := 16.0
const ON := Color(0.55, 0.9, 0.55)
const OFF := Color(0.95, 0.35, 0.30)
## The pictures: 12 x 12 cells of PIXEL px ('#' the main colour, 'o' the second, ':' a faint trail, '.' none).
const PIXEL := 3.0
const ICONS := {
	"throws": [
		"..........##",
		".........###",
		"........####",
		".........##.",
		"......:.....",
		".....:......",
		"....:.......",
		"...:........",
		".oo.........",
		"oooo........",
		"oooo........",
		".oo.........",
	],
	"trample": [
		".o.o.o.o....",
		"#########...",
		"##########..",
		"##########..",
		".#########..",
		"..########..",
		"...######...",
		"............",
		"..o.....o...",
		".ooo...ooo..",
		"..o.....o...",
		".o.o...o.o..",
	],
	"eat": [
		"...######...",
		"..########..",
		".##########.",
		".##########.",
		".##########.",
		"..########..",
		"...######...",
		".....oo.....",
		".....oo.....",
		"....o..o....",
		"...oo..oo...",
		"............",
	],
}
const ICON_COLORS := {
	"throws": [Color(0.72, 0.70, 0.66), Color(0.93, 0.76, 0.60)],
	"trample": [Color(0.93, 0.76, 0.60), Color(0.95, 0.85, 0.55)],
	"eat": [Color(0.78, 0.42, 0.24), Color(0.96, 0.93, 0.85)],
}

var _panel: Control
var _tiles := {}          # id -> Tile
var _layout := ""


## One switch: its rectangles and picture drawn here, its three words by its text layer (a child on the small text's
## z layer: the HUD's batching rules).
class Tile:
	extends Control

	var id := ""
	var on := true
	var key_text := ""
	var state_text := ""
	var text_layer: TileText
	var owner_widget: HudQuickToggles

	func _gui_input(event: InputEvent) -> void:
		var b := event as InputEventMouseButton
		if b != null and b.pressed and b.button_index == MOUSE_BUTTON_LEFT:
			owner_widget.toggle(id)
			accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(UiKit.BG, 0.82) if on else Color(UiKit.BG, 0.55))
		var edge := Color(ON, 0.95) if on else Color(1, 1, 1, 0.12)
		var w := 2.0 if on else 1.0
		draw_rect(Rect2(0, 0, size.x, w), edge)
		draw_rect(Rect2(0, size.y - w, size.x, w), edge)
		draw_rect(Rect2(0, w, w, size.y - 2.0 * w), edge)
		draw_rect(Rect2(size.x - w, w, w, size.y - 2.0 * w), edge)
		var rows: Array = ICONS.get(id, [])
		var colors: Array = ICON_COLORS.get(id, [Color.WHITE, Color.WHITE])
		var origin := Vector2((size.x - 12.0 * PIXEL) * 0.5, 13.0)
		for y in rows.size():
			var row := str(rows[y])
			for x in row.length():
				var ch := row[x]
				if ch == ".":
					continue
				var c: Color = colors[0] if ch == "#" else (colors[1] if ch == "o" else Color(1, 1, 1, 0.55))
				if not on:
					var g := c.get_luminance() * 0.8
					c = Color(g, g, g, c.a * 0.6)
				draw_rect(Rect2(origin + Vector2(x, y) * PIXEL, Vector2(PIXEL, PIXEL)), c)
		if not on:
			# a red line across the picture, corner to corner, in square pixels
			for i in 12:
				draw_rect(Rect2(origin + Vector2(i, i) * PIXEL - Vector2(1, 1), Vector2(PIXEL + 2.0, PIXEL + 2.0)), OFF)


## A tile's words: its key (top left), ON / OFF (top right), its name (under the picture).
class TileText:
	extends Control

	var tile: Tile

	func _draw() -> void:
		var w := tile.size.x
		HudKit.draw_text(self, Vector2(4, 13), tile.key_text, HudKit.SMALL, UiKit.MUTED)
		var font := get_theme_default_font()
		var sw := font.get_string_size(tile.state_text, HORIZONTAL_ALIGNMENT_LEFT, -1, HudKit.SMALL).x
		HudKit.draw_text(self, Vector2(w - 4.0 - sw, 13), tile.state_text, HudKit.SMALL, ON if tile.on else OFF)
		HudKit.draw_text(self, Vector2(w * 0.5, tile.size.y - 5.0), str(NAMES.get(tile.id, "")), HudKit.SMALL,
			UiKit.TEXT if tile.on else UiKit.MUTED, true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = Control.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	for id: String in IDS:
		var t := Tile.new()
		t.name = str(NAMES[id]).capitalize()
		t.id = id
		t.owner_widget = self
		t.size = TILE
		t.custom_minimum_size = TILE
		t.mouse_filter = Control.MOUSE_FILTER_STOP
		t.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		t.add_to_group(TILE_GROUP)
		HudKit.set_z(t, HudKit.Z_BACK)
		t.text_layer = TileText.new()
		t.text_layer.tile = t
		t.text_layer.size = TILE
		t.text_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		HudKit.set_z(t.text_layer, HudKit.text_z(HudKit.SMALL))
		t.add_child(t.text_layer)
		_panel.add_child(t)
		_tiles[id] = t
	Settings.changed.connect(_on_settings_changed)
	_relayout()
	refresh()


const TILE_GROUP := "quick_toggle_tiles"


## True while a shown quick toggle is under `event`'s pointer: Main leaves that click to the tile instead of taking
## the mouse back (a click on the game view with the mouse free only takes the mouse).
static func claims(event: InputEvent, tree: SceneTree) -> bool:
	var b := event as InputEventMouseButton
	if b == null or tree == null:
		return false
	for n in tree.get_nodes_in_group(TILE_GROUP):
		var t := n as Control
		if t != null and t.is_visible_in_tree() and t.get_global_rect().has_point(b.position):
			return true
	return false


# --------------------------------------------------------------------------- the switches

## True when switch `id` is on.
static func is_on(id: String) -> bool:
	match id:
		"throws":
			return PlayerGrab.throws_on()
		"trample":
			return not CrushRules.gentle_on()
		"eat":
			return NaturalAbilities.diet() != NaturalAbilities.DIET_OFF
	return false


## Switches `id` on or off (the setting itself, saved), and the HUD says which. Returns the new state.
static func set_on(id: String, on: bool, say := true) -> bool:
	match id:
		"throws":
			Settings.set_value(PlayerGrab.THROWS_SETTING, on)
		"trample":
			Settings.set_value(CrushRules.GENTLE_SETTING, not on)
		"eat":
			var kept := str(Settings.get_value(DIET_KEPT))
			if not kept in [NaturalAbilities.DIET_FOOD, NaturalAbilities.DIET_PEOPLE]:
				kept = NaturalAbilities.DIET_FOOD
			Settings.set_value(NaturalAbilities.DIET_SETTING, kept if on else NaturalAbilities.DIET_OFF)
		_:
			return false
	if say:
		Events.hud_message.emit("%s: %s" % [SAID[id], "ON" if on else "OFF"], "info")
	return is_on(id)


func toggle(id: String) -> bool:
	var now := set_on(id, not is_on(id))
	refresh()
	return now


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	for id: String in IDS:
		var action := str(ACTIONS[id])
		if InputMap.has_action(action) and event.is_action_pressed(action):
			toggle(id)
			get_viewport().set_input_as_handled()
			return


func _on_settings_changed(key: String) -> void:
	if key == SETTING:
		_relayout()
	if key in [SETTING, PlayerGrab.THROWS_SETTING, CrushRules.GENTLE_SETTING, NaturalAbilities.DIET_SETTING, "bindings"]:
		refresh()


## The layout in effect: "bar", "side" or "off".
static func layout() -> String:
	var v := str(Settings.get_value(SETTING))
	return v if v in LAYOUTS else "bar"


## Each tile's look from its setting (and its key's name).
func refresh() -> void:
	for id: String in IDS:
		var t: Tile = _tiles[id]
		var on := is_on(id)
		t.on = on
		t.state_text = "ON" if on else "OFF"
		var key := InputBindings.describe_action(str(ACTIONS[id]), false)
		t.key_text = key if key != "-" else ""
		var tip := str(TIPS[id])
		if id == "eat":
			tip = tip % str(NaturalAbilities.DIET_NAMES.get(str(Settings.get_value(DIET_KEPT)), "sheep and food")).to_lower()
		t.tooltip_text = tip + ("\nKey: %s" % t.key_text if t.key_text != "" else "")
		t.text_layer.queue_redraw()
		t.queue_redraw()


# --------------------------------------------------------------------------- where it sits

## The hotbar's right end, from the screen's centre (Hud's hotbar offsets).
func _bar_right() -> float:
	var bar: Control = hud.get("_hotbar") if hud != null else null
	return bar.offset_right if bar != null else 422.0


func _relayout() -> void:
	_layout = layout()
	_panel.visible = _layout != "off"
	var n := float(IDS.size())
	if _layout == "side":
		var tall := n * TILE.y + (n - 1.0) * GAP
		_panel.anchor_left = 1.0
		_panel.anchor_right = 1.0
		_panel.anchor_top = 1.0
		_panel.anchor_bottom = 1.0
		_panel.offset_left = -SIDE_RIGHT - TILE.x
		_panel.offset_right = -SIDE_RIGHT
		_panel.offset_top = -BOTTOM - tall
		_panel.offset_bottom = -BOTTOM
		for i in IDS.size():
			(_tiles[IDS[i]] as Tile).position = Vector2(0.0, float(i) * (TILE.y + GAP))
	else:
		var wide := n * TILE.x + (n - 1.0) * GAP
		_panel.anchor_left = 0.5
		_panel.anchor_right = 0.5
		_panel.anchor_top = 1.0
		_panel.anchor_bottom = 1.0
		_panel.offset_left = _bar_right() + BAR_GAP
		_panel.offset_right = _panel.offset_left + wide
		_panel.offset_top = -BOTTOM - TILE.y
		_panel.offset_bottom = -BOTTOM
		for i in IDS.size():
			(_tiles[IDS[i]] as Tile).position = Vector2(float(i) * (TILE.x + GAP), 0.0)


func layout_controls() -> Dictionary:
	return {"quick_toggles": _panel} if _panel != null and _layout != "off" else {}


## Tests and stills: {id: {"on", "state", "key", "rect" (on screen now)}}.
func tile_states() -> Dictionary:
	var out := {}
	for id: String in IDS:
		var t: Tile = _tiles[id]
		out[id] = {"on": t.on, "state": t.state_text, "key": t.key_text, "rect": t.get_global_rect(),
			"shown": t.is_visible_in_tree(), "tooltip": t.tooltip_text}
	return out


func tile(id: String) -> Control:
	return _tiles.get(id)
