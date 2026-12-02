class_name QuestMarks
extends RefCounted
## H5 (the owner: "show an ! For quest givers and ? When quests are complete"): which mark stands over someone the
## giant can talk to, read from the quest and dialogue data as they are now - no list of givers is kept anywhere.
##
##   "?"  talking to them now would complete (or advance) the current stage of an active quest: some choice their
##        conversation offers now - its conditions holding and its items held, along any path of choices from where
##        the conversation would start - sets the flags, the outcome or the items that make the stage's complete_when
##        hold, when it does not hold yet;
##   "!"  talking to them now would start a quest: some such choice makes a quest's start_conditions hold that do
##        not yet, the quest not started (nor done, nor an auto-start quest);
##   ""   neither (nothing to say, a conversation that changes no quest, a quest already started elsewhere).
## "?" wins over "!". The choices' effects are applied as DialogueSession applies them, to a copy of the condition
## context (Quests.condition_context): set_flags and the outcome flag first write wins, the once_flag gates the
## rewards (give_items) and the taken items. Pure apart from the read helpers (mark_for_talker, quest_view).

const GIVE := "!"
const TURN_IN := "?"
const NONE := ""
## The most choices looked at in one conversation (the longest shipped one has about a dozen).
const MAX_CHOICES := 64


## The mark over talker `t` for `player` now ("" while quests are off, when it cannot be talked to now - disabled,
## not offered, its speaker dead, its stage out of reach, no dialogue - or when no quest turns on it).
static func mark_for_talker(t: NpcTalker, player: GiantPlayer = null) -> String:
	if t == null or not is_instance_valid(t) or not t.is_inside_tree() or not t.enabled or not Quests.is_active():
		return NONE
	if not t.offered(player) or not t.can_interact(player):
		return NONE
	if player != null and t.stage_reason(player.current_growth_stage()) != "":
		return NONE
	return mark_for_dialogue(t.dialogue_record(), Quests.condition_context(), quest_view())


## The quests a conversation could start or advance now: [{"id", "state" ("inactive" | "active"), "when" (the start
## conditions, or the current stage's complete_when)}] - the inactive quests that start on conditions and the active
## ones with a current stage.
static func quest_view() -> Array:
	var out: Array = []
	for rec: Dictionary in Quests.quest_records():
		var id := str(rec.get("id", ""))
		if id == "" or typeof(rec.get("stages")) != TYPE_ARRAY or (rec.stages as Array).is_empty():
			continue
		match Quests.quest_state(id):
			Quests.INACTIVE:
				if not bool(rec.get("auto_start", false)):
					out.append({"id": id, "state": Quests.INACTIVE, "when": {"type": "all", "of": rec.get("start_conditions", [])}})
			Quests.ACTIVE:
				var srec := Quests.stage_record(rec, Quests.stage_of(id))
				if not srec.is_empty() and typeof(srec.get("complete_when")) == TYPE_DICTIONARY:
					out.append({"id": id, "state": Quests.ACTIVE, "when": srec.complete_when})
	return out


## The mark a conversation `rec` gives in context `ctx` with the quests `quests` (quest_view()).
static func mark_for_dialogue(rec: Dictionary, ctx: Dictionary, quests: Array) -> String:
	return str(explain(rec, ctx, quests).mark)


