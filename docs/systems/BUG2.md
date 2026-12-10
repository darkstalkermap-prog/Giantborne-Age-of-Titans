# BUG2 — four things the owner met in play

Package `pkg/bug2` from `ace84a3`. The owner's report: the giant's head sometimes disappears; the first town after the
opening is laggy; pushing over a tree made every other tree disappear; and "I want the option of putting permanent
toggles to the right of my bar or going up the right side for throws, walking over people, and eating".

## 1. The giant's head

**How it was looked for.** A scripted run (the Valley, the new-game giant) checked every frame whether the head bone
was on screen while the head's meshes were not drawn - hidden by the camera's cull mask, by visibility, or not in the
renderer's frustum cull - while the camera orbited at seven pitches, zoomed in and out, went to first person and back,
the giant walked, put on and took off six helmets and crowns (and hid the head slot), levelled up, grew and shrank
through stages 1-6 and walked into the walls of Thornwick. The only case that showed was the camera's own head cull
(`CameraRig`, layer 3: the head, hair, beard, eyes and helmet) switching on with the camera *not* pressed close.

**Cause.** The third-person camera stands at the end of one straight arm from the pivot (in the head) to a point
behind and beside him (the shoulder offset). When the arm has to grow - a zoom out, a growth (the new stage's longer
arm, and during the swell the shoulder offset is still the smaller body's), or a wall the camera was pushed in by
left behind - the length grows back at the restore speed, but the camera was placed along the *new, long* arm's line.
At a third of the arm's length it stood only a third of the shoulder offset to the side: right behind his head. The
camera's rule "the screen-centre ray passes the pivot closer than half a capsule radius: hide the head" then hid the
head until the arm was about half out again - a moment of a headless giant (18 frames after a wall at stage 1, longer
for a bigger giant's longer arm; a frame or more at the start of a growth).

**Fix** (`scripts/presentation/camera_rig.gd`): while the arm grows back the camera keeps its sideways distance (up to
the shoulder offset, and never more than 95 % of the arm), growing it at the arm's own restore speed, and only where
a sweep from the pivot to that point is clear (otherwise it goes along the arm as before, so it never enters a wall).
The head rule reads that real sideways distance (`hides_head_side`), against the capsule radius at the size the body
is drawn (`view_scale` during a growth's swell). A camera truly pressed close (the arm under 1.2 radii, the look
down, first person) still hides the head, as P43 and C3b decided.

**Tests** (`tests/integration/test_bug2_head.gd`): the rule itself; zooming out from the closest to the farthest
zoom keeps the head drawn every frame; two stages at once and three growths at a stone (with the swell) keep it drawn
every frame; after a wall right behind him goes, the head is back within 12 frames (18 with the old camera: the test
and the growth test fail on the old code). The existing camera tests (G1, G2, F2, C3b, P43's passage, the growth
route) pass unchanged.

## 2. The first town (Thornwick, and Millford after the prologue)

**Which town.** `--new-game` opens in the Valley; its town is Thornwick (the encounters `village_folk` and
`village_guards`). The game itself calls the whole Valley the prologue ("Prologue complete" when it is left), and
the first town after it is **Millford** in the world (the Crownmarch: the Reeve, the quarryman, the militia, the
pasture). Both were measured; the cause and the fix are the same in both.

**How it was measured.** Scripted runs in the container (Godot 4.6.3, `gl_compatibility` - the web's renderer -
`--graphics=medium`, 1280 x 720 under Xvfb on the software rasteriser, and headless for the CPU side):

* *Performance monitors* standing on open ground and in the town, with ablations (people, houses, props, the sun's
  shadow, lights, grass, the HUD) - draw calls, objects and primitives.
* *Per-system timings*: each HUD widget's and each level node's `_process` timed directly over 90 consecutive frames
  (mean and worst frame), and the periodic jobs inside them taken apart.
* *A walk into town*: the giant walking 40 s from open ground through the town (Kingsgate's shelf to Millford's green;
  the Valley's meadow to Thornwick's square) with every frame's real time logged.

**What it was not.** The draw side is no worse in town than on open ground: Millford's green 192 draw calls, 831
objects, 240 k primitives against Kingsgate's open ground 261 / 740 / 233 k; Thornwick's square 226 / 592 / 691 k
against the Valley's meadow 93-285 / 453-762 / 224-643 k (the sun's shadow is about half of every view's draw calls
and primitives, in town and out; Thornwick's breakable props add about 89 draw calls, the people about 17). The
per-frame CPU of the people (9 in town, their rigs 25-45 us each) and of the level is under a millisecond.

**What it was.** Two HUD jobs that re-work the quest marks a few times a second, both of them all in one frame:

| The job | Every | Worst frame, open ground | Worst frame, Millford | Worst frame, Thornwick |
| --- | --- | --- | --- | --- |
| The compass's quest marks (`QuestMarks.world_marks`: every person of the level with something to say) | 30 frames | 7.2 ms | 6.8-7.0 ms | 1.9-2.3 ms |
| The marks over people's heads (`QuestGiverMarks`: every talker and quest thing in reach) | 15 frames | 0.5 ms | **3.5 ms** | 1.6-2.0 ms |

(measured natively in the container; the web build runs the same script several times slower.) Both started on the
same frame, so twice a second one frame carried about 10 ms of them in Millford. The marks over heads grow with the
people in reach - the town's: each talker re-read the 55 quests' conditions from scratch (about 0.8 ms each time)
before its conversation. On the 16.7 ms budget of 60 frames a second that is the town's stutter.

**The cut** (nothing drawn changes; the marks are the same marks):

* `QuestMarks` (`scripts/quests/quest_marks.gd`): the work of `world_marks` is a job that can be done a piece at a
  time (`world_marks_job` / `world_marks_step`; `world_marks` does it all at once, as before). The people of a level
  with a dialogue are read from the data once per level and data revision, not on every call. The quests' waiting
  list is its own piece (`prepare`). The marks over heads share one preparation between all the talkers of a recheck
  (as `world_marks` already did) instead of building it again for each.
* The compass (`ui/hud/compass.gd`) works its job over the next frames, at most 0.6 ms of a frame (`QUEST_BUDGET_US`),
  the first piece three frames after it began; the crafting marks on a frame of their own. A level's first marks
  (a load, a test) are still worked out at once.
* The marks over heads (`ui/hud/quest_giver_marks.gd`) start a recheck every 15 frames as before, build the
  preparation on the next frame and look at a few things a frame over the rest; `recheck()` and the first frame
  still do it all at once.

**Before and after** (the same scripts on the old and the new code):

| | Before | After |
| --- | --- | --- |
| Worst frame of the compass, Millford / open world | 6.8-7.2 ms | 1.2-1.3 ms |
| Worst frame of the marks over heads, Millford | 3.5 ms | 1.0 ms |
| Walk into Millford, 40 s (about 5,700 frames): frames over 16.7 ms | 84 and 119 (two runs) | 3 and 6 |
| ... frames over 20 ms | 35 and 44 | 3 and 5 |
| ... 99th percentile frame | 18.3 and 19.6 ms | 10.9 and 11.0 ms |
| Walk into Thornwick, 40 s: frames over 16.7 ms | 42 | 3 |
| ... 99th percentile frame | 16.2 ms | 12.0 ms |

(The headless frames bottom out at 6.9 ms, the engine's own pause without a window, so the means do not move; the
slow frames are what the player feels.) The few slow frames left are one-off: a titan or an encounter waking as the
giant comes near (27-48 ms once).

## 3. One tree pushed over, every tree gone

**Cause.** `PlayerTrees` hid a felled tree's scenery instance by moving it to `y -10000` (scaled to nothing). The
renderer measures a GeometryInstance's visibility range from the centre of its AABB, and a MultiMesh's AABB covers all
its instances: once one tree stood 10 km below the world, the AABB of that MultiMesh reached down there and its
centre sat about 5 km under the camera - past every `visibility_range_end` the scenery has (the Valley's near cards
end at 85 m, the far hulls and the world chunks' scenery at the preset's scenery distance). So every other tree of that
MultiMesh - a whole Valley district's species, near cards, far hulls and shadow twins alike, or a world chunk's species -
was culled with it. The headless tests run on the dummy renderer, which keeps no AABBs, so they never saw it.

**Fix** (`scripts/actors/player/player_trees.gd`): `hide_instance` scales the instance to nothing *where it stood*
(its origin kept), so the bounds stay on the forest. `instance_hidden()` says whether an instance is felled; the
scenery index (`_index_of`) skips felled instances and reads each MultiMesh's buffer once instead of copying the whole
buffer for every instance (it was quadratic in the forest's size on the first touch of a forest).

A felled tree stays felled while its scene is loaded, as before (W1: a reloaded level, a streamed-in chunk or a
loaded save stands its trees again; nothing about that changed).

**Test.** `test_w1_trees.test_felling_one_tree_of_a_forest_leaves_the_others_and_the_bounds_alone`: a MultiMesh of
nine trees with a visibility range, one felled by walking into it: the others keep their transforms, no instance is
dropped, the node stays shown, the bounds do not grow and their centre stays on the forest (it moved 5 km down with
the old code: the test fails there). The two older tests that asserted `origin.y < -1000` now assert
`instance_hidden()` and that the felled instance stays where it stood.

## 4. Quick toggles

Three always-shown switches on the HUD (`ui/hud/quick_toggles.gd`, `HudQuickToggles`, a HUD widget registered in
`HudWidgets.WIDGETS`). Each **is** an existing or new setting, so it is saved with the settings, the Settings rows
show the same state, and a change on either side shows on the other at once:

| Tile | Key | On means | Setting |
| --- | --- | --- | --- |
| THROW (a rock flying from a fist) | X | light / heavy while holding throws what he holds | `throws` (new, default **on**) |
| TRAMPLE (a foot over two little people) | Z | walking over townsfolk squashes them as anyone else | `gentle_townsfolk` (HUNT1), inverted: default **off** (townsfolk step aside) |
| EAT (a drumstick) | N | the giant eats | `giant_diet` (HUNT1): off = `"off"`, on = the diet kept in `giant_diet_kept` (new; the last diet that was not off, default food) - the chosen diet (sheep and food, or people) is kept |

* **Look** (five-year-old clear): a 60 x 64 tile with a square-pixel picture, its name under it, its key in the top
  left and ON (green) / OFF (red) in the top right. On: a green edge and the bright picture. Off: the tile dimmed, the
  picture greyed and crossed out by a red line. Each tile has a tooltip ("Trample: walk over people and squash them.
  Off: townsfolk jump out of your way."). Switching says "Trampling townsfolk: ON" on the message line.
* **Click / tap**: a click on a tile switches it while the mouse is free (the pointer lock is off; on a phone a tap is
  a click). `Main._input` leaves such a click to the tile (`HudQuickToggles.claims`) instead of taking the mouse back.
  With the pointer locked the keys do it.
* **Keys**: `toggle_throws` X, `toggle_trample` Z, `toggle_eating` N - none bound to anything else; rebindable like
  every action, and named in the F1 controls overlay. No pad button by default (the pad's buttons are all used).
* **Throwing off** (`PlayerGrab.handle_edge`): light / heavy while holding does not throw; the message line says
  "Throwing is off (X turns it on). E puts it down." Boulder Hurl is an ability of its own and is not affected.
* **Settings > Advanced > Quick toggles** (a section after Saving, so the Display rows still lead into Saving): "Quick toggles" - *Next to the bar* (default: a row right of the hotbar),
  *Right side* (a column up the right edge from the bottom corner), *Off* (hidden; the keys still work) - and "Throw
  what you hold". The Basic page keeps its 16 rows (GUIDE1's limit): Trample's and Eat's own rows are already there
  (Gentle with townsfolk, What your giant eats). A check or option row now follows its setting while it is shown
  (`SettingsPages._follow`), so a switch made with a key shows in an open page too.
* **Layout**: next to the bar the row starts 16 px right of the hotbar's right end and sits 32 px above the bottom
  edge (clear of the frame-rate readout's bottom 29 px); on the right side the column is 16 px from the right edge,
  its bottom 32 px above the bottom edge (y 484..688 at 1280 x 720), below the quest tracker even under the large
  mini-map. The canvas stretches with `expand`, so a phone's screen is at least 1280 x 720 (1558 x 720 held sideways,
  1280 x 2770 upright); `test_bug2_quick_toggles` checks both layouts at six sizes, with the mini-map off, medium and
  large and the clean and full HUD: the region lies on screen and touches no other HUD region. The tiles report their
  region in `layout_controls()`, so the edge overlays (threat arrows, the objective marker) keep clear of them.
* The tiles draw rectangles on the HUD's rectangle layer and their words with `HudKit.draw_text` on the small text's
  layer: the HUD's batching rules hold (`HudKit.batch_breakers` is empty).

**Stills** (native, 1280 x 720, medium, with the frame-rate readout and the medium mini-map): the row next to the bar
in the clean HUD (where the clean bar's few slots sit centred, the row keeps the full bar's place, so it never jumps
as slots come and go), the same with two switches changed, the column up the right side (clean and full HUD) and the
row next to the full bar. In every one the tiles stand clear of the bar, the resource panel, the quest tracker, the
mini-map and the frame-rate readout.
