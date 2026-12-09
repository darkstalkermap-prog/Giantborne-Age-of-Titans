extends HudWidget
class_name HudMinimap
## U1 (the owner: "make a standard mini map to Giantborne theme with all the bells and whistles"; docs/systems/U1.md
## §1.3): the round mini-map in the top-right corner, the quest tracker under it.
##   * The land: the level's map picture (WorldIndex.map_image: the world's), or for a level without one (the Valley) a
##     picture painted once from its districts and roads (valley_image), graded a little darker and warmer, in a circle
##     with an iron-and-bronze rim; the chunks not yet seen (map.seen.<chunk>) under a dark fog. All of it - land, fog,
##     rim, inner shadow - is one shader on one quad: one draw call (MAP_SHADER).
##   * North up by default; with the setting "minimap_rotate" it turns with the camera (the camera's forward up) and an
##     "N" rides the rim. The giant is the white arrow in the middle, pointing where he faces.
##   * The marks, nearest last, all rectangles in the HUD's rectangle batch (HudKit's rules): the places found (bright)
##     and only heard of (dim) - settlements (a house), shrines (a blue diamond), waystones (a standing stone), forges
##     (an anvil), titans' lairs (a red horned mark), camps and the rest (a small square in their compass colour) -, the
##     places not yet found within UNKNOWN_M as an empty grey square (FU1), the people with a quest to give ("!") or to take ("?") in
##     the HUD's gold glyph, the enemies that are aware of the giant within reach as red dots, the map's pin, and the
##     tracked quest's objective as a gold diamond - held on the rim as a gold arrow pointing to it when it lies
##     beyond the map's edge. C5 fix-up: the pinned recipe's missing materials at their nearest known place as a green
##     sack (held on the rim when farther), and the fallen titans' remains as a low heap - glinting when ready, dim
##     when not (CraftMarks.now(), the compass's).
##   * Under the circle the name of the region (the world) or district (the Valley) the giant stands in.
##   * Zoom: ZOOM_M (radius in metres at stage 1-3; a bigger giant sees farther: zoom_radius_m), in and out with the
##     actions "minimap_zoom_in" / "minimap_zoom_out" (= and - ; the pad's LT + R3 / LT + L3), rebindable, in the help.
##   * The setting "minimap" (off | small | medium | large) hides it or sizes it (SIZES_PX); off, the quest tracker
##     moves back up to the corner.
## Cost (measured, docs/systems/U1.md): one draw call for the land and rim, its marks join the HUD's rectangle batch,
## the region's name the small-text batch; nothing is allocated per frame (the places, quest marks and enemies are
## gathered every REFRESH_FRAMES / ENEMY_FRAMES frames into kept arrays; the shader's parameters are set in place).
## Hidden where the level has no world index (the sandbox, the title) and while the HUD is hidden.
## Read API: shown(), radius_px(), radius_m(), zoom_level(), set_zoom(), is_rotating(), region_text(),
## objective_on_rim(), mark_count(), to_minimap(world xz) and layout_controls() ("minimap").

const SETTING := "minimap"
const ROTATE_SETTING := "minimap_rotate"
## The zoom kept in Settings like the size and the turning, so a new level's HUD (a death, a reload, a door) keeps
## it: a number (0 .. ZOOM_M.size() - 1; a float, as JSON reads it back), DEFAULT_ZOOM while none is kept.
const ZOOM_SETTING := "minimap_zoom"
const SIZE_NAMES := ["off", "small", "medium", "large"]
## The circle's diameter (px on a 720 px screen) for each size.
const SIZES_PX := {"small": 140.0, "medium": 176.0, "large": 220.0}
const DEFAULT_SIZE := "medium"
## The map's radius (m) at each zoom, for a giant of stage 1-3; the default zoom is DEFAULT_ZOOM.
const ZOOM_M := [90.0, 180.0, 360.0, 720.0]
const DEFAULT_ZOOM := 1
const RIGHT := 16.0
const TOP := 12.0
## The region's name under the circle: its line's height and the gap under it.
const NAME_H := 18.0
const GAP_BELOW := 8.0
const UNKNOWN_M := 250.0
const REFRESH_FRAMES := 45
const ENEMY_FRAMES := 8
const MAX_ENEMIES := 32
const ENEMY_RANGE := 1.0   ## enemies within the map's radius x this

