class_name CaptureE4
extends CaptureD3
## E4: stage 10's capture tour - --scenario=capture_e4 in the real world saves a still at each moment the beats name
## (e4_NN_<moment>.png under user://captures or --capture-dir=): the Hornstone and the last chain at the foot of the
## Sundered Horns from the King's Track and from above, its refusals (stage 10 before the Hollow Titan's fall and at
## level 19; the chain at stage 9), the growth 9 -> 10 (before, during, after: GrowthMoment's swell), the Character
## menu's growth track at stage 10, the last chain torn out (the chain whipping back into the cleft, the dust off the
## lip, the staple lying in the split rock), a stage-10 giant beside the Hollow Titan's barrow in the King's Field, among
## Millford's houses, at Last Hearth, among the Rimward warband's soldiers at the Chainpit and the rimkin by the Fallen
## King, from the gameplay camera and his own eyes, the Oathbound set with the Oathblade and the highforged club on him.
## With --e4-film only the film: the growth at the Hornstone and the last chain torn out (about 35 s):
##
##   xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 --fixed-fps 30 \
##     [--write-movie <out>/e4_stage10.avi] -- --no-user-settings --mode=world --start=world.cp.breach_top \
##     --scenario=capture_e4 [--e4-film | --e4-beats=growth,chain,...] --skin --capture-dir=<out>
##
## As CaptureD3's tour: fixed cameras (or the giant's own: "game"; his eyes: "eye"), the giant healed every tick, the
## HUD hidden (shown for the refusals and the menu).

const SHOT_PREFIX_E4 := "e4"
const HORN_SHRINE := "world.shrine.hornstone"
const CHAIN := "world.horns.last_chain"
const HORNSTONE := Vector3(-378, 0, -1634)
const CHAIN_STAPLE := Vector3(-404, 0, -1624)
const CLEFT := Vector3(-400, 0, -1680)

var e4_film := false


func _init(autopilot: Node) -> void:
	e4_film = OS.get_cmdline_user_args().has("--e4-film")
	super(autopilot)


func _shot_name(n: int, moment: String) -> String:
	return "%s_%02d_%s.png" % [SHOT_PREFIX_E4, n, moment]


func _setup() -> void:
	super()
	for f: String in ["boss.frostbound.defeated", "boss.stormcaller.defeated", "boss.orrik.defeated", "world.moot.settled",
			"boss.cinder.defeated", "world.ashfell.cooled", "lead.hollow.heard"]:
		WorldState.set_flag(f, true)
	WorldState.set_flag("visited.world.shrine.hornstone", true)


func _shrine() -> Node:
	for n in _p.get_tree().get_nodes_in_group("shrines"):
		if str(n.get("world_id")) == HORN_SHRINE:
			return n
	return null


func _chain() -> BreakableProp:
	for n in _p.get_tree().get_nodes_in_group("breakables"):
		if n is BreakableProp and (n as BreakableProp).world_id == CHAIN:
			return n as BreakableProp
	return null


func _heave() -> void:
	var c := _chain()
	if c == null:
		notes.append("the last chain is not loaded")
		return
	var r := c.heave(_p)
	notes.append("heave at stage %d: %s %s" % [_p.growth_stage, str(r.get("reason", "")), str(r.get("message", ""))])


func _note_chain() -> void:
	var c := _chain()
	if c == null:
		return
	var look := c.get_node_or_null("Broken/Torn") as LastChainLook
	notes.append("the last chain: destroyed %s, flag %s, dust %d, shakes %d" % [str(c.destroyed),
		str(WorldState.get_flag("world.horns.last_chain_broken")), look.dust_raised if look != null else -1,
		look.shakes if look != null else -1])


func _hollow_at_rest() -> void:
	WorldState.set_flag("boss.hollow.defeated", true)
	WorldState.set_flag("boss.hollow.outcome", "slain")
	WorldState.record_killed("world.kingsward.hollow")
	WorldState.set_flag("world.kingsward.at_rest", true)
	for n in _p.get_tree().get_nodes_in_group("enemies"):
		if str(n.get("entity_id")) == "world.kingsward.hollow":
			(n as Node3D).visible = false


