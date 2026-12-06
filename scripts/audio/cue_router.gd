class_name CueRouter
extends Node
## Events -> cue requests (P19; plan M6-M9 §2.5, §3.1 design 3, every row of the cue map §4.1). Child
## "Router" of the Audio autoload. One handler per Events signal and per footfall source builds a
## request - the cue's candidates (the most specific first; AudioMath.expand_chain adds each one's
## parents and the family default), the position, the source's height, the priority, the reason
## and, for threat stings, the expected damage and poise ratio - into a queue that Audio drains in
## _process (Audio.play does the rest: resolution, caps, the retrigger guard, the level check,
## variants, voices). Nothing here changes game state: handlers only read.
##
## Conventions (§2.5): enemy and NPC cues use the record's voice (audio_mix.voices, default
## "human"; "none" stays silent), prop cues its material (audio_mix.materials, default "wood"),
## footfalls the size class (giant_s<stage> for the player; audio_mix.steps or the archetype for
## the others: human, paw, hoof, heavy), the surface under the foot (Audio.surface_at) and "wade"
## in water above the foot (the player and heavy bodies); after cruise_after_s of continuous
## walking the player's footfall uses its ".cruise" variant at cruise_duck_db (back to the full cue
## in combat, on stopping, on a jump and on a stomp).
##
## P21's rules (the W13 owner of this file; docs/systems/P21.md records why): a voiced body hit for
## damage that neither kills nor staggers it calls "hurt" (at most once per HURT_GAP_S a body); a
## voiceless body (voice "none": the sparring post) sounds its hits by material, as a prop does; an
## enemy action whose id ends in "roar" voices the voice's roar call (else its attack call); and a
## footfall within WET_MARGIN_M of the level's "Water_*" planes takes the surface the mix names for
## the level's "water" (the Valley's river banks and the King's Bridge: wet).
##
## Polled, not signalled (no actor code changes): enemy awareness edges every 0.25 s (unaware ->
## aware within alert_radius_m x scale: one alert bark per encounter per alert_gap_s), ranged aim
## commits every frame (a projectile action's windup passes tracking_fraction: sfx.threat.aim_lock),
## water entries (when the level has water_at). Screens: a UiScreen joining the tree opens
## (sfx.ui.open; the map: sfx.ui.map_open), its `closed` closes; focus moves while a screen is open
## (sfx.ui.move); ui_accept / ui_cancel while a screen is open (sfx.ui.select / sfx.ui.back).
##
## M7-M9 signals (P20 declares them; P28 tests their rows) are connected only when
## Events.has_signal(name) holds; their handlers take their arguments as one array, so a
## signature refined later cannot break the connection.
##
## P28's rules (the W17 owner of this file; docs/systems/P28.md records why):
##   * voices: a record the mix does not name takes its voice from its archetype (troll, cavalry ->
##     horse, rival_giant -> giant, ...) or from its short id when that is a voice (dire_wolf), so
##     the M7-M9 creatures find their calls before their records reach audio_mix.voices; a giant
##     that is not the player bellows (sfx.voice.giant.bellow) where the player roars;
##   * a formation's brace: one wall cue per formation per brace cycle (the band telegraph of its
##     striker, merged within wall_merge_s); its members' own footfalls stay silent while it holds
##     its slots (formed, advancing, braced): the ambience director's march loop is their sound;
##     formation cues sound at the formation's anchor (Formation.live());
##   * an indirect shot (an action with param "indirect", or a projectile visual of
##     INDIRECT_VISUALS: the catapult's stone): its telegraph's circle is the landing point; at the
##     launch, sfx.threat.incoming is scheduled at the landing circle so that it ends as the shot
##     lands (flight time from the launch velocity), and dropped if the shot lands early;
##   * size gates sound their own cue (SizeGate.cue) at the point the giant touched
##     (SizeGate.last_contact); a stage-gated prop by its material, a ledge as stone;
##   * a friendly settlement (an audio_region with `arrival`) entered by a giant of its min_stage
##     (default 4) plays sfx.voice.crowd.gasp toward the giant and sfx.world.town_bell at its POI,
##     once a level visit, unless its faction is warned or hostile;
##   * the campaign's completion (flag campaign.completed: flag_changed is a state signal) plays
##     the crowned stinger and the campaign's end context;
##   * a world event's alarm horn sounds at its record's `centre_m` (the world_event schema's
##     spelling; an encounter's `center_m` is read too).

const MIX := preload("res://scripts/core/schemas/audio_mix_schema.gd")

## Every Events signal the router handles (P21's coverage test: each signal is here or silent).
const ROUTED_SIGNALS := ["hit_resolved", "attack_clanked", "ability_started", "action_rejected",
	"area_pulse", "entity_died", "staggered", "object_destroyed", "loot_awarded", "growth_changed",
	"lock_target_changed", "camera_mode_changed", "hud_message", "status_applied", "status_expired",
	"ability_effect", "projectile_spawned", "projectile_impact", "telegraph_started", "morale_changed",
	"enemy_routed", "boss_engaged", "boss_phase_changed", "boss_defeated", "faction_changed",
	"grab_started", "grab_ended", "growth_blocked", "shrine_activated", "shrine_rested",
	"checkpoint_reached", "checkpoint_saved", "object_stage_changed", "object_opened", "interacted",
	"weapon_equipped", "loadout_changed", "level_changed", "ability_learned", "attributes_changed",
	"item_added", "upgrade_applied", "quest_started", "quest_stage_changed", "quest_completed",
	"dialogue_started", "dialogue_outcome", "tutorial_shown", "slice_completed",
	# M7-M9 (connected when they exist)
	"poi_discovered", "region_changed", "level_leaving", "level_entered", "travel_requested",
	"size_gate_blocked", "trampled", "formation_changed", "siege_engine_fired", "siege_engine_crewed",
	"boss_yielded", "boss_disengaged", "ability_evolved", "talent_learned", "ancestry_chosen",
	"world_event_started", "world_event_ended",
	"plate_broken",   # A2: a titan's plate breaking
	"titan_toppled",   # A4: a titan going down on a knee
	"armour_changed",   # B1: a forge's armour work (its sound); putting armour on or off is silent
	"plate_regrowing", "plate_seared", "titan_withered",   # B3: the Rootwarden's bark creeping back, burned, withered
	"titan_guard_broken", "titan_disarmed",   # C2: the Broken Warden's guard beaten aside, his shield gone
	"settlement_progress", "settlement_raised", "settlement_tier", "haul_changed", "garrison_loosed",   # C4
	"rime_frozen", "rime_thawed", "ice_changed", "titan_fell_through",   # D1: the cold on the giant, the tarn's ice
	"storm_bolt", "storm_shock", "titan_grounded", "storm_thunder",   # D2: the Stormcaller's lightning, its water, the far storm
	"fetter_bound", "fetter_torn",   # E1: a chain biting on the giant's leg, a chain torn or cut
	"burn_laid", "heat_ablaze", "titan_quenched",   # E2: his fire catching on the ground, the giant ablaze, his quench
	"shard_fell", "shard_dealt", "knot_exposed", "echo_released", "titan_drew", "oath_stone_fell",   # E3: a plate of his
	# landing, crushed, hurled or drawn back; the knot bared; his echo; his chains hauling; an oath-stone's chain snapping
	"giant_landed",   # H2: the giant's landing from a jump (his footfall's thud, a stomp's under it as he grows)
	"giant_crushed"]   # H3: a body or a prop crushed under his foot as he lands (the grip's crunch, a break)
## Deliberately silent (§4.1; dialogue_ended only lifts the dialogue duck).
const SILENT_SIGNALS := ["area_entered", "area_exited", "flag_changed", "xp_gained", "xp_award_requested",
	"item_removed", "ui_screen_requested", "encounter_activated", "encounter_cleared", "encounter_leashed",
	"healed", "checkpoint_loaded", "reload_checkpoint_requested", "mode_change_requested",
	"dialogue_requested", "dialogue_ended", "tutorial_dismissed", "quest_abandoned", "quest_tracked",
	"wander_spawned", "world_chunk_loaded", "world_chunk_unloading", "world_chunk_unloaded",
	"sandbox_reset_requested",
	"appearance_changed",   # M10 (P42): a look kept at a shrine is silent (the shrine's screen makes its own sounds)
	"titan_rose",   # A4: his rise is the clip's (the down's fall carries the sound)
	"plate_regrown", "titan_woke",   # B3: the regrowth's end is its start's sound; his waking is his roar's (the clip)
	"titan_rubble",   # C2: the rubble falling on him is the tower's own break (its object_destroyed)
	"settlement_settled", "settlement_ready",   # C4: a tier's life come and a project ready are the HUD's (a toast)
	"rime_changed",   # D1: the rime's rise and fall is the HUD's frost meter and the giant's look; its freeze has a sound
	"giant_pinned",   # E1: pinned is the HUD's chain meter and its warning (the third chain's bite has its sound)
	"heat_changed", "burn_out", "burn_cleared", "titan_remelted",   # E2: the heat meter is the HUD's; the fire going out is
	# the fire's own sound stopping; his crust melting again is his roar's (the second phase) or silent (the quench's end)
	"echo_built",   # E3: his echo filling is the shell's shimmer and the HUD's; its release has the sound
	"pickup_in_reach",   # W1: a person in reach is the prompt's and the HUD's GRAB slot (the grab itself has its sounds)
	"tree_felled"]   # W1: a felled tree's creak, snap and crash are FallingTrees' own, timed to its fall
## Silent signals the router still listens to for state (dialogue_ended lifts the dialogue duck;
## P28: flag_changed for the campaign's completion, which the music carries).
const STATE_SIGNALS := ["dialogue_ended", "flag_changed"]
## The signals whose handlers take one array (declared by P20 in W12 and later packages).
const VARIADIC_SIGNALS := ["poi_discovered", "region_changed", "level_leaving", "level_entered",
	"travel_requested", "size_gate_blocked", "trampled", "formation_changed", "siege_engine_fired",
	"siege_engine_crewed", "boss_yielded", "boss_disengaged", "ability_evolved", "talent_learned",
	"ancestry_chosen", "world_event_started", "world_event_ended", "plate_broken", "titan_toppled",
	"plate_regrowing", "plate_seared", "titan_withered", "titan_guard_broken", "titan_disarmed",
	"settlement_progress", "settlement_raised", "settlement_tier", "haul_changed", "garrison_loosed",
	"rime_frozen", "rime_thawed", "ice_changed", "titan_fell_through",
	"storm_bolt", "storm_shock", "titan_grounded", "storm_thunder", "fetter_bound", "fetter_torn",
	"burn_laid", "heat_ablaze", "titan_quenched",
	"shard_fell", "shard_dealt", "knot_exposed", "echo_released", "titan_drew", "oath_stone_fell", "giant_landed",
	"giant_crushed"]
## N1: the level-up bell (UI bus) and the gulp of a person eaten (bank_n1.json).
const LEVEL_DING := "sfx.ui.level_up"
## N1: the bells of an award that gives several levels at once: this far apart, at most this many.
const LEVEL_DING_STAGGER_S := 0.18
const LEVEL_DING_MAX := 3
const GULP := "sfx.n1.gulp"
## Weapon family -> swing family (§4.1 B).
const SWING_FAMILIES := {"club": "blunt", "hammer": "blunt", "natural": "blunt", "sword": "blade",
	"tree": "tree", "fists": "fists", "axe": "axe"}
const ARMOR_HEAVY := 20.0
## C3b: a stamp's or a stomp's thud (the stomp's impact) sits this far under the hit it lands with.
const STAMP_THUD_DB := -4.0
## C3: a giant this tall (stage 4) swings with a mass layer under the weapon's whoosh.
const MASS_SWING_MIN_M := 10.0
## C3: the mass layer's level: 0 dB at MASS_SWING_MIN_M, +5 dB per doubling of height, at most +6 dB.
const MASS_SWING_DB_PER_DOUBLING := 5.0
const MASS_SWING_MAX_DB := 6.0
const HEAVY_POWER := 50.0
const HURT_HEAVY_FRACTION := 0.15
const BODY_LARGE_M := 2.5
const BODY_HUGE_M := 6.0
const BREAK_LARGE_M := 3.0
const SPLASH_DEPTH_M := 0.5
const SCREEN_CUE_QUIET_S := 0.12
const POLL_S := 0.25
const DEFAULT_THREAT := {"offscreen_fov_factor": 0.55, "far_m": 20.0, "windup_near_m": 15.0,
	"alert_radius_m": 70.0, "alert_gap_s": 4.0, "flee_gap_s": 2.0, "wall_merge_s": 0.5, "denied_gap_s": 0.5}