const PLAYER := Color(1.0, 1.0, 1.0)
const OBJECTIVE := Color(1.0, 0.82, 0.30)
const ENEMY := Color(0.95, 0.24, 0.18)
const PIN := Color(1.0, 0.36, 0.32)
const SHADOW := Color(0.0, 0.0, 0.0, 0.7)
const HOUSE := Color(0.95, 0.85, 0.58)
const SHRINE := Color(0.55, 0.85, 1.0)
const STONE := Color(0.70, 0.72, 0.76)
const ANVIL := Color(0.84, 0.85, 0.88)
const LAIR := Color(0.92, 0.30, 0.24)
const UNKNOWN := Color(0.72, 0.74, 0.78, 0.8)

const MAP_SHADER := """shader_type canvas_item;
uniform sampler2D map_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform vec2 center_m = vec2(0.0);
uniform float radius_m = 140.0;
uniform float heading = 0.0;
uniform vec4 map_rect = vec4(-100.0, -100.0, 200.0, 200.0);
uniform vec4 fog_rect = vec4(0.0, 0.0, 0.0, 0.0);
uniform float rim = 0.075;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = fwidth(r) * 1.5;
	float outer = 1.0 - smoothstep(1.0 - aa, 1.0, r);
	if (outer <= 0.0) { discard; }
	float inner_r = 1.0 - rim;
	float cs = cos(heading);
	float sn = sin(heading);
	vec2 q = vec2(cs * p.x - sn * p.y, sn * p.x + cs * p.y);
	vec2 world = center_m + q * radius_m;
	vec2 muv = (world - map_rect.xy) / map_rect.zw;
	vec3 land = texture(map_tex, muv).rgb;
	float inside = step(0.0, muv.x) * step(0.0, muv.y) * step(muv.x, 1.0) * step(muv.y, 1.0);
	land = mix(vec3(0.10, 0.10, 0.11), land, inside);
	float lum = dot(land, vec3(0.299, 0.587, 0.114));
	land = mix(land, vec3(lum), 0.22) * vec3(0.96, 0.92, 0.84) * 0.86;
	if (fog_rect.z > 0.0) {
		vec2 fuv = (world - fog_rect.xy) / fog_rect.zw;
		float seen = texture(fog_tex, fuv).r;
		float fog_in = step(0.0, fuv.x) * step(0.0, fuv.y) * step(fuv.x, 1.0) * step(fuv.y, 1.0);
		seen = mix(1.0, seen, fog_in);
		land = mix(vec3(0.07, 0.075, 0.09) + land * 0.12, land, seen);
	}
	float shade = smoothstep(inner_r - 0.28, inner_r, r);
	land *= 1.0 - 0.38 * shade;
	// the rim: dark iron with a bronze edge, lit from the upper left
	float ring = smoothstep(inner_r - aa, inner_r, r);
	float lit = 0.5 + 0.5 * dot(normalize(p + vec2(0.0001)), normalize(vec2(-0.6, -0.8)));
	float band = abs((r - inner_r) / rim - 0.5) * 2.0;
	vec3 iron = mix(vec3(0.16, 0.15, 0.14), vec3(0.42, 0.38, 0.32), lit);
	vec3 bronze = mix(vec3(0.42, 0.30, 0.16), vec3(0.86, 0.68, 0.40), lit);
	vec3 rimc = mix(iron, bronze, smoothstep(0.55, 0.95, band));
	vec3 col = mix(land, rimc, ring);
	COLOR = vec4(col, outer * mix(0.93, 1.0, ring));
}
"""

