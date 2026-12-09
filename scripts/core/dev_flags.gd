class_name DevFlags
extends RefCounted
## GUIDE1 (the new-player audit, finding 17: developer text shown to players): whether the prototype's own tools show -
## the title's Sandbox button and version line, the pause menu's version line and "Send a report" item, and the
## "Prototype pacing" words after quest XP. Off for players; on with the Advanced setting "Developer tools"
## (Settings "dev_tools") or the command-line flag --dev (after "--"). The version stays readable in Settings > About,
## and "Send a report" stays on the Settings page (Advanced), so a player's report still reaches the owner.

const SETTING := "dev_tools"
const ARG := "--dev"


## True while the developer tools show.
static func on() -> bool:
	return bool(Settings.get_value(SETTING)) or OS.get_cmdline_user_args().has(ARG)


## The game, its version and the engine's: "Giantborn: Age of Titans 0.19.0 (Godot 4.6.3)".
static func version_line() -> String:
	return "Giantborn: Age of Titans  %s  (Godot %s)" % [ProjectSettings.get_setting("application/config/version"),
		Engine.get_version_info().string]