const INTERACT_KINDS := {"ItemPickup": "pickup", "WeaponRack": "weapon", "Forge": "forge",
	"UprootTree": "uproot", "NpcTalker": "talk", "LevelExit": "exit", "Inscription": "inscription"}
const FACTION_CUES := {"warned": "sfx.voice.crowd.gasp", "hostile": "sfx.world.alarm_bell",
	"stood_down": "sfx.voice.crowd.murmur", "reconciled": "sfx.voice.crowd.cheer"}
const ENGINE_VISUALS := ["ballista_bolt", "catapult_stone", "engine"]
## P21: a body hit for damage grunts at most once per this many seconds (not when the blow kills
## it - its death call plays - or staggers it - its stagger call plays).
const HURT_GAP_S := 0.6
## Play 1: one crush sound a body (a stamp's kill and its crush under the foot land together).
const CRUSH_GAP_S := 0.4
## Play 1: a blunt weapon this heavy (WeaponFeel) cracks bone with its light blows too (a hammer, a tree).
const BONE_WEIGHT := 1.15
## P21: footfalls within this distance of the level's water (its "Water_*" visual planes) take the
## surface the mix's level surfaces name for "water" (the Valley's river: "wet").
const WET_MARGIN_M := 6.5
## P28: the voice of a record the mix does not name, by its archetype.
const ARCHETYPE_VOICES := {"troll": "troll", "troll_matriarch": "matriarch", "matriarch": "matriarch",
	"rival_giant": "giant", "cavalry": "horse", "dire_wolf": "dire_wolf"}
## P28: the voice of a record by its short id when neither the mix nor its archetype names one.
const SHORT_ID_VOICES := {"troll_matriarch": "matriarch", "harrok": "giant", "ulfra": "giant", "rival_giant": "giant",
	"cavalry": "horse"}
## P28: projectile visuals that fly indirect fire (a rising whistle at the landing circle).
const INDIRECT_VISUALS := ["catapult_stone"]
## P28: an indirect shot's telegraph is remembered this long for its launch.
const LANDING_MEMORY_S := 15.0
## P28: the incoming whistle sounds this high over the landing circle.
const INCOMING_HEIGHT_M := 1.0
## P28: a size gate's kind by the material of a stage-gated prop.
const GATE_KINDS := {"wood": "timber", "foliage": "timber", "cloth": "timber", "stone": "stone", "iron": "stone"}
## P28: the friendly-settlement arrival - the stage it needs by default, and how far toward the
## settlement from the giant the crowd's gasp sounds.
const ARRIVAL_MIN_STAGE := 4
const ARRIVAL_GASP_M := 25.0

var audio: Node = null
## Requests waiting for Audio's _process: [{"chain", "at", "opts"}].
var queue: Array = []
## Rigs whose footfall is connected (instance id -> true).
var connected_rigs: Dictionary = {}

var _connected: Array = []        ## [[Signal, Callable]] to disconnect on teardown
var _aware: Dictionary = {}       ## entity id -> aware at the last poll
var _gap: Dictionary = {}         ## throttle key -> clock time of the last cue
var _aim_seen: Dictionary = {}    ## "<actor>:<instance>" -> true (aim-lock cues played)
var _projectiles: Dictionary = {} ## projectile id -> visual
var _wet: Dictionary = {}         ## entity id -> in deep water at the last poll
var _water_rects: Array = []      ## Rect2 (x, z) of the level's water planes (P21)
var _water_level := 0             ## instance id of the level node they were read from
var _last_poll_s := -INF
var _walk_since_s := -INF
var _last_step_s := -INF
var _screen_cue_s := -INF
var _dialogue_open := false
## P28: an indirect shot's landing circle by its shooter: actor id -> {"pos", "radius", "s"}.
var _landings: Dictionary = {}
## P28: requests due later (the incoming whistle): [{"due_s", "chain", "at", "opts", "projectile"}].
var _scheduled: Array = []
## P28: the friendly settlements already announced this level visit (audio_region ids).
var _arrived: Dictionary = {}
var _arrival_zone := ""


func setup(p_audio: Node) -> void:
	audio = p_audio
	for sig_name: String in ROUTED_SIGNALS + STATE_SIGNALS:
		if not Events.has_signal(sig_name):
			continue
		var handler := "_on_" + sig_name
		if not has_method(handler):
			continue
		var callable := Callable(self, handler)
		var sig := Signal(Events, sig_name)
		if not sig.is_connected(callable):
			sig.connect(callable)
			_connected.append([sig, callable])
	var vp := get_viewport()
	if vp != null and not vp.gui_focus_changed.is_connected(_on_focus_changed):
		vp.gui_focus_changed.connect(_on_focus_changed)
		_connected.append([vp.gui_focus_changed, Callable(self, "_on_focus_changed")])


func teardown() -> void:
	for pair: Array in _connected:
		var sig: Signal = pair[0]
		if sig.is_connected(pair[1]):
			sig.disconnect(pair[1])
	_connected.clear()
	reset()


func reset() -> void:
	queue.clear()
	_aware.clear()
	_gap.clear()
	_aim_seen.clear()
	_projectiles.clear()
	_wet.clear()
	_water_rects.clear()
	_water_level = 0
	_last_poll_s = -INF
	_walk_since_s = -INF
	_last_step_s = -INF
	_screen_cue_s = -INF
	_dialogue_open = false
	_landings.clear()
	_scheduled.clear()
	_arrived.clear()
	_arrival_zone = ""


func dialogue_open() -> bool:
	return _dialogue_open


func _now() -> float:
	return float(audio.clock_s) if audio != null else 0.0


func _mix() -> Dictionary:
	return audio.get("mix") as Dictionary


func _threat_cfg(key: String) -> float:
	var t: Variant = _mix().get("threat")
	if typeof(t) == TYPE_DICTIONARY and (t as Dictionary).has(key):
		return float(t[key])
	return float(DEFAULT_THREAT.get(key, 0.0))


## Queues one request: `chain` the cue candidates (most specific first), `at` the position
## (Vector3.INF = non-positional), opts as Audio.play takes them.
func request(chain: Array, at: Vector3, opts: Dictionary = {}) -> void:
	queue.append({"chain": chain, "at": at, "opts": opts})


## Called by Audio every frame: the polls, the requests that came due, then every queued request.
func process_frame() -> void:
	var now := _now()
	_poll_aim_locks()
	if now - _last_poll_s >= POLL_S:
		_last_poll_s = now
		_poll_awareness()
		_poll_water()
		_poll_arrival()
	_release_scheduled(now)
	var q := queue
	queue = []
	for r: Dictionary in q:
		audio.call("play_request", r.chain, r.at, r.opts)


## True (and the throttle restarts) when `key` last played at least `gap_s` ago.
func _throttle(key: String, gap_s: float) -> bool:
	var now := _now()
	if now - float(_gap.get(key, -INF)) < gap_s - 1e-6:
		return false
	_gap[key] = now
	return true


# --------------------------------------------------------------------------- lookups

func _player() -> GiantPlayer:
	return audio.call("player") as GiantPlayer


func _player_id() -> String:
	var p := _player()
	return p.entity.entity_id if p != null and p.entity != null else ""


func _entity(id: String) -> CombatEntity:
	return Sim.get_entity(id) if id != "" else null


static func _record(e: CombatEntity) -> Dictionary:
	return GameData.get_record(e.definition_id) if e != null else {}


static func _type_of(e: CombatEntity) -> String:
	return str(_record(e).get("type", ""))


func _is_prop(e: CombatEntity) -> bool:
	return _type_of(e) == "prop"


func _is_player(e: CombatEntity) -> bool:
	return e != null and e.actor != null and e.actor.is_in_group("player")


static func _height(e: CombatEntity) -> float:
	return e.combatant.height_m if e != null and e.combatant != null else 1.8


## Where a body's sound comes from: its place as drawn (N1: a person held in the giant's fist is drawn there, about a
## metre x his scale from the gameplay socket that is its simulated place, and one being let go of where the ease has
## it - SkinnedRig.drawn_point; any other body is drawn where it is).
static func _position(e: CombatEntity) -> Vector3:
	var p := _sim_position(e)
	return SkinnedRig.drawn_point(e.actor, p) if p != Vector3.INF else p


static func _chest(e: CombatEntity) -> Vector3:
	var p := _sim_chest(e)
	return SkinnedRig.drawn_point(e.actor, p) if p != Vector3.INF else p


## The body's simulated place and chest (where the simulation has it).
static func _sim_position(e: CombatEntity) -> Vector3:
	return e.actor.global_position if e != null and is_instance_valid(e.actor) and e.actor.is_inside_tree() \
		else Vector3.INF


static func _sim_chest(e: CombatEntity) -> Vector3:
	var p := _sim_position(e)
	return p + Vector3.UP * _height(e) * 0.6 if p != Vector3.INF else p


## N1: `opts` for a sound of body `e` from the point `at_sim` on it (where the simulation has it), made to follow the
## body as it is drawn while the sound plays when the body is held or being let go of (drawn away from its simulated
## place): the voice is moved each physics frame to that point as drawn (follow_point; Audio.play_request's "follow"),
## so a cry in the fist comes from the fist, through the walk, the eat and the throw's windup, and out of the hand with
## the let-go. A body standing on its own keeps the fixed place it was heard at.
static func following(e: CombatEntity, at_sim: Vector3, opts: Dictionary) -> Dictionary:
	if e == null or at_sim == Vector3.INF or not is_instance_valid(e.actor) or not e.actor.is_inside_tree():
		return opts
	var a := e.actor as Node3D
	if a == null or not (a.has_meta(SkinnedRig.DRAWN_META) or (a.has_method("is_held") and bool(a.call("is_held")))):
		return opts
	var out := opts.duplicate()
	out["follow"] = CueRouter.follow_point.bind(weakref(a), a.global_transform.affine_inverse() * at_sim)
	return out


## N1: the point `local` (in the body's own frame, as the simulation has it) where body `ref` (a WeakRef to it) is
## drawn now; INF once the body is gone (the voice then stays where it was).
static func follow_point(ref: WeakRef, local: Vector3) -> Vector3:
	var a := ref.get_ref() as Node3D
	if a == null or not a.is_inside_tree():
		return Vector3.INF
	return SkinnedRig.drawn_point(a, a.global_transform * local)


## The record's voice: audio_mix.voices; else (P28) by its archetype (ARCHETYPE_VOICES) or its
## short id (a voice's own name, or SHORT_ID_VOICES); default "human".
func voice_of(definition_id: String) -> String:
	var voices: Dictionary = _mix().get("voices", {})
	if voices.has(definition_id):
		return str(voices[definition_id])
	return fallback_voice(definition_id)


## P28: the voice of a record the mix does not name (the M7-M9 creatures until their records
## join audio_mix.voices).
static func fallback_voice(definition_id: String) -> String:
	var arch := str(GameData.get_record(definition_id).get("archetype", ""))
	if ARCHETYPE_VOICES.has(arch):
		return str(ARCHETYPE_VOICES[arch])
	var short := AudioMath.short_id(definition_id)
	if SHORT_ID_VOICES.has(short):
		return str(SHORT_ID_VOICES[short])
	if short in MIX.VOICES and short != "none":
		return short
	return "human"


## The record's material (audio_mix.materials; default "wood").
func material_of(definition_id: String) -> String:
	var materials: Dictionary = _mix().get("materials", {})
	return str(materials.get(definition_id, "wood"))


## The footfall size class of a non-player body: audio_mix.steps, else by archetype (wolf: paw;
## ogre, boss, troll, rival giant: heavy; cavalry: hoof; everything else: human).
func step_class_of(definition_id: String) -> String:
	var steps: Dictionary = _mix().get("steps", {})
	if steps.has(definition_id):
		return str(steps[definition_id])
	match str(GameData.get_record(definition_id).get("archetype", "")):
		"wolf":
			return "paw"
		"ogre", "boss", "troll", "rival_giant":
			return "heavy"
		"cavalry":
			return "hoof"
	return "human"


func _voice_chain(e: CombatEntity, call: String) -> Array:
	var v := voice_of(e.definition_id) if e != null else "human"
	if v == "none":
		return []
	return ["sfx.voice.%s.%s" % [v, voice_call(v, call, _is_player(e))]]


## P28: the call a voice makes: a giant that is not the player bellows where the player roars
## (sfx.voice.giant.roar is the player's own, non-positional roar).
static func voice_call(voice: String, call: String, is_player: bool) -> String:
	if call == "roar" and voice == "giant" and not is_player:
		return "bellow"
	return call


