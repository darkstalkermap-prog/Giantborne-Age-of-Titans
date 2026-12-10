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
##   "..." a quiet mark: the giant has nothing to hand in or take up here now, but an active quest's current stage
##        waits on something done elsewhere and names this conversation as where it waits (its stage's
##        `waiting_mark`: J1's Jack, waiting between chapters for the next titan to fall) - so the giant can see
##        where the story picks up again;
## "?" wins over "!", and both over "...". The choices' effects are applied as DialogueSession applies them, to a copy of the condition
## context (Quests.condition_context): set_flags and the outcome flag first write wins, the once_flag gates the
## rewards (give_items) and the taken items. Pure apart from the read helpers (mark_for_talker, quest_view).
##
## H6 (decision H6-3): the same "?" over a thing the giant uses with E when using it now hands a stage in away
## from any conversation - a beacon to relight, the Stone Throne, a pickup a stage waits on, a rockfall or
## stake to heave, a longhouse to rebuild, the oak to uproot (Interactable.quest_effects: what using it would
## set). Never "!" over a thing: the quests that start away from a conversation start on being found, on
## coming near or on a flag (start_conditions: discovered, near, stage_at_least, a boss's flag) - there is
## nobody and nothing to stand a "!" over, and a thing that would start a quest by being used (the Grey Spur)
## does it while handing the quest in at once. And world_marks(): the marks over the people anywhere in the
## level, for the map and the compass.

const GIVE := "!"
const TURN_IN := "?"
const WAIT := "..."
const NONE := ""
## The most choices looked at in one conversation (the longest shipped one has about a dozen).
const MAX_CHOICES := 64


## The mark over talker `t` for `player` now ("" while quests are off, when it cannot be talked to now - disabled,
## not offered, its speaker dead, its stage out of reach, no dialogue - or when no quest turns on it).
## `ctx` and `quests` (H6): the condition context and quest_view() when the caller has them already (worked out
## here when not given).
static func mark_for_talker(t: NpcTalker, player: GiantPlayer = null, ctx: Dictionary = {}, quests: Variant = null,
		prep: Dictionary = {}) -> String:
	if t == null or not is_instance_valid(t) or not t.is_inside_tree() or not t.enabled or not Quests.is_active():
		return NONE
	if not t.offered(player) or not t.can_interact(player):
		return NONE
	if player != null and t.stage_reason(player.current_growth_stage()) != "":
		return NONE
	var rec := t.dialogue_record()
	var c := ctx if not ctx.is_empty() else Quests.condition_context()
	var q: Array = quests if quests is Array else quest_view()
	if prep.is_empty():
		return mark_for_dialogue(rec, c, q)
	return str(_explained(rec, c, q, prep).mark)   # BUG2: one preparation for every talker of a recheck


## H6: the mark over interactable `it` for `player` now: a talker's as mark_for_talker; any other thing "?" when
## using it now would complete the current stage of an active quest, else "".
static func mark_for_interactable(it: Interactable, player: GiantPlayer = null, ctx: Dictionary = {},
		quests: Variant = null, prep: Dictionary = {}) -> String:
	if it is NpcTalker:
		return mark_for_talker(it as NpcTalker, player, ctx, quests, prep)
	if it == null or not is_instance_valid(it) or not it.is_inside_tree() or not it.enabled or not Quests.is_active():
		return NONE
	if not it.offered(player):
		return NONE
	if player != null and it.stage_reason(player.current_growth_stage()) != "":
		return NONE
	var effects := it.quest_effects(player)
	if effects.is_empty():
		return NONE
	return mark_for_effects(effects, ctx if not ctx.is_empty() else Quests.condition_context(),
		quests if quests is Array else quest_view())