var _map: Control
var _marks: Control
var _name: Label
var _north: Label
var _mat: ShaderMaterial
var _zoom := DEFAULT_ZOOM
var _diameter := 176.0
var _level := "~"
var _bounds := Rect2(-100, -100, 200, 200)
var _grid: Dictionary = {}
var _fog_img: Image
var _fog_tex: ImageTexture
var _fog_count := -1
var _frame := 0
var _center := Vector2.ZERO          ## the giant (level x, z)
var _heading := 0.0                  ## radians clockwise from north (0 north up)
var _facing := Vector2.UP            ## the giant's facing on the map (unit, screen space)
var _places: Array = []              ## [{"pos" Vector2, "kind", "found", "type"}] (REFRESH_FRAMES)
var _unknown := PackedVector2Array() ## places not found yet (REFRESH_FRAMES)
var _quest: Array = []               ## [{"mark", "pos" Vector2}] (REFRESH_FRAMES)
var _materials := PackedVector2Array()   ## C5 fix-up: the pin's materials' places (REFRESH_FRAMES)
var _remains: Array = []             ## C5 fix-up: [{"pos" Vector2, "ready"}] (REFRESH_FRAMES)
var _objectives := PackedVector2Array()
var _enemies := PackedVector2Array()
var _enemy_n := 0
var _pin := Vector2.INF
var _region := ""
var _shown := false
var _rim_objective := false
var _objective_n := 0


func _ready() -> void:
	_zoom = saved_zoom()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map = Control.new()
	_map.name = "Map"
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.anchor_left = 1.0
	_map.anchor_right = 1.0
	_map.draw.connect(_draw_map)
	HudKit.set_z(_map, HudKit.Z_BACK - 1)
	add_child(_map)
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = MAP_SHADER
	_mat.shader = sh
	_map.material = _mat
	_marks = Control.new()
	_marks.name = "Marks"
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.draw.connect(_draw_marks)
	HudKit.set_z(_marks, HudKit.Z_BACK)
	_map.add_child(_marks)
	_name = HudKit.label("", HudKit.SMALL, UiKit.TEXT)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.anchor_left = 1.0
	_name.anchor_right = 1.0
	_name.clip_text = false
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_name)
	_north = HudKit.label("N", HudKit.SMALL, Color(1.0, 0.86, 0.6))
	_north.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_north.custom_minimum_size = Vector2(14, 14)
	_map.add_child(_north)
	_enemies.resize(MAX_ENEMIES)
	_objectives.resize(8)
	_apply_size()
	_set_shown(false)
	Settings.changed.connect(_on_setting)


func _on_setting(key: String) -> void:
	if key == SETTING:
		_apply_size()


## The setting's size ("off", "small", "medium", "large"; an unknown value reads as the default).
static func size_setting() -> String:
	var v := str(Settings.get_value(SETTING))
	return v if SIZE_NAMES.has(v) else DEFAULT_SIZE


static func enabled() -> bool:
	return size_setting() != "off"


## The circle's diameter (px) for the setting (the medium one when off: the layout region keeps its place).
static func diameter_px() -> float:
	return float(SIZES_PX.get(size_setting(), SIZES_PX[DEFAULT_SIZE]))


## The bottom (px from the screen's top) of what the mini-map takes - the circle and the region's name - or 0 when it
## is off: the quest tracker starts under it.
static func bottom_px() -> float:
	if not enabled():
		return 0.0
	return TOP + diameter_px() + NAME_H + GAP_BELOW


func _apply_size() -> void:
	_diameter = diameter_px()
	_map.offset_left = -RIGHT - _diameter
	_map.offset_right = -RIGHT
	_map.offset_top = TOP
	_map.offset_bottom = TOP + _diameter
	_name.offset_left = -RIGHT - _diameter - 20.0
	_name.offset_right = -RIGHT + 4.0
	_name.offset_top = TOP + _diameter + 1.0
	_name.offset_bottom = TOP + _diameter + NAME_H
	_name.custom_minimum_size = Vector2(_diameter + 24.0, 0)
	_map.queue_redraw()


func layout_controls() -> Dictionary:
	return {"minimap": _map}


## U1: the region is the circle and the name under it. OPEN1: the map is off by default now and the quest tracker
## then takes the top right (bottom_px() is 0), so an off map has an empty region there.
func layout_regions(view: Vector2) -> Dictionary:
	if not enabled():
		return {"minimap": Rect2(view.x - RIGHT, TOP, 0.0, 0.0)}
	var d := diameter_px()
	return {"minimap": Rect2(view.x - RIGHT - d - 20.0, TOP, d + 24.0, d + NAME_H)}