## Queues a voice call of entity `e` (nothing for a voiceless body).
func _voice(e: CombatEntity, call: String, reason: String, priority := 70) -> void:
	var chain := _voice_chain(e, call)
	if chain.is_empty() or e == null:
		return
	request(chain, _chest(e), following(e, _sim_chest(e), {"source_height_m": _height(e), "priority": priority,
		"reason": reason}))


## A node (shrine, waystone, interactable, checkpoint) by its id, or null.
func _node_by_id(id: String) -> Node3D:
	if id == "" or audio == null:
		return null
	for group: String in ["shrines", "waystones", "checkpoints", "interactables", "breakables"]:
		for n in audio.get_tree().get_nodes_in_group(group):
			if not (n is Node3D) or not (n as Node3D).is_inside_tree():
				continue
			for key: String in ["world_id", "checkpoint_id", "interact_id", "entity_id", "npc_id"]:
				var v: Variant = n.get(key)
				if typeof(v) == TYPE_STRING and v == id:
					return n as Node3D
	return null


func _node_position(id: String) -> Vector3:
	var e := _entity(id)
	if e != null:
		var p := _position(e)
		if p != Vector3.INF:
			return p
	var n := _node_by_id(id)
	return n.global_position if n != null else Vector3.INF


func _player_pos() -> Vector3:
	var p := _player()
	return p.global_position if p != null else Vector3.INF


func _ui(cue: String, reason: String) -> void:
	request([cue], Vector3.INF, {"reason": reason})


# --------------------------------------------------------------------------- A impacts

func _on_hit_resolved(_tick: int, result: HitResult) -> void:
	var hit := result.event
	if hit == null:
		return
	var target := _entity(hit.target_id)
	var attacker := _entity(hit.attacker_id)
	var at := hit.hit_point if hit.hit_point != Vector3.ZERO else _sim_chest(target)
	if target != null and at != Vector3.INF:
		at = SkinnedRig.drawn_point(target.actor, at)   # N1: a body held in the fist is struck where it is drawn
	var player_side := _is_player(attacker) or _is_player(target)
	var prio := 90 if player_side else 70
	if hit.action_id == NaturalAbilities.ACTION_ID:
		return   # N1: a mouthful's sound is the gulp (grab_ended "eaten"), no blow's
	match result.outcome:
		HitResult.Outcome.HIT, HitResult.Outcome.GUARD_BROKEN:
			if result.plate.get("state", "") == PlateRules.STATE_ARMOURED:
				# A2: a blow on a titan's intact plate rings on stone (the clank's family), whatever he is
				request(["sfx.hit.stone"], at, {"priority": prio, "reason": "hit_plate", "source_height_m": _height(target)})
				if bool(result.plate.get("guarded", false)):
					# C2: and a blow his guard caught meets the shield's iron-bound face (the guard's block)
					request(["sfx.block.guard"], at, {"priority": prio, "reason": "hit_guarded",
						"source_height_m": _height(target)})
			elif _is_prop(target) or (target != null and voice_of(target.definition_id) == "none"):
				# props, and voiceless bodies such as the sparring post, sound like what they are made of (P21)
				request(["sfx.hit.%s" % material_of(target.definition_id)], at,
					{"priority": 60 if not player_side else prio, "reason": "hit_prop", "source_height_m": _height(target)})
			else:
				var armor := "armor" if target != null and target.combatant.armor_total() >= ARMOR_HEAVY else "flesh"
				var feel := blow_feel(hit, attacker.actor if attacker != null else null)
				request(["sfx.hit.%s.%s" % [armor, _weight(hit)]], at,
					{"priority": prio, "reason": "hit", "source_height_m": _height(target), "pitch": feel.pitch,
						"volume_db": feel.volume_db})
				var layer := blow_layer(hit, str(feel.family), armor == "armor")
				if layer != "":
					# Play 1: what struck it - a blunt heavy blow's bone crack, a blade's slice - under the hit
					request([layer], at, {"priority": prio - 5, "reason": "hit_layer", "source_height_m": _height(target),
						"pitch": feel.pitch, "volume_db": feel.volume_db})
			if result.killed and target != null and not _is_prop(target) and is_stomp(hit.action_id) \
					and _throttle("crush:" + target.entity_id, CRUSH_GAP_S):
				# Play 1: a stamp or a stomp that kills a body crushes it (its own crunch and thud)
				request(["sfx.body.crush"], at, {"priority": 88, "reason": "crush"})
			if result.crit:
				request(["sfx.hit.crit"], at, {"priority": prio, "reason": "crit"})
			if result.outcome == HitResult.Outcome.GUARD_BROKEN:
				request(["sfx.guard_break"], _chest(target), {"priority": 85, "reason": "guard_break"})
			if _is_player(target) and result.health_damage > 0:
				var heavy := float(result.health_damage) >= HURT_HEAVY_FRACTION * target.combatant.pools.health_max
				request(["sfx.player.hurt.heavy", "sfx.player.hurt"] if heavy else ["sfx.player.hurt"],
					_chest(target), {"priority": 100, "reason": "hurt"})
			elif target != null and not _is_prop(target) and result.health_damage > 0 and not result.killed \
					and not result.poise_broken and result.stagger_s <= 0.0 \
					and _throttle("hurt:" + target.entity_id, HURT_GAP_S):
				# P21: every voice has a hurt call (§4.1 voices); a blow that kills or staggers is voiced
				# by entity_died or staggered instead
				_voice(target, "hurt", "hurt")
		HitResult.Outcome.BLOCKED:
			request(["sfx.block.player"] if _is_player(target) else ["sfx.block.guard"], _chest(target),
				{"priority": 85, "reason": "block"})
		HitResult.Outcome.PARRIED:
			request(["sfx.parry"], _chest(target), {"priority": 85, "reason": "parry"})
		HitResult.Outcome.IMMUNE:
			request(["sfx.hit.immune"], at, {"priority": 60, "reason": "immune"})
		_:
			pass   # EVADED (the dodge has its own sound), IGNORED
	if result.outcome != HitResult.Outcome.IGNORED and audio.get("music") != null:
		var other: CombatEntity = target if _is_player(attacker) else (attacker if _is_player(target) else null)
		if other != null and other.team == CombatEntity.Team.ENEMY and not _is_prop(other):
			var p := _player()
			var ratio := float(((_mix().get("intensity", {})) as Dictionary).get("lesser_height_ratio", 0.3))
			var counts := AudioMath.threat_counts(_height(other), _height(p.entity) if p != null else 3.66,
				MusicDirector.is_special(other.actor) if other.actor != null else false, ratio)
			audio.music.note_player_hit(counts)
		elif other != null and other == attacker and other.team == CombatEntity.Team.ENEMY and other.actor is SiegeEngine:
			# M9 gate (final; the final audit's F4/F12): a hostile engine's shot that reaches the giant is its crew's
			# blow, and crews always count (decision 6) - combat for hit_recent_s. Its projectile belongs to the
			# engine's prop entity, which the line above leaves out with every other prop (crates, walls, nests),
			# so since the combat cap (audio_math) a barrage from beyond 40 m stayed at danger.
			audio.music.note_player_hit(true)


## C3: the mass layer's volume offset for a giant `height_m` tall.
static func mass_swing_db(height_m: float) -> float:
	return clampf(MASS_SWING_DB_PER_DOUBLING * log(maxf(height_m, 0.01) / MASS_SWING_MIN_M) / log(2.0), 0.0,
		MASS_SWING_MAX_DB)


## Play 1: a weapon's feel on its hit sound: {"family", "pitch", "volume_db"} - a heavier weapon (WeaponFeel) a little
## lower and louder, a lighter one higher and softer (an axe's as it was).
static func blow_feel(hit: HitEvent, attacker: Object) -> Dictionary:
	var def := GameData.get_action(hit.action_id) if hit != null else null
	var family := WeaponFeel.family_of(attacker) if def != null and def.hit_shape == "weapon_arc" else ""
	var w := WeaponFeel.weight(family)
	return {"family": family, "pitch": pow(w, -0.35), "volume_db": 4.0 * log(w) / log(2.0)}


## Play 1: the layer under a weapon's blow on a body: a cutting weapon's slice (not on armour - it rings), a blunt one's
## bone crack on a heavy blow or from a heavy weapon (hammer, tree); "" for none.
static func blow_layer(hit: HitEvent, family: String, armoured: bool) -> String:
	if family in WeaponFeel.CUTTING:
		return "" if armoured else "sfx.hit.cut"
	if family in WeaponFeel.BLUNT and (_weight(hit) == "heavy" or WeaponFeel.weight(family) >= BONE_WEIGHT):
		return "sfx.hit.bone"
	return ""


## Play 1: a stamp or a stomp (the foot's blow: a low strike's stamp, Heavy Footfall, Titan Stomp, ...).
static func is_stomp(action_id: String) -> bool:
	if CrushRules.STOMP_ACTIONS.has(action_id):
		return true
	var def := GameData.get_action(action_id)
	return def != null and def.hit_shape == "foot_stamp"


## "heavy" for heavies and for anything over power 50, else "light".
static func _weight(hit: HitEvent) -> String:
	var def := GameData.get_action(hit.action_id)
	if def != null and (def.kind == "heavy" or def.power > HEAVY_POWER):
		return "heavy"
	return "light"


func _on_attack_clanked(_tick: int, _actor_id: String, _instance_id: int, point: Vector3) -> void:
	request(["sfx.clank.stone"], point, {"priority": 60, "reason": "clank"})


# --------------------------------------------------------------------------- B swings and movement, D abilities

func _on_ability_started(_tick: int, actor_id: String, action_id: String, _instance_id: int) -> void:
	var e := _entity(actor_id)
	var def := GameData.get_action(action_id)
	if e == null or def == null:
		return
	if _is_player(e):
		_player_action(e, def)
		return
	if def.kind == "enemy_attack" or def.is_attack():
		# P21: an action named "..._roar" (the Ogre King's phase roar) voices a roar, else an attack call
		if AudioMath.short_id(def.id).ends_with("roar"):
			var chain := _voice_chain(e, "roar") + _voice_chain(e, "attack")
			if not chain.is_empty():
				request(chain, _chest(e), {"source_height_m": _height(e), "priority": 75, "reason": "roar"})
		else:
			_voice(e, "attack", "attack")
		if def.hit_shape == "weapon_arc":
			var weapon: Variant = e.actor.get("weapon")
			var fam := str(SWING_FAMILIES.get(str((weapon as Dictionary).get("family", "")), "")) \
				if typeof(weapon) == TYPE_DICTIONARY else ""
			if fam != "":
				request(["sfx.swing.%s.%s" % [fam, "heavy" if def.power > HEAVY_POWER else "light"]], _chest(e),
					{"priority": 70, "reason": "swing", "source_height_m": _height(e)})
		if def.has_tag("Charge") and str(_record(e).get("archetype", "")) == "cavalry":
			request(["sfx.cavalry.charge"], _chest(e), {"priority": 75, "reason": "charge"})


func _player_action(e: CombatEntity, def: ActionDef) -> void:
	var p := e.actor as GiantPlayer
	var pivot := _chest(e)
	if p != null:
		pivot = p.global_transform * p.weapon_pivot
	if def.hit_shape == "foot_stamp" and def.kind in ["light", "heavy"]:
		# C3b (decision C3b-1): a stamp or a stomp - no weapon's whoosh; from stage 4 the mass of the leg's swing down
		# (the swing's mass layer) at his hips; the blow itself is the pulse's (area_pulse: the stomp's impact)
		var hh := _height(e)
		if hh >= MASS_SWING_MIN_M:
			request(["sfx.swing.mass.%s" % def.kind], _position(e) + Vector3.UP * hh * 0.45, {"priority": 88,
				"reason": "swing_mass", "source_height_m": hh, "volume_db": mass_swing_db(hh) - 3.0, "own": true})
		return
	match def.kind:
		"light", "heavy":
			var weapon: Dictionary = p.weapon if p != null else {}
			var fam := str(SWING_FAMILIES.get(str(weapon.get("family", "club")), "blunt"))
			var h := _height(e)
			# C3: the whoosh is pitched by the giant's size (a bigger arm, a longer, lower rush), and from
			# stage 4 a mass layer carries the air the blow pushes aside, louder with his size
			request(["sfx.swing.%s.%s" % [fam, def.kind]], pivot, {"priority": 90, "reason": "swing",
				"source_height_m": h, "own": true})
			if h >= MASS_SWING_MIN_M:
				request(["sfx.swing.mass.%s" % def.kind], pivot, {"priority": 88, "reason": "swing_mass",
					"source_height_m": h, "volume_db": mass_swing_db(h), "own": true})
		"dodge":
			var style := str(p.profile.get("dodge_style", "roll")) if p != null else "roll"
			request(["sfx.dodge.%s" % style], _position(e), {"priority": 90, "reason": "dodge"})
		"block":
			request(["sfx.block.raise"], pivot, {"priority": 85, "reason": "block_raise"})
		"jump":
			_walk_since_s = _now()   # a jump: back to the full footfall (a new walk starts)
			request(["sfx.jump"], _position(e), {"priority": 90, "reason": "jump"})
		"ability", "ultimate":
			if def.id == NaturalAbilities.EAT_ID:
				return   # N1: the hand to the mouth is quiet; the gulp comes with the bite (grab_ended "eaten")
			var short := AudioMath.short_id(def.id)
			request(["sfx.ability.%s.cast" % short, "sfx.ability.default.cast"], _chest(e),
				{"priority": 90, "reason": "cast"})


