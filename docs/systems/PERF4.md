# PERF4 — The town's frame: the main thread's work in and around towns

A package on `pkg/perf4` from `bb805c1` (build m19, after PERF3, before TOWN1's merge into play). Goal: a smooth frame
rate in and around towns in the Web build. The owner's report from Millford (Chrome on Windows, a desktop GPU, the
browser's single thread): 24-38 frames a second, frames of 27-43 ms of which the engine's process phase 30-54 ms and
physics 3.5-11 ms, with only 80-240 draw calls; paused, 60 frames a second. The frame was held up by the game's own
work on the main thread, not by the drawing. Nothing under `assets/creatures/` was touched. No save format change. No
new setting: the adaptive quality's new rule lives under its existing setting.

## 1. How it was measured

* **Native, headless, per system:** a probe (`-s` script, not in the repository) boots the world at a checkpoint
  (`--new-game --start=<checkpoint>`, the people's skinned layers on), waits for the loading gate and 240-300 frames
  of settling, then over 600-900 uncapped frames measures the frame interval and the main thread's CPU time (from
  `/proc`). In its attribution mode it takes over every scripted node's `_process` / `_physics_process` and replays
  `Sim.step` itself, timing each script, each actor kind and each Sim hook; in another it switches whole categories
  off (the HUD, the Sim, the people's rigs, the titan, ...) against interleaved baselines; per-function timings came
  from temporary timers inside the suspects.
* **Before / after:** the base commit's tree extracted beside the worktree and the two run in turns (base, current,
  base, current) at each spot, so the machine's load (which moved the same run between 5.7 and 9.7 ms during the
  package) falls on both alike.
* **Screens:** the probe opens the shrine screen, the level-up card and the Giant screen in Millford and times the
  open call and the next frames, first and later opening.

The browser runs the same scripts 3-5x slower (single-threaded wasm), and at 30 frames a second it runs two physics
ticks a frame, so every millisecond of Sim work counts twice there.

### Native, headless (frame ms mean / p50 / p95, main-thread CPU ms per frame)

Base and current run in turns, two pairs a spot, 900 frames after 300 of settling, the people's skinned layers on
(same people and foes on both sides). The machine was slower during this final round than earlier in the package (the
base's Millford run was 6.3 ms then): the ratio is the figure to read.

| spot (people skinned / instanced or dormant, foes) | before (bb805c1) | after | change |
|---|---|---|---:|
| Millford, the checkpoint (10 / 1, 3) | 8.84 / 8.52 / 12.85, 8.52 and 8.58 / 8.31 / 11.98, 8.27 | 5.84 / 5.65 / 8.50, 5.60 and 5.33 / 5.06 / 7.57, 5.08 | -36 % |
| Millford, the market (-306, 705; 8 / 8, 7) | 7.83 / 7.53 / 11.57, 7.68 and 7.80 / 7.55 / 11.57, 7.63 | 5.14 / 4.97 / 7.54, 5.01 and 5.33 / 5.05 / 8.09, 5.24 | -33 % |
| Brannock, the checkpoint (12 / 5, 8) | 7.48 / 7.03 / 11.36, 7.41 and 6.96 / 6.79 / 8.99, 6.93 | 5.46 / 5.23 / 8.14, 5.42 and 5.38 / 5.20 / 8.14, 5.31 | -25 % |
| a quiet spot, Shepherd's Watch (4 / 0, 4) | 6.21 / 6.15 / 8.64, 6.16 and 6.29 / 6.20 / 8.77, 6.19 | 4.18 / 4.09 / 5.79, 4.14 and 4.35 / 4.23 / 6.14, 4.28 | -32 % |

Earlier, on the quicker machine, Millford's market measured 6.05-6.68 ms before and 4.38-4.55 ms after the first two
commits; in the browser (3-5x) that is roughly 18-33 ms of the main thread a frame before and 13-23 ms after, before
the drawing.

### Native, per screen (headless, Millford; the open call + the next frame, ms)

| screen | before, first / later opening | after, first / later opening |
|---|---|---|
| shrine | 231.8 + 25.1 / 49.1 + 5.8 | 30.7 + 16.6 / 23.9 + 3.6 |
| level-up card | 37.1 + 17.7 / 8.6 + 4.2 | 11.3 + 18.1 / 7.5 + 5.2 |
| Giant screen | 43.2 + 15.4 | 36.6 + 13.9 |

The shrine's first opening, about 0.7-1.2 s in the browser before, is now mostly the frame that lays it out; a later
opening is half what it was. The level-up card's first opening lost its script loading; its later openings were
already short.

## 2. What the town's frame was made of

In Millford at the base commit the scripts of a frame took about 3.6 ms natively in process and 1.7-1.8 ms in the
Sim (per tick): the HUD's widgets (the compass 0.6, the quest-giver marks 0.29, the objective marker 0.26, the place
marker 0.20, the aim indicator 0.18, the HUD itself 0.36, the quest tracker), the people's rigs (0.57 for 9-11 skinned
people) and the giant's rig (0.34), the titan's rig (0.19); in the Sim the giant (0.44), the civilians (0.27), the
quests' post-resolve hook (0.25), the encounter director (0.21), the titan (0.15) and the soldiers (0.14). A quiet
spot away from any town cost only about 1 ms less than Millford: the per-frame work was spread over the whole game,
and the town added people, marks and actors on top of it.

