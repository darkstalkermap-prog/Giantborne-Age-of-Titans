extends "res://tools/u1_driver.gd"
## C5: the forge screen's stills (docs/systems/C5.md), run by tools/u1_stills.gd with --u1-driver=c5 (same command line
## as U1's; --u1-out=<dir>, --u1-shots=forge_make,...). It stages the U1 giant (u1_driver.gd's _stage), sets a forge
## down beside him and saves one PNG a shot at 1280 x 720: the Make tab with little in the bag, with enough for the
## next titan's charm, a charm pinned (and the HUD's tracker with it), the Weapon and Reforge tabs, and U1's Titans and
## Inventory tabs (the leftovers C5 fixed). Staged, never played.

const C5_SHOTS := ["forge_make", "forge_short", "forge_ready", "forge_pinned", "hud_pinned", "forge_later",
	"forge_weapon", "forge_reforge", "titans", "inventory", "forge_unfolded", "forge_gear", "forge_filtered", "forge_beaten",
	"next_tracked", "next_valley_quest", "pin_marks", "pin_map", "remains"]
## The fix-up's shots for the remains: near Stoneback's quarry (the shot moves the giant there).
const REMAINS_SHOTS := ["remains"]
const FORGE_SCENE := "res://scenes/world/forge.tscn"

var _forge: Forge


func _ready() -> void:
	shots = PackedStringArray(C5_SHOTS)
	super._ready()


func _forge_screen(tab := "Make") -> ForgeScreen:
	_stack.close_all()
	await _frames(2)
	if _forge == null:
		_forge = (load(FORGE_SCENE) as PackedScene).instantiate() as Forge
		_forge.world_id = "c5_stills.forge"
		_forge.display_name = "Millford's forge"
		_p.get_parent().add_child(_forge)
		_forge.global_position = _p.global_position + Vector3(8, 0, 0)
		await _frames(4)
	var fs := _stack.open("forge", {"forge": _forge, "player": _p, "tab": tab}) as ForgeScreen
	await _frames(30)
	return fs


func _take(item: String) -> void:
	var n := WorldState.count_of(item)
	if n > 0:
		WorldState.remove_item(item, n, "c5_stills")


## The Make tab as the giant first sees it: the next titan, his charm chosen, two hides short.
func _shot_forge_make() -> void:
	CraftGuide.unpin()
	_take("item.hide")
	_take("item.iron_ingot")
	WorldState.add_item("item.hide", 1, "c5_stills")
	await _forge_screen()
	await _save("forge_make")


## A charm with one material short: the red count and where it is found.
func _shot_forge_short() -> void:
	_take("item.hide")
	WorldState.add_item("item.hide", 2, "c5_stills")
	var fs := await _forge_screen()
	fs.row_buttons[0].grab_focus()
	await _save("forge_short")


## Everything there: green ticks and Make lit.
func _shot_forge_ready() -> void:
	WorldState.add_item("item.iron_ingot", 1, "c5_stills")
	var fs := await _forge_screen()
	fs.select(0)
	fs.reforge_button.grab_focus()
	await _save("forge_ready")


## A later titan's charm pinned (Pin lit as Unpin).
func _shot_forge_pinned() -> void:
	var fs := await _forge_screen()
	for k in fs.row_buttons.size():
		if fs.rows_text()[k].begins_with("Frost Charm"):
			fs.select(k)
	fs.press_pin()
	await _frames(10)
	await _save("forge_pinned")


## The HUD with the pin: the tracker says what is still missing and where.
func _shot_hud_pinned() -> void:
	_stack.close_all()
	await _frames(90)
	await _save("hud_pinned")


## Further on: Stoneback has fallen, the Ogre King is next, his remains' gear in the list.
func _shot_forge_later() -> void:
	var t := CraftGuide.titan("titan.stoneback")
	WorldState.set_flag(str(t.get("defeated_flag", "")), true)
	CraftGuide.unpin()
	var fs := await _forge_screen()
	fs.select(0)
	await _save("forge_later")


func _shot_forge_weapon() -> void:
	WorldState.add_item("item.iron_ingot", 2, "c5_stills")
	await _forge_screen("Weapon")
	await _save("forge_weapon")


func _shot_forge_reforge() -> void:
	var fs := await _forge_screen("Reforge")
	fs.select(1)
	await _save("forge_reforge")



# --------------------------------------------------------------------------- C5 fix-up

func _shot_forge_unfolded() -> void:
	var t := CraftGuide.titan("titan.stoneback")
	WorldState.set_flag(str(t.get("defeated_flag", "")), false)
	ForgeScreen.reset_session()
	var fs := await _forge_screen()
	fs.open_all_folds()
	await _frames(4)
	await _save("forge_unfolded")
	ForgeScreen.reset_session()


## The generated gear sets' pieces (Wayfarer, Tanner's, Bonewright, Plate) in the list, one chosen: its picture,
## its cost and its stats.
func _shot_forge_gear() -> void:
	WorldState.add_item("item.homespun", 3, "c5_stills")
	ForgeScreen.reset_session()
	var fs := await _forge_screen()
	fs.open_all_folds()
	await _frames(4)
	for k in fs.row_buttons.size():
		if fs.rows_text()[k].begins_with("Wayfarer's Tunic"):
			fs.select(k)
			fs.row_buttons[k].grab_focus()
	await _frames(10)
	await _save("forge_gear")
	ForgeScreen.reset_session()


func _shot_forge_filtered() -> void:
	WorldState.add_item("item.hide", 6, "c5_stills")
	WorldState.add_item("item.wood_scrap", 2, "c5_stills")
	var fs := await _forge_screen()
	fs.set_only_can_make(true)
	await _frames(4)
	await _save("forge_filtered")
	ForgeScreen.reset_session()


