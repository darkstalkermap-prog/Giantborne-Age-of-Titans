class_name WorldbreakerBoulder
extends Interactable
## F1: a boulder the Worldbreaker threw, lying where it landed (WorldbreakerEnemy.boulders): "[E] Hurl the boulder back
## at him" - a giant of the first giants' height (requires_stage) heaves it up and throws it (WorldbreakerEnemy.
## hurl_boulder: it strikes his face, or his heart when it is bare). Made by WorldbreakerEnemy when a boulder lands, freed
## when it is hurled or crumbles (his record's boulder_keep_s).

var titan: WorldbreakerEnemy = null
var boulder_id := ""


func _init() -> void:
	priority = 30
	prompt = "Hurl the boulder back at him"


func can_interact(_player: GiantPlayer) -> bool:
	return titan != null and is_instance_valid(titan) and titan.entity != null and titan.entity.is_alive() \
		and titan.boulders.has(boulder_id)


func offered(player: GiantPlayer) -> bool:
	return can_interact(player)


func facing_free(_player: GiantPlayer) -> bool:
	return true


func interact(player: GiantPlayer) -> void:
	if can_interact(player):
		titan.hurl_boulder(boulder_id, player)
