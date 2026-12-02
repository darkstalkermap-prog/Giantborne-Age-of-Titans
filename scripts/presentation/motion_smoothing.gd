class_name MotionSmoothing
extends RefCounted
## H3 (decision H3-2): smooth motion - the engine's physics interpolation, opted into body by body. The simulation
## moves bodies 60 times a second; a screen draws 144 frames a second, or the Web's uneven ones, and drew each body
## where the last tick left it (still for a frame or two, then a jump). With smooth motion on, a body the sim moves
## is drawn between its last two ticks by the frame's share of the tick (Engine.get_physics_interpolation_fraction):
## one tick (16.7 ms) behind, never ahead, without judder. Render-only: nothing the simulation reads changes.
##
## Opt-in (Godot 4.6, checked by experiment): the scene tree's root is OFF and each body the sim moves is ON
## (opt_in): the giant, every enemy, titan and townsman, projectiles' meshes and the debris' bodies. A node moved in
## _process must not be interpolated (the engine would blend its frame-time moves between ticks and shake it), so
## everything under an opted-in body - the rigs, which pose in _process - is OFF and drawn at its body's interpolated
## place times its own local transform (the engine composes an OFF child with its ON parent's interpolated
## transform). The camera rig moves in _process too: OFF, following the giant where he is drawn (drawn_position).
## Anything else (the world, chunks, the HUD, the crowd's MultiMesh nodes, particles) is not interpolated and
## behaves as before.
##
## Code that places something by a body in _process (the camera, the cape's cloth, the crowds, the lock marker) reads
## drawn_transform / drawn_position instead of the body's global transform: the tick's transform would put it up to
## a tick ahead of the drawn body.
##
## A teleport (a respawn, a fast travel, a level change, a debug move, a pooled body put back) would be drawn as a
## streak across the tick: reset_physics_interpolation() snaps it. Sim does it for any actor that moved more than
## TELEPORT_M in one tick (watch_teleports), and the teleporting code calls teleported() where it knows.
##
## The setting "Smooth motion" (Settings.smooth_motion, on by default) switches it (apply). Headless runs (the tests,
## the bots, the soaks) run without it unless `forced` (a test or a tool turns it on to measure it).

## A body moved further than this in one tick (m) is taken as a teleport (a 42 m giant's sprint is under 0.4 m).
const TELEPORT_M := 4.0

## True while the scene tree interpolates (apply()).
static var active := false
## Tests and tools: on (true) or off (false) whatever the setting and the display; null follows them.
static var forced: Variant = null


## Whether smooth motion should be on now: the setting, on a display (headless runs are deterministic and draw
## nothing), unless `forced`.
static func wanted() -> bool:
	if forced != null:
		return bool(forced)
	return bool(Settings.get_value("smooth_motion")) and DisplayServer.get_name() != "headless"


## Puts the tree in the state wanted(): its root OFF (bodies opt in) and its interpolation on or off. A switch resets
## every opted-in body (no streak from a stale previous tick).
static func apply(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	tree.root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	var want := wanted()
	if tree.physics_interpolation != want:
		tree.physics_interpolation = want
		if want:
			for n: Node in tree.get_nodes_in_group(GROUP):
				n.reset_physics_interpolation()
	active = want


const GROUP := &"interpolated_bodies"


## A viewport interpolates its scene by default (the engine's Viewport is ON): a SubViewport's scene (the player
## screen's giant, the creator's) is posed in _process, so it is OFF like the root.
static func _on_node_added(n: Node) -> void:
	if n is SubViewport and n.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_ON:
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## `body` (moved by the simulation, in physics ticks) is drawn interpolated; its children are not (they are placed in
## _process, or not moved at all) and follow it where it is drawn.
static func opt_in(body: Node3D) -> void:
	if body == null:
		return
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	body.add_to_group(GROUP)
	for c: Node in body.get_children():
		_child_off(c)
	if not body.child_entered_tree.is_connected(_child_off):
		body.child_entered_tree.connect(_child_off)   # what is added later (an effect, a held thing) too
	if body.is_inside_tree():
		body.reset_physics_interpolation()


static func _child_off(c: Node) -> void:
	if c is Node3D and c.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_INHERIT:
		c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## Where `n` is drawn this frame: its nearest interpolated ancestor (or itself) between its last two ticks, times the
## way down from it now. Without smooth motion, its global transform.
static func drawn_transform(n: Node3D) -> Transform3D:
	if not active or n == null or not n.is_inside_tree():
		return n.global_transform if n != null else Transform3D.IDENTITY
	var a := n
	while a != null and a.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_ON:
		if a.top_level:
			return n.global_transform
		a = a.get_parent() as Node3D
	if a == null:
		return n.global_transform
	if a == n:
		return n.get_global_transform_interpolated()
	return a.get_global_transform_interpolated() * (a.global_transform.affine_inverse() * n.global_transform)


static func drawn_position(n: Node3D) -> Vector3:
	return drawn_transform(n).origin


## How far `n` is drawn from where its tick put it (add it to a point taken from the tick's transforms).
static func drawn_offset(n: Node3D) -> Vector3:
	if not active or n == null:
		return Vector3.ZERO
	return drawn_position(n) - n.global_position


## `n` was moved without crossing the space between (a teleport): drawn where it is from the next frame.
static func teleported(n: Node) -> void:
	if n != null and n.is_inside_tree():
		n.reset_physics_interpolation()
