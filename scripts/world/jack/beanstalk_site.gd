class_name BeanstalkSite
extends Node3D
## J1 (docs/systems/J1.md): the beanstalk west of Millford and everything of its story the world shows - a runtime node
## of the world level (LevelRoot.RUNTIME_NODES "BeanstalkSite"). It reads WorldState's flags through JackStory and
## keeps the world in step with them: the stalk at its stage (BeanstalkModel's near mesh and far LOD, the trunk's
## collision, a growth animation when a stage is reached in play), the bean patch, the millpond, the fence, the
## woodcutters' camp, the goose in the field and in her nest, Last Hearth's coal pan, the frost, the storm, the fires,
## the cloud castle (CloudCastle) and the ending (the stalk left standing with garlands at its foot, or felled to a
## stump). Its spots (JackSpot) are the errands' actions; stepping on the bean patch presses the beans in.
##
## Nothing here is saved by itself: every state is a flag (JackStory's) or an item, set through WorldState (a save
## keeps them; a load rebuilds the site from them). The site holds no rule a quest needs to finish - a stage waits
## on flags only - so a test can play every chapter by setting what the site would set.

const REFRESH_S := 0.25
const GROW_S := 6.0
const FELL_S := 5.0
const FADE_S := 0.6
## Horizontal reach (m) of the bean patch's step, and of holding the stalk in the storm beyond its girth.
const BEANS_REACH_M := 4.5
const STORM_REACH_M := 14.0
## How near the nest (m, plus most of his height) the goose in his arms is set down in it.
const GOOSE_HOME_M := 6.0
## The goose is animated only while the camera is this near (her props are drawn out to 260 m).
const GOOSE_SEEN_M := 300.0
const JACK_ID := "world.crownmarch.jack"

var stage_shown := -1
var stalk: Node3D = null
var near_mi: MeshInstance3D = null
var far_mi: MeshInstance3D = null
var stump_mi: MeshInstance3D = null
var fallen_mi: MeshInstance3D = null
var bark_mat: ShaderMaterial = null
var leaf_mat: ShaderMaterial = null
var far_tube_mat: ShaderMaterial = null
var far_card_mat: ShaderMaterial = null
var trunk_body: StaticBody3D = null
var patch: Node3D = null
var pond: Node3D = null
var fences: Array = []
var camp: Node3D = null
var goose_field: Node3D = null
var goose_nest: Node3D = null
var coal_pan: Node3D = null
var coal_heap: Node3D = null
var storm: Node3D = null
var fires: Array = []
var garlands: Node3D = null
## Stages 8 and 9: the stalk's top lost in a cloud of its own, high over the castle's.
var cap_cloud: MeshInstance3D = null
var _cap_mat: ShaderMaterial = null
var castle: CloudCastle = null
var spots := {}
## The errands' soft gold marks (JackProps.cue), by what they mark; made when first wanted.
var cues := {}
var in_castle := false
## J1 look pass: the goose in the giant's arms (PlayerHaul's two-handed hold) between the field and her nest.
var carrying_goose := false
var holding_storm := false

var _since := 0.0
var _anim := ""            ## "" | "grow" | "fell"
var _anim_t := 0.0
var _from_scale := Vector3.ONE
var _frost := 0.0
## The frost, storm and scorch last written to the stalk's materials (-1: not yet).
var _look_set := Vector3(-1.0, -1.0, -1.0)
var _storm_v := 0.0
var _hold_t := 0.0
var _flash_t := 0.0
var _fire_t := 0.0
## The instance id of the actor last given Jack's clothes and hat. The director frees Jack when the player walks
## away and later spawns a new actor, so this is the actor dressed, not a once-only latch.
var _dressed_for := 0
var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _busy := false
var _drips: Node3D = null
var _ending_shown := ""
var _t := 0.0


func _ready() -> void:
	name = "BeanstalkSite"
	_build_static()
	Events.flag_changed.connect(_on_flag_changed)
	Events.quest_stage_changed.connect(func(_t2: int, _q: String, _s: String) -> void: _since = REFRESH_S)
	Events.item_added.connect(func(_t2: int, _i: String, _c: int, _w: String) -> void: _since = REFRESH_S)
	Events.item_removed.connect(func(_t2: int, _i: String, _c: int, _w: String) -> void: _since = REFRESH_S)
	refresh(false)


func _on_flag_changed(_tick: int, flag_id: String, _value: Variant) -> void:
	if flag_id.begins_with("jack.") or flag_id.begins_with("quest.jack_") or flag_id.ends_with(".defeated") \
			or flag_id.begins_with("dialogue.woodcutter_boss") or flag_id.begins_with("dialogue.jack"):
		_since = REFRESH_S


static func flags() -> Dictionary:
	return WorldState.flags


func player() -> GiantPlayer:
	return get_tree().get_first_node_in_group("player") as GiantPlayer if is_inside_tree() else null


# --------------------------------------------------------------------------- building

