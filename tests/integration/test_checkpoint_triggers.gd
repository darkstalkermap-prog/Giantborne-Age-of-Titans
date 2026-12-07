extends IntegrationSuite
## Checkpoint triggers, respawn points and deferral (plan §2.9, decision 13) on the flow test
## level: every row of the trigger table takes exactly one checkpoint with its respawn point
## (events emitted synthetically; shrines are FakeShrines, P05 is not referenced), other quests
## take none; a request waits while the player executes, is grabbed, holds something, is dead
## or a screen is open, and while an aware enemy is within 40 m; later requests replace earlier
## ones but keep the newest respawn; the sandbox never checkpoints or writes; a waystone needs
## its flag and fires once per load. M8 gate (F38): a boss's drive-out (boss_disengaged "fled") is a
## row of the table; a boss the giant walked away from ("left") is not. M8 gate fix-up 1: a boss's end
## (the kill and the drive-out) does not wait for aware enemies (its brood), and a quit to the title
## commits one that something else holds back. M8 release (R1): Harrok's talk ending ending his engaged
## duel (boss_disengaged "yielded_talk") is a row too.

const FLOW := "res://scenes/test/flow_test_level.tscn"

## An action that runs in EXECUTING (hit_shape "grab"), for the deferral test.
const HOLD_ACTION := {"schema_version": 1, "id": "ability.test_session_hold", "type": "action",
	"kind": "ability", "display_name": "Test hold", "hit_shape": "grab", "windup_s": 0.3,
	"active_s": 0.2, "recovery_s": 0.3, "tags": ["Ability"], "category": "ability",
	"uses_weapon": false, "movement": {"windup_speed_mult": 0.0, "active_speed_mult": 0.0,
		"recovery_speed_mult": 0.0}}

## A modal screen that does not pause the game (like the title screen), so ticks still run.
class OverlayScreen:
	extends UiScreen

	func pauses_game() -> bool:
		return false


var level: FlowTestLevel
var player: GiantPlayer
## [tick, checkpoint_id, ok, message, the player's controller state at that moment]
var saved: Array = []
var reached: Array[String] = []


func before_each() -> void:
	await super()
	saved.clear()
	reached.clear()
	Events.checkpoint_saved.connect(_on_saved)
	Events.checkpoint_reached.connect(_on_reached)


func after_each() -> void:
	for sig: Signal in [Events.checkpoint_saved, Events.checkpoint_reached]:
		for c: Dictionary in sig.get_connections():
			if (c.callable as Callable).get_object() == self:
				sig.disconnect(c.callable)
	level = null
	player = null
	await super()


func _on_saved(tick: int, checkpoint_id: String, ok: bool, message: String) -> void:
	var state := player.controller.state if player != null and is_instance_valid(player) else -1
	saved.append([tick, checkpoint_id, ok, message, state])


func _on_reached(_tick: int, checkpoint_id: String, _kind: String) -> void:
	reached.append(checkpoint_id)


## Instantiates the flow level under the test world and runs on_level_ready as main.gd does.
func _load_level(ready := true) -> void:
	level = (load(FLOW) as PackedScene).instantiate() as FlowTestLevel
	world.add_child(level)
	player = level.get_node("Player") as GiantPlayer
	player.router.use_injection = true
	TestSpawn.disable_all_ai(level)
	if ready:
		GameSession.on_level_ready(level, player)


func _unload_level() -> void:
	level.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	level = null
	player = null


## Emits a trigger with the respawn reset to test.cp_a first; then checks the count and respawn.
func _expect(label: String, emit: Callable, want_count: int, want_respawn: String, ticks := 2) -> void:
	GameSession.respawn_id = "test.cp_a"
	saved.clear()
	emit.call()
	await step_ticks(ticks)
	assert_eq(saved.size(), want_count, "%s takes %d checkpoint(s)" % [label, want_count])
	assert_eq(GameSession.respawn_id, want_respawn, "%s: respawn point" % label)
	if want_count > 0:
		assert_eq(str(saved.back()[1]), want_respawn, "%s: checkpoint_saved names the respawn point" % label)
		assert_eq(str((GameSession.checkpoint_doc.checkpoint as Dictionary).respawn), want_respawn,
			"%s: the document stores it" % label)


