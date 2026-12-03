extends SceneTree
## H6: the package's stills (docs/systems/H6.md). It starts the game as the command line asks (the open world at a
## checkpoint), waits for the giant, then hands over to tools/h6_driver.gd (a Node: it can name the game's classes),
## which stages one scene and saves PNGs at 1280 x 720:
##   --h6-shot=scree     the Hoar Crags' scree to the trolls' shelf (scree_<view>_<tag>.png): from its foot (stage 8),
##                       from the barrows' side far off (stage 6), across from the east and close on its flank (free
##                       cameras), down from the shelf (stage 10) and high over it - start world.cp.last_hearth;
##   --h6-shot=circle    the Ancestral Circle (circle_<view>_<tag>.png): from outside and from high up, a stage-10 giant
##                       walking in from the south to its middle and out to the west - any checkpoint (the driver
##                       loads the place);
##   --h6-shot=quake     Earthquake, then Shattering Tread, at stage 10 with crush on: an ogre under the planted right
##                       foot, two soldiers on the crack (quake_<ability>_<n>_<tag>.png: before, the foot coming
##                       down, after, the HUD);
##   --h6-shot=towns     a stage-6 giant walking into a Millford villager with crush on: she is crushed and the
##                       town's warning shows on the HUD (towns_*_<tag>.png) - start world.cp.millford;
##   --h6-shot=marks     the quest marks on the HUD, the compass and the map at Millford, and the Shepherd's Watch
##                       beacon's "?" (marks_*_<tag>.png) - start world.cp.millford.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --audio-driver Dummy -s res://tools/h6_stills.gd -- --no-user-settings --mode=world --new-game \
##     --start=<checkpoint> --no-cutscenes --h6-out=<dir> --h6-tag=before|after --h6-shot=<shot>
##
## Prints H6_STILLS {"shots": [...], ...} when done and quits (a watchdog quits after WATCHDOG_S).

const MAIN_SCENE := "res://scenes/main.tscn"
const DRIVER := "res://tools/h6_driver.gd"
const WATCHDOG_S := 1500.0

var _driver: Node = null
var _t0 := 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file(MAIN_SCENE)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	if Time.get_ticks_msec() - _t0 > WATCHDOG_S * 1000.0:
		print("H6_STILLS {\"error\": \"timed out\"}")
		quit(3)
		return
	if _driver != null:
		return
	var p := get_first_node_in_group("player")
	if p == null or root.get_node_or_null("Events") == null:
		return
	var script := load(DRIVER) as Script
	if script == null or not script.can_instantiate():
		print("H6_STILLS {\"error\": \"the driver did not load\"}")
		quit(2)
		return
	_driver = script.new()
	root.add_child(_driver)