func _build_static() -> void:
	var root_p := JackPlaces.on_ground(JackPlaces.ROOT)
	stalk = Node3D.new()
	stalk.name = "Stalk"
	stalk.position = root_p
	add_child(stalk)
	near_mi = MeshInstance3D.new()
	near_mi.name = "Near"
	stalk.add_child(near_mi)
	far_mi = MeshInstance3D.new()
	far_mi.name = "Far"
	far_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stalk.add_child(far_mi)
	stump_mi = MeshInstance3D.new()
	stump_mi.name = "Stump"
	stump_mi.position = root_p
	stump_mi.visible = false
	add_child(stump_mi)
	fallen_mi = MeshInstance3D.new()
	fallen_mi.name = "Fallen"
	fallen_mi.position = root_p
	fallen_mi.visible = false
	fallen_mi.visibility_range_end = 1400.0
	add_child(fallen_mi)
	bark_mat = BeanstalkModel.material(0, 1.0)
	leaf_mat = BeanstalkModel.material(1, 1.0)
	far_tube_mat = BeanstalkModel.material(0, 1.0)
	far_card_mat = BeanstalkModel.material(2, 1.0)
	trunk_body = StaticBody3D.new()
	trunk_body.name = "Trunk"
	trunk_body.collision_layer = 1
	trunk_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = CylinderShape3D.new()
	trunk_body.add_child(cs)
	stalk.add_child(trunk_body)
	patch = JackProps.bean_patch()
	patch.position = root_p
	add_child(patch)
	pond = _make_pond()
	camp = JackProps.log_pile()
	camp.position = JackPlaces.on_ground(JackPlaces.WOODCUTTERS + Vector3(-6.0, 0, -9.0))
	camp.rotation.y = 0.5
	add_child(camp)
	goose_field = JackProps.goose()
	goose_field.position = JackPlaces.on_ground(JackPlaces.GOOSE)
	goose_field.rotation.y = 2.4
	goose_field.scale = Vector3.ONE * 1.4
	add_child(goose_field)
	goose_nest = JackProps.nest()
	goose_nest.position = JackPlaces.on_ground(JackPlaces.NEST)
	goose_nest.scale = Vector3.ONE * 2.1
	add_child(goose_nest)
	var sitting := JackProps.goose()
	sitting.name = "Sitting"
	sitting.position = Vector3(0, -0.45, 0)
	sitting.scale = Vector3.ONE * 0.85
	sitting.rotation.y = 0.6
	goose_nest.add_child(sitting)
	coal_pan = JackProps.coal_pan()
	coal_pan.position = JackPlaces.on_ground(JackPlaces.HEARTH)
	coal_pan.scale = Vector3.ONE * 1.5
	add_child(coal_pan)
	coal_heap = JackProps.coal_heap()
	add_child(coal_heap)
	storm = _make_storm()
	add_child(storm)
	for i in JackStory.FIRES:
		var f := JackProps.fire()
		f.position = JackPlaces.on_ground(JackPlaces.fire_point(i))
		f.scale = Vector3.ONE * 1.6
		f.visible = false
		add_child(f)
		fires.append(f)
	garlands = _make_garlands(root_p)
	add_child(garlands)
	for node: Node3D in [patch, camp, goose_field, goose_nest, coal_pan, coal_heap]:
		_set_range(node, 260.0)
	for f in fires:
		_set_range(f as Node3D, 450.0)
	_build_spots()


## Every mesh under `node` drawn out to `end_m` only (the small props: a few draw calls near them, none from afar).
static func _set_range(node: Node, end_m: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).visibility_range_end = end_m
	for c in node.get_children():
		_set_range(c, end_m)


func _make_pond() -> Node3D:
	var n := JackPond.new()
	add_child(n)
	var c := JackPlaces.POND
	n.build(c, JackPlaces.POND_RADIUS_M, func(x: float, z: float) -> float: return JackPlaces.ground_y(x, z, c.y))
	return n


func _make_storm() -> Node3D:
	var n := Node3D.new()
	n.name = "Storm"
	n.visible = false
	var root_p := JackPlaces.on_ground(JackPlaces.ROOT)
	# a low slate bank of storm cloud over the stalk (JackClouds, darkened), lit from inside by the lightning
	var cm := JackClouds.material(1.0, 0.97)
	n.set_meta("cloud_material", cm)
	var rng := RandomNumberGenerator.new()
	rng.seed = 66
	var puffs := JackClouds.cumulus(Vector2(root_p.x - 110.0, root_p.z - 100.0), Vector2(root_p.x + 110.0, root_p.z + 100.0),
		root_p.y + 92.0, root_p.y + 150.0, rng, 46, 0.5)
	var bank := MeshInstance3D.new()
	bank.name = "StormBank"
	bank.mesh = JackClouds.bank(puffs, 67)
	bank.material_override = cm
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(bank)
	var rain := JackProps.rain(40.0)
	rain.position = root_p + Vector3(0, 40, 0)
	n.add_child(rain)
	var flash := OmniLight3D.new()
	flash.name = "Flash"
	flash.light_color = Color(0.8, 0.85, 1.0)
	flash.light_energy = 0.0
	flash.omni_range = 220.0
	flash.position = root_p + Vector3(10, 110, 0)
	n.add_child(flash)
	return n