func test_level_start_takes_a_first_checkpoint_in_memory() -> void:
	_load_level()
	assert_true(GameSession.test_checkpoints, "the flow level opts in to checkpoints")
	assert_true(GameSession.checkpoints_enabled(), "so checkpoints are on in the sandbox mode")
	assert_eq(saved.size(), 1, "one checkpoint when the level is ready")
	assert_eq(GameSession.respawn_id, "test.cp_a", "at the level's start checkpoint")
	assert_eq(str(GameSession.checkpoint_doc.checkpoint.reason), "level_start", "reason")
	assert_false(SaveSlots.exists(), "a test level in the sandbox never writes the slot")
	await _unload_level()
	assert_false(GameSession.test_checkpoints, "leaving the level turns them off again")
	assert_false(GameSession.checkpoints_enabled(), "back to the plain sandbox")


func test_each_trigger_takes_one_checkpoint_with_its_respawn() -> void:
	_load_level()
	var shrine := FakeShrine.make("test.shrine", "shrine.test", player.global_position + Vector3(10, 0, 0))
	world.add_child(shrine)
	await step_ticks(1)
	await _expect("checkpoint_reached (waystone)",
		func() -> void: Events.checkpoint_reached.emit(Sim.tick, "test.cp_b", "waystone"), 1, "test.cp_b")
	await _expect("checkpoint_reached (a shrine's first activation)",
		func() -> void: Events.checkpoint_reached.emit(Sim.tick, "test.shrine", "shrine"), 1, "test.shrine")
	await _expect("shrine_activated (by record id)",
		func() -> void: Events.shrine_activated.emit(Sim.tick, "shrine.test"), 1, "test.shrine")
	await _expect("shrine_rested (by world id)",
		func() -> void: Events.shrine_rested.emit(Sim.tick, "test.shrine"), 1, "test.shrine")
	await _expect("growth_changed beside a shrine",
		func() -> void: Events.growth_changed.emit(Sim.tick, "player", 1, 2), 1, "test.shrine")
	await _expect("boss_defeated",
		func() -> void: Events.boss_defeated.emit(Sim.tick, "valley.arena.ogre_king"), 1, "valley.shrine.kingsfall")
	# M8 gate (F38): a boss driven out ends its fight as a kill does (the respawn unchanged); one the
	# giant walked away from resets and takes none.
	await _expect("boss_disengaged fled (a drive-out)",
		func() -> void: Events.boss_disengaged.emit(Sim.tick, "test.boss", "fled"), 1, "test.cp_a")
	assert_eq(str(GameSession.checkpoint_doc.checkpoint.reason), "boss_fled", "reason boss_fled")
	# M8 release (R1): Harrok's talk ending chosen while his duel is engaged ends it as well.
	await _expect("boss_disengaged yielded_talk (the talk ending ends an engaged duel)",
		func() -> void: Events.boss_disengaged.emit(Sim.tick, "test.boss", "yielded_talk"), 1, "test.cp_a")
	assert_eq(str(GameSession.checkpoint_doc.checkpoint.reason), "boss_yielded_talk", "reason boss_yielded_talk")
	await _expect("boss_disengaged left (the giant walked out)",
		func() -> void: Events.boss_disengaged.emit(Sim.tick, "test.boss", "left"), 0, "test.cp_a", 5)
	await _expect("quest_stage_changed for quest.main",
		func() -> void: Events.quest_stage_changed.emit(Sim.tick, "quest.main", "ogre"), 1, "test.cp_a")
	await _expect("quest_stage_changed for another quest",
		func() -> void: Events.quest_stage_changed.emit(Sim.tick, "quest.village", "fields"), 0, "test.cp_a", 5)
	await _expect("an unknown shrine id",
		func() -> void: Events.shrine_rested.emit(Sim.tick, "shrine.nowhere"), 1, "test.cp_a")
	await _expect("growth_changed of another entity",
		func() -> void: Events.growth_changed.emit(Sim.tick, "someone_else", 1, 2), 0, "test.cp_a", 5)
	shrine.position = Vector3(200, 0, 200)
	await _expect("growth_changed far from every shrine (a debug grow)",
		func() -> void: Events.growth_changed.emit(Sim.tick, "player", 2, 3), 0, "test.cp_a", 5)
	# The shrine screen: taken at once, before the screen opens (no tick needed).
	shrine.position = player.global_position + Vector3(10, 0, 0)
	GameSession.respawn_id = "test.cp_a"
	saved.clear()
	Events.ui_screen_requested.emit("shrine", {"shrine": shrine})
	assert_eq(saved.size(), 1, "ui_screen_requested(shrine) checkpoints immediately")
	assert_eq(GameSession.respawn_id, "test.shrine", "at that shrine")
	assert_eq(str(GameSession.checkpoint_doc.checkpoint.reason), "shrine_screen", "reason shrine_screen")
	saved.clear()
	Events.ui_screen_requested.emit("pause", {})
	await step_ticks(2)
	assert_eq(saved.size(), 0, "other screens take none")


