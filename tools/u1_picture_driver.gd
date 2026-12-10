extends Node
## U1: the pictures' driver (docs/systems/U1.md §3.1) - run by tools/u1_stills.gd with --u1-driver=pictures in the
## sandbox. Every shot of SHOTS is one picture of what a move, a passive talent or an ancestry DOES:
##   * the stage takes the shot's family tone (FAMILIES: attack warm red-brown, defence steel-blue, heal green, storm
##     violet, movement amber, passive neutral stone) - the sky, the fog, the sun and the ground;
##   * the game's own giant is staged (his growth stage, the move learned and put in slot 1, his pools full, his
##     cooldowns clear), soldiers (their AI off) stand where the shot wants them, and the move is pressed through the
##     input router (or a light combo, a heavy blow, a block, a run, nothing);
##   * at the shot's moment (`at`: a phase of the move and how far into it) the world is paused, the camera is put
##     where the shot says (`cam`: round him, how high, how far; `focus`: what it looks at), and the picture-only
##     effects of `fx` are built to show what the move does - the shockwave ring and flying rocks of a stomp, the
##     sweep's trail (from the club's own path in this move), the boulder in flight, the charge's speed lines and
##     dust, the roar's cone, a ward's shell, a heal's rising light, lightning, cracked ground, a held soldier, ...;
##   * the frame is saved as <out>/<shot>.png, then the same frame again as masks, white on black - the giant alone
##     (<shot>_mask.png), the effects that count alone (<shot>_fx.png) - and the shot's family as <shot>.json.
## tools/u1_pictures.py crops each to the giant and his effect, checks that the giant fills a fair share of it and
## sits inside it (else it refuses the picture), grades it, frames it in its family's colour and shrinks it.
##
##   xvfb-run -a -s "-screen 0 1024x1024x24" tools/gd.sh --path . --rendering-driver opengl3 --resolution 1024x1024 \
##     --audio-driver Dummy -s res://tools/u1_stills.gd -- --no-user-settings --mode=sandbox --no-cutscenes \
##     --u1-driver=pictures --u1-out=<dir> [--u1-shots=heavy_footfall,talent_tireless,...]
##
## --u1-shots=titans renders the titans' portraits instead: every titan of data/titans/titan_roster.json from its own
## enemy scene (its AI off, idle), three-quarter and a little from below on a stage of its own world with a clear
## ground (only the floor under its feet holds it up), saved as <out>/portrait_<name>.png at PORTRAIT
## (tools/u1_pictures.py shrinks them into assets/ui/titans/).
##
## Prints U1_PICTURES {"shots": [...]} when done.

const PREFIX := "U1_PICTURES "
const SOLDIER := "res://scenes/enemies/soldier.tscn"
const MAX_FRAMES := 240
## The least margin (a fraction of the frame) the camera keeps round his figure, unless the shot is a close-up.
const FIT_MARGIN := 0.06
## The pictures' own stage, far from the sandbox's arena.
const STAGE_AT := Vector3(2400.0, 0.0, 2400.0)
## The mask pass's layers (the giant's meshes use 1-3).
const GIANT_BIT := 1 << 14
const FX_BIT := 1 << 15
const ROSTER := "res://data/titans/titan_roster.json"
const PORTRAIT := Vector2i(640, 800)

## A family's tone: the sky (top, horizon), the fog, the sun's colour and strength, the ground's tint and the dust's
## colour.
const FAMILIES := {
	"attack": {"top": Color(0.2, 0.13, 0.11), "horizon": Color(0.62, 0.42, 0.32), "fog": Color(0.58, 0.42, 0.33),
		"sun": Color(1.0, 0.8, 0.6), "sun_e": 1.35, "ground": Color(1.0, 0.82, 0.68), "dust": Color(0.5, 0.4, 0.33, 0.6)},
	"defence": {"top": Color(0.12, 0.17, 0.27), "horizon": Color(0.5, 0.58, 0.68), "fog": Color(0.48, 0.55, 0.64),
		"sun": Color(0.86, 0.92, 1.0), "sun_e": 1.2, "ground": Color(0.78, 0.84, 0.94), "dust": Color(0.45, 0.47, 0.5, 0.55)},
	"heal": {"top": Color(0.1, 0.2, 0.15), "horizon": Color(0.48, 0.62, 0.46), "fog": Color(0.46, 0.58, 0.45),
		"sun": Color(0.96, 1.0, 0.86), "sun_e": 1.15, "ground": Color(0.8, 0.95, 0.76), "dust": Color(0.42, 0.48, 0.38, 0.5)},
	"storm": {"top": Color(0.06, 0.05, 0.12), "horizon": Color(0.36, 0.33, 0.5), "fog": Color(0.32, 0.3, 0.45),
		"sun": Color(0.78, 0.78, 1.0), "sun_e": 0.85, "ground": Color(0.7, 0.7, 0.86), "dust": Color(0.4, 0.4, 0.48, 0.55)},
	"movement": {"top": Color(0.28, 0.2, 0.11), "horizon": Color(0.8, 0.63, 0.36), "fog": Color(0.74, 0.58, 0.36),
		"sun": Color(1.0, 0.86, 0.58), "sun_e": 1.4, "ground": Color(1.0, 0.88, 0.66), "dust": Color(0.62, 0.5, 0.35, 0.6)},
	"passive": {"top": Color(0.22, 0.22, 0.22), "horizon": Color(0.58, 0.57, 0.54), "fog": Color(0.54, 0.53, 0.51),
		"sun": Color(1.0, 0.96, 0.9), "sun_e": 1.15, "ground": Color(0.88, 0.88, 0.86), "dust": Color(0.48, 0.46, 0.43, 0.55)},
}

## The effects' colours.
const WARM := Color(1.0, 0.78, 0.5)
const FIRE := Color(1.0, 0.5, 0.18)
const RED := Color(1.0, 0.25, 0.15)
const STEEL := Color(0.55, 0.75, 1.0)
const GREEN := Color(0.45, 1.0, 0.45)
const VIOLET := Color(0.78, 0.7, 1.0)
const RUNE := Color(0.45, 0.75, 1.0)
const PALE := Color(0.95, 0.9, 0.8)