# --------------------------------------------------------------------------- state

func _set_shown(on: bool) -> void:
	_shown = on
	_map.visible = on
	_name.visible = on


func shown() -> bool:
	return _shown and _map.is_visible_in_tree()


func radius_px() -> float:
	return _diameter * 0.5


func zoom_level() -> int:
	return _zoom


func set_zoom(level: int) -> void:
	var z := clampi(level, 0, ZOOM_M.size() - 1)
	if z == _zoom:
		return
	_zoom = z
	Settings.set_value(ZOOM_SETTING, float(z))


## The zoom kept in Settings (DEFAULT_ZOOM when none or not a number).
static func saved_zoom() -> int:
	var v: Variant = Settings.get_value(ZOOM_SETTING)
	if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
		return DEFAULT_ZOOM
	return clampi(roundi(float(v)), 0, ZOOM_M.size() - 1)


## The map's radius in metres now: the zoom's, farther for a bigger giant (stage 4 and up: x stage / 3).
func radius_m() -> float:
	return zoom_radius_m(_zoom, _stage())


static func zoom_radius_m(zoom: int, stage: int) -> float:
	return float(ZOOM_M[clampi(zoom, 0, ZOOM_M.size() - 1)]) * maxf(1.0, float(stage) / 3.0)


func _stage() -> int:
	var p := player()
	return p.current_growth_stage() if p != null and p.has_method("current_growth_stage") else 1


static func is_rotating() -> bool:
	return bool(Settings.get_value(ROTATE_SETTING))


func region_text() -> String:
	return _name.text if shown() else ""


## True when the tracked objective lies beyond the map's edge and is drawn as the rim's arrow.
func objective_on_rim() -> bool:
	return _rim_objective and shown()


## The marks drawn now (places, unknowns, quest marks, enemies, the pin, the objectives).
func mark_count() -> int:
	return _places.size() + _unknown.size() + _quest.size() + _enemy_n + (1 if _pin.is_finite() else 0) \
		+ _materials.size() + _remains.size()


## C5 fix-up: the craft marks drawn now: {"materials": [Vector2 (x, z)], "remains": [{"pos", "ready"}]}.
func craft_marks() -> Dictionary:
	return {"materials": Array(_materials), "remains": _remains.duplicate()} if shown() else {"materials": [], "remains": []}


## A level point (x, z) on the circle, px from its centre (screen space), at the current zoom and heading.
func to_minimap(p: Vector2) -> Vector2:
	var d := (p - _center) / radius_m() * radius_px()
	if _heading == 0.0:
		return d
	return d.rotated(-_heading)


func _input(event: InputEvent) -> void:
	if not shown() or event.is_echo():
		return
	var pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
	if pad and not (InputMap.has_action("ability_modifier") and Input.get_action_strength("ability_modifier") >= 0.5):
		return
	for pair: Array in [["minimap_zoom_in", -1], ["minimap_zoom_out", 1]]:
		if InputMap.has_action(str(pair[0])) and event.is_action_pressed(str(pair[0])):
			set_zoom(_zoom + int(pair[1]))
			get_viewport().set_input_as_handled()
			return


func _process(_delta: float) -> void:
	var p := player()
	var idx := Quests.level_index()
	var on := enabled() and p != null and idx != null and p.is_inside_tree() and p.camera_rig != null \
		and (hud == null or hud.visible)
	if on != _shown:
		_set_shown(on)
	if not on:
		return
	if idx.level_id != _level:
		_load_level(idx)
	var offset := level_offset(self)
	var pos := p.global_position - offset
	_center = Vector2(pos.x, pos.z)
	_heading = deg_to_rad(HudCompass.heading_of(p.camera_rig.yaw)) if is_rotating() else 0.0
	var yaw := p.global_rotation.y
	_facing = Vector2(-sin(yaw), -cos(yaw)).rotated(-_heading)
	if _frame % REFRESH_FRAMES == 0:
		_refresh(idx, pos)
	if _frame % ENEMY_FRAMES == 0:
		_gather_enemies(offset)
		_gather_objectives(offset)   # (Quests' objective is worked out afresh on each call: not every frame)
	_frame += 1
	_mat.set_shader_parameter("center_m", _center)
	_mat.set_shader_parameter("radius_m", radius_m())
	_mat.set_shader_parameter("heading", _heading)
	var r := radius_px()
	var north := Vector2(0.0, -(r - 1.0)).rotated(-_heading)
	_north.position = Vector2(r, r) + north - Vector2(7.0, 9.0)
	# (the map's one quad is drawn again only when its size changes: the shader's parameters move the land under it)
	_marks.queue_redraw()