func test_a_request_waits_while_the_player_is_executing() -> void:
	_load_level()
	TestFixtures.record_override(HOLD_ACTION.id, HOLD_ACTION)
	player.controller.force_action(GameData.get_action(HOLD_ACTION.id))
	assert_eq(player.controller.state, CombatController.State.EXECUTING, "a grab-shaped action executes")
	assert_true(GameSession.checkpoint_blockers().has("executing"), "executing blocks")
	saved.clear()
	Events.checkpoint_reached.emit(Sim.tick, "test.cp_b", "waystone")
	await step_ticks(10)
	assert_eq(saved.size(), 0, "nothing is taken while executing")
	assert_eq(str(GameSession.pending_checkpoint().get("respawn", "")), "test.cp_b", "the request waits")
	var done: bool = await TestWait.until(self, func() -> bool: return saved.size() > 0, 120)
	assert_true(done, "taken once the action is over")
	assert_eq(int(saved[0][4]), CombatController.State.LOCOMOTION, "in LOCOMOTION, not before")
	assert_eq(GameSession.respawn_id, "test.cp_b", "with the waystone as the respawn point")
	assert_true(GameSession.pending_checkpoint().is_empty(), "nothing pending any more")


func test_aware_enemies_within_40_m_defer_and_unaware_ones_do_not() -> void:
	_load_level()
	var stub := TestSpawn.stub_enemy(world, player.global_position + Vector3(0, 0, -30), "test.stub_aware")
	await step_ticks(2)
	stub.brain.aware = true
	assert_true(GameSession.checkpoint_blockers().has("aware:test.stub_aware"), "an aware enemy 30 m away blocks")
	saved.clear()
	Events.checkpoint_reached.emit(Sim.tick, "test.cp_b", "waystone")
	await step_ticks(10)
	assert_eq(saved.size(), 0, "the checkpoint waits")
	stub.brain.aware = false
	await step_ticks(2)
	assert_eq(saved.size(), 1, "taken once the enemy is unaware")
	saved.clear()
	stub.brain.aware = true
	Events.quest_stage_changed.emit(Sim.tick, "quest.main", "next")
	await step_ticks(5)
	assert_eq(saved.size(), 0, "aware again: waits")
	stub.global_position = player.global_position + Vector3(0, 0, -45)
	await step_ticks(2)
	assert_eq(saved.size(), 1, "taken once the aware enemy is more than 40 m away")
	saved.clear()
	stub.global_position = player.global_position + Vector3(0, 0, -10)
	stub.brain.aware = false
	assert_true(GameSession.checkpoint_blockers().is_empty(), "an unaware enemy 10 m away does not block")
	Events.quest_stage_changed.emit(Sim.tick, "quest.main", "after")
	await step_ticks(2)
	assert_eq(saved.size(), 1, "taken at once")
	stub.brain.aware = true
	queue_hit("tester", "test.stub_aware", stub.global_position + Vector3(0, 0, -2), 5000.0)
	await step_ticks(2)
	assert_false(stub.entity.is_alive(), "the stub died")
	assert_true(stub.brain.aware, "its brain still says aware")
	assert_false(GameSession.checkpoint_blockers().has("aware:test.stub_aware"), "but the dead never block")