## Every picture: name -> its spec.
##   do      the ability performed, or "light" (a combo), "heavy", "block", "sprint", "idle"; default "ability.<name>"
##   stage   the giant's growth stage (default the ability's unlock stage, at least 1)
##   family  its tone and frame (FAMILIES)
##   at      when: [phase, fraction(, the k-th move of a combo)] - phase "windup" / "active" / "recovery" - or
##           ["frame", n] counted from the press (default ["active", 0.3])
##   cam     [yaw (degrees round him, 0 in front of him, + to his right), pitch (degrees up), distance (in his
##           heights), fov (default 40)]
##   focus   what the camera looks at: an anchor (_anchor), default [0.15, 0.5, 0.0]
##   foes    where soldiers stand: "front", "close", "ring", "rank", "line", "far", "flee", "none" (default "front")
##   fx      the effects, [kind, {params}] (_fx)
##   close   a close-up: the giant may run out of the frame (the crop keeps the whole frame)
const SHOTS := {
	# ---- attack: warm red-brown
	"heavy_footfall": {"family": "attack", "at": ["active", 0.05], "cam": [38, 14, 2.0], "foes": "ring",
		"fx": [["ring", {"at": "foot_r", "r": 1.05, "w": 0.06, "color": WARM, "e": 1.6}],
			["ring", {"at": "foot_r", "r": 0.6, "w": 0.1, "color": FIRE, "e": 0.7}],
			["debris", {"at": "foot_r", "r": 0.9, "inner": 0.25, "n": 18, "size": 0.05, "top": 0.5, "streak": true}],
			["dust", {"at": "foot_r", "r": 1.0, "inner": 0.45, "n": 26, "size": 0.22, "top": 0.25}],
			["fling", {"k": 0, "at": [0.55, 0.12, 0.45], "tilt": [0, 0, 55]}],
			["fling", {"k": 1, "at": [0.7, 0.2, -0.35], "tilt": [40, 0, -30]}]]},
	"titan_stomp": {"family": "attack", "at": ["active", 0.05], "cam": [20, 58, 2.3], "focus": [0.1, 0.25, 0.0], "foes": "ring",
		"fx": [["cracks", {"at": "foot_r", "r": 0.9, "polar": true, "glow": FIRE}],
			["ring", {"at": "foot_r", "r": 1.25, "w": 0.05, "color": WARM, "e": 1.8}],
			["ring", {"at": "foot_r", "r": 0.8, "w": 0.07, "color": FIRE, "e": 0.9}],
			["debris", {"at": "foot_r", "r": 1.0, "inner": 0.3, "n": 24, "size": 0.045, "top": 0.35}],
			["dust", {"at": "foot_r", "r": 1.2, "inner": 0.7, "n": 30, "size": 0.2, "top": 0.15}],
			["topple", {}]]},
	"sweeping_blow": {"family": "attack", "at": ["active", 0.75], "cam": [25, 34, 2.1],
		"fx": [["smear", {"arc": 120, "color": WARM, "e": 1.5}],
			["fling", {"k": 0, "at": [0.55, 0.15, -0.55], "tilt": [0, 0, -60]}],
			["dust", {"at": [0.6, 0.0, -0.3], "r": 0.4, "n": 10, "size": 0.18, "top": 0.15}]]},
	"formation_sweep": {"family": "attack", "at": ["active", 0.8], "cam": [10, 40, 2.0], "focus": [0.35, 0.2, 0.0], "foes": "rank",
		"fx": [["smear", {"arc": 160, "color": WARM, "e": 1.6, "reach": 1.15}],
			["rank_flung", {}],
			["dust", {"at": [0.7, 0.0, 0.0], "r": 0.7, "n": 18, "size": 0.16, "top": 0.12}]]},
	"cleave_of_ages": {"family": "attack", "at": ["active", 0.3], "cam": [78, 12, 1.55], "focus": [0.3, 0.42, 0.0],
		"fx": [["smear", {"arc": 180, "color": Color(1.0, 0.55, 0.35), "e": 1.7}],
			["sparks", {"at": "club", "n": 9, "len": 0.22, "color": WARM}],
			["debris", {"at": "club", "r": 0.35, "n": 10, "size": 0.025, "top": 0.4, "kind": "metal", "air": true}]]},
	"crushing_grip": {"family": "attack", "at": ["active", 0.6], "cam": [-35, 6, 0.8], "focus": "hand_l", "close": true,
		"fx": [["held", {"k": 0, "tilt": [0, 0, 70]}], ["squeeze", {"at": "hand_l", "color": WARM}],
			["dust", {"at": [0.4, 0.0, 0.3], "r": 0.4, "n": 8, "size": 0.12, "top": 0.1}]]},
	"rampart_grip": {"family": "attack", "at": ["active", 0.5], "cam": [30, -4, 2.0], "focus": [0.1, 0.6, 0.0],
		"fx": [["engine", {}], ["debris", {"at": "overhead", "r": 0.25, "n": 10, "size": 0.02, "top": 0.0, "air": true, "kind": "wood"}],
			["dust", {"at": [0.3, 0.0, 0.0], "r": 0.5, "n": 12, "size": 0.16, "top": 0.15}]]},
	"boulder_hurl": {"family": "attack", "at": ["recovery", 0.1], "cam": [82, 8, 2.1], "focus": [0.55, 0.55, 0.0],
		"fx": [["boulder", {"at": [1.0, 0.85, 0.05], "size": 0.17, "from": "hand_r", "pebbles": 6}],
			["dust", {"at": [0.1, 0.0, 0.25], "r": 0.3, "n": 10, "size": 0.14, "top": 0.1}],
			["pit", {"at": [0.15, 0.0, 0.25], "r": 0.2}]]},
	"crag_hurl": {"family": "attack", "at": ["recovery", 0.15], "cam": [150, 16, 1.7], "focus": [0.9, 0.45, 0.0], "foes": "far",
		"fx": [["arc_streak", {"from": "hand_r", "to": [1.9, 0.0, 0.05], "lift": 0.6, "w": 0.05, "color": PALE}],
			["boulder", {"at": [1.55, 0.45, 0.04], "size": 0.13}],
			["burst", {"at": [1.9, 0.0, 0.05], "r": 0.45, "color": WARM}]]},
	"mountain_hurl": {"family": "attack", "at": ["windup", 0.85], "cam": [50, 4, 2.0], "focus": [0.0, 0.8, 0.0],
		"fx": [["boulder", {"at": [0.0, 1.3, 0.0], "size": 0.3, "pebbles": 0}],
			["debris", {"at": "overhead", "r": 0.45, "n": 14, "size": 0.025, "top": -0.6, "air": true}],
			["dust", {"at": "feet", "r": 0.5, "n": 14, "size": 0.16, "top": 0.12}]]},
	"earthquake": {"family": "attack", "at": ["active", 0.3], "cam": [150, 45, 2.3], "focus": [0.9, 0.15, 0.0], "foes": "line",
		"fx": [["cracks", {"at": [0.25, 0.0, 0.0], "len": 2.4, "w": 0.9, "glow": Color(1.0, 0.5, 0.2), "hot": true}],
			["slabs", {"at": [0.25, 0.0, 0.0], "len": 2.2, "n": 12}],
			["dust", {"line": [0.3, 2.4], "n": 26, "size": 0.2, "top": 0.3}],
			["topple", {}]]},
	"shattering_tread": {"family": "attack", "at": ["active", 0.3], "cam": [60, 18, 2.2], "focus": [0.6, 0.3, 0.0], "foes": "line",
		"fx": [["cracks", {"at": [0.25, 0.0, 0.0], "len": 3.0, "w": 0.7, "glow": Color(1.0, 0.55, 0.15), "hot": true}],
			["spikes", {"line": [0.4, 2.8], "n": 16, "len": 0.25}],
			["dust", {"line": [0.3, 2.8], "n": 26, "size": 0.18, "top": 0.25}],
			["topple", {}]]},
	"titan_surge": {"family": "attack", "at": ["active", 0.5], "cam": [18, -4, 1.7], "focus": [0.05, 0.55, 0.0], "foes": "none",
		"fx": [["glow", {"color": Color(1.0, 0.62, 0.2), "e": 1.6}], ["embers", {"r": 0.45, "n": 60, "top": 1.1, "color": FIRE}],
			["ring", {"at": "feet", "r": 0.55, "w": 0.12, "color": FIRE, "e": 0.9}],
			["column", {"r": 0.32, "h": 1.0, "color": Color(1.0, 0.5, 0.15), "e": 0.55}]]},
	"titan_roar": {"family": "attack", "at": ["active", 0.4], "cam": [110, 10, 2.2], "focus": [0.6, 0.6, 0.0], "foes": "flee",
		"fx": [["cone", {"len": 1.6, "angle": 26, "color": WARM, "e": 1.0}],
			["dust", {"line": [0.6, 1.8], "n": 20, "size": 0.16, "top": 0.15}]]},
	"worldshaking_roar": {"family": "attack", "at": ["active", 0.4], "cam": [150, 32, 2.4], "focus": [0.3, 0.4, 0.0], "foes": "ring",
		"fx": [["waves", {"at": "mouth", "n": 4, "r0": 0.08, "step": 0.1, "color": WARM, "e": 1.2}],
			["ring", {"at": "feet", "r": 1.0, "w": 0.06, "color": WARM, "e": 1.6}],
			["cracks", {"at": "feet", "r": 0.8, "polar": true, "glow": FIRE}],
			["topple", {}]]},
	"wild_surge": {"family": "attack", "at": ["active", 0.5], "cam": [55, 4, 1.7], "focus": [0.0, 0.55, 0.0], "foes": "none",
		"fx": [["glow", {"color": Color(1.0, 0.25, 0.12), "e": 1.7}], ["embers", {"r": 0.4, "n": 50, "top": 1.0, "color": RED}],
			["wisps", {"n": 9, "color": Color(1.0, 0.3, 0.15)}]]},
	# ---- defence: steel-blue
	"stone_skin": {"family": "defence", "at": ["active", 0.6], "cam": [-30, 6, 1.4], "focus": [0.0, 0.55, 0.0], "foes": "none",
		"fx": [["stone", {}], ["debris", {"at": "chest", "r": 0.35, "n": 14, "size": 0.025, "top": 0.0, "air": true}],
			["flash", {"at": "chest", "size": 0.5, "color": Color(0.8, 0.85, 0.9), "e": 0.5}]]},
	"bulwark": {"family": "defence", "at": ["active", 0.6], "cam": [32, 8, 2.0], "focus": [0.3, 0.45, 0.0],
		"fx": [["shield_wall", {"r": 0.5, "arc": 110, "h": 0.9, "color": STEEL}],
			["sparks", {"at": [0.5, 0.45, -0.15], "n": 7, "len": 0.14, "color": STEEL}],
			["sparks", {"at": [0.5, 0.3, 0.2], "n": 6, "len": 0.12, "color": STEEL}],
			["arrows", {"at": [0.55, 0.4, 0.0], "n": 6}]]},
	"stonewall_stance": {"family": "defence", "at": ["active", 0.6], "cam": [22, -3, 1.9], "focus": [0.0, 0.45, 0.0], "foes": "none",
		"fx": [["stone", {"legs": true}], ["spikes", {"r": 0.48, "n": 14, "len": 0.32}],
			["ring", {"at": "feet", "r": 0.6, "w": 0.06, "color": STEEL, "e": 1.0}]]},
	"bedrock_ward": {"family": "defence", "at": ["active", 0.6], "cam": [30, 12, 2.3], "focus": [0.0, 0.5, 0.0], "foes": "none",
		"fx": [["dome", {"r": 0.72, "color": Color(0.95, 0.72, 0.42), "grid": true}],
			["orbit_rocks", {"r": 0.6, "n": 8}], ["ring", {"at": "feet", "r": 0.72, "w": 0.04, "color": Color(1.0, 0.75, 0.45), "e": 1.2}]]},
	# ---- heal: green
	"ancestral_mend": {"family": "heal", "at": ["active", 0.6], "cam": [20, 6, 1.9], "focus": [0.0, 0.55, 0.0], "foes": "none",
		"fx": [["column", {"r": 0.42, "h": 1.5, "color": GREEN, "e": 0.9}], ["motes", {"r": 0.5, "n": 70, "top": 1.4, "color": GREEN}],
			["glow", {"color": GREEN, "e": 1.0}], ["ring", {"at": "feet", "r": 0.5, "w": 0.08, "color": GREEN, "e": 1.1}]]},
	"primal_regrowth": {"family": "heal", "at": ["active", 0.6], "cam": [-35, 16, 1.8], "focus": [0.0, 0.45, 0.0], "foes": "none",
		"fx": [["vines", {"n": 6, "top": 0.75, "color": Color(0.5, 1.0, 0.35)}], ["leaves", {"r": 0.55, "n": 46, "top": 1.1}],
			["ring", {"at": "feet", "r": 0.55, "w": 0.1, "color": Color(0.5, 1.0, 0.3), "e": 1.0}]]},
	# ---- storm and runes: violet
	"runic_bolt": {"family": "storm", "at": ["recovery", 0.1], "cam": [84, 6, 2.0], "focus": [0.6, 0.55, 0.0],
		"fx": [["orb", {"at": [0.95, 0.6, 0.0], "size": 0.13, "color": RUNE, "from": "hand_r"}],
			["glyphs", {"at": "hand_r", "r": 0.12, "n": 5, "size": 0.07, "color": RUNE}]]},
	"rune_lance": {"family": "storm", "at": ["recovery", 0.1], "cam": [140, 12, 2.0], "focus": [0.9, 0.5, 0.0], "foes": "line",
		"fx": [["beam", {"from": "hand_r", "to": [3.0, 0.4, 0.0], "w": 0.06, "color": RUNE}],
			["hits", {"color": RUNE}]]},
	"storm_call": {"family": "storm", "at": ["recovery", 0.2], "cam": [110, 8, 2.4], "focus": [0.5, 0.5, 0.0], "foes": "front",
		"fx": [["lightning", {"from": [1.0, 2.4, 0.1], "to": [1.0, 0.0, 0.05], "w": 0.03, "color": VIOLET, "frame": false}],
			["burst", {"at": [1.0, 0.0, 0.05], "r": 0.35, "color": VIOLET}],
			["lightning", {"from": [1.0, 0.0, 0.05], "to": [0.75, 0.25, 0.35], "w": 0.012, "color": VIOLET}],
			["lightning", {"from": [1.0, 0.0, 0.05], "to": [1.25, 0.2, -0.3], "w": 0.012, "color": VIOLET}]]},
	"thunderhead": {"family": "storm", "at": ["active", 0.3], "cam": [20, 16, 2.1], "focus": [0.0, 0.5, 0.0], "foes": "ring",
		"fx": [["arcs", {"from": "head", "color": VIOLET}], ["flash", {"at": "head", "size": 0.45, "color": VIOLET, "e": 1.2}],
			["ring", {"at": "feet", "r": 1.0, "w": 0.05, "color": VIOLET, "e": 1.2}]]},
	"thunder_roar": {"family": "storm", "at": ["active", 0.4], "cam": [78, 6, 1.9], "focus": [0.55, 0.6, 0.0], "foes": "front",
		"fx": [["cone", {"len": 1.2, "angle": 24, "color": VIOLET, "e": 1.2}], ["cower", {}],
			["lightning", {"from": "mouth", "to": [0.9, 0.55, 0.15], "w": 0.01, "color": VIOLET}]]},
	"heavens_wrath": {"family": "storm", "at": ["active", 0.5], "cam": [35, 16, 2.6], "focus": [0.0, 0.5, 0.0], "foes": "ring",
		"fx": [["lightning", {"from": [0.95, 2.6, 0.35], "to": [0.95, 0.0, 0.35], "w": 0.03, "color": VIOLET, "frame": false}],
			["lightning", {"from": [-0.3, 2.6, 1.0], "to": [-0.3, 0.0, 0.95], "w": 0.03, "color": VIOLET, "frame": false}],
			["lightning", {"from": [0.2, 2.6, -1.0], "to": [0.25, 0.0, -0.95], "w": 0.03, "color": VIOLET, "frame": false}],
			["burst", {"at": [0.95, 0.0, 0.35], "r": 0.3, "color": VIOLET}], ["burst", {"at": [-0.3, 0.0, 0.95], "r": 0.3, "color": VIOLET}],
			["burst", {"at": [0.25, 0.0, -0.95], "r": 0.3, "color": VIOLET}],
			["flash", {"at": "overhead", "size": 0.5, "color": VIOLET, "e": 1.2}],
			["ring", {"at": "feet", "r": 1.15, "w": 0.05, "color": VIOLET, "e": 1.4}]]},
	# ---- movement: amber
	"shoulder_charge": {"family": "movement", "at": ["active", 0.5], "cam": [48, 6, 2.0], "focus": [0.35, 0.45, 0.0],
		"fx": [["speedlines", {"n": 16, "len": 0.9, "color": PALE}], ["dust", {"behind": 1.4, "n": 26, "size": 0.2, "top": 0.2}],
			["fling", {"k": 0, "at": [0.55, 0.45, 0.25], "tilt": [70, 0, 30]}], ["fling", {"k": 1, "at": [0.7, 0.25, -0.3], "tilt": [-50, 0, -40]}],
			["fling", {"k": 2, "at": [0.95, 0.6, 0.05], "tilt": [100, 0, 10]}]]},
	"colossus_stride": {"family": "movement", "at": ["windup", 0.85], "cam": [88, 6, 2.0], "focus": [0.3, 0.45, 0.0], "foes": "none",
		"fx": [["wall", {"at": [0.35, 0.0, 0.0], "h": 0.32, "n": 14}], ["speedlines", {"n": 8, "len": 0.6, "color": PALE}],
			["dust", {"at": "feet", "r": 0.3, "n": 10, "size": 0.14, "top": 0.1}]]},
	"skyfall_leap": {"family": "movement", "at": ["windup", 0.6], "cam": [90, 4, 2.6], "focus": [0.6, 0.55, 0.0], "foes": "front",
		"fx": [["speedlines", {"n": 12, "len": 0.8, "color": PALE}],
			["cracks", {"at": [1.5, 0.0, 0.0], "r": 0.75, "polar": true, "glow": FIRE}],
			["ring", {"at": [1.5, 0.0, 0.0], "r": 0.85, "w": 0.06, "color": WARM, "e": 1.4}],
			["dust", {"at": "feet", "r": 0.3, "n": 10, "size": 0.14, "top": 0.1}]]},
	# ---- passive talents: neutral stone - what each gives, never just a stance
	"talent_bloodied_fury": {"family": "passive", "do": "heavy", "at": ["recovery", 0.15], "cam": [42, 10, 1.8], "focus": [0.3, 0.4, 0.0],
		"fx": [["fallen", {"k": 0, "at": [0.6, 0.0, 0.05]}], ["feed", {"from": [0.6, 0.05, 0.05], "color": RED}],
			["glow", {"color": RED, "e": 0.8}]]},
	"talent_bone_breaker": {"family": "passive", "do": "heavy", "at": ["active", 0.5], "cam": [70, 4, 0.75], "focus": "club", "close": true,
		"fx": [["shield_break", {"at": "club"}], ["flash", {"at": "club", "size": 0.25, "color": WARM, "e": 0.9}],
			["sparks", {"at": "club", "n": 8, "len": 0.16, "color": WARM}]]},
	"talent_heavy_hands": {"family": "passive", "do": "heavy", "at": ["recovery", 0.05], "cam": [82, 2, 1.5], "focus": [0.45, 0.3, 0.0], "foes": "none",
		"fx": [["burst", {"at": "club_ground", "r": 0.4, "color": WARM}],
			["debris", {"at": "club_ground", "r": 0.35, "n": 14, "size": 0.035, "top": 0.45, "streak": true}]]},
	# C5: the five passives that looked alike at 64 px each get a picture of their own - a soldier flung far (Iron
	# Grip), the planted feet up close (Steady Stance), blows breaking on him seen from the foes' side (Juggernaut),
	# arrows snapping on his chest up close (Unyielding), and the giant alone from behind (Unaligned).
	"talent_iron_grip": {"family": "passive", "do": "light", "at": ["recovery", 0.2], "cam": [95, 8, 1.6], "focus": [0.4, 0.55, 0.0], "foes": "front",
		"fx": [["thrown", {"k": 0, "from": "hand_r", "at": [1.2, 0.9, 0.0]}],
			["speedlines", {"n": 8, "len": 0.5, "color": PALE}]]},
	"talent_juggernaut": {"family": "passive", "do": "idle", "at": ["frame", 30], "cam": [-8, -6, 2.0], "focus": [0.0, 0.55, 0.0], "foes": "close",
		"fx": [["sparks", {"at": "chest", "n": 10, "len": 0.14, "color": WARM}], ["sparks", {"at": "thigh_l", "n": 7, "len": 0.1, "color": WARM}],
			["waves", {"at": "chest", "n": 3, "r0": 0.08, "step": 0.08, "color": WARM, "e": 1.0}]]},
	"talent_relentless": {"family": "passive", "do": "light", "at": ["active", 0.7, 3], "cam": [20, 30, 2.0], "focus": [0.2, 0.45, 0.0],
		"fx": [["smear", {"color": PALE, "e": 1.2, "blows": [[-40, 0.45, 0.55, 120, 1], [50, 0.62, 0.55, 120, -1], [-10, 0.35, 0.6, 140, 1]]}]]},
	"talent_titans_wrath": {"family": "passive", "do": "heavy", "at": ["active", 0.4], "cam": [22, -8, 1.8], "focus": [0.2, 0.5, 0.0],
		"fx": [["glow", {"color": Color(1.0, 0.75, 0.3), "e": 1.2}], ["burst", {"at": "feet", "r": 0.5, "color": Color(1.0, 0.75, 0.3)}],
			["embers", {"r": 0.4, "n": 30, "top": 1.0, "color": Color(1.0, 0.7, 0.25)}]]},
	"talent_grounded": {"family": "passive", "do": "idle", "at": ["frame", 30], "cam": [30, 6, 2.0], "focus": [0.0, 0.5, 0.0], "foes": "none",
		"fx": [["lightning", {"from": [0.1, 2.2, -0.2], "to": "clavicle_l", "w": 0.025, "color": VIOLET, "frame": false}],
			["lightning", {"from": "foot_l", "to": [0.3, 0.0, -0.55], "w": 0.012, "color": VIOLET}],
			["lightning", {"from": "foot_r", "to": [-0.35, 0.0, 0.45], "w": 0.012, "color": VIOLET}],
			["cracks", {"at": "feet", "r": 0.55, "polar": true, "glow": VIOLET}]]},
	"talent_mountains_heart": {"family": "passive", "do": "idle", "at": ["frame", 30], "cam": [8, 4, 0.75], "focus": "chest", "close": true, "foes": "none",
		"fx": [["heart", {"color": Color(1.0, 0.45, 0.25)}], ["glow", {"color": Color(1.0, 0.5, 0.3), "e": 0.6}]]},
	"talent_protector": {"family": "passive", "do": "idle", "at": ["frame", 30], "cam": [-22, 18, 2.0], "focus": [0.0, 0.55, 0.0], "foes": "none",
		"fx": [["beam_down", {"r": 0.35, "color": GREEN}], ["motes", {"r": 0.4, "n": 40, "top": 1.2, "color": GREEN, "fall": true}]]},
	"talent_steady_stance": {"family": "passive", "do": "block", "at": ["frame", 30], "cam": [35, 24, 0.68], "focus": "calf_l", "close": true, "foes": "none",
		"fx": [["pit", {"at": "feet", "r": 0.5}], ["cracks", {"at": "feet", "r": 0.48, "polar": true, "glow": Color(1.0, 0.72, 0.4)}],
			["dust", {"at": "feet", "r": 0.35, "inner": 0.15, "n": 14, "size": 0.1, "top": 0.05}],
			["ring", {"at": "feet", "r": 0.3, "w": 0.05, "color": Color(0.85, 0.8, 0.7), "e": 0.8}]]},
	"talent_stone_hide": {"family": "passive", "do": "idle", "at": ["frame", 30], "cam": [-35, 6, 0.95], "focus": "chest", "close": true, "foes": "none",
		"fx": [["stone", {}], ["arrows", {"at": "upperarm_l", "n": 5, "small": true}]]},
	"talent_tireless": {"family": "passive", "do": "sprint", "at": ["frame", 40], "cam": [90, 6, 2.3], "focus": [-0.3, 0.45, 0.0], "foes": "none",
		"fx": [["dust", {"behind": 2.0, "n": 40, "size": 0.26, "top": 0.25, "thick": true}], ["speedlines", {"n": 10, "len": 0.7, "color": PALE}]]},
	"talent_unyielding": {"family": "passive", "do": "idle", "at": ["frame", 30], "cam": [12, 4, 0.8], "focus": "chest", "close": true, "foes": "none",
		"fx": [["arrows", {"at": "chest", "n": 9, "small": true}], ["glow", {"color": STEEL, "e": 0.5}]]},
	"talent_kindled": {"family": "passive", "do": "heavy", "at": ["windup", 0.9], "cam": [30, 2, 1.5], "focus": [0.0, 0.7, 0.0], "foes": "none",
		"fx": [["embers", {"at": "hand_r", "r": 0.18, "n": 45, "top": 0.6, "color": FIRE}], ["flash", {"at": "hand_r", "size": 0.3, "color": FIRE, "e": 0.8}],
			["embers", {"at": "hand_l", "r": 0.15, "n": 25, "top": 0.5, "color": FIRE}]]},
	"talent_quick_runes": {"family": "passive", "do": "idle", "at": ["frame", 30], "cam": [0, 4, 1.8], "focus": [0.0, 0.55, 0.0], "foes": "none",
		"fx": [["dial", {"r": 0.48, "color": RUNE}], ["glyphs", {"at": [0.0, 0.55, 0.0], "r": 0.56, "n": 12, "size": 0.07, "color": RUNE}]]},
	"talent_regrowth": {"family": "passive", "do": "idle", "at": ["frame", 30], "cam": [40, 10, 1.7], "focus": [0.0, 0.5, 0.0], "foes": "none",
		"fx": [["leaves", {"r": 0.45, "n": 60, "top": 1.1}], ["glow", {"color": GREEN, "e": 0.8}]]},
	"talent_runic_mind": {"family": "passive", "do": "idle", "at": ["frame", 30], "cam": [15, 4, 0.55], "focus": "head", "close": true, "foes": "none",
		"fx": [["glyphs", {"at": "head", "r": 0.14, "n": 7, "size": 0.05, "color": RUNE}], ["flash", {"at": "head", "size": 0.25, "color": RUNE, "e": 0.4}]]},
	"talent_wellspring": {"family": "passive", "do": "idle", "at": ["frame", 30], "cam": [25, 14, 1.9], "focus": [0.0, 0.45, 0.0], "foes": "none",
		"fx": [["pool", {"r": 0.5, "color": RUNE}], ["column", {"r": 0.3, "h": 1.0, "color": RUNE, "e": 0.8}],
			["motes", {"r": 0.35, "n": 60, "top": 1.2, "color": RUNE}]]},
	"talent_worldsong": {"family": "passive", "do": "ability.runic_bolt", "at": ["active", 0.3], "cam": [70, 8, 1.9], "focus": [0.45, 0.6, 0.0],
		"fx": [["waves", {"at": "hand_r", "n": 5, "r0": 0.06, "step": 0.09, "color": VIOLET, "e": 1.3}],
			["motes", {"at": "hand_r", "r": 0.25, "n": 30, "top": 0.3, "color": VIOLET}]]},
	"unaligned": {"family": "passive", "do": "idle", "at": ["frame", 30], "cam": [170, 12, 2.4], "focus": [0.0, 0.5, 0.0], "foes": "none", "fx": []},
}

