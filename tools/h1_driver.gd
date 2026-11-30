extends Node
## H1: the driver of tools/h1_stills.gd (see there for the command line). It stages the giant's things through the
## game's own rules (weapons granted, armour pieces owned and two worn, materials and trophies in the bag), then saves
## <item>_<tag>.png a screen or tab, or the film's frames (film/NNNN.png), or the icon sheet. With the player screen
## (ScreenStack.SCREENS["player"], H1) it shoots its tabs; before it, the old screens. Staged, never played: the shots
## show what the screens draw for a mid-game bag.

const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES := 24
const PREFIX := "H1_STILLS "
const WEAPONS := ["weapon.sword", "weapon.axe_titan", "weapon.hammer_reinforced", "weapon.oathblade"]
const ARMOUR := ["armour.iron_nasal_helm", "armour.iron_hauberk", "armour.iron_greaves", "armour.iron_war_belt",
	"armour.hide_hooded_mantle", "armour.hide_bracers", "armour.hide_kilt", "armour.quarry_pauldrons",
	"armour.quarry_bracers", "armour.quarry_heart_stone", "armour.kingsfall_helm"]
const WORN := ["armour.iron_nasal_helm", "armour.iron_hauberk"]
const ITEMS := [["item.iron_ingot", 3], ["item.hide", 5], ["item.wood_scrap", 4], ["item.stoneback_slab", 2],
	["item.quarry_iron", 3], ["item.ogre_tusk", 1], ["item.trophy_bone", 2], ["item.amber_sap", 1],
	["item.kings_annals", 1], ["item.storm_tine", 1], ["item.warden_bark", 2], ["item.ogre_hide", 2]]

var out_dir := ""
var tag := "after"
var _written := PackedStringArray()
var _p: GiantPlayer
var _stack: ScreenStack
var _cursor: Control = null
var _film_n := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--h1-out="):
			out_dir = arg.substr(9)
		elif arg.begins_with("--h1-tag="):
			tag = arg.substr(9)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://h1_stills")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--h1-icons"):
		await _icon_sheet()
		_done()
		return
	_p = get_tree().get_first_node_in_group("player") as GiantPlayer
	_stack = get_tree().get_first_node_in_group(ScreenStack.GROUP) as ScreenStack
	await _frames(120)   # the world's first ring and the loading screen
	_stage()
	await _frames(30)
	if args.has("--h1-film"):
		await _film()
	elif args.has("--h1-perf"):
		await _perf()
	else:
		await _shots()
	_done()


