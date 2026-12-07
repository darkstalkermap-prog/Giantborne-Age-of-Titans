extends Node
## U1: the driver of tools/u1_stills.gd (see there for the command line). It stages a mid-game giant through the game's
## own rules (weapons granted, armour owned and two pieces worn, materials in the bag, a few side quests begun), then
## saves <shot>.png a shot. Staged, never played.

const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES := 24
const PREFIX := "U1_STILLS "
const WEAPONS := ["weapon.sword", "weapon.axe_titan", "weapon.hammer_reinforced", "weapon.oathblade"]
const ARMOUR := ["armour.iron_nasal_helm", "armour.iron_hauberk", "armour.iron_greaves", "armour.iron_war_belt",
	"armour.hide_hooded_mantle", "armour.hide_bracers", "armour.hide_kilt", "armour.quarry_pauldrons",
	"armour.quarry_bracers", "armour.quarry_heart_stone", "armour.kingsfall_helm"]
const WORN := ["armour.iron_nasal_helm", "armour.iron_hauberk"]
const ITEMS := [["item.iron_ingot", 3], ["item.hide", 5], ["item.wood_scrap", 4], ["item.stoneback_slab", 2],
	["item.quarry_iron", 3], ["item.ogre_tusk", 1], ["item.trophy_bone", 2], ["item.amber_sap", 1],
	["item.kings_annals", 1], ["item.storm_tine", 1], ["item.warden_bark", 2], ["item.ogre_hide", 2]]
const SIDE_QUESTS := ["quest.millrace", "quest.stoneback", "quest.barrow_fields", "quest.kingsroad_toll"]
const ALL_SHOTS := ["journal", "journal_done", "settlements", "inventory", "inventory_weapon", "titans", "talents",
	"abilities", "ancestry", "hud", "minimap", "minimap_cost"]

var out_dir := ""
var shots: PackedStringArray = PackedStringArray(ALL_SHOTS)
var _written := PackedStringArray()
var _p: GiantPlayer
var _stack: ScreenStack


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--u1-out="):
			out_dir = arg.substr(9)
		elif arg.begins_with("--u1-shots="):
			shots = arg.substr(11).split(",", false)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://u1_stills")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	_p = get_tree().get_first_node_in_group("player") as GiantPlayer
	_stack = get_tree().get_first_node_in_group(ScreenStack.GROUP) as ScreenStack
	await _frames(120)   # the world's first ring and the loading screen
	_stage()
	await _frames(30)
	for s: String in shots:
		if has_method("_shot_" + s):
			await call("_shot_" + s)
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
		WorldState.add_item(str(it[0]), int(it[1]), "u1_stills")
	for q: String in SIDE_QUESTS:
		Quests.start_quest(q)
	Quests.evaluate_now()


func _save(item: String) -> void:
	await _frames(SETTLE_FRAMES)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_size() != SIZE:
		img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
	var path := out_dir.path_join("%s.png" % item)
	img.save_png(path)
	_written.append(path)


func _player(tab: String) -> PlayerScreen:
	_stack.close_all()
	await _frames(2)
	var ps := _stack.open("player", {"player": _p, "tab": tab}) as PlayerScreen
	await _frames(40)
	return ps


func _shot_journal() -> void:
	var ps := await _player("Journal")
	var j := ps.page("Journal") as JournalScreen
	if j.track_button("quest.stoneback") != null:
		j.track_button("quest.stoneback").grab_focus()
	await _save("journal")


func _shot_journal_done() -> void:
	var ps := await _player("Journal")
	var j := ps.page("Journal") as JournalScreen
	j.select("quest.world_main")
	if j.track_button("quest.world_main") != null:
		j.track_button("quest.world_main").grab_focus()
	await _save("journal_main")


func _shot_settlements() -> void:
	for r: Dictionary in SettlementRules.records():   # (every town of the world found, so the page shows its cards)
		if str(r.get("level", "")) == "level.world":
			WorldState.set_flag(Discovery.discovered_flag(str(r.poi)), true)
	await _player("Settlements")
	await _save("settlements")