The things that were wasted:

* **The quest objectives were rebuilt every 3 frames** (about 1.5 ms each rebuild natively: every quest's current
  objective, the tracked one and the leads), and the memo's key changed every 6 frames anyway (its two clocks turned
  at different frames); the tutorial director read every prompt's conditions every tick.
* **The compass worked out the level's quest marks twice a second** whether anything had changed or not, and placed
  every mark again each frame with the giant and the camera at rest; the quest-giver marks looked through every
  interactable on the same clock.
* **Every HUD widget redrew each frame** (`queue_redraw`) whether what it drew had moved or not.
* **Every skinned person posed every frame** wherever it stood (only the ones wholly out of view halved).
* **The encounter director looked at all 79 encounters of the world every tick** for the 5 active ones.
* **Every person and soldier standing still ran `move_and_slide()` every tick** (half of a civilian's Sim cost).
* **The shrine screen built and refreshed all seven tabs on opening**, three of which have no button since GROW1, and
  loaded their scripts the first time (273 ms natively for the first opening, 50 ms after).

## 3. Changes

### 3.1 The quests count their changes (322b857, b570afb)
`Quests.state_revision` moves on whenever the quests are marked for evaluation (`_dirty`: a flag, an area, an item,
a death, the growth, the level). The objective memo is dropped at once on any such change, so its clock is only a
backstop: `MEMO_FRAMES` 3 to 15, with one clock of frames and ticks together; the key is worked out once a frame;
during a rebuild each quest's objective is worked out once. The hunt objective is kept with the same key. Moving
markers (`refresh_positions`) drops the kept objectives. The evaluation backstop runs every 20 ticks (was 10); the
tutorial director runs each tick while a prompt shows or an event waits, at once on a change, else every 6 ticks, and
reads its flag lessons only on a change.

### 3.2 The marks wait for a change (322b857, 9839421)
The compass's quest marks are worked out again only when `state_revision` or the level changed (at most every
`QUEST_FRAMES`) or every `QUEST_REFRESH_FRAMES` (300) anyway; its marks are placed again only when they were chosen
again, the view turned or the giant moved 5 cm. The quest-giver marks recheck on a change, a new interactable, the
giant moving 6 m, or every 90 frames, and redraw only when what they draw changed.

### 3.3 The HUD redraws on change (322b857)
The objective marker, the place marker, the aim indicator and the quest-giver marks redraw only when their drawn
signature changed; the HUD's resource bars are set only when the pools changed; the hotbar's full pass every 8
frames (was 3; a press, a slot change or a cooldown still shows at once); the aim indicator's plan every 6 frames
(was 3); the quest tracker fits its panel only when its lines changed; the tutorial prompt's text only when its
prompt, device or style changed (or every 20 frames). The place marker skips places far beyond its range when it
gathers them, and keeps the reserved marks for 6 frames.