func _done() -> void:
	print(PREFIX + JSON.stringify({"shots": Array(_written)}))
	get_tree().quit(0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _stage() -> void:
	for id: String in WEAPONS:
		_p.equipment.grant_weapon(id)
	var eq := Armour.empty()
	for id: String in ARMOUR:
		Armour.grant(eq, id)
	for id: String in WORN:
		Armour.equip(eq, id)
	GameSession.expansion["equipment"] = eq
	Armour.refresh_player(_p)
	for it: Array in ITEMS:
		WorldState.add_item(str(it[0]), int(it[1]), "h1_stills")


func _shot(item: String) -> void:
	await _frames(SETTLE_FRAMES)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_size() != SIZE:
		img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
	var path := out_dir.path_join("%s_%s.png" % [item, tag])
	img.save_png(path)
	_written.append(path)


func _open(screen_name: String, args := {}) -> UiScreen:
	_stack.close_all()
	await _frames(2)
	args["player"] = _p
	var s := _stack.open(screen_name, args)
	await _frames(40)   # the live giant's model and the layout
	return s


func _nearest_shrine() -> Node:
	var best: Node3D = null
	var d := INF
	for n in get_tree().get_nodes_in_group(Shrine.GROUP):
		var s := n as Node3D
		if s != null and s.global_position.distance_to(_p.global_position) < d:
			d = s.global_position.distance_to(_p.global_position)
			best = s
	return best


func _shots() -> void:
	# (the build before H1 was shot by this tool's first version - the inventory, the Character menu's tabs, the
	# Attributes screen, the journal, the map and the shrine's Talents and Loadout tabs: docs/systems/H1.md)
	await _player_shots()
	# both builds: the shrine, the pause menu and the help overlay
	var shrine := _nearest_shrine()
	if shrine != null:
		var sh := await _open("shrine", {"shrine": shrine}) as ShrineScreen
		await _shot("shrine")

	await _open("pause")
	await _shot("pause_menu")
	_stack.close_all()
	var main := get_tree().current_scene
	var hud: Variant = main.get("hud") if main != null else null
	if hud is Node and (hud as Node).has_method("toggle_help"):
		hud.call("toggle_help")
		await _shot("help")
		hud.call("toggle_help")


func _player_shots() -> void:
	var ps := await _open("player") as PlayerScreen
	var inv := ps.page("Inventory") as InventoryPage
	await _shot("inventory")
	var greaves := inv.cell_of("armour.iron_greaves")
	if greaves != null:
		greaves.grab_focus()
	await _shot("inventory_detail")
	inv.slot_tiles["chest"].grab_focus()
	await _shot("equipment")
	if greaves != null:
		inv.cell_of("armour.iron_greaves").grab_focus()
		inv.press_cell(inv.cell_of("armour.iron_greaves").index)
		inv.slot_tiles["legs"].grab_focus()
	await _shot("inventory_holding")
	inv.cancel_pick()
	inv.set_filter("material")
	await _shot("materials")
	inv.set_filter("all")
	ps.show_tab_named("Character")
	await _shot("character")
	var cp := ps.page("Character") as CharacterPage
	if cp.panel_ui != null:
		cp.panel_ui.add_point("endurance")
		cp.panel_ui.add_point("endurance")
		cp.panel_ui.add_point("strength")
	await _shot("attributes")
	if cp.panel_ui != null:
		cp.panel_ui.reset()
	for pair: Array in [["Talents", "talents"], ["Abilities", "abilities"], ["Titans", "titans"], ["Journal", "journal"],
			["Map", "map"], ["Settlements", "settlements"]]:
		ps.show_tab_named(str(pair[0]))
		await _frames(6)
		await _shot(str(pair[1]))
	_stack.close_all()


# --------------------------------------------------------------------------- the opening's cost

## Opens and closes the player screen five times: the build's ms (PlayerScreen.build_ms), the longest frame of the
## first 30 after it opens and the median frame open and shut (the live giant's cost), on the preset in effect.
func _perf() -> void:
	var out := {"preset": Settings.graphics_quality, "opens": []}
	var shut: Array = []
	for i in 60:
		var t := Time.get_ticks_usec()
		await get_tree().process_frame
		shut.append((Time.get_ticks_usec() - t) / 1000.0)
	for k in 5:
		_stack.close_all()
		await _frames(10)
		var t0 := Time.get_ticks_usec()
		var ps := _stack.open("player", {"player": _p}) as PlayerScreen
		var open_ms := (Time.get_ticks_usec() - t0) / 1000.0
		var frames: Array = []
		for i in 60:
			var t := Time.get_ticks_usec()
			await get_tree().process_frame
			frames.append((Time.get_ticks_usec() - t) / 1000.0)
		var first: Array = frames.slice(0, 30)
		var rest: Array = frames.slice(30)
		rest.sort()
		(out.opens as Array).append({"build_ms": ps.build_ms(), "open_call_ms": open_ms, "first_frame_ms": frames[0],
			"max_first_30_ms": first.max(), "median_open_ms": rest[rest.size() / 2]})
	shut.sort()
	out["median_shut_ms"] = shut[shut.size() / 2]
	_stack.close_all()
	print("H1_PERF " + JSON.stringify(out))


# --------------------------------------------------------------------------- the film

func _film_frame(n := 1) -> void:
	for i in n:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var dir := out_dir.path_join("film")
		DirAccess.make_dir_recursive_absolute(dir)
		img.save_png(dir.path_join("%04d.png" % _film_n))
		_film_n += 1


func _make_cursor() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 128
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_cursor = Cursor.new()
	layer.add_child(_cursor)


## Moves the drawn cursor (and the real one's events) from `a` to `b` over `frames` frames, the left button held when
## `held`.
func _move(a: Vector2, b: Vector2, frames: int, held: bool) -> void:
	for i in frames:
		var t := float(i + 1) / float(frames)
		var pos := a.lerp(b, t)
		var m := InputEventMouseMotion.new()
		m.position = pos
		m.global_position = pos
		m.relative = (b - a) / float(frames)
		m.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
		Input.parse_input_event(m)
		_cursor.position = pos
		await _film_frame()


func _button(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)
	await _film_frame()


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _film_frame()


func _film() -> void:
	_make_cursor()
	_stack.close_all()
	await _film_frame(15)
	await _key(KEY_I)
	await _film_frame(30)
	var ps := _stack.top()
	if ps == null or not ps.has_method("film_points"):
		return
	var pts: Dictionary = ps.call("film_points")
	var start := Vector2(640, 600)
	await _move(start, pts.piece, 12, false)
	await _film_frame(8)
	await _button(pts.piece, true)
	await _move(pts.piece, pts.doll, 24, true)
	await _film_frame(6)
	await _button(pts.doll, false)
	await _film_frame(30)
	pts = ps.call("film_points")
	await _move(pts.doll, pts.cell_a, 14, false)
	await _button(pts.cell_a, true)
	await _move(pts.cell_a, pts.cell_b, 20, true)
	await _button(pts.cell_b, false)
	await _film_frame(24)
	for k: Key in [KEY_E, KEY_E, KEY_E, KEY_E, KEY_E, KEY_E]:
		await _key(k)
		await _film_frame(18)
	await _key(KEY_I)
	await _film_frame(15)


# --------------------------------------------------------------------------- the icon sheet

func _icon_sheet() -> void:
	var ids: Array = IconBook.all_ids()
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.09)
	bg.size = Vector2(SIZE)
	add_child(bg)
	var cols := 12
	var cell := Vector2(106, 88)
	var per_page := cols * 8
	var page := 0
	for start in range(0, ids.size(), per_page):
		for c in bg.get_children():
			c.queue_free()
		for k in range(start, mini(start + per_page, ids.size())):
			var i := k - start
			var at := Vector2(4 + (i % cols) * cell.x, 4 + (i / cols) * cell.y)
			var ic := ItemIcon.of(str(ids[k]))
			ic.position = at + Vector2((cell.x - 52) * 0.5, 0)
			ic.size = Vector2(52, 52)
			bg.add_child(ic)
			var l := UiKit.label(_short(str(ids[k])), 10)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.custom_minimum_size = Vector2(cell.x - 4, 0)
			l.max_lines_visible = 2
			l.position = at + Vector2(0, 53)
			bg.add_child(l)
		await _frames(6)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := out_dir.path_join("icon_sheet_%d_%s.png" % [page, tag])
		img.save_png(path)
		_written.append(path)
		page += 1


static func _short(id: String) -> String:
	var rec := GameData.get_record(id)
	var n := str(rec.get("display_name", ""))
	if n == "":
		n = id.get_slice(".", 1)
	return n


class Cursor:
	extends Control

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(0, 20), Vector2(5, 15), Vector2(9, 24), Vector2(12, 23),
			Vector2(8, 14), Vector2(15, 14)])
		draw_colored_polygon(pts, Color.WHITE)
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, Color.BLACK, 1.5)
