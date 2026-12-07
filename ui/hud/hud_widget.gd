class_name HudWidget
extends Control
## Base of the HUD widgets in ui/hud/ (plan §2.10.1). Hud creates one per existing entry of
## HudWidgets.WIDGETS, sets `hud` and adds it as a child, so widgets need no edits to hud.gd.
##
## Rules (M1 lessons): read gameplay state, never change it; connect Events with method
## callables (never capturing lambdas); lay out with set_anchors_and_offsets_preset or explicit
## anchors and offsets; keep to the screen region the plan assigns. Each widget should offer a
## small read API (e.g. visible_text()) so tests need not reach into its nodes.
##
## P16: a widget with a fixed panel reports it in layout_controls() (name -> the panel Control,
## anchored inside the widget's full-screen rect); layout_regions(view) turns those into rects on
## a screen of that size (anchored_rect, from the anchors and offsets), so the HUD layout test can
## check that no two regions overlap at 1280 x 720 and 1920 x 1080, and that the panels really sit
## there. Overlays that draw at points (threat arrows, the objective marker) report none.

var hud: Hud
var _mouse_filter_set := false


## The HUD never takes mouse input (clicks are attacks): every widget starts with
## MOUSE_FILTER_IGNORE when it first enters the tree. _notification runs for every class of
## the hierarchy, so this holds even when a widget defines its own _init; a widget that really
## needs mouse input sets its filter in _ready.
func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE and not _mouse_filter_set:
		_mouse_filter_set = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE


## The player the HUD follows, or null (no player yet, or it was freed by a reload).
func player() -> GiantPlayer:
	if hud == null or hud.player == null or not is_instance_valid(hud.player):
		return null
	return hud.player


## The level root found last (level_offset): kept while it stays in the tree, so the widgets that follow the giant
## each frame do not search the scene tree for it each frame.
static var _level_root: Node3D = null


## The level root's position (the world's streamed root moves under the giant; the level's own coordinates are the
## giant's position less this), Vector3.ZERO when there is none. For `node`'s tree.
static func level_offset(node: Node) -> Vector3:
	if node == null or not node.is_inside_tree():
		return Vector3.ZERO
	if _level_root == null or not is_instance_valid(_level_root) or not _level_root.is_inside_tree() \
			or _level_root.get_tree() != node.get_tree() or _level_root.is_queued_for_deletion():
		_level_root = node.get_tree().get_first_node_in_group(LevelRoot.GROUP) as Node3D
	return _level_root.global_position if _level_root != null and _level_root.is_inside_tree() else Vector3.ZERO


## A toast's countdown (the checkpoint toast, the ability notice, the region banner): takes `delta` (at most
## `max_frame` s: a long frame, such as a level load, must not eat the display time) off `left`, the seconds it has
## yet to show; hides `panel` at 0 and fades it out over the last `fade_s`. Returns the seconds left.
static func fade_step(panel: Control, left: float, delta: float, fade_s: float, max_frame: float) -> float:
	left -= minf(delta, max_frame)
	if left <= 0.0:
		panel.visible = false
	elif left < fade_s:
		panel.modulate.a = left / fade_s
	return left


## The widget's fixed panels: {name: Control} ({} for overlays).
func layout_controls() -> Dictionary:
	return {}


## The widget's fixed screen regions on a `view`-sized screen: {name: Rect2}.
func layout_regions(view: Vector2) -> Dictionary:
	var out := {}
	var controls := layout_controls()
	for key: String in controls:
		out[key] = anchored_rect(controls[key], view)
	return out


## The rect a Control anchored inside a full-screen parent covers on a `view`-sized screen (its
## anchors and offsets; the size a container's content could add is the widget's to keep within).
static func anchored_rect(c: Control, view: Vector2) -> Rect2:
	if c == null:
		return Rect2()
	var left := c.anchor_left * view.x + c.offset_left
	var top := c.anchor_top * view.y + c.offset_top
	var right := c.anchor_right * view.x + c.offset_right
	var bottom := c.anchor_bottom * view.y + c.offset_bottom
	return Rect2(left, top, right - left, bottom - top)
