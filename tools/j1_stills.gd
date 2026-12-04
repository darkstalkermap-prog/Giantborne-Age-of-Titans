extends SceneTree
## J1: the beanstalk story's review stills (docs/systems/J1.md). It starts the game as the command line asks (the open
## world at Millford), waits for the giant, then hands over to tools/j1_driver.gd (a Node: it can name the game's
## classes), which stages the story through its flags and saves PNGs at 1280 x 720:
##   --j1-shot=stages    the stalk at each stage, near and far (stage_<n>_near, stage_<n>_far);
##   --j1-shot=jack      Jack by his bean patch, close and with the giant (jack_*);
##   --j1-shot=chapters  each chapter's errand: the HUD's tracker over the place and the journal's card (hud_<n>,
##                       journal_<n>);
##   --j1-shot=castle    the cloud castle: arriving, the hall, the carving, the table and gift (castle_*);
##   --j1-shot=ending    the stalk left standing and felled to a stump, and the journal's last line (ending_*);
##   --j1-shot=all       every one of them.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --audio-driver Dummy -s res://tools/j1_stills.gd -- --no-user-settings --mode=world --new-game \
##     --start=world.cp.millford --no-cutscenes --j1-out=<dir> --j1-shot=<shot>
##
## Prints J1_STILLS {"shots": [...]} when done and quits (a watchdog quits after WATCHDOG_S).

const MAIN_SCENE := "res://scenes/main.tscn"
const DRIVER := "res://tools/j1_driver.gd"
const WATCHDOG_S := 1500.0

var _driver: Node = null
var _t0 := 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file(MAIN_SCENE)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	if Time.get_ticks_msec() - _t0 > WATCHDOG_S * 1000.0:
		print("J1_STILLS {\"error\": \"timed out\"}")
		quit(3)
		return
	if _driver != null:
		return
	var p := get_first_node_in_group("player")
	if p == null or root.get_node_or_null("Events") == null:
		return
	var script := load(DRIVER) as Script
	if script == null or not script.can_instantiate():
		print("J1_STILLS {\"error\": \"the driver did not load\"}")
		quit(2)
		return
	_driver = script.new()
	root.add_child(_driver)
