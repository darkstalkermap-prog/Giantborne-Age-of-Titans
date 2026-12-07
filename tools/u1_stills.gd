extends SceneTree
## U1: the screens' stills (docs/systems/U1.md). It starts the game as the command line asks (the open world at a
## checkpoint, or the Valley), waits for the giant, then hands over to tools/u1_driver.gd (a Node: it can name the
## game's classes, which this script, loaded before the autoloads, must not), which stages a mid-game giant (weapons,
## armour, materials, side quests begun) and saves one PNG a shot at 1280 x 720 into --u1-out.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --audio-driver Dummy -s res://tools/u1_stills.gd -- --no-user-settings --mode=world \
##     --start=world.cp.kingsgate_shelf --no-cutscenes --u1-out=<dir> [--u1-shots=journal,settlements,...]
## With --u1-driver=pictures (in the sandbox) it hands over to tools/u1_picture_driver.gd instead: the raw frames of
## the skills' pictures (see there); with --u1-driver=c5 to tools/c5_driver.gd: the forge screen's stills (C5).
##
## Prints U1_STILLS {"shots": [...]} when done and quits (a watchdog quits after WATCHDOG_S).

const MAIN_SCENE := "res://scenes/main.tscn"
const DRIVER := "res://tools/u1_driver.gd"
const PICTURE_DRIVER := "res://tools/u1_picture_driver.gd"   # --u1-driver=pictures: the skills' pictures
const C5_DRIVER := "res://tools/c5_driver.gd"   # --u1-driver=c5: the forge screen's stills (docs/systems/C5.md)
const WATCHDOG_S := 1500.0

var _driver: Node = null
var _t0 := 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file(MAIN_SCENE)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	if Time.get_ticks_msec() - _t0 > WATCHDOG_S * 1000.0:
		print("U1_STILLS {\"error\": \"timed out\"}")
		quit(3)
		return
	if _driver != null:
		return
	var p := get_first_node_in_group("player")
	if p == null or root.get_node_or_null("Events") == null:
		return
	var args := OS.get_cmdline_user_args()
	var script := load(PICTURE_DRIVER if args.has("--u1-driver=pictures") else (C5_DRIVER if args.has("--u1-driver=c5")
		else DRIVER)) as Script
	if script == null or not script.can_instantiate():
		print("U1_STILLS {\"error\": \"the driver did not load\"}")
		quit(2)
		return
	_driver = script.new()
	root.add_child(_driver)
