class_name HomeSite
extends Node3D
## LATE1 (docs/systems/LATE1.md, owner decision E): the giant's home on the world level (LevelRoot.RUNTIME_NODES
## "GiantHome"). It
##   * gives the home once it is earned (GiantHome.give_if_earned: his first titan slain, or the beanstalk climbed),
##     with its line on the HUD - an older save that earned it is given it on its first load;
##   * keeps the castle standing on its cloud from then (BeanstalkSite.home_castle) with the trophy hall in it
##     (HomeHall), refreshed as trophies are won, worn and put back;
##   * takes him home (go_home: from the pause menu, "Go home") - a fade to the cloud's white and he stands in his
##     gate looking down the hall - and back down to where he was (go_down: "Go back down" in the menu, or E in the
##     ring of gold light by the gate);
##   * offers E at his hearth (rest: health, stamina and magic back, and the game saved) and at each slain titan's
##     plinth (the trophy screen in hall mode: wear the trophy, or put it back on its plinth).
## HOME2 (docs/systems/HOME2.md):
##   * while he is home (set_home_view, on arrival, on leaving and each tick) the evening light (HomeLook), the sea of
##     clouds and the far peaks (HomeSky) are shown and the hall's trophies and fire move (HomeHall.set_awake); away,
##     none of it costs a frame;
##   * the first time he sees each trophy on its plinth at home it flares (HomeHall.flare; the flag
##     home.trophy_seen.<titan> keeps it to once);
##   * a save made at home wakes him at home (save_note() goes into the checkpoint's document; GameSession's load calls
##     wake_at_home), with the way back down still leading to where he went home from. An older save has no note and
##     wakes at its waystone as before.
## Going home is a step within the level (no load), so it is quick; it is held back as fast travel is (enemies close,
## held, mid-blow, dead) and needs the world level.

const REFRESH_S := 1.0
const FADE_S := 0.45
const FADE_COLOUR := Color(0.95, 0.96, 0.98)
const REST_ID := "world.home.hearth"
const REST_LINE := "You rest by your own hearth. Health, stamina and magic are back, and the game is saved."
const HOME_LINE := "You are home, in your castle above the clouds."
const DOWN_LINE := "You go back down to the world."
const HEARTH_PROMPT := "Rest by your hearth"
const DOWN_PROMPT := "Go back down"
const PLINTH_PROMPT := "See the %s trophy"
const WAKE_LINE := "You wake in your castle above the clouds."
## HOME2: the castle's stone once it is his home - a warm, honeyed limestone (castle_stone.gdshader's tint).
const HOME_STONE := Color(0.84, 0.77, 0.67)
const SEEN_PREFIX := "home.trophy_seen."
## Seconds between two trophies' flares when several are new.
const FLARE_GAP_S := 0.7

static var instance: HomeSite = null

var hall: HomeHall = null
var look: HomeLook = null
var sky: HomeSky = null
## True while the home's view is up (set_home_view).
var home_view := false
var spots := {}
## Where go_down puts him (where he went home from); unset: his respawn point.
var return_to := Transform3D()
var has_return := false
var _since := REFRESH_S
var _busy := false
var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null


func _ready() -> void:
	name = "GiantHome"
	instance = self
	look = HomeLook.new()
	add_child(look)
	Events.armour_changed.connect(func(_t: int, _k: String, _id: String) -> void: _since = REFRESH_S)
	Events.flag_changed.connect(_on_flag_changed)
	tick()


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _on_flag_changed(_tick: int, flag_id: String, _value: Variant) -> void:
	if flag_id == GiantHome.FLAG_GIVEN or flag_id.ends_with(".defeated") or flag_id.begins_with("titan.") \
			or flag_id == JackStory.CASTLE_REACHED:
		_since = REFRESH_S


func _process(delta: float) -> void:
	_since += delta
	if _since >= REFRESH_S:
		tick()


