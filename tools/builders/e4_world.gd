extends RefCounted
## Builder (E4; after e3_titans.gd in build_scenes' BUILDERS): the last chain at the Hornstone.
##   scenes/world/last_chain.tscn   prop.last_chain (a world seal, kind "last_chain"): the last chain of the first
##                                  titan's binding made fast to an iron staple in the rock at the Hornstone's foot,
##                                  running north into the cleft under the Sundered Horns. Heaved (stage 10 only) the
##                                  staple comes out of the rock and the chain goes back into the mountain
##                                  (on_destroyed_flags: world.horns.last_chain_broken). Its iron and rock are made at
##                                  load (LastChainLook); its block and hurtbox the staple's and the rock's.

const WP2 := preload("res://tools/builders/world_props2.gd")
const LAST_CHAIN := "res://scenes/world/last_chain.tscn"
const S_CHAIN_LOOK := "res://scripts/world/last_chain_look.gd"


static func build_all(kit: SceneKit) -> void:
	kit.save(build_last_chain(kit), LAST_CHAIN)


static func build_last_chain(kit: SceneKit) -> Node:
	var root := WP2._breakable_root(kit, "LastChain", "world.horns.last_chain", "prop.last_chain", Vector3(0, 9.0, 0))
	root.add_child(WP2._block(kit, "BlockStaple", Vector3(16.0, 19.0, 8.0), Vector3(0, 9.5, -0.5)))
	root.add_child(WP2._hurtboxes(kit, Vector3(18.0, 20.0, 11.0), Vector3(0, 10.0, -1.0)))
	var intact := kit.n3("Intact")
	intact.add_child(kit.scripted(kit.n3("Fast"), S_CHAIN_LOOK, {"broken": false}))
	root.add_child(intact)
	var torn := kit.n3("Broken")
	torn.add_child(kit.scripted(kit.n3("Torn"), S_CHAIN_LOOK, {"broken": true}))
	torn.visible = false
	root.add_child(torn)
	root.add_child(WP2._heave_point(kit, 28.0))
	return root