## A level's picture, bounds and fog grid (once per level).
func _load_level(idx: WorldIndex) -> void:
	_level = idx.level_id
	_bounds = MapScreen.map_bounds_for(idx)
	var tex: Texture2D = null
	if idx.map_image != "" and ResourceLoader.exists(idx.map_image):
		tex = load(idx.map_image) as Texture2D
	if tex == null:
		tex = ImageTexture.create_from_image(valley_image(idx, _bounds))
	_mat.set_shader_parameter("map_tex", tex)
	_mat.set_shader_parameter("map_rect", Vector4(_bounds.position.x, _bounds.position.y, _bounds.size.x, _bounds.size.y))
	_grid = Discovery.chunk_grid(_level)
	_fog_count = -1
	if _grid.is_empty():
		_mat.set_shader_parameter("fog_rect", Vector4.ZERO)
		_fog_img = null
	else:
		var n: Vector2i = _grid.grid
		var lo: Vector2i = _grid.get("min", Vector2i.ZERO)
		var s := float(_grid.size)
		var o: Vector2 = _grid.origin
		_fog_img = Image.create(n.x, n.y, false, Image.FORMAT_L8)
		_fog_tex = ImageTexture.create_from_image(_fog_img)
		_mat.set_shader_parameter("fog_tex", _fog_tex)
		_mat.set_shader_parameter("fog_rect", Vector4(o.x + lo.x * s, o.y + lo.y * s, n.x * s, n.y * s))
	_frame = 0


## The Valley's picture (a level without a map image): its districts as earthen fields and its roads as tracks on a
## dark ground, painted once into a 256 px image.
static func valley_image(idx: WorldIndex, bounds: Rect2) -> Image:
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	img.fill(Color(0.21, 0.23, 0.18))
	var k := Vector2(size, size) / bounds.size
	var tones := [Color(0.27, 0.33, 0.22), Color(0.31, 0.33, 0.23), Color(0.29, 0.30, 0.27), Color(0.33, 0.30, 0.23),
		Color(0.26, 0.31, 0.29), Color(0.33, 0.28, 0.25), Color(0.29, 0.32, 0.27)]
	var i := 0
	for d: Variant in idx.districts:
		if typeof(d) != TYPE_DICTIONARY or typeof(d.get("min")) != TYPE_VECTOR2:
			continue
		var a: Vector2 = ((d.min as Vector2) - bounds.position) * k
		var b: Vector2 = ((d.max as Vector2) - bounds.position) * k
		img.fill_rect(Rect2i(Vector2i(a), Vector2i((b - a).max(Vector2.ONE))), tones[i % tones.size()])
		i += 1
	var nodes: PackedVector3Array = idx.road_nodes()
	var edges: PackedInt32Array = idx.road_edges()
	for e in range(edges.size() / 2):
		var a3: Vector3 = nodes[edges[2 * e]]
		var b3: Vector3 = nodes[edges[2 * e + 1]]
		var a := (Vector2(a3.x, a3.z) - bounds.position) * k
		var b := (Vector2(b3.x, b3.z) - bounds.position) * k
		var steps := maxi(1, int(a.distance_to(b)))
		for t in steps + 1:
			var q := a.lerp(b, float(t) / float(steps))
			img.fill_rect(Rect2i(int(q.x) - 1, int(q.y) - 1, 3, 3), Color(0.62, 0.53, 0.38))
	img.generate_mipmaps()
	return img


