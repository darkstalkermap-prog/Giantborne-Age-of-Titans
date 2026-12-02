extends SceneTree
## H5: the package's stills (docs/systems/H5.md). It starts the game as the command line asks (the open world at a
## checkpoint), waits for the giant, then hands over to tools/h5_driver.gd (a Node: it can name the game's classes),
## which stages one scene and saves PNGs at 1280 x 720:
##   --h5-shot=stones    a stage-9 giant woken at the Standing Stones' shrine walks out towards the shrine's front
##                       (stones_<tag>_NN.png, a still every second) - start at world.shrine.stones;
##   --h5-shot=trolls    a stage-8 giant at the foot of the Hoar Crags walks to the frost trolls' shelf by the road
##                       and the scree (trolls_<tag>_NN.png) - start at world.cp.last_hearth;
##   --h5-shot=hud       the HUD after picking up materials, a trophy and a quest item (hud_loot_<tag>.png);
##   --h5-shot=talents   the shrine's Talents tab and the player screen's (talents_shrine_<tag>.png,
##                       talents_player_<tag>.png), a level-12 giant with four talents learned - start at a shrine;
##   --h5-shot=marks     the quest marks seen by a stage-1 and a stage-10 giant (marks_<place>_s1/_s10_<tag>.png): at
##                       Millford (start world.cp.millford) or, with --h5-turn-in, at Brannock with the March's oath
##                       at its first stage (start world.cp.brannock).
##
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --audio-driver Dummy -s res://tools/h5_stills.gd -- --no-user-settings --mode=world --new-game \
##     --start=<checkpoint> --no-cutscenes --h5-out=<dir> --h5-tag=before|after --h5-shot=<shot>
##
## Prints H5_STILLS {"shots": [...], ...} when done and quits (a watchdog quits after WATCHDOG_S).

const MAIN_SCENE := "res://scenes/main.tscn"
const DRIVER := "res://tools/h5_driver.gd"
const WATCHDOG_S := 1500.0

var _driver: Node = null
var _t0 := 0


func _initialize() -> void:
	_t0 = Time.get_ticks_msec()
	change_scene_to_file(MAIN_SCENE)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	if Time.get_ticks_msec() - _t0 > WATCHDOG_S * 1000.0:
		print("H5_STILLS {\"error\": \"timed out\"}")
		quit(3)
		return
	if _driver != null:
		return
	var p := get_first_node_in_group("player")
	if p == null or root.get_node_or_null("Events") == null:
		return
	var script := load(DRIVER) as Script
	if script == null or not script.can_instantiate():
		print("H5_STILLS {\"error\": \"the driver did not load\"}")
		quit(2)
		return
	_driver = script.new()
	root.add_child(_driver)
