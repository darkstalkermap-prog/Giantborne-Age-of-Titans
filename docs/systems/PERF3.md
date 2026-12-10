# PERF3 — Steady frames: the HUD, streaming, screens, lamps, loading and adaptive quality

A package on `pkg/perf3` from `f6c98f8`. Goal: steady frame pacing in the Web build (Compatibility renderer,
single-threaded wasm, `low` preset) - in towns, forests and fights, as menus open, as groups wake, at the first lamp
and on loading a save. Nothing under `assets/creatures/` was touched. No save format change. One new setting
(**Lower the 3D resolution while the game runs slowly**, `adaptive_quality`, on).

## 1. How it was measured

* **Browser:** the Web build (`tools/build_web.sh`) served locally and driven by Playwright Chromium on SwiftShader
  (no GPU): every `requestAnimationFrame` interval in the walk's window, and the game's own `PERF_RESULT` (idle_ms:
  the engine's process phase per frame, cpu_tick_ms, draw calls). SwiftShader draws a frame in 130-200 ms, so the
  rAF numbers mostly measure the software GPU; the script cost shows in `idle_ms`, and with `--fixed-fps 60` page
  args (one frame of simulation a drawn frame) per frame.
* **Native, headless:** the same scripted walks (`--scenario=world_walk` Millford to Kingsgate, `valley_walk`) with
  `--fixed-fps 60`; per-script `_process` sampling and per-function micro timings in a probe.
* **Native, rendered:** xvfb + llvmpipe at 480x270 to 1280x720: per-category attribution (each category of node
  switched off in turn against interleaved baselines), draw-call attribution (categories hidden in turn), first-light
  timing, and the load of a late save (`tests/fixtures/saves/v3_m17_dgate_stage9.json` continued into the world).

### Browser (Web build, Chromium on SwiftShader, `low`)

The world walk Millford to Kingsgate (stage 3, 640x360, real time). The two builds were run back to back on the same
loaded machine (load average about 7); a second pair on a quieter machine is in brackets.

| | before (f6c98f8) | after |
|---|---:|---:|
| loading to the walk's start | 77.6 s (51.4 s), "starting ring not ready after 8 s" | 56.7 s (59.2 s), ring ready |
| engine idle_ms per frame p50 / p95 / p99 | 9.7 / 18.6 / 23.2 (7.0 / 10.3 / 12.5) | 7.2 / 15.9 / 21.0 (6.5 / 16.3 / 20.6) |
| draw calls p50 / p95 / max | 81 / 186 / 188 (78 / 132 / 186) | 79 / 128 / 132 (79 / 128 / 131) |
| rAF interval p50 / p95 / p99 / max (ms) | 217 / 317 / 433 / 983 (183 / 217 / 267 / 700) | 200 / 317 / 667 / 1017 (167 / 350 / 700 / 1350) |

The same walk with `--fixed-fps 60` page arguments (one simulation frame a drawn frame, 480x270), engine idle_ms
p50 / p95 / p99 / max: before 6.9 / 10.5 / 16.5 / 31.6, after 5.6 / 8.7 / 12.8 / 21.8. The Valley walk (640x360, the
first 90 s): idle_ms 6.5 / 9.2 / 13.1 before, 6.1 / 9.0 / 13.2 after. SwiftShader takes 130-200 ms to draw a frame, so
the rAF intervals measure the software GPU and swing with the machine's load; the script savings are in idle_ms.

### Native, headless (`--fixed-fps 60`, idle_ms per frame p50 / p95 / p99 / max)

| walk | before | after |
|---|---|---|
| world, Millford to Kingsgate (two runs) | 3.59 / 6.20 / 9.62 / 31.2 and 3.64 / 6.14 / 9.40 / 39.6 | 2.91 / 6.22 / 8.32 / 22.4 and 2.88 / 5.01 / 8.19 / 15.5 |
| the Valley walk | 2.86 / 4.76 / 7.56 / 15.8 | 2.43 / 3.92 / 5.92 / 14.6 |

Earlier in the package, on a quiet machine: the world walk's idle_ms 3.79 / 6.68 / 9.96 / 42.5 before, 2.76 / 4.85 /
6.9 / 20.7 after the HUD and grass changes; the streamer's work per frame at most 30.0 ms before (a chunk's props
step re-reading its forges' and waystones' scenes), 8.5 ms after.