## The giant on the Horn Way south of the Hornstone's pad, facing the stone.
func _at_hornstone() -> void:
	_at(-386, -1566, HORNSTONE)


## The growth seen from the giant's east side, the Hornstone and the Horns behind him: low, a little below his middle.
func _growth_view() -> Dictionary:
	var c := _p.global_position
	var at := _floor(c.x + 86.0, c.z + 34.0)
	return {"at": Vector3(at.x, maxf(at.y, c.y) + 10.0, at.z), "look": c + Vector3(-4.0, 20.0, -14.0), "fov": 60.0}


func _horn_view(x: float, z: float, dy: float, ly: float, fov := 58.0, look := HORNSTONE) -> Dictionary:
	return _cam_at(x, z, dy, look.x, look.z, ly, fov)


func _make_beats() -> Array:
	if e4_film:
		return _e4_film_beats()
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--e4-beats="):
			only = arg.substr(11)
	var all := _e4_beats()
	if only == "":
		return all
	var names := only.split(",", false)
	return all.filter(func(b: Array) -> bool: return str(b[0]) in names or str(b[0]).get_slice("_", 0) in names)


func _e4_beats() -> Array:
	var beats: Array = [
		# the place: from the King's Track, from above, the chain into the cleft
		["place_track", 4.0, func() -> void:
			_hud(false)
			_grow(9)
			_set_level(19)
			_at(-250, -1586, HORNSTONE),
			{}, [[2.5, "the_hornstone_from_the_kings_track_a_stage9_giant", {}]],
			func(_t: float) -> void: _view_set(_cam_at(-170, -1560, 46.0, -330, -1620, 30.0, 58.0))],
		["place_wide", 3.0, func() -> void: _at(-300, -1560, HORNSTONE),
			{}, [[2.0, "the_hornstone_under_the_sundered_horns_wide", {}]],
			func(_t: float) -> void: _view_set(_cam_at(-330, -1470, 120.0, -390, -1660, 40.0, 56.0))],
		["place_chain", 3.0, func() -> void: _at(-300, -1560, HORNSTONE),
			{}, [[2.0, "the_last_chain_over_the_lip_into_the_cleft", {}]],
			func(_t: float) -> void: _view_set(_cam_at(-440, -1590, 40.0, -402, -1650, 2.0, 56.0))],
		# the refusals
		["refuse_hollow", 4.0, func() -> void:
			_set_level(20)
			_at_hornstone()
			_hud(true)
			_try_grow(10),
			{}, [[0.6, "shrine_refuses_stage10_the_empty_king_keeps_his_watch", {}]],
			func(_t: float) -> void: _view_set(_horn_view(-320, -1520, 34.0, 26.0))],
		["refuse_chain9", 4.0, func() -> void:
			_at(-404, -1600, CHAIN_STAPLE)
			_heave(),
			{}, [[0.6, "the_last_chain_will_not_move_for_a_stage9_giant", {}]],
			func(_t: float) -> void: _view_set(_cam_at(-330, -1556, 40.0, -404, -1616, 16.0, 58.0))],
		["refuse_level", 4.0, func() -> void:
			_hollow_at_rest()
			_set_level(19)
			_at_hornstone()
			_try_grow(10),
			{}, [[0.6, "shrine_refuses_stage10_at_level19", {}]],
			func(_t: float) -> void: _view_set(_horn_view(-320, -1520, 34.0, 26.0))],
		# the growth 9 -> 10
		["growth_before", 2.5, func() -> void:
			_hud(false)
			_set_level(20)
			_at_hornstone(),
			{}, [[1.5, "growth_9to10_before", {}]], func(_t: float) -> void: _view_set(_growth_view())],
		["growth_swell", 5.0, func() -> void: _try_grow(10),
			{}, [[0.5, "growth_9to10_swelling", {}], [1.8, "growth_9to10_halfway", {}], [4.6, "growth_9to10_after", {}]],
			func(_t: float) -> void: _view_set(_growth_view())],
		["growth_game", 3.0, func() -> void: pass,
			{"game": true, "yaw_off": 160.0, "pitch": 10.0}, [[2.0, "growth_after_gameplay_camera", {"game": true, "yaw_off": 160.0, "pitch": 10.0}]], null],
		["growth_track", 3.0, func() -> void: _ui("character", true),
			{}, [[2.0, "growth_track_stage10", {}]], func(_t: float) -> void: pass],
		["growth_trackend", 0.5, func() -> void: _ui("character", false), {}, [], func(_t: float) -> void: pass],
		# the last chain torn out
		["chain_ready", 2.5, func() -> void:
			_hud(false)
			_grow(10)
			_at(-404, -1598, CHAIN_STAPLE),
			{}, [[1.5, "a_stage10_giant_at_the_last_chain", {}]],
			func(_t: float) -> void: _view_set(_cam_at(-480, -1560, 46.0, -400, -1630, 20.0, 58.0))],
		["chain_break", 4.5, func() -> void: _heave(),
			{}, [[0.25, "the_last_chain_torn_out", {}], [1.0, "the_chain_runs_back_over_the_lip", {}],
				[2.0, "the_cleft_sheds_its_rock", {}], [4.2, "the_last_chain_broken", {}]],
			func(t: float) -> void:
				_view_set(_cam_at(-486, -1574, 62.0, -402, -1652, 0.0, 60.0))
				if t > 4.3 and t < 4.34:
					_note_chain()],
		["chain_after", 3.0, func() -> void: pass,
			{}, [[2.0, "the_staple_lying_in_the_split_rock", {}]],
			func(_t: float) -> void: _view_set(_cam_at(-452, -1604, 30.0, -404, -1632, 2.0, 56.0))],
		["chain_eye", 3.0, func() -> void: _at(-400, -1612, CLEFT),
			{"eye": true, "down": 24.0}, [[2.0, "into_the_cleft_from_his_eyes", {"eye": true, "down": 24.0}]], null],
		["chain_stone", 3.0, func() -> void: _at(-350, -1592, Vector3(-500, 0, -1600)),
			{}, [[2.0, "a_stage10_giant_beside_the_hornstone", {}]],
			func(_t: float) -> void: _view_set(_cam_at(-300, -1500, 30.0, -370, -1610, 24.0, 58.0))],
		# the King's Field: beside the empty king's barrow
		["field_barrow", 4.0, func() -> void:
			_hollow_at_rest()
			_at(-668, -1470, Vector3(-700, 0, -1502)),
			{}, [[3.0, "a_stage10_giant_at_the_hollow_titans_barrow", {}]],
			func(_t: float) -> void: _view_set(_cam_at(-600, -1390, 34.0, -690, -1490, 18.0, 58.0))],
	]
	# a stage-10 giant in the world: the gameplay camera and his own eyes
	var lands := [["millford", -320.0, 600.0, Vector3(-385, 0, 645)], ["last_hearth", -150.0, -1300.0, Vector3(-214, 0, -1272)],
		["aldmere", 650.0, -10.0, Vector3(650, 0, -170)], ["kings_field", -640.0, -1430.0, Vector3(-720, 0, -1480)]]
	for l: Array in lands:
		var nm := str(l[0])
		var x := float(l[1])
		var z := float(l[2])
		var to: Vector3 = l[3]
		beats.append(["lands_%s" % nm, 4.5, func() -> void:
			_grow(10)
			_at(x, z, to),
			{"game": true, "yaw_off": 0.0, "pitch": 14.0},
			[[2.5, "stage10_%s_gameplay" % nm, {"game": true, "yaw_off": 0.0, "pitch": 14.0}],
				[4.0, "stage10_%s_giants_eye" % nm, {"eye": true, "down": 14.0}]], null])
	beats.append_array([
		# among soldiers: the Rimward warband at the Chainpit's mouth breaks before him
		["foes_warband", 9.0, func() -> void:
			_grow(10)
			_at(250, -1260, Vector3(290, 0, -1312)),
			{}, [[1.2, "stage10_before_the_rimward_warband", {}], [8.5, "the_warband_breaks", {}]],
			func(_t: float) -> void: _view_set(_cam_at(180, -1200, 42.0, 280, -1300, 14.0, 60.0))],
		["foes_rimkin", 10.0, func() -> void:
			_grow(10)
			_at(28, -1392, Vector3(40, 0, -1448)),
			{}, [[1.5, "rimkin_see_a_stage10_giant", {}], [9.0, "rimkin_break_and_flee", {}]],
			func(t: float) -> void:
				_view_set(_cam_at(-60, -1330, 60.0, 40, -1440, 6.0, 62.0))
				if t > 9.5 and t < 9.54:
					_note_rimkin()],
	])
	# what he carries and wears: the highforged club, the Oathblade with the Oathbound set (open ground below the Rimstone)
	for spec: Array in [["club_highforged", "weapon.club_highforged", ""], ["oathblade_oathbound", "weapon.oathblade", "armour_set.hollow"]]:
		var key := str(spec[0])
		var w := str(spec[1])
		var set_id := str(spec[2])
		beats.append(["kit_%s" % key, 2.6, func() -> void:
			_grow(10)
			_wear_set(set_id)
			_p.equipment.grant_weapon(w, true)
			_at(-40, -1290, Vector3(-40, 0, -1200)),
			{}, [[1.2, "stage10_%s_front" % key, {}], [2.4, "stage10_%s_back" % key, _cam_at(-58, -1380, 18.0, -40, -1290, 21.0, 50.0)]],
			func(t: float) -> void:
				if t < 1.3:
					_view_set(_cam_at(-22, -1200, 18.0, -40, -1290, 21.0, 50.0))])
	beats.append(["end", 1.0, func() -> void: _hud(false), {}, [], func(_t: float) -> void: pass])
	return beats