func _on_area_pulse(_tick: int, actor_id: String, action_id: String, center: Vector3, _radius: float) -> void:
	var e := _entity(actor_id)
	var short := AudioMath.short_id(action_id)
	var opts := {"priority": 90 if _is_player(e) else 80, "reason": "pulse", "source_height_m": _height(e)}
	var def := GameData.get_action(action_id)
	if def != null and def.hit_shape == "foot_stamp":
		opts["volume_db"] = STAMP_THUD_DB   # C3b: the stamp's thud under the blow it lands with
	request(["sfx.ability.%s.impact" % short, "sfx.impact.stomp"], center, opts)
	if _is_player(e):
		_walk_since_s = _now()   # a stomp: back to the full footfall (a new walk starts)
		if audio.get("ambience") != null:
			audio.ambience.on_giant_impact(center)


func _on_ability_effect(_tick: int, actor_id: String, action_id: String, kind: String, center: Vector3,
		_radius: float, _yaw: float, _arc_deg: float) -> void:
	var suffix := str({"sector": "sweep", "roar": "roar", "self_buff": "on", "cast": "cast", "breath": "breath"}.get(kind,
		""))
	if suffix == "":
		return   # aim_preview: a preview, not an effect
	var e := _entity(actor_id)
	var at := center if center != Vector3.ZERO else _chest(e)
	if kind in ["roar", "self_buff"]:
		at = _chest(e)
	var chain: Array = ["sfx.ability.%s.%s" % [AudioMath.short_id(action_id), suffix]]
	if kind == "roar" and e != null:
		var v := "giant" if _is_player(e) else voice_of(e.definition_id)
		if v != "none":
			chain.append("sfx.voice.%s.%s" % [v, voice_call(v, "roar", _is_player(e))])
	request(chain, at, {"priority": 90 if _is_player(e) else 75, "reason": "effect", "source_height_m": _height(e)})


func _on_status_applied(_tick: int, entity_id: String, status_id: String, _source_id: String, _duration_s: float) -> void:
	var e := _entity(entity_id)
	if e == null:
		return
	var tags: Array = GameData.get_record(status_id).get("tags", [])
	if _is_player(e) and tags.has("Slow"):
		request(["sfx.status.slow"], _chest(e), {"priority": 80, "reason": "status"})
	elif status_id.ends_with("burning") or tags.has("Burning"):
		request(["sfx.status.burning"], _chest(e), {"priority": 60, "reason": "status"})
	elif tags.has("Regeneration") and str(_record(e).get("archetype", "")) == "troll":
		request(["sfx.troll.regrow"], _chest(e), {"priority": 60, "reason": "status"})


func _on_status_expired(_tick: int, entity_id: String, status_id: String) -> void:
	var e := _entity(entity_id)
	if e == null or not _is_player(e):
		return
	var tags: Array = GameData.get_record(status_id).get("tags", [])
	if tags.has("Buff") and not status_id.begins_with("status.debug") and not status_id.begins_with("status.bot"):
		request(["sfx.status.%s.off" % AudioMath.short_id(status_id)], _chest(e), {"priority": 80, "reason": "status_off"})


func _on_projectile_spawned(_tick: int, projectile_id: int, owner_id: String, action_id: String,
		position: Vector3, velocity: Vector3, visual: String) -> void:
	_projectiles[projectile_id] = visual
	if _projectiles.size() > 256:
		_projectiles.erase(_projectiles.keys()[0])
	var e := _entity(owner_id)
	var prio := 90 if _is_player(e) else (95 if ENGINE_VISUALS.has(visual) else 70)
	request(["sfx.projectile.%s.launch" % visual], position, {"priority": prio, "reason": "launch"})
	if not _is_player(e) and (INDIRECT_VISUALS.has(visual) or is_indirect(GameData.get_action(action_id))):
		_schedule_incoming(projectile_id, owner_id, action_id, position, velocity)


func _on_projectile_impact(_tick: int, projectile_id: int, position: Vector3, hit_entity_id: String) -> void:
	var visual := str(_projectiles.get(projectile_id, ""))
	_projectiles.erase(projectile_id)
	_drop_scheduled(projectile_id)
	if hit_entity_id != "" or visual == "":
		return   # a hit on an entity sounds through hit_resolved
	request(["sfx.impact.%s" % visual], position, {"priority": 70, "reason": "impact"})
	if visual == "thrown_body":   # W1: the body landing - a dull thud, earth and a scuff
		request(["sfx.w1.body_land"], position, {"priority": 72, "reason": "impact"})


func _on_grab_started(_tick: int, holder_id: String, target_id: String) -> void:
	request(["sfx.grab.seize"], _chest(_entity(holder_id)), {"priority": 90, "reason": "grab"})
	# W1: the hand sweeping in, and a person's startled cry as it closes (a man's or a woman's)
	var t := _entity(target_id)
	request(["sfx.w1.grab"], _chest(t) if t != null else _chest(_entity(holder_id)), {"priority": 80, "reason": "grab"})
	if t != null and t.is_alive() and PlayerGrab.is_person(t):
		# (N1: the cry comes from the person as drawn, and goes with them up into the fist)
		request(["sfx.w1.shout." + shout_voice(t)], _chest(t), following(t, _sim_chest(t), {"source_height_m": _height(t),
			"priority": 85, "reason": "grab"}))


func _on_grab_ended(_tick: int, holder_id: String, _target_id: String, reason: String) -> void:
	var cue := str({"thrown": "sfx.grab.throw", "dropped": "sfx.grab.drop", "crushed": "sfx.grab.crush"}.get(reason, ""))
	if cue != "":
		request([cue], _chest(_entity(holder_id)), {"priority": 90, "reason": "grab_" + reason})
	if reason == "thrown":
		request(["sfx.w1.throw"], _chest(_entity(holder_id)), {"priority": 85, "reason": "grab_thrown"})
	elif reason == "eaten":   # N1: a muffled chomp and a round swallow at his mouth
		request([GULP], _mouth(_entity(holder_id)), {"priority": 90, "reason": "grab_eaten", "own": true})


## W1: whose startled cry a picked-up person gives: "female" for a woman's body (the people manifest's facts for
## its rig's role and variant), else "male".
static func shout_voice(e: CombatEntity) -> String:
	var actor: Variant = e.actor if e != null else null
	var rig: Variant = (actor as Node).get_node_or_null("Visual") if actor is Node else null
	var look: Variant = (rig as Object).get("look") if rig != null and "look" in rig else null
	if typeof(look) == TYPE_DICTIONARY:
		var role := str((look as Dictionary).get("role", ""))
		if PersonModel.sex_of(role, str((look as Dictionary).get("variant", ""))) == "female":
			return "female"
	return "male"


# --------------------------------------------------------------------------- E voices

func _on_entity_died(_tick: int, entity_id: String, _killer_id: String) -> void:
	var e := _entity(entity_id)
	if e == null or _is_prop(e):
		return
	if _is_player(e):
		if audio.get("music") != null:
			audio.music.on_player_died()
		request(["sfx.player.death"], _chest(e), {"priority": 100, "reason": "death"})
		return
	if e.actor != null and is_instance_valid(e.actor) and e.actor.has_meta(NaturalAbilities.EATEN_META):
		return   # N1: eaten - no cry and no fall; the gulp is the sound
	_voice(e, "death", "death")
	var h := _height(e)
	var size := "huge" if h >= BODY_HUGE_M else ("large" if h >= BODY_LARGE_M else "small")
	request(["sfx.body.fall.%s" % size], _position(e), {"priority": 60, "reason": "fall", "source_height_m": h})


func _on_staggered(_tick: int, entity_id: String, _duration_s: float, _reason: String) -> void:
	var e := _entity(entity_id)
	if e == null or _is_prop(e):
		return
	if _is_player(e):
		request(["sfx.player.stagger"], _chest(e), {"priority": 100, "reason": "stagger"})
	else:
		_voice(e, "stagger", "stagger")


func _on_morale_changed(_tick: int, entity_id: String, _morale: float, _delta: float, reason: String) -> void:
	if reason == "awe":
		_voice(_entity(entity_id), "awe", "awe")


func _on_enemy_routed(_tick: int, entity_id: String, encounter_id: String) -> void:
	var key := "flee:" + (encounter_id if encounter_id != "" else entity_id)
	if _throttle(key, _threat_cfg("flee_gap_s")):
		_voice(_entity(entity_id), "flee", "flee")


func _on_dialogue_started(_tick: int, _dialogue_id: String, npc_id: String) -> void:
	_dialogue_open = true
	var e := _entity(npc_id)
	var at := _chest(e)
	var voice := "talker"
	if e != null:
		voice = voice_of(e.definition_id)
	else:
		var n := _node_by_id(npc_id)
		at = n.global_position + Vector3.UP * 1.5 if n != null else Vector3.INF
		var npc_rec := GameData.get_record(npc_id)
		if not npc_rec.is_empty():
			voice = voice_of(npc_id)
	if voice != "none":
		request(["sfx.voice.%s.greet" % voice], at, {"priority": 70, "reason": "greet"})


func _on_dialogue_outcome(_tick: int, _dialogue_id: String, outcome: String) -> void:
	if outcome == "intimidate":
		request(["sfx.voice.giant.intimidate"], _player_pos() + Vector3.UP * 3.0, {"priority": 90, "reason": "intimidate"})


func _on_dialogue_ended(_tick: int, _dialogue_id: String) -> void:
	_dialogue_open = false


func _on_faction_changed(_tick: int, faction: String, state: String) -> void:
	var cue := str(FACTION_CUES.get(state, ""))
	if cue == "":
		return
	request([cue], _nearest_member(faction), {"priority": 70, "reason": "faction"})


## The position of the faction member nearest the giant (the giant's own when none is near).
func _nearest_member(faction: String) -> Vector3:
	var ppos := _player_pos()
	var best := Vector3.INF
	var best_d := INF
	for group: String in ["npcs", "enemies", "civilians"]:
		for n in audio.get_tree().get_nodes_in_group(group):
			if not (n is Node3D) or str(n.get("faction")) != faction:
				continue
			var d := (n as Node3D).global_position.distance_to(ppos) if ppos != Vector3.INF else 0.0
			if d < best_d:
				best_d = d
				best = (n as Node3D).global_position + Vector3.UP * 1.5
	return best if best != Vector3.INF else ppos


# --------------------------------------------------------------------------- F threat cues

func _on_telegraph_started(_tick: int, actor_id: String, action_id: String, target_id: String, shape: String,
		origin: Vector3, _yaw: float, radius: float, _length: float, _duration_s: float) -> void:
	var def := GameData.get_action(action_id)
	# P28: an indirect shot's telegraph is its landing circle (the whistle plays there at the launch)
	if is_indirect(def):
		_landings[actor_id] = {"pos": origin, "radius": radius, "s": _now()}
	var p := _player()
	if p == null or p.entity == null:
		return
	var attacker := _entity(actor_id)
	var src := _chest(attacker) if attacker != null else origin
	if src == Vector3.INF:
		src = origin
	# a formation's band brace: one wall cue per formation per brace cycle
	if def != null and def.hit_shape == "band_pulse":
		var fid := _formation_of(attacker, actor_id)
		if _throttle("wall:" + fid, _threat_cfg("wall_merge_s")):
			request(["sfx.threat.windup.wall"], src, {"priority": 100, "reason": "brace"})
			audio.music.note_telegraph()
		return
	if target_id != p.entity.entity_id:
		return
	audio.music.note_telegraph()
	var scale := float(audio.call("distance_scale"))
	var dist := src.distance_to(p.global_position)
	var prio := 80 if dist <= _threat_cfg("windup_near_m") * scale else 70
	request(["sfx.threat.windup.%s" % shape], src, {"priority": prio, "reason": "windup"})
	if threat_wants_sting(src, dist, scale):
		var opts := {"priority": 100, "reason": "sting", "max_health": p.entity.combatant.pools.health_max,
			"expected_damage": INF, "poise_ratio": 1.0}
		if attacker != null and def != null:
			var weapon: Variant = attacker.actor.get("weapon") if attacker.actor != null else {}
			opts.expected_damage = AudioMath.expected_damage(def, attacker.combatant,
				weapon if typeof(weapon) == TYPE_DICTIONARY else {}, p.entity.combatant)
			opts.poise_ratio = CombatRules.poise_scale(_height(attacker), _height(p.entity))
		request(["sfx.threat.sting"], src, opts)


