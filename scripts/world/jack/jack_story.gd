class_name JackStory
extends RefCounted
## J1 (docs/systems/J1.md): Jack and the beanstalk - a side story of nine short chapters beside the main thread,
## one for each titan. The rules here are pure: they read a flags dictionary (WorldState.flags, or a test's) and
## answer which chapter is open, how tall the stalk stands and what the world beside it shows. The quests, the
## dialogue and the props are data (data/quests/quest_jack_*.json, dialogue.jack, the world index's supplement); the
## site that draws and runs the stalk is BeanstalkSite.
##
## A chapter is a quest (quest.jack_<n>): its errand, "tell Jack" (the reward) and a last stage that waits for its
## titan - the stalk grows when he falls. So a chapter is done when its titan is down, the next one opens at Jack
## (its quest starts on his conversation, which offers it once the chapter before is done), and the stalk's stage is
## the number of chapters done. A titan beaten before his chapter only makes its last stage pass at once: nothing
## waits on an order the player cannot keep, and nothing is ever lost.

## The chapters in order: the quest, the titan whose fall grows the stalk after it, his flag and his name.
const CHAPTERS := [
	{"n": 1, "quest": "quest.jack_1", "titan": "titan.ogre_king", "flag": "world.ogre_king.defeated", "name": "the Ogre King"},
	{"n": 2, "quest": "quest.jack_2", "titan": "titan.stoneback", "flag": "boss.stoneback.defeated", "name": "Stoneback"},
	{"n": 3, "quest": "quest.jack_3", "titan": "titan.rootwarden", "flag": "boss.rootwarden.defeated", "name": "the Rootwarden"},
	{"n": 4, "quest": "quest.jack_4", "titan": "titan.bastion", "flag": "boss.bastion.defeated", "name": "the Bastion Titan"},
	{"n": 5, "quest": "quest.jack_5", "titan": "titan.frostbound", "flag": "boss.frostbound.defeated", "name": "the Frostbound Titan"},
	{"n": 6, "quest": "quest.jack_6", "titan": "titan.stormcaller", "flag": "boss.stormcaller.defeated", "name": "the Stormcaller"},
	{"n": 7, "quest": "quest.jack_7", "titan": "titan.hollow", "flag": "boss.hollow.defeated", "name": "the Hollow Titan"},
	{"n": 8, "quest": "quest.jack_8", "titan": "titan.cinder", "flag": "boss.cinder.defeated", "name": "the Cinder Titan"},
	{"n": 9, "quest": "quest.jack_9", "titan": "titan.worldbreaker", "flag": "boss.worldbreaker.defeated", "name": "the Worldbreaker"},
]

## The stalk's height (m above its root) at each stage: 0 none (the beans in the ground, or nothing), 1 a sprout, 2 a
## sapling, 3 taller than the giant, 4 into the low clouds, ... 6 up to the cloud castle, 7-9 above it.
const STAGE_HEIGHT_M := [0.0, 1.7, 11.0, 44.0, 88.0, 135.0, 212.0, 226.0, 240.0, 252.0]
## The stalk's girth (m, the braid's diameter at its foot) at each stage.
const STAGE_GIRTH_M := [0.0, 0.07, 0.55, 2.4, 3.6, 4.8, 6.6, 7.4, 8.2, 9.0]
## The stage from which a giant climbs it (chapter 7: "now tall enough, you climb it yourself").
const CLIMB_STAGE := 6
## The cloud castle's floor over the stalk's root (m).
const CASTLE_RISE_M := 200.0

## Flags of the errands (set by the site, the castle and the dialogue; WorldState keeps them, so a save keeps them).
const BEANS_PLANTED := "jack.beans_planted"
const WATER_HELD := "jack.water_held"
const SPROUT_WATERED := "jack.sprout_watered"
const GOOSE_FOUND := "jack.goose_found"
const COALS_LAID := "jack.coals_laid"
const STORM_HELD_S := "jack.storm_held_s"
const STORM_HOLD_NEED_S := 15
const CASTLE_REACHED := "jack.castle_reached"
const CARVING_READ := "jack.carving_read"
const FIRE_OUT_PREFIX := "jack.fire_out_"
const FIRES := 3
const GIFT_TAKEN := "jack.gift_taken"
## The ending: "standing" (left for the valley) or "felled" (cut down so nobody else can climb).
const ENDING := "jack.ending"
const ENDING_STANDING := "standing"
const ENDING_FELLED := "felled"
## Set while the giant stands in the cloud castle (the site's climb up and down; a save made up there wakes him at a
## waystone as every save does, so the flag is only presentation: the castle's lights and sounds).
const IN_CLOUDS := "jack.in_clouds"