func _shot_forge_beaten() -> void:
	var t := CraftGuide.titan("titan.stoneback")
	WorldState.set_flag(str(t.get("defeated_flag", "")), true)
	var fs := await _forge_screen()
	fs.toggle_fold("beaten")
	await _frames(6)
	await _save("forge_beaten")
	ForgeScreen.reset_session()
	WorldState.set_flag(str(t.get("defeated_flag", "")), false)


func _shot_next_tracked() -> void:
	Quests.start_quest("quest.rootwarden")
	Quests.track("quest.rootwarden")
	await _forge_screen()
	await _save("forge_next_tracked")
	Quests.tracked_quest_id = ""
	WorldState.set_flag(Quests.stage_flag("quest.rootwarden"), "")


## The act-one case: the Valley's main quest leads to the Ogre King, not Stoneback (the roster's first).
## Staged as act one: the Ogre King not yet beaten, the main quest just begun and followed.
func _shot_next_valley_quest() -> void:
	var t := CraftGuide.titan("titan.ogre_king")
	var keep := {}
	for f: String in [str(t.get("defeated_flag", "")), str(t.get("outcome_flag", "")), Quests.stage_flag("quest.main")]:
		if f != "":
			keep[f] = WorldState.get_flag(f, null)
			WorldState.set_flag(f, false if f != Quests.stage_flag("quest.main") else "")
	var done := Quests.done_flag("quest.main")
	var was_done: Variant = WorldState.flags.get(done)
	WorldState.flags.erase(done)   # (a staging tool only: the quest begun afresh)
	Quests.start_quest("quest.main")
	Quests.track("quest.main")
	await _forge_screen()
	await _save("forge_next_valley_quest")
	Quests.tracked_quest_id = ""
	for f: String in keep:
		WorldState.set_flag(f, keep[f] if keep[f] != null else "")
	if was_done != null:
		WorldState.flags[done] = was_done


## The Frost Charm pinned: its rimestone's place on the compass and the mini-map, the distance in the tracker.
func _shot_pin_marks() -> void:
	_take("item.rimestone")
	CraftGuide.pin("recipe.charm_frost")
	_stack.close_all()
	var site := CraftMarks.region_anchor("region.hoarfell")
	var at := _p.global_position
	_p.camera_rig.yaw = -atan2(site.x - at.x, -(site.z - at.z))
	await _frames(90)
	await _save("hud_pin_marks")
	var m := get_tree().root.find_child("Minimap", true, false) as HudMinimap
	if m != null:
		m.set_zoom(HudMinimap.ZOOM_M.size() - 1)
		await _frames(50)
		await _save("hud_pin_marks_zoom_out")
		m.set_zoom(HudMinimap.DEFAULT_ZOOM)


func _shot_pin_map() -> void:
	CraftGuide.pin("recipe.charm_frost")
	_stack.close_all()
	await _frames(2)
	var map := PlayerScreen.open_page(_stack, "map", {"level": GameSession.WORLD_LEVEL_ID}) as MapScreen
	await _frames(30)
	if map != null:
		map.select("material:item.rimestone")
		await _frames(10)
		await _save("map_pin_material")
	_stack.close_all()
	CraftGuide.unpin()


## Stoneback's remains: ready (the glint, the prompt), harvested (not ready: the note without a key), and the map.
func _shot_remains() -> void:
	var t := CraftGuide.titan("titan.stoneback")
	WorldState.set_flag(str(t.get("defeated_flag", "")), true)
	# he and his quarrymen are gone: their encounters never wake
	for f: String in [str(t.get("outcome_flag", "")), EncounterDirector.cleared_flag("encounter.crownmarch_stoneback"),
			EncounterDirector.cleared_flag("encounter.crownmarch_quarrymen")]:
		if f != "":
			WorldState.set_flag(f, true)
	var site: Vector3 = TitanSalvage.site(t).at
	var root := get_tree().get_first_node_in_group(LevelRoot.GROUP) as Node3D
	_stack.close_all()
	_p.global_position = root.global_position + site + Vector3(0, 60, 11)
	await _frames(240)
	var h: float = root.call("height_at", root.global_position + site + Vector3(0, 0, 11)) if root.has_method("height_at") else site.y
	_p.global_position = root.global_position + Vector3(site.x, (h if is_finite(h) else site.y) + 0.5, site.z + 11)
	_p.rotation.y = 0.0
	_p.camera_rig.yaw = 0.0
	WorldState.set_flag(TitanSalvage.last_flag("titan.stoneback"), WanderDirector.clock_s() - TitanSalvage.EVERY_S - 5.0)
	await _frames(120)
	await _save("remains_ready")
	var m := get_tree().root.find_child("Minimap", true, false) as HudMinimap
	if m != null:
		m.set_zoom(0)
		await _frames(50)
		await _save("remains_ready_minimap")
	WorldState.set_flag(TitanSalvage.last_flag("titan.stoneback"), WanderDirector.clock_s() - 20.0)
	await _frames(60)
	await _save("remains_not_ready")
	if m != null:
		m.set_zoom(HudMinimap.DEFAULT_ZOOM)
	var map := PlayerScreen.open_page(_stack, "map", {"level": GameSession.WORLD_LEVEL_ID}) as MapScreen
	await _frames(30)
	if map != null:
		map.select("remains:titan.stoneback")
		map.set_zoom(1)
		await _frames(10)
		await _save("map_remains_not_ready")
	_stack.close_all()