## True when a threat at `src` (dist metres from the giant) is off camera or far (decision 7):
## outside offscreen_fov_factor x the camera's field of view, or beyond far_m x the scale.
func threat_wants_sting(src: Vector3, dist: float, scale: float) -> bool:
	if dist > _threat_cfg("far_m") * scale:
		return true
	var cam: Camera3D = null
	var p := _player()
	if p != null and p.camera_rig != null:
		cam = p.camera_rig.camera
	if cam == null and audio.get_viewport() != null:
		cam = audio.get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		return false
	return AudioMath.off_camera(cam.global_position, -cam.global_basis.z, src, cam.fov,
		_threat_cfg("offscreen_fov_factor"))


func _formation_of(e: CombatEntity, actor_id: String) -> String:
	if e != null and e.actor != null:
		for key in ["formation_id", "encounter_id"]:
			var v: Variant = e.actor.get(key)
			if typeof(v) == TYPE_STRING and v != "":
				return v
	return actor_id


## Ranged aim commits (decision 24 of M2-M5): when a projectile action's windup passes
## tracking_fraction, the aim is locked: sfx.threat.aim_lock at the attacker, once per shot.
func _poll_aim_locks() -> void:
	var pid := _player_id()
	if pid == "":
		return
	for n in audio.get_tree().get_nodes_in_group(EnemyActor.RANGED_GROUP):
		var actor := n as EnemyActor
		if actor == null or actor.controller == null or actor.brain == null:
			continue
		var a := actor.controller.action
		if a == null or a.hit_shape != "projectile" or actor.controller.phase() != ActionDef.Phase.WINDUP:
			continue
		if actor.brain.target_id != pid or actor.controller.elapsed < EnemyActor.aim_lock_tick(a):
			continue
		var key := "%s:%d" % [actor.entity.entity_id, actor.controller.instance_id]
		if _aim_seen.has(key):
			continue
		_aim_seen[key] = true
		if _aim_seen.size() > 128:
			_aim_seen.erase(_aim_seen.keys()[0])
		request(["sfx.threat.aim_lock"], _chest(actor.entity), {"priority": 100, "reason": "aim_lock"})


## Awareness edges of enemies near the giant: one alert bark per encounter per alert_gap_s.
func _poll_awareness() -> void:
	var ppos := _player_pos()
	if ppos == Vector3.INF:
		_aware.clear()
		return
	var radius := _threat_cfg("alert_radius_m") * float(audio.call("distance_scale"))
	var seen := {}
	for n in audio.get_tree().get_nodes_in_group("enemies"):
		var actor := n as EnemyActor
		if actor == null or actor.brain == null or actor.entity == null or not actor.entity.is_alive():
			continue
		var id := actor.entity.entity_id
		var aware := actor.brain.aware
		seen[id] = aware
		if aware and not bool(_aware.get(id, true)) and actor.global_position.distance_to(ppos) <= radius:
			var key := "alert:" + (actor.encounter_id if actor.encounter_id != "" else id)
			if _throttle(key, _threat_cfg("alert_gap_s")):
				_voice(actor.entity, "alert", "alert")
	_aware = seen


## Water entries (when the level answers water_at): the giant or a heavy body entering water
## deeper than 0.5 m splashes.
func _poll_water() -> void:
	var lv: Node = audio.call("level_node")
	if lv == null or not lv.has_method("water_at"):
		return
	var bodies: Array = []
	var p := _player()
	if p != null and p.entity != null:
		bodies.append(p.entity)
	for n in audio.get_tree().get_nodes_in_group("enemies"):
		var e: Variant = n.get("entity")
		if e is CombatEntity and step_class_of((e as CombatEntity).definition_id) == "heavy":
			bodies.append(e)
	for e: CombatEntity in bodies:
		var pos := _position(e)
		if pos == Vector3.INF:
			continue
		var depth := float(audio.call("water_depth_at", pos))
		var wet := depth > SPLASH_DEPTH_M
		if wet and not bool(_wet.get(e.entity_id, false)):
			var size := "large" if _height(e) >= BREAK_LARGE_M else "small"
			request(["sfx.world.splash.%s" % size], pos, {"priority": 60, "reason": "splash", "source_height_m": _height(e)})
		_wet[e.entity_id] = wet


# --------------------------------------------------------------------------- G world objects

func _prop_material(world_id: String) -> String:
	var e := _entity(world_id)
	if e != null:
		return material_of(e.definition_id)
	var n := _node_by_id(world_id)
	var pid: Variant = n.get("prop_id") if n != null else null
	return material_of(str(pid)) if typeof(pid) == TYPE_STRING else "wood"


func _prop_height(world_id: String) -> float:
	var e := _entity(world_id)
	if e != null:
		return float(_record(e).get("height_m", _height(e)))
	return 1.0


func _on_object_stage_changed(_tick: int, world_id: String, _stage_index: int, _stage_id: String) -> void:
	request(["sfx.crack.%s" % _prop_material(world_id)], _node_position(world_id), {"priority": 60, "reason": "crack"})


func _on_object_destroyed(_tick: int, world_id: String, _by_entity_id: String) -> void:
	var size := "large" if _prop_height(world_id) >= BREAK_LARGE_M else "small"
	request(["sfx.break.%s.%s" % [_prop_material(world_id), size]], _node_position(world_id),
		{"priority": 60, "reason": "break", "source_height_m": _prop_height(world_id)})
	if world_id == LAST_CHAIN_ID:
		# E4: the last chain torn out - its links run back into the mountain, and the ground answers under the Horns
		request(["sfx.world.last_chain"], _node_position(world_id), {"priority": 90, "reason": "last_chain"})
		request(["sfx.world.growth.quake"], _node_position(world_id), {"priority": 85, "reason": "last_chain"})


## E4: the last chain's seal (prop.last_chain at the Hornstone).
const LAST_CHAIN_ID := "world.horns.last_chain"


func _on_object_opened(_tick: int, world_id: String, _reason: String) -> void:
	request(["sfx.world.open.%s" % _prop_material(world_id)], _node_position(world_id), {"priority": 60, "reason": "open"})


func _on_growth_changed(_tick: int, entity_id: String, old_stage: int, new_stage: int) -> void:
	var e := _entity(entity_id)
	if not _is_player(e):
		return
	if audio.get("music") != null:
		audio.music.play_stinger("mus.stinger.growth", 80)
	if new_stage >= PlayerGrowth.COLOSSUS_STAGE and new_stage > old_stage:
		# D3: a colossus's growth is lower and longer, and the ground quakes under the body's new weight
		request(["sfx.world.growth.colossus", "sfx.world.growth"], _position(e), {"priority": 90, "reason": "growth"})
		request(["sfx.world.growth.quake"], _position(e), {"priority": 85, "reason": "growth"})
		return
	request(["sfx.world.growth"], _position(e), {"priority": 90, "reason": "growth"})


func _on_shrine_activated(_tick: int, shrine_id: String) -> void:
	request(["sfx.world.shrine_wake"], _node_position(shrine_id), {"priority": 60, "reason": "shrine"})


func _on_shrine_rested(_tick: int, shrine_id: String) -> void:
	request(["sfx.world.shrine_rest"], _node_position(shrine_id), {"priority": 60, "reason": "rest"})


func _on_checkpoint_reached(_tick: int, checkpoint_id: String, kind: String) -> void:
	if kind == "waystone":
		request(["sfx.world.waystone"], _node_position(checkpoint_id), {"priority": 60, "reason": "waystone"})


func _on_interacted(_tick: int, _actor_id: String, interact_id: String) -> void:
	var n := _node_by_id(interact_id)
	if n == null or n is Shrine or n is Waystone:
		return   # shrines and waystones sound through their own events
	var script := n.get_script() as Script
	var kind := ""
	while script != null and kind == "":
		kind = str(INTERACT_KINDS.get(str(script.get_global_name()), ""))
		script = script.get_base_script()
	if kind == "":
		return
	request(["sfx.world.interact.%s" % kind], n.global_position + Vector3.UP, {"priority": 60, "reason": "interact"})


func _on_upgrade_applied(_tick: int, _from_weapon: String, _to_weapon: String) -> void:
	request(["sfx.world.forge_upgrade"], _player_pos(), {"priority": 60, "reason": "upgrade"})


## B1: a forge's work on armour or a titan weapon sounds as its reforge does; the Equipment tab's changes are silent.
func _on_armour_changed(_tick: int, kind: String, _id: String) -> void:
	if kind in ["crafted", "refit", "perk"]:
		request(["sfx.world.forge_upgrade"], _player_pos(), {"priority": 60, "reason": "upgrade"})


## The boss music, in the phase the boss fights in now, and the arena's gate when the arena itself
## engaged at this tick. M8 gate (F11): a yield decided as a fight (Harrok struck rises) emits
## boss_engaged again - the music comes back in his phase, and the gate, long shut, makes no sound.
func _on_boss_engaged(tick: int, boss_id: String) -> void:
	audio.music.on_boss_engaged(boss_id, _boss_phase_now(boss_id))
	var arena: BossArena = null
	for n in audio.get_tree().get_nodes_in_group(BossArena.GROUP):
		if n is BossArena and (n as BossArena).boss_id == boss_id:
			arena = n
	if arena != null and arena.gate != null and arena.engaged_tick == tick:
		request(["sfx.world.gate_iron"], arena.gate.global_position, {"priority": 60, "reason": "arena_gate"})


## The phase the boss `boss_id` fights in now (its actor's boss_phase(), or its battle's; 1 when
## unknown): 1 on a fresh engagement, later when a yielded boss rises to fight on (M8 gate F11).
func _boss_phase_now(boss_id: String) -> int:
	var e := Sim.get_entity(boss_id)
	if e != null and is_instance_valid(e.actor) and e.actor.has_method("boss_phase"):
		return maxi(1, int(e.actor.call("boss_phase")))
	for n in audio.get_tree().get_nodes_in_group("battle_bosses"):
		if str(n.get("battle_id")) == boss_id and n.has_method("boss_phase"):
			return maxi(1, int(n.call("boss_phase")))
	return 1


func _on_boss_phase_changed(_tick: int, boss_id: String, phase: int) -> void:
	audio.music.on_boss_phase_changed(boss_id, phase)


func _on_boss_defeated(_tick: int, boss_id: String) -> void:
	audio.music.on_boss_finished(boss_id, "victory")


func _on_slice_completed(_tick: int) -> void:
	audio.music.on_slice_completed()


# --------------------------------------------------------------------------- H interface

func _on_action_rejected(_tick: int, actor_id: String, _action_id: String, _reason: String) -> void:
	if actor_id == _player_id() and _throttle("denied", _threat_cfg("denied_gap_s")):
		_ui("sfx.ui.denied", "rejected")


func _on_growth_blocked(_tick: int, _entity_id: String, _reason: String, _message: String) -> void:
	if _throttle("denied", _threat_cfg("denied_gap_s")):
		_ui("sfx.ui.denied", "growth_blocked")


func _on_checkpoint_saved(_tick: int, _checkpoint_id: String, ok: bool, _message: String) -> void:
	if ok:
		_ui("sfx.ui.saved", "saved")


func _on_loot_awarded(_tick: int, _world_id: String, _item_id: String, _count: int, _recipient_id: String) -> void:
	_ui("sfx.ui.loot", "loot")


func _on_item_added(_tick: int, item_id: String, _count: int, _source: String) -> void:
	var rec := GameData.get_record(item_id)
	var chain: Array = ["sfx.ui.item"]
	if str(rec.get("category", "")) == "quest":
		chain = ["sfx.ui.item.quest", "sfx.ui.item"]
	elif item_id.contains("iron"):
		chain = ["sfx.ui.item.metal", "sfx.ui.item"]
	request(chain, Vector3.INF, {"reason": "item"})


func _on_weapon_equipped(_tick: int, entity_id: String, weapon_id: String) -> void:
	if entity_id != _player_id():
		return
	var fam := str(GameData.get_record(weapon_id).get("family", ""))
	request(["sfx.ui.equip.%s" % fam, "sfx.ui.equip"], Vector3.INF, {"reason": "equip"})


