# MOVE1 — A faster run, and the giant off his toes

The owner asked for two things: "when running bump the run speed up by 10%", and "Main Char still tip toes" - the
player's giant still looked as if he stood, walked and ran on his toes.

## 1. The run 10 % faster

The giant's base movement is his run: `walk_speed_mps` in `data/growth/growth_NN.json`. Every stage's value is 10 %
higher, rounded to 0.1 m/s; the sprint is that times `data/actions/sprint.json`'s `speed_mult` (1.5, unchanged), so
the sprint is 10 % faster too.

| Stage | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Run before (m/s) | 5.0 | 5.8 | 6.5 | 7.1 | 7.6 | 8.1 | 8.6 | 9.1 | 9.6 | 10.1 |
| **Run now** | **5.5** | **6.4** | **7.2** | **7.8** | **8.4** | **8.9** | **9.5** | **10.0** | **10.6** | **11.1** |
| **Sprint now** (x1.5) | 8.25 | 9.6 | 10.8 | 11.7 | 12.6 | 13.35 | 14.25 | 15.0 | 15.9 | 16.65 |

**The legs keep up.** The clips' time comes from the brain's walk phase and the step from the speed
(`SkinnedRig.walk_stride_m`), so the faster run takes the same steps a little quicker; nothing in the clips needed
changing. The run clip now blends in a little more at stage 1's full speed (5.5 m/s is 0.67 of the way from
`RUN_FROM` to `RUN_FULL`; 0.5 before). Measured by `tests/slow/test_c3b_motion.gd` on the speed change alone (the
modifier as it was): the planted foot slides 0.00 m/s at stage 1's full 5.5 m/s, 0.06 m/s sprinting at 8.25 m/s,
at most 0.28 m/s at stage 8's 10.0 m/s (the rule: within 5 % of the speed + 0.03); with this package's feet (below)
every case is at most 0.02 m/s.

What else the numbers moved:

- `tests/slow/test_data_and_saves.gd` checks the stage-1 profile against the spec's values: 5.5 now, and the spec's
  line (`docs/GIANTBORN_SPEC_V2.md`, the prototype stage profiles) says 5.5 / 6.4 / 7.2 m/s with the old values beside
  them.
- `tests/integration/test_w1_trees.gd` (a stage-5 giant crosses a stand of pines): its 12 s walk at 8.4 m/s carried him
  past the end of the test's 60 m floor, and the fall put him back at the start. He now walks until he is past the
  stand (12 s at most); every assertion is unchanged.
- The balance: `docs/BALANCE_LOG.md` has the entry (MOVE1).

## 2. Why he stood on his toes

