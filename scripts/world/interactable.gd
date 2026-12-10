class_name Interactable
extends Node3D
## Something the giant can use with the interact key (E / pad X): shrines, weapon racks,
## pickups, the forge, talkers (plan §2.7.4). PlayerInteract finds the best one around the
## player every few ticks; the HUD shows "[E] <prompt>" for it; pressing E calls interact(),
## or shows blocked_reason() as a warning when can_interact() is false.
##
## Subclasses override the four methods below; the defaults make a plain, always-usable node.
## Group "interactables": joined in _notification (which runs for every class of the
## hierarchy), so subclasses need no super() calls in _init or _ready.

## Stable id reported in Events.interacted (quests, tutorial, bot).
@export var interact_id := ""
## Verb shown after the key, e.g. "Talk", "Rest", "Take the club".
@export var prompt := "Interact"
## Horizontal reach from the player's capsule edge, in metres.
@export var radius_m := 3.5
## Lower wins when several are in reach (then the nearest).
@export var priority := 50
## Disabled interactables are ignored entirely (no prompt, no E).
@export var enabled := true
## P26 (plan M6-M9 §2.9): the growth stage the giant needs to use this (0 = any) - a ledge only a
## stage-6 giant reaches. Below it PlayerInteract shows stage_reason() and emits size_gate_blocked
## instead of calling interact().
@export var requires_stage := 0
## The refusal below requires_stage ("" = "Out of reach. Grow to stage N.").
@export var stage_message := ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE:
		add_to_group("interactables")


func can_interact(_player: GiantPlayer) -> bool:
	return true


## The priority PlayerInteract ranks this by now (lower wins): `priority`, unless a subclass says
## otherwise (M8 gate fix-up 1: a reward rack whose reward is ready outranks a talker, RewardRack).
func priority_for(_player: GiantPlayer) -> int:
	return priority


## P26: "" when a giant of `stage` may use this, else its refusal (requires_stage).
func stage_reason(stage: int) -> String:
	if requires_stage <= 0 or stage >= requires_stage:
		return ""
	# FIX1: plain words, no stage number
	return TextUtil.plain_growth(stage_message) if stage_message != "" else "Out of reach. Grow bigger."


## Fix (council): false when this is no candidate at all right now (no prompt, no E) although enabled - read live,
## so a save loaded under it or a flag set quietly is seen at once (StoneThrone: taken, before act two begins).
func offered(_player: GiantPlayer) -> bool:
	return true


## Fix (council): true when the giant need not face this to use it (PlayerInteract's front rule is skipped; the reach
## still holds) - StoneThrone while it opens the rim council: the oath-holders gather round the throne.
func facing_free(_player: GiantPlayer) -> bool:
	return false


## Shown as a warning when E is pressed while can_interact() is false.
func blocked_reason(_player: GiantPlayer) -> String:
	return ""


func prompt_text(_player: GiantPlayer) -> String:
	return prompt


func interact(_player: GiantPlayer) -> void:
	pass


## H6 (the owner: "?" when a quest's stage is handed in, also away from a conversation): what using this now would
## change that a quest's stage may wait on - {"flags": {id: value}, "items": {item id: count}, "destroyed": [world
## id]} - read by QuestMarks.mark_for_interactable for the "?" over it. {} when it cannot be used now or changes
## nothing of the kind (the default; a talker's conversation is read from its dialogue instead).
func quest_effects(_player: GiantPlayer) -> Dictionary:
	return {}