func _on_level_changed(_tick: int, old_level: int, new_level: int) -> void:
	audio.music.play_stinger("mus.stinger.level_up", 80)
	if new_level <= old_level:
		return
	# N1: a bell on the UI bus (heard however low the music is), one per level gained: an award of several levels
	# rings them LEVEL_DING_STAGGER_S apart, at most LEVEL_DING_MAX
	_ui(LEVEL_DING, "level_up")
	var now := _now()
	for i in range(1, mini(new_level - old_level, LEVEL_DING_MAX)):
		_scheduled.append({"due_s": now + LEVEL_DING_STAGGER_S * i, "chain": [LEVEL_DING], "at": Vector3.INF,
			"opts": {"reason": "level_up"}})


func _on_ability_learned(_tick: int, _action_id: String, _slot_key: String) -> void:
	_ui("sfx.ui.ability_learned", "learned")


func _on_attributes_changed(_tick: int) -> void:
	_ui("sfx.ui.select", "attributes")


func _on_loadout_changed(_tick: int, entity_id: String) -> void:
	if entity_id == _player_id():
		_ui("sfx.ui.select", "loadout")


func _on_quest_started(_tick: int, _quest_id: String) -> void:
	_ui("sfx.ui.quest_new", "quest")


func _on_quest_stage_changed(_tick: int, _quest_id: String, _stage_id: String) -> void:
	audio.music.play_stinger("mus.stinger.quest", 60)


func _on_quest_completed(_tick: int, _quest_id: String) -> void:
	audio.music.play_stinger("mus.stinger.quest_complete", 70)


func _on_tutorial_shown(_tick: int, _prompt_id: String) -> void:
	_ui("sfx.ui.tip", "tip")


func _on_lock_target_changed(actor_id: String, target_id: String, _reason: String) -> void:
	if actor_id != _player_id():
		return
	_ui("sfx.ui.lock_off" if target_id == "" else "sfx.ui.lock_on", "lock")


func _on_camera_mode_changed(_mode: int) -> void:
	_ui("sfx.ui.camera", "camera")


func _on_hud_message(_text: String, kind: String) -> void:
	if kind in ["warn", "bad"]:
		_ui("sfx.ui.warn", "warn")


## A node joined the tree (Audio's node_added): rigs get their footfalls wired, screens their
## open and close cues.
func on_node_added(node: Node) -> void:
	if node is ActorRig or (node is QuadrupedRig and node.has_signal(&"footfall")):
		var id := node.get_instance_id()
		if not connected_rigs.has(id):
			connected_rigs[id] = true
			node.connect(&"footfall", _on_footfall.bind(node))
			node.tree_exiting.connect(_on_rig_exiting.bind(id), CONNECT_ONE_SHOT)
	elif node is UiScreen:
		var screen := node as UiScreen
		if not screen.closed.is_connected(_on_screen_closed):
			screen.closed.connect(_on_screen_closed.bind(screen.screen_name))
		_screen_cue_s = _now()
		_ui("sfx.ui.map_open" if screen.screen_name == "map" else "sfx.ui.open", "screen_open")


func _on_rig_exiting(id: int) -> void:
	connected_rigs.erase(id)


func _on_screen_closed(_result: Dictionary, _screen_name: String) -> void:
	_screen_cue_s = _now()
	_ui("sfx.ui.close", "screen_close")


func _screen_open() -> bool:
	return ScreenStack.any_open_in(audio.get_tree())


func _on_focus_changed(_control: Control) -> void:
	if _now() - _screen_cue_s < SCREEN_CUE_QUIET_S or not _screen_open():
		return
	_ui("sfx.ui.move", "focus")


## Audio's _input: accept and cancel while a screen is open.
func on_input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed() or event.is_echo():
		return
	if not _screen_open():
		return
	if event.is_action_pressed("ui_accept"):
		_ui("sfx.ui.select", "accept")
	elif event.is_action_pressed("ui_cancel"):
		_ui("sfx.ui.back", "cancel")


# --------------------------------------------------------------------------- C footfalls

func _on_footfall(rig: Node) -> void:
	if not is_instance_valid(rig) or audio == null:
		return
	var actor := rig.get("actor") as Node3D
	if actor == null:
		actor = rig.get_parent() as Node3D
		while actor != null and actor.get("entity") == null:
			actor = actor.get_parent() as Node3D
	if actor == null or not actor.is_inside_tree():
		return
	var e: Variant = actor.get("entity")
	if not (e is CombatEntity):
		return
	if actor is GiantPlayer:
		_player_footfall(actor as GiantPlayer)
	else:
		_actor_footfall(e as CombatEntity, actor)


func _player_footfall(p: GiantPlayer) -> void:
	var now := _now()
	var cfg: Dictionary = _mix().get("footfall", {})
	if now - _last_step_s > float(cfg.get("stop_gap_s", 0.9)) or audio.music.intensity == AudioMath.COMBAT:
		_walk_since_s = now   # stopped (or fighting): a new walk starts
	_last_step_s = now
	var pos := p.global_position
	var surface := footfall_surface(pos)
	if float(audio.call("water_depth_at", pos)) > 0.05:
		surface = "wade"
	var base := "sfx.step.giant_s%d.%s" % [clampi(p.growth_stage, 1, 10), surface]
	var cruising := now - _walk_since_s >= float(cfg.get("cruise_after_s", 10.0))
	var opts := {"priority": 45 if cruising else 50, "reason": "cruise" if cruising else "step"}
	if cruising:
		opts["volume_db"] = float(cfg.get("cruise_duck_db", -5.0))
	request([base + ".cruise", base] if cruising else [base], pos, opts)
	if audio.get("ambience") != null:
		audio.ambience.on_giant_impact(pos)


func _actor_footfall(e: CombatEntity, actor: Node3D) -> void:
	if not e.is_alive():
		return
	var f: Variant = actor.get("formation")
	if f is Formation and (f as Formation).is_intact():
		return   # P28: a formation holding its slots marches as one (the ambience's march loop)
	var size := step_class_of(e.definition_id)
	var pos := actor.global_position
	var surface := footfall_surface(pos)
	if size == "heavy" and float(audio.call("water_depth_at", pos)) > 0.05:
		surface = "wade"
	request(["sfx.step.%s.%s" % [size, surface]], pos, {"priority": 40, "reason": "step",
		"source_height_m": _height(e)})


## The surface a footfall at `pos` sounds on (P21): Audio.surface_at, unless the mix's surfaces
## for this level name a "water" surface and the foot is within WET_MARGIN_M of the level's water
## (its "Water_*" visual planes): the Valley's river banks and its crossing are wet.
func footfall_surface(pos: Vector3) -> String:
	var surface := str(audio.call("surface_at", pos))
	var by_level: Variant = (_mix().get("surfaces", {}) as Dictionary).get(str(audio.get("level_id")), {})
	if typeof(by_level) != TYPE_DICTIONARY or str((by_level as Dictionary).get("water", "")) == "":
		return surface
	var at := Vector2(pos.x, pos.z)
	for r: Rect2 in water_rects():
		if r.grow(WET_MARGIN_M).has_point(at):
			return str(by_level.water)
	return surface


## The level's water as rectangles (x, z) from its "Water_*" visual planes (the Valley builder
## draws each layout water rectangle as one instance of a unit plane), read once per level.
func water_rects() -> Array:
	var lv: Node = audio.call("level_node")
	if lv == null:
		return []
	if lv.get_instance_id() == _water_level:
		return _water_rects
	_water_level = lv.get_instance_id()
	_water_rects = []
	for n in lv.find_children("Water_*", "MultiMeshInstance3D", true, false):
		_water_rects.append_array(plane_rects(n as MultiMeshInstance3D))
	return _water_rects


## The (x, z) rectangles a MultiMeshInstance3D's instances of its mesh cover. The transforms come
## from the MultiMesh's buffer (12 floats a 3D instance, row-major, then its colour and custom
## data), which holds them on every renderer: the dummy renderer of headless runs answers every
## get_instance_transform() with the identity.
static func plane_rects(mmi: MultiMeshInstance3D) -> Array:
	var out: Array = []
	var mm := mmi.multimesh if mmi != null else null
	if mm == null or mm.mesh == null or mm.transform_format != MultiMesh.TRANSFORM_3D:
		return out
	var unit := mm.mesh.get_aabb()
	var buf := mm.buffer
	var stride := 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		var b := i * stride
		if buf.size() >= b + 12:
			t = Transform3D(Vector3(buf[b], buf[b + 4], buf[b + 8]), Vector3(buf[b + 1], buf[b + 5], buf[b + 9]),
				Vector3(buf[b + 2], buf[b + 6], buf[b + 10]), Vector3(buf[b + 3], buf[b + 7], buf[b + 11]))
		var box: AABB = (mmi.global_transform * t) * unit
		out.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	return out


## Starts the player's walk anew (tests: the cruise rule's clock).
func set_walk_started(seconds_ago: float) -> void:
	_walk_since_s = _now() - seconds_ago
	_last_step_s = _now()


# --------------------------------------------------------------------------- M7-M9 rows (P20's signals; P28 tests them)

func _arg(args: Array, i: int, fallback: Variant = "") -> Variant:
	return args[i] if i < args.size() else fallback


func _on_poi_discovered(...args: Array) -> void:
	audio.music.note_event()
	var poi := str(_arg(args, 1))
	var kind := str(GameData.get_record(poi).get("kind", ""))
	audio.music.play_stinger("mus.stinger.world_reveal" if kind == "vista" else "mus.stinger.discovery", 70)


func _on_region_changed(..._args: Array) -> void:
	audio.music.note_event()


func _on_level_leaving(..._args: Array) -> void:
	audio.music.fade_to_silence(MusicDirector.LEVEL_FADE_S)
	_arrived.clear()
	_arrival_zone = ""
	_landings.clear()
	_scheduled.clear()


func _on_level_entered(..._args: Array) -> void:
	audio.music.note_event()
	_arrived.clear()
	_arrival_zone = ""


func _on_travel_requested(...args: Array) -> void:
	if str(_arg(args, 2)) == "fast_travel":
		_ui("sfx.ui.travel", "travel")


## P28: the gate's own cue (SizeGate.cue) at the point the giant touched (last_contact); a
## stage-gated prop answers by its material (wood: timber), a ledge (an interactable) as stone.
func _on_size_gate_blocked(...args: Array) -> void:
	var gate_id := str(_arg(args, 1))
	var res := size_gate_cue(gate_id)
	request([str(res.cue), "sfx.gate.default"], res.at, {"priority": 60, "reason": "size_gate"})


## {"cue", "at"} of a size gate's refusal (see _on_size_gate_blocked).
func size_gate_cue(gate_id: String) -> Dictionary:
	for n in audio.get_tree().get_nodes_in_group("size_gates"):
		if not (n is Node3D) or str(n.get("gate_id")) != gate_id or not (n as Node3D).is_inside_tree():
			continue
		var cue := str(n.get("cue"))
		var contact: Variant = n.get("last_contact")
		var at: Vector3 = contact if typeof(contact) == TYPE_VECTOR3 and contact != Vector3.INF \
			else (n as Node3D).global_position
		return {"cue": cue if cue.begins_with("sfx.gate.") else "sfx.gate.stone", "at": at}
	var kind := "stone"
	var e := _entity(gate_id)
	if e != null and _is_prop(e):
		kind = str(GATE_KINDS.get(material_of(e.definition_id), "stone"))
	else:
		var node := _node_by_id(gate_id)
		var pid: Variant = node.get("prop_id") if node != null else null
		if typeof(pid) == TYPE_STRING and str(pid) != "":
			kind = str(GATE_KINDS.get(material_of(str(pid)), "stone"))
	var at := _node_position(gate_id)
	return {"cue": "sfx.gate.%s" % kind, "at": at if at != Vector3.INF else _player_pos()}


func _on_trampled(...args: Array) -> void:
	var world_id := str(_arg(args, 1))
	var at := _node_position(world_id)
	request(["sfx.trample"], at, {"priority": 60, "reason": "trample"})
	request(["sfx.break.%s.small" % _prop_material(world_id)], at, {"priority": 60, "reason": "trample"})


## A2: a titan's plate broke: the large stone break at the plate (its lock anchor, else his chest), and his hurt
## call (the break staggers him: the staggered handler voices the stagger). B2: the plate's own cue when its record
## names one (break.cue: the Ogre King's trophies - the bell's cracked toll, the crown's iron, the wheels' and the
## keg's wood), and the wood splintering under every trophy but the bell (PlateRules.trophy_cues).
func _on_plate_broken(...args: Array) -> void:
	var e := _entity(str(_arg(args, 1)))
	var at := _chest(e)
	var cues: Array = ["sfx.break.stone.large"]
	if e != null and e.actor != null and e.plates != null:
		var p := e.plates.plate(str(_arg(args, 2)))
		var anchor := str(p.get("anchor", ""))
		var n := e.actor.get_node_or_null(NodePath("Anchors/" + anchor)) as Node3D if anchor != "" else null
		if n != null:
			at = n.global_position
		cues = PlateRules.trophy_cues(p)
	for cue: String in cues:
		request([cue], at, {"priority": 90, "reason": "plate_broken", "source_height_m": _height(e)})


