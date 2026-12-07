extends SceneTree
## W1: the package's stills (docs/systems/W1.md). It starts the game as the command line asks (the open world at a
## checkpoint), waits for the giant, then hands over to tools/w1_driver.gd (a Node: it can name the game's classes),
## which stages one scene and saves PNGs at 1280 x 720:
##   --w1-shot=prints   footprints behind a walking stage-3 and stage-7 giant on soft ground (prints_*_<tag>.png);
##   --w1-shot=wade     a stage-3 giant ankle-deep and a stage-7 giant thigh-deep, standing and walking (wade_*);
##   --w1-shot=grab     a stage-2 giant at Millford: the "Pick up" prompt, a villager held, the throw (grab_*) -
##                      start world.cp.millford;
##   --w1-shot=trees    a stage-5 and a stage-7 giant walking into the Greywood: a tree going over, the path of
##                      fallen trees behind (trees_*).
##   The follow-up's (run them with --fixed-fps 60, so a rendered frame is a sixtieth of a second):
##   --w1-shot=lane     a stage-5 giant walking the Greywood's densest straight 150 m: a tree shouldered over (his
##                      camera, the side), the lane from above; prints the metres walked and the trees felled (lane_*);
##   --w1-shot=falls    stages 4, 7 and 10 walking into a tree: its fall and bursts from his camera and close (falls_*);
##   --w1-shot=shallow  stages 3, 5 and 7 ankle-deep by a bank, standing, walking, sprinting (shallow_*).
##
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --audio-driver Dummy -s res://tools/w1_stills.gd -- --no-user-settings --mode=world --new-game \
##     --start=<checkpoint> --no-cutscenes --w1-out=<dir> --w1-tag=before|after --w1-shot=<shot>
##
## Prints W1_STILLS {"shots": [...], ...} when done and quits (a watchdog quits after WATCHDOG_S).

const MAIN_SCENE := "res://scenes/main.tscn"
const DRIVER := "res://tools/w1_driver.gd"
const WATCHDOG_S := 1500.0

var _driver: Node = null
var _t0 := 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file(MAIN_SCENE)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	if Time.get_ticks_msec() - _t0 > WATCHDOG_S * 1000.0:
		print("W1_STILLS {\"error\": \"timed out\"}")
		quit(3)
		return
	if _driver != null:
		return
	var p := get_first_node_in_group("player")
	if p == null or root.get_node_or_null("Events") == null:
		return
	var script := load(DRIVER) as Script
	if script == null or not script.can_instantiate():
		print("W1_STILLS {\"error\": \"the driver did not load\"}")
		quit(2)
		return
	_driver = script.new()
	root.add_child(_driver)