## Every REFRESH_FRAMES: the places, the unknown ones, the quest marks, the pin, the region's name, the fog.
func _refresh(idx: WorldIndex, pos: Vector3) -> void:
	var flags := WorldState.flags
	_places.clear()
	for e: Dictionary in MapScreen.entries_for(_level, idx, flags):
		_places.append({"pos": e.pos, "kind": str(e.kind), "found": bool(e.found) or bool(e.visited),
			"sealed": bool(e.get("sealed", false))})
	_unknown.resize(0)
	var compass := _compass()
	var pois: Dictionary = compass.call("pois_now") if compass != null else Discovery.poi_table(_level)
	for id: String in pois:
		var info: Dictionary = pois[id]
		var at: Vector3 = info.position
		if not at.is_finite() or Discovery.is_known(flags, id) or str(info.kind) == "secret":
			continue
		if Vector2(at.x - pos.x, at.z - pos.z).length() <= UNKNOWN_M:
			_unknown.append(Vector2(at.x, at.z))
	_quest.clear()
	var marks: Array = compass.call("quest_marks_now") if compass != null else QuestMarks.world_marks(_level)
	for m: Dictionary in marks:
		var at: Vector3 = m.position
		_quest.append({"mark": str(m.mark), "pos": Vector2(at.x, at.z)})
	_pin = Discovery.pin_on(flags, _level)
	var craft := CraftMarks.now()
	if compass == null or str(craft.level) != _level:
		CraftMarks.refresh(_level, pos)
		craft = CraftMarks.now()
	_materials.resize(0)
	for m: Dictionary in craft.materials:
		var at: Vector3 = m.position
		_materials.append(Vector2(at.x, at.z))
	_remains.clear()
	for r: Dictionary in craft.remains:
		var at: Vector3 = r.position
		_remains.append({"pos": Vector2(at.x, at.z), "ready": bool(r.ready)})
	var name := JournalScreen.place_name(pos, idx)
	if name != _name.text:
		_name.text = name
	_update_fog(flags)


func _compass() -> Node:
	if hud == null:
		return null
	for c in hud.get_children():
		if c is HudCompass:
			return c
	return null


func _update_fog(flags: Dictionary) -> void:
	if _fog_img == null:
		return
	var n: Vector2i = _grid.grid
	var lo: Vector2i = _grid.get("min", Vector2i.ZERO)
	var count := 0
	for z in n.y:
		for x in n.x:
			if QuestConditions.truthy(flags.get(Discovery.seen_flag("c%d_%d" % [lo.x + x, lo.y + z]))):
				count += 1
	if count == _fog_count:
		return
	_fog_count = count
	for z in n.y:
		for x in n.x:
			var seen := QuestConditions.truthy(flags.get(Discovery.seen_flag("c%d_%d" % [lo.x + x, lo.y + z])))
			_fog_img.set_pixel(x, z, Color(1, 1, 1) if seen else Color(0, 0, 0))
	_fog_tex.update(_fog_img)


## Every ENEMY_FRAMES: the enemies aware of the giant within the map, into the kept array.
func _gather_enemies(offset: Vector3) -> void:
	_enemy_n = 0
	var reach := radius_m() * ENEMY_RANGE
	for n in get_tree().get_nodes_in_group("enemies"):
		if _enemy_n >= MAX_ENEMIES:
			break
		var enemy := n as Node3D
		if enemy == null or not enemy.is_inside_tree():
			continue
		var e: Variant = enemy.get("entity")
		if e is CombatEntity and not (e as CombatEntity).is_alive():
			continue
		var brain: Variant = enemy.get("brain")
		if brain == null or not (brain is Object) or not ("aware" in brain) or not bool(brain.get("aware")):
			continue
		var at := enemy.global_position - offset
		var q := Vector2(at.x, at.z)
		if q.distance_to(_center) <= reach:
			_enemies[_enemy_n] = q
			_enemy_n += 1