## B3: a titan's bark creeping back over a wound (its anchor), a wound seared by fire, his knot broken (the roots
## withering: the wood's splintering, low).
func _on_plate_regrowing(...args: Array) -> void:
	_b3_plate_cue(args, "sfx.titan.rootwarden.regrow", "plate_regrowing")


func _on_plate_seared(...args: Array) -> void:
	_b3_plate_cue(args, "sfx.titan.rootwarden.sear", "plate_seared")


func _on_titan_withered(...args: Array) -> void:
	_b3_plate_cue(args, "sfx.break.wood.large", "titan_withered")


func _b3_plate_cue(args: Array, cue: String, reason: String) -> void:
	var e := _entity(str(_arg(args, 1)))
	var at := _chest(e)
	if e != null and e.actor != null and e.plates != null:
		var p := e.plates.plate(str(_arg(args, 2)))
		var anchor := str(p.get("anchor", ""))
		var n := e.actor.get_node_or_null(NodePath("Anchors/" + anchor)) as Node3D if anchor != "" else null
		if n != null:
			at = n.global_position
	request([cue], at, {"priority": 80, "reason": reason, "source_height_m": _height(e)})


## C2: a titan's guard broken: the guard's break at his shield (its lock anchor), the stone clank under it.
func _on_titan_guard_broken(...args: Array) -> void:
	_b3_plate_cue(args, "sfx.guard_break", "titan_guard_broken")
	_b3_plate_cue(args, "sfx.clank.stone", "titan_guard_broken")


## C2: a titan's shield gone (broken off or thrown down): the iron's break and the huge fall of the wall-shield
## landing (its stone break is plate_broken's).
func _on_titan_disarmed(...args: Array) -> void:
	_b3_plate_cue(args, "sfx.break.iron.large", "titan_disarmed")
	var e := _entity(str(_arg(args, 1)))
	var at := e.actor.global_position if e != null and e.actor != null else Vector3.INF
	request(["sfx.body.fall.huge"], at, {"priority": 85, "reason": "titan_disarmed", "source_height_m": _height(e)})


## E1: a chain bit on the giant's leg (an iron rattle at his feet) / was torn or cut (the chain's snap, deeper).
func _on_fetter_bound(...args: Array) -> void:
	var e := _entity(str(_arg(args, 1)))
	var at := e.actor.global_position if e != null and e.actor != null else Vector3.INF
	request(["sfx.fetter.bind"], at, {"priority": 88, "reason": "fetter_bound"})


func _on_fetter_torn(...args: Array) -> void:
	if str(_arg(args, 3)) in ["anchor", "hook", "death"]:
		return   # (a chain gone with its winch or let go: the winch's own break, nothing)
	var e := _entity(str(_arg(args, 1)))
	var at := e.actor.global_position if e != null and e.actor != null else Vector3.INF
	request(["sfx.fetter.tear"], at, {"priority": 90, "reason": "fetter_torn"})


## D1: the giant frozen fast (the ice closing on him) and shattered free by his own heavy blow: non-positional, his.
func _on_rime_frozen(...args: Array) -> void:
	var e := _entity(str(_arg(args, 1)))
	request(["sfx.rime.freeze"], _chest(e) if e != null else Vector3.INF, {"priority": 95, "reason": "rime_frozen"})


func _on_rime_thawed(...args: Array) -> void:
	if not bool(_arg(args, 2)):
		return   # (a thaw by itself is the meter's)
	var e := _entity(str(_arg(args, 1)))
	request(["sfx.rime.shatter"], _chest(e) if e != null else Vector3.INF, {"priority": 95, "reason": "rime_thawed"})


## D1: a tarn's ice cracked (a crack's snap) or broken open (a shatter) where the cell lies; its refreezing is silent.
func _on_ice_changed(...args: Array) -> void:
	var by := str(_arg(args, 4))
	if by == "":
		return
	var sheet_id := str(_arg(args, 1))
	var at := Vector3.INF
	for n in get_tree().get_nodes_in_group(IceSheet.GROUP) if is_inside_tree() else []:
		var sh := n as IceSheet
		if sh != null and sh.sheet_id == sheet_id:
			at = sh.cell_centre(int(_arg(args, 2)))
	var cue := "sfx.ice.break" if int(_arg(args, 3)) == IceSheet.OPEN else "sfx.ice.crack"
	request([cue], at, {"priority": 65, "reason": "ice_changed"})


## D1: a titan through the ice to the knee: the water's great splash at him (the fall's body sound is titan_toppled's).
func _on_titan_fell_through(...args: Array) -> void:
	var at: Variant = _arg(args, 2)
	request(["sfx.ice.through"], at if at is Vector3 else Vector3.INF, {"priority": 88, "reason": "titan_fell_through"})


## D2: a bolt of the Stormcaller's struck: its thunder at the point (the strike's crack is its area pulse's).
func _on_storm_bolt(...args: Array) -> void:
	var at: Variant = _arg(args, 2)
	request(["sfx.storm.thunder_near"], at if at is Vector3 else Vector3.INF, {"priority": 85, "reason": "storm_bolt"})


## D2: the shock run out through the water from the point (only when it ran: in_water bolts).
func _on_storm_shock(...args: Array) -> void:
	var at: Variant = _arg(args, 2)
	request(["sfx.storm.shock"], at if at is Vector3 else Vector3.INF, {"priority": 82, "reason": "storm_shock"})


## D2: the Stormcaller grounded by his own lightning: the shock through him, lower and louder (the fall's body sound is
## titan_toppled's).
func _on_titan_grounded(...args: Array) -> void:
	var at: Variant = _arg(args, 2)
	request(["sfx.storm.grounded"], at if at is Vector3 else Vector3.INF, {"priority": 90, "reason": "titan_grounded"})


## E2: a patch of the Cinder Titan's burning ground catching (at the patch).
func _on_burn_laid(...args: Array) -> void:
	var at: Variant = _arg(args, 3)
	request(["sfx.cinder.catch"], at if at is Vector3 else Vector3.INF, {"priority": 70, "reason": "burn_laid"})


## E2: the giant caught fire (non-positional, his: the fire on him); its going out is silent.
func _on_heat_ablaze(...args: Array) -> void:
	if not bool(_arg(args, 2)):
		return
	request(["sfx.cinder.ablaze"], Vector3.INF, {"priority": 90, "reason": "heat_ablaze"})


## E2: the Cinder Titan quenched - the steam roaring off him where he stands in the water.
func _on_titan_quenched(...args: Array) -> void:
	var at: Variant = _arg(args, 2)
	request(["sfx.cinder.quench"], at if at is Vector3 else Vector3.INF, {"priority": 88, "reason": "titan_quenched"})


## E3: a plate torn from the Hollow Titan landing where it falls (at it).
func _on_shard_fell(...args: Array) -> void:
	var at: Variant = _arg(args, 3)
	request(["sfx.hollow.shard_fell"], at if at is Vector3 else Vector3.INF, {"priority": 84, "reason": "shard_fell"})


## E3: a shard of his crushed into the ground, hurled back at him, or drawn back onto him (at him).
func _on_shard_dealt(...args: Array) -> void:
	var how := str(_arg(args, 3))
	var cue := str({"crushed": "sfx.hollow.crushed", "hurled": "sfx.hollow.hurled", "returning": "sfx.hollow.drawn_back"}.get(how, ""))
	if cue == "":
		return
	var e := _entity(str(_arg(args, 1)))
	var at := e.actor.global_position if e != null and e.actor != null else Vector3.INF
	request([str(cue)], at, {"priority": 86, "reason": "shard_dealt"})


## E3: his breastplate off - the oath-knot bare: a dull knell out of the shell (its covering again is silent).
func _on_knot_exposed(...args: Array) -> void:
	if not bool(_arg(args, 2)):
		return
	var e := _entity(str(_arg(args, 1)))
	var at := e.actor.global_position if e != null and e.actor != null else Vector3.INF
	request(["sfx.hollow.knot"], at, {"priority": 88, "reason": "knot_exposed"})


## E3: his echo given back - the shell's boom (at him).
func _on_echo_released(...args: Array) -> void:
	var e := _entity(str(_arg(args, 1)))
	var at := e.actor.global_position if e != null and e.actor != null else Vector3.INF
	request(["sfx.hollow.echo"], at, {"priority": 92, "reason": "echo_released"})


## E3: his chains caught the giant and haul it in (at him).
func _on_titan_drew(...args: Array) -> void:
	var e := _entity(str(_arg(args, 1)))
	var at := e.actor.global_position if e != null and e.actor != null else Vector3.INF
	request(["sfx.hollow.draw"], at, {"priority": 88, "reason": "titan_drew"})


## E3: an oath-stone brought down - its chain snapping (at him).
func _on_oath_stone_fell(...args: Array) -> void:
	var e := _entity(str(_arg(args, 1)))
	var at := e.actor.global_position if e != null and e.actor != null else Vector3.INF
	request(["sfx.hollow.stone_fell"], at, {"priority": 88, "reason": "oath_stone_fell"})


## H2: the giant's landing: both feet's footfall on the ground there at once (louder with the impact), and from
## LAND_STOMP_STAGE the stomp's thud under it, lower and louder with his size (the cue's size pitch).
const LAND_STOMP_STAGE := 3


func _on_giant_landed(...args: Array) -> void:
	var e := _entity(str(_arg(args, 1)))
	var at: Variant = _arg(args, 2)
	var impact := clampf(float(_arg(args, 3, 1.0)), 0.0, 1.5)
	if not (at is Vector3) or e == null or not (e.actor is GiantPlayer):
		return
	var p := e.actor as GiantPlayer
	var surface := footfall_surface(at)
	_walk_since_s = _now()   # a landing: back to the full footfall
	request(["sfx.step.giant_s%d.%s" % [clampi(p.growth_stage, 1, 10), surface]], at,
		{"priority": 70, "reason": "land", "volume_db": lerpf(-2.0, 3.0, minf(impact, 1.0))})
	if p.growth_stage >= LAND_STOMP_STAGE and impact > 0.4:
		request(["sfx.impact.stomp"], at, {"priority": 72, "reason": "land", "source_height_m": _height(e),
			"volume_db": STAMP_THUD_DB - 6.0 + 4.0 * minf(impact, 1.0)})
	if audio.get("ambience") != null:
		audio.ambience.on_giant_impact(at)


## H3: a body crushed under the giant's landing foot - the crush (Play 1: its own sound, sfx.body.crush; it was the
## grip's crunch) at it, and a small body's fall; a prop - the trample's crack and its material's small break. The kill's and the
## break's own sounds are the hit's.
func _on_giant_crushed(...args: Array) -> void:
	var at: Variant = _arg(args, 3)
	if not (at is Vector3):
		return
	if str(_arg(args, 4, "body")) == "prop":
		var world_id := str(_arg(args, 2))
		request(["sfx.trample"], at, {"priority": 66, "reason": "crush"})
		request(["sfx.break.%s.small" % _prop_material(world_id)], at, {"priority": 64, "reason": "crush"})
		return
	# Play 1: the crush's own sound (a low thud, bone and gear giving way, a squelch), once a body
	if _throttle("crush:" + str(_arg(args, 2)), CRUSH_GAP_S):
		request(["sfx.body.crush"], at, {"priority": 88, "reason": "crush"})
	request(["sfx.body.fall.small"], at, {"priority": 62, "reason": "crush"})


## D2: a far bolt's thunder reaching the listener (StormWeather, after its light by the distance).
func _on_storm_thunder(...args: Array) -> void:
	var at: Variant = _arg(args, 1)
	request(["sfx.storm.thunder_far"], at if at is Vector3 else Vector3.INF, {"priority": 40, "reason": "storm_thunder"})


## A4: a titan went down on a knee: the huge body fall at him (no new sound: a registered one; his hurt call is the
## staggered handler's).
func _on_titan_toppled(...args: Array) -> void:
	var e := _entity(str(_arg(args, 1)))
	var at := e.actor.global_position if e != null and e.actor != null else Vector3.INF
	request(["sfx.body.fall.huge"], at, {"priority": 90, "reason": "titan_toppled", "source_height_m": _height(e)})