### Native, per screen (headless, Millford; the open call, first / later opening)

| screen | before | after |
|---|---|---|
| journal | 114 / 91 ms | 61 / 53 ms |
| pause menu (Esc) | 114 / 50 ms | 82 / 15 ms |
| inventory, map, Giant | 38 / 28, 33 / 28, 40 / 24 ms | 33 / 22, 34 / 27, 23 / 28 ms |

## 2. Root causes and changes

### 2.1 The HUD's per-frame script (commit fcfe2b7)
In a town the HUD's widgets cost more script time than anything else in a frame: the compass 0.5-0.6 ms (it chose
its marks - every place, quest giver and objective in range, sorted - every frame, and the quest objectives under it
were worked out afresh each frame because their memo was keyed on the exact frame, tick and position), the hotbar
0.3 ms (every slot's affordability and reason every frame), the objective marker 0.2 ms (the HUD's keep-out rectangles
every frame), the place marker 0.2 ms (every waystone and forge of the level every frame).
* `Quests`: the objective memo is kept for 3 frames and a 4 m cell of the giant's position; an objective that
  follows a moving actor (an escort, a titan) still reads the actor's live position every call.
* Compass: the marks are chosen when the giant moves 2 m, the flags, quests, leads, pin or growth change, or every
  10 frames; they are placed for the camera's heading every frame and redrawn only when a placed mark moved.
* Hotbar: the full slot refresh every 3 frames and on any change (a flash, a style, the labels); the cooldown shades
  and timers every frame.
* Objective marker: the keep-out rectangles every 6 frames. Place marker: the forges and waystones gathered every
  8 frames, placed every frame.
* A forge's smithy and a waystone's monument scene were parsed again for each one a chunk brought in (`load()`
  returns the cached resource only while something holds it): kept in a static cache now.

### 2.2 The grass field (commit 650b10c)
Crossing into a new 8 m cell made a whole row of new grass cells in one frame (each asks the ground's height and
surface 20-60 times): 4-11 ms; when the cell cache passed its size it was emptied and the whole field made again in
one frame (35 ms). Now at most 4 new cells a frame (nearest first; the new cells lie at the field's faded edge), and
only the cells far behind are dropped from the cache.

### 2.3 Screens (commits 32e8c37, 3930eaf)
* The journal was built three times as it opened (the Giant screen's page switch and its `on_open` each rebuilt it in
  the frame `_ready` had built it): once now. 114 ms to 61 ms natively on its first open, 91 to 53 on later ones.
* The pause menu built its Settings and Controls pages on every Esc (every screen is built anew on open): they are
  built when first shown (or asked for). A later Esc: 50 ms to 15 ms natively.

### 2.4 Lamps: the first fire, forge or titan light (commit f1f8133)
A material lit by an omni light draws with a program of its own. The first lamp near the giant - a settlement's
fire, a forge, the Cinder Titan's brand, the Hollow Titan's knot, the Worldbreaker's heart - made those programs for
the ground, the plants and every part of the giant at once: **6.0 s** for one frame natively with an empty shader
cache (llvmpipe, 640x360) when an omni light first came near the giant at Millford. `TitanWarmUp` shrinks a titan's
lights with his warm model, so his light's programs for the ground and the giant were still made on his first frame
in place (POL2's known 0.43 s Worldbreaker stall). `LightWarmUp` stands an omni light with no energy (it lights
nothing, its programs are made) at the giant, reaching 40 m, for the loading screen's warm-up frames, once a level
per process. The same first light afterwards: **0.30 s** (the rest is what lay outside the 40 m). It adds about 2 s to
a cold-cache load with software GL (24 to 26 s of a 40 s load), nothing on a warm cache.

### 2.5 Loading: the world's starting ring (commit 7a469ad)
The world's loading screen streams the ring of chunks round the giant one slice a frame. Each of those frames also
drew the half-loaded world behind "Loading...", making each new piece's shader programs: with software GL a frame
took up to 21 s, the ring had 8 frames in 35 s and "the world's starting ring was not ready after 8 s" was logged
on every load; play then began with the ring still streaming. The 3D view is not drawn now while the ring streams in
and the audio and navigation get ready (`Main.hide_3d_while_loading`); the warm-up's frames draw the finished level
as before (that is where the programs are meant to be made). A load left early (back to the title) draws 3D again.

Loading the stage-9 save (`tests/fixtures/saves/v3_m17_dgate_stage9.json`) into the world with software GL
(xvfb + llvmpipe, 1280x720), from start to the first frame of play:

| | before | after |
|---|---|---|
| empty shader cache | 42.7 s; the ring not ready at the 8 s limit (11 frames drawn behind "Loading...", up to 15-21 s each) | 41.1 s; ring ready 0.5 s after the level was built (53 frames) |
| shader cache from earlier runs | 19.2 s (the ring ready at 12.9 s) | 13.0 s (the ring ready at 5.1 s) |

The rest of a cold load is the warm-up frame that makes the level's programs (24-26 s with software GL at 1280x720:
that is its purpose - the first frames of play no longer make them). With the CPUs shared the old ring wait
multiplied with the machine's load (the parallel package's 3 minutes).