## Gives the home once earned, builds the hall in the castle once given, and shows the trophies as they are.
func tick() -> void:
	_since = 0.0
	GiantHome.give_if_earned()
	if not GiantHome.given(WorldState.flags):
		return
	var castle := _castle()
	if castle == null:
		return
	if hall == null or not is_instance_valid(hall):
		var stone: Material = castle.stone_mesh.material_override if castle.stone_mesh != null else null
		if stone is ShaderMaterial:
			(stone as ShaderMaterial).set_shader_parameter("tint", HOME_STONE)
		hall = HomeHall.new(stone)
		add_child(hall)
		sky = HomeSky.new()
		add_child(sky)
		_build_spots()
	var appeared := hall.refresh(WorldState.flags, _equipment())
	var was_home := home_view
	set_home_view(at_home())
	if was_home and home_view:
		# a trophy put back on its plinth while he is home flares as it is set there
		for i in appeared:
			if QuestConditions.truthy(WorldState.flags.get(SEEN_PREFIX + str(hall.plinths[i].titan))):
				hall.flare(i)


## HOME2: the home's view on (he is home: the evening light, the sea of clouds, the hall's trophies and fire moving,
## each trophy he has not seen here yet flaring) or off. Cheap to call again.
func set_home_view(on: bool) -> void:
	if hall == null or not is_instance_valid(hall):
		on = false
	if on != home_view:
		home_view = on
		if look != null:
			look.set_home(on)
		if sky != null:
			sky.set_shown(on)
		_relight_castle_clouds()
		if hall != null and is_instance_valid(hall):
			hall.set_awake(on)
	if on:
		_flare_unseen()


## The castle's own cloud bank and mist lit from the sun as it is now (the evening's at home, the day's away).
func _relight_castle_clouds() -> void:
	var c := _castle()
	if c == null or not is_inside_tree():
		return
	for m: MeshInstance3D in c.clouds:
		if is_instance_valid(m):
			JackClouds.light_from_sun(m.material_override as ShaderMaterial, get_tree())


## Flares each trophy on its plinth he has not seen at home yet, one after another, and marks it seen.
func _flare_unseen() -> void:
	var k := 0
	for i in hall.plinths.size():
		var titan := str(hall.plinths[i].titan)
		if titan == "" or hall.plinths[i].trophy == null or QuestConditions.truthy(WorldState.flags.get(SEEN_PREFIX + titan)):
			continue
		WorldState.set_flag(SEEN_PREFIX + titan, true)
		if k == 0 or not is_inside_tree():
			hall.flare(i)
		else:
			get_tree().create_timer(FLARE_GAP_S * float(k)).timeout.connect(hall.flare.bind(i))
		k += 1


func _castle() -> CloudCastle:
	var site := _beanstalk()
	return site.home_castle() if site != null else null


func _beanstalk() -> BeanstalkSite:
	var parent := get_parent()
	return parent.get_node_or_null("BeanstalkSite") as BeanstalkSite if parent != null else null


static func _equipment() -> Dictionary:
	var eq: Variant = GameSession.expansion.get("equipment")
	return eq if typeof(eq) == TYPE_DICTIONARY else {}


func player() -> GiantPlayer:
	return get_tree().get_first_node_in_group("player") as GiantPlayer if is_inside_tree() else null


# --------------------------------------------------------------------------- going home and back down

## True while the giant stands in his home (on the castle's floor).
func at_home(p: GiantPlayer = null) -> bool:
	if p == null:
		p = player()
	if p == null or not GiantHome.given(WorldState.flags):
		return false
	# (on the castle's plan: HOME3 scales the castle, not its plan)
	var local := JackPlaces.castle_plan(p.global_position)
	return p.global_position.y - JackPlaces.castle_floor_y() > -6.0 and local.x > JackPlaces.CASTLE_MIN.x - 10.0 and local.x < JackPlaces.CASTLE_MAX.x + 10.0 \
		and local.z > JackPlaces.CASTLE_MIN.y - 10.0 and local.z < JackPlaces.CASTLE_MAX.y + 10.0