## M8 gate fix-up 1 (F38 in the real game: the Matriarch's whelps stay aware after her end and held
## the boss_fled and boss_defeated checkpoints back until the giant died to them).
func test_a_bosss_end_does_not_wait_for_aware_enemies_and_a_quit_commits_it() -> void:
	_load_level()
	var stub := TestSpawn.stub_enemy(world, player.global_position + Vector3(0, 0, -10), "test.stub_brood")
	await step_ticks(2)
	stub.brain.aware = true
	assert_true(GameSession.checkpoint_blockers().has("aware:test.stub_brood"), "an aware enemy 10 m away blocks")
	for row: Array in [["boss_fled", func() -> void: Events.boss_disengaged.emit(Sim.tick, "test.boss", "fled")],
			["boss_defeated", func() -> void: Events.boss_defeated.emit(Sim.tick, "test.boss")]]:
		saved.clear()
		(row[1] as Callable).call()
		await step_ticks(2)
		assert_eq(saved.size(), 1, "%s is taken with the aware enemy about" % row[0])
		assert_eq(str(GameSession.checkpoint_doc.checkpoint.reason), str(row[0]), "reason %s" % row[0])
		assert_true(GameSession.pending_checkpoint().is_empty(), "%s: nothing waits" % row[0])
	# An ordinary request still waits for it.
	saved.clear()
	Events.checkpoint_reached.emit(Sim.tick, "test.cp_b", "waystone")
	await step_ticks(3)
	assert_eq(saved.size(), 0, "a waystone's checkpoint still waits for the aware enemy")
	# A drive-out held back by something else (a hold): Quit to title commits it.
	player.controller.holding_id = "test.held"
	Events.boss_disengaged.emit(Sim.tick, "test.boss", "fled")
	await step_ticks(3)
	assert_eq(saved.size(), 0, "the drive-out waits for the hold")
	assert_true(bool(GameSession.pending_checkpoint().get("completion", false)), "as a completion request")
	GameSession.go_to_title()
	assert_eq(saved.size(), 1, "the quit to the title commits it")
	assert_true(GameSession.scene_reloads.has("title"), "the title was asked for")


## A lesser request that joins a waiting boss's end (a settlement's aftermath raising itself in the same wait) does not
## rename it; a later completion request does.
func test_a_waiting_bosss_end_keeps_its_name() -> void:
	_load_level()
	player.controller.holding_id = "test.held"
	GameSession.request_checkpoint("boss_defeated", "", true)
	GameSession.request_checkpoint("settlement")
	assert_eq(str(GameSession.pending_checkpoint().get("reason", "")), "boss_defeated", "the boss's end keeps its name")
	assert_true(bool(GameSession.pending_checkpoint().get("completion", false)), "and stays a completion request")
	GameSession.request_checkpoint("boss_fled", "", true)
	assert_eq(str(GameSession.pending_checkpoint().get("reason", "")), "boss_fled", "a later completion renames it")
	player.controller.holding_id = ""
	await step_ticks(3)
	assert_true(GameSession.pending_checkpoint().is_empty(), "it is taken once the hold ends")
	assert_eq(str(GameSession.checkpoint_doc.checkpoint.reason), "boss_fled", "under the completion's name")


