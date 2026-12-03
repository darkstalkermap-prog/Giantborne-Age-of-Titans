class_name WeaponGrip
extends RefCounted
## How a weapon is held (W1): where the hands go on it, when the off hand joins the weapon hand, how it is carried at
## rest and how it blocks - one table for every weapon shape (WeaponVisuals.shape_of), read by the giant's pose brain
## on the skinned body (PoseBrainModifier: the player, the rival giants, Harrok) for whatever weapon record the actor
## holds. Presentation only: nothing in the simulation reads it, and no hit, length or timing changes with it.
##
## Places along the weapon are shares of its length from the butt (the weapon node's origin, WeaponVisuals.build),
## or metres (stage-1 metres, the record's own size) where the handle is a fixed size whatever the length (a sword's
## grip below its guard):
##   main       the weapon fist (the right hand, which the tested swing places): at rest ("rest"), at the top of a
##              windup ("load": the lead hand slid up toward the head of a sledge or an axe), through the stroke
##              ("strike": slid back down to the other hand, so the head swings on the whole haft: TOGETHER) and on guard
##              ("block");
##   off        the off fist (the left hand) when it holds the weapon too: near the butt as the weapon strikes
##              ("strike"), where it braces the haft on guard ("block");
##   two        when both hands are on it in a swing: "all" (every weapon swing: hammers, axes, mauls, the trees),
##              "heavy" (the heavy blow only: the club) or "none" (one-handed: the sword, the fists);
##   carry      the rest pose: "shoulder" (on the right shoulder, the hand in front of it, the head behind: the club and
##              the hafted weapons), "upright" (stood up against the right shoulder, the crown above it: the trees, whose
##              crowns would hang over the camera on a shoulder), "low" (hanging at the side, point down and forward:
##              the sword) or "" (the rig's own: the fists);
##   block      "bar" (the haft across the front of the chest in both hands) or "blade" (the blade upright before
##              the body in the weapon hand), "fists" (W2: a boxer's high guard - both fists up before the cheeks, the
##              forearms upright and the elbows down and in over the ribs), "" for the rig's own;
##   twist      how much more the hips and the shoulders turn into a swing than the arm's yaw alone gives (the brain's
##              twist x this; the hips take HIP_SHARE of it); "sweep_twist" (W2) the same on a sweep's stroke, where the
##              turn follows the arc (both hands on a haft: the shoulders turn further, the rear arm reaching across);
##   haft_r     the handle's radius at the hands (stage-1 metres): how far above the shoulder a carried haft rests;
##   worn       worn on the forearm, not held (the fists' Stoneknuckles: a bracer from the elbow, the fist block over the
##              knuckles): the weapon is fitted along the forearm and the arm punches along the tested swing.
## Real handling it follows: a sledge or a felling axe is swung in both hands with the rear (here the left) hand at the
## butt and the lead (right) hand sliding from near the head at the top of the backswing down to the rear hand as the
## head comes through; a one-handed sword is held just below the guard; a club is choked a hand's breadth up from its
## knob; long hafts and trunks are held with the hands well apart and carried on the shoulder.

## A main share of TOGETHER: the weapon fist slid down against the off fist (FIST_GAP_M above it, whatever the length).
const TOGETHER := -1.0
## The two fists on one haft never closer than this (stage-1 metres between their centres: a fist's breadth).
const FIST_GAP_M := 0.2

const SHAPES := {
	"club": {"main": {"rest": TOGETHER, "load": TOGETHER, "strike": TOGETHER, "block": 0.14}, "off": {"strike": 0.04, "block": 0.6},
		"two": "heavy", "carry": "shoulder", "block": "bar", "twist": 1.3, "haft_r": 0.17},
	"sword": {"main_m": 0.15, "two": "none", "carry": "low", "block": "blade", "twist": 1.2, "haft_r": 0.04},
	"hammer": {"main": {"rest": 0.34, "load": 0.62, "strike": TOGETHER, "block": 0.66}, "off": {"strike": 0.05, "block": 0.06},
		"two": "all", "carry": "shoulder", "block": "bar", "twist": 1.6, "sweep_twist": 2.2, "haft_r": 0.06},
	"maul": {"main": {"rest": 0.34, "load": 0.6, "strike": TOGETHER, "block": 0.62}, "off": {"strike": 0.05, "block": 0.06},
		"two": "all", "carry": "shoulder", "block": "bar", "twist": 1.6, "sweep_twist": 2.2, "haft_r": 0.075},
	"slag_maul": {"main": {"rest": 0.34, "load": 0.6, "strike": TOGETHER, "block": 0.62}, "off": {"strike": 0.05, "block": 0.06},
		"two": "all", "carry": "shoulder", "block": "bar", "twist": 1.6, "sweep_twist": 2.2, "haft_r": 0.06},
	"axe": {"main": {"rest": 0.34, "load": 0.56, "strike": TOGETHER, "block": 0.62}, "off": {"strike": 0.05, "block": 0.06},
		"two": "all", "carry": "shoulder", "block": "bar", "twist": 1.6, "sweep_twist": 2.2, "haft_r": 0.065},
	"pine": {"main": {"rest": 0.3, "load": 0.3, "strike": 0.3, "block": 0.3}, "off": {"strike": 0.07, "block": 0.07},
		"two": "all", "carry": "upright", "block": "bar", "twist": 1.6, "haft_r": 0.22},
	"tree": {"main": {"rest": 0.2, "load": 0.2, "strike": 0.2, "block": 0.2}, "off": {"strike": 0.05, "block": 0.05},
		"two": "all", "carry": "upright", "block": "bar", "twist": 1.6, "haft_r": 0.24},
	"fists": {"worn": true, "two": "none", "carry": "", "block": "fists", "twist": 1.3, "haft_r": 0.12},
}
## Everything else (the fists, a staff, no weapon): one hand at the butt, the rig's own rest and guard.
const DEFAULT := {"main": {"rest": 0.0, "load": 0.0, "strike": 0.0, "block": 0.0}, "two": "none", "carry": "", "block": "",
	"twist": 1.0, "haft_r": 0.05}