func _shot_inventory() -> void:
	var ps := await _player("Inventory")
	var inv := ps.page("Inventory") as InventoryPage
	var c := inv.cell_of("armour.iron_greaves")
	if c != null:
		c.grab_focus()
	await _save("inventory")


func _shot_inventory_weapon() -> void:
	var ps := await _player("Inventory")
	var inv := ps.page("Inventory") as InventoryPage
	var c := inv.cell_of("weapon.axe_titan")
	if c != null:
		c.grab_focus()
	await _save("inventory_weapon")


func _shot_titans() -> void:
	var titans: Dictionary = GameSession.expansion.get("titans", {})   # (one slain, two seen, the rest not yet)
	for pair: Array in [["titan.stoneback", ExpansionState.STATE_SLAIN], ["titan.rootwarden", ExpansionState.STATE_SIGHTED],
			["titan.stormcaller", ExpansionState.STATE_SIGHTED]]:
		var t := ExpansionState.titan_defaults()
		t.state = pair[1]
		titans[pair[0]] = t
	GameSession.expansion["titans"] = titans
	await _player("Titans")
	await _save("titans")


func _shot_talents() -> void:
	await _player("Talents")
	await _save("talents")


func _shot_abilities() -> void:
	await _player("Abilities")
	await _save("abilities")


func _shot_ancestry() -> void:
	_stack.close_all()
	await _frames(2)
	var s := _stack.open("ancestry", {"player": _p})
	await _frames(40)
	if s != null:
		await _save("ancestry")


func _shot_hud() -> void:
	_stack.close_all()
	await _frames(60)
	await _save("hud")


func _minimap() -> HudMinimap:
	return get_tree().root.find_child("Minimap", true, false) as HudMinimap


## The mini-map at its default zoom, zoomed in and out, and with the tracked quest beyond its edge (the rim's arrow).
func _shot_minimap() -> void:
	_stack.close_all()
	await _frames(60)
	var m := _minimap()
	if m == null:
		return
	var tag := "valley" if GameSession.current_level_id() == "level.valley" else "world"
	await _save("minimap_%s" % tag)
	m.set_zoom(0)
	await _save("minimap_%s_zoom_in" % tag)
	m.set_zoom(HudMinimap.ZOOM_M.size() - 1)
	await _save("minimap_%s_zoom_out" % tag)
	m.set_zoom(HudMinimap.DEFAULT_ZOOM)
	for q: String in ["quest.kingsroad_toll", "quest.stoneback", "quest.barrow_fields"]:
		if Quests.track(q):
			await _frames(10)
			if m.objective_on_rim():
				break
	await _save("minimap_%s_rim" % tag)
	Settings.set_value(HudMinimap.ROTATE_SETTING, true, false)
	_p.camera_rig.yaw += 0.9
	await _save("minimap_%s_rotating" % tag)
	Settings.set_value(HudMinimap.ROTATE_SETTING, false, false)


## The mini-map's cost: the frame's draw calls and the HUD's process time with it on and off, the same view (60 frames
## each, medians). Prints U1_MINIMAP_COST {...}.
func _shot_minimap_cost() -> void:
	_stack.close_all()
	await _frames(60)
	var out := {}
	for setting: String in ["medium", "off", "medium", "off"]:
		Settings.set_value(HudMinimap.SETTING, setting, false)
		await _frames(30)
		var calls: Array = []
		var items: Array = []
		for i in 60:
			await RenderingServer.frame_post_draw
			calls.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			items.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
		calls.sort()
		var m := _minimap()
		var t0 := Time.get_ticks_usec()
		for i in 200:
			m.call("_process", 1.0 / 60.0)
		var us := (Time.get_ticks_usec() - t0) / 200.0
		out[setting + "_" + str(out.size())] = {"draw_calls_median": calls[calls.size() / 2], "process_us": us}
	Settings.set_value(HudMinimap.SETTING, "medium", false)
	print("U1_MINIMAP_COST " + JSON.stringify(out))