### 3.4 People pose by distance (322b857)
A skinned person in view poses every frame within 16 m of the camera, every second frame to 32 m, every third to 56 m
and every fourth beyond (x the square root of the giant's distance scale), the skipped frames' time carried over so
its clips keep their clock, the people at a lower rate spread over the frames by their instance. A person acting
(striking, bracing, falling) or held poses every frame wherever it is; out of view at least every second frame (P64b,
as before). The titan's rig, beyond 110 m from the camera, with his brain unaware and no action under way, poses every
second frame.

### 3.5 The Sim (322b857, 9839421, cc57dbe)
* The encounter director keeps the list of its active encounters (made again when any encounter's state changes:
  `Encounter.serial`) for the alerts it shares every tick, and the brains of its members.
* A civilian or an enemy standing still on the floor (no velocity at all, not moved since its last slide) slides only
  every 10th tick (`REST_SLIDE_TICKS`); a push, a step, a knock or a teleport slides at once, and the floor going from
  under it is noticed within 10 ticks. In Millford the civilians' Sim cost halved (0.35 to 0.17 ms a tick), the
  soldiers' and the titan's fell by a quarter.
* The giant's grab cache lives 6 ticks (was 3); his interact check reads the distance before the visibility.

### 3.6 The shrine and the level-up card (21467c2)
The shrine screen builds a tab without a button of its own (Loadout, Attributes, Talents) only when it is shown or
asked for (`tab()`); a refresh skips the tabs not built yet (they read everything when they are). The scripts of the
shrine screen and its tabs, the level-up card and the Giant screen are loaded behind the loading screen
(`ScreenStack.warm_scripts`), not on the frame the screen first opens.

### 3.7 Adaptive quality notices a CPU-bound frame (322b857)
Each frame's logic - from the first physics tick or process callback to the last process callback, the drawing
coming after it on the browser's one thread - is timed beside the whole frame. A slow window whose median logic is 60 %
of its median frame or more is CPU-bound: no resolution step is taken for it, and a step already taken is undone at
once (the player's chosen picture back); the windows judged CPU-bound are counted and noted in the frame recorder
(the pause menu's report carries them). Slow windows held up by the drawing step down as before.

The report's "quality low, scale 0.93" did not come from the adaptive quality: the report's settings show
`graphics_quality_web` never chosen (""), so the web build ran its default preset, `low` (Play 1; the saved
`medium` is the desktop's setting), and the 0.93 is the preset's `max_3d_mp` cap on a large window. Both are kept.

### 3.8 The chimney smoke
TOWN1's smoke is one `CPUParticles3D` a town: 56 particles in Millford, 112 in Brannock (7 a smoking chimney). The
particles' update is a few tens of microseconds natively, a fraction of a millisecond in the browser, and the whole
town's smoke is one draw call; it was left as it is (a GPU particle system in the Compatibility renderer would trade
that for a transform-feedback pass a frame). Its setting ("Chimney smoke in towns") turns it off.

## 4. Tests

* New `tests/integration/test_perf4.gd`: a skinned person's pose rate by its distance and the giant's scale; the
  titan's far pose rule; the quests' revision (a flag moves it, the same value does not, the tutorial follows at once,
  moved markers drop the kept objectives); the director's list of active encounters follows their states; a soldier at
  rest skips its slide for up to 10 ticks, slides at once when knocked, falls at once when set in the air; the adaptive
  quality keeps the picture for CPU-bound windows, gives a step back on one, still steps down for windows held up by
  the drawing; the shrine builds a tab without a button only when it is shown or asked for; the screens' scripts are
  loaded once, from the level's build.
* No existing test's expectation changed.

## 5. Known limits

* The frame's remaining work is spread thinly over many scripts (the giant's rig and motor, the HUD's widgets, the
  encounter director's half-second update of about 1 ms natively); none of it alone is large.
* The browser's numbers were not measured here (the Web build is made by the lead after merging); the native numbers
  and the 3-5x factor are the estimate.