## Why he cannot go home (or back down) now, in words ("" when he can).
func blocked_reason(p: GiantPlayer = null) -> String:
	if not GiantHome.given(WorldState.flags):
		return GiantHome.NO_HOME
	if p == null:
		p = player()
	if p == null:
		return "There is no giant to travel."
	if _busy:
		return "You are on your way."
	var b := GameSession.travel_blockers("fast_travel")
	return GameSession.blocker_text(b) if not b.is_empty() else ""


## The pause menu's item: "Go back down" while at home, else "Go home".
func menu_label() -> String:
	return DOWN_PROMPT if at_home() else "Go home"


## The pause menu's press: home, or back down. Returns the reason it could not ("" when it went).
func go_home_or_down(p: GiantPlayer = null) -> String:
	if p == null:
		p = player()
	return go_down(p) if at_home(p) else go_home(p)


## Takes him home: he stands in his gate, looking down the hall. Returns why not ("" when he went).
func go_home(p: GiantPlayer) -> String:
	var why := blocked_reason(p)
	if why != "":
		Events.hud_message.emit(why, "warn")
		return why
	if at_home(p):
		Events.hud_message.emit(GiantHome.AT_HOME, "info")
		return ""
	tick()
	return_to = p.global_transform
	has_return = true
	_go(p, arrival(), true)
	return ""


## Takes him back down: to where he went home from, else his respawn point. Returns why not ("" when he went).
func go_down(p: GiantPlayer) -> String:
	var why := blocked_reason(p)
	if why != "":
		Events.hud_message.emit(why, "warn")
		return why
	var t := return_to if has_return else GameSession.respawn_transform(GameSession.respawn_id)
	if not t.origin.is_finite() or t.origin == Vector3.ZERO:
		var foot := JackPlaces.on_ground(JackPlaces.ROOT + Vector3(30.0, 0, 6.0)) + Vector3(0, 0.3, 0)
		t = Transform3D(Basis(Vector3.UP, PI * 0.5), foot)
	has_return = false
	_go(p, t, false)
	return ""


func _go(p: GiantPlayer, t: Transform3D, home: bool) -> void:
	_busy = true
	var drawn := DisplayServer.get_name() != "headless" and is_inside_tree()
	if drawn:
		await _fade_to(1.0)
	if is_instance_valid(p):
		GameSession.place_player(p, t)
		var site := _beanstalk()
		if site != null:
			site.in_castle = home
	_busy = false
	set_home_view(home)
	Events.hud_message.emit(HOME_LINE if home else DOWN_LINE, "info")
	if drawn:
		await _fade_to(0.0)


func _fade_to(alpha: float) -> void:
	if _fade_layer == null:
		_fade_layer = CanvasLayer.new()
		_fade_layer.layer = 90
		_fade_rect = ColorRect.new()
		_fade_rect.color = Color(FADE_COLOUR, 0.0)
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fade_layer.add_child(_fade_rect)
		add_child(_fade_layer)
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", alpha, FADE_S)
	await tw.finished


# --------------------------------------------------------------------------- the hall's places to press E

func _build_spots() -> void:
	var rest := JackSpot.make("home.hearth", HEARTH_PROMPT, 9.0, 44)
	rest.position = hall.hearth_at
	rest.show_fn = func() -> bool: return at_home()
	rest.use_fn = rest_at_home
	_add_spot(rest)
	var down := JackSpot.make("home.way_down", DOWN_PROMPT, 8.0, 44)
	down.position = hall.ring_at
	down.show_fn = func() -> bool: return at_home() and not _busy
	down.use_fn = func(p: GiantPlayer) -> void: go_down(p)
	_add_spot(down)
	for i in hall.plinths.size():
		var titan := str(hall.plinths[i].titan)
		if titan == "":
			continue
		var s := JackSpot.make("home.plinth_%d" % i, PLINTH_PROMPT % GiantHome.plaque_name(
			str(CraftGuide.titan(titan).get("display_name", ""))), 6.5, 42)
		s.position = hall.spot_at(i)
		s.show_fn = func() -> bool: return at_home() and _slain(titan) and not TitanTrophy.of(titan).is_empty()
		s.use_fn = func(p: GiantPlayer) -> void: open_plinth(titan, p)
		_add_spot(s)