func test_dead_grabbed_holding_and_screens_block() -> void:
	_load_level()
	var c := player.controller
	c.holding_id = "test.held"
	assert_true(GameSession.checkpoint_blockers().has("holding"), "holding something blocks")
	saved.clear()
	Events.checkpoint_reached.emit(Sim.tick, "test.cp_b", "waystone")
	await step_ticks(5)
	assert_eq(saved.size(), 0, "waits while holding")
	c.holding_id = ""
	await step_ticks(2)
	assert_eq(saved.size(), 1, "taken after the drop")
	assert_true(c.enter_grabbed("test.holder"), "grabbed")
	assert_true(GameSession.checkpoint_blockers().has("grabbed"), "being grabbed blocks")
	c.release_grabbed("test", 0.0)
	assert_false(GameSession.checkpoint_blockers().has("grabbed"), "released")
	var layer := CanvasLayer.new()
	world.add_child(layer)
	var stack := ScreenStack.new()
	layer.add_child(stack)
	var overlay := OverlayScreen.new()
	stack.push(overlay)
	assert_true(GameSession.checkpoint_blockers().has("screen"), "an open modal screen blocks")
	saved.clear()
	Events.shrine_rested.emit(Sim.tick, "test.cp_b")
	await step_ticks(1)
	assert_eq(saved.size(), 0, "waits while the screen is open")
	stack.close_all()
	await step_ticks(2)
	assert_eq(saved.size(), 1, "taken once it closed")
	queue_hit("tester", "player", player.global_position + Vector3(0, 0, -2), 50000.0)
	await step_ticks(2)
	assert_eq(c.state, CombatController.State.DEAD, "dead")
	assert_true(GameSession.checkpoint_blockers().has("dead"), "death blocks")


func test_later_requests_replace_earlier_ones_and_keep_the_respawn() -> void:
	_load_level()
	player.controller.holding_id = "test.held"
	saved.clear()
	Events.checkpoint_reached.emit(Sim.tick, "test.cp_b", "waystone")
	Events.quest_stage_changed.emit(Sim.tick, "quest.main", "next")
	await step_ticks(3)
	assert_eq(saved.size(), 0, "both wait")
	assert_eq(str(GameSession.pending_checkpoint().reason), "quest_stage", "the later request replaced the reason")
	assert_eq(str(GameSession.pending_checkpoint().respawn), "test.cp_b", "and kept the waystone's respawn")
	player.controller.holding_id = ""
	await step_ticks(3)
	assert_eq(saved.size(), 1, "one checkpoint for both")
	assert_eq(GameSession.respawn_id, "test.cp_b", "at the waystone")
	assert_eq(str(GameSession.checkpoint_doc.checkpoint.reason), "quest_stage", "for the latest reason")


func test_the_sandbox_takes_no_checkpoints_and_writes_nothing() -> void:
	GameSession.persist = true
	var p := spawn_player(Vector3(0, 0.05, 0))
	await step_ticks(2)
	assert_false(GameSession.checkpoints_enabled(), "no checkpoints in the sandbox")
	var shrine := FakeShrine.make("sandbox.shrine", "shrine.sandbox", Vector3(5, 0, 0))
	world.add_child(shrine)
	Events.shrine_rested.emit(Sim.tick, "shrine.sandbox")
	Events.shrine_activated.emit(Sim.tick, "shrine.sandbox")
	Events.checkpoint_reached.emit(Sim.tick, "sandbox.shrine", "shrine")
	Events.ui_screen_requested.emit("shrine", {"shrine": shrine})
	await step_ticks(3)
	assert_eq(saved.size(), 0, "the sandbox shrine heals but never saves (decision 13)")
	assert_false(GameSession.has_checkpoint(), "no checkpoint document")
	assert_false(SaveSlots.exists(), "and no file")
	p.queue_free()
	shrine.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	# The contrast: the Valley flow (here on the test level) writes the slot.
	GameSession.mode = GameSession.Mode.VALLEY
	GameSession.level_override = FLOW
	_load_level()
	assert_true(SaveSlots.exists(), "the Valley writes the first checkpoint")
	saved.clear()
	Events.shrine_rested.emit(Sim.tick, "test.cp_b")
	await step_ticks(2)
	assert_eq(saved.size(), 1, "and every later one")
	assert_true(bool(saved[0][2]), "written")
	assert_eq(str(saved[0][3]), "", "no message: it is on disk")
	assert_eq(str(SaveSlots.read().data.checkpoint.respawn), "test.cp_b", "the file holds the new respawn point")