## mark_for_dialogue with its reason: {"mark", "quest" (the quest it turns on, "" for none), "choice" (the choice's
## text)}.
static func explain(rec: Dictionary, ctx: Dictionary, quests: Array) -> Dictionary:
	var out := {"mark": NONE, "quest": "", "choice": ""}
	if rec.is_empty() or quests.is_empty():
		return out
	var start := DialogueSession.start_node(rec, ctx)
	if start == "":
		return out
	var waiting: Array = []   # the quests whose condition does not hold yet
	for q: Dictionary in quests:
		if not QuestConditions.holds(q.when, ctx):
			waiting.append(q)
	if waiting.is_empty():
		return out
	var dialogue_id := str(rec.get("id", ""))
	var frontier: Array = [{"node": start, "flags": {}, "inv": null}]
	var seen := {}
	var looked := 0
	while not frontier.is_empty() and looked < MAX_CHOICES:
		var f: Dictionary = frontier.pop_front()
		var fkeys: Array = (f.flags as Dictionary).keys()
		fkeys.sort()
		var key := "%s|%s|%s" % [f.node, ",".join(PackedStringArray(fkeys)), str(f.inv)]
		if seen.has(key):
			continue
		seen[key] = true
		var here := _with(ctx, f)
		var choices: Variant = DialogueSession.node_record(rec, str(f.node)).get("choices", [])
		if typeof(choices) != TYPE_ARRAY:
			continue
		for c: Variant in choices:
			if typeof(c) != TYPE_DICTIONARY:
				continue
			looked += 1
			if not DialogueSession._available(c, here):
				continue
			var effects: Dictionary = c.get("effects", {}) if typeof(c.get("effects")) == TYPE_DICTIONARY else {}
			var g := _after(dialogue_id, effects, here, f)
			var then := _with(ctx, g)
			for q: Dictionary in waiting:
				if QuestConditions.holds(q.when, then):
					if str(q.state) == Quests.ACTIVE:
						return {"mark": TURN_IN, "quest": str(q.id), "choice": str(c.get("text", ""))}
					if str(out.mark) == NONE:
						out = {"mark": GIVE, "quest": str(q.id), "choice": str(c.get("text", ""))}
			var next := str(c.get("next", ""))
			if next != "" and not bool(effects.get("close", false)) and not DialogueSession.node_record(rec, next).is_empty():
				frontier.append({"node": next, "flags": g.flags, "inv": g.inv})
	return out


## `ctx` with an overlay's flags and inventory (copies: the live state is never touched).
static func _with(ctx: Dictionary, overlay: Dictionary) -> Dictionary:
	var flags: Dictionary = overlay.flags
	if flags.is_empty() and overlay.inv == null:
		return ctx
	var out := ctx.duplicate()
	if not flags.is_empty():
		var all: Dictionary = (ctx.get("flags", {}) as Dictionary).duplicate()
		all.merge(flags, true)
		out["flags"] = all
	if overlay.inv != null:
		out["inventory"] = overlay.inv
	return out


## The overlay after a choice's `effects` in context `here` (`f` the overlay before): as DialogueSession._apply.
static func _after(dialogue_id: String, effects: Dictionary, here: Dictionary, f: Dictionary) -> Dictionary:
	var flags: Dictionary = (f.flags as Dictionary).duplicate()
	var now: Dictionary = here.get("flags", {})
	var once := str(effects.get("once_flag", ""))
	var gate := once == "" or not now.has(once)
	if once != "" and gate:
		flags[once] = true
	var set_flags: Variant = effects.get("set_flags")
	if typeof(set_flags) == TYPE_DICTIONARY:
		for k: Variant in set_flags:
			if not now.has(str(k)) and not flags.has(str(k)):
				flags[str(k)] = set_flags[k]
	var outcome := str(effects.get("outcome", ""))
	if outcome != "":
		var of := QuestConditions.outcome_flag(dialogue_id, outcome)
		if not now.has(of) and not flags.has(of):
			flags[of] = true
	var inv: Variant = f.inv
	var takes: Array = effects.get("take_items", []) if typeof(effects.get("take_items")) == TYPE_ARRAY else []
	var gives: Array = effects.get("give_items", []) if typeof(effects.get("give_items")) == TYPE_ARRAY else []
	if gate and (not takes.is_empty() or (once != "" and not gives.is_empty())):
		var bag: Dictionary = (here.get("inventory", {}) as Dictionary).duplicate()
		for t: Variant in takes:
			if typeof(t) == TYPE_DICTIONARY:
				var item := str(t.get("item", ""))
				bag[item] = int(bag.get(item, 0)) - int(t.get("count", 1))
				if int(bag[item]) <= 0:
					bag.erase(item)
		if once != "":
			for g: Variant in gives:
				if typeof(g) == TYPE_DICTIONARY:
					var item := str(g.get("item", ""))
					bag[item] = int(bag.get(item, 0)) + int(g.get("count", 1))
		inv = bag
	return {"flags": flags, "inv": inv}
