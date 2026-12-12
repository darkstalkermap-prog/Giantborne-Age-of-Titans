class_name ChimneySmoke
extends CPUParticles3D
## TOWN1: a town's chimney smoke - one particle system for all of a town's chimneys (its emission points: the
## chimney tops, tools/world/kinds/chimney_smoke.gd), so a whole town's smoke is a single draw call. Thin, pale wisps
## that rise and drift off downwind. The setting "Chimney smoke in towns" (SETTING, on by default) shows or hides it;
## headless it never emits. Presentation only: nothing here reads or changes the simulation. PERF5: far from the giant
## it runs at a quarter of the rate (FarSleep's far particles).

const SETTING := "chimney_smoke"
const TEXT := "Chimney smoke in towns"


func _ready() -> void:
	# PERF5: far from the giant the smoke runs at FarSleep.FAR_PARTICLE_FPS; the town's chimneys spread round its origin
	add_to_group(FarSleep.PARTICLE_GROUP)
	var spread := 0.0
	for p: Vector3 in emission_points:
		spread = maxf(spread, Vector2(p.x, p.z).length())
	set_meta(FarSleep.RADIUS_META, spread)
	if not Settings.changed.is_connected(_on_setting):
		Settings.changed.connect(_on_setting)
	_apply()


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_setting):
		Settings.changed.disconnect(_on_setting)


## True while the setting wants the smoke (an old settings file without the key: on).
static func wanted() -> bool:
	return not Settings.values.has(SETTING) or bool(Settings.get_value(SETTING))


func _apply() -> void:
	var on := wanted() and DisplayServer.get_name() != "headless"
	visible = on
	emitting = on


func _on_setting(key: String) -> void:
	if key == SETTING:
		_apply()