## The ending "standing": poles with streamers and lanterns round the stalk's foot (folk come to see it).
func _make_garlands(root_p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Garlands"
	n.visible = false
	var wood := JackProps.mat(Color(0.45, 0.33, 0.2), 0.9)
	var cloth := [JackProps.mat(Color(0.75, 0.2, 0.15), 0.9), JackProps.mat(Color(0.9, 0.75, 0.25), 0.9),
		JackProps.mat(Color(0.25, 0.4, 0.7), 0.9), JackProps.mat(Color(0.95, 0.93, 0.85), 0.9)]
	var lamp := JackProps.mat(Color(1.0, 0.8, 0.45), 0.5, Color(1.0, 0.7, 0.3), 1.5)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.12
	pole.bottom_radius = 0.15
	pole.height = 7.0
	pole.radial_segments = 6
	var flag := BoxMesh.new()
	flag.size = Vector3(0.05, 0.9, 0.7)
	var ball := SphereMesh.new()
	ball.radius = 0.3
	ball.height = 0.6
	var count := 10
	var rr := 26.0
	var flag_xf: Array = [[], [], [], []]
	for k in count:
		var a := TAU * float(k) / float(count)
		var p := Vector3(root_p.x + cos(a) * rr, 0.0, root_p.z + sin(a) * rr)
		p.y = JackPlaces.ground_y(p.x, p.z, root_p.y)
		var mi := MeshInstance3D.new()
		mi.mesh = pole
		mi.material_override = wood
		mi.position = p + Vector3(0, 3.5, 0)
		mi.visibility_range_end = 400.0
		n.add_child(mi)
		var lm := MeshInstance3D.new()
		lm.mesh = ball
		lm.material_override = lamp
		lm.position = p + Vector3(0, 7.2, 0)
		lm.visibility_range_end = 600.0
		n.add_child(lm)
		# streamers along to the next pole
		var a2 := TAU * float(k + 1) / float(count)
		var q := Vector3(root_p.x + cos(a2) * rr, 0.0, root_p.z + sin(a2) * rr)
		q.y = JackPlaces.ground_y(q.x, q.z, root_p.y)
		for s in 6:
			var f := (float(s) + 0.5) / 6.0
			var at := p.lerp(q, f) + Vector3(0, 6.4 - 1.2 * sin(f * PI), 0)
			(flag_xf[(k + s) % cloth.size()] as Array).append(Transform3D(Basis(Vector3.UP, -a2 + PI * 0.5), at))
	for ci in cloth.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = flag
		var list: Array = flag_xf[ci]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = cloth[ci]
		mmi.visibility_range_end = 400.0
		n.add_child(mmi)
	return n


func _build_spots() -> void:
	var f := JackPlaces.POND
	var to_root := (JackPlaces.ROOT - f) * Vector3(1, 0, 1)
	var pond_spot := JackSpot.make("jack.pond", "Scoop up water", 9.0)
	pond_spot.position = JackPlaces.on_ground(f + to_root.normalized() * (JackPlaces.POND_RADIUS_M - 1.0))
	pond_spot.show_fn = func() -> bool: return JackStory.chapter_stage(flags(), 2) == "water" \
		and not QuestConditions.truthy(flags().get(JackStory.WATER_HELD))
	pond_spot.use_fn = _scoop
	_add_spot(pond_spot)
	var root_spot := JackSpot.make("jack.stalk", "Climb the beanstalk", 7.0, 35)
	root_spot.position = JackPlaces.on_ground(JackPlaces.ROOT)
	root_spot.show_fn = func() -> bool: return root_action() != ""
	root_spot.prompt_fn = root_prompt
	root_spot.use_fn = _use_root
	root_spot.effects_fn = root_effects
	_add_spot(root_spot)
	var goose_spot := JackSpot.make("jack.goose", "Pick up the goose", 7.0)
	goose_spot.position = JackPlaces.on_ground(JackPlaces.GOOSE)
	goose_spot.show_fn = func() -> bool: return JackStory.goose_in_field(flags())
	goose_spot.use_fn = _take_goose
	goose_spot.effects_fn = func() -> Dictionary: return {"flags": {JackStory.GOOSE_FOUND: true}}
	_add_spot(goose_spot)
	var hearth := JackSpot.make("jack.hearth", "Take hot coals", 6.0)
	hearth.position = JackPlaces.on_ground(JackPlaces.HEARTH)
	hearth.show_fn = func() -> bool: return coals_offered()
	hearth.use_fn = _take_coals
	hearth.effects_fn = func() -> Dictionary: return {"items": {JackStory.ITEM_COALS: 1}}
	_add_spot(hearth)
	for i in JackStory.FIRES:
		var fs := JackSpot.make("jack.fire_%d" % (i + 1), "Stamp out the fire", 6.0, 30)
		fs.position = JackPlaces.on_ground(JackPlaces.fire_point(i))
		var idx := i
		fs.show_fn = func() -> bool: return JackStory.fires_alight(flags()).has(idx)
		fs.use_fn = func(_p: GiantPlayer) -> void: stamp_fire(idx)
		fs.effects_fn = func() -> Dictionary: return {"flags": {JackStory.fire_flag(idx): true}}
		_add_spot(fs)
	var carving := JackSpot.make("jack.carving", "Read the carving", 18.0 * JackPlaces.CASTLE_SCALE)
	carving.position = JackPlaces.castle_point(JackPlaces.CASTLE_CARVING + Vector3(-8.0, 0, 0))
	carving.show_fn = func() -> bool: return in_castle and castle != null
	carving.use_fn = func(_p: GiantPlayer) -> void: read_carving()
	carving.effects_fn = func() -> Dictionary: return {"flags": {JackStory.CARVING_READ: true}} \
		if JackStory.chapter_stage(flags(), 7) == "carving" else {}
	_add_spot(carving)
	var gift := JackSpot.make("jack.gift", "Take the old kings' gift", 18.0 * JackPlaces.CASTLE_SCALE)
	gift.position = JackPlaces.castle_point(JackPlaces.CASTLE_TABLE)
	gift.show_fn = func() -> bool: return in_castle and castle != null and JackStory.chapter_stage(flags(), 9) == "gift" \
		and not QuestConditions.truthy(flags().get(JackStory.GIFT_TAKEN))
	gift.use_fn = func(_p: GiantPlayer) -> void: take_gift()
	gift.effects_fn = func() -> Dictionary: return {"flags": {JackStory.GIFT_TAKEN: true}}
	_add_spot(gift)
	var down := JackSpot.make("jack.climb_down", "Climb down the beanstalk", 9.0, 45)
	down.position = JackPlaces.castle_point(JackPlaces.CASTLE_ARRIVE)
	down.show_fn = func() -> bool: return in_castle and not _busy and JackStory.climbable(flags())
	down.use_fn = func(_p: GiantPlayer) -> void: climb_down()
	_add_spot(down)


func _add_spot(s: JackSpot) -> void:
	add_child(s)
	spots[s.interact_id] = s


# --------------------------------------------------------------------------- the stalk's foot: one spot, its errand

## What E at the stalk's foot does now: "water" | "coals" | "storm" | "climb" | "" (nothing).
func root_action() -> String:
	var f := flags()
	if _busy:
		return ""
	if JackStory.chapter_stage(f, 2) == "water" and QuestConditions.truthy(f.get(JackStory.WATER_HELD)):
		return "water"
	if JackStory.chapter_stage(f, 5) == "warm" and WorldState.count_of(JackStory.ITEM_COALS) > 0:
		return "coals"
	if JackStory.storm(f) and JackStory.chapter_stage(f, 6) == "storm" and not holding_storm:
		return "storm"
	if JackStory.climbable(f) and not in_castle:
		return "climb"
	return ""


func root_prompt() -> String:
	match root_action():
		"water":
			return "Water the sprout"
		"coals":
			return "Lay the hot coals at the root"
		"storm":
			return "Hold the beanstalk steady"
	return "Climb the beanstalk"


func root_effects() -> Dictionary:
	match root_action():
		"water":
			return {"flags": {JackStory.SPROUT_WATERED: true}}
		"coals":
			return {"flags": {JackStory.COALS_LAID: true}}
		"climb":
			if JackStory.chapter_stage(flags(), 7) == "climb":
				return {"flags": {JackStory.CASTLE_REACHED: true}}
	return {}


func _use_root(p: GiantPlayer) -> void:
	match root_action():
		"water":
			water_sprout()
		"coals":
			lay_coals()
		"storm":
			holding_storm = true
			_hold_t = 0.0
			Events.hud_message.emit("You brace against the stalk. Hold it steady while the storm blows.", "info")
		"climb":
			climb_up(p)


# --------------------------------------------------------------------------- the errands' actions

func _scoop(p: GiantPlayer) -> void:
	WorldState.set_flag(JackStory.WATER_HELD, true)
	_play("sfx.j1.scoop", JackPlaces.POND)
	Events.hud_message.emit("You scoop up a double handful of the millpond. Carry it to the sprout.", "info")
	_attach_drips(p)


func water_sprout() -> void:
	WorldState.set_flag(JackStory.WATER_HELD, false)
	WorldState.set_flag(JackStory.SPROUT_WATERED, true)
	_play("sfx.j1.pour", JackPlaces.ROOT)
	_puff(JackPlaces.on_ground(JackPlaces.ROOT) + Vector3(0, 0.6, 0), Color(0.7, 0.78, 0.85), 1.0)
	Events.hud_message.emit("The sprout drinks it all and stands up straighter.", "info")
	_clear_drips()


func _take_goose(p: GiantPlayer) -> void:
	WorldState.set_flag(JackStory.GOOSE_FOUND, true)
	_play("sfx.j1.honk", JackPlaces.GOOSE)
	if p != null and p.haul != null and p.haul.take_up("jack_goose", "jack.goose", "goose"):
		# she rides in his arms (the haul's two-handed hold) until he brings her near her nest
		carrying_goose = true
		p.haul.drop_text = "You set the goose down. She waddles off home to her nest by the beanstalk."
		var held := p.get_node_or_null("HaulLoad") as Node3D
		if held != null:
			for c in held.get_children():
				c.queue_free()
			var g := JackProps.goose()
			g.name = "HeldGoose"
			g.scale = Vector3.ONE * 0.5
			g.position = Vector3(0, -0.55, 0.1)
			g.rotation.y = PI * 0.5
			held.add_child(g)
		Events.hud_message.emit("The goose lets you lift her. Carry her home to the nest by the beanstalk.", "info")
		return
	_play("sfx.j1.honk", JackPlaces.NEST, 1.08)
	Events.hud_message.emit("The goose lets you lift her. You carry her home to the nest by the beanstalk.", "info")


## The goose set down in her nest (he brought her near it), or gone home on her own (he put her down elsewhere).
func _goose_home(p: GiantPlayer, by_hand: bool) -> void:
	carrying_goose = false
	if by_hand and p != null and p.haul != null and p.haul.is_carrying():
		p.haul.put_back("home")
	_play("sfx.j1.honk", JackPlaces.NEST, 1.08)
	_puff(JackPlaces.on_ground(JackPlaces.NEST) + Vector3(0, 1.2, 0), Color(0.95, 0.94, 0.9), 1.6)
	if by_hand:
		Events.hud_message.emit("You set her down in the nest. She fluffs up and settles in at once.", "info")


func coals_offered() -> bool:
	var f := flags()
	return JackStory.chapter_stage(f, 5) == "coals" and WorldState.count_of(JackStory.ITEM_COALS) <= 0 \
		and not QuestConditions.truthy(f.get(JackStory.COALS_LAID))


func _take_coals(_p: GiantPlayer) -> void:
	WorldState.add_item(JackStory.ITEM_COALS, 1, "jack.hearth")
	_play("sfx.j1.coals", JackPlaces.HEARTH)
	Events.hud_message.emit("You scoop hot coals into a clay pot. Take them to the frozen beanstalk.", "info")


func lay_coals() -> void:
	WorldState.remove_item(JackStory.ITEM_COALS, 1, "jack.coals_laid")
	WorldState.set_flag(JackStory.COALS_LAID, true)
	_play("sfx.j1.coals", JackPlaces.ROOT)
	_puff(JackPlaces.on_ground(JackPlaces.ROOT) + Vector3(2.0, 1.0, 0), Color(0.85, 0.88, 0.9), 2.0)
	Events.hud_message.emit("The coals hiss in the root's knot. The frost on the leaves begins to melt.", "info")


func stamp_fire(i: int) -> void:
	WorldState.set_flag(JackStory.fire_flag(i), true)
	var at := JackPlaces.on_ground(JackPlaces.fire_point(i))
	_play("sfx.j1.steam", at)
	_puff(at + Vector3(0, 1.0, 0), Color(0.82, 0.82, 0.82), 2.4)
	var left := JackStory.fires_alight(flags()).size()
	Events.hud_message.emit("The fire is out." if left == 0 else "You stamp it out. %s still burning." % ["One fire is", "Two fires are"][clampi(left - 1, 0, 1)], "info")


func read_carving() -> void:
	WorldState.set_flag(JackStory.CARVING_READ, true)
	Events.hud_message.emit("The carving reads: \"%s\"" % CloudCastle.CARVING_TEXT.replace("\n", " "), "info")


func take_gift() -> void:
	WorldState.set_flag(JackStory.GIFT_TAKEN, true)
	_play("sfx.j1.harp", JackPlaces.castle_point(JackPlaces.CASTLE_TABLE))
	Events.hud_message.emit("You lift the horn from the table. The old kings meant it for one of their own.", "info")


# --------------------------------------------------------------------------- the climb

func climb_up(p: GiantPlayer) -> void:
	if p == null or _busy:
		return
	_busy = true
	_play("sfx.j1.climb", JackPlaces.ROOT)
	# the climb: the view rises up the stalk from his shoulder, past the leaves, into the cloud's white
	await _climb_view(p, true)
	var at := JackPlaces.castle_point(JackPlaces.CASTLE_ARRIVE) + Vector3(0, 0.3, 0)
	_refresh_castle(true)
	GameSession.place_player(p, Transform3D(Basis(Vector3.UP, -PI * 0.5), at))
	in_castle = true
	WorldState.set_flag(JackStory.CASTLE_REACHED, true)
	_end_climb_view(p)
	await _fade_to(0.0)
	_busy = false
	Events.hud_message.emit("You climb up through the cloud, into a hall of the old giant kings. The gods mean it for your home.", "info")


func climb_down() -> void:
	var p := player()
	if p == null or _busy:
		return
	_busy = true
	_play("sfx.j1.climb", JackPlaces.castle_point(JackPlaces.CASTLE_ARRIVE))
	await _fade_to(1.0)
	_put_at_foot(p)
	in_castle = false
	# down out of the cloud: the view sinks down the stalk to where he stands
	await _climb_view(p, false)
	_end_climb_view(p)
	await _fade_to(0.0)
	_busy = false


const CLIMB_VIEW_S := 3.2
var _climb_cam: Camera3D = null


## The climb's view: a camera off the stalk's side rising (`up`) from his head to the cloud and fading to its white
## as it enters it, or (down) sinking from under the cloud to his head out of the white. The stalk's own leaves
## brush past it on the way. Skipped where nothing is drawn (headless).
func _climb_view(p: GiantPlayer, up: bool) -> void:
	_fade_colour(Color(0.93, 0.94, 0.96))
	if DisplayServer.get_name() == "headless" or not is_inside_tree() or p.camera_rig == null or p.camera_rig.camera == null:
		await _fade_to(1.0)
		return
	var root := JackPlaces.on_ground(JackPlaces.ROOT)
	var stage := maxi(stage_shown, 1)
	var g := BeanstalkModel.girth(stage)
	var gh := float(p.profile.get("height_m", 10.0))
	var from_dir := Vector3(p.global_position.x - root.x, 0, p.global_position.z - root.z).normalized()
	if from_dir.length_squared() < 0.5:
		from_dir = Vector3(1, 0, 0)
	var top := JackPlaces.castle_floor_y() - 6.0 - root.y
	var tall := BeanstalkModel.height(stage)
	_climb_cam = Camera3D.new()
	_climb_cam.name = "ClimbView"
	_climb_cam.far = 3000.0
	_climb_cam.fov = 62.0
	add_child(_climb_cam)
	_climb_cam.make_current()
	if not up:
		_fade_to(0.0)
	_play("sfx.w1.tree.rustle", root + Vector3(0, gh, 0))
	var t := 0.0
	var faded := false
	var rustled := false
	while t < CLIMB_VIEW_S and is_instance_valid(_climb_cam):
		var k := t / CLIMB_VIEW_S
		var e := k * k * (3.0 - 2.0 * k)
		var h := lerpf(gh * 0.9, top, e if up else 1.0 - e)
		var ax := BeanstalkModel.axis(h, tall)
		var r := BeanstalkModel.girth_at(h, tall, g) * 0.5 + 5.0 + gh * 0.2
		var spin := (e if up else 1.0 - e) * 1.2
		var side := from_dir.rotated(Vector3.UP, spin)
		var at := root + Vector3(ax.x, h, ax.z) + side * r
		var ahead := clampf(h + (30.0 if up else -30.0), 0.0, tall)
		var la := BeanstalkModel.axis(ahead, tall)
		var look := root + Vector3(la.x, ahead + (12.0 if up else -12.0), la.z)
		if not rustled and k > 0.45:
			rustled = true
			_play("sfx.w1.tree.rustle", at, 0.9)
		_climb_cam.global_transform = Transform3D(Basis.looking_at(look - at, Vector3.UP), at)
		if up and not faded and k > 0.72:
			faded = true
			_fade_to(1.0)
		t += minf(get_process_delta_time(), 0.05)
		await get_tree().process_frame
	if up:
		await _fade_to(1.0)


func _end_climb_view(p: GiantPlayer) -> void:
	if _climb_cam != null and is_instance_valid(_climb_cam):
		_climb_cam.queue_free()
	_climb_cam = null
	if p != null and p.camera_rig != null and p.camera_rig.camera != null and p.camera_rig.camera.is_inside_tree():
		p.camera_rig.camera.make_current()


func _put_at_foot(p: GiantPlayer) -> void:
	var g := BeanstalkModel.girth(maxi(stage_shown, 1))
	var at := JackPlaces.on_ground(JackPlaces.ROOT + Vector3(g * 0.5 + 10.0, 0, 6.0)) + Vector3(0, 0.3, 0)
	GameSession.place_player(p, Transform3D(Basis(Vector3.UP, PI * 0.5), at))


func _fade_colour(c: Color) -> void:
	_fade_to_layer()
	_fade_rect.color = Color(c.r, c.g, c.b, _fade_rect.color.a)


func _fade_to_layer() -> void:
	if _fade_layer == null:
		_fade_layer = CanvasLayer.new()
		_fade_layer.layer = 90
		_fade_rect = ColorRect.new()
		_fade_rect.color = Color(0, 0, 0, 0)
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fade_layer.add_child(_fade_rect)
		add_child(_fade_layer)


func _fade_to(alpha: float) -> void:
	_fade_to_layer()
	if not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", alpha, FADE_S)
	await tw.finished


# --------------------------------------------------------------------------- refresh: the world as the flags say

func _process(delta: float) -> void:
	_t += delta
	_since += delta
	if _since >= REFRESH_S:
		_since = 0.0
		refresh(true)
		_poll_player()
	_animate(delta)


func _poll_player() -> void:
	var p := player()
	if p == null:
		return
	var f := flags()
	var root_p := JackPlaces.ROOT
	var flat := Vector2(p.global_position.x - root_p.x, p.global_position.z - root_p.z).length()
	# chapter 1: a giant's foot on the dug patch presses the beans in
	if JackStory.chapter_stage(f, 1) == "beans" and not JackStory.beans_planted(f) and flat <= BEANS_REACH_M \
			and absf(p.global_position.y - root_p.y) < 6.0:
		press_beans()
	# the goose in his arms: set down once he is near her nest; put down anywhere else, she waddles home herself
	if carrying_goose:
		var nest_d := Vector2(p.global_position.x - JackPlaces.NEST.x, p.global_position.z - JackPlaces.NEST.z).length()
		if p.haul == null or not p.haul.is_carrying() or p.haul.load_id != "jack_goose":
			_goose_home(p, false)
		elif nest_d <= GOOSE_HOME_M + float(p.profile.get("height_m", 6.0)) * 0.6:
			_goose_home(p, true)
	# chapter 6: held while the giant stays at the stalk; a second of storm each second
	if holding_storm:
		var reach := BeanstalkModel.girth(maxi(stage_shown, 1)) * 0.5 + STORM_REACH_M
		if flat > reach or not JackStory.storm(f):
			holding_storm = false
			if JackStory.storm(f):
				Events.hud_message.emit("You let go of the stalk. Come back and hold it again.", "warn")
	# the castle: a giant who somehow falls off is put back at the foot
	if in_castle and p.global_position.y < JackPlaces.castle_floor_y() - 25.0:
		in_castle = false
		_put_at_foot(p)
	if not in_castle and p.global_position.y > JackPlaces.castle_floor_y() - 5.0 \
			and Vector2(p.global_position.x - root_p.x, p.global_position.z - root_p.z).length() < 160.0 * JackPlaces.CASTLE_SCALE:
		in_castle = true
	elif in_castle and p.global_position.y < JackPlaces.castle_floor_y() - 5.0:
		in_castle = false


func press_beans() -> void:
	WorldState.set_flag(JackStory.BEANS_PLANTED, true)
	_play("sfx.j1.beans", JackPlaces.ROOT)
	_puff(JackPlaces.on_ground(JackPlaces.ROOT) + Vector3(0, 0.4, 0), Color(0.45, 0.36, 0.26), 2.0)
	Events.hud_message.emit("You press the beans deep into the soft earth.", "info")


## Puts the world in step with the flags. `live`: a change seen in play (the stalk grows, or falls, in an animation);
## false at the start (and after a load): everything as it stands, at once.
func refresh(live := true) -> void:
	var f := flags()
	var stage := JackStory.stalk_stage(f)
	var ending := JackStory.ending(f)
	var felled := ending == JackStory.ENDING_FELLED
	if felled and _ending_shown != JackStory.ENDING_FELLED:
		if live and stage_shown > 0 and _anim != "fell":
			_start_fell()
		elif not live:
			_show_stump()
	_ending_shown = ending
	if not felled and stage != stage_shown:
		var before := stage_shown
		_show_stage(stage)
		if live and before >= 0 and stage > before and before > 0:
			_start_grow(before, stage)
		elif live and before == 0 and stage > 0:
			_start_grow(0, stage)
	elif felled and stage_shown < 0:
		stage_shown = stage
	# the bean patch: until the stalk is up (its print once the beans are in)
	patch.visible = stage <= 1 and not felled
	(patch.get_node("Beans") as Node3D).visible = JackStory.chapter_stage(f, 1) == "beans" and not JackStory.beans_planted(f)
	(patch.get_node("Print") as Node3D).visible = JackStory.beans_planted(f) and stage == 0
	_refresh_fences(f, stage, felled)
	camp.visible = JackStory.woodcutters_here(f)
	goose_field.visible = JackStory.goose_in_field(f)
	goose_nest.visible = JackStory.goose_home(f) and not carrying_goose
	(goose_nest.get_node("Egg") as Node3D).visible = ending == JackStory.ENDING_STANDING
	coal_pan.visible = JackStory.chapter_active(f, 5)
	coal_heap.visible = not felled and (QuestConditions.truthy(f.get(JackStory.COALS_LAID)) or JackStory.chapter_done(f, 5))
	if coal_heap.visible:
		var g := BeanstalkModel.girth(maxi(stage, 1))
		coal_heap.position = JackPlaces.on_ground(JackPlaces.ROOT + Vector3(g * 0.5 + 0.8, 0, -g * 0.4))
	storm.visible = JackStory.storm(f)
	var alight := JackStory.fires_alight(f)
	for i in fires.size():
		(fires[i] as Node3D).visible = alight.has(i)
	garlands.visible = ending == JackStory.ENDING_STANDING
	_refresh_castle(false)
	_refresh_cues(f, stage, felled)
	_try_hat()
	if not QuestConditions.truthy(f.get(JackStory.WATER_HELD)) and _drips != null:
		_clear_drips()


func _show_stage(stage: int) -> void:
	stage_shown = stage
	var h := BeanstalkModel.height(stage)
	var g := BeanstalkModel.girth(stage)
	near_mi.mesh = BeanstalkModel.near(stage)
	far_mi.mesh = BeanstalkModel.far(stage)
	for m: ShaderMaterial in [bark_mat, leaf_mat, far_tube_mat, far_card_mat]:
		m.set_shader_parameter("stalk_height", maxf(h, 1.0))
	if near_mi.mesh != null:
		near_mi.set_surface_override_material(0, bark_mat)
		near_mi.set_surface_override_material(1, leaf_mat)
	if far_mi.mesh != null:
		far_mi.set_surface_override_material(0, far_tube_mat)
		far_mi.set_surface_override_material(1, far_card_mat)
	# the near mesh out to a few hundred metres, the far LOD beyond: the stalk stays in sight across the map
	var near_end := clampf(180.0 + h * 1.6, 120.0, 560.0)
	near_mi.visibility_range_end = near_end if far_mi.mesh != null else 0.0
	near_mi.visibility_range_end_margin = 20.0
	far_mi.visibility_range_begin = near_end
	far_mi.visibility_range_begin_margin = 20.0
	far_mi.visibility_range_end = 0.0
	near_mi.visible = stage > 0
	far_mi.visible = stage >= 3
	near_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if stage >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cyl := (trunk_body.get_child(0) as CollisionShape3D).shape as CylinderShape3D
	trunk_body.process_mode = Node.PROCESS_MODE_INHERIT
	var solid := stage >= 2
	(trunk_body.get_child(0) as CollisionShape3D).disabled = not solid
	cyl.radius = maxf(g * 0.5, 0.1)
	cyl.height = minf(maxf(h, 1.0), 40.0)
	trunk_body.position = Vector3(0, cyl.height * 0.5, 0)
	stalk.visible = true
	stump_mi.visible = false
	fallen_mi.visible = false
	_show_cap(stage)


## The cloud round the top of a stalk taller than the castle's cloud (stages 8 and 9): the top goes up into it.
func _show_cap(stage: int) -> void:
	if cap_cloud != null:
		cap_cloud.queue_free()
		cap_cloud = null
	if stage < 8:
		return
	var h := BeanstalkModel.height(stage)
	var top := BeanstalkModel.axis(h, h)
	var c := Vector2(top.x, top.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + stage
	var w := 70.0 + 10.0 * float(stage - 8)
	var puffs := JackClouds.cumulus(c - Vector2(w, w * 0.8), c + Vector2(w, w * 0.8), h - 55.0, h + 26.0, rng, 30, 0.5)
	if _cap_mat == null:
		_cap_mat = JackClouds.material()
		JackClouds.light_from_sun(_cap_mat, get_tree() if is_inside_tree() else null)
	cap_cloud = MeshInstance3D.new()
	cap_cloud.name = "CapCloud"
	cap_cloud.mesh = JackClouds.bank(puffs, 400 + stage)
	cap_cloud.material_override = _cap_mat
	cap_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cap_cloud.position = stalk.position
	add_child(cap_cloud)


func _start_grow(from_stage: int, to_stage: int) -> void:
	var h0 := BeanstalkModel.height(from_stage)
	var h1 := BeanstalkModel.height(to_stage)
	var g0 := BeanstalkModel.girth(from_stage)
	var g1 := BeanstalkModel.girth(to_stage)
	_from_scale = Vector3(maxf(g0 / g1, 0.05), maxf(h0 / h1, 0.02), maxf(g0 / g1, 0.05))
	stalk.scale = _from_scale
	_anim = "grow"
	_anim_t = 0.0
	_play("sfx.j1.grow", JackPlaces.ROOT + Vector3(0, minf(h1 * 0.3, 30.0), 0))
	if to_stage >= 3:
		_play("sfx.j1.grow", JackPlaces.ROOT + Vector3(0, 4.0, 0), 0.8)


func _start_fell() -> void:
	_anim = "fell"
	_anim_t = 0.0
	if cap_cloud != null:
		cap_cloud.queue_free()
		cap_cloud = null
	stalk.scale = Vector3.ONE
	stalk.basis = Basis()
	_play("sfx.j1.fell", JackPlaces.ROOT + Vector3(0, 10.0, 0))
	_refresh_castle(false)


func _show_stump() -> void:
	_anim = ""
	stalk.visible = false
	stalk.basis = Basis()
	stump_mi.mesh = BeanstalkModel.stump()
	var m := BeanstalkModel.material(0, BeanstalkModel.height(9))
	m.set_shader_parameter("wind", 0.0)
	stump_mi.material_override = m
	stump_mi.visible = true
	if fallen_mi.mesh == null:
		var root_y := JackPlaces.on_ground(JackPlaces.ROOT).y
		var r := JackPlaces.ROOT
		fallen_mi.mesh = BeanstalkModel.fallen(func(x: float, z: float) -> float:
			return JackPlaces.ground_y(r.x + x, r.z + z, root_y) - root_y)
		var bm := BeanstalkModel.material(0, BeanstalkModel.height(9))
		bm.set_shader_parameter("wind", 0.0)
		bm.set_shader_parameter("wither", 0.55)
		var lm := BeanstalkModel.material(1, BeanstalkModel.height(9))
		lm.set_shader_parameter("wind", 0.15)
		lm.set_shader_parameter("wither", 0.8)
		fallen_mi.set_surface_override_material(0, bm)
		fallen_mi.set_surface_override_material(1, lm)
	fallen_mi.visible = true
	(trunk_body.get_child(0) as CollisionShape3D).disabled = true


func _animate(delta: float) -> void:
	var f := flags()
	# frost and storm ease in and out
	_frost = move_toward(_frost, JackStory.frost(f), delta * 0.25)
	var storm_target := 1.0 if JackStory.storm(f) else 0.0
	_storm_v = move_toward(_storm_v, storm_target, delta * 0.3)
	var burning := JackStory.fires_alight(f)
	var scorch := 0.0
	if JackStory.chapter_active(f, 8):
		scorch = 1.0 if not burning.is_empty() else 0.45
	elif JackStory.chapter_done(f, 8):
		scorch = 0.35
	# (they change only while they ease: the four materials are written then, not every frame)
	var look := Vector3(_frost, _storm_v, scorch)
	if look != _look_set:
		_look_set = look
		for m: ShaderMaterial in [bark_mat, leaf_mat, far_tube_mat, far_card_mat]:
			m.set_shader_parameter("frost", _frost)
			m.set_shader_parameter("storm", _storm_v)
			m.set_shader_parameter("scorch", scorch)
	if storm.visible:
		_flash_t -= delta
		var fl := storm.get_node("Flash") as OmniLight3D
		if _flash_t <= 0.0:
			_flash_t = randf_range(3.0, 7.0)
			fl.light_energy = 6.0
			_play("sfx.storm.thunder_far", JackPlaces.ROOT + Vector3(0, 110, 0))
		fl.light_energy = move_toward(fl.light_energy, 0.0, delta * 20.0)
		(storm.get_meta("cloud_material") as ShaderMaterial).set_shader_parameter("flash", fl.light_energy * 0.3)
	if holding_storm:
		_hold_t += delta
		if _hold_t >= 1.0:
			_hold_t -= 1.0
			var held := int(f.get(JackStory.STORM_HELD_S, 0)) + 1
			WorldState.set_flag(JackStory.STORM_HELD_S, held)
			if held >= JackStory.STORM_HOLD_NEED_S:
				holding_storm = false
				_play("sfx.j1.harp", JackPlaces.ROOT + Vector3(0, 60, 0))
				Events.hud_message.emit("The storm passes. High above, a harp is playing.", "info")
			elif held % 5 == 0:
				Events.hud_message.emit("Hold steady... (%d of %d)" % [held, JackStory.STORM_HOLD_NEED_S], "info")
	# the goose in the field wanders a little round her place, waddling, and stops to graze and look about
	# (not while she is out of sight: her props are drawn out to 260 m only)
	if goose_field.visible and _near(JackPlaces.GOOSE):
		_goose_walk(delta)
	if goose_nest.visible and _near(JackPlaces.NEST):
		JackProps.bob_goose(goose_nest.get_node("Sitting") as Node3D, _t, 1.7)
	match _anim:
		"grow":
			_anim_t += delta
			var k := clampf(_anim_t / GROW_S, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - k, 3.0)
			stalk.scale = _from_scale.lerp(Vector3.ONE, e)
			if k >= 1.0:
				_anim = ""
				stalk.scale = Vector3.ONE
		"fell":
			# it topples along BeanstalkModel.FALL_DIR (where the fallen length will lie), slowly, then fast
			_anim_t += delta
			var k := clampf(_anim_t / FELL_S, 0.0, 1.0)
			var fall_axis := Vector3.UP.cross(BeanstalkModel.FALL_DIR).normalized()
			stalk.basis = Basis(fall_axis, 1.5 * k * k * k)
			if k >= 1.0:
				for d: float in [60.0, 140.0]:
					_puff(JackPlaces.on_ground(JackPlaces.ROOT + BeanstalkModel.FALL_DIR * d) + Vector3(0, 4, 0),
						Color(0.5, 0.45, 0.38), 14.0)
				_show_stump()
	# the fires crackle while they burn
	if not burning.is_empty():
		_fire_t -= delta
		if _fire_t <= 0.0:
			_fire_t = 1.5
			_play("sfx.j1.fire", (fires[burning[0]] as Node3D).global_position + Vector3(0, 1.5, 0))


var _goose_a := 0.0


## True when the camera is within GOOSE_SEEN_M of level point `p` (or there is no camera).
func _near(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return true
	var at := to_global(p)
	return Vector2(cam.global_position.x - at.x, cam.global_position.z - at.z).length() < GOOSE_SEEN_M


func _goose_walk(delta: float) -> void:
	var walking := fmod(_t, 14.0) < 6.0
	if walking:
		_goose_a += delta * 0.14
	var c := JackPlaces.GOOSE
	var at := Vector3(c.x + cos(_goose_a) * 3.5, 0.0, c.z + sin(_goose_a) * 3.5)
	at.y = JackPlaces.ground_y(at.x, at.z, c.y)
	goose_field.position = at
	var dir := Vector3(-sin(_goose_a), 0, cos(_goose_a))
	goose_field.rotation.y = atan2(dir.x, dir.z)
	JackProps.waddle_goose(goose_field, _t, walking)


func _refresh_fences(f: Dictionary, stage: int, felled: bool) -> void:
	var want := stage >= 1 and not JackStory.chapter_done(f, 2) and not felled
	if want and fences.is_empty():
		var scene := load("res://scenes/world/palisade_trample.tscn") as PackedScene
		for i in JackStory.FENCES.size():
			var pal := scene.instantiate() as Node3D
			pal.set("world_id", JackStory.FENCES[i])
			var ce := pal.get_node_or_null("CombatEntity")
			if ce != null:
				ce.set("entity_id", JackStory.FENCES[i])
			pal.name = (JackStory.FENCES[i] as String).validate_node_name()
			pal.position = JackPlaces.on_ground(JackPlaces.FENCE[i])
			pal.rotation.y = deg_to_rad(float(JackPlaces.FENCE_YAW_DEG[i]))
			add_child(pal)
			fences.append(pal)
	elif not want and not fences.is_empty():
		for pal: Node in fences:
			pal.queue_free()
		fences.clear()


func _refresh_castle(force: bool) -> void:
	var f := flags()
	var want := JackStory.climbable(f) or force
	if JackStory.felled(f) and _anim != "fell":
		want = false
	if GiantHome.given(f):   # LATE1: the giant's home stays on its cloud, stalk or no stalk
		want = true
	if want and castle == null:
		castle = CloudCastle.new()
		castle.name = "CloudCastle"
		add_child(castle)
	elif not want and castle != null and not in_castle:
		castle.queue_free()
		castle = null
	if castle != null and castle.horn != null:
		castle.horn.visible = not QuestConditions.truthy(f.get(JackStory.GIFT_TAKEN))


## LATE1: the castle as the giant's home (HomeSite): made now if the home is given and it is not up yet.
func home_castle() -> CloudCastle:
	if castle == null and GiantHome.given(flags()):
		_refresh_castle(false)
	return castle


# --------------------------------------------------------------------------- the errands' marks

## The marks wanted now: {key: [where (on the ground, or the castle's floor), radius]} - each thing the current
## errand wants touched, while it wants it.
func cues_wanted(f: Dictionary, stage: int, felled: bool) -> Dictionary:
	var out := {}
	if felled:
		return out
	var root_p := JackPlaces.on_ground(JackPlaces.ROOT)
	var g := BeanstalkModel.girth(maxi(stage, 1))
	if JackStory.chapter_stage(f, 1) == "beans" and not JackStory.beans_planted(f):
		out["beans"] = [root_p, 3.2]
	if (spots["jack.pond"] as JackSpot).offered(null):
		out["pond"] = [(spots["jack.pond"] as JackSpot).position, 5.0]
	var act := root_action()
	if act in ["water", "coals"] or (act == "storm" and not holding_storm):
		out["root"] = [root_p, g * 0.5 + 4.0]
	if JackStory.chapter_stage(f, 2) == "fence":
		for i in JackStory.FENCES.size():
			if not WorldState.is_destroyed(JackStory.FENCES[i]):
				out["fence_%d" % i] = [JackPlaces.on_ground(JackPlaces.FENCE[i]), 4.0]
	if JackStory.goose_in_field(f):
		out["goose"] = [JackPlaces.on_ground(JackPlaces.GOOSE), 4.2]
	if carrying_goose:
		out["nest"] = [JackPlaces.on_ground(JackPlaces.NEST), 4.6]
	if coals_offered():
		out["hearth"] = [JackPlaces.on_ground(JackPlaces.HEARTH), 3.6]
	if JackStory.chapter_active(f, 8):
		for i: int in JackStory.fires_alight(f):
			out["fire_%d" % i] = [JackPlaces.on_ground(JackPlaces.fire_point(i)), 4.6]
	if castle != null and in_castle:
		if JackStory.chapter_stage(f, 7) == "carving" and not QuestConditions.truthy(f.get(JackStory.CARVING_READ)):
			out["carving"] = [JackPlaces.castle_point(JackPlaces.CASTLE_CARVING + Vector3(-9.0, 0, 0)), 9.0 * JackPlaces.CASTLE_SCALE]
		if JackStory.chapter_stage(f, 9) == "gift" and not QuestConditions.truthy(f.get(JackStory.GIFT_TAKEN)):
			out["gift"] = [JackPlaces.castle_point(JackPlaces.CASTLE_TABLE), 17.0 * JackPlaces.CASTLE_SCALE]
	return out


func _refresh_cues(f: Dictionary, stage: int, felled: bool) -> void:
	var want := cues_wanted(f, stage, felled)
	for key: String in cues.keys():
		var c := cues[key] as MeshInstance3D
		if not want.has(key) or not c.position.is_equal_approx(want[key][0]):
			c.queue_free()
			cues.erase(key)
	for key: String in want:
		if cues.has(key):
			continue
		var at: Vector3 = want[key][0]
		var on_floor := key in ["carving", "gift"]
		var c := JackProps.cue(float(want[key][1]), func(x: float, z: float) -> float:
			return 0.0 if on_floor else JackPlaces.ground_y(at.x + x, at.z + z, at.y) - at.y)
		c.name = "Cue_" + key
		c.position = at
		add_child(c)
		cues[key] = c


# --------------------------------------------------------------------------- Jack's hat, drips, sounds, puffs

func _try_hat() -> void:
	var e := Sim.get_entity(JACK_ID)
	if e == null:
		return
	var actor := e.get_parent() as Node3D
	if actor == null:
		return
	if actor.get_instance_id() == _dressed_for:
		return
	var dressed := JackProps.dress_jack(actor)
	if JackProps.put_hat_on(actor) and dressed:
		_dressed_for = actor.get_instance_id()


func _attach_drips(p: GiantPlayer) -> void:
	_clear_drips()
	if p == null:
		return
	var d := JackProps.drips()
	var h := float(GameData.get_record("growth.%02d" % clampi(int(p.growth_stage), 1, 10)).get("height_m", 6.0))
	d.position = Vector3(0, h * 0.5, h * 0.18)
	d.scale = Vector3.ONE * maxf(h / 6.0, 1.0)
	d.emitting = true
	p.add_child(d)
	_drips = d


func _clear_drips() -> void:
	if _drips != null and is_instance_valid(_drips):
		_drips.queue_free()
	_drips = null


func _play(cue: String, at: Vector3, pitch := 1.0) -> void:
	var a := get_node_or_null("/root/Audio")
	if a != null and a.has_method("play"):
		a.call("play", cue, at, {"reason": "j1", "pitch": pitch})


func _puff(at: Vector3, col: Color, radius: float) -> void:
	if not is_inside_tree():
		return
	var p := JackProps.puff(col, radius, 24 if radius < 5.0 else 60)
	p.position = at
	p.scale = Vector3.ONE * maxf(radius / 1.5, 1.0)
	add_child(p)
	get_tree().create_timer(p.lifetime + 0.5).timeout.connect(p.queue_free)