## H6: "?" when `effects` (Interactable.quest_effects: {"flags", "items", "destroyed"}) applied to `ctx` make the
## current stage of an active quest of `quests` (quest_view()) complete that does not yet; else "". Flags first
## write wins, as WorldState.try_set_flag.
static func mark_for_effects(effects: Dictionary, ctx: Dictionary, quests: Array) -> String:
	if effects.is_empty() or quests.is_empty():
		return NONE
	var then := ctx.duplicate()
	var flags: Dictionary = (ctx.get("flags", {}) as Dictionary).duplicate()
	var set_flags: Variant = effects.get("flags", {})
	if typeof(set_flags) == TYPE_DICTIONARY:
		for k: Variant in set_flags:
			if not flags.has(str(k)):
				flags[str(k)] = set_flags[k]
	then["flags"] = flags
	var items: Variant = effects.get("items", {})
	if typeof(items) == TYPE_DICTIONARY and not (items as Dictionary).is_empty():
		var bag: Dictionary = (ctx.get("inventory", {}) as Dictionary).duplicate()
		for k: Variant in items:
			bag[str(k)] = int(bag.get(str(k), 0)) + int(items[k])
		then["inventory"] = bag
	var gone: Variant = effects.get("destroyed", [])
	if typeof(gone) == TYPE_ARRAY and not (gone as Array).is_empty():
		var destroyed: Dictionary = (ctx.get("destroyed", {}) as Dictionary).duplicate()
		for id: Variant in gone:
			destroyed[str(id)] = true
		then["destroyed"] = destroyed
	for q: Dictionary in quests:
		if str(q.state) == Quests.ACTIVE and not QuestConditions.holds(q.when, ctx) and QuestConditions.holds(q.when, then):
			return TURN_IN
	return NONE


## H6 (decision H6-3): the marks over the people of level `level_id` wherever they stand, loaded or not - for the
## map and the compass: [{"id" (the talker's or the person's id), "mark", "position" (level space), "quest"}], the
## unmarked left out. The people: those the level's encounters spawn now (requires_flags set, forbids_flags not,
## the person alive) whose record has a dialogue, at their spawn place; the talkers the layout places
## (WorldIndex.talkers: shown by their flags, the speaker alive, within the giant's stage); the cairns
## (WorldIndex.props with a dialogue). Each as mark_for_dialogue in the context now. [] while quests are off.
static func world_marks(level_id: String) -> Array:
	var job := world_marks_job(level_id)
	world_marks_step(job, -1)
	return job.out


## BUG2: world_marks() worked out a piece at a time (the compass spreads it over frames: all at once it took a few
## milliseconds in one frame on a level with many people). The job: {"out" (the marks found so far), "done", ...};
## the context and the quests are the ones of the moment the job began.
static func world_marks_job(level_id: String) -> Dictionary:
	var job := {"out": [], "done": true, "todo": [], "next": 0}
	if not Quests.is_active() or level_id == "":
		return job
	var ctx := Quests.condition_context()
	var quests := quest_view()
	if quests.is_empty():
		return job
	var flags: Dictionary = ctx.get("flags", {})
	var stage := int(ctx.get("stage", 1))
	var todo: Array = []   # [id, dialogue, position]
	for e: Array in _spawn_talkers(level_id):
		if _flags_allow(e[0], flags) and not QuestConditions.is_killed(ctx, str(e[1])):
			todo.append([e[1], e[2], e[3]])
	var idx := WorldIndex.for_level(level_id)
	if idx != null:
		for id: String in idx.talkers:
			var t: Dictionary = idx.talkers[id]
			var vis := str(t.get("visible_when_flag", ""))
			var hid := str(t.get("hidden_when_flag", ""))
			if (vis != "" and not QuestConditions.truthy(flags.get(vis))) or (hid != "" and QuestConditions.truthy(flags.get(hid))):
				continue
			if int(t.get("requires_stage", 0)) > stage or QuestConditions.is_killed(ctx, str(t.get("npc_id", id))):
				continue
			todo.append([id, str(t.dialogue), t.position])
		for id: String in idx.props:
			var e: Dictionary = idx.props[id]
			if str(e.get("dialogue", "")) != "":
				todo.append([id, str(e.dialogue), e.position])
	job.merge({"done": todo.is_empty(), "todo": todo, "ctx": ctx, "quests": quests, "prep": _prepared()}, true)
	return job