## The fence round the sprout (chapter 2: knocked down so it can spread): three palisades a stage-4 giant walks through.
const FENCES := ["world.crownmarch.jack_fence_1", "world.crownmarch.jack_fence_2", "world.crownmarch.jack_fence_3"]
## The goose's golden egg, the gifts and the coals (items; a gift's `held_passives` help while it is in the bag).
const ITEM_COALS := "item.jack_hearth_coals"
const GIFTS := ["item.jack_lucky_bean", "item.jack_vine_coil", "item.jack_felling_wedge", "item.jack_golden_egg",
	"item.jack_hearth_charm", "item.jack_harp_string", "item.jack_scorched_bark", "item.jack_kings_horn"]


## The chapter record of number `n` (1-9), {} outside.
static func chapter(n: int) -> Dictionary:
	return CHAPTERS[n - 1] if n >= 1 and n <= CHAPTERS.size() else {}


static func _truthy(v: Variant) -> bool:
	return QuestConditions.truthy(v)


## True when chapter `n`'s quest is complete in `flags`.
static func chapter_done(flags: Dictionary, n: int) -> bool:
	var c := chapter(n)
	return not c.is_empty() and QuestConditions.same_value(flags.get(str(c.quest) + ".done"), true)


## The current stage id of chapter `n`'s quest ("" when it has not started).
static func chapter_stage(flags: Dictionary, n: int) -> String:
	var c := chapter(n)
	if c.is_empty():
		return ""
	return str(flags.get(str(c.quest) + ".stage", ""))


## True while chapter `n` has started and is not done.
static func chapter_active(flags: Dictionary, n: int) -> bool:
	return chapter_stage(flags, n) != "" and not chapter_done(flags, n)


## How many chapters are done, counted in order from the first (a later one done out of order never counts past a
## gap - the quests cannot do that, a hand-edited save could).
static func chapters_done(flags: Dictionary) -> int:
	var n := 0
	for c: Dictionary in CHAPTERS:
		if not chapter_done(flags, int(c.n)):
			break
		n += 1
	return n


## The chapter the story is at: the first not done (1-9), 10 when all nine are.
static func current_chapter(flags: Dictionary) -> int:
	return chapters_done(flags) + 1


## True when chapter `n` may be offered now: the one before it is done (the first: always) and it has not started.
static func chapter_open(flags: Dictionary, n: int) -> bool:
	if n < 1 or n > CHAPTERS.size() or chapter_stage(flags, n) != "":
		return false
	return n == 1 or chapter_done(flags, n - 1)


## The stalk's stage: the chapters done (0-9).
static func stalk_stage(flags: Dictionary) -> int:
	return chapters_done(flags)


## True once the beans are in the ground (the patch shows them pressed in).
static func beans_planted(flags: Dictionary) -> bool:
	return _truthy(flags.get(BEANS_PLANTED)) or chapter_done(flags, 1)


## The ending chosen ("" before the choice).
static func ending(flags: Dictionary) -> String:
	return str(flags.get(ENDING, "")) if _truthy(flags.get(ENDING)) else ""


## True when the stalk was cut down (the climb is gone for good, the castle unseen).
static func felled(flags: Dictionary) -> bool:
	return ending(flags) == ENDING_FELLED


## True when a giant may climb the stalk now (it reaches the clouds and stands).
static func climbable(flags: Dictionary) -> bool:
	return stalk_stage(flags) >= CLIMB_STAGE and not felled(flags)


