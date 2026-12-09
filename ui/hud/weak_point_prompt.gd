extends HudWidget
## HUNT1 (docs/systems/HUNT1.md, finding 9): when a titan's opening comes - he is down on a knee or staggered - his weak
## point glows (WeakPointGlow, at the plate TitanEnemy.hunt1_opening names: the one the lock frames) and one short line
## says where to hit: "Hit his knee!", "Hit his head!" (prompt_for: the plate's region in a plain word). Under the boss
## bar, top centre; it pulses gently. The titan is the nearest living one within NEAR_M that has an opening; the line
## and the glow go the moment it closes. The setting "Titan hints" (SETTING, on by default) turns both off. An
## overlay: it reports no layout region. Read API: visible_text(), glow().

const SETTING := "titan_hints"
const NEAR_M := 160.0
const CHECK_FRAMES := 3
const TOP := 98.0
const GOLD := Color(1.0, 0.84, 0.42)
## A plate's region -> the word the line names it by.
const WORDS := {"shin_l": "knee", "shin_r": "knee", "legs": "legs", "head": "head", "brow": "head", "back": "back",
	"shoulder_l": "shoulder", "shoulder_r": "shoulder", "chest": "chest", "heart": "heart", "forearm_l": "arm",
	"forearm_r": "arm", "arm_l": "arm", "arm_r": "arm", "flank_r": "side", "belly": "belly", "shield": "shield",
	"torso": "chest"}

var _label: Label
var _glow: WeakPointGlow
var _frame := 0
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label = HudKit.label("", HudKit.TITLE, GOLD)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.anchor_left = 0.5
	_label.anchor_right = 0.5
	_label.offset_left = -260
	_label.offset_right = 260
	_label.offset_top = TOP
	_label.offset_bottom = TOP + 34
	_label.visible = false
	add_child(_label)


## The line for a plate of `region` ("Hit the knot!" for a knot, "Hit him now!" for a region with no word).
static func prompt_for(region: String) -> String:
	if region == "knot":
		return "Hit the knot!"
	var w := str(WORDS.get(region, ""))
	return "Hit his %s!" % w if w != "" else "Hit him now!"


func _process(delta: float) -> void:
	_t += minf(delta, 0.1)
	_frame += 1
	if _frame % CHECK_FRAMES != 0:
		if _label.visible:
			_label.modulate.a = 0.75 + 0.25 * sin(_t * TAU * WeakPointGlow.PULSE_HZ)
		return
	var o := _opening()
	if o.is_empty():
		_label.visible = false
		if _glow != null and is_instance_valid(_glow):
			_glow.visible = false
		return
	_label.text = prompt_for(str(o.region))
	_label.visible = true
	var g := glow()
	if g != null:
		g.show_at(o.at, WeakPointGlow.size_for(float(o.height)))


## The nearest titan's opening now ({} when none, or "Titan hints" is off): TitanEnemy.hunt1_opening and "height".
func _opening() -> Dictionary:
	if not bool(Settings.get_value(SETTING)):
		return {}
	var p := player()
	if p == null or not p.is_inside_tree() or p.targeting == null:
		return {}
	var best: Dictionary = {}
	var best_d := NEAR_M
	for n in get_tree().get_nodes_in_group("bosses"):
		if not n.has_method("hunt1_opening") or not (n as Node3D).is_inside_tree():
			continue
		var d := (n as Node3D).global_position.distance_to(p.global_position)
		if d > best_d:
			continue
		var o: Dictionary = n.call("hunt1_opening", p.targeting.viewer_height())
		if o.is_empty():
			continue
		o["height"] = float((n.get("record") as Dictionary).get("height_m", 16.0))
		best = o
		best_d = d
	return best


## The glow (made under the level the first time it is needed; null without a player).
func glow() -> WeakPointGlow:
	if _glow != null and is_instance_valid(_glow):
		return _glow
	var p := player()
	if p == null or not p.is_inside_tree():
		return null
	_glow = WeakPointGlow.new()
	_glow.name = "WeakPointGlow"
	p.get_parent().add_child(_glow)
	return _glow


func _exit_tree() -> void:
	if _glow != null and is_instance_valid(_glow):
		_glow.queue_free()


func visible_text() -> String:
	return _label.text if _label.visible else ""
