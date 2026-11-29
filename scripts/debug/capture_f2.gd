class_name CaptureF2
extends CaptureF1
## F2: the Worldbreaker through the game's own camera - --scenario=capture_f1 --f2-rig films him at the foot of the
## Sundered Horns from the player's CameraRig (not a placed camera), so the stills show what a player sees in the fight:
## the stage-10 giant before him at the fight's distances (30, 45, 70 and 110 m), locked on him and with the free
## camera, down on his knee under the giant's heavy, and a few of his blows. f2_NN_<moment>.png under --capture-dir=.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 --fixed-fps 30 \
##     -- --no-user-settings --mode=world --start=world.cp.breach_top --scenario=capture_f1 --f2-rig --skin \
##     --capture-dir=<out> [--f1-beats=a,b,...]
##
## As CaptureF1's tour: his AI is off, each beat forces his move, the giant is healed every tick. The HUD is hidden.

const SHOT_PREFIX_F2 := "f2"


func _shot_name(n: int, moment: String) -> String:
	return "%s_%02d_%s.png" % [SHOT_PREFIX_F2, n, moment]


func _make_beats() -> Array:
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--f1-beats="):
			only = arg.substr(11)
	var all := _rig_beats()
	if only == "":
		return all
	return all.filter(func(b: Array) -> bool: return str(b[0]) in only.split(",", false) or str(b[0]) == "end")


## The giant `d` m before him, the rig locked on him (or free, pitched as a player leaves it: -18 degrees).
func _rig_at(d: float, az: float, lock: bool) -> void:
	_halt()
	_hale()
	if _p.fetter != null:
		_p.fetter.release_all("death")
	_face_off(d, az)
	_t.ai_enabled = false
	_p.camera_rig.yaw = _p.facing_yaw
	_p.camera_rig.pitch = deg_to_rad(-18.0)
	if lock:
		if not _p.lock.is_locked():
			_p.targeting.try_lock()
	elif _p.lock.is_locked():
		_p.targeting.release_lock("manual")


func _place_camera(view: Dictionary) -> void:
	if view.has("rig"):
		if _p != null and _p.camera_rig != null and not _p.camera_rig.camera.current:
			_p.camera_rig.camera.make_current()
		return
	super(view)


func _rig_beats() -> Array:
	var rig := {"rig": true}
	var out: Array = [
		["setup", 3.0, func() -> void:
			_ui_on(false)
			_t.dormant = false
			_rig_at(45.0, 0.0, true),
			rig, []],
	]
	for d: float in [30.0, 45.0, 70.0, 110.0]:
		out.append(["lock_%d" % int(d), 2.6, func() -> void: _rig_at(d, 0.0, true),
			rig, [[2.4, "gameplay_camera_locked_%d_m" % int(d)]]])
	for d: float in [30.0, 45.0, 70.0]:
		out.append(["free_%d" % int(d), 2.0, func() -> void: _rig_at(d, 0.0, false),
			rig, [[1.8, "gameplay_camera_free_%d_m" % int(d)]]])
	out.append(["lock_side", 2.6, func() -> void: _rig_at(40.0, 50.0, true),
		rig, [[2.4, "gameplay_camera_locked_40_m_from_his_right"]]])
	out.append(["hammer", 4.0, func() -> void:
		_rig_at(45.0, 0.0, true)
		_attack("ability.worldbreaker_hammer"),
		rig, [[_running("ability.worldbreaker_hammer", ActionDef.Phase.WINDUP, 0.7), "gameplay_camera_hammerfall_raised"]]])
	out.append(["backhand", 4.0, func() -> void:
		_rig_at(36.0, 20.0, true)
		_attack("ability.worldbreaker_backhand"),
		rig, [[_running("ability.worldbreaker_backhand", ActionDef.Phase.WINDUP, 0.75), "gameplay_camera_backhand_wound"]]])
	out.append(["heave", 5.0, func() -> void:
		_rig_at(70.0, 0.0, true)
		_attack("ability.worldbreaker_heave"),
		rig, [[_running("ability.worldbreaker_heave", ActionDef.Phase.WINDUP, 0.5), "gameplay_camera_heave_stoop"],
			[_running("ability.worldbreaker_heave", ActionDef.Phase.WINDUP, 0.92), "gameplay_camera_heave_over_his_shoulder"]]])
	out.append(["kneel", 5.0, func() -> void:
		_rig_at(34.0, 0.0, true)
		var down := {"id": "chain", "region": "legs", "effect": PlateRules.EFFECT_TOPPLE, "down_s": 6.0}
		_t.call("_topple", "chain", down),
		rig, [[2.2, "gameplay_camera_down_on_his_knee_locked"], [3.2, "gameplay_camera_heavy_at_his_breast"]],
		func(t: float) -> void:
			if t > 2.3 and t < 2.34:
				_swing()])
	out.append(["end", 1.0, func() -> void: pass, {}, [], func(_t2: float) -> void: pass])
	return out