## The hips' share of the body's turn into a swing (the spine takes the rest); the feet stay where they stand.
const HIP_SHARE := 0.35

## A weapon carried past its fit stage (a stage-2 club in a stage-6 hand) is small for the hand: it is held at its butt
## for all the reach it has, and in one hand. `fit` is the weapon's size now as a share of its own (the rig sets it
## each frame: the actor's weapon length over the record's, both in the body's stage-1 metres); the hands' shares
## shrink to the butt from FIT_FULL down to FIT_BUTT, and it is two-handed only from FIT_TWO.
const FIT_FULL := 0.95
const FIT_BUTT := 0.6
const FIT_TWO := 0.75

var shape := ""
var length_m := 1.85
var spec: Dictionary = DEFAULT
var fit := 1.0
## The weapon's length in the holder's stage-1 metres (the rig sets it with `fit`): what FIST_GAP_M is a share of.
var body_m := 1.85


## The grip of a weapon record (its visual shape and its stage-1 length).
static func of(rec: Dictionary) -> WeaponGrip:
	var g := WeaponGrip.new()
	g.shape = WeaponVisuals.shape_of(rec) if not rec.is_empty() else "none"
	g.length_m = maxf(float(rec.get("length_m", 1.85)), 0.1)
	g.body_m = g.length_m
	g.spec = SHAPES.get(g.shape, DEFAULT)
	return g


## Where the weapon fist holds the weapon at `when` ("rest", "load", "strike", "block"): a share of the length from
## the butt.
func main_at(when: String) -> float:
	var share := smoothstep(FIT_BUTT, FIT_FULL, fit)
	if spec.has("main_m"):
		return clampf(float(spec.main_m) / length_m, 0.0, 0.5) * share
	var at := float((spec.get("main", DEFAULT.main) as Dictionary).get(when, 0.0))
	if at < 0.0:
		at = off_at("strike") + FIST_GAP_M / maxf(body_m, 0.1)
	return at * share


## Where the off fist holds it at `when` ("strike", "block"): a share of the length from the butt.
func off_at(when: String) -> float:
	return float((spec.get("off", {}) as Dictionary).get(when, 0.0))


## True when both hands hold it through a swing of `kind` ("light", "heavy").
func two_handed_in(kind: String) -> bool:
	var two := str(spec.get("two", "none"))
	return fit >= FIT_TWO and (two == "all" or (two == "heavy" and kind == "heavy"))


## True when both hands are on it in some swing (a two-handed weapon, or one taken in both hands for its heavy blow).
func ever_two_handed() -> bool:
	return str(spec.get("two", "none")) != "none"


## W2: a two-handed weapon well past its fit (below FIT_BUTT: held at its butt) is handled as a light one-handed one (a hatchet, a short cudgel: see light()), so
## it hangs at the side in the hand ("low") rather than being shouldered, and blocks upright in the fist ("blade")
## rather than across in two hands.
func carry() -> String:
	var c := str(spec.get("carry", ""))
	return "low" if light() and c in ["shoulder", "upright"] else c


func block_style() -> String:
	var b := str(spec.get("block", ""))
	return "blade" if light() and b == "bar" else b


## W2: a weapon taken in both hands when it fits, now small for the hand (below FIT_BUTT, where it is held at its
## butt in one hand): carried and guarded as a light one-handed weapon. Between FIT_BUTT and FIT_TWO it swings in one
## hand but is still carried and guarded as it was. Presentation only: its reach, its hit and its timing are the
## record's at its fit stage.
func light() -> bool:
	return ever_two_handed() and fit < FIT_BUTT


func twist_gain() -> float:
	return float(spec.get("twist", 1.0))


## W2: the turn's gain on a sweep's stroke (PoseBrainModifier._swing_twist): a haft held in both hands is swung with
## the shoulders turned further with it (the rear arm reaches across), else the swing's own gain.
func sweep_twist_gain() -> float:
	return float(spec.get("sweep_twist", twist_gain()))


func haft_radius() -> float:
	return float(spec.get("haft_r", 0.05))


func worn() -> bool:
	return bool(spec.get("worn", false))