func _gather_objectives(offset: Vector3) -> void:
	_objective_n = 0
	if not Quests.is_active():
		return
	var o := Quests.tracked_objective_memo()
	var positions: Variant = o.get("positions", [])
	if typeof(positions) == TYPE_ARRAY and (positions as Array).size() > 1:
		for v: Variant in positions:
			if _objective_n < _objectives.size() and typeof(v) == TYPE_VECTOR3 and (v as Vector3).is_finite():
				var w := (v as Vector3) - offset
				_objectives[_objective_n] = Vector2(w.x, w.z)
				_objective_n += 1
	if _objective_n == 0:
		var pv: Variant = o.get("position", Vector3.INF)
		if typeof(pv) == TYPE_VECTOR3 and (pv as Vector3).is_finite():
			var w := (pv as Vector3) - offset
			_objectives[0] = Vector2(w.x, w.z)
			_objective_n = 1


# --------------------------------------------------------------------------- drawing

func _draw_map() -> void:
	# the shader paints the land, the fog and the rim over this one quad
	_map.draw_rect(Rect2(Vector2.ZERO, _map.size), Color.WHITE)


func _draw_marks() -> void:
	var r := radius_px()
	var c := Vector2(r, r)
	var inner := r * (1.0 - 0.075) - 4.0
	for pl: Dictionary in _places:
		var s := to_minimap(pl.pos)
		if s.length() > inner:
			continue
		_draw_place(c + s, str(pl.kind), bool(pl.found), bool(pl.sealed))
	for u: Vector2 in _unknown:
		var s := to_minimap(u)
		if s.length() <= inner:
			HudKit.draw_unknown_place(_marks, c + s, 4.0, UNKNOWN)   # FU1: an empty square, not a grey "?"
	if _pin.is_finite():
		var s := to_minimap(_pin)
		if s.length() <= inner:
			_marks.draw_rect(Rect2(c.x + s.x - 1.0, c.y + s.y - 1.0, 2.0, 8.0), Color(0.1, 0.05, 0.05))
			HudKit.draw_diamond(_marks, c + s + Vector2(0, -3), 5.0, PIN)
	for rm: Dictionary in _remains:
		var s := to_minimap(rm.pos)
		if s.length() <= inner:
			HudCompass.draw_heap(_marks, c + s, CraftMarks.REMAINS, bool(rm.ready))
	for mp: Vector2 in _materials:
		var s := to_minimap(mp)
		if s.length() > inner:
			s = s.normalized() * (inner - 3.0)   # held on the rim, the way to it
		HudCompass.draw_sack(_marks, c + s, CraftMarks.MATERIAL)
	for i in _enemy_n:
		var s := to_minimap(_enemies[i])
		if s.length() <= inner:
			_marks.draw_rect(Rect2(c + s - Vector2(3.5, 3.5), Vector2(7, 7)), SHADOW)
			_marks.draw_rect(Rect2(c + s - Vector2(2.5, 2.5), Vector2(5, 5)), ENEMY)
	for q: Dictionary in _quest:
		var s := to_minimap(q.pos)
		if s.length() <= inner:
			HudQuestGiverMarks.draw_glyph(_marks, str(q.mark), c + s + Vector2(0, 7), 14.0)
	_rim_objective = false
	for i in _objective_n:
		var s := to_minimap(_objectives[i])
		if s.length() <= inner:
			HudKit.draw_diamond(_marks, c + s, 8.0, SHADOW)
			HudKit.draw_diamond(_marks, c + s, 6.0, OBJECTIVE)
		else:
			_rim_objective = true
			var d := s.normalized()
			HudKit.draw_pointer(_marks, c + d * (inner + 4.0), d, 22.0, 15.0, SHADOW)
			HudKit.draw_pointer(_marks, c + d * (inner + 2.0), d, 18.0, 11.0, OBJECTIVE)
	# the giant: a white arrow with a dark edge, pointing where he faces
	var f := _facing
	HudKit.draw_pointer(_marks, c + f * 9.0, f, 20.0, 15.0, SHADOW)
	HudKit.draw_pointer(_marks, c + f * 7.5, f, 16.0, 11.0, PLAYER)


