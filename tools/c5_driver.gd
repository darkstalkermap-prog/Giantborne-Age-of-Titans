extends "res://tools/u1_driver.gd"
## C5: the forge screen's stills (docs/systems/C5.md), run by tools/u1_stills.gd with --u1-driver=c5 (same command line
## as U1's; --u1-out=<dir>, --u1-shots=forge_make,...). It stages the U1 giant (u1_driver.gd's _stage), sets a forge
## down beside him and saves one PNG a shot at 1280 x 720: the Make tab with little in the bag, with enough for the
## next titan's charm, a charm pinned (and the HUD's tracker with it), the Weapon and Reforge tabs, and U1's Titans and
## Inventory tabs (the leftovers C5 fixed). Staged, never played.

const C5_SHOTS := ["forge_make", "forge_short", "forge_ready", "forge_pinned", "hud_pinned", "forge_later",
	"forge_weapon", "forge_reforge", "titans", "inventory"]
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
