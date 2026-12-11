# FIX2 — The rough edges of LATE1, LATE2 and HOME2

A package on `pkg/fix2` from `41ac19f`. The owner asked: *"Make the fixes"* - the known limits the last three
packages left. No file under `assets/creatures/` was touched. No world chunk was rebuilt. No save format change.
Settlement and town visuals were left alone (TOWN1 works on them at the same time).

## 1. Wagon Carry's ring on a slope (LATE2's limit)

In the Breach, Wagon Carry's gold ring sat 95 m up the corridor's 15-degree ramp. LATE2 tilted the whole ring to the
slope: a flat torus at an angle, its four posts leaning with it, half of it sunk in the ground where the ramp is not
a plane.

Now the ring lies on the ground as it is (`GiantFeat._conform_ring`):

- its band is a gold ribbon (`ring_band_mesh`, 48 segments, 0.9 m wide) whose every point, inside and out, lies
  12 cm over the ground under it, with a low lip down into the ground on both sides, so no gap shows on a slope;
- its posts stand upright, each on the ground at its own foot (sunk half a metre, so the downhill side of a foot
  does not float), and only then are the posts and pennants merged into one mesh (`RoadKit.flatten`), as LATE2 did;
- the ring's own frame stays level, so its "Set the wagon down here" place and the set-down wagons are as before;
- the band's slow pulse only breathes its width (it used to squash the torus's height too);
- while any of its ground is not loaded yet the ring waits flat and level, and the feat's 30-frame check lays it.

This holds for every Wagon Carry ring (the Breach, the Ashfell, the Kingsward). The feats have no other ground rings
or decals.

## 2. The Castle in the Cloud

**The giant stays in view at a plinth.** The standards (bronze poles, gilt bars and finials) and their banners stood
behind the plinths, which is where the camera goes when he stands at a plinth facing the nave: poles and cloth filled
the screen and hid him. The hall now fades out of his way as the world's trees do (SceneryFade): what of the hall
stands between the camera and him - within the camera's near sphere, or in the cone from the camera to his middle -
dithers out (80 % in the cone, wholly near the camera), and shows again when the camera moves on.

- `assets/shaders/hall_fade.gdshaderinc` holds the rule: `scenery_fade.gdshader`'s near sphere and cone with its
  constants (the test checks they are equal), but the cone stops at him - nothing behind him fades, so the plinth he
  faces, its trophy and its standard stay whole. A shadow pass fades nothing.
- The hall's stone (plinths, standards, hearth, the great banners' rods) is drawn with HomeHall's own copy of the
  castle's stone (`HomeHall.fading_stone`: the same shader with `HALL_FADE` defined and the same warm tint). The
  castle itself keeps its stone without the fade.
- The banners (`home_banner.gdshader`) fade the same way.
- Cost: no new draw call. A few ALU ops a fragment on the hall's meshes only.

**The Worldbreaker's banner no longer covers the carving.** His plinth on the dais had a standard behind it, and
its purple banner hung right in front of the kings' relief. The dais plinth now has no standard: the two great
banners that flank the carving on the end wall are his, in royal purple. The other nine plinths keep their blue
standards.

**The cloud banks clear of the fog.** The twelve cumulus banks round the home took the world's fog and turned hazy
far out. They now use the cloud shader with `fog_disabled` (`JackClouds.material(..., clear_of_fog = true)`, a copy
of the shader made once a run), as the sea of clouds under them already did. The beanstalk's and the castle's own
clouds are unchanged.

**The giant's-eye view of the plinths.** Not changed. The plinths stand between the colonnade's columns, so from
the nave a column hides the side of the next plinth when seen at a slant. Moving the plinths forward would push the
east pair into the dais's steps; see the known limits.

## 3. A Tree Toppler under the rim

LATE2 added no Tree Toppler beyond the rim because no trees grow there. A scan of every world chunk's trunks found
29 trees north of z = -700, all single pines along the foot of the rim, and none at all on the Hoarfell; the Hoarfell
also has no 100 m of ground that is clear of its hostile camps' reach. The nearest place pines do grow is a sheltered
dell under the rim, west of the Breach (x -460 to -280, z -900 to -800, level to within 4 m, five pines).

The new site **"The pine dell under the rim"** (`world.rim_pines`, at -372, -812; Feats page: "under the rim") is a
late site like LATE2's: stage 7, its props built when the giant first comes within 420 m and hidden beyond 520 m. It
brings its own wood (`"wood": 44`):

- 44 of the world's own pines (`tree_pine.res`, as the chunks draw them), 17 to 24 m tall, planted 9.5 m apart in an
  oval 46 m beyond the stone, the same wood every time (seeded by the site's id), leaving out any spot where the
  world already has a trunk;
- built as a chunk's wood: a "Scenery" node with one MultiMesh of the pines (in the scenery group, at the scenery's
  distance) and their trunks in a body of `TerrainChunk.TRUNKS_GROUP` beside it. So PlayerTrees walks them over or
  shoulders them over, they fall as the world's trees fall, they grow back, and the stone hastens them for the next
  try - all with no new code there;
