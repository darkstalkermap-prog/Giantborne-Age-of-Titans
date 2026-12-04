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
const JACK_ID := "world.crownmarch.jack"

var stage_shown := -1
var stalk: Node3D = null
var near_mi: MeshInstance3D = null
var far_mi: MeshInstance3D = null
var stump_mi: MeshInstance3D = null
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
var castle: CloudCastle = null
var spots := {}
var in_castle := false
var holding_storm := false

var _since := 0.0
var _anim := ""            ## "" | "grow" | "fell"
var _anim_t := 0.0
var _from_scale := Vector3.ONE
var _frost := 0.0
var _storm_v := 0.0
var _hold_t := 0.0
var _flash_t := 0.0
var _fire_t := 0.0
var _hat_done := false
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
	add_child(pond)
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
	goose_nest.scale = Vector3.ONE * 1.6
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
	var n := Node3D.new()
	n.name = "Millpond"
	var c := JackPlaces.POND
	var r := JackPlaces.POND_RADIUS_M
	# the water stands just under the lowest of its banks
	var level := INF
	for k in 16:
		var a := TAU * float(k) / 16.0
		level = minf(level, JackPlaces.ground_y(c.x + cos(a) * r, c.z + sin(a) * r, c.y))
	level = minf(level, c.y + 0.6) - 0.05
	var water := MeshInstance3D.new()
	water.name = "Water"
	var disc := CylinderMesh.new()
	disc.top_radius = r
	disc.bottom_radius = r * 0.7
	disc.height = 1.4
	disc.radial_segments = 32
	water.mesh = disc
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.2, 0.3, 0.33)
	wm.roughness = 0.08
	wm.metallic = 0.35
	water.material_override = wm
	water.position = Vector3(c.x, level - 0.7, c.z)
	n.add_child(water)
	# a muddy bank and reeds round it
	var mud := JackProps.mat(Color(0.3, 0.25, 0.17), 1.0)
	var reed := JackProps.mat(Color(0.45, 0.52, 0.24), 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var ring := TorusMesh.new()
	ring.inner_radius = r - 0.6
	ring.outer_radius = r + 1.6
	ring.rings = 32
	ring.ring_segments = 6
	var bank := MeshInstance3D.new()
	bank.mesh = ring
	bank.material_override = mud
	bank.position = Vector3(c.x, level - 0.25, c.z)
	bank.scale = Vector3(1.0, 0.35, 1.0)
	n.add_child(bank)
	var blade := CylinderMesh.new()
	blade.top_radius = 0.0
	blade.bottom_radius = 0.06
	blade.height = 2.2
	blade.radial_segments = 4
	blade.rings = 1
	var xforms: Array[Transform3D] = []
	for k in 70:
		var a := rng.randf() * TAU
		if absf(wrapf(a - 0.3, -PI, PI)) < 0.6:
			continue   # the giant's way in, on the side facing the stalk
		var rr := r + rng.randf_range(-0.8, 1.2)
		var gx := c.x + cos(a) * rr
		var gz := c.z + sin(a) * rr
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))).scaled(
			Vector3.ONE * rng.randf_range(0.7, 1.3))
		xforms.append(Transform3D(b, Vector3(gx, JackPlaces.ground_y(gx, gz, level) + 1.0, gz)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = blade
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var reeds := MultiMeshInstance3D.new()
	reeds.name = "Reeds"
	reeds.multimesh = mm
	reeds.material_override = reed
	reeds.visibility_range_end = 220.0
	n.add_child(reeds)
	return n


func _make_storm() -> Node3D:
	var n := Node3D.new()
	n.name = "Storm"
	n.visible = false
	var root_p := JackPlaces.on_ground(JackPlaces.ROOT)
	var cm := ShaderMaterial.new()
	cm.shader = load("res://assets/shaders/jack_cloud.gdshader") as Shader
	cm.set_shader_parameter("dark", 1.0)
	cm.set_shader_parameter("opacity", 0.95)
	n.set_meta("cloud_material", cm)
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 66
	for k in 9:
		var a := TAU * float(k) / 9.0
		var mi := MeshInstance3D.new()
		mi.mesh = sphere
		mi.material_override = cm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = root_p + Vector3(cos(a) * rng.randf_range(30, 70), rng.randf_range(95, 130), sin(a) * rng.randf_range(30, 70))
		mi.scale = Vector3(rng.randf_range(40, 70), rng.randf_range(14, 22), rng.randf_range(40, 70))
		n.add_child(mi)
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
	var carving := JackSpot.make("jack.carving", "Read the carving", 14.0)
	carving.position = JackPlaces.castle_point(JackPlaces.CASTLE_CARVING) + Vector3(-4.0, 0, 0)
	carving.show_fn = func() -> bool: return in_castle and castle != null
	carving.use_fn = func(_p: GiantPlayer) -> void: read_carving()
	carving.effects_fn = func() -> Dictionary: return {"flags": {JackStory.CARVING_READ: true}} \
		if JackStory.chapter_stage(flags(), 7) == "carving" else {}
	_add_spot(carving)
	var gift := JackSpot.make("jack.gift", "Take the old kings' gift", 10.0)
	gift.position = JackPlaces.castle_point(JackPlaces.CASTLE_TABLE)
	gift.show_fn = func() -> bool: return in_castle and castle != null and JackStory.chapter_stage(flags(), 9) == "gift" \
		and not QuestConditions.truthy(flags().get(JackStory.GIFT_TAKEN))
	gift.use_fn = func(_p: GiantPlayer) -> void: take_gift()
	gift.effects_fn = func() -> Dictionary: return {"flags": {JackStory.GIFT_TAKEN: true}}
	_add_spot(gift)
	var down := JackSpot.make("jack.climb_down", "Climb down the beanstalk", 9.0, 45)
	down.position = JackPlaces.castle_point(JackPlaces.CASTLE_ARRIVE)
	down.show_fn = func() -> bool: return in_castle and not _busy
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


func _take_goose(_p: GiantPlayer) -> void:
	WorldState.set_flag(JackStory.GOOSE_FOUND, true)
	_play("sfx.j1.honk", JackPlaces.GOOSE)
	_play("sfx.j1.honk", JackPlaces.NEST, 1.08)
	Events.hud_message.emit("The goose lets you lift her. You carry her home to the nest by the beanstalk.", "info")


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
	await _fade_to(1.0)
	var at := JackPlaces.castle_point(JackPlaces.CASTLE_ARRIVE) + Vector3(0, 0.3, 0)
	_refresh_castle(true)
	GameSession.place_player(p, Transform3D(Basis(Vector3.UP, -PI * 0.5), at))
	in_castle = true
	WorldState.set_flag(JackStory.CASTLE_REACHED, true)
	await _fade_to(0.0)
	_busy = false
	Events.hud_message.emit("You climb up through the cloud, into a hall of the old giant kings.", "info")


func climb_down() -> void:
	var p := player()
	if p == null or _busy:
		return
	_busy = true
	_play("sfx.j1.climb", JackPlaces.castle_point(JackPlaces.CASTLE_ARRIVE))
	await _fade_to(1.0)
	_put_at_foot(p)
	in_castle = false
	await _fade_to(0.0)
	_busy = false


func _put_at_foot(p: GiantPlayer) -> void:
	var g := BeanstalkModel.girth(maxi(stage_shown, 1))
	var at := JackPlaces.on_ground(JackPlaces.ROOT + Vector3(g * 0.5 + 10.0, 0, 6.0)) + Vector3(0, 0.3, 0)
	GameSession.place_player(p, Transform3D(Basis(Vector3.UP, PI * 0.5), at))


func _fade_to(alpha: float) -> void:
	if _fade_layer == null:
		_fade_layer = CanvasLayer.new()
		_fade_layer.layer = 90
		_fade_rect = ColorRect.new()
		_fade_rect.color = Color(0, 0, 0, 0)
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fade_layer.add_child(_fade_rect)
		add_child(_fade_layer)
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
			and Vector2(p.global_position.x - root_p.x, p.global_position.z - root_p.z).length() < 160.0:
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
	goose_nest.visible = JackStory.goose_home(f)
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
	if not _hat_done:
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
	stalk.scale = Vector3.ONE
	_play("sfx.j1.fell", JackPlaces.ROOT + Vector3(0, 10.0, 0))
	_refresh_castle(false)


func _show_stump() -> void:
	_anim = ""
	stalk.visible = false
	stalk.rotation = Vector3.ZERO
	stump_mi.mesh = BeanstalkModel.stump()
	var m := BeanstalkModel.material(0, BeanstalkModel.height(9))
	m.set_shader_parameter("bark_tex", load(BeanstalkModel.BARK))
	stump_mi.material_override = m
	stump_mi.visible = true
	(trunk_body.get_child(0) as CollisionShape3D).disabled = true


func _animate(delta: float) -> void:
	var f := flags()
	# frost and storm ease in and out
	_frost = move_toward(_frost, JackStory.frost(f), delta * 0.25)
	var storm_target := 1.0 if JackStory.storm(f) else 0.0
	_storm_v = move_toward(_storm_v, storm_target, delta * 0.3)
	var scorch := 0.0
	if JackStory.chapter_active(f, 8):
		scorch = 1.0 if not JackStory.fires_alight(f).is_empty() else 0.45
	elif JackStory.chapter_done(f, 8):
		scorch = 0.35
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
	# the goose in the field bobs
	if goose_field.visible:
		JackProps.bob_goose(goose_field, _t)
	if goose_nest.visible:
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
			_anim_t += delta
			var k := clampf(_anim_t / FELL_S, 0.0, 1.0)
			stalk.rotation.z = -1.45 * k * k
			if k >= 1.0:
				_puff(JackPlaces.on_ground(JackPlaces.ROOT) + Vector3(-40, 4, 0), Color(0.5, 0.45, 0.38), 12.0)
				_show_stump()
	# the fires crackle while they burn
	var burning := JackStory.fires_alight(f)
	if not burning.is_empty():
		_fire_t -= delta
		if _fire_t <= 0.0:
			_fire_t = 1.5
			_play("sfx.j1.fire", (fires[burning[0]] as Node3D).global_position + Vector3(0, 1.5, 0))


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
	if want and castle == null:
		castle = CloudCastle.new()
		castle.name = "CloudCastle"
		add_child(castle)
	elif not want and castle != null and not in_castle:
		castle.queue_free()
		castle = null
	if castle != null and castle.horn != null:
		castle.horn.visible = not QuestConditions.truthy(f.get(JackStory.GIFT_TAKEN))


# --------------------------------------------------------------------------- Jack's hat, drips, sounds, puffs

func _try_hat() -> void:
	var e := Sim.get_entity(JACK_ID)
	if e == null:
		return
	var actor := e.get_parent() as Node3D
	if actor == null:
		return
	var skels := actor.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var sk := skels[0] as Skeleton3D
	var bone := sk.find_bone("head")
	if bone < 0:
		return
	var att := BoneAttachment3D.new()
	att.name = "HatMount"
	att.bone_name = "head"
	sk.add_child(att)
	var hat := JackProps.straw_hat()
	att.add_child(hat)
	_hat_done = true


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
