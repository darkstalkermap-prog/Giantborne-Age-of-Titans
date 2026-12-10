class_name StatsPanel
extends PanelContainer
## H1: the player screen's side panel - always shown, whichever tab is open: the giant's level and XP, stage and
## height, health, stamina, essence and fury, the six attributes and the points to spend, his armour, poise, weight
## and stamina recovery, the weapon in hand and its damage. A tab shows what a change would do with show_delta()
## (hovering or holding a piece, a weapon, planned attribute points): each number that would change gets its
## difference beside it, green when it is better and red when worse, under a line naming the change; clear_delta()
## puts it back. Numbers come from the game's own rules (snapshot(): the pools, Progression, Armour.stats).

const W := 262
const GOLD := Color(1.0, 0.86, 0.45)
## [key, label, format, higher is better] of the rows that can show a difference.
const ROWS := [
	["health_max", "Health", "%d", true], ["stamina_max", "Stamina", "%d", true],
	["essence_max", "Essence", "%d", true], ["fury_max", "Fury", "%d", true],
	["armour", "Armour", "%d", true], ["less_pct", "Blows lighter", "%d%%", true], ["poise", "Poise", "+%d", true],
	["weight", "Weight", "%.1f", false], ["stamina_regen", "Stamina recovery", "x%.2f", true],
	["damage", "Weapon damage", "x%.2f", true],
]

var player: GiantPlayer
var _v: VBoxContainer
var _level: Label
var _xp: ProgressBar
var _xp_text: Label
var _stage: Label
var _bars: Dictionary = {}       ## pool -> [ProgressBar, Label]
var _attr: Dictionary = {}       ## attribute -> [value Label, delta Label]
var _rows: Dictionary = {}       ## ROWS key -> [value Label, delta Label]
var _points: Label
var _weapon: Label
var _sets: Label
var _delta_title: Label
var _delta: Dictionary = {}
var _now: Dictionary = {}


func setup(p: GiantPlayer) -> void:
	player = p


func _ready() -> void:
	name = "Stats"
	custom_minimum_size = Vector2(W, 0)
	add_theme_stylebox_override("panel", UiKit.box(Color(0.10, 0.11, 0.14, 0.96), 6))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (a scroll, so a long list of set bonuses never pushes the frame past the window)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(scroll)
	_v = VBoxContainer.new()
	_v.add_theme_constant_override("separation", 1)   # (C5: tight enough that the set bonuses fit at 1280 x 720)
	_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_v)
	var head := HBoxContainer.new()   # (C5: the level and its XP on one line)
	_v.add_child(head)
	_level = UiKit.label("", 18, GOLD)
	_level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_level)
	_xp_text = UiKit.label("", 12, UiKit.MUTED)
	_xp_text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	head.add_child(_xp_text)
	_xp = UiKit.bar(Color(0.95, 0.78, 0.30), 6)
	_v.add_child(_xp)
	_stage = UiKit.label("", 13)
	_stage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_v.add_child(_stage)
	# the change shown (a hovered piece, planned points): named here, its differences beside each number below
	_delta_title = UiKit.label("", 13, Color(0.55, 0.95, 0.55))
	_delta_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_delta_title.add_theme_stylebox_override("normal", UiKit.box(Color(0.12, 0.20, 0.13, 0.9), 4, false))
	_delta_title.visible = false
	_v.add_child(_delta_title)
	_gap(2)
	for spec: Array in [["health", "Health", UiKit.HEALTH], ["stamina", "Stamina", UiKit.STAMINA],
			["essence", "Essence", UiKit.ESSENCE], ["fury", "Fury", UiKit.FURY]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var cap := UiKit.label(str(spec[1]), 12, UiKit.MUTED)
		cap.custom_minimum_size = Vector2(58, 0)
		row.add_child(cap)
		var b := UiKit.bar(spec[2], 10)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		var t := UiKit.label("", 12)
		t.custom_minimum_size = Vector2(70, 0)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(t)
		var d := UiKit.label("", 12)
		d.custom_minimum_size = Vector2(0, 0)
		row.add_child(d)
		_v.add_child(row)
		_bars[spec[0]] = [b, t, d]
	_gap(2)
	_v.add_child(UiKit.label("Attributes", 15, GOLD))
	for key: String in Progression.ATTRIBUTE_KEYS:
		_attr[key] = _row(Progression.attribute_name(key))
	_points = UiKit.label("", 13, UiKit.WARN)
	_points.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_v.add_child(_points)
	_gap(2)
	_v.add_child(UiKit.label("Defence", 15, GOLD))
	for r: Array in ROWS:
		if str(r[0]) in ["armour", "poise", "weight", "stamina_regen"]:
			_rows[r[0]] = _row(str(r[1]))
	_gap(2)
	_v.add_child(UiKit.label("Weapon", 15, GOLD))
	_weapon = UiKit.label("", 13)
	_weapon.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_v.add_child(_weapon)
	_rows["damage"] = _row("Damage")
	_gap(2)
	# the set bonuses worn and the next to come (B1's Worn lines, without the totals the rows above show)
	_sets = UiKit.label("", 12, UiKit.MUTED)
	_sets.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sets.mouse_filter = Control.MOUSE_FILTER_PASS   # (its tooltip holds them all)
	_v.add_child(_sets)
	refresh()


## GROW1: the detail rows (poise, weight, stamina recovery) show only on the advanced pages (PlayerScreen sets it);
## the bag and the moves show the plain numbers.
const DETAIL_ROWS := ["poise", "weight", "stamina_regen"]


func set_detailed(on: bool) -> void:
	for k: String in DETAIL_ROWS:
		if _rows.has(k):
			((_rows[k][0] as Label).get_parent() as Control).visible = on


func _gap(px: int) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_v.add_child(c)


func _row(label: String) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var cap := UiKit.label(label, 13, UiKit.MUTED)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cap)
	var val := UiKit.label("", 13)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)
	var d := UiKit.label("", 13)
	d.custom_minimum_size = Vector2(46, 0)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(d)
	_v.add_child(row)
	return [val, d]