- Tree Toppler counts the trees felled within `area_m()` of the stone (AREA_M, or the wood's reach and some).

Cost: one MultiMesh (the pine mesh's two surfaces) and 44 trunk shapes, built once near and hidden far.

## 4. Road folk squashed stay gone

A person squashed under the giant's foot (trample on, footfalls crushing) used to come back the next time his site
was built (after the giant had gone 450 m away). Now RoadLife remembers him (`RoadLife.gone`: level and site to the
person's place in his site) for `GONE_S` = 25 minutes of play in a level with road life (`RoadLife.clock_s`, its
own clock, which runs only while the game runs). A site built again in that time is built without him; after it, he
is back. The memory is not saved, and a New Game, Continue or a checkpoint load forgets it (`RoadLife.forget_gone()`,
called from GameSession), so a squashed person never carries over into another game. No save format change.

## 5. The high grazing

The herders' huts (`grazing_huts`) stood at (180, -1530), inside the foot of the chain anchor that stands there
(`world.hoarfell.chain_anchor_3` at 176, -1530: a story landmark, 37 m across and 48 m tall). The huts, the well and
the herders were inside the stone; the shepherd's flock grazed against its west side. The anchor stays. The road life
moved:

- the huts to (222, -1522): on level ground between the anchor and the Watch Path, across the road from the
  crossroads raiders they fear;
- Brann's flock to (104, -1524): on the open level grass west of the anchor, 50 m clear of its foot.

## 6. The flaky test

`tests/slow/test_people_render` "a flash lights a crowd instance" failed now and then under load. The flash fades by
the frame's own time (6 a second): one frame longer than 50 ms faded it before it was drawn. The probe
(`tests/support/people_probe.gd`) now waits for the condition: each try is the same frame pair as before (a frame,
the flash, the next frame, the diff); a try in which the drawn flash had already faded under 0.7 is waited out until
the flash is gone and tried again, up to six times. A try drawn at a strong flash is the answer, lit or not, so the
check is as strict as before (40 pixels, only the one flashed).

## 7. The head in the camera

HOME2's arrival still showed the giant without his head. That was the real game camera, not the stills script: the
arrival spot (`JackPlaces.CASTLE_ARRIVE`) was 4 m inside the west gate, and the castle has an invisible wall along its
west edge (x = 2, 66 m tall) to keep him on the floor. A big giant's camera arm (37 m at stage 8, 52 m at stage 10)
reached past that wall, so the rig shortened the arm along its own line, and with it the camera's distance to the
side of his head. At stage 10 the screen centre passed within half a capsule radius of the pivot and BUG2's rule hid
the head on purpose (a headless probe: arm 25.2 m, side 3.96 m, under 4.18 m).

The arrival moved 6 m east, to 10 m inside the gate (x = 32, still well clear of the hearth, which has no collision).
There the arm is about 31.5 m at stages 8 to 10, the side 4.8 to 5.0 m, and the head shows at every stage. The same
spot is where the climb ends and where the way down is offered, so they moved with it. `camera_rig.gd` is unchanged
and BUG2's head-hide rule stays.

## 8. Tests

- **New: `tests/integration/test_fix2.gd`** - the ring's band mesh; a Wagon Carry ring on a 15-degree ramp (its frame
  level, its band rising with the ramp and within 25 cm of the ground all round, merged once laid); the hall's stone
  and banners fade with SceneryFade's constants and the castle's own stone does not; the Worldbreaker's two banners on
  the end wall and no standard on the dais; the home's cloud banks without fog and the castle's clouds as before; the
  rim pines' site data (late, its own wood, clear of every feat and of the Stonehold camps' reach); a planted wood
  that PlayerTrees knows for trees, walked over in a run and counted by the feat; a squashed person who stays gone
  when his site is built again and is back after `GONE_S`; the grazing's huts and flock clear of the chain anchor.
- **Changed on purpose: `tests/integration/test_late2.gd`** - it said no late feat is a Tree Toppler ("no trees grow
  north of the rim") and every late feat lies at z < -840. The pine dell is a late Tree Toppler with its own wood at
  z = -812 (the rim's foot), so a late "trees" site is allowed when it plants its wood, and such a site may lie
  down to z = -780.
- **Changed: `tests/support/people_probe.gd`** (for `tests/slow/test_people_render`) - see 6; the test's thresholds
  are unchanged.

## 9. Known limits

- The giant's-eye view (the fixed view down the nave) still shows a column across the side of the plinths seen at a
  slant. Moving the plinths forward would push the dais pair into the dais's steps, and the plinth foot is the same
  height as the step (it would flicker). The third-person camera is the one that matters at a plinth, and that is
  fixed.
- The hall's columns and walls are the castle's own mesh, not faded (the castle keeps its own stone); they never
  stood between the usual camera and the giant at a plinth.
- The squashed-folk memory is not saved: loading a save brings everyone back.
- One Tree Toppler site, not two, and at the rim's foot rather than on the Hoarfell: the Hoarfell has no trees and no
  clear ground away from its camps.