Found from the rendered game, at foot level. `scripts/debug/capture_m11.gd` (the M11 capture tour) has new options
for this: `--capture-views=feet` (his right side at the feet's height, a narrow lens), `game`, `side`, ...;
`--capture-moments=` (every beat's moments), `--capture-preset=` (a look; the new game's is
`appearance_preset.wanderer`, barefoot), `--capture-stage=`, `--capture-yaw=` (turn the open ground's facing) and
`--capture-feet-log` (a `CAPTURE_FEET` line a posed frame: each foot's heel and toe height over the ground under it,
by a ray on the world layer, and the foot's pitch):

```
xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --rendering-driver opengl3 --fixed-fps 30 \
  --resolution 1280x720 -- --no-user-settings --no-audio --scenario=capture_m11 --part=a --skin \
  --capture-beats=idle,walk,run,sprint --capture-views=game,feet,side --capture-moments=0.5,0.66,0.82 \
  --capture-preset=appearance_preset.wanderer --capture-feet-log --capture-dir=<out> [--mode=world --new-game]
```

What it showed (heights in stage-1 metres; the heel 0.13 m behind the ankle, the toe's tip 0.14 m ahead of the ball,
both on the bind pose's sole: `PoseBrainModifier.sole_points`):

| Where | Before | Note |
| --- | --- | --- |
| The sandbox's flat floor, standing | heel 0.000, toe 0.000 | the idle's legs are the bind pose: flat |
| The flat floor, walking, running | the heel down for 69-71 % of a foot's time on the ground, a heel strike (toe up 15 degrees) and a roll off the toes (33 degrees) | a natural gait on the bones (Play 1's clips) |
| The flat floor, the run's stance | the whole sole 3-4 cm **under** the floor (the lowest point -0.039) | the clips' stance pressed it in |
| **The new game's first spot (the Kingsgate shelf, stage 3), facing up the hill** | **heel +0.120 m in the air, toes 0.104 m under the grass** | **the tiptoe** |
| The same spot facing down the hill | heel 0.007, toes 0.231 m in the air | |

The clips and the pose brain put the soles on a flat plane through the actor's origin, and nothing fitted them to the
ground. The Old Kingdom is hills; on a slope (22 degrees at the start) the foot facing uphill buries its toes with its
heel in the air - seen from the game's camera behind him, the legs end in raised heels on the grass: he stands on
tiptoe - and the downhill foot hangs over the ground. On flat ground the bones were never on their toes; the rendered
side views there show the heel set down and the toes off it in the right places.

## 3. What changed: the feet on the ground

`PoseBrainModifier._fit_ground` (`scripts/presentation/pose_brain_modifier.gd`, "MOVE1: the feet on the ground"),
after the planted feet's hold (C3b) in every skeleton update, while the legs walk, turn, stand or brace (`LOCK_LEGS`;
eased in and out at `FIT_RATE`, never during a stamp or the death):

- two rays on the world layer a foot, under its heel and under its toe (`sole_points`): the ground's height under
  each over the actor's plane (at most `FIT_MAX_M`, 0.45 m, either way; a hit steeper than `FIT_MIN_UP` - a wall, a
  cliff - is ignored; the capsule's floor margin and a mesh's facets, under `FIT_DEAD_M` / `FIT_DEAD_DEG`, change
  nothing);
- a foot on or near the ground (its lowest sole point within `FIT_TURN_FADE_M` of the clips' floor) turns with the
  ground - pitched by the two heights, so the crease where the flat meets a slope is followed; rolled by the hits'
  normals; at most `FIT_MAX_DEG` - under the clips' own heel strike and toe off; a lifted foot keeps the clips' turn;
- the ankle is set so the sole's lowest point stands as high over the ground under it as the clips' stood over
  their floor, and never under it (the run's stance had pressed the sole into the floor);
- the pelvis comes down as far as the lower planted foot needs (eased at `FIT_PELVIS_RATE`), and both legs are
  solved to their feet (the two-bone solve the stamp and the twist use).

Standing on flat ground nothing changes. It reads only the world's collision and writes only the skeleton's bones:
presentation, the simulation untouched. Every skinned giant (the player, a rival giant, Harrok) has it.

## 4. Measured after

| Where | After |
| --- | --- |
| The Kingsgate shelf facing up the hill, standing | heel 0.000, toe 0.000 (both on the 22-degree grass; the foot turned 22.7 degrees) |
| There, walking, running, sprinting up it | no planted sole under the grass by more than 0.5 cm (before: the walk's 1.3 cm) |
| The flat floor, standing | heel 0.000, toe 0.000 (unchanged) |
| The flat floor, the run's lowest sole point | -0.008 (before -0.039) |

`tests/slow/test_move1_feet.gd`: on a 20-degree slope at stages 1 and 5, facing up it, down it and across it, every
heel and toe lies within 0.03 m (x k) of it (measured: within 0.003 m facing up or down, 0.021 m across - the
centre line of a sole rolled across a slope); walking up it, no planted sole sinks into it or hangs over it by more
than 0.03 m (measured -0.018 .. +0.017, the crease at its foot included); on the flat floor standing changes nothing
and running presses no sole into the floor (the lowest point -0.000).

`tests/slow/test_c3b_motion.gd` measures a planted foot's slide over the frames its ankle is lowest. With the sole
kept on the floor the planted ankle no longer dips (the slow walk's stance had pressed the sole up to 4.5 cm, stage-1,
into the floor), and the band of 1.5 % of his height over the lowest ankle also took in the last frames of a slow
walk's low swing coming down - a foot in the air, counted as a planted foot sliding (1.10 m/s at stage 8 a quarter of
his speed). The band is 0.6 % of his height now; the rule (within 5 % of his speed + 0.03 m/s) is the same, and the
test now also asserts each foot was measured planted (at least 20 frames a walk, at least one a sprint: a stage-8
sprint's foot stands once in the window). Every case: at most 0.02 m/s.

## 5. Stills

The best pair: the new game's first spot, facing up the hill, at the feet - before (the heel in the air, the toes in
the grass) and after (the sole along the slope). The capture's `m11a_01_idle_50_feet.png` with
`--mode=world --new-game --capture-yaw=180 --capture-preset=appearance_preset.wanderer`, before and after this
package.