const GLOW_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, fog_disabled, depth_draw_never, cull_back;
uniform vec4 glow : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float push = 0.02;
void vertex() {
	VERTEX += NORMAL * push;
}
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = glow.rgb * (0.05 + rim * 1.3) * energy;
}
"""
## Rock over the skin (lit): a mottled grey with dark seams; only between min_y and max_y.
const STONE_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform float push = 0.02;
uniform float scale = 1.0;
uniform float min_y = -100000.0;
uniform float max_y = 100000.0;
uniform sampler2D scan : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1.0, 0.0, 0.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 0.0)), h3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(h3(i + vec3(0.0, 0.0, 1.0)), h3(i + vec3(1.0, 0.0, 1.0)), f.x), mix(h3(i + vec3(0.0, 1.0, 1.0)), h3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}
void vertex() {
	VERTEX += NORMAL * push;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 p = wp * scale;
	float n = n3(p * 3.0) * 0.55 + n3(p * 7.0) * 0.3 + n3(p * 17.0) * 0.15;
	float seam = (1.0 - smoothstep(0.0, 0.035, abs(n3(p * 2.2) - 0.5)));
	// C5: weathered rock, not grey paint - the project's CC0 stone scan (assets/scans/stone.png: RG normal, B height,
	// A detail) laid on from three sides, warm grey-brown with darker hollows and a little lichen
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 q = p * 1.6;
	vec4 s = texture(scan, q.yz) * w.x + texture(scan, q.xz) * w.y + texture(scan, q.xy) * w.z;
	vec3 c = mix(vec3(0.30, 0.27, 0.23), vec3(0.68, 0.63, 0.55), clamp(s.a * 0.75 + n * 0.45 - 0.1, 0.0, 1.0));
	c *= mix(0.55, 1.05, smoothstep(0.15, 0.65, s.b));
	c = mix(c, vec3(0.42, 0.45, 0.30), smoothstep(0.7, 0.8, n3(p * 5.0 + 3.1)) * 0.55);
	c = mix(c, vec3(0.06, 0.055, 0.05), seam);
	ALBEDO = c;
	NORMAL_MAP = vec3(s.rg, 1.0);
	NORMAL_MAP_DEPTH = 1.4;
	ROUGHNESS = 0.92;
	ALPHA = 0.95 * step(min_y, wp.y) * step(wp.y, max_y);
}
"""
## A strip whose u runs from its tail (0) to its head (1), brightest at the head; across it brightest in the middle
## (across = 0) or toward v = 1 (across = 1); `segs` > 0 breaks it into that many blows.
const RIBBON_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, fog_disabled, depth_draw_never, cull_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float tail = 1.5;
uniform int across = 0;
uniform float segs = 0.0;
void fragment() {
	float t = tail >= 0.0 ? pow(clamp(UV.x, 0.0, 1.0), tail) : pow(clamp(1.0 - UV.x, 0.0, 1.0), -tail);
	float c = 0.0;
	if (across == 0) { c = pow(clamp(1.0 - abs(UV.y * 2.0 - 1.0), 0.0, 1.0), 0.8); }
	else { c = smoothstep(0.0, 1.0, UV.y) * (0.35 + 0.65 * smoothstep(0.75, 1.0, UV.y)); }
	float s = 1.0;
	if (segs > 0.0) { s = 0.35 + 0.65 * smoothstep(0.0, 0.3, fract(UV.x * segs)); }
	ALBEDO = color.rgb * t * c * s * energy;
}
"""
## A ring on a quad (radius and width as fractions of its half side), broken a little, with a faint fill; `segs` > 0
## draws a runic dial instead (that many segments, ticks inside, a thin ring outside).
const RING_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, fog_disabled, depth_draw_never, cull_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float radius = 0.85;
uniform float width = 0.08;
uniform float fill = 0.12;
uniform float segs = 0.0;
uniform float seed = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	if (d > 1.0) { discard; }
	float a = atan(p.y, p.x);
	float band = exp(-pow((d - radius) / width, 2.0));
	float v = 0.0;
	if (segs > 0.0) {
		float k = fract(a / 6.28318 * segs);
		v = band * step(0.08, k) * step(k, 0.92);
		v += 0.8 * exp(-pow((d - radius * 0.86) / (width * 0.35), 2.0)) * step(0.5, fract(a / 6.28318 * segs * 4.0));
		v += 0.9 * exp(-pow((d - min(radius * 1.1, 0.97)) / (width * 0.3), 2.0));
		v += fill * (1.0 - smoothstep(0.0, radius, d));
	} else {
		float brk = 0.7 + 0.3 * sin(a * 7.0 + seed) * sin(a * 13.0 + seed * 2.3);
		v = band * brk + fill * (1.0 - smoothstep(radius * 0.2, radius, d)) * smoothstep(0.0, radius * 0.5, d);
	}
	ALBEDO = color.rgb * v * energy;
}
"""
## A soft billboard (additive): a glow, an ember, a mote (stretched tall: a streak).
const SPRITE_ADD_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, fog_disabled, depth_draw_never, cull_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float core = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.0) + core * (1.0 - smoothstep(0.0, 0.35, d));
	ALBEDO = color.rgb * a * energy;
}
"""
## A puff of dust (blended): a soft, lumpy disc facing the camera.
const DUST_SHADER := """
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled;
uniform vec4 color : source_color = vec4(0.5, 0.45, 0.4, 0.6);
uniform float seed = 0.0;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = n2(UV * 4.0 + seed) * 0.6 + n2(UV * 9.0 + seed * 1.7) * 0.4;
	float d = length(p) + (n - 0.5) * 0.45;
	ALBEDO = color.rgb * (0.85 + 0.3 * n);
	ALPHA = color.a * (1.0 - smoothstep(0.35, 1.0, d));
}
"""
## A rune mark facing the camera (additive): a stem and two or three strokes picked by `seed`.
const GLYPH_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, fog_disabled, depth_draw_never, cull_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float seed = 0.0;
float h1(float n) { return fract(sin(n) * 43758.5453); }
float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a; vec2 ba = b - a; float t = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0); return length(pa - ba * t); }
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	vec2 p = UV;
	float d = seg(p, vec2(0.5, 0.12), vec2(0.5, 0.88));
	float y1 = 0.2 + 0.25 * h1(seed);
	float s1 = h1(seed + 1.0) > 0.5 ? 1.0 : -1.0;
	d = min(d, seg(p, vec2(0.5, y1), vec2(0.5 + 0.28 * s1, y1 + 0.22)));
	float y2 = 0.45 + 0.25 * h1(seed + 2.0);
	float s2 = h1(seed + 3.0) > 0.4 ? -s1 : s1;
	d = min(d, seg(p, vec2(0.5, y2), vec2(0.5 + 0.28 * s2, y2 + 0.2)));
	if (h1(seed + 4.0) > 0.5) { d = min(d, seg(p, vec2(0.5, 0.5), vec2(0.78, 0.3))); }
	float a = (1.0 - smoothstep(0.02, 0.06, d)) + 0.35 * (1.0 - smoothstep(0.0, 0.2, d));
	ALBEDO = color.rgb * a * energy;
}
"""
## A see-through shell (additive): bright at its rim, with faint plates (`grid`) when asked.
const SHELL_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, fog_disabled, depth_draw_never, cull_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float grid = 0.0;
void fragment() {
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	float g = 0.0;
	if (grid > 0.0) {
		vec2 q = UV * vec2(28.0, 14.0);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		vec2 e = abs(fract(q) - 0.5);
		g = smoothstep(0.42, 0.5, max(e.x, e.y));
	}
	ALBEDO = color.rgb * (0.05 + f * 1.1 + g * 0.35) * energy;
}
"""
## A cone of force along its axis (object y: the apex at +height/2): rings running out from the apex, fading far off.
const CONE_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, fog_disabled, depth_draw_never, cull_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float height = 1.0;
varying float along;
void vertex() { along = clamp(0.5 - VERTEX.y / height, 0.0, 1.0); }
void fragment() {
	float rip = pow(0.5 + 0.5 * sin(along * 46.0), 3.0);
	float fade = smoothstep(0.0, 0.12, along) * pow(1.0 - along, 0.8);
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.2);
	ALBEDO = color.rgb * (0.12 + rip * 0.9) * fade * (0.25 + f) * energy;
}
"""
## A column of light (object y from -height/2 to +height/2): bright at its foot, fading upward, in vertical streaks.
const COLUMN_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, fog_disabled, depth_draw_never, cull_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
uniform float height = 1.0;
varying float up;
void vertex() { up = clamp(0.5 + VERTEX.y / height, 0.0, 1.0); }
void fragment() {
	float fade = pow(1.0 - up, 1.4) * smoothstep(0.0, 0.05, up);
	float streak = 0.55 + 0.45 * sin(UV.x * 6.28318 * 11.0 + up * 4.0);
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5);
	ALBEDO = color.rgb * fade * streak * (0.3 + f) * energy;
}
"""
## Cracked ground (blended): a voronoi web of dark cracks glowing at their hearts, along a strip (uv.x along it) or
## round a centre (polar).
const CRACK_SHADER := """
shader_type spatial;
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled;
uniform vec4 glow : source_color = vec4(1.0, 0.5, 0.2, 1.0);
uniform float aspect = 1.0;
uniform float cells = 6.0;
uniform int polar = 0;
uniform float hot = 0.0;
vec2 h2(vec2 p) { p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p) * 43758.5453); }
float edge(vec2 x) {
	vec2 n = floor(x); vec2 f = fract(x); vec2 mg = vec2(0.0); vec2 mr = vec2(0.0); float md = 8.0;
	for (int j = -1; j <= 1; j++) { for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j)); vec2 o = h2(n + g); vec2 r = g + o - f; float d = dot(r, r);
		if (d < md) { md = d; mr = r; mg = g; } } }
	md = 8.0;
	for (int j = -2; j <= 2; j++) { for (int i = -2; i <= 2; i++) {
		vec2 g = mg + vec2(float(i), float(j)); vec2 o = h2(n + g); vec2 r = g + o - f;
		if (dot(mr - r, mr - r) > 0.00001) { md = min(md, dot(0.5 * (mr + r), normalize(r - mr))); } } }
	return md;
}
void fragment() {
	if (polar == 1) {
		vec2 p = UV * 2.0 - 1.0;
		float d = length(p);
		float ang = atan(p.y, p.x);
		float m = (1.0 - smoothstep(0.55, 1.0, d));
		float e = edge(vec2(ang * 2.2, d * cells * 0.8));
		float spoke = smoothstep(0.0, 0.035, abs(fract(ang / 6.28318 * 9.0 + d * 0.25) - 0.5) - 0.465) * (1.0 - smoothstep(0.15, 1.0, d));
		float c = max((1.0 - smoothstep(0.0, 0.05, e)) * m, spoke);
		ALBEDO = mix(vec3(0.05, 0.04, 0.035), glow.rgb, smoothstep(0.5, 1.0, c) * 0.8);
		ALPHA = c * 0.9;
	} else {
		float across = abs(UV.y * 2.0 - 1.0);
		float m = (1.0 - smoothstep(0.3, 1.0, across)) * smoothstep(0.0, 0.05, UV.x) * (1.0 - smoothstep(0.85, 1.0, UV.x));
		float e = edge(vec2(UV.x * cells * aspect, UV.y * cells));
		float main = 1.0 - smoothstep(0.0, 0.06, abs(UV.y - 0.5 - 0.06 * sin(UV.x * 31.0) - 0.03 * sin(UV.x * 87.0)));
		float c = max((1.0 - smoothstep(0.0, 0.06, e)) * m, main * m);
		ALBEDO = mix(vec3(0.04, 0.035, 0.03), glow.rgb * (1.0 + hot), smoothstep(0.4, 1.0, main) * (0.55 + hot * 0.45));
		ALPHA = c * 0.92;
	}
}
"""
## A panel of light (additive): its edges and a faint lattice.
const PANEL_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, fog_disabled, depth_draw_never, cull_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.0;
void fragment() {
	vec2 e = min(UV, 1.0 - UV);
	float edge = exp(-min(e.x * 2.5, e.y) * 30.0);
	vec2 q = UV * vec2(10.0, 6.0);
	q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
	vec2 g = abs(fract(q) - 0.5);
	float lattice = smoothstep(0.44, 0.5, max(g.x, g.y));
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.5);
	ALBEDO = color.rgb * (0.12 + edge * 1.2 + lattice * 0.4 + f * 0.3) * energy;
}
"""
const MASK_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
uniform vec4 color : source_color = vec4(1.0);
void fragment() { ALBEDO = color.rgb; }
"""

var out_dir := ""
var only := PackedStringArray()
var _written := PackedStringArray()
var _p: GiantPlayer
var _cam: Camera3D
var _skel: Skeleton3D
var _club: Node3D
var _soldiers: Array[Node3D] = []
var _home := Vector3.ZERO
var _fx_root: Node3D
var _shaders := {}
var _rng := RandomNumberGenerator.new()
var _hist: Array = []   ## {"head", "hand"} each frame of the move: the club's path (the sweeps' trails)
var _origin := Vector3.ZERO
var _fwd := Vector3.FORWARD
var _side := Vector3.RIGHT
var _h := 1.0
var _family := "passive"
var _sky: ProceduralSkyMaterial
var _env: Environment
var _sun: DirectionalLight3D
var _ground_mat: StandardMaterial3D
var _mask_env: Environment
var _overlays: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--u1-out="):
			out_dir = arg.substr(9)
		elif arg.begins_with("--u1-shots="):
			only = arg.substr(11).split(",", false)
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("user://u1_pictures")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	_p = get_tree().get_first_node_in_group("player") as GiantPlayer
	await _frames(90)
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	if only.has("titans"):
		await _titans()
		print(PREFIX + JSON.stringify({"shots": Array(_written)}))
		get_tree().quit(0)
		return
	Settings.set_value("damage_numbers", false, false)
	for n in get_tree().get_nodes_in_group(TelegraphVisuals.GROUP):   # (the ground decals that warn of a blow)
		(n as Node3D).visible = false
	_p.router.use_injection = true
	_p.camera_rig.yaw = 0.0
	_build_stage()
	_home = STAGE_AT
	_p.global_position = _home
	await _frames(20)
	_cam = Camera3D.new()
	_p.get_parent().add_child(_cam)
	_cam.make_current()
	_skel = _p.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_club = _p.get_node_or_null("Visual/Body/WeaponSocket/Weapon/Head") as Node3D
	var names: Array = SHOTS.keys()
	names.sort_custom(func(a: String, b: String) -> bool:
		return _stage_of(a) < _stage_of(b) or (_stage_of(a) == _stage_of(b) and a < b))
	for name: String in names:
		if not only.is_empty() and not only.has(name):
			continue
		await _shot(name, SHOTS[name])
	print(PREFIX + JSON.stringify({"shots": Array(_written)}))
	get_tree().quit(0)


func _act_of(name: String) -> String:
	return str((SHOTS[name] as Dictionary).get("do", "ability." + name))


func _stage_of(name: String) -> int:
	var spec: Dictionary = SHOTS[name]
	if spec.has("stage"):
		return int(spec.stage)
	var def := GameData.get_action(_act_of(name)) if _act_of(name).begins_with("ability.") else null
	return maxi(1, def.unlock_stage) if def != null else 1


# --------------------------------------------------------------------------- the stage and its tone

func _build_stage() -> void:
	var root := Node3D.new()
	root.name = "U1PictureStage"
	_p.get_parent().add_child(root)
	root.global_position = STAGE_AT
	for n in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		(n as Node3D).visible = false
	_env = Environment.new()
	var sky := Sky.new()
	_sky = ProceduralSkyMaterial.new()
	sky.sky_material = _sky
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.75
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.fog_enabled = true
	_env.fog_density = 0.004
	_env.glow_enabled = true
	_env.glow_intensity = 0.6
	_env.glow_bloom = 0.05
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		(n as WorldEnvironment).environment = _env
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-38, -35, 0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 600.0
	root.add_child(_sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	ground.mesh = plane
	_ground_mat = StandardMaterial3D.new()
	var noise := NoiseTexture2D.new()
	noise.width = 512
	noise.height = 512
	noise.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	fn.fractal_octaves = 5
	noise.noise = fn
	var grad := Gradient.new()
	grad.set_color(0, Color(0.16, 0.16, 0.13))
	grad.set_color(1, Color(0.36, 0.34, 0.28))
	noise.color_ramp = grad
	_ground_mat.albedo_texture = noise
	_ground_mat.uv1_scale = Vector3(150, 150, 1)
	_ground_mat.roughness = 1.0
	ground.material_override = _ground_mat
	root.add_child(ground)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3000, 2, 3000)
	shape.shape = box
	shape.position = Vector3(0, -1.0, 0)
	body.add_child(shape)
	root.add_child(body)
	_mask_env = Environment.new()
	_mask_env.background_mode = Environment.BG_COLOR
	_mask_env.background_color = Color.BLACK
	_mask_env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	_mask_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR


func _tone(family: String) -> void:
	var t: Dictionary = FAMILIES[family]
	_sky.sky_top_color = t.top
	_sky.sky_horizon_color = t.horizon
	_sky.ground_horizon_color = (t.horizon as Color).darkened(0.35)
	_sky.ground_bottom_color = (t.top as Color).darkened(0.2)
	_env.fog_light_color = t.fog
	_sun.light_color = t.sun
	_sun.light_energy = float(t.sun_e)
	_ground_mat.albedo_color = t.ground


# --------------------------------------------------------------------------- one shot

func _reset_giant(stage: int) -> void:
	get_tree().paused = false
	_p.router.set_injected_move(Vector2.ZERO)
	_p.router.set_injected_hold(&"block", false)
	_p.router.set_injected_hold(&"sprint", false)
	for i in 300:   # (the last move done, his feet down: growing is refused while he is busy)
		var c := _p.controller
		if c.action == null and c.state == CombatController.State.LOCOMOTION and _p.is_on_floor() and c.holding_id == "":
			break
		await get_tree().process_frame
	for attempt in 6:
		if _p.growth == null or _p.growth.stage() == stage:
			break
		_p.growth.debug_set_stage(stage)
		await _frames(30)
	if _p.growth != null and _p.growth.stage() != stage:
		print("%sWARN stage %d not reached (%d)" % [PREFIX, stage, _p.growth.stage()])
	_p.global_position = _home
	_p.velocity = Vector3.ZERO
	_p.rotation.y = 0.0
	var pools := _p.entity.combatant.pools
	pools.health = pools.health_max
	pools.stamina = pools.stamina_max
	pools.essence = pools.essence_max
	pools.fury = pools.fury_max
	pools.mark_combat()   # (else his fury ebbs below the surge's cost before it is asked for)
	_p.controller.cooldowns.clear()
	_p.router.set_injected_move(Vector2.ZERO)
	_p.router.set_injected_hold(&"block", false)
	_p.router.set_injected_hold(&"sprint", false)
	_overlays.clear()
	_overlay([])
	for s in _soldiers:
		if is_instance_valid(s):
			s.queue_free()
	_soldiers.clear()
	if _fx_root != null and is_instance_valid(_fx_root):
		_fx_root.queue_free()
	_fx_root = Node3D.new()
	_fx_root.name = "U1PictureFx"
	_p.get_parent().add_child(_fx_root)
	await _frames(12)


func _frame_basis() -> void:
	_origin = Vector3(_p.global_position.x, _home.y, _p.global_position.z)
	_fwd = -_p.global_transform.basis.z
	_fwd.y = 0.0
	_fwd = _fwd.normalized()
	_side = _fwd.cross(Vector3.UP).normalized()


func _place_foes(layout: String) -> void:
	var spots: Array = []
	match layout:
		"front":
			spots = [[0.6, 0.3], [0.85, -0.35], [1.1, 0.1]]
		"close":
			spots = [[0.32, 0.22], [0.36, -0.25], [0.55, 0.05]]
		"ring":
			for i in 7:
				var a := TAU * float(i) / 7.0 + 0.3
				spots.append([cos(a) * 0.85, sin(a) * 0.85])
		"rank":
			for i in 7:
				spots.append([0.75, -0.75 + 0.25 * float(i)])
		"line":
			for i in 6:
				spots.append([0.8 + 0.35 * float(i), 0.05 * sin(float(i) * 2.0)])
		"far":
			spots = [[1.5, 0.25], [1.75, -0.2], [1.95, 0.3], [1.65, 0.0], [2.05, -0.1]]
		"flee":
			spots = [[1.0, 0.3], [1.3, -0.25], [1.55, 0.1], [1.2, 0.0], [1.8, -0.1]]
	for k in spots.size():
		var s := (load(SOLDIER) as PackedScene).instantiate() as Node3D
		s.set("entity_id", "u1.picture_soldier_%d" % k)
		s.set("ai_enabled", false)
		_p.get_parent().add_child(s)
		s.global_position = _origin + _fwd * _h * float(spots[k][0]) + _side * _h * float(spots[k][1])
		if layout == "flee":   # (their backs to him, running)
			s.look_at(s.global_position + (s.global_position - _origin).normalized(), Vector3.UP)
		else:
			s.look_at(Vector3(_origin.x, s.global_position.y, _origin.z), Vector3.UP)
		_soldiers.append(s)


func _shot(name: String, spec: Dictionary) -> void:
	var stage := _stage_of(name)
	_family = str(spec.get("family", "passive"))
	_tone(_family)
	await _reset_giant(stage)
	_rng.seed = hash(name)
	_h = _p.entity.combatant.height_m
	_frame_basis()
	var act := _act_of(name)
	if act.begins_with("ability."):
		if not _p.known_abilities.has(act):
			_p.progression.learn_ability(act, "u1_pictures")
		if str(_p.controller.loadout.get("ultimate", "")) != act:   # (the ultimate has its own key)
			_p.set_loadout_slot("slot_1", act)
	_place_foes(str(spec.get("foes", "front")))
	var def := GameData.get_action(act) if act.begins_with("ability.") else null
	if def != null and def.hit_shape == "grab" and not _soldiers.is_empty():
		await _frames(4)
		var ent: Variant = _soldiers[0].get("entity")
		if ent != null:
			ent.call("stagger", 4.0, "u1_pictures")   # (a grab takes a staggered foe)
	_place_camera(spec)
	await _frames(10)
	var edges: Array = []
	match act:
		"light":
			edges = [[0, &"light"], [16, &"light"], [32, &"light"], [48, &"light"]]
		"heavy":
			edges = [[0, &"heavy"]]
		"block":
			_p.router.set_injected_hold(&"block", true)
			edges = [[0, &"block_press"]]
		"sprint":
			_p.router.set_injected_hold(&"sprint", true)
			_p.router.set_injected_move(Vector2(0.0, -1.0))
		"idle":
			pass
		_:
			edges = [[0, &"ultimate" if str(_p.controller.loadout.get("ultimate", "")) == act else &"slot_1"]]
	var at: Array = spec.get("at", ["active", 0.3])
	_hist.clear()
	var last_action: Object = null
	var count := 0
	var caught := false
	var seen := PackedStringArray()
	for f in MAX_FRAMES:
		for e: Array in edges:
			if int(e[0]) == f:
				_p.router.inject_edge(e[1])
		await get_tree().process_frame
		var a := _p.controller.action
		if a != null and a != last_action:
			count += 1
		last_action = a
		if a != null and seen.size() < 12:
			var tag := "%s:%d" % [str(a.get("id")), int(_p.controller.phase())]
			if not seen.has(tag):
				seen.append(tag)
		_hist.append({"head": _club.global_position if _club != null else _bone("hand_r"), "hand": _bone("hand_r")})
		if _due(at, f, a, count):
			caught = true
			break
	if not caught:
		print("%sWARN %s: its moment never came - shot at the end (seen %s; ultimate %s, slot %s)" % [PREFIX, name, seen,
			_p.controller.preview_reason(&"ultimate"), _p.controller.preview_reason(&"slot", {"slot": 1})])
	get_tree().paused = true
	_p.router.set_injected_move(Vector2.ZERO)
	var hits := get_tree().root.find_child("HitFeedback", true, false)
	if hits != null:   # (its swing's fan on the ground: a readability mark, not the move)
		for n in hits.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).visible = false
	_place_camera(spec)
	for fx: Array in spec.get("fx", []):
		_fx(str(fx[0]), fx[1] if fx.size() > 1 else {})
	await _save(name, spec)
	get_tree().paused = false
	_p.router.set_injected_hold(&"block", false)
	_p.router.set_injected_hold(&"sprint", false)
	print("%sSHOT %s stage=%d family=%s" % [PREFIX, name, _p.growth.stage() if _p.growth != null else -1, _family])


func _due(at: Array, f: int, a: Object, count: int) -> bool:
	var what := str(at[0])
	if what == "frame":
		return f >= int(at[1])
	if a == null:
		return false
	if at.size() > 2 and count < int(at[2]):
		return false
	var want := ActionDef.Phase.ACTIVE
	match what:
		"windup":
			want = ActionDef.Phase.WINDUP
		"recovery":
			want = ActionDef.Phase.RECOVERY
	var phase := int(_p.controller.phase())
	return phase > int(want) or (phase == int(want) and float(_p.controller.phase_fraction()) >= float(at[1]))


func _place_camera(spec: Dictionary) -> void:
	var c: Array = spec.get("cam", [35, 8, 2.2])
	_frame_basis()
	var focus := _anchor(spec.get("focus", [0.15, 0.5, 0.0]))
	var dir := _fwd.rotated(Vector3.UP, -deg_to_rad(float(c[0])))
	var pitch := deg_to_rad(float(c[1]))
	var pos := focus + (dir * cos(pitch) + Vector3.UP * sin(pitch)) * float(c[2]) * _h
	pos.y = maxf(pos.y, _home.y + 0.04 * _h)
	_cam.global_position = pos
	_cam.fov = float(c[3]) if c.size() > 3 else 40.0
	_cam.near = 0.02 * _h
	_cam.far = 60.0 * _h
	_cam.look_at(focus, Vector3.UP)
	if spec.get("close", false):
		return
	for i in 24:   # (back off until his whole figure - and the club - sits inside the frame, a margin round it)
		if _fits():
			return
		_cam.global_position = focus + (_cam.global_position - focus) * 1.08
		_cam.global_position.y = maxf(_cam.global_position.y, _home.y + 0.04 * _h)
		_cam.look_at(focus, Vector3.UP)


## Whether the giant's extremities (head, hands, feet, the club) project inside the frame, FIT_MARGIN from its edge.
func _fits() -> bool:
	var size := get_viewport().get_visible_rect().size
	var m := size * FIT_MARGIN
	var pts: Array[Vector3] = [_bone("head") + Vector3.UP * _h * 0.1, _bone("hand_r"), _bone("hand_l"),
		_bone("foot_l"), _bone("foot_r"), _origin]
	var socket := _p.get_node_or_null("Visual/Body/WeaponSocket")
	if socket != null:   # (the club's whole length: its meshes' boxes' corners)
		for n in socket.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if not mi.is_visible_in_tree():
				continue
			var box := mi.get_aabb()
			for k in 8:
				pts.append(mi.global_transform * box.get_endpoint(k))
	for p in pts:
		if _cam.is_position_behind(p):
			return false
		var q := _cam.unproject_position(p)
		if q.x < m.x or q.y < m.y or q.x > size.x - m.x or q.y > size.y - m.y:
			return false
	return true


# --------------------------------------------------------------------------- anchors

func _bone(bone: String) -> Vector3:
	var i := _skel.find_bone(bone)
	if i < 0:
		return _p.global_position + Vector3.UP * _h * 0.5
	return _skel.global_transform * _skel.get_bone_global_pose(i).origin


## A point: a bone's name, "club" (the club's head), "club_ground" (the ground under it), "feet", "chest", "mouth",
## "overhead" (above his raised hands), or [ahead, up, right] in his heights from his feet.
func _anchor(a: Variant) -> Vector3:
	if a is String:
		match str(a):
			"club":
				return _club.global_position if _club != null else _bone("hand_r")
			"club_ground":
				var c := _club.global_position if _club != null else _bone("hand_r")
				return Vector3(c.x, _home.y, c.z)
			"feet":
				return _origin
			"chest":
				return _bone("spine_03") + _fwd * _h * 0.06
			"mouth":
				return _bone("head") + _fwd * _h * 0.07 - Vector3.UP * _h * 0.01
			"overhead":
				return (_bone("hand_r") + _bone("hand_l")) * 0.5 + Vector3.UP * _h * 0.2
		return _bone(str(a))
	if a is Array:
		return _origin + _fwd * _h * float(a[0]) + Vector3.UP * _h * float(a[1]) + _side * _h * float(a[2])
	return _origin


func _flat(p: Vector3, lift := 0.004) -> Vector3:
	return Vector3(p.x, _home.y + lift * _h, p.z)


# --------------------------------------------------------------------------- building blocks

func _mat(code: String, params: Dictionary) -> ShaderMaterial:
	if not _shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		_shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


func _solid(color: Color, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9 if metal < 0.5 else 0.35
	m.metallic = metal
	return m


## A mesh among the shot's effects; `frame`: counted in the mask (the crop keeps it), `shadow`: it casts one.
func _mi(mesh: Mesh, mat: Material, xf: Transform3D, frame := true, shadow := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 1 | (FX_BIT if frame else 0)
	_fx_root.add_child(m)
	m.global_transform = xf
	return m


func _sprite(code: String, at: Vector3, size: float, params: Dictionary, frame := true, stretch := 1.0) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_mi(q, _mat(code, params), Transform3D(Basis.from_scale(Vector3(size, size * stretch, size)), at), frame)


## A strip through `pts` facing the camera, `width` wide (a float, or one a point).
func _ribbon(pts: PackedVector3Array, width: Variant, mat: Material, frame := true) -> void:
	if pts.size() < 2:
		return
	var cam := _cam.global_position
	var lo: Array = []
	var hi: Array = []
	var n := pts.size()
	for i in n:
		var t := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		var side := t.cross(cam - pts[i]).normalized()
		var w: float = float(width[i]) if width is Array else float(width)
		lo.append(pts[i] - side * w * 0.5)
		hi.append(pts[i] + side * w * 0.5)
	_strip_mesh(lo, hi, mat, frame)


## Two rows of points joined into a strip: u along them (0 first, 1 last), v from `lo` (0) to `hi` (1).
func _strip_mesh(lo: Array, hi: Array, mat: Material, frame := true) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := lo.size()
	for i in n - 1:
		var u0 := float(i) / float(n - 1)
		var u1 := float(i + 1) / float(n - 1)
		var quad := [[lo[i], Vector2(u0, 0)], [hi[i], Vector2(u0, 1)], [hi[i + 1], Vector2(u1, 1)], [lo[i + 1], Vector2(u1, 0)]]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_uv(quad[k][1])
			st.add_vertex(quad[k][0])
	st.generate_normals()
	_mi(st.commit(), mat, Transform3D.IDENTITY, frame)


func _rock(at: Vector3, size: float, kind := "rock") -> MeshInstance3D:
	var color := Color(0.34, 0.31, 0.28)
	var metal := 0.0
	var mesh: Mesh
	match kind:
		"wood":
			color = Color(0.42, 0.29, 0.18)
			var b := BoxMesh.new()
			b.size = Vector3(size * 2.6, size * 0.5, size * 0.5)
			mesh = b
		"metal":
			color = Color(0.6, 0.6, 0.62)
			metal = 0.8
			var b := BoxMesh.new()
			b.size = Vector3(size * 1.6, size * 0.25, size * 1.1)
			mesh = b
		_:
			var s := SphereMesh.new()
			s.radius = size
			s.height = size * 2.0
			s.radial_segments = 6
			s.rings = 4
			mesh = s
	color = color.lightened(_rng.randf_range(-0.12, 0.12))
	var basis := Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)) \
		* Basis.from_scale(Vector3(1.0, _rng.randf_range(0.65, 1.3), _rng.randf_range(0.6, 1.1)))
	return _mi(mesh, _solid(color, metal), Transform3D(basis, at), true, true)


func _jagged(a: Vector3, b: Vector3, depth: int, amp: float) -> PackedVector3Array:
	var pts := PackedVector3Array([a, b])
	for d in depth:
		var out := PackedVector3Array()
		for i in pts.size() - 1:
			var p0 := pts[i]
			var p1 := pts[i + 1]
			out.append(p0)
			var off := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * amp * p0.distance_to(p1)
			out.append((p0 + p1) * 0.5 + off)
		out.append(pts[pts.size() - 1])
		pts = out
	return pts


func _bolt(a: Vector3, b: Vector3, w: float, color: Color, frame := true, branches := 2) -> void:
	var pts := _jagged(a, b, 5, 0.22)
	_ribbon(pts, w * 5.0, _mat(RIBBON_SHADER, {"color": color, "energy": 0.35, "tail": 0.0}), frame)
	_ribbon(pts, w, _mat(RIBBON_SHADER, {"color": Color(1, 1, 1).lerp(color, 0.3), "energy": 2.2, "tail": 0.0}), frame)
	for k in branches:
		var i := _rng.randi_range(pts.size() / 4, pts.size() * 3 / 4)
		var dir := (b - a).normalized()
		var off := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 0.2), _rng.randf_range(-1, 1)).normalized()
		var end := pts[i] + (dir * 0.4 + off * 0.6).normalized() * a.distance_to(b) * _rng.randf_range(0.15, 0.3)
		_ribbon(_jagged(pts[i], end, 3, 0.25), w * 0.45, _mat(RIBBON_SHADER, {"color": Color(1, 1, 1).lerp(color, 0.4), "energy": 1.5, "tail": 0.0}), frame)


func _random_in(center: Vector3, r: float, inner := 0.0) -> Vector3:
	var a := _rng.randf() * TAU
	return center + Vector3(cos(a), 0, sin(a)) * lerpf(inner, 1.0, sqrt(_rng.randf())) * r


## A unit plane (PlaneMesh: in x and z) stretched over the ground's square round `center`, `half` from it to a side.
func _ground_xf(center: Vector3, half: float, lift := 0.004) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(half * 2.0, 1.0, half * 2.0)), _flat(center, lift))


func _plane() -> PlaneMesh:
	var p := PlaneMesh.new()
	p.size = Vector2(1, 1)
	return p


## Puts `list` (materials, chained) over every mesh of the giant; [] takes them off.
func _overlay(list: Array) -> void:
	var mat: Material = null
	for i in range(list.size() - 1, -1, -1):
		var m: Material = list[i]
		m.next_pass = mat
		mat = m
	for g in _giant_meshes(false):
		g.material_overlay = mat


func _giant_meshes(only_visible := true) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	var body := _p.get_node_or_null("Visual/Body")
	if body == null:
		return out
	for n in body.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g.name == "ShadowProxy" or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		if only_visible and not g.is_visible_in_tree():
			continue
		out.append(g)
	return out


# --------------------------------------------------------------------------- the effects

func _fx(kind: String, a: Dictionary) -> void:
	var color: Color = a.get("color", WARM)
	var e := float(a.get("e", 1.0))
	var dust: Color = FAMILIES[_family].dust
	match kind:
		"ring":
			var r := float(a.r) * _h
			_mi(_plane(), _mat(RING_SHADER, {"color": color, "energy": e, "width": float(a.get("w", 0.08)),
				"seed": _rng.randf() * 10.0, "fill": 0.05}), _ground_xf(_anchor(a.get("at", "feet")), r / 0.85, 0.006), false)
		"dust":
			for i in int(a.get("n", 12)):
				var p: Vector3
				var size := float(a.get("size", 0.15)) * _h * _rng.randf_range(0.6, 1.4)
				if a.has("line"):
					var l: Array = a.line
					p = _origin + _fwd * _h * _rng.randf_range(float(l[0]), float(l[1])) + _side * _h * _rng.randf_range(-0.3, 0.3)
				elif a.has("behind"):
					var back := _rng.randf_range(0.1, float(a.behind))
					p = _origin - _fwd * _h * back + _side * _h * _rng.randf_range(-0.15, 0.15) * (1.0 + back)
					size *= 0.6 + back * 0.5
				else:
					p = _random_in(_anchor(a.get("at", "feet")), float(a.get("r", 0.5)) * _h, float(a.get("inner", 0.0)))
				p = _flat(p) + Vector3.UP * (_rng.randf() * float(a.get("top", 0.15)) * _h + size * 0.3)
				var alpha := dust.a * _rng.randf_range(0.5, 1.0) * (1.3 if a.get("thick", false) else 1.0)
				_sprite(DUST_SHADER, p, size, {"color": Color(dust.r, dust.g, dust.b, minf(alpha, 0.9)),
					"seed": _rng.randf() * 50.0}, i % 3 == 0)
		"debris":
			var at := _anchor(a.get("at", "feet"))
			for i in int(a.get("n", 10)):
				var p: Vector3
				if a.get("air", false):
					p = at + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized() * _rng.randf() * float(a.r) * _h
					p.y += float(a.get("top", 0.0)) * _h * _rng.randf()
					p.y = maxf(p.y, _home.y + 0.02 * _h)
				else:
					p = _random_in(_flat(at), float(a.r) * _h, float(a.get("inner", 0.2)))
					p.y += _rng.randf_range(0.04, float(a.get("top", 0.4))) * _h
				var size := float(a.get("size", 0.04)) * _h * _rng.randf_range(0.5, 1.3)
				_rock(p, size, str(a.get("kind", "rock")))
				if a.get("streak", false):
					var out := (p - _flat(at)).normalized()
					_ribbon(PackedVector3Array([p - out * size * 6.0 - Vector3.UP * size * 2.0, p]), size * 1.4,
						_mat(RIBBON_SHADER, {"color": dust, "energy": 0.5, "tail": 1.0}), false)
		"smear":
			# a crescent round his middle: the club's sweep, `arc` degrees long, up to where the club is now (or, with
			# "blows", each blow of a combo: [head angle, height, reach, arc, direction] in degrees and heights)
			var blows: Array = a.get("blows", [])
			if blows.is_empty():
				var rel := _anchor("club") - _origin
				var dirn := float(a.get("dir", 0.0))
				var th := atan2(rel.dot(_side), rel.dot(_fwd))
				if dirn == 0.0 and _hist.size() > 4:
					var old: Vector3 = (_hist[_hist.size() - 5] as Dictionary).head - _origin
					dirn = signf(wrapf(th - atan2(old.dot(_side), old.dot(_fwd)), -PI, PI))
				blows = [[rad_to_deg(th), rel.y / _h, Vector2(rel.dot(_fwd), rel.dot(_side)).length() / _h * float(a.get("reach", 1.0)),
					float(a.get("arc", 110)), dirn if dirn != 0.0 else 1.0]]
			for k in blows.size():
				var bl: Array = blows[k]
				var lo: Array = []
				var hi: Array = []
				var th := deg_to_rad(float(bl[0]))
				var r := float(bl[2]) * _h
				for i in 28:
					var t := float(i) / 27.0
					var ang := th - float(bl[4]) * deg_to_rad(float(bl[3])) * (1.0 - t)
					var d := _fwd * cos(ang) + _side * sin(ang)
					var up := Vector3.UP * (float(bl[1]) + float(a.get("rise", 0.0)) * (1.0 - t)) * _h
					lo.append(_origin + d * r * 0.45 + up)
					hi.append(_origin + d * r * 1.06 + up)
				_strip_mesh(lo, hi, _mat(RIBBON_SHADER, {"color": color, "energy": e * (1.0 - 0.25 * float(blows.size() - 1 - k)),
					"tail": 1.4, "across": 1}))
		"sparks":
			var at := _anchor(a.get("at", "club"))
			_sprite(SPRITE_ADD_SHADER, at, 0.12 * _h, {"color": color, "energy": 1.4, "core": 1.0})
			for i in int(a.get("n", 6)):
				var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 1), _rng.randf_range(-1, 1)).normalized()
				var l := float(a.get("len", 0.12)) * _h * _rng.randf_range(0.5, 1.2)
				_ribbon(PackedVector3Array([at + d * l * 0.2, at + d * l]), 0.008 * _h,
					_mat(RIBBON_SHADER, {"color": Color(1, 0.95, 0.8).lerp(color, 0.4), "energy": 2.0, "tail": 0.6}))
		"flash":
			_sprite(SPRITE_ADD_SHADER, _anchor(a.get("at", "chest")), float(a.get("size", 0.3)) * _h, {"color": color, "energy": e, "core": 0.6})
		"burst":
			var at := _flat(_anchor(a.get("at", "feet")))
			var r := float(a.get("r", 0.4))
			_sprite(SPRITE_ADD_SHADER, at + Vector3.UP * r * 0.2 * _h, r * 1.3 * _h, {"color": color, "energy": 1.3, "core": 0.8})
			_mi(_plane(), _mat(RING_SHADER, {"color": color, "energy": 1.5, "width": 0.07, "seed": 1.0, "fill": 0.05}), _ground_xf(at, r * _h / 0.85, 0.006), false)
			for i in 14:
				_rock(_random_in(at, r * _h * 0.9, 0.2) + Vector3.UP * _rng.randf_range(0.05, r * 1.1) * _h, r * 0.07 * _h * _rng.randf_range(0.5, 1.3))
			for i in 12:
				var s := r * 0.45 * _h * _rng.randf_range(0.6, 1.3)
				_sprite(DUST_SHADER, _flat(_random_in(at, r * _h, 0.3)) + Vector3.UP * s * 0.35, s, {"color": dust, "seed": _rng.randf() * 50.0}, false)
		"pit":
			_mi(_plane(), _mat(CRACK_SHADER, {"polar": 1, "cells": 4.0, "glow": Color(0.3, 0.25, 0.2)}), _ground_xf(_anchor(a.at), float(a.r) * _h), false)
		"cracks":
			var glow: Color = a.get("glow", FIRE)
			if a.get("polar", false):
				_mi(_plane(), _mat(CRACK_SHADER, {"polar": 1, "cells": 6.0, "glow": glow}), _ground_xf(_anchor(a.get("at", "feet")), float(a.r) * _h), false)
			else:
				var start := _flat(_anchor(a.get("at", [0.2, 0.0, 0.0])))
				var l := float(a.len) * _h
				var w := float(a.get("w", 0.5)) * _h
				# (the plane's x - its uv.x - along him, its z - its uv.y - across)
				_mi(_plane(), _mat(CRACK_SHADER, {"polar": 0, "cells": 5.0, "aspect": l / w, "glow": glow,
					"hot": 1.0 if a.get("hot", false) else 0.0}), Transform3D(Basis(_fwd * l, Vector3.UP, _side * w), start + _fwd * l * 0.5), false)
		"slabs":
			var start := _anchor(a.at)
			for i in int(a.get("n", 10)):
				var p := _flat(start) + _fwd * _rng.randf_range(0.05, 1.0) * float(a.len) * _h + _side * _rng.randf_range(-0.12, 0.12) * _h
				var b := BoxMesh.new()
				b.size = Vector3(_rng.randf_range(0.08, 0.16), 0.03, _rng.randf_range(0.08, 0.18)) * _h
				var tilt := Basis(_fwd, _rng.randf_range(0.25, 0.7) * (1.0 if _rng.randf() > 0.5 else -1.0)) * Basis(Vector3.UP, _rng.randf() * TAU)
				_mi(b, _solid(Color(0.3, 0.28, 0.25).lightened(_rng.randf_range(-0.1, 0.1))), Transform3D(tilt, p + Vector3.UP * 0.02 * _h), true, true)
		"spikes":
			var n := int(a.get("n", 10))
			for i in n:
				var p: Vector3
				var out: Vector3
				if a.has("line"):
					var l: Array = a.line
					p = _origin + _fwd * _h * _rng.randf_range(float(l[0]), float(l[1])) + _side * _h * _rng.randf_range(-0.2, 0.2)
					out = (_side * _rng.randf_range(-1, 1) + _fwd * _rng.randf_range(-0.3, 0.6)).normalized()
				else:
					var ang := TAU * float(i) / float(n) + _rng.randf_range(-0.15, 0.15)
					out = (_fwd * cos(ang) + _side * sin(ang)).normalized()
					p = _origin + out * float(a.r) * _h * _rng.randf_range(0.85, 1.15)
				var len := float(a.get("len", 0.3)) * _h * _rng.randf_range(0.6, 1.2)
				var c := CylinderMesh.new()
				c.top_radius = 0.0
				c.bottom_radius = len * 0.22
				c.height = len
				c.radial_segments = 5
				c.rings = 1
				var up := (Vector3.UP + out * _rng.randf_range(0.25, 0.6)).normalized()
				var x := up.cross(out).normalized()
				_mi(c, _solid(Color(0.32, 0.3, 0.27).lightened(_rng.randf_range(-0.1, 0.1))),
					Transform3D(Basis(x, up, x.cross(up)), _flat(p) + up * len * 0.4), true, true)
		"topple":
			for s in _soldiers:
				if is_instance_valid(s):
					var out := s.global_position - _origin
					out.y = 0.0
					var ax := out.normalized().cross(Vector3.UP).normalized()
					s.global_transform = Transform3D(Basis(ax, -deg_to_rad(_rng.randf_range(55, 85))) * s.global_transform.basis,
						s.global_position + Vector3.UP * 0.05 * _h)
		"fling":
			var k := int(a.k)
			if k < _soldiers.size() and is_instance_valid(_soldiers[k]):
				var t: Array = a.get("tilt", [0, 0, 0])
				_soldiers[k].global_position = _anchor(a.at)
				_soldiers[k].rotation_degrees = Vector3(float(t[0]), _rng.randf() * 360.0, float(t[2]))
		"rank_flung":
			for s in _soldiers:
				if is_instance_valid(s):
					var out := s.global_position - _origin
					out.y = 0.0
					s.global_position += out.normalized() * _h * _rng.randf_range(0.1, 0.35) + Vector3.UP * _h * _rng.randf_range(0.05, 0.3)
					s.rotation_degrees = Vector3(_rng.randf_range(-80, 80), _rng.randf() * 360.0, _rng.randf_range(-80, 80))
		"held":
			var k := int(a.get("k", 0))
			if k < _soldiers.size() and is_instance_valid(_soldiers[k]):
				var t: Array = a.get("tilt", [0, 0, 60])
				_soldiers[k].global_position = _bone(str(a.get("hand", "hand_l"))) - Vector3.UP * 0.12 * _h + _fwd * 0.02 * _h
				_soldiers[k].rotation_degrees = Vector3(float(t[0]), 30.0, float(t[2]))
		"squeeze":
			var at := _anchor(a.get("at", "hand_r"))
			for i in 7:
				var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
				_ribbon(PackedVector3Array([at + d * 0.08 * _h, at + d * 0.16 * _h]), 0.01 * _h, _mat(RIBBON_SHADER, {"color": color, "energy": 1.2, "tail": 0.4}))
		"thrown":
			var k := int(a.get("k", 0))
			if k < _soldiers.size() and is_instance_valid(_soldiers[k]):
				var to := _anchor(a.at)
				var from := _anchor(a.get("from", "hand_r"))
				_soldiers[k].global_position = to - Vector3.UP * 0.25 * _h
				_soldiers[k].rotation_degrees = Vector3(70, 20, 35)
				var pts := PackedVector3Array()
				for i in 9:
					var t := float(i) / 8.0
					pts.append(from.lerp(to, t) + Vector3.UP * sin(t * PI) * 0.12 * _h)
				_ribbon(pts, 0.16 * _h, _mat(RIBBON_SHADER, {"color": PALE, "energy": 0.6, "tail": 1.4}))
				for i in 5:
					var o := Vector3(0, _rng.randf_range(-0.08, 0.08), 0) * _h
					_ribbon(PackedVector3Array([to + o - (to - from).normalized() * _h * _rng.randf_range(0.3, 0.6), to + o]), 0.01 * _h,
						_mat(RIBBON_SHADER, {"color": PALE, "energy": 0.9, "tail": 1.2}))
		"boulder":
			var at := _anchor(a.at)
			var size := float(a.size) * _h
			_rock(at, size)
			if a.has("from"):
				var from := _anchor(a.from)
				var pts := PackedVector3Array()
				for i in 10:
					var t := float(i) / 9.0
					pts.append(from.lerp(at, t) + Vector3.UP * sin(t * PI) * 0.1 * _h)
				_ribbon(pts, size * 1.5, _mat(RIBBON_SHADER, {"color": dust, "energy": 0.55, "tail": 1.3}))
				var back := (at - from).normalized()
				for i in 6:
					var off := Vector3(0, _rng.randf_range(-0.6, 0.6), 0) * size + _side * _rng.randf_range(-0.5, 0.5) * size
					_ribbon(PackedVector3Array([at + off - back * size * _rng.randf_range(3, 6), at + off - back * size]),
						size * 0.08, _mat(RIBBON_SHADER, {"color": PALE, "energy": 1.0, "tail": 1.0}))
			for i in int(a.get("pebbles", 5)):
				_rock(at + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 0.3), _rng.randf_range(-1, 1)) * size * 1.6, size * _rng.randf_range(0.08, 0.2))
		"arc_streak":
			var from := _anchor(a.from)
			var to := _anchor(a.to)
			var pts := PackedVector3Array()
			for i in 16:
				var t := float(i) / 15.0
				pts.append(from.lerp(to, t) + Vector3.UP * sin(t * PI) * float(a.get("lift", 0.4)) * _h)
			_ribbon(pts, float(a.get("w", 0.05)) * _h, _mat(RIBBON_SHADER, {"color": color, "energy": 0.8, "tail": 1.2}))
		"speedlines":
			for i in int(a.get("n", 12)):
				var p := _origin + Vector3.UP * _h * _rng.randf_range(0.08, 0.95) + _side * _h * _rng.randf_range(-0.4, 0.4) - _fwd * _h * _rng.randf_range(0.05, 0.3)
				var l := float(a.get("len", 0.8)) * _h * _rng.randf_range(0.5, 1.2)
				_ribbon(PackedVector3Array([p - _fwd * l, p]), 0.012 * _h * _rng.randf_range(0.6, 1.4),
					_mat(RIBBON_SHADER, {"color": color, "energy": 0.9, "tail": 1.0}), false)
		"cone":
			var apex := _anchor(a.get("at", "mouth"))
			var dir := (_fwd + Vector3.DOWN * float(a.get("down", 0.12))).normalized()
			var l := float(a.len) * _h
			var c := CylinderMesh.new()
			c.top_radius = 0.02 * _h
			c.bottom_radius = l * tan(deg_to_rad(float(a.angle)))
			c.height = l
			c.cap_top = false
			c.cap_bottom = false
			c.radial_segments = 32
			c.rings = 8
			var y := -dir
			var x := y.cross(Vector3.UP).normalized()
			_mi(c, _mat(CONE_SHADER, {"color": color, "energy": e, "height": l}), Transform3D(Basis(x, y, x.cross(y)), apex + dir * l * 0.5))
		"waves":
			var at := _anchor(a.get("at", "mouth"))
			for i in int(a.get("n", 4)):
				var r := (float(a.get("r0", 0.05)) + float(a.get("step", 0.08)) * float(i)) * _h
				_mi(_plane(), _mat(RING_SHADER, {"color": color, "energy": e * (1.0 - 0.13 * float(i)), "width": 0.06, "fill": 0.04,
					"seed": float(i)}), Transform3D(Basis(_side * r * 2.4, _fwd, Vector3.UP * r * 2.4), at + _fwd * r * 0.9))
		"cower":
			for s in _soldiers:
				if is_instance_valid(s):
					var out := s.global_position - _origin
					out.y = 0.0
					var ax := out.normalized().cross(Vector3.UP).normalized()
					s.global_transform = Transform3D(Basis(ax, -deg_to_rad(_rng.randf_range(20, 40))) * s.global_transform.basis, s.global_position)
		"dome":
			var s := SphereMesh.new()
			s.radius = float(a.r) * _h
			s.height = float(a.r) * _h
			s.is_hemisphere = true
			s.radial_segments = 48
			s.rings = 24
			_mi(s, _mat(SHELL_SHADER, {"color": color, "energy": 1.0, "grid": 1.0 if a.get("grid", false) else 0.0}),
				Transform3D(Basis.from_scale(Vector3(1, 1.35, 1)), _origin))
		"orbit_rocks":
			for i in int(a.get("n", 6)):
				var ang := TAU * float(i) / float(a.n) + 0.4
				_rock(_origin + (_fwd * cos(ang) + _side * sin(ang)) * float(a.r) * _h + Vector3.UP * _h * _rng.randf_range(0.25, 0.85),
					0.05 * _h * _rng.randf_range(0.7, 1.3))
		"shield_wall":
			var r := float(a.r) * _h
			var hgt := float(a.h) * _h
			var arc := deg_to_rad(float(a.get("arc", 100)))
			var lo: Array = []
			var hi: Array = []
			for i in 25:
				var t := -arc * 0.5 + arc * float(i) / 24.0
				var p := _origin + (_fwd * cos(t) + _side * sin(t)) * r
				lo.append(p)
				hi.append(p + Vector3.UP * hgt)
			_strip_mesh(lo, hi, _mat(PANEL_SHADER, {"color": color, "energy": 1.0}))
		"arrows":
			var at := _anchor(a.get("at", "chest"))
			var small := bool(a.get("small", false))
			var len := (0.12 if small else 0.22) * _h
			for i in int(a.get("n", 6)):
				var p := at + (_fwd * _rng.randf_range(0.05, 0.25) + _side * _rng.randf_range(-0.25, 0.25) + Vector3.UP * _rng.randf_range(-0.25, 0.25)) * _h * (0.5 if small else 1.0)
				var c := CylinderMesh.new()
				c.top_radius = len * 0.025
				c.bottom_radius = len * 0.025
				c.height = len * _rng.randf_range(0.4, 0.6)   # (snapped)
				_mi(c, _solid(Color(0.5, 0.38, 0.24)), Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-1.4, 1.4), _rng.randf() * TAU, _rng.randf_range(-1.4, 1.4))), p), true, true)
				_sprite(SPRITE_ADD_SHADER, p - _fwd * 0.03 * _h, 0.05 * _h, {"color": WARM, "energy": 1.3, "core": 1.0})
		"column":
			var hgt := float(a.get("h", 1.2)) * _h
			var c := CylinderMesh.new()
			c.top_radius = float(a.r) * _h
			c.bottom_radius = float(a.r) * _h
			c.height = hgt
			c.cap_top = false
			c.cap_bottom = false
			c.radial_segments = 40
			c.rings = 8
			_mi(c, _mat(COLUMN_SHADER, {"color": color, "energy": e, "height": hgt}), Transform3D(Basis.IDENTITY, _origin + Vector3.UP * hgt * 0.5))
		"beam_down":
			var hgt := 3.0 * _h
			var c := CylinderMesh.new()
			c.top_radius = float(a.r) * _h * 0.8
			c.bottom_radius = float(a.r) * _h * 1.3
			c.height = hgt
			c.cap_top = false
			c.cap_bottom = false
			c.radial_segments = 40
			_mi(c, _mat(COLUMN_SHADER, {"color": color, "energy": 1.1, "height": hgt}), Transform3D(Basis.IDENTITY, _origin + Vector3.UP * hgt * 0.5), false)
			_mi(_plane(), _mat(RING_SHADER, {"color": color, "energy": 1.2, "width": 0.12, "fill": 0.3}), _ground_xf(_origin, float(a.r) * 1.4 * _h, 0.006), false)
		"motes", "embers":
			var at := _anchor(a.get("at", "feet"))
			for i in int(a.get("n", 30)):
				var p := _random_in(at, float(a.get("r", 0.4)) * _h)
				p.y = at.y + _rng.randf() * float(a.get("top", 1.0)) * _h
				var size := (0.018 if kind == "embers" else 0.025) * _h * _rng.randf_range(0.5, 1.4)
				_sprite(SPRITE_ADD_SHADER, p, size, {"color": color, "energy": 1.6, "core": 1.0}, i % 4 == 0, 3.0 if kind == "embers" else 2.0)
		"glow":
			_overlays.append(_mat(GLOW_SHADER, {"glow": color, "energy": e, "push": 0.006 * _h}))
			_overlay(_overlays)
		"stone":
			var m := _mat(STONE_SHADER, {"push": 0.004 * _h, "scale": 3.0 / _h, "scan": load("res://assets/scans/stone.png")})
			if a.get("legs", false):
				m.set_shader_parameter("max_y", _home.y + 0.5 * _h)
			_overlays.insert(0, m)
			_overlay(_overlays)
		"vines":
			for k in int(a.get("n", 5)):
				var pts := PackedVector3Array()
				var a0 := TAU * float(k) / float(a.n)
				for i in 30:
					var t := float(i) / 29.0
					var ang := a0 + t * 5.0
					var r := (0.2 + 0.15 * (1.0 - t)) * _h
					pts.append(_origin + (_fwd * cos(ang) + _side * sin(ang)) * r + Vector3.UP * t * float(a.get("top", 0.7)) * _h)
				_ribbon(pts, 0.025 * _h, _mat(RIBBON_SHADER, {"color": color, "energy": 1.2, "tail": 0.6}))
		"leaves":
			for i in int(a.get("n", 30)):
				var t := _rng.randf()
				var ang := t * 9.0 + _rng.randf_range(-0.4, 0.4)
				var r := float(a.get("r", 0.45)) * _h * _rng.randf_range(0.7, 1.15)
				var p := _origin + (_fwd * cos(ang) + _side * sin(ang)) * r + Vector3.UP * t * float(a.get("top", 1.0)) * _h
				var q := QuadMesh.new()
				q.size = Vector2(0.03, 0.06) * _h * _rng.randf_range(0.7, 1.3)
				var lm := _solid(Color(0.3, 0.62, 0.2).lightened(_rng.randf_range(-0.15, 0.2)))
				lm.cull_mode = BaseMaterial3D.CULL_DISABLED
				lm.emission_enabled = true
				lm.emission = Color(0.2, 0.55, 0.15)
				lm.emission_energy_multiplier = 0.6
				_mi(q, lm, Transform3D(Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)), p), i % 3 == 0)
			for i in 20:
				var p := _random_in(_origin, float(a.get("r", 0.45)) * _h)
				p.y = _home.y + _rng.randf() * float(a.get("top", 1.0)) * _h
				_sprite(SPRITE_ADD_SHADER, p, 0.02 * _h, {"color": GREEN, "energy": 1.4, "core": 1.0}, false, 2.0)
		"lightning":
			_bolt(_anchor(a.from), _anchor(a.to), float(a.get("w", 0.02)) * _h, color, bool(a.get("frame", true)))
			_sprite(SPRITE_ADD_SHADER, _anchor(a.to), float(a.get("w", 0.02)) * 12.0 * _h, {"color": color, "energy": 1.2, "core": 1.0}, false)
		"arcs":
			var from := _anchor(a.get("from", "head"))
			for s in _soldiers:
				if is_instance_valid(s):
					_bolt(from, s.global_position + Vector3.UP * 0.9, 0.012 * _h, color, true, 1)
					_sprite(SPRITE_ADD_SHADER, s.global_position + Vector3.UP * 0.9, 0.12 * _h, {"color": color, "energy": 1.4, "core": 1.0}, false)
		"orb":
			var at := _anchor(a.at)
			var size := float(a.size) * _h
			_sprite(SPRITE_ADD_SHADER, at, size * 2.4, {"color": color, "energy": 1.6, "core": 1.2})
			_sprite(SPRITE_ADD_SHADER, at, size, {"color": Color(1, 1, 1), "energy": 1.5, "core": 1.0})
			if a.has("from"):
				_ribbon(PackedVector3Array([_anchor(a.from), at]), size * 0.9, _mat(RIBBON_SHADER, {"color": color, "energy": 1.1, "tail": 1.6}))
		"beam":
			var from := _anchor(a.from)
			var to := _anchor(a.to)
			var pts := PackedVector3Array([from, from.lerp(to, 0.5), to])
			_ribbon(pts, float(a.w) * 4.0 * _h, _mat(RIBBON_SHADER, {"color": color, "energy": 0.4, "tail": 0.0}))
			_ribbon(pts, float(a.w) * _h, _mat(RIBBON_SHADER, {"color": Color(1, 1, 1).lerp(color, 0.3), "energy": 2.0, "tail": 0.0}))
			_sprite(SPRITE_ADD_SHADER, from, float(a.w) * 6.0 * _h, {"color": color, "energy": 1.5, "core": 1.0})
		"hits":
			for s in _soldiers:
				if is_instance_valid(s):
					_sprite(SPRITE_ADD_SHADER, s.global_position + Vector3.UP * 0.9, 0.18 * _h, {"color": color, "energy": 1.4, "core": 1.0}, false)
					s.rotation_degrees.x = _rng.randf_range(-35, -15)
		"glyphs":
			var at := _anchor(a.get("at", "head"))
			var n := int(a.get("n", 6))
			for i in n:
				var ang := TAU * float(i) / float(n)
				var p := at + (_side * cos(ang) + Vector3.UP * sin(ang) * 0.8 + _fwd * sin(ang * 2.0) * 0.3) * float(a.r) * _h
				_sprite(GLYPH_SHADER, p, float(a.get("size", 0.06)) * _h, {"color": color, "energy": 1.6, "seed": float(i) * 3.7 + 1.0})
		"dial":
			var center := _origin + Vector3.UP * 0.55 * _h - _fwd * 0.12 * _h
			var r := float(a.r) * _h
			var to_cam := (_cam.global_position - center).normalized()
			var x := Vector3.UP.cross(to_cam).normalized()
			_mi(_plane(), _mat(RING_SHADER, {"color": color, "energy": 1.3, "width": 0.045, "segs": 12.0, "fill": 0.05}),
				Transform3D(Basis(x * r * 2.2, to_cam, x.cross(to_cam) * r * 2.2), center))
			# (two hands, as a clock's)
			_ribbon(PackedVector3Array([center, center + Vector3.UP * r * 0.75]), 0.02 * _h, _mat(RIBBON_SHADER, {"color": color, "energy": 1.6, "tail": 0.0}))
			_ribbon(PackedVector3Array([center, center + (x * 0.7 + Vector3.UP * 0.3) * r * 0.55]), 0.02 * _h, _mat(RIBBON_SHADER, {"color": color, "energy": 1.6, "tail": 0.0}))
		"heart":
			var at := _anchor("chest")
			_sprite(SPRITE_ADD_SHADER, at, 0.5 * _h, {"color": color, "energy": 0.9, "core": 0.5})
			_sprite(SPRITE_ADD_SHADER, at, 0.16 * _h, {"color": Color(1.0, 0.85, 0.6), "energy": 1.8, "core": 1.0})
			var to_cam := (_cam.global_position - at).normalized()
			var x := Vector3.UP.cross(to_cam).normalized()
			for i in 10:
				var ang := TAU * float(i) / 10.0
				var d := x * cos(ang) + Vector3.UP * sin(ang)
				_ribbon(PackedVector3Array([at + d * 0.08 * _h, at + d * 0.24 * _h]), 0.012 * _h, _mat(RIBBON_SHADER, {"color": color, "energy": 1.4, "tail": 0.0}))
		"pool":
			_mi(_plane(), _mat(RING_SHADER, {"color": color, "energy": 1.4, "width": 0.1, "fill": 0.6}), _ground_xf(_origin, float(a.r) * _h / 0.85, 0.006), false)
		"wisps":
			for k in int(a.get("n", 6)):
				var pts := PackedVector3Array()
				var p0 := _origin + Vector3.UP * _h * _rng.randf_range(0.3, 0.9) + _side * _h * _rng.randf_range(-0.2, 0.2)
				for i in 12:
					var t := float(i) / 11.0
					pts.append(p0 - _fwd * t * 0.7 * _h + Vector3.UP * sin(t * 6.0 + float(k)) * 0.05 * _h)
				_ribbon(pts, 0.03 * _h, _mat(RIBBON_SHADER, {"color": color, "energy": 1.2, "tail": -1.2}), false)
		"fallen":
			var k := int(a.get("k", 0))
			if k < _soldiers.size() and is_instance_valid(_soldiers[k]):
				_soldiers[k].global_position = _anchor(a.at) + Vector3.UP * 0.15
				_soldiers[k].rotation_degrees = Vector3(-88, _rng.randf() * 360.0, 0)
		"feed":
			var from := _anchor(a.from)
			var to := _anchor("chest")
			for k in 5:
				var pts := PackedVector3Array()
				var off := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0, 1), _rng.randf_range(-1, 1)) * 0.2 * _h
				for i in 14:
					var t := float(i) / 13.0
					pts.append(from.lerp(to, t) + off * sin(t * PI) + Vector3.UP * sin(t * PI) * 0.15 * _h)
				_ribbon(pts, 0.025 * _h, _mat(RIBBON_SHADER, {"color": color, "energy": 1.3, "tail": 0.8}))
			_sprite(SPRITE_ADD_SHADER, to, 0.25 * _h, {"color": color, "energy": 1.0, "core": 0.6})
		"shield_break":
			var at := _anchor(a.get("at", "club"))
			for i in 5:
				var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.2, 1), _rng.randf_range(-1, 1)).normalized()
				var b := BoxMesh.new()
				b.size = Vector3(0.05, 0.16, 0.012) * _h * _rng.randf_range(0.8, 1.2)
				_mi(b, _solid(Color(0.45, 0.3, 0.17).lightened(_rng.randf_range(-0.1, 0.1))),
					Transform3D(Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)), at + d * _h * _rng.randf_range(0.06, 0.14)), true, true)
			var boss := SphereMesh.new()
			boss.radius = 0.025 * _h
			boss.height = 0.025 * _h
			boss.is_hemisphere = true
			_mi(boss, _solid(Color(0.6, 0.58, 0.55), 0.8), Transform3D(Basis.from_euler(Vector3(1.2, 0.4, 0.3)), at + _side * 0.1 * _h + Vector3.UP * 0.05 * _h), true, true)
			for i in 14:
				var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.2, 1), _rng.randf_range(-1, 1)).normalized()
				_rock(at + d * _h * _rng.randf_range(0.04, 0.2), 0.008 * _h, "wood")
		"wall":
			var at := _flat(_anchor(a.at))
			var hgt := float(a.h) * _h
			var n := int(a.get("n", 12))
			var wood := _solid(Color(0.36, 0.25, 0.15))
			for i in n:
				var p := at + _side * (float(i) - float(n - 1) * 0.5) * 0.055 * _h
				var c := CylinderMesh.new()
				c.top_radius = 0.026 * _h
				c.bottom_radius = 0.028 * _h
				c.height = hgt * _rng.randf_range(0.92, 1.05)
				_mi(c, wood, Transform3D(Basis.IDENTITY, p + Vector3.UP * c.height * 0.5), true, true)
				var tip := CylinderMesh.new()
				tip.top_radius = 0.0
				tip.bottom_radius = 0.026 * _h
				tip.height = 0.05 * _h
				_mi(tip, wood, Transform3D(Basis.IDENTITY, p + Vector3.UP * (c.height + 0.025 * _h)), true, true)
		"footprints":
			for i in int(a.get("n", 5)):
				var p := _origin - _fwd * _h * (0.35 + 0.32 * float(i)) + _side * _h * (0.06 if i % 2 == 0 else -0.06)
				_mi(_plane(), _mat(CRACK_SHADER, {"polar": 1, "cells": 3.0, "glow": Color(0.3, 0.25, 0.2)}),
					Transform3D(Basis(_side * 0.12 * _h, Vector3.UP, _fwd * 0.2 * _h), _flat(p)))
		"engine":
			var at := _anchor("overhead") + Vector3.UP * 0.06 * _h
			var wood := _solid(Color(0.42, 0.29, 0.17))
			var frame := Basis(_side, Vector3.UP, -_fwd)
			for part: Array in [[Vector3(0.36, 0.04, 0.04), Vector3(0, 0, -0.09)], [Vector3(0.36, 0.04, 0.04), Vector3(0, 0, 0.09)],
					[Vector3(0.04, 0.04, 0.22), Vector3(-0.16, 0, 0)], [Vector3(0.04, 0.04, 0.22), Vector3(0.16, 0, 0)],
					[Vector3(0.04, 0.2, 0.04), Vector3(0.0, 0.1, 0.0)], [Vector3(0.3, 0.03, 0.03), Vector3(0.05, 0.2, 0.0)]]:
				var b := BoxMesh.new()
				b.size = (part[0] as Vector3) * _h
				_mi(b, wood, Transform3D(frame, at + frame * ((part[1] as Vector3) * _h)), true, true)
			for wx: float in [-0.14, 0.14]:
				for wz: float in [-0.11, 0.11]:
					var w := CylinderMesh.new()
					w.top_radius = 0.05 * _h
					w.bottom_radius = 0.05 * _h
					w.height = 0.02 * _h
					_mi(w, _solid(Color(0.3, 0.22, 0.14)), Transform3D(frame * Basis(Vector3.RIGHT, PI * 0.5), at + frame * (Vector3(wx, -0.03, wz) * _h)), true, true)
		_:
			print("%sWARN unknown effect %s" % [PREFIX, kind])


# --------------------------------------------------------------------------- saving: the picture and its mask

func _save(name: String, spec: Dictionary) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s.png" % name))
	# the masks: the giant alone (<shot>_mask.png), then the effects that count alone (<shot>_fx.png), white on black
	var saved := {}
	var white := _mat(MASK_SHADER, {"color": Color(1, 1, 1)})
	for g in _giant_meshes():
		saved[g] = [g.material_override, g.material_overlay, g.layers]
		g.material_override = white
		g.material_overlay = null
		g.layers = g.layers | GIANT_BIT
	for n in _fx_root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g.layers & FX_BIT:
			saved[g] = [g.material_override, g.material_overlay, g.layers]
			g.material_override = white
	_cam.environment = _mask_env
	for pass_: Array in [[GIANT_BIT, "%s_mask.png"], [FX_BIT, "%s_fx.png"]]:
		_cam.cull_mask = int(pass_[0])
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(str(pass_[1]) % name))
	for g: GeometryInstance3D in saved:
		var s: Array = saved[g]
		g.material_override = s[0]
		g.material_overlay = s[1]
		g.layers = s[2]
	_cam.cull_mask = 0xFFFFF
	_cam.environment = null
	var f := FileAccess.open(out_dir.path_join("%s.json" % name), FileAccess.WRITE)
	f.store_string(JSON.stringify({"shot": name, "family": _family, "close": bool(spec.get("close", false))}))
	f.close()
	_written.append(out_dir.path_join("%s.png" % name))


# --------------------------------------------------------------------------- the titans' portraits

func _titans() -> void:
	var stage := SubViewport.new()
	stage.own_world_3d = true
	stage.size = PORTRAIT
	stage.msaa_3d = Viewport.MSAA_4X
	stage.transparent_bg = true   # (the card draws the ground; an unseen titan is the portrait as a dark silhouette)
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)
	var root := Node3D.new()
	stage.add_child(root)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.6, 0.68)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	root.add_child(we)
	var key := DirectionalLight3D.new()   # the key: warm, from his right front and above
	key.rotation_degrees = Vector3(-38, 28, 0)
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 1.25
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 400.0
	root.add_child(key)
	var rim := DirectionalLight3D.new()   # the rim: cool, from behind on his left
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_color = Color(0.7, 0.8, 1.0)
	rim.light_energy = 0.9
	root.add_child(rim)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(800, 1, 800)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	body.add_child(shape)
	root.add_child(body)
	var cam := Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	cam.current = true
	var roster: Array = (JSON.parse_string(FileAccess.get_file_as_string(ROSTER)) as Dictionary).titans
	for t: Dictionary in roster:
		var scene_path := "res://scenes/enemies/%s.tscn" % str(t.enemy).trim_prefix("enemy.")
		var e := (load(scene_path) as PackedScene).instantiate() as Node3D
		e.set("entity_id", "u1.portrait." + str(t.id))
		e.set("ai_enabled", false)
		e.rotation.y = PI   # its front toward +Z
		root.add_child(e)
		await _frames(20)
		var h := _visual_height(e, float(t.height_m))
		var dist := h * 0.62 / tan(deg_to_rad(cam.fov * 0.5))
		var dir := Vector3(0.55, 0.0, 1.0).normalized()
		cam.position = dir * dist + Vector3.UP * h * 0.28
		cam.look_at(Vector3.UP * h * 0.5, Vector3.UP)
		cam.far = dist * 4.0
		await _frames(6)
		await RenderingServer.frame_post_draw
		var img := stage.get_texture().get_image()
		var path := out_dir.path_join("portrait_%s.png" % str(t.id).trim_prefix("titan."))
		img.save_png(path)
		_written.append(path)
		print("%sTITAN %s height=%.1f" % [PREFIX, t.id, h])
		e.queue_free()
		await _frames(4)


## The titan's height as drawn: the top of its meshes' bounds (its roster height when it has none).
func _visual_height(e: Node3D, fallback: float) -> float:
	var top := 0.0
	for m in e.find_children("*", "VisualInstance3D", true, false):
		if not (m as VisualInstance3D).visible or not (m is MeshInstance3D):
			continue
		var bb := (m as VisualInstance3D).get_aabb()
		var xf := (m as Node3D).global_transform
		for i in 8:
			top = maxf(top, (xf * bb.get_endpoint(i)).y)
	return top if top > 1.0 else fallback