## BUG2: the people with something to say that the encounters of `level_id` spawn - [the encounter record, the
## person's id, the dialogue, the spawn position] - read from the data once per level and data revision.
static func _spawn_talkers(level_id: String) -> Array:
	var key := "%s|%d" % [level_id, GameData.revision]
	if _spawn_talkers_cache.has(key):
		return _spawn_talkers_cache[key]
	var out: Array = []
	for rec: Dictionary in GameData.records_of_type("encounter"):
		if str(rec.get("level", "")) != level_id:
			continue
		for sp: Variant in rec.get("spawns", []):
			if typeof(sp) != TYPE_DICTIONARY:
				continue
			var npc := GameData.get_record(str(sp.get("definition", "")))
			var dialogue := str(npc.get("dialogue", ""))
			var id := str(sp.get("entity_id", ""))
			if dialogue == "" or id == "" or typeof(sp.get("position_m")) != TYPE_ARRAY:
				continue
			var at: Array = sp.position_m
			out.append([rec, id, dialogue, Vector3(float(at[0]), float(at[1]), float(at[2]))])
	if _spawn_talkers_cache.size() > 8:
		_spawn_talkers_cache.clear()
	_spawn_talkers_cache[key] = out
	return out


static var _spawn_talkers_cache := {}


## Works on `job` (world_marks_job's) until it is done or, with `budget_us` >= 0, that many microseconds have gone
## (at least one conversation is read each call). True when the job is done.
static func world_marks_step(job: Dictionary, budget_us: int) -> bool:
	if bool(job.done):
		return true
	var t0 := Time.get_ticks_usec()
	if job.prep.waiting == null:
		_prepare_waiting(job.prep, job.ctx, job.quests)   # a piece of its own
		if budget_us >= 0:
			return false
	var todo: Array = job.todo
	while int(job.next) < todo.size():
		var c: Array = todo[int(job.next)]
		job.next = int(job.next) + 1
		_mark_into(job.out, str(c[0]), str(c[1]), c[2], job.ctx, job.quests, job.prep)
		if budget_us >= 0 and Time.get_ticks_usec() - t0 >= budget_us:
			break
	job.done = int(job.next) >= todo.size()
	return bool(job.done)


static func _mark_into(out: Array, id: String, dialogue: String, at: Vector3, ctx: Dictionary, quests: Array,
		prep: Dictionary) -> void:
	var e := _explained(GameData.get_record(dialogue), ctx, quests, prep)
	if str(e.mark) != NONE:
		out.append({"id": id, "mark": str(e.mark), "position": at, "quest": str(e.quest)})


## explain() of conversation `rec` with preparation `prep` shared: people sharing a conversation share its answer (it
## depends on the conversation and the context alone).
static func _explained(rec: Dictionary, ctx: Dictionary, quests: Array, prep: Dictionary) -> Dictionary:
	var key := str(rec.get("id", ""))
	var e: Dictionary = prep.explained.get(key, {}) if key != "" else {}
	if e.is_empty():
		e = _explain(rec, ctx, quests, prep)
		if key != "":
			prep.explained[key] = e
	return e


static func _flags_allow(rec: Dictionary, flags: Dictionary) -> bool:
	for f: Variant in rec.get("requires_flags", []):
		if not QuestConditions.truthy(flags.get(str(f))):
			return false
	for f: Variant in rec.get("forbids_flags", []):
		if QuestConditions.truthy(flags.get(str(f))):
			return false
	return true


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
					out.append({"id": id, "state": Quests.ACTIVE, "when": srec.complete_when,
						"waits_at": str(srec.get("waiting_mark", ""))})
	return out


## The mark a conversation `rec` gives in context `ctx` with the quests `quests` (quest_view()).
static func mark_for_dialogue(rec: Dictionary, ctx: Dictionary, quests: Array) -> String:
	return str(explain(rec, ctx, quests).mark)


## mark_for_dialogue with its reason: {"mark", "quest" (the quest it turns on, "" for none), "choice" (the choice's
## text)}.
static func explain(rec: Dictionary, ctx: Dictionary, quests: Array) -> Dictionary:
	return _explain(rec, ctx, quests, _prepared())


## What explain() works out once for a context and a quest view and may share between conversations read in that
## same context (world_marks reads every person of the level at once): the quests waiting in it; which of them read
## each flag, the inventory, or may read any flag (QuestConditions.reads: "by_flag" {flag id: [their indices]},
## "by_inv", "by_any"); and the waiting quests that hold under each overlay of choices met so far (_holding). Pure
## reads, so sharing changes no answer.
static func prepared() -> Dictionary:
	return _prepared()


