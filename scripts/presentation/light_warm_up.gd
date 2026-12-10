class_name LightWarmUp
extends OmniLight3D
## PERF3: the programs a lamp's light needs, made behind the loading screen (Main.hold_until_drawn, beside NatureWarmUp)
## instead of on the frame the first lamp comes near. A material lit by an omni light (a settlement's fire, a forge,
## the Cinder Titan's brand, the Hollow Titan's knot, the Worldbreaker's heart, a storm's flash) draws with a program
## of its own (the light's code switched on); the first one near made those programs for the ground, the grass, the
## trees and every part of the giant in its reach at once: natively with an empty shader cache 6 s for the first one
## at Millford (llvmpipe, 640 x 360), the titans' lights the "first draw in place" stall POL2 left (0.43 s for the
## Worldbreaker). This light stands at the giant for the loading screen's frames, reaching RANGE_M about him (his body,
## the ground and the plants round him, the warm-ups' pieces before the camera), with no energy: it lights nothing,
## but its program is made. Once a level scene a process (`warmed`); with a display only (the loading screen's
## warm-up runs only there). The lamps in the game cast no shadow, so neither does this one.

## How far it reaches about the giant: the camera stands at most about 20 m behind him at the top stage.
const RANGE_M := 40.0

## The level scenes (scene_file_path, or the level's name) warmed in this process.
static var warmed := {}


## The warm light for `level` at `at` (Vector3.INF: at the giant, the level's first node of group "player", else at
## the level's origin), or null when that level was warmed already.
static func place(level: Node, at := Vector3.INF) -> LightWarmUp:
	if level == null or not is_instance_valid(level) or not level.is_inside_tree():
		return null
	var key := level_key(level)
	if warmed.has(key):
		return null
	if not at.is_finite():
		var giant := level.get_tree().get_first_node_in_group("player") as Node3D
		at = giant.global_position if giant != null else (level as Node3D).global_position if level is Node3D else Vector3.ZERO
	var w := LightWarmUp.new()
	w.name = "LightWarmUp"
	w.light_energy = 0.0
	w.omni_range = RANGE_M
	w.shadow_enabled = false
	level.add_child(w)
	w.global_position = at + Vector3.UP * 2.0
	return w


## Frees the light and marks its level warmed.
static func remove(w: LightWarmUp) -> void:
	if w == null or not is_instance_valid(w):
		return
	var level := w.get_parent()
	if level != null:
		warmed[level_key(level)] = true
	w.queue_free()


static func level_key(level: Node) -> String:
	return level.scene_file_path if level.scene_file_path != "" else String(level.name)