## Re-reads the giant (after anything changed) and keeps a difference shown, recomputed.
func refresh() -> void:
	if _level == null:
		return
	_now = snapshot(player)
	if _now.is_empty():
		_level.text = "No giant in play"
		return
	_level.text = "Level %d" % int(_now.level)
	_xp.value = 1.0 if bool(_now.at_cap) else float(_now.xp_into) / maxf(1.0, float(_now.xp_need))
	_xp_text.text = "The highest level" if bool(_now.at_cap) else "%d / %d XP" % [int(_now.xp_into),
		int(_now.xp_need)]
	_stage.text = "%s  ·  %d ft (%.1f m)" % [str(_now.stage_name), int(_now.height_ft),   # FIX1: no stage number
		float(_now.height_m)]
	for pool: String in _bars:
		var b: Array = _bars[pool]
		var cur := float(_now.get(pool, 0.0))
		var mx := float(_now.get(pool + "_max", 1.0))
		(b[0] as ProgressBar).value = cur / maxf(1.0, mx)
		(b[1] as Label).text = "%d / %d" % [roundi(cur), roundi(mx)]
	for key: String in _attr:
		(_attr[key][0] as Label).text = str(int((_now.attrs as Dictionary).get(key, 10)))
	# GROW1: no points to keep track of - the level-up rewards still to choose (LevelCards), if any
	var pts := int(_now.get("rewards", 0))
	_points.text = ("%d reward%s to choose (top right)" % [pts, "" if pts == 1 else "s"]) if pts > 0 else ""
	_points.visible = _points.text != ""
	for r: Array in ROWS:
		if _rows.has(r[0]):
			(_rows[r[0]][0] as Label).text = str(r[2]) % _now.get(r[0], 0)
	(_rows["armour"][0] as Label).text = "%d  (%d%% lighter)" % [int(_now.armour), int(_now.less_pct)]
	_weapon.text = str(_now.weapon_name) + (" (too small for you now)" if bool(_now.too_small) else "")
	_weapon.add_theme_color_override("font_color", UiKit.WARN if bool(_now.too_small) else UiKit.TEXT)
	_sets.text = sets_text(player)
	_sets.tooltip_text = _sets.text
	_sets.visible = _sets.text != ""
	_show_delta()


## Shows what `after` (a snapshot with something changed: snapshot()'s keys) would change, under `title`.
func show_delta(after: Dictionary, title: String) -> void:
	_delta = after.duplicate()
	_delta["_title"] = title
	_show_delta()


func clear_delta() -> void:
	_delta = {}
	_show_delta()


## The difference shown now ({} when none): key -> after - now (tests).
func delta_values() -> Dictionary:
	var out := {}
	if _delta.is_empty():
		return out
	for r: Array in ROWS:
		var k := str(r[0])
		if _delta.has(k) and not is_equal_approx(float(_delta[k]), float(_now.get(k, 0.0))):
			out[k] = float(_delta[k]) - float(_now.get(k, 0.0))
	var a: Dictionary = _delta.get("attrs", {})
	for key: String in a:
		if int(a[key]) != int((_now.attrs as Dictionary).get(key, 0)):
			out[key] = int(a[key]) - int((_now.attrs as Dictionary).get(key, 0))
	return out


func delta_title() -> String:
	return _delta_title.text if _delta_title != null else ""


func _show_delta() -> void:
	if _delta_title == null:
		return
	var d := delta_values()
	_delta_title.text = str(_delta.get("_title", "")) if not _delta.is_empty() else ""
	_delta_title.visible = _delta_title.text != ""
	for r: Array in ROWS:
		var k := str(r[0])
		var lab: Label = null
		if _rows.has(k):
			lab = _rows[k][1]
		elif _bars.has(k.trim_suffix("_max")):
			lab = _bars[k.trim_suffix("_max")][2]
		if lab == null:
			continue
		_set_delta(lab, float(d.get(k, 0.0)), str(r[2]), bool(r[3]), d.has(k))
	for key: String in _attr:
		_set_delta(_attr[key][1], float(d.get(key, 0)), "%d", true, d.has(key))


