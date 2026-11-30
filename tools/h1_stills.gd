extends SceneTree
## H1: the player screen's stills and film (docs/systems/H1.md). It starts the game as the command line asks (the open
## world at a checkpoint), waits for the giant, then hands over to tools/h1_driver.gd (a Node: it can name the game's
## classes, which this script, loaded before the autoloads, must not), which stages a bag of weapons, armour and
## materials and saves one PNG a screen and tab at 1280 x 720 - on the build before H1 the old screens (the inventory,
## the Character menu's tabs, the Attributes screen, the journal, the map, the shrine's tabs), after it the player
## screen's tabs - and, with --h1-film, the frames of a short film (opening with I, dragging a piece onto the giant,
## rearranging the bag, switching tabs). --h1-icons saves the icon sheet instead (every icon, labelled).
##
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --audio-driver Dummy -s res://tools/h1_stills.gd -- --no-user-settings --mode=world \
##     --start=world.cp.kingsgate_shelf --no-cutscenes --h1-out=<dir> --h1-tag=before|after [--h1-film] [--h1-icons]
##
## Prints H1_STILLS {"shots": [...]} when done and quits (a watchdog quits after WATCHDOG_S).

const MAIN_SCENE := "res://scenes/main.tscn"
const DRIVER := "res://tools/h1_driver.gd"
const WATCHDOG_S := 900.0

var _driver: Node = null
var _t0 := 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	if OS.get_cmdline_user_args().has("--h1-icons"):
		_driver = (load(DRIVER) as Script).new()
		root.add_child.call_deferred(_driver)
		return
	change_scene_to_file(MAIN_SCENE)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	if Time.get_ticks_msec() - _t0 > WATCHDOG_S * 1000.0:
		print("H1_STILLS {\"error\": \"timed out\"}")
		quit(3)
		return
	if _driver != null:
		return
	var p := get_first_node_in_group("player")
	if p == null or root.get_node_or_null("Events") == null:
		return
	var script := load(DRIVER) as Script
	if script == null or not script.can_instantiate():
		print("H1_STILLS {\"error\": \"the driver did not load\"}")
		quit(2)
		return
	_driver = script.new()
	root.add_child(_driver)