## The armour of `set_id` put on by the rules ("" takes it all off).
func _wear_set(set_id: String) -> void:
	var eq := Armour.empty()
	if set_id != "":
		for id: Variant in Armour.set_pieces(set_id):
			eq.pieces[str(id)] = {"tier": 1, "perk": ""}
			eq.slots[str(Armour.piece(str(id)).slot)] = str(id)
	GameSession.expansion.equipment = eq
	Armour.refresh_player(_p)


## The film (about 35 s): the growth 9 -> 10 at the Hornstone, the camera wheeling round as he swells, then he turns to
## the staple and tears the last chain out, the chain running back into the cleft.
func _e4_film_beats() -> Array:
	return [
		["film_before", 4.0, func() -> void:
			_hollow_at_rest()
			_grow(9)
			_set_level(20)
			_at_hornstone(),
			{}, [[2.0, "film_before", {}]], func(t: float) -> void: _horn_orbit(t)],
		["film_growth", 10.0, func() -> void: _try_grow(10),
			{}, [[1.5, "film_during", {}], [8.0, "film_after", {}]], func(t: float) -> void: _horn_orbit(4.0 + t)],
		["film_to_chain", 6.0, func() -> void: _at(-404, -1598, CHAIN_STAPLE),
			{}, [[3.0, "film_at_the_chain", {}]],
			func(t: float) -> void: _view_set(_cam_at(-480 + t * 2.0, -1560, 46.0, -400, -1632, 18.0, 58.0))],
		["film_break", 8.0, func() -> void: _heave(),
			{}, [[1.0, "film_chain_running", {}], [6.0, "film_chain_broken", {}]],
			func(t: float) -> void: _view_set(_cam_at(-484 - t * 1.5, -1572, 58.0 + t, -402, -1652, 0.0, 60.0))],
		["film_eye", 4.0, func() -> void: _at(-400, -1612, CLEFT),
			{"eye": true, "down": 22.0}, [[2.0, "film_into_the_cleft", {"eye": true, "down": 22.0}]], null],
	]


## The camera wheeling round the giant at the Hornstone over `t` seconds (a quarter turn in 14 s), low, looking up.
func _horn_orbit(t: float) -> void:
	var a := deg_to_rad(60.0 + 70.0 * clampf(t / 14.0, 0.0, 1.0))
	var c := _p.global_position
	var at := Vector3(c.x + sin(a) * 96.0, 0.0, c.z + cos(a) * 96.0)
	var g := _floor(at.x, at.z)
	_view_set({"at": Vector3(at.x, maxf(g.y, c.y) + 14.0, at.z), "look": c + Vector3.UP * 26.0, "fov": 58.0})