func _draw_place(s: Vector2, kind: String, found: bool, sealed: bool) -> void:
	var a := 1.0 if found else 0.5
	match kind:
		"settlement":
			# a house: walls and a pitched roof
			_marks.draw_rect(Rect2(s.x - 6.0, s.y - 3.0, 12.0, 9.0), SHADOW)
			HudKit.draw_diamond(_marks, s + Vector2(0, -3.0), 7.0, SHADOW)
			_marks.draw_rect(Rect2(s.x - 4.5, s.y - 2.0, 9.0, 7.0), Color(HOUSE.r, HOUSE.g, HOUSE.b, a))
			HudKit.draw_diamond(_marks, s + Vector2(0, -3.0), 5.5, Color(0.70, 0.36, 0.22, a))
			_marks.draw_rect(Rect2(s.x - 1.0, s.y + 1.0, 2.0, 4.0), Color(0.15, 0.1, 0.08, a))
		"shrine":
			HudKit.draw_diamond(_marks, s, 7.0, SHADOW)
			HudKit.draw_diamond(_marks, s, 5.0, Color(SHRINE.r, SHRINE.g, SHRINE.b, a))
		"waystone":
			_marks.draw_rect(Rect2(s.x - 4.0, s.y - 7.0, 8.0, 13.0), SHADOW)
			_marks.draw_rect(Rect2(s.x - 2.5, s.y - 5.5, 5.0, 10.0), Color(STONE.r, STONE.g, STONE.b, a))
			_marks.draw_rect(Rect2(s.x - 2.5, s.y - 2.5, 5.0, 2.0), Color(SHRINE.r, SHRINE.g, SHRINE.b, a))
		"forge":
			_marks.draw_rect(Rect2(s.x - 6.0, s.y - 5.0, 12.0, 10.0), SHADOW)
			_marks.draw_rect(Rect2(s.x - 5.0, s.y - 3.0, 10.0, 2.5), Color(ANVIL.r, ANVIL.g, ANVIL.b, a))
			_marks.draw_rect(Rect2(s.x - 1.5, s.y - 1.0, 3.0, 3.0), Color(ANVIL.r, ANVIL.g, ANVIL.b, a))
			_marks.draw_rect(Rect2(s.x - 4.0, s.y + 2.0, 8.0, 2.0), Color(ANVIL.r, ANVIL.g, ANVIL.b, a))
			_marks.draw_rect(Rect2(s.x - 1.5, s.y - 5.0, 3.0, 2.0), Color(1.0, 0.6, 0.25, a))
		"lair", "boss":
			# a titan's lair: a red mark with two horns
			_marks.draw_rect(Rect2(s.x - 5.5, s.y - 4.5, 11.0, 10.0), SHADOW)
			_marks.draw_rect(Rect2(s.x - 4.0, s.y - 3.0, 8.0, 7.0), Color(LAIR.r, LAIR.g, LAIR.b, a))
			_marks.draw_rect(Rect2(s.x - 5.5, s.y - 7.5, 2.5, 5.0), Color(LAIR.r, LAIR.g, LAIR.b, a))
			_marks.draw_rect(Rect2(s.x + 3.0, s.y - 7.5, 2.5, 5.0), Color(LAIR.r, LAIR.g, LAIR.b, a))
			_marks.draw_rect(Rect2(s.x - 2.0, s.y - 1.0, 1.5, 1.5), Color(0.1, 0.02, 0.02, a))
			_marks.draw_rect(Rect2(s.x + 0.5, s.y - 1.0, 1.5, 1.5), Color(0.1, 0.02, 0.02, a))
		_:
			if sealed:
				_marks.draw_rect(Rect2(s.x - 3.5, s.y - 3.5, 7.0, 7.0), SHADOW)
				_marks.draw_rect(Rect2(s.x - 2.5, s.y - 2.5, 5.0, 5.0), Color(0.78, 0.68, 1.0, a))
				return
			var col: Color = HudCompass.KIND_COLORS.get(kind, Color(0.8, 0.8, 0.8))
			_marks.draw_rect(Rect2(s.x - 3.5, s.y - 3.5, 7.0, 7.0), SHADOW)
			_marks.draw_rect(Rect2(s.x - 2.5, s.y - 2.5, 5.0, 5.0), Color(col.r, col.g, col.b, a))
