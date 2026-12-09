extends HudWidget
## HUNT1 (docs/systems/HUNT1.md; finding 15): a small "+1 Iron" pop for every material the giant picks up or is given
## (Events.loot_awarded: a kill's loot, a cache, a pickup, a titan's remains) - the item's icon and "+N <short name>",
## just right of and below the crosshair, rising a little and fading over LIFE_S; at most MAX_POPS at once (the newest
## pushes the oldest out). It replaces the big centre message the HUD used to write for loot. An overlay: it reports
## no layout region (it lives LIFE_S). Read API: lines().

const LIFE_S := 1.8
const RISE_PX := 26.0
const MAX_POPS := 4
const ROW_H := 26.0
const OFFSET := Vector2(70, 34)
const ICON := 22.0
const MAX_FRAME_S := 0.1

var _pops: Array = []   ## [{"node": HBoxContainer, "age": s}], oldest first


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Events.loot_awarded.connect(_on_loot)


## "+1 Iron" for `count` of `item_id`: the display name without a leading "The".
static func pop_text(item_id: String, count: int) -> String:
	var rec := GameData.get_record(item_id)
	var name := str(rec.get("display_name", item_id)).trim_prefix("The ")
	return "+%d %s" % [count, name]


func _on_loot(_tick: int, _world_id: String, item_id: String, count: int, _who: String) -> void:
	pop(item_id, count)


## Adds a pop for `count` of `item_id` now.
func pop(item_id: String, count: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := ItemIcon.of(item_id)
	ic.custom_minimum_size = Vector2(ICON, ICON)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var l := HudKit.label(pop_text(item_id, count), HudKit.TEXT, UiKit.GOOD)
	row.add_child(l)
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.anchor_top = 0.5
	row.anchor_bottom = 0.5
	add_child(row)
	_pops.append({"node": row, "age": 0.0})
	while _pops.size() > MAX_POPS:
		var old: Dictionary = _pops.pop_front()
		(old.node as Node).queue_free()
	_layout()


func _process(delta: float) -> void:
	if _pops.is_empty():
		return
	var dt := minf(delta, MAX_FRAME_S)
	for p: Dictionary in _pops.duplicate():
		p.age = float(p.age) + dt
		if float(p.age) >= LIFE_S:
			(p.node as Node).queue_free()
			_pops.erase(p)
	_layout()


func _layout() -> void:
	var n := _pops.size()
	for i in n:
		var p: Dictionary = _pops[i]
		var row := p.node as Control
		var k := float(p.age) / LIFE_S
		var y := OFFSET.y + float(n - 1 - i) * -ROW_H - RISE_PX * k
		row.offset_left = OFFSET.x
		row.offset_right = OFFSET.x + 260.0
		row.offset_top = y
		row.offset_bottom = y + ROW_H
		row.modulate.a = 1.0 if k < 0.6 else clampf((1.0 - k) / 0.4, 0.0, 1.0)


## The texts shown now, oldest first.
func lines() -> PackedStringArray:
	var out := PackedStringArray()
	for p: Dictionary in _pops:
		var row := p.node as Node
		for c in row.get_children():
			if c is Label:
				out.append((c as Label).text)
	return out
