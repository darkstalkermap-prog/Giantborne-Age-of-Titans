class_name JackSpot
extends Interactable
## J1 (docs/systems/J1.md): one of the beanstalk story's places to use with E - the millpond, the sprout, the goose,
## Last Hearth's coal pan, the stalk's foot, the fires, the castle's carving and table. BeanstalkSite and CloudCastle
## make them and give each its rules as callables, so one small class serves them all:
##   show_fn()            -> bool        offered now (the prompt and the E key are there at all)
##   prompt_fn()          -> String      the prompt ("" keeps `prompt`)
##   use_fn(player)                      what E does
##   effects_fn()         -> Dictionary  what using it would change that a quest stage waits on (the "?" mark)
## Every callable may be left empty (always offered, the fixed prompt, nothing done, no effects).

var show_fn := Callable()
var prompt_fn := Callable()
var use_fn := Callable()
var effects_fn := Callable()


func offered(_player: GiantPlayer) -> bool:
	return enabled and (not show_fn.is_valid() or bool(show_fn.call()))


func prompt_text(_player: GiantPlayer) -> String:
	if prompt_fn.is_valid():
		var s := str(prompt_fn.call())
		if s != "":
			return s
	return prompt


func interact(player: GiantPlayer) -> void:
	if use_fn.is_valid() and offered(player):
		use_fn.call(player)


func quest_effects(_player: GiantPlayer) -> Dictionary:
	if not effects_fn.is_valid() or not offered(_player):
		return {}
	var fx: Variant = effects_fn.call()
	return fx if typeof(fx) == TYPE_DICTIONARY else {}


## Makes a spot: id `id`, prompt `text`, reach `radius` (m).
static func make(id: String, text: String, radius: float, priority_value := 40) -> JackSpot:
	var s := JackSpot.new()
	s.interact_id = id
	s.prompt = text
	s.radius_m = radius
	s.priority = priority_value
	s.name = id.validate_node_name()
	return s