## The frost on the vine (chapter 5 until the coals are laid): 0..1.
static func frost(flags: Dictionary) -> float:
	return 1.0 if chapter_active(flags, 5) and not _truthy(flags.get(COALS_LAID)) else 0.0


## True while the storm blows round the stalk (chapter 6 until the giant has held it long enough).
static func storm(flags: Dictionary) -> bool:
	return chapter_active(flags, 6) and int(flags.get(STORM_HELD_S, 0)) < STORM_HOLD_NEED_S


## The fires burning at the stalk's root (chapter 8): the indexes (0..FIRES-1) still alight. Never anything else:
## the fire smoulders until the giant comes back to it, and the stalk stands (the climb is never lost).
static func fires_alight(flags: Dictionary) -> Array:
	var out: Array = []
	if not chapter_active(flags, 8):
		return out
	for i in FIRES:
		if not _truthy(flags.get(fire_flag(i))):
			out.append(i)
	return out


static func fire_flag(i: int) -> String:
	return "%s%d" % [FIRE_OUT_PREFIX, i + 1]


## True while the goose waits in the field (chapter 4 until it is found).
static func goose_in_field(flags: Dictionary) -> bool:
	return chapter_active(flags, 4) and not _truthy(flags.get(GOOSE_FOUND))


## True once the goose has been brought home (it sits in its nest by the stalk).
static func goose_home(flags: Dictionary) -> bool:
	return _truthy(flags.get(GOOSE_FOUND)) or chapter_done(flags, 4)


## True while the woodcutters stand at the stalk (chapter 3 until they are sent away).
static func woodcutters_here(flags: Dictionary) -> bool:
	return chapter_active(flags, 3) and not _truthy(flags.get("dialogue.woodcutter_boss.outcome.gone"))


## The passives the gifts held in `inventory` give: {"modifiers", "resistances"} ({} and {} when none). Every item
## record's `held_passives` counts once (a stack does not multiply it).
static func held_passives(inventory: Dictionary) -> Dictionary:
	var mods := {}
	var res := {}
	var ids: Array = inventory.keys()
	ids.sort()
	for id: Variant in ids:
		if int(inventory[id]) <= 0:
			continue
		var rec := GameData.get_record(str(id))
		var hp: Variant = rec.get("held_passives")
		if typeof(hp) != TYPE_DICTIONARY:
			continue
		if typeof((hp as Dictionary).get("modifiers")) == TYPE_DICTIONARY:
			Talents.combine(mods, hp.modifiers)
		if typeof((hp as Dictionary).get("resistances")) == TYPE_DICTIONARY:
			for t: Variant in hp.resistances:
				res[str(t)] = float(res.get(str(t), 0.0)) + float(hp.resistances[t])
	return {"modifiers": mods, "resistances": res}


## What doing chapter `n`'s errand sets (the site's, the dialogue's and the castle's flags; chapter 2's fence is
## broken besides: FENCES): {flag: value}. The scripted runs (tests, the review stills, the bot's shortcuts) play a
## chapter with it; the game sets the same flags one by one as the giant does each thing.
static func errand_flags(n: int) -> Dictionary:
	match n:
		1:
			return {BEANS_PLANTED: true}
		2:
			return {WATER_HELD: false, SPROUT_WATERED: true}
		3:
			return {"dialogue.woodcutter_boss.outcome.gone": true, "jack.woodcutters_scared": true}
		4:
			return {GOOSE_FOUND: true}
		5:
			return {COALS_LAID: true}
		6:
			return {STORM_HELD_S: STORM_HOLD_NEED_S}
		7:
			return {CASTLE_REACHED: true, CARVING_READ: true}
		8:
			var out := {}
			for i in FIRES:
				out[fire_flag(i)] = true
			return out
		9:
			return {GIFT_TAKEN: true}
	return {}


## Every flag the story's runtime writes besides its records (the site's errands, the ending and the
## clouds), for the content checks that match each flag read to a writer.
static func written_flags() -> Dictionary:
	var w := {WATER_HELD: true, ENDING: true, IN_CLOUDS: true}
	for n in range(1, CHAPTERS.size() + 1):
		for f: Variant in errand_flags(n):
			w[str(f)] = true
	return w