static func _prepared() -> Dictionary:
	return {"waiting": null, "by_flag": {}, "by_inv": [], "by_any": [], "holds": {}, "explained": {}}


## BUG2: fills a preparation (prepared()) for `ctx` and `quests` ahead of the first conversation read with it, so a
## caller spreading its reads over frames can do this part on a frame of its own.
static func prepare(prep: Dictionary, ctx: Dictionary, quests: Array) -> void:
	if prep.get("waiting") == null and not quests.is_empty():
		_prepare_waiting(prep, ctx, quests)


## Fills `prep` with the quests waiting in `ctx` (see _prepared()).
static func _prepare_waiting(prep: Dictionary, ctx: Dictionary, quests: Array) -> void:
	var w: Array = []   # the quests whose condition does not hold yet
	for q: Dictionary in quests:
		if QuestConditions.holds(q.when, ctx):
			continue
		var r := QuestConditions.reads(q.when)
		if bool(r.all):
			prep.by_any.append(w.size())
		if bool(r.inventory):
			prep.by_inv.append(w.size())
		for f: String in r.flags:
			if not prep.by_flag.has(f):
				prep.by_flag[f] = []
			prep.by_flag[f].append(w.size())
		w.append(q)
	prep.waiting = w


static func _explain(rec: Dictionary, ctx: Dictionary, quests: Array, prep: Dictionary) -> Dictionary:
	var out := {"mark": NONE, "quest": "", "choice": ""}
	if rec.is_empty() or quests.is_empty():
		return out
	var start := DialogueSession.start_node(rec, ctx)
	if start == "":
		return out
	if prep.waiting == null:
		_prepare_waiting(prep, ctx, quests)
	var waiting: Array = prep.waiting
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
			for q: Dictionary in _holding(prep, ctx, g):
				if str(q.state) == Quests.ACTIVE:
					return {"mark": TURN_IN, "quest": str(q.id), "choice": str(c.get("text", ""))}
				if str(out.mark) == NONE:
					out = {"mark": GIVE, "quest": str(q.id), "choice": str(c.get("text", ""))}
			var next := str(c.get("next", ""))
			if next != "" and not bool(effects.get("close", false)) and not DialogueSession.node_record(rec, next).is_empty():
				frontier.append({"node": next, "flags": g.flags, "inv": g.inv})
	if str(out.mark) == NONE:
		for q: Dictionary in waiting:
			if str(q.state) == Quests.ACTIVE and dialogue_id != "" and str(q.get("waits_at", "")) == dialogue_id:
				return {"mark": WAIT, "quest": str(q.id), "choice": ""}
	return out


## The waiting quests (prep.waiting, in their order) whose condition holds in `ctx` with overlay `g` (_after's)
## applied. With no overlay that is `ctx` itself, where none of them holds - that is what waiting means - and so is
## a quest whose condition reads none of the overlay's flags (nor the inventory, when the overlay has one): it reads
## the same there as in `ctx`. An overlay met before in the same preparation is answered as it was then (the answer
## depends on the overlay alone).
static func _holding(prep: Dictionary, ctx: Dictionary, g: Dictionary) -> Array:
	var flags: Dictionary = g.flags
	if flags.is_empty() and g.inv == null:
		return []
	var picked := {}   # the indices of the waiting quests whose condition reads something the overlay sets
	for i: int in prep.by_any:
		picked[i] = true
	if g.inv != null:
		for i: int in prep.by_inv:
			picked[i] = true
	var by_flag: Dictionary = prep.by_flag
	for f: Variant in flags:
		if by_flag.has(f):
			for i: int in by_flag[f]:
				picked[i] = true
	if picked.is_empty():
		return []
	var key := var_to_str(flags) + "|" + var_to_str(g.inv)
	var known: Variant = prep.holds.get(key)
	if known != null:
		return known
	var order: Array = picked.keys()
	order.sort()
	var then := _with(ctx, g)
	var out: Array = []
	for i: int in order:
		var q: Dictionary = prep.waiting[i]
		if QuestConditions.holds(q.when, then):
			out.append(q)
	prep.holds[key] = out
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