func _add_spot(s: JackSpot) -> void:
	add_child(s)
	spots[s.interact_id] = s


static func _slain(titan: String) -> bool:
	for t: Dictionary in ExpansionState.roster():
		if str(t.get("id", "")) == titan:
			return ExpansionState.slain_by_flags(t, WorldState.flags)
	return false


## Rests him at his hearth (SettlementWork.rest: healed, the game saved; his respawn kept).
func rest_at_home(p: GiantPlayer) -> Dictionary:
	var r := SettlementWork.rest(p, REST_ID, "")
	if bool(r.get("ok", false)):
		r["message"] = REST_LINE
	Events.hud_message.emit(str(r.get("message", "")), "good" if bool(r.get("ok", false)) else "warn")
	return r


## The trophy screen for `titan`'s trophy, in hall mode (wear it, or put it back).
func open_plinth(titan: String, p: GiantPlayer = null) -> void:
	Events.ui_screen_requested.emit("trophy", {"titan": titan, "player": p if p != null else player(), "hall": true})


# --------------------------------------------------------------------------- HOME2: a save made at home wakes at home

## What a checkpoint's document keeps of the home (GameSession.snapshot_document merges it into its "checkpoint"):
## {"home": true, "home_return": [x, y, z, yaw]} while he is home (the return: where the way back down leads), {}
## otherwise. Older builds ignore the keys.
static func save_note() -> Dictionary:
	var h := instance
	if h == null or not is_instance_valid(h) or not h.is_inside_tree() or not h.at_home():
		return {}
	var out := {"home": true}
	if h.has_return:
		var o := h.return_to.origin
		out["home_return"] = [o.x, o.y, o.z, h.return_to.basis.get_euler().y]
	return out


## On a load: when the checkpoint `doc` was saved at home and the home is his, he wakes at home (in his gate, looking
## down the hall) and the way back down leads where the save says he came from (else his waystone). True when he
## did. GameSession.on_level_ready calls it after the respawn has placed him.
static func wake_at_home(p: GiantPlayer, doc: Dictionary) -> bool:
	var cp: Variant = doc.get("checkpoint")
	if p == null or typeof(cp) != TYPE_DICTIONARY or not QuestConditions.truthy((cp as Dictionary).get("home")):
		return false
	var h := instance
	if h == null or not is_instance_valid(h) or not GiantHome.given(WorldState.flags):
		return false
	h.tick()
	if h._castle() == null:
		return false
	var back: Variant = (cp as Dictionary).get("home_return")
	h.has_return = false
	if typeof(back) == TYPE_ARRAY and (back as Array).size() == 4:
		var b: Array = back
		var o := Vector3(float(b[0]), float(b[1]), float(b[2]))
		if o.is_finite():
			h.return_to = Transform3D(Basis(Vector3.UP, float(b[3])), o)
			h.has_return = true
	GameSession.place_player(p, arrival())
	var site := h._beanstalk()
	if site != null:
		site.in_castle = true
	h.set_home_view(true)
	Events.hud_message.emit(WAKE_LINE, "info")
	return true


## Where he stands on coming home: in his west gate, looking down the hall.
static func arrival() -> Transform3D:
	var at := JackPlaces.castle_point(JackPlaces.CASTLE_ARRIVE) + Vector3(0, 0.3, 0)
	return Transform3D(Basis(Vector3.UP, -PI * 0.5), at)