### 2.6 Waking groups (commit c94ede0)
An encounter that wakes spawned two members a tick; after a slow frame the catch-up ticks spawned two each (18-33 ms
frames natively). One a tick now: an eight-strong group still stands up within 0.13 s.

### 2.7 Adaptive quality (commits 7a469ad, 4ee020a)
`AdaptiveQuality` (a runtime node of the Valley and the world, `LevelRoot.RUNTIME_NODES`) times the frames of play
(wall clock; not while paused, loading or unfocused, nor the first 6 s of a level) in 2 s windows. Two windows in a row
with a median frame over 41.7 ms (under 24 frames a second) take the 3D view's resolution one step down: 85 %, 72 %,
60 % of the preset's (`LevelRoot.set_adaptive`; the HUD and text stay sharp). A step whose next window is not at least
7 % faster is taken back and no other step is tried in the level (slow frames from scripts or draw calls are not
helped by fewer pixels). Eight fast windows in a row (median under 20 ms) undo a step; a step undone that is slow again
within 30 s waits twice as long next time. Headless runs never step. Each step is noted in the frame recorder (Send a
report). A first version also switched the sun's shadows off as a last step: in the Web build that made every visible
material's programs again (a 3.4 s frame on SwiftShader), so the shadows are left alone.

Setting: **Settings > Advanced (under "Show frame rate"): "Lower the 3D resolution while the game runs slowly (the text
stays sharp)"** (`adaptive_quality`, on by default). Off: the preset's full resolution at once. Still:
`after_settings_advanced.png` of the package's stills.

## 3. Tests

* New `tests/integration/test_perf3.gd`: the journal is built once an opening; the grass field makes at most
  `NEW_CELLS_PER_FRAME` cells a refill and keeps its near cells when the cache is trimmed; the smithy and monument
  scenes are read once; the lamp warm-up (no energy, no shadow, at the giant, once a level, inside the loading
  screen's frames); the loading screen draws no 3D until the warm-up and gives it back when left early; adaptive
  quality's steps (down on slow windows, a step that did not help taken back and none tried again, back up after fast
  windows, never below its floor, the sun's shadows untouched, off at once with its setting, not headless, not while
  paused); the pause menu's
  pages built when first shown.
* Changed `tests/integration/test_followup_fixes_p17a.gd`: one member a tick (was two): three wolves over three ticks.
* Changed `tests/integration/test_fps1_frame_rate.gd`: the adaptive quality row now follows the frame-rate row.

## 4. Known limits

* `tests/gate/test_world_build`'s static draw-call budgets stay at 48 / 75 (measured 46 / 72 at the Great Pines and
  the woodcutters' camp). Draw-call attribution in Millford (139 draws at `low`): the chunks 36, the sun's shadow
  pass 22, the HUD 21, the giant 9, the townsfolk 6. The tree-heavy views draw each chunk's pines and saplings as two
  surfaces (bark, cards) in both passes. The way down, not done here: the world's near trees casting their shadow
  through a one-surface hull twin on `low`, as the Valley's do (`tree_shadow: "hulls"`) - it needs new shared hull
  meshes from the nature builder.
* The first lamp outside the warm light's 40 m (another region's ground, a building's material) still makes its
  programs when first lit.
* SwiftShader frames are bound by the software GPU; the per-frame script savings show in the engine's idle time,
  not in its rAF intervals.