func test_a_waystone_needs_its_flag_and_fires_once_per_load() -> void:
	_load_level()
	var way := level.get_node("Waystones/CpWay") as Waystone
	assert_true(way.is_in_group("waystones") and way.is_in_group("checkpoints"), "groups")
	assert_eq(way.requires_flags, PackedStringArray(["test.way_open"]), "needs test.way_open")
	assert_false(way.is_open(), "closed without the flag")
	assert_false((way.get_node("Glow") as Node3D).visible, "no glow while closed")
	assert_true(way.look != null and way.look.state_name() == "shut", "C3: its monument dark while shut")
	GameSession.place_player(player, way.spawn_transform())
	await step_ticks(40)
	assert_false(way.is_reached(), "standing inside does not reach a closed waystone")
	assert_eq(reached.size(), 0, "no checkpoint_reached")
	saved.clear()
	WorldState.set_flag("test.way_open", true)
	assert_true(way.is_reached(), "the flag opens it and the player inside reaches it at once")
	assert_eq(reached, ["test.cp_way"] as Array[String], "checkpoint_reached once")
	# C3: the monument shows it (its runes lit, its ring and beam: known), not the old glow box
	assert_true(way.look != null and way.look.state_name() == "known", "its monument lit: known")
	assert_false((way.get_node("Glow") as Node3D).visible, "the old glow box stays hidden under the monument")
	await step_ticks(2)
	assert_eq(saved.size(), 1, "GameSession took the checkpoint")
	assert_eq(GameSession.respawn_id, "test.cp_way", "respawn at the waystone")
	await step_ticks(70)
	GameSession.place_player(player, (level.get_node("Checkpoints/CpB") as CheckpointMarker).spawn_transform())
	await step_ticks(35)
	GameSession.place_player(player, way.spawn_transform())
	await step_ticks(35)
	assert_eq(reached.size(), 1, "still once in this load, after leaving and coming back")
	await _unload_level()
	_load_level()
	var way2 := level.get_node("Waystones/CpWay") as Waystone
	assert_false(way2.is_reached(), "a new load starts unreached")
	assert_true(way2.is_open(), "the flag is world state: still open")
	GameSession.place_player(player, way2.spawn_transform())
	var ok: bool = await TestWait.until(self, func() -> bool: return way2.is_reached(), 40)
	assert_true(ok, "the 2 Hz check reaches it again in the new load")
	assert_eq(reached.size(), 2, "once per load")


func test_the_flow_test_level_layout() -> void:
	var text := FileAccess.get_file_as_string(FLOW)
	assert_true(text.length() > 0, "the generated scene is committed")
	# P49: SceneKit.save gives every node its stable unique_id (stripped up to 0.10.0-m10).
	assert_true(text.contains(" unique_id=%d]" % SceneKit.stable_node_id(FLOW, ".")), "with the kit's stable node ids (SceneKit.save)")
	_load_level(false)
	assert_eq(level.level_id, "test.flow", "level id")
	assert_eq(level.start_checkpoint, "test.cp_a", "start checkpoint")
	var ids := PackedStringArray()
	for n in get_tree().get_nodes_in_group("checkpoints"):
		if level.is_ancestor_of(n):
			ids.append((n as CheckpointMarker).checkpoint_id)
	ids.sort()
	assert_eq(ids, PackedStringArray(["test.cp_a", "test.cp_b", "test.cp_way"]), "two markers and the waystone")
	var way := level.get_node("Waystones/CpWay") as Waystone
	assert_true(way.get_node("Stone").position.z >= 3.0, "the stone stands behind the respawn point")
	var fence := level.get_node("Fence") as BreakableProp
	assert_eq(fence.world_id, "test.flow_fence", "the fence's world id")
	assert_true(level.has_node("Spawns/StubEnemy"), "the stub enemy spawn point")
	assert_true(level.stub_spawn_position().distance_to(player.global_position) > 40.0,
		"far enough from the player that a stub there never defers a checkpoint")
	assert_true(player.global_position.distance_to((level.get_node("Checkpoints/CpA") as Node3D).global_position) < 0.01,
		"the Player stands on the start checkpoint")