func _on_formation_changed(...args: Array) -> void:
	var fid := str(_arg(args, 1))
	var state := str(_arg(args, 2))
	var at := _formation_anchor(fid)
	match state:
		"braced":
			request(["sfx.formation.brace"], at, {"priority": 75, "reason": "formation"})
		"broken":
			request(["sfx.formation.horn_broken"], at, {"priority": 75, "reason": "formation"})
		"banner_fell":
			request(["sfx.formation.banner_fall"], at, {"priority": 75, "reason": "formation"})
		"routed":
			request(["sfx.voice.crowd.flee"], at, {"priority": 75, "reason": "formation"})
			audio.music.play_stinger("mus.stinger.rout", 70)


## A formation's anchor (P28: the live Formation's anchor(), the front rank's centre at chest
## height), else the mean position of the enemies carrying its formation_id.
func _formation_anchor(fid: String) -> Vector3:
	for f: Formation in Formation.live():
		if f.id == fid:
			return f.anchor()
	var sum := Vector3.ZERO
	var n := 0
	for node in audio.get_tree().get_nodes_in_group("enemies"):
		if node is Node3D and str(node.get("formation_id")) == fid:
			sum += (node as Node3D).global_position
			n += 1
	return sum / n if n > 0 else _player_pos()


func _on_siege_engine_fired(...args: Array) -> void:
	var engine_id := str(_arg(args, 1))
	var kind := "catapult" if engine_id.contains("catapult") else "ballista"
	request(["sfx.siege.%s.fire" % kind], _node_position(engine_id), {"priority": 95, "reason": "siege"})


func _on_siege_engine_crewed(...args: Array) -> void:
	if not bool(_arg(args, 2, true)):
		request(["sfx.voice.crowd.abandon"], _node_position(str(_arg(args, 1))), {"priority": 70, "reason": "siege"})


func _on_boss_yielded(...args: Array) -> void:
	audio.music.on_boss_finished(str(_arg(args, 1)), "yield")


## A boss that fled, or (M8 release, R1) Harrok knelt to the talk ending in his engaged duel: the yield
## stinger; the giant who walked out ("left"): none.
func _on_boss_disengaged(...args: Array) -> void:
	audio.music.on_boss_finished(str(_arg(args, 1)), boss_end_stinger(str(_arg(args, 2))))


## The stinger a boss_disengaged reason ends the boss music with ("" = none).
static func boss_end_stinger(reason: String) -> String:
	return "yield" if reason == "fled" or reason == "yielded_talk" else ""


func _on_ability_evolved(..._args: Array) -> void:
	_ui("sfx.ui.ability_learned", "evolved")


func _on_talent_learned(..._args: Array) -> void:
	_ui("sfx.ui.ability_learned", "talent")


func _on_ancestry_chosen(..._args: Array) -> void:
	audio.music.play_stinger("mus.stinger.ancestry", 80)


## The alarm horn at the event's centre (P28: the world_event schema names it `centre_m`; an
## encounter's `center_m` is accepted too), else at the giant.
func _on_world_event_started(...args: Array) -> void:
	var event_id := str(_arg(args, 1))
	var rec := GameData.get_record(event_id)
	var c: Variant = rec.get("centre_m", rec.get("center_m"))
	var at := Vector3(float(c[0]), float(c[1]), float(c[2])) if typeof(c) == TYPE_ARRAY and (c as Array).size() == 3 \
		else _player_pos()
	request(["sfx.world.horn_alarm"], at, {"priority": 70, "reason": "world_event"})


func _on_world_event_ended(...args: Array) -> void:
	var event_id := str(_arg(args, 1))
	var outcome := str(_arg(args, 2))
	var rec := GameData.get_record(event_id)
	var defended := str(rec.get("success_outcome", rec.get("defended_outcome", "defended")))
	if outcome == defended:
		audio.music.play_stinger("mus.stinger.quest_complete", 70)


## P28 (a state signal): the campaign's completion plays the crowned stinger and turns the music to
## the campaign's end context.
func _on_flag_changed(_tick: int, flag_id: String, value: Variant) -> void:
	if flag_id == "campaign.completed" and FactionState.truthy(value) and audio.get("music") != null:
		audio.music.on_campaign_completed()
	# F1: the finale (the Worldbreaker fallen) plays the same crowned stinger and the campaign's end context
	if flag_id == "campaign.finale" and FactionState.truthy(value) and audio.get("music") != null:
		audio.music.on_campaign_completed()


# --------------------------------------------------------------------------- P28: indirect fire

## True for an indirect shot's action: param "indirect", or a projectile of INDIRECT_VISUALS.
static func is_indirect(def: ActionDef) -> bool:
	if def == null:
		return false
	if bool(def.param("indirect", false)):
		return true
	return def.hit_shape == "projectile" and INDIRECT_VISUALS.has(str(Projectile.spec_for(def).visual))


## Schedules the incoming whistle of an indirect shot launched at `from` with `velocity`: at its
## telegraphed landing circle (else where its arc meets the launch height), starting so that it
## ends as the shot lands.
func _schedule_incoming(projectile_id: int, owner_id: String, action_id: String, from: Vector3,
		velocity: Vector3) -> void:
	var now := _now()
	var landing := Vector3.INF
	var mark: Dictionary = _landings.get(owner_id, {})
	if not mark.is_empty() and now - float(mark.get("s", -INF)) <= LANDING_MEMORY_S:
		landing = mark.pos
	_landings.erase(owner_id)
	var gravity := float(Projectile.spec_for(GameData.get_action(action_id)).gravity_mps2)
	var flight := flight_seconds(from, velocity, landing, gravity)
	if flight <= 0.0:
		return
	if landing == Vector3.INF:
		landing = from + Vector3(velocity.x, 0.0, velocity.z) * flight
	var length := cue_seconds("sfx.threat.incoming")
	_scheduled.append({"due_s": now + maxf(flight - length, 0.0), "chain": ["sfx.threat.incoming"],
		"at": landing + Vector3.UP * INCOMING_HEIGHT_M, "projectile": projectile_id, "land_s": now + flight,
		"opts": {"priority": 100, "reason": "incoming"}})


## Seconds an arc launched at `from` with `velocity` takes to reach `landing` (horizontally), or
## without a landing point to come back down to the launch height under `gravity` (0 if never).
static func flight_seconds(from: Vector3, velocity: Vector3, landing: Vector3, gravity: float) -> float:
	var hv := Vector2(velocity.x, velocity.z).length()
	if landing != Vector3.INF and hv > 0.01:
		return Vector2(landing.x - from.x, landing.z - from.z).length() / hv
	if gravity > 0.0 and velocity.y > 0.0:
		return 2.0 * velocity.y / gravity
	return 0.0


## The length of a cue's first file (0 when it does not resolve).
func cue_seconds(cue_id: String) -> float:
	var cue: Dictionary = audio.call("resolve", cue_id)
	var files: Array = cue.get("files", [])
	if files.is_empty():
		return 0.0
	var stream := audio.call("load_stream", str(files[0])) as AudioStream
	return stream.get_length() if stream != null else 0.0


func _release_scheduled(now: float) -> void:
	if _scheduled.is_empty():
		return
	var keep: Array = []
	for r: Dictionary in _scheduled:
		if now + 1e-6 >= float(r.due_s):
			request(r.chain, r.at, r.opts)
		else:
			keep.append(r)
	_scheduled = keep


func _drop_scheduled(projectile_id: int) -> void:
	var keep: Array = []
	for r: Dictionary in _scheduled:
		if int(r.get("projectile", -1)) != projectile_id:
			keep.append(r)
	_scheduled = keep


## The requests waiting for their time (tests, the F3 panel).
func scheduled() -> Array:
	return _scheduled.duplicate(true)


# --------------------------------------------------------------------------- P28: arrivals

## A friendly settlement entered: when the giant's audio zone becomes a record with `arrival` and
## the giant stands at its min_stage or above, the crowd gasps toward the giant and the town bell
## rings at the record's POI - once a level visit, and not while its faction is warned or hostile.
func _poll_arrival() -> void:
	var rec: Dictionary = audio.call("current_region")
	var zone := str(rec.get("id", ""))
	if zone == _arrival_zone:
		return
	_arrival_zone = zone
	var arrival: Variant = rec.get("arrival")
	if typeof(arrival) != TYPE_DICTIONARY or _arrived.has(zone):
		return
	var p := _player()
	if p == null or p.growth_stage < int((arrival as Dictionary).get("min_stage", ARRIVAL_MIN_STAGE)):
		return
	var faction := str((arrival as Dictionary).get("faction", ""))
	if faction != "":
		var short := faction.trim_prefix(FactionState.RECORD_PREFIX)
		if FactionState.is_hostile(short) or FactionState.is_warned(short):
			return
	_arrived[zone] = true
	var centre := _player_pos()
	for poi: Variant in rec.get("pois", []):
		var c: Variant = GameData.get_record(str(poi)).get("position_m")
		if typeof(c) == TYPE_ARRAY and (c as Array).size() == 3:
			centre = Vector3(float(c[0]), float(c[1]), float(c[2]))
			break
	var ppos := _player_pos()
	var toward := ppos + (centre - ppos).limit_length(ARRIVAL_GASP_M) if ppos != Vector3.INF else centre
	request(["sfx.voice.crowd.gasp"], toward + Vector3.UP * 1.5, {"priority": 70, "reason": "arrival"})
	request(["sfx.world.town_bell"], centre + Vector3.UP * 8.0, {"priority": 70, "reason": "arrival"})


## The settlements announced this level visit (tests).
func arrivals() -> PackedStringArray:
	return PackedStringArray(_arrived.keys())


# --------------------------------------------------------------------------- C4: a settlement's development

## C4 (decision C4-7): a load set down at a project's site - the ground taking a king-stone's weight - at the giant (he
## stands at the site); a material given is the panel's own sound (silent here).
func _on_settlement_progress(...args: Array) -> void:
	if not str(_arg(args, 3)).begins_with("haul:"):
		return
	request(["sfx.settlement.set_down", "sfx.gate.stone"], _player_pos(), {"priority": 75, "reason": "settlement_progress",
		"source_height_m": 1.8})


## C4: the giant raising the work at its site (the timbers' strain, the stone seating, the folk's mallets).
func _on_settlement_raised(...args: Array) -> void:
	request(["sfx.settlement.raise", "sfx.gate.timber"], _player_pos(), {"priority": 80, "reason": "settlement_raised",
		"source_height_m": 1.8})


## C4: a settlement standing at a new tier: its horn, at the settlement.
func _on_settlement_tier(...args: Array) -> void:
	var rec := SettlementRules.record(str(_arg(args, 1)))
	var at := SettlementWatch.centre_of(rec) if not rec.is_empty() else Vector3.INF
	request(["sfx.settlement.tier", "sfx.world.town_bell"], at if at != Vector3.INF else _player_pos(),
		{"priority": 85, "reason": "settlement_tier", "source_height_m": 1.8})


## C4: a load taken up (its knock, softer: the set-down's sample a little higher), or put back where it lay.
func _on_haul_changed(...args: Array) -> void:
	# (J1's goose is no stone: the beanstalk site honks for her)
	if str(_arg(args, 1)).begins_with("jack_"):
		return
	request(["sfx.settlement.set_down", "sfx.gate.stone"], _player_pos(), {"priority": 60, "reason": "haul_changed",
		"source_height_m": 1.8, "volume_db": -6.0, "pitch": 1.15})


## C4: a garrison archer's arrow (the beacon's great bow: a bolt) loosed from its post.
func _on_garrison_loosed(...args: Array) -> void:
	var from: Variant = _arg(args, 2)
	var at: Vector3 = from if from is Vector3 else _player_pos()
	var cue := "sfx.projectile.bolt.launch" if str(_arg(args, 3)) == "great_bow" else "sfx.projectile.arrow.launch"
	request([cue, "sfx.projectile.default"], at, {"priority": 40, "reason": "garrison_loosed", "source_height_m": 1.8})


## N1: a giant's mouth in the world (the gulp's place): where his skinned rig draws it in the eat (on the head bone,
## bowed into the bite: PoseBrainModifier.eat_mouth), else his eye height less a little, else his chest.
func _mouth(e: CombatEntity) -> Vector3:
	var p := e.actor as GiantPlayer if e != null else null
	if p == null:
		return _chest(e)
	var rig := p.rig as SkinnedRig
	if rig != null and rig.modifier() != null and rig.modifier().eat_mouth_live and is_instance_valid(rig.body):
		return MotionSmoothing.drawn_transform(rig.body) * rig.modifier().eat_mouth
	return p.global_position + Vector3.UP * 0.85 * _height(e)