static func _set_delta(lab: Label, v: float, fmt: String, higher_better: bool, shown: bool) -> void:
	if not shown:
		lab.text = ""
		return
	var f := fmt.replace("x", "").replace("+", "")
	lab.text = ("+" if v > 0 else "-") + (f % absf(v) if f.contains("f") else f % roundi(absf(v)))
	lab.add_theme_color_override("font_color", UiKit.GOOD if (v > 0) == higher_better else UiKit.BAD)


# --------------------------------------------------------------------------- the numbers (static: tests read them)

## The set bonuses worn and the next to come ("" with no armour on): CharacterScreen.worn_lines without its totals.
static func sets_text(p: GiantPlayer) -> String:
	var out := PackedStringArray()
	for l: String in CharacterScreen.worn_lines(p):
		if not l.begins_with("In all:") and not l.begins_with("("):
			out.append(l)
	return "\n".join(out)


## The giant's numbers now, or with `eq` worn instead (an equipment state: Armour's), `weapon` in hand instead ("" the
## one he holds) and `attr_delta` points added ({attribute: points}): {"level", "xp_into", "xp_need", "at_cap",
## "stage", "stage_name", "height_ft", "height_m", "health", "health_max", "stamina", "stamina_max", "essence",
## "essence_max", "fury", "fury_max", "attrs", "unspent", "talent_points", "armour", "less_pct", "poise", "weight",
## "stamina_regen", "damage", "weapon", "weapon_name", "too_small"} ({} without a giant).
static func snapshot(p: GiantPlayer, eq: Variant = null, weapon := "", attr_delta := {}) -> Dictionary:
	if p == null or not is_instance_valid(p) or p.entity == null or p.entity.combatant == null:
		return {}
	var pools := p.entity.combatant.pools
	var info := CharacterScreen.giant_info(p)
	var out := {"level": int(info.level), "stage": int(info.stage), "stage_name": str(info.stage_name),
		"height_ft": int(info.height_ft), "height_m": float(info.height_m), "health": pools.health,
		"health_max": pools.health_max, "stamina": pools.stamina, "stamina_max": pools.stamina_max,
		"essence": pools.essence, "essence_max": pools.essence_max, "fury": pools.fury, "fury_max": pools.fury_max,
		"xp_into": 0, "xp_need": 0, "at_cap": true, "unspent": 0, "talent_points": 0, "attrs": {}}
	var base := {}
	if p.progression != null:
		out.xp_into = p.progression.xp_into_level()
		out.xp_need = p.progression.xp_needed()
		out.at_cap = p.progression.at_level_cap()
		out.unspent = int(p.progression.unspent_attribute_points)
		out.talent_points = int(p.progression.talent_points)
		out["rewards"] = 0 if LevelCards.automatic() else LevelCards.pending(p.progression)   # GROW1
		out.attrs = p.progression.attributes()
		base = p.progression.base_passives()
	var worn: Dictionary = GameSession.expansion.get("equipment", {})
	if worn.is_empty():
		worn = Armour.empty()
	var st := Armour.stats(worn, base)
	out.armour = roundi(st.armour)
	out.less_pct = roundi(st.less_pct)
	out.poise = roundi(st.poise)
	out.weight = float(st.weight)
	out.stamina_regen = float(st.stamina_regen)
	if eq is Dictionary:
		var after := Armour.stats(eq, base)
		out.armour = roundi(after.armour)
		out.less_pct = roundi(after.less_pct)
		out.poise = roundi(after.poise)
		out.weight = float(after.weight)
		out.stamina_regen = float(after.stamina_regen)
		out.health_max = float(out.health_max) + float(after.health) - float(st.health)
	if not attr_delta.is_empty() and p.progression != null:
		var now: Dictionary = p.progression.derived_preview({})
		var then: Dictionary = p.progression.derived_preview(attr_delta)
		out.health_max = float(out.health_max) + float(then.health) - float(now.health)
		out.stamina_max = float(out.stamina_max) + float(then.stamina) - float(now.stamina)
		out.essence_max = float(out.essence_max) + float(then.essence) - float(now.essence)
		out.poise = int(out.poise) + roundi(float(then.poise) - float(now.poise))
		var a: Dictionary = (out.attrs as Dictionary).duplicate()
		for k: Variant in attr_delta:
			a[str(k)] = int(a.get(str(k), 10)) + int(attr_delta[k])
		out.attrs = a
	var wid := weapon if weapon != "" else (str(p.equipment.weapon_id()) if p.equipment != null else "")
	var rec := GameData.get_record(wid)
	out.weapon = wid
	out.weapon_name = p.equipment.weapon_name(wid) if p.equipment != null and wid != "" else "Bare hands"
	out.damage = float(rec.get("damage_multiplier", 1.0))
	out.too_small = PlayerEquipment.too_small_at(rec, int(out.stage)) if not rec.is_empty() else false
	return out
