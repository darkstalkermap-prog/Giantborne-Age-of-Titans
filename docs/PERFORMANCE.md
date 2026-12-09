# Performance: budgets, tools and results

Giantborn's performance budgets (spec section 16, plan §5.4), the tools that measure them (P14),
the numbers measured in the development container, and the runs only the owner can do. Container
numbers are **indicative only**: the container has no GPU, its CPU is shared with other work, and
it runs debug builds. Real frame times and GPU times are **NOT RUN** until the owner runs the
reference-PC commands below.

## Budgets

| Budget | Value | Where it is measured | Status |
| --- | --- | --- | --- |
| Frame time | p95 <= 16.7 ms, p99 < 33.3 ms at 1080p, `--graphics=low` (spec) | Reference PC, exported build: owner | **NOT RUN** |
| GPU render time | Reported separately from CPU (spec §16) | Reference PC: owner. The container has no GPU (software rendering only) | **NOT RUN** |
| Sim CPU per tick | p95 <= 8 ms in the stress route and the Valley | Container (indicative) and PC | Container: 4.88 ms (stress), 3.37 ms (Valley walk): **met**; after P17b 3.72 ms (stress), at most 6.37 ms in every run of the final balance matrix (three runs at once) and 5.77 ms over the 30-minute run: **met**; P18 on the final code 3.69 ms (stress) and 5.40 ms over the 30-minute run: **met**; P24b's unreachable chase (20 humans chasing a giant in deep water, the throttle and the query budget) 3.9 ms: **met**; P39 (M9, plan §6.3; "The M9 performance captures (P39)", nothing else running): the world walk through every region at stage 6 5.81 ms headless, the formation stress with its two engines 4.58 ms, the unreachable chase again 3.20-4.44 ms: **met**; the novice's nine campaign runs (two at a time) 6.0-9.6 ms a run, by region at most 7.3 ms in the Crownmarch, 6.0 in the Greywood and 7.0 in the Stonehold (**met**) and in the Aldmere March 10.8-11.3 ms in the war camp's sabotage and 9.3 ms in the Iron Regiment's battle (**not met**); the M9 confirmation on the merged code (W23, "The M9 confirmation"): the walk 5.89 ms, the formation stress 4.39 ms, the chase 3.32-3.33 ms (**met**), the matrix's 21 runs (three at a time) 6.4-10.6 ms a run, by region the median run 7.5 ms in the Crownmarch, 6.0 in the Greywood, 7.7 in the Stonehold (**met**) and 9.8 ms in the Aldmere March, the war camp's sabotage 11.2-12.5 ms (**not met**) |
| Draw calls | <= 250 in any Valley view | PerfProbe, `--scenario=valley_walk`, rendered; `tools/draw_call_probe.tscn` (the static world) | P17b (container, software GL): the static world at most 93 per view at `low` and 221 at `medium` (was 402 / 584): **met**; with enemies in view the walk's p50 is 256 and its largest view 656 at `low` (was 608 / 1,354): **not met** while about five or more full-rig enemies are in view (about 33 draw calls each; see "Draw calls after P17b"). After P22, re-measured at the M6 gate: the walk's p50 201, p95 251, max 268; the largest view of five districts 253-268: **not met by 3-18 draw calls** (a measured miss: "Draw calls at the M6 gate"). After P27 (the HUD batched: about 10 draw calls a view instead of about 120): the walk's p50 93, p95 143, max 154, every view at least 96 under: **met** ("Draw calls after P27"). LOOK6 (the sun's shadows back on `low`, one split): the walk's p50 125, p95 165, max 192: **met** ("LOOK6"). P39 (M9, the world, `low`): the world walk through every region at stage 6 p50 40, p95 63, max 91; the formation stress (40 members, two engines and their crews) p50 63, max 100 (the same in both capture sets): **met** |
| Distant actors | Tier 2 shows a one-box proxy | P04 test; the Valley walk's LOD comparison | Met: every distant member shows its proxy at tier 2 |
| Active combatants | <= 12 (the director's budget) | P10a tests; P17a bot invariant | 12 in the stress route (its own spawner) and in the Valley walk; the M9 confirmation's world matrix: at most 12 in 14 of 21 runs; 13-17 for at most 0.35 s in the six conqueror runs and 16 for 43.6 s in one mixed run, when a faction turned hostile with its members already in the world (the director's rule; no counted member spawned at the cap) |
| Valley load | <= 3 s headless, <= 6 s web | P10b slow test; P18 browser | Headless about 0.3 s (P10b); web in a real browser **NOT RUN**. P18, Chromium with software WebGL on the container's shared CPU (indicative only): New Game to the first checkpoint stored in IndexedDB 14.2 s |
| Navmesh files | <= 100 KB each | P10b test | Met (15-19 KB); the streamed test world's (P24b) 0.9-16 KB each |
| Path queries (P24b) | <= 8 a tick per level (`nav_query.queries_per_tick`); chases capped at 120 m, the bot and the director at 300 m, unlimited polygons; tier-0 re-paths at least 6 ticks apart and only after the goal moved 2 m (plan §2.8) | `tests/slow/test_unreachable_chase.gd` | At most 8 re-paths in a tick (twenty asking at once served 8, 8, 4), never two of one agent closer than 6 ticks without a failure: **met**. P39: the same test three times, at most 8 a tick; the world walk through every region (AI on) p95 1, at most 4 a tick; the novice's nine campaign runs p95 1, at most 6-8 a tick: **met** |
| Navigation readiness (P24b) | Deterministic runs: a chunk ready one tick after its last region add; world walks with AI identical run to run (decision 13) | `tests/integration/test_nav_maps.gd`; `tests/gate/test_world_determinism.gd` | One tick in every run; two traced world walks identical (with async iterations on they part by two ticks): **met** |
| Web `.pck` | <= 4 MB packed at P18; since decision 8 the milestone's budget for the shipped pck (7.5 MB to M6, 21 MB at M7, 23 MB at M8 and M9, 26 MB from M10: the owner's answer 1, plan M10 §0.6), in parts of at most 15 MB | P18; `tools/build_web.sh` (fails over the budget since the M7 polish) | P18 **met**: `index.pck` 2,356,808 bytes, 1,260,098 gzipped, 1,680,132 as shipped (gzip + base64). The 0.8.0-m8 release (its patch, lane m8r) **met**: 17,457,348 bytes, 12,998,617 gzipped, 17,331,492 as shipped (16.53 MB of 23 MB) in two parts of 8,665,746 ("The 0.8.0-m8 release"). The M9 confirmation's release build (the merged W23) **met**: 17,567,168 bytes, 13,106,092 gzipped, 17,474,792 as shipped (16.67 MB of 23 MB) in two parts of 8,737,396 ("The M9 confirmation"). The 0.10.0-m10 release **met**: 25,841,308 bytes, 17,689,852 gzipped, 23,586,472 as shipped (22.49 MB of 26 MB) in two parts of 11,793,236 ("The 0.10.0-m10 release"). The 0.11.0-m11 release **met**: 26,739,748 bytes, 18,434,864 gzipped, 24,579,820 as shipped (23.44 MiB of 26) in two parts of 12,289,910 ("The 0.11.0-m11 release") |
| Streaming work (P24a) | <= 4 ms a frame, every step under about 3 ms (plan §5.3) | `--scenario=world_walk` on the test world (`tests/slow/test_world_walk.gd`); the web stream check | Desktop at 16 m/s: p50 0.9, p99 3.5-3.9 ms (up to 6.5 while another agent's runs loaded the cores), max 4.4 ms; the heaviest steps 3.2 ms (the terrain mesh) and 3.5 ms (a town part): **met** (container, indicative). Web: p99 9.2 ms walking and 17.9 ms at 16 m/s (Chromium with software WebGL on loaded shared cores; every step's mean is under 3 ms, the peaks are the main thread preempted): **not met in this container**; real browsers **NOT RUN** |
| Loaded margin, thrash, chunks (P24a) | >= 200 m to unloaded ground at 16 m/s; 0 reloads walking a border; <= 25 loaded | the same | 254.9 m, 0 thrash, at most 15 loaded (16 m/s, 2.9 km); 20 border walks load each chunk once: **met**. P39, the real world's tour (5,555 m at 16 m/s, every region, 25 seams): 250.3 m, 0 thrash, at most 16 loaded; the novice's nine campaign runs 253.9-254.9 m, 0 thrash: **met**; the M9 confirmation (the merged code): the tour 250.3 m, 0 thrash, at most 16 loaded; the matrix's 21 runs 252.7-255.3 m, 0 thrash: **met** |
| Static world draw calls, streamed (P24a) | <= 40 per view at web `low`, and <= 25 more for breakable houses in a settlement view (plan §5.3) | Xvfb viewpoints on the test world | At most 35 static plus the 8 breakable houses at `low` (`medium`: at most 127 with shadows): **met** on the test world; P25 and the region packages re-measure the real one |
| Web frames while streaming, with gameplay (P24a) | worst <= 45 ms, p99 <= 25 ms (indicative) | `tools/web/stream_check.mjs` on the `Web (test)` build | Chromium with software WebGL on the loaded container: page frames p50 433 / p99 1,733 / worst 4,350 ms walking at 1280 x 720 (250 / 1,683 / 3,633 ms at 640 x 360, 16 m/s): **not met (software rendering)**; the walks finished with 251.6 m and 246.9 m of margin, 0 thrash and 0 console errors while running. Real browsers **NOT RUN** |
| World data (P24a, P24b) | <= 5.0 MB: chunks, navmeshes, index, map, skyline, chunk scenes (decision 8) | the test world's files, extrapolated to 64 chunks | Without navmeshes (P24a): the test world 308,965 bytes; extrapolated to 64 chunks about 1.1 MB (chunks 0.91 MB with the border chunks at their share). The navmeshes (P24b: three lean layers and the gate regions, 29.2 KB a chunk): 467,751 bytes for the test world, about 1.55 MB for 64 chunks (the border chunks' rim halves have none). Together about 2.65 MB, about 3.0 MB with P25's map image: **on track** |
| World data (P25: the real world) | <= 5.0 MB (decision 8) | `tests/integration/test_world_data.gd` (the files) | **2,390,369 bytes: met** (chunk data 0.83 MB, navmeshes 0.93 MB, structures 0.14 MB, props scenes 0.19 MB, skyline 0.15 MB, index 68 KB, map 52 KB); the release pck's world share 2.37 MB (24.6 %) |
| Map picture (P25) | <= 300 KB, 1,024 x 1,024 (plan §3.8) | `tests/integration/test_world_data.gd` | 52,433 bytes: **met** |
| Static world draw calls, the real world (P25; M8 gate, F27) | <= 40 per view at `low` (plan §5.2: any view - "P25 and the region packages re-measure at the viewpoints"; §3.8: the shelf and the settlements) | `tests/slow/test_world_build.gd` (Xvfb, `tests/support/world_draw_probe.gd`: the shelf, the six settlements and, since the M8 gate, the M8 regions' ten places) | P25: at most 33 (Skarn; the shelf 30, Hollowmere 31, Brannock 28, Millford 27, Fort Aldmere 23, Harrok's Hall 19), with the giant in view 8 more: **met**. The M8 gate's review found the M8 places at up to 59 (nine of ten over 40; P35 had recorded its own as a known gap, P36 none), **not met**; after the gate's merge pass (lane m8p) all seventeen views draw at most 40 - the great pines, the sunken vault and the Mere of Kings at 40 exactly, Ballista Ridge 30, the war camp 26 -: **met** ("The M8 gate, lane m8p") |
| Streaming work, the real world (M8 gate, F26) | <= 4 ms a frame, every step under about 3 ms (plan §5.2); P39's worst work frame <= 12 ms headless (§6.4) | the review's stage-6 walk from Aldmere to the Stonehold, carried at 16 m/s (headless, deterministic streaming); `stream_check.mjs --world` on its route at 8 m/s (the release build) | Before the gate: `props_dep` steps (a chunk's first load of a script or shared scene its props need) of 10.3-17.6 ms headless and 41.7 ms on the web, the worst work frame the same: **not met**. Since lane m8p the world's preload list loads them behind the loading screen (155-187 ms headless): no `props_dep` step during play, the worst work frame 4.0-4.6 ms headless (the heaviest step a props part's load, 2.4-3.1 ms): P39's 12 ms **met**, the 4 ms a frame within 0.6 ms; on the web (the review's Stonehold route, SwiftShader, indicative) no `props_dep` step either and the worst work frame 6.6 ms (was 41.7; the heaviest step a props part's instancing) ("The M8 gate, lane m8p"). P39's tour through every region at stage 6 ("The M9 performance captures (P39)"): headless p50 0.52 / p99 6.91 / max 12.48 ms (the first set 17.72), the max a `props_load` (a large text props part's parse; exports ship binary scenes): P39's 12 ms **not met headless** (by 0.5 ms), 4 ms not met; rendered, with the loads on the loader thread, p99 4.24 / max 6.77 ms (the first set 4.60): **not met** (4 ms). The novice's nine campaign runs: worst work frames 19.0-41.0 ms headless (two runs at a time): **not met**. The M9 confirmation (the merged code, "The M9 confirmation"): the tour headless p50 0.51 / p99 6.97 / max 12.19 ms (a `props_load`): 12 ms **not met** by 0.2 ms; rendered p99 4.12 / max 4.77 ms: **not met** (4 ms); the matrix's runs (three at a time) 17.9-33.9 ms: **not met** |
| The giant's Web share (M10, P41; plan M10 §2.12) | M10's files (`assets/giant/`, the giant's shaders and scenes) <= 4.6 MiB shipped; the floor's <= 2.9 MiB | `tools/build_web.sh`'s `GIANT_SHARE` line (it fails over the cap: the budget less 18.4 MB); `tools/giant/build_giant.py --budget` (an estimate) | P41's test export (W25): **2,768,912 bytes shipped, 2.64 MiB** (22 files, 4,292,544 raw), the pack 20,280,372 bytes shipped (19.34 MiB of 23) in two parts of 10,140,186: **met**; no `tex_hi/` file and no manifest in the pack ("The giant's assets (P41)"). From P45 on the Web pack keeps `tex_hi/` and the cap is 7.6 MiB at the 26 MB budget; the 0.10.0-m10 release: **5,845,364 bytes shipped, 5.57 MiB** (33 files, 8,058,899 raw): **met** ("The 0.10.0-m10 release"). The 0.11.0-m11 release (the cap still 7.6 MiB at `-m11`): **6,726,120 bytes shipped, 6.41 MiB** (84 files, 8,872,395 raw): **met** ("The 0.11.0-m11 release") |
| The giant's draw calls and primitives (M10, P41; plan M10 §2.12) | The fullest look (the warrior: tunic, jerkin, belt, bracers, boots, long hair, full beard) <= 13 draw calls at `low`; <= 55,000 primitives at 4 m and <= 4,000 beyond 120 m | P41 (counted from the index and the imported LODs); P45 (rendered) | P41: 12 meshes of one surface each and 47,630 triangles at full detail (the chieftain 12 and 45,126): **met**; beyond 120 m (the LOD whose error projects under a pixel) 2,078 at 1280 px wide: **met**, 4,802 at 1920 px until about 151 m: **not met** (the long hair's second LOD). **The M10 gate measured it in the engine** (a far camera on `giant_model.tscn`, the warrior outfit, long hair and full beard: 12 draw calls at every distance): at 1920x1080 43,402 primitives at 4 m (met), **4,118 at 121 m and at 130 m**, 3,822 at 151 m, 1,820 at 200 m - 118 primitives (3 %) over between 120 and about 150 m: **not met at 1080p, accepted** (the game's camera never stands 120 m from the player's giant; coarsening the hair cards' last LOD is M11's); at 1280x720 41,098 at 4 m and 1,854 at 121 m and 130 m: **met**. **After the gate's hair changes** (LC-6: the long hair's inner cards lost a point each to pay for the hairline's fringe, 5,880 triangles against 5,920) the same probe reads 43,362 at 4 m, **3,920 at 121 m and at 130 m**, 3,816 at 151 m and 1,800 at 200 m at 1920x1080: **met**; 1,834 at 121 m at 1280x720: **met** |
| Repository growth and the giant's regeneration (M10, P41) | <= 25 MB for M10's assets and inputs; `check.sh --giant` <= 6 min and `--giant-full` <= 25 min at 2 threads | P41 | 12,972,626 bytes in 194 new files (6.95 MiB in git; the vendored CC0 subset 6.77 MB, the generated files 5.89 MB): **met**; `--verify --skip-bake` 72 s, `--verify` 223 s (other runs on the machine): **met** |
| The people's Web share (M11 Part C, P59; plan M11 §2.12) | `assets/people/`, `assets/creatures/`, their shaders and scenes <= 12.0 MiB shipped from 0.13 (planned about 10.2) | `tools/build_web.sh`'s `PEOPLE_SHARE` line (it fails over the cap from `-m13`); `tools/giant/build_people.py --budget` (an estimate) | P59's Web export judged as 0.13.0-m13 (six roles, 17 variants, six atlas sets, the clips, the gear; the moved notables and riders and the creatures not yet): **6,409,624 bytes shipped, 6.11 MiB** (53 files, 5,641,743 raw): **met**; a variant about 274 KB and an atlas set about 273 KB shipped; the pack 36.41 MiB of 44 ("The people's assets (P59)"); P63's would-be 0.13 export with the brutes, the wolf and the horse's close-up pass: **9,843,688 shipped, 9.39 MiB** (100 files; P61 6.74), the pack 39.88 MiB: **met**, 2.61 MiB to spare (`docs/systems/P63.md` §5). P59b (eight roles, 27 variants, the horse): **8,910,408 bytes, 8.50 MiB: met**; a variant about 210 KB; the pack 38.98 MiB ("The people's first look pass (P59b)"). P65a (the wolf, the brutes, the saddle and the faces reworked; 116 files): **11,437,388 bytes shipped, 10.91 MiB: met**, under the 11.6 MiB the look pass may use; the pack 41.40 MiB (`docs/systems/P65a.md` §5). **The `0.13.0-m13` release: 11,794,708 bytes shipped, 11.25 MiB of 12.0 (117 files, 11,099,811 raw): met**; the pack 41.87 MiB of 44 ("The 0.13.0-m13 release") |
| The people's regeneration and repository growth (M11 Part C, P59) | `check.sh --people` <= 6 min, `--people-full` <= 45 min; Part C's repository growth <= 30 MB, of which added CC0 targets <= 4 MB. The growth is the working tree's: the sum of the tracked files' sizes against the `0.12.0-m12` tag (git's packed objects are smaller) | P59; the release (P66): `git ls-tree -r -l` summed at each commit | P59: `--verify --skip-bake` 26 s, `--verify` 26 s, `--people` about 30 s in all: **met**; the generated files 9.53 MB and the added targets 3.83 MB: **met**. **At `0.13.0-m13`** (Gate C's merge `b808eef`): the generated files of `assets/people/` and `assets/creatures/` 16,437,370 bytes (16.44 MB, 57 files without the `.import` and `PROVENANCE.md` files), the added CC0 targets 3,874,136 bytes (3.87 MB, the 88 files of `tools/giant/mpfb2/PEOPLE.sha256`), the tree's growth since `0.12.0-m12` 21,507,350 bytes (21.51 MB; with this release's screenshots and documents see "The 0.13.0-m13 release"): **met**. The release's `--people` and `--people-full` timings: "The 0.13.0-m13 release" |
| A person's draw calls (M11 Part C, P60; plan M11 §2.12) | skinned at most 3 and one shadow draw a cascade; a crowd one call per role, pose and level | `tests/slow/test_people_render.gd` (rendered probe) | a skinned soldier 2 (the body, the sword), its shadow the body's; forty as a crowd: one body set and one sword set: **met** ("The people in play (P60)") |
| People skinned at once (P60) | at most 16 (`PersonRig.MAX_SKINNED`) | `test_people_render`, `test_crowd_renderer`, PEOPLE_STATS' `skinned_max` | **met** (16 of 18 near the giant; the formation stress's PEOPLE_STATS within the cap) |
| A formation of 40 at 30 m, primitives (P60, P64) | at most 95,000 | `tests/support/people_probe.gd` | 16 skinned + 24 crowd: 48,111 with the view (floor, giant); 40 as a crowd: 16,012: **met** |
| The people's CPU a frame, 16 skinned and a crowd of 40 (P60, P64) | native at most 0.6 ms, Web at most 2.5 ms | the probe and a headless bench (P60); `people_check.mjs` (P64) | about 1.3 ms here (the editor binary, llvmpipe, a shared machine): **not met here**; the release export on the reference PC and the Web: **NOT RUN** (P64) |

## The tools

### PerfProbe (`scripts/debug/perf_probe.gd`)

A node that samples every simulation tick and every rendered frame, then prints one line
`PERF_RESULT {json}` with, per metric, `n`, `p50`, `p95`, `p99` (nearest rank), `min`, `max` and
`mean`. The first 60 ticks (level start-up) are left out.

| Metric | Per | What it is |
| --- | --- | --- |
| `cpu_tick_ms` | tick | The whole physics tick, timed from inside: from the probe's own physics callback (it runs first, before `Sim`) to the next one or to the start of the frame's idle step: `Sim.step` (actors, hooks, hit resolution, statuses), every other physics callback (movement, the debris pool) and the physics server step (Jolt). **This is the "Sim CPU per tick" of the budget.** |
| `sim_ms` | tick | `Sim.step` alone. |
| `idle_ms` | frame | The frame's `_process` callbacks (HUD, camera, presentation). |
| `frame_ms` | frame | The real frame delta; `N/A` under `--fixed-fps` (every delta is the same). |
| `gpu_render_ms`, `cpu_render_ms` | frame | `RenderingServer.viewport_get_measured_render_time_gpu` / `_cpu` of the main viewport; `N/A` headless. |
| `draw_calls`, `render_objects`, `primitives` | frame | The frame's totals (shadow passes included); `N/A` headless. |
| `nodes`, `objects`, `orphan_nodes`, `memory_static_mb` | frame | Performance monitors (static memory is `N/A` in release builds). |
| `active_combatants`, `debris` | tick | The director's active count (or the living, non-routed `enemies`), the debris pool's active pieces. |

It also reports `cpu_tick_spikes` (the five slowest ticks, with their tick and section),
`sections` (the same summaries per section: the Valley walk files samples under the district the
giant stands in and under its LOD phases), `counters.hits_resolved`, and `budgets` (the verdicts of
the table above, or `N/A` when the run cannot measure one).

Why not `Performance.TIME_PHYSICS_PROCESS` per tick: Godot 4.6 refreshes the `TIME_*` monitors
once per second of wall time with the largest value of that second (checked in the container: 600
headless frames, one refresh). The probe reports their largest values as `engine_physics_max_ms`
and `engine_process_max_ms` only.

### Scenarios and options (after `--` on the command line)

| Option | What it does |
| --- | --- |
| `--scenario=stress` | The stress route on `scenes/test/stress_arena.tscn` (needs `--level=res://scenes/test/stress_arena.tscn`). |
| `--stress-stage=N` | The giant's growth stage for the stress bot (default 2). |
| `--scenario=valley_walk` | The Valley walk (needs `--mode=valley --new-game`); the run ends when the walk does. |
| `--walk-teleport` | The walk teleports between its stops (views and the LOD comparison only): for slow software-rendered captures. |
| `--perf` | Adds the PerfProbe to any other autoplay run (the sandbox soak, P17a's bot). |
| `--graphics=low` / `--graphics=medium` | Fixes the graphics preset for the run (not saved). |
| `--autoplay=S` | The run's length in seconds (a hard limit for the Valley walk). |

Exit codes: 0 passed; 1 an engine or script error was logged (P02's error counter); 2 a scenario's
own check failed (`scenario_failures` in `AUTOPILOT_RESULT`).

### The stress route (`--scenario=stress`)

`scenes/test/stress_arena.tscn` (built by `tools/builders/stress.gd`): a walled 160 x 160 m floor
with an 8-stop rectangular route (40 x 28 m), 20 breakables in clusters at six of the stops
(8 fences, 6 pines, 4 crates, 2 practice gates; each of the two dense corners breaks into exactly
40 debris pieces, the pool's cap), and 12 combatants (4 soldiers, 3 wolves, 2 archers, 1 mage,
2 ogres) that respawn at their spawn points 5 s after they die or rout, so 12 stay active. The
ogres path on a large-agent navmesh baked into the scene, the others on a human one. The arena has
no encounter director: every combatant runs AI tier 0, the worst case.

The bot (`StressScenario`) grows the giant to stage 2, then laps the route: at each stop it uses
Heavy Footfall when it catches two or more of the cluster's breakables, a heavy on each breakable
(a light when a light finishes it or stamina is short), swings at an enemy in its path, and uses
Footfall when three or more enemies crowd it. After a lap the broken breakables come back, so the
debris pool keeps refilling for the whole run.

**The player carries the hidden `status.debug_invulnerable` (damage taken x 0) for the whole run**,
so it survives twelve attackers; hits, poise and knockback still land. The numbers below are taken
with this status. Its own checks: the giant never dies, debris never above 40, at least 10 active
combatants on average, and from 60 s every breakable broken at least once.

### The Valley walk (`--scenario=valley_walk`)

From the Cradle it first compares the AI LOD tiers: every far, dormant encounter (no boss) is
force-activated, so its members (12, the budget) spawn at tier 2 (dormant, one-box proxy); the
camera faces them for 80 ticks at tier 2, then 80 at tier 1 (reduced AI rates, full rig), then 80 at
tier 0 (full rates), and the director's distances are put back. Then a stage-1 giant walks 16 legs
through every district on its own navigation layer, sprinting, with the encounter director running;
legs behind the Deadfall, the cart barricade and the practice gate are teleported (the Barrow, the
bridge, the courtyard). Each leg ends with a full turn of the camera. The giant carries the same
hidden invulnerability.

### The world walk (`--scenario=world_walk`, P24a)

On a streamed world (the test world: `--level=res://scenes/test/test_world.tscn`; the real one from
P25: `--mode=world --new-game`) the giant follows a route - by default the level's `Markers/Route`
(the test world's 2.9 km loop: four seam crossings round (-256, -256), the town's street, the east,
the 35-degree plateau, the pond; since the M7 polish the real world's, `tools/data/world/world.json`'s
`walk_route`: about 400 m from (-200, 360) in the Crownmarch north into the Drowned Steps, west to
the Greywood's edge and back, four region changes and three seams), or `--route=x:z;x:z;...` - a
level with neither is a usage error (the walk's only check failure, `usage_error` in its report) -
sprinting with the stick, or carried at
`--walk-speed=M` m/s (16: the stage-6 sprint, the streaming budget's case). It sets off once the
starting ring is loaded and records, per tick, the margin to unloaded ground (the distance to the
nearest chunk of the grid that is not loaded), the most chunks loaded, seam crossings, region
changes and (walking) ticks with the feet under the ground; the streamer's statistics (loads,
unloads, thrash, work per frame p50 / p99 / max, steps by kind) are reset when it sets off. The
PerfProbe's sections are the chunks. `AUTOPILOT_RESULT`'s `world_walk` key is the report, with its
check failures (margin under 200 m, thrash, more than 25 chunks, ticks under the terrain, the route
not finished). Headless and `--fixed-fps` runs stream deterministically (a fixed step quota).
`--walk-stage=N` grows the giant before it sets off (since the M8 gate the growth is asked again every
15 ticks while the giant stands on the floor, for 600 ticks at most, and the walk does not set off at
another stage: a giant that never reaches stage N fails it with "stage N not reached (...)",
`stage_error`, alone in its check failures); `WORLD_WALK_START` and the report name the stage walked at.

### The web stream check (`tools/web/stream_check.mjs`, P24a)

Serves a `Web (test)` build (`tools/build_web.sh --preset="Web (test)"`), opens
`play.html?args=...` in headless Chromium (Playwright, software WebGL), presses Play and waits for
the world walk's `AUTOPILOT_RESULT`. Frame times are the page's `requestAnimationFrame` intervals
between the walk's `WORLD_WALK_START` and `WORLD_WALK_END` lines (the engine's own frame delta is
capped at 8 physics ticks, 133 ms, so it cannot show a slower frame; it is reported beside them);
it also reports the streaming numbers, the rendered draw calls, the console errors (0 wanted) and the
failed requests. Exit code 0 when the walk finished without check failures and the console stayed
clean; `--strict` also fails on the indicative frame budget.

Since the M7 gate, `--world` walks the real world (`--mode=world --new-game`; the release build takes
its arguments; since the M7 polish its default route, so no `--route` is needed - a walk without a
route exits 2, a usage error) and `--audio` records the game's music during the walk with `audio_check.mjs`'s
recorder (`tools/web/audio_recorder.mjs`, shared by both checks): it arms at the walk's start once
zone music plays and disarms at its end, then reports the seconds of music recorded (at least
`--music-s`, 60), the region borders crossed while recording (the music sets that followed one
another, at least `--min-borders`, 1), every silent run over 50 ms placed on the main thread's clock
(a hole the main thread explains passes the default form, `--strict` fails every one) and the peak
live sample bytes against the level's registered seconds x 353 KB + 12 MB (`level.world` 167.81 s).
The report prints the plan's criterion (no silent run over 50 ms in 60 s of music across a region
border) as MET, NOT MET or NOT MEASURED, a default pass with holes ends "OK (the plan's audio
criterion NOT MET ...)", and `--json` keeps the recording's trace for `audio_check.mjs --replay`.
`--walk-stage=N` grows the giant before the walk. `tools/web/test_stream_check.mjs` tests the
recorder's verdicts on a stub launcher (a border crossed in music; three slow frames; no border; no
music).

Since W23 (lane P39f) `tools/web/world_check.mjs` measures the world as a returning player meets it, on
the release build: a world save (`tools/web/world_check.json`'s fixture, a save the world bot wrote)
written into the page's IndexedDB, Continue from the title, a fast travel to the King's Road waystone
(the world walk's `--walk-travel`), then a walk of at least 60 s of game time across region borders with
the AI on. It reports what the stream check reports for its walk, and the Continue's and the travel's
load times, the streaming hitches (frames whose streaming work passed the streamer's 4 ms budget) with
the heaviest steps, and the engine's warnings apart from its errors (only `--strict` fails on warnings,
as on the frame budget and on every music hole over 50 ms). A hole that runs to the recording's end with
no driver read inside it is placed on the main thread too (the recorder's rule, for all three checks): an
allowance W23 added, so every default verdict since then - `audio_check.mjs`, `stream_check.mjs --world
--audio` and `world_check.mjs` alike - includes it (`holes_cut_at_disarm`, reported on its own line;
`--strict` fails such a hole as before). In this container the default verdict is indicative and
load-dependent: with the machine starved, the browser's audio clock runs unevenly against the page's and
holes can land outside the main thread's stalls - a `world_check.mjs` run at a load average of 8-9 failed
on 50 of them, where the lane's own run at about 9.5 had passed. The run that counts for the gate is the
owner's `--strict` run on a machine with a GPU (`docs/USABILITY_SCRIPT.md` §11).
`tools/web/test_world_check.mjs` tests its verdicts on a stub launcher; its runs are in
`docs/systems/P39f.md` ("Part web").

### Graphics presets (`--graphics`, Settings, LevelRoot)

The level record's `render` presets, applied by `LevelRoot` at load and on every change of the
setting (Settings page: "Graphics preset"):

| Preset | Sun shadow distance | Scenery visible to | MSAA | Used by |
| --- | --- | --- | --- | --- |
| `low` | 60 m (the stress arena: off since P17b; the Valley one split to 50 m and the world one split to 60 m since LOOK6) | 160 m | off | `--graphics=low`; always on the web |
| `medium` | 120 m (two splits) | 220 m | 2x | the desktop default |

On the web (`OS.has_feature("web")`) the record's `web_overrides` force `low` and run AI LOD tier 1
from 30 m instead of 40 m. A preset's `shadow_distance_m` of 0 switches the sun's shadows off: since
P17b the Valley's and the stress arena's `low` preset do (they doubled every view's draw calls), so
the web build had no sun shadows; the director test level keeps 60 m. LOOK6 gives the Valley's and the world's `low`
their shadows back with one split (`shadow_splits` 1; each split draws the casters again) to 50 m and 60 m, reaching
at least three of the giant's camera distances (`shadow_arms`): about 30 more draw calls a view (see "LOOK6"). On the
web the Valley's and the world's 3D view renders at most 1.5 megapixels at `low` and 2.3 at `medium` (`max_3d_mp`: the
canvas is drawn at the screen's devicePixelRatio; the UI keeps the whole canvas). The props' merged meshes are
in the `scenery` group (P17b), so the preset's scenery distance hides them far off too. The
sandbox (not a `LevelRoot` level) has no presets.

## Commands

All commands run from the repository root; `tools/gd.sh` gives the worktree its own `user://`.

Container, CPU per tick (headless, fixed 60 Hz):

```
tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings \
  --level=res://scenes/test/stress_arena.tscn --scenario=stress --autoplay=300 --graphics=low
tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings \
  --mode=valley --new-game --scenario=valley_walk --autoplay=900 --graphics=low
```

Container, draw calls (software OpenGL under Xvfb; render times are the CPU's, not a GPU's); the
last command (P17b) is the static world alone - the Valley without its director and its giant,
seen from the walk's stops in eight directions, with each group hidden in turn:

```
xvfb-run -a -s "-screen 0 640x360x24" tools/gd.sh --path . --fixed-fps 60 --resolution 640x360 \
  --audio-driver Dummy -- --no-user-settings --mode=valley --new-game --scenario=valley_walk \
  --walk-teleport --graphics=low --autoplay=900
xvfb-run -a -s "-screen 0 640x360x24" tools/gd.sh --path . --fixed-fps 60 --resolution 640x360 \
  --audio-driver Dummy -- --no-user-settings --level=res://scenes/test/stress_arena.tscn \
  --scenario=stress --graphics=low --autoplay=45
xvfb-run -a -s "-screen 0 640x360x24" tools/gd.sh --path . --resolution 640x360 \
  --audio-driver Dummy res://tools/draw_call_probe.tscn -- --no-user-settings --q=low
```

Reference PC (owner), the exported Windows build, **without** `--fixed-fps` so frame times are
real. Run each twice: once as is (the frame pacing a player sees, V-Sync on) and once with
`--disable-vsync` (the true cost per frame, the headroom):

```
Giantborn.console.exe --resolution 1920x1080 -- --no-user-settings ^
  --level=res://scenes/test/stress_arena.tscn --scenario=stress --autoplay=300 --graphics=low
Giantborn.console.exe --resolution 1920x1080 -- --no-user-settings ^
  --mode=valley --new-game --scenario=valley_walk --autoplay=900 --graphics=low

rem the same two runs for the true cost per frame:
Giantborn.console.exe --disable-vsync --resolution 1920x1080 -- --no-user-settings ^
  --level=res://scenes/test/stress_arena.tscn --scenario=stress --autoplay=300 --graphics=low
Giantborn.console.exe --disable-vsync --resolution 1920x1080 -- --no-user-settings ^
  --mode=valley --new-game --scenario=valley_walk --autoplay=900 --graphics=low
```

On a real GPU `gpu_render_ms` is the GPU time (spec §16 asks for it separately); `frame_ms` is the
frame time the budget judges; `cpu_tick_ms` is the simulation's share. The stress run takes 300 s;
the Valley walk ends on its own after about 3 minutes.

Copy the `PERF_RESULT` lines (and `AUTOPILOT_RESULT`) into the table below. `scenes/test/` ships in
the desktop exports (only `tests/` and `tools/` are excluded), so the stress arena loads there; the
Web release leaves the test content out since P22 (`--preset="Web (test)"` of `tools/build_web.sh`
keeps it).

The streamed world (P24a): the world walk on the test world, headless (the streaming numbers) and
under Xvfb (draw calls), and the web stream check (build the `Web (test)` export without
`XDG_DATA_HOME`, so it finds the export templates):

```
tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings \
  --level=res://scenes/test/test_world.tscn --scenario=world_walk --autoplay=900 --graphics=low --walk-speed=16
xvfb-run -a -s "-screen 0 1280x720x24" tools/gd.sh --path . --fixed-fps 60 --resolution 1280x720 \
  --audio-driver Dummy -- --no-user-settings --level=res://scenes/test/test_world.tscn \
  --scenario=world_walk --graphics=low --autoplay=900 --walk-speed=16
tools/build_web.sh --preset="Web (test)"
node tools/web/stream_check.mjs --json=builds/stream_check.json
```

The real world's music on the web (the M7 gate; the release build, without `XDG_DATA_HOME`): a walk
from New Game's start on the Kingsgate shelf south into the Drowned Steps, west into the Greywood and
north back into the Crownmarch, three region borders in about 100 s of music:

```
tools/build_web.sh --preset=Web --out=builds/web_m7
node tools/web/stream_check.mjs --build=builds/web_m7 --world --audio --autoplay=1200 --timeout-s=1500 \
  "--route=-200:360;-210:280;-250:220;-380:220;-452:300;-470:420" --json=builds/stream_audio_m7.json
```

On a machine with a GPU, add `--strict` (every hole over 50 ms fails).

The real world's default route (M7 polish: `walk_route`, written into `scenes/world/world.tscn` as
`Markers/Route`): the world walk and the web stream check need no `--route`. The headless walk (about
50 s of simulated time, so `--autoplay=60` is enough) and the web check with the music recorder:

```
tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings --mode=world --new-game \
  --scenario=world_walk --autoplay=60
tools/build_web.sh --preset=Web --out=builds/web_m7
node tools/web/stream_check.mjs --build=builds/web_m7 --world --audio --autoplay=1200 --timeout-s=1500 \
  --json=builds/stream_audio_m7.json
```

The M8 gate (lane m8p): the review's stage-6 walk from Aldmere into the Stonehold, headless (the steps by
kind are `AUTOPILOT_RESULT`'s `world_walk.streaming.steps_by_kind`), its route on the web (the release
build, without `XDG_DATA_HOME`), and the seventeen viewpoints' static draw calls under Xvfb (the slow
tier's `test_world_build` runs the same probe):

```
tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings --mode=world --new-game \
  --scenario=world_walk --walk-stage=6 --walk-speed=16 \
  "--route=650:-260;560:-450;470:-620;300:-640;100:-660;-60:-650;-150:-645;-230:-640" --autoplay=400 --perf
tools/build_web.sh --preset=Web --out=builds/web_m8p
node tools/web/stream_check.mjs --build=builds/web_m8p --world --audio --walk-stage=6 --walk-speed=8 \
  "--route=600:-380;470:-600;440:-645;480:-665;440:-645;480:-665;440:-645;300:-640;-60:-650;-130:-645;-160:-645" \
  --autoplay=1800 --timeout-s=2400 --json=builds/stream_stonehold.json
xvfb-run -a -s "-screen 0 640x360x24" tools/gd.sh --path . --resolution 640x360 --audio-driver Dummy \
  -s res://tests/support/world_draw_probe.gd -- --no-user-settings
```

The launcher's two start buttons (the 0.8.0-m8 release; the release build, without `XDG_DATA_HOME`):
Play opens the title, which writes no save, and Enter there starts the Valley; one press of "Start in the
open world" only arms it, it disarms after 6 s, and two presses start the engine with `--mode=world`,
whose first save holds `"level": "level.world"`; 0 console errors. Each part runs in a fresh browser
profile; `--shots=DIR` also saves the title and the open world as PNGs:

```
tools/build_web.sh
node tools/web/world_start_check.mjs --build=builds/web --json=builds/world_start_check.json
```

The M9 captures (P39, plan §6.3; results in "The M9 performance captures (P39)"): the world walk's tour through every
region at stage 6, headless and under Xvfb (draw calls); the unreachable chase (P24b's slow suite); the formation
stress with its two engines, headless and under Xvfb; the bot batches' CPU per tick by region:

```
TOUR="-300:902;-300:780;-220:712;-250:640;-150:638;-60:582;60:565;60:528;60:450;60:380;60:330;60:270;120:330;\
120:262;180:322;180:262;86:212;62:172;30:150;-60:152;-128:150;-180:192;-250:220;-345:216;-420:222;-478:162;\
-540:112;-604:28;-400:-120;-200:-240;20:-250;220:-260;400:-180;560:-50;650:-55;700:-66;792:-118;792:-300;\
720:-392;720:-556;600:-602;520:-632;440:-640;300:-668;100:-680;-70:-660;-190:-640;-300:-662;-430:-672;-560:-700"
tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings --mode=world --new-game \
  --scenario=world_walk --autoplay=900 --graphics=low --walk-stage=6 --walk-speed=16 "--route=$TOUR"
xvfb-run -a -s "-screen 0 640x360x24" tools/gd.sh --path . --fixed-fps 60 --resolution 640x360 \
  --audio-driver Dummy -- --no-user-settings --mode=world --new-game --scenario=world_walk --graphics=low \
  --autoplay=900 --walk-stage=6 --walk-speed=16 "--route=$TOUR"
tools/gd.sh --headless --path . --fixed-fps 60 res://tests/run_tests.tscn -- --no-user-settings --no-audio \
  --slow --filter=test_unreachable_chase
tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings \
  --level=res://scenes/test/formation_test.tscn --scenario=stress --stress-formations --autoplay=60 --graphics=low
xvfb-run -a -s "-screen 0 640x360x24" tools/gd.sh --path . --fixed-fps 60 --resolution 640x360 \
  --audio-driver Dummy -- --no-user-settings --level=res://scenes/test/formation_test.tscn --scenario=stress \
  --stress-formations --autoplay=60 --graphics=low
tools/run_bots.sh w.peaceful:novice:1 w.conqueror:novice:1 ... --jobs=2 --timeout=3600 --tag=<batch>
python3 tools/bot_report.py ".userdata/godot/app_userdata/Giantborn- Age of Titans/bot_runs/<batch>" world_perf
```

## Container results

Machine: the development container, Linux, 4 shared CPU cores, no GPU; Godot 4.6.3 run from the
project (a debug build, not an export). CPU numbers come from headless runs (dummy renderer); draw
calls from runs under Xvfb with Mesa llvmpipe (software OpenGL 4.5, the same `gl_compatibility`
renderer the game ships with). Every run used `--fixed-fps 60` (one tick per frame: frame times are
`N/A`). Software render times (40-60 ms) are the CPU's, not a GPU's, and are not reported.

### Stress route, 300 s, `--graphics=low` (headless)

| Metric | p50 | p95 | p99 | max |
| --- | --- | --- | --- | --- |
| CPU per tick (ms) | 2.81 | 4.88 | 6.91 | 26.5 |
| `Sim.step` (ms) | 1.93 | 3.44 | 4.83 | 25.4 |
| Idle callbacks per frame (ms) | 1.72 | 2.85 | 3.91 | 15.2 |

Active combatants: mean 11.82 (min 9, max 12; a slot is empty for 5 s after a death or rout).
Debris: max 40, p95 35, mean 8.2 pieces. Nodes 1431-1455 (no growth over the run), static memory
97-100 MB, no orphan nodes. 7 laps (lap ends at 42.4, 85.5, 129.8, 170.0, 210.7, 254.8, 297.1 s),
140 breakables broken, 11 combatants respawned, 409 hits resolved, 0 errors, the giant never died.
The slowest tick (26.5 ms at tick 2794) is one of the few above 16 ms.

### Stress route after P17b, 300 s, `--graphics=low` (headless)

The same command on P17b's final build (merged props, the swing's vertical aim, the faction budget,
the tuned data):

| Metric | p50 | p95 | p99 | max |
| --- | --- | --- | --- | --- |
| CPU per tick (ms) | 2.27 | 3.72 | 5.12 | 32.1 |
| `Sim.step` (ms) | 1.55 | 2.63 | 3.67 | 31.2 |
| Idle callbacks per frame (ms) | 1.46 | 2.44 | 3.18 | 45.8 |

Active combatants: mean 11.79 (min 9, max 12). Debris: max 40, p95 32. Nodes 1,220-1,245 (fewer:
the merged props), static memory 101-104 MB, no orphan nodes. 138 breakables broken, 97 loot
awards, 419 hits resolved, 0 errors. The two slowest ticks (32.1 and 26.7 ms) are the only ones above
16 ms.

### Stress route, rendered (Xvfb, `--graphics=low`, 45 s)

Draw calls p50 860, p95 1,319, max 1,515 (render objects p50 1,455; primitives p50 56,800): twelve
full-detail enemies, 20 multi-part breakables, the giant, up to 40 debris pieces and their shadows.
CPU per tick p95 5.5 ms (the software renderer shares the CPU). One lap took 42.4 s; debris peaked
at 38; 12 combatants active throughout; 0 errors.

### Valley walk, `--graphics=low` (headless)

171 s simulated: 13 legs walked (827 m, sprinting), 3 teleported (the Barrow, the bridge, the
courtyard: behind the Deadfall, the barricade and the practice gate at stage 1), no stuck
waypoint, every district visited, 0 errors.

| Metric | p50 | p95 | p99 | max |
| --- | --- | --- | --- | --- |
| CPU per tick (ms) | 1.60 | 3.37 | 4.55 | 386.8 (see the spawn hitch) |
| `Sim.step` (ms) | 0.99 | 2.31 | 3.21 | 41.7 |
| Idle callbacks per frame (ms) | 1.21 | 2.14 | 2.81 | 52.0 |

CPU per tick p95 by district: Hollow 2.37, Old Wood 4.11 (wolves, hunters and the ogre engage the
giant), Thornwick and the fields 2.66, Quarry 2.23, Barrow 2.00, Ruins 2.21, Kingsfall 1.86 ms.
Nodes 1,685-2,191 (the encounters spawning and leaving), static memory 105-108 MB, active
combatants up to 12 (the LOD comparison) and up to 9 while walking.

### AI LOD tiers: 12 distant members (the Valley walk's comparison, from the Cradle)

| Tier | CPU per tick mean / p95 (headless) | `Sim.step` mean | Draw calls (Xvfb, low) |
| --- | --- | --- | --- |
| 2: dormant, one-box proxy | 1.54 / 2.48 ms | 0.99 ms | 595 |
| 1: perception 1 Hz, decisions 2 Hz, full rig | 3.03 / 4.28 ms | 1.89 ms | 849 |
| 0: full rate, full rig | 2.79 / 5.21 ms | 1.85 ms | 846 |

Every member showed its proxy at tier 2 and its body at tiers 1 and 0. The proxy saves about
1.3 ms per tick and 251 draw calls at `low` (about 21 per member; 449 at `medium`, whose longer
shadows also draw the rigs' shadows) for these twelve.

### Valley draw calls (Xvfb; the teleport walk: every stop and a full turn of the camera)

| Preset | p50 | p95 | p99 | max |
| --- | --- | --- | --- | --- |
| `low` | 493 | 849 | 957 | 1,084 |
| `medium` | 657 | 1,135 | 1,236 | 1,398 |

Largest view per district (`low`): Old Wood 1,084, Barrow 908, Kingsfall 874, Ruins 845, Thornwick
780, Quarry 762, Hollow 745. `medium` (shadows to 120 m, scenery to 220 m) costs about a third more
than `low`. (The twelve members of the LOD comparison stay spawned during most of this short
capture, so these views include distant enemies.)

What the draw calls are made of, at six viewpoints with no actors (`low` shadow distance, 60 m):

| View | All | Sun shadows off | Props hidden | Scenery trees hidden | District geometry hidden | District geometry only |
| --- | --- | --- | --- | --- | --- | --- |
| Hollow | 504 | 280 | 185 | 465 | 436 | 126 |
| Forest road | 434 | 204 | 125 | 410 | 364 | 94 |
| Grove | 337 | 172 | 116 | 316 | 272 | 90 |
| Thornwick | 399 | 133 | 110 | 382 | 326 | 94 |
| Courtyard | 263 | 69 | 71 | 260 | 206 | 60 |
| Kingsfall | 112 | 36 | 84 | 88 | 86 | 62 |

### Draw calls after P17b (FOLLOWUPS: batch the props and scenery, cut shadows at `low`)

P17b's changes (all builders and data; no game code):

- **Props merged.** Every prop builder (`world_props.gd`, the fence in `props.gd`, `shrine.gd`,
  `forge.gd`) merges each visual group of its scene - a breakable's `Intact` / `Broken`, the practice
  gate's `Frame` / `Intact` / `Cracked` / `Broken`, a `Visual`, a static body's meshes - into one
  mesh with one surface per material (`SceneKit.merge_meshes`); the groups still show and hide as
  before. The practice gate went from 42 mesh nodes to 4, a pine from 7 to 2. The arena gate's
  eleven iron bars are one mesh. The practice dummy keeps its parts (it flashes each material).
- **Props are scenery.** The merged meshes are in the `scenery` group, so the level's preset hides
  them beyond its scenery distance (160 m `low`, 220 m `medium`), as it does the trees.
- **No sun shadows at `low`** (`render.low.shadow_distance_m` 0 in `level.valley` and
  `level.stress_arena`): they doubled every view.
- **Two shadow splits** for the Valley's sun (was four): every caster is drawn once per split it
  touches (this only matters at `medium`).

The static world alone (`tools/draw_call_probe.tscn`: no director, no giant, no HUD; the largest of
eight directions at each of the walk's 16 stops), at the base of P17b and after it:

| Preset | Before (largest / smallest stop) | After (largest / smallest stop) |
| --- | --- | --- |
| `low` | 402 / 284 | 93 / 68 |
| `medium` | 584 / 416 | 221 / 156 |

What remains at `low` in the largest view (the Barrow's crown, 93): the district geometry about 47,
the props in range about 21, shrines, waystones, signs and the dummies a few each.

The Valley walk (P14's tool, `--walk-teleport`, all of it: the views include the encounters the walk
passes and, during the LOD comparison, twelve distant members), before and after:

| Preset | p50 | p95 | p99 | max |
| --- | --- | --- | --- | --- |
| `low` before | 608 | 1,027 | 1,171 | 1,354 |
| `low` after | 256 | 653 | 656 | 656 |
| `medium` before | 718 | 1,290 | 1,624 | 1,847 |
| `medium` after | 449 | 821 | 1,012 | 1,164 |

(The "before" walks are on this branch's base, with P15's encounters, so they are higher than P14's
first numbers above.) Largest view per district after, `low`: Hollow 249, Old Wood 349, Thornwick
485, Quarry 464, Barrow 483, Ruins 577, Kingsfall 483; the LOD comparison's twelve members at tier
2 (one-box proxies) 262, at tiers 1 and 0 (full rigs) 653. In steps at `low` (walk p50 / max):
merged props 481 / 1,191, then no sun shadows 275 / 732, then props as scenery 256 / 656.

The stress arena rendered, `low`, 45 s: p50 295, p95 396, max 449 (was 860 / 1,319 / 1,515).

**What is left is the actors.** A full-rig enemy costs about 33 draw calls at `low` and 37 at
`medium` (a rig is 15-30 mesh parts; the LOD comparison: twelve rigs 653 against twelve proxies 262),
the giant about the same. With the static world under 100 at `low`, a view stays under 250 with up
to about four enemies in full rig; the quarry raiders, the courtyard garrison or the return patrol
in one view exceed it. The rigs are animated per part and tint and flash per material, so they
were not merged. The next step (for P18 or later): a visual level of detail by distance for rigs -
the renderer's `visibility_range_end` on a rig's parts and `visibility_range_begin` on a one-box
proxy, from about 45 m - which needs `EnemyActor.set_lod_tier` to leave the proxy to the renderer at
tiers 0 and 1.

P18 left this for the next milestone and records it as a known limitation (`docs/M2_M5_HANDOFF.md`
§7): it changes three actor files, needs a distance per archetype (the 8.5 m Ogre King must not turn
into a box inside its own arena), can only be judged rendered, and would not help the dense fights,
whose enemies are all close; for those a rig must cost fewer draw calls itself (its parts are
animated, tinted and flashed one by one today).

### Draw calls after P22 (merged rigs and the distance LOD)

P22 (plan M6-M9 §3.4 designs 1 and 2, decision 9) did what the paragraph above asks for:

- **Merged rigs.** Every rig is one vertex-coloured mesh per animated pivot plus its weapon, all
  with one material per actor (a flash is its emission, a tint multiplies its albedo):
  `SceneKit.merge_rig`. Meshes under `Visual/Body`: soldier 16 -> 6, wolf 19 -> 7, archer 19 -> 6,
  mage 16 -> 7, ogre 23 -> 6, Ogre King 31 -> 6, villager 12 -> 5, elder 14 -> 5, the giant
  19 -> 8 (its chest, belt and head stay apart for first person).
- **A distance level of detail by record** (`render_lod_m`: soldier, archer, mage and people 45 m,
  wolf 40 m, ogre 70 m, the Ogre King never): beyond it the renderer draws a copy of the actor's
  one-box proxy instead of its rig (`visibility_range_end` / `_begin` with a 10 m overlap), at AI
  LOD tiers 0 and 1; tier 2 is unchanged.

The stress arena's twelve combatants (4 soldiers, 3 wolves, 2 archers, a mage, 2 ogres) all in view
at full detail, `low`'s look, measured by `tests/support/rig_draw_probe.gd` (the slow suite
`test_rig_draw_calls` runs it under Xvfb):

| Build | Draw calls for the twelve | Per combatant |
| --- | --- | --- |
| Base of P22 (`ae6e143`) | 221 | 18.4 |
| P22 | 77 | 6.4 |

The same commands as above (Xvfb, `--fixed-fps 60`, 640 x 360), base and P22 in one session:

| Run | p50 | p95 | p99 | max |
| --- | --- | --- | --- | --- |
| Valley walk, `low`, base | 256 | 653 | 656 | 656 |
| Valley walk, `low`, P22 | 201 | 251 | 258 | 268 |
| Valley walk, `medium`, base | 449 | 821 | 1,012 | 1,164 |
| Valley walk, `medium`, P22 | 317 | 412 | 443 | 473 |
| Stress arena, `low`, 45 s, base | 295 | 396 | - | 449 |
| Stress arena, `low`, 45 s, P22 | 227 | 281 | - | 317 |

Largest view per district after P22, `low`: Hollow 238, Old Wood 253, Thornwick 268, Quarry 259,
Barrow 263, Ruins 254, Kingsfall 249 (base: 249, 349, 485, 464, 483, 577, 483). The LOD comparison's
twelve dormant members (beyond the director's 90 m) now cost the same at every tier: 248 at tiers 0
and 1, 251 at tier 2 (base 653 / 653 / 262): at that distance the renderer draws their boxes anyway.

- **The Valley at `low` is at the 250 budget**: half the walk's views under 201, 95 % under 251; the
  largest is Thornwick's square (268), where the six villagers, the elder, the four guards, the
  captain and the tower archer stand within 45 m together. CPU per tick p95 on the rendered walk
  4.3 ms (base 4.1 ms; the software renderer shares the CPU).
- **The stress arena's p50 drops 23 %, not the plan's 40 %**: its twelve rigs drop 65 % (above), but
  they are a minority of its view - twenty multi-part breakables, up to 40 debris pieces, the giant
  and the floor make the rest.
- `medium` costs about a half more than `low` (shadows to 120 m, scenery to 220 m).

### Draw calls at the M6 gate (a measured miss)

The M6 gate asks for "rigs within the draw-call budget with five enemies in view" (P22's acceptance:
"views with five enemies under 250"). The rendered walk at `low` on the gate's code (`9162ca1`; Xvfb
640 x 360, `--walk-teleport --graphics=low --autoplay=900`; 2,182 frames, 0 errors) measures what P22
did: p50 201, p95 251, p99 258, **max 268**. The largest view per district:

| District | Largest view | What stands in it |
| --- | --- | --- |
| Thornwick | 268 | the guards, the captain, the tower archer and the folk: thirteen within 45 m |
| Barrow | 263 | the wardens (the ogre and three wolves) beside the giant |
| Quarry | 259 | the six raiders |
| Ruins | 254 | the courtyard's five |
| Old Wood | 253 | the hunters and the wolves |
| Kingsfall | 249 | |
| Hollow | 238 | |

**Every actor's `render_lod_m` at 0.6 x on `low`** (tried at the gate, not kept): Thornwick 245, the Old
Wood 248, the ruins 244 - but the Quarry 260 and the Barrow 263, whose enemies stand within the
shorter distance anyway; the max stays 263 and people beyond 27 m become boxes. The views with five
enemies close need cheaper near rigs (the weapon merged into its arm's mesh, a merged rest-pose mesh
between the near and the box distance, or the crowd renderer's one MultiMesh per pose for humans not
striking) or a cheaper HUD; `docs/plans/FOLLOWUPS.md` ("From the M6 gate review") hands it to P30, and
P39's capture re-measures it.

### Draw calls after P30 (the mid distance; formations)

FOLLOWUPS' M6-gate row ("Valley views at `low` still pass 250 draw calls") went to P30. At `low` a
rig now draws as one merged mesh of its rest pose from 0.45 x `render_lod_m` to `render_lod_m`
(`RigPaint`'s `MidProxy`: a soldier costs one draw call from 20 m instead of six) and as its full rig
again while it acts (an action, staggered, dead or held). The rendered Valley walk at `low` (Xvfb
640 x 360, `--walk-teleport --graphics=low --autoplay=900`, 2,182 frames, 0 errors), the largest view
by section, on P30's base and with the mid distance:

| Section | P30's base | With the mid distance |
| --- | --- | --- |
| Thornwick | 270 | 245 |
| Ruins | 256 | 246 |
| Old Wood | 257 | 252 |
| Quarry | 259 | 257 |
| Barrow | 266 | 266 |
| Kingsfall | 252 | 252 |
| Hollow | 242 | 242 |
| LOD comparison (25 members, all encounters forced, one fixed view) | 252-255 | 252-255 |
| All frames | max 270, p50 205, p95 255 | max 266, p50 203, p95 255 |

0.3 x `render_lod_m` (tried, not kept) gave the Quarry 251 and changed nothing else of note. **Still
over the budget**: the Barrow (the wardens close beside the giant and acting, so on their full rigs),
the Quarry, the Old Wood, Kingsfall and the LOD comparison's view, where the 25 members are 25
one-box far proxies. A decomposition at P30's base put the HUD at about 117-120 draw calls of every
view, nearly half of the 250: a cheaper HUD (P27's, W17) and the far proxies batched into one
MultiMesh per archetype (about 20 fewer in the LOD view) are the next steps; P39's capture
re-measures.

**Formations** (`tests/slow/test_formation_perf.gd`; Xvfb 640 x 360, llvmpipe, the `low` look): the
formation stress case's 40 members (two pike regiments of nineteen and a banner each) cost 90 draw
calls seen from a stage-4 giant 9 m away with the twelve nearest promoted to their own rigs (at
stage 4 everyone is within the 60 m promotion radius), 10 with nobody promoted (the two crowds and
the two banners), and 244 drawn as forty rigs. Headless, the same 40 at AI tier 0 cost 3.5-4.3 ms
per tick at p95 (budget 5 ms); the `--stress-formations` scenario, 40 s: p95 3.69 ms.

**The load rule of the slow tier's CPU cases** (M9 gate, lane review): the two headless cases of
`tests/slow/test_formation_perf.gd` (the 40 members, 5 ms; with P39's two engines, 8 ms) time real ticks
on a machine shared with other work, so they are load-sensitive: at a load average of 8-9 on 4 CPUs the
engine case read 10.41 ms from its one window and the 40 members 10.94 and 11.54 ms from their two (the
review's run), run alone at a load of 2.96 on 4 CPUs 4.32 and 4.44 ms. Both now take the better of two windows when the first is
over budget, print the 1-minute load average at the measurement's start (`/proc/loadavg`) and the CPU
count beside their numbers, and, over budget when that load average is above the CPU count, print the
measurement as a WARNING instead of failing. The budgets are unchanged and a quiet machine (load at or
below the CPU count, or no load average to read) still fails a real regression. Run alone after the fix (load 2.96
on 4 CPUs): 4.28 ms with the engines, 3.80 ms without. In the lane's checks (`tools/check.sh --slow --gate`, 4 CPUs
shared with two lanes): 5.07 / 3.70 ms at loads 6.96 / 7.12 (round 0); in fix-up 1's check the engines 5.41 ms (load
5.86) and the 40 members 7.32 ms in their first window, over budget, then 4.42 ms in the second, judged (load 6.12)
(corrected at the M9 gate's final round, the early audit's R5). A second window only measures time
(the lane's fix-up 1): everything else a case asserts is taken from its first run, before any second
window. The engine case first read the stress scenario's own checks after it - the bot had then run
23 s instead of 15 and the scenario's 20 s brace check had turned on ("formation_test_stress.left never
braced"), so every second window failed the case on exactly the loaded machine the rule is for (the
verifier's forced second window: before, that failure; after, 0 failures). One helper
(`_second_window`) serves both cases, and the suite's own test forces a second window in every slow run.

**One load rule for every wall-clock CPU budget test** (M9 gate, final round; the README's item 4, the early audit's
R2): the integration's full check failed on `test_unreachable_chase`'s CPU per tick p95 (10.85 ms against 8.0 ms at
a load average of about 9 on 4 CPUs). The rule above is now one helper, `tests/support/budget_rule.gd` (`BudgetRule`:
`load_average`, `verdict`, `judge`), shared by `test_formation_perf`, `test_unreachable_chase` (the p95), the M7
gate world's actors' phase (`test_m7_gate_world`), `test_valley_smoke`'s load time and `test_world_walk`'s streaming
p99: within budget a measurement passes; over it, it fails on a quiet machine and only warns when the 1-minute load
average at its start was above the CPU count. A warning prints as `BUDGET WARNING <suite>: ...`; the runner repeats
every one at the end with a `WARNINGS: n` line before its RESULT, and `tools/check.sh` prints those lines in its
summary next to CHECK PASSED, so an over-budget measurement on a loaded machine is seen, not hidden in tests.log.
At a load of 9.8-10.6 (the round's own runs beside it): the formation case 7.33 ms, the unreachable chase 9.54 ms and
the M7 gate world's phase (4 slow ticks) warned; the Valley's load time and the world walk's p99 passed. In the round's
last full check (`f77ff64`, after the container restart, at a load of about 5.3-6.9 with the final measurement's bot
runs beside it) none warned and all five were within their budgets: the formation cases 6.16 ms with the engines
(8 ms) and 3.44 ms for the 40 members (5 ms; the first window 5.68 ms, the second judged), the unreachable chase
4.20 ms (8 ms), the M7 gate world's actors' phase 0 ticks over 10 ms (at most 3), the Valley's load time within 3 s
and the world walk's streaming p99 3.52 ms (6 ms).

### Draw calls after P27 (the HUD)

FOLLOWUPS' row ("Valley views at `low` still pass 250 draw calls") went on to P27 for the HUD, about
117-120 draw calls of every view at P30's base. Measured under Xvfb with llvmpipe, Godot 4.6's
Compatibility canvas renderer draws a run of the same kind of command with the same texture as one
batch: a `StyleBoxFlat` (a triangle array), `draw_circle` and coloured polygons never batch, a
Label's outline glyphs use another texture than its fill glyphs, each font size has its own glyph
texture, and a clip rectangle starts a new batch, while plain rectangles (rotated too) and shadowed
text without an outline batch. P27's `HudKit` (`ui/hud/hud_kit.gd`, `docs/systems/P27.md`) draws
every panel, bar and shape as rectangles and every text with a drop shadow in one of four sizes, never
clips, and sorts the HUD into absolute z layers (all rectangles, then each text size, then the edge
overlays, the death and the help overlays), so a view's HUD is one batch of rectangles plus one per
text size on screen; `tests/integration/test_hud_layout.gd` checks the rules on the live HUD
(`HudKit.batch_breakers`). The rendered Valley walk at `low` (Xvfb 640 x 360,
`--walk-teleport --graphics=low --autoplay=900`, 2,182 frames, 0 errors), the largest view by section:

| Section | P27's base (P30 merged) | After P27 | After P27, the HUD hidden (measurement only) |
| --- | --- | --- | --- |
| Barrow | 266 | **154** | 144 |
| Quarry | 257 | **148** | 138 |
| Kingsfall | 252 | **143** | 129 |
| Old Wood | 252 | **142** | 132 |
| Ruins | 246 | **137** | 127 |
| Thornwick | 245 | **135** | 125 |
| Hollow | 242 | **133** | 123 |
| LOD comparison (25 members, all encounters forced, one fixed view) | 252-255 | **143-147** | 133 |
| All frames | max 266, p50 203, p95 255 | **max 154, p50 93, p95 143** | max 144, p50 82, p95 133 |

The HUD now costs about 10 draw calls a view (14 with the most text sizes on screen), so every view
of the walk is under the 250 budget by at least 96: **met** in the container. The far proxies
(25 one-box proxies in the LOD view) and P39's capture on real hardware remain as they were.

### The streamed test world (P24a)

The generated 4 x 4 test world (`tools/builders/test_world.gd`, 256 m chunks at 4 m), debug build.

**The streaming walk, headless** (`--fixed-fps 60`, deterministic: 6 steps a frame), the default
route (2.9 km): carried at 16 m/s, 180.7 s, 16 loads, 12 unloads, **0 thrash**, at most **15 chunks**
loaded, the least margin to unloaded ground **254.9 m**, work per frame p50 0.9 / p99 3.9 / max
4.4 ms. Walking it with the stick, AI on (the gate guards): 2,858 m in 452 s of game time, the same 16 loads
and 12 unloads, 0 thrash, the least margin 255.5 m, 16 seam crossings, 0 stuck teleports, no tick
with the feet under the ground (the worst 5.7 cm), 0 errors, work p99 5.3 ms and CPU per tick p95
2.2 ms (both while another agent's runs loaded the 4 cores; the carried walk's p99 ranged from 3.5
to 6.5 ms over repeated runs, so the slow test judges the better of two walks when the first is
over 6 ms). Walking a border 20 times back and forth loads each of the 12 chunks of the two
rings once (`unload_at` 2 instead of 3 would reload them: thrash in 3 walks). A zigzag through the
6 x 6 tiny world keeps at most 25 loaded.

**Steps by kind** (the most one step took; Xvfb, threaded loads, the town's chunk among them): the
chunk data's load 0.07 ms (polled; the load runs on a worker thread), decode 0.79, a third of the
terrain rows 1.44, the terrain mesh 3.18, the ground shape 1.10, the water 0.93, a scenery MultiMesh
0.91, 16 solids 0.65, a props dependency 0.99, a props part's load 0.49 and its instancing 3.49 (a
town part of 8 breakable houses and two gates).

**Static draw calls** (Xvfb 1280 x 720, no director, no HUD, the giant's 8 included):

| Viewpoint | `low` (terrain / scenery / props / skyline) | `medium` (shadows), before -> after |
| --- | --- | --- |
| West of the town, looking in | 51 (4 / 7 / 30 incl. 8 breakable houses / 2) | 170 -> 127 |
| The 35-degree ramp | 24 (6 / 7 / 1 / 2) | 76 -> 64 |
| The seam loop, the town 600 m off | 38 (8 / 11 / 8 / 2, water 1) | 117 -> 69 |
| High over the south-west corner | 24 (7 / 5 / 9 / 2, water 1) | 65 -> 27 |

The "before" is the first build (one material per colour, a tree as trunk and crown, a house as body
and roof, the props drawn at any distance); after: one vertex-coloured material, every shared mesh
one surface, the town's merged houses and walls as far scenery (drawn to the terrain's 700 m), the
props' scenery meshes faded at the scenery distance, a square of four fences and four crates. The
rendered world walk (the HUD and the three gate guards in view) runs at 160-207 draw calls at `low`
(p50 169).

**World data** (decision 8: <= 5.0 MB with the navmeshes, the map and the index):

| Item | The test world (4 x 4 chunks) | Extrapolated to the world's 64 chunks (8 x 8) |
| --- | --- | --- |
| Chunk data (`chunks/c<x>_<z>.res`) | 16 files, 257,471 bytes: 16,092 a chunk on average (13,727 the flat town chunk to 17,107); the 16-bit heights alone 7,465 on average (4,573-8,501 compressed, 8,978 raw: 67 x 67 x 2), the scenery, solids and cells the rest | 36 inner chunks at 16,092 and the 28 border chunks at their share (their outer half is the rim: all the heights, half the rest, 11,779): **909,110 bytes**; all 64 at the average: 1,029,888 |
| Skyline (`skyline.res`, `skyline_landmarks.res`) | 22,206 + 1,144 bytes (33 x 33 vertices; two landmarks) | about 86,000 (65 x 65 vertices) + about 7,000 (twelve landmarks) |
| Shared meshes and the material (`shared/`) | 13,205 bytes (eight meshes) | grows with P25's species and buildings, not with the chunks |
| World index (`index.res`) | 4,261 bytes | grows with the markers and points of interest (P25) |
| Props sub-scenes | 10,678 bytes (the town 6,316 in two parts, the two landmarks, the breakable house) | about 50,000 for eight settlements |
| **Total without navmeshes and the map image** | **308,965 bytes** | **about 1.1 MB**, leaving about 3.9 MB of the 5.0 MB for P24b's navmeshes (three layers a chunk) and P25's map image |

**The web stream check** (the `Web (test)` export, `index.pck` 4,463,048 bytes, 3,721,508 as
shipped; headless Chromium 153 (Playwright 1.63) with SwiftShader on the container's shared CPU, indicative only):

| Run | Wall time (Play to the walk) | Page frames while walking p50 / p99 / worst | Margin, thrash, most loaded | Streaming work p50 / p99 / max | Draw calls p50 / max | Console errors |
| --- | --- | --- | --- | --- | --- | --- |
| Walking with the stick, AI on: the default route, 2,858 m in 452 s of game time, 1280 x 720 | 1,788 s (18.8 s) | 433 / 1,733 / 4,350 ms (**missed**, indicative) | 251.6 m, 0, 15 | 4.1 / 9.2 / 9.7 ms | 159 / 210 | 0 while running; 1 at exit (below) |
| Carried at 16 m/s: 2,890 m in 181 s, 640 x 360 | 461 s (18.4 s) | 250 / 1,683 / 3,633 ms (**missed**) | 246.9 m, 0, 15 | 4.2 / 17.9 / 27.8 ms | 156 / 207 | 0 |

Both walks finished with no check failure, no tick under the terrain and 0 errors counted by the
game, 16 seam crossings each. The frame times are SwiftShader rasterising on the CPU (about 2-4
frames a second; the engine's own frame delta stays at its 133 ms cap), measured while another
agent's bot runs kept the container's 4 cores loaded (load average 10-14): they say nothing about a
GPU, and the budget stays **NOT RUN** in a real browser. Most of a page frame is the fill: halving
the canvas's width and height took the median from 433 to 250 ms. The streaming steps on the web
(the 16 m/s run; mean / largest): the chunk data's load in its request step (a single-threaded web
build loads it there) 2.6 / 17.5 ms, the terrain mesh 1.3 / 8.4, a props part's instancing 2.1 /
5.8, the ground shape 1.1 / 5.1, the rows 1.05 / 3.8, a scenery MultiMesh 0.48 / 14.2, 16 solids
0.46 / 24.7: the step means stay under 3 ms, and the largest values are the main thread losing its
core for a moment. The error at exit is the engine's audio teardown after the autopilot quits it
("Cannot read properties of null (reading 'currentTime')"); a player never quits the engine on the
web, so the check lists such lines apart. The rendered walk's draw calls include the HUD and the
gate guards.

### Navigation in the streamed test world (P24b)

Per-layer maps over the test world's lean per-chunk navmeshes (`tools/world/nav_bake.gd`; details in
`docs/systems/P24b.md`). Container, headless, `--fixed-fps 60`, debug build (indicative).

**Navmeshes** (16 chunks, 50 files, 467,751 bytes):

| Layer | Polygons a chunk (mean, min-max) | Bytes a chunk (mean, min-max) |
| --- | --- | --- |
| human (1) | 1,318 (1,229-1,746) | 12,542 (11,641-16,010) |
| large (2) | 1,019 (966-1,326) | 9,415 (8,923-11,657) |
| titan (16) | 764 (582-886) | 7,164 (5,743-8,178) |
| gate 4 (32: the ford, two chunks) | 37-39 | 875-936 |
| **A chunk, all layers** | **3,106** | **29,234 (27,320-33,903; the town chunk the largest)** |

**World data with the navmeshes** (decision 8): the table above (P24a) extrapolated about 1.1 MB without
them; the navmeshes add 36 inner chunks at their mean of 31,025 bytes and the 28 border chunks at half
(the rim, their outer half, has none): about 1.55 MB (2.0 MB with every chunk at the inner mean). The
total is **about 2.65 MB**, about 3.0 MB with P25's map image (about 0.3 MB): **on track** for 5.0 MB.
The test world's own files now: chunks 257,380, navmeshes 467,751, skyline 23,291, shared meshes
13,205, index 4,630, props sub-scenes 11,776 bytes: 778,033 in all.

**Path queries** (every chunk loaded; 40 seeded cross-chunk pairs per layer up to 150 m apart, the paths
131-152 m long on average; ms a call, mean / max): `NavQuery.path` with the far cap (300 m) 1.48 / 2.32
(human), 1.02 / 1.85 (large), 0.80 / 1.16 (titan); with the chase cap (120 m) 1.41 / 1.70, 0.98 / 1.25,
0.75 / 1.09; `map_get_path`'s defaults 1.32 / 2.07, 0.90 / 1.72, 0.67 / 0.96; `closest_point` 1.72 /
2.30, 1.21 / 1.35, 0.95 / 1.49. Corner to corner (about 1.1 km): the caps stop the search at 124-133 m
(chase) and 320-326 m (far) in 1.0-2.2 ms; `map_get_path` ends 291-497 m short (its 4,096 polygons) in
3.3-4.2 ms; unlimited polygons without a cap reach the goal in 3.7-6.7 ms.

**Readiness and streaming**: a chunk is ready one tick after its last region add (async iterations off,
every run); its three navmesh loads and three region adds run one a frame. The carried world walk at
16 m/s (2,890 m) with them: streaming work per frame p50 0.63 / p99 3.62 / max 4.0 ms, 16 loads, 12
unloads, 0 thrash, the least margin 253.3 m; a navmesh load 0.61 ms mean (1.02 max), a region add 0.05
ms (0.08 max).

The default route walked with the stick, AI on (the wolf pack, the band and the pond watch meet it:
on average 6.2 active combatants, at most 12): 2,858.6 m in 452.3 s of game time, 16 loads, 12
unloads, 0 thrash, at most 15 loaded, the least margin 254.5 m, 16 seam crossings, no stuck teleport,
no tick under the terrain; streaming work p50 0.62 / p99 2.87 / max 3.58 ms; CPU per tick p50 1.06 /
p95 1.78 / p99 2.96 / max 19.4 ms (an encounter spawning its members in one tick); 0 errors, 0
warnings.

**On the web** (the `Web (test)` build, `tools/web/stream_check.mjs` on the gate test's chase route
at 640 x 360; headless Chromium with SwiftShader on the container's shared CPU, indicative only): 326 m
in 53.2 s of game time with the pack chasing, 5 loads, 0 thrash, the least margin 242.8 m, 0 console
errors; streaming work p50 0.8 / p99 6.0 / max 7.4 ms; a navmesh's request step (the single-threaded
web build loads it there) 1.5 ms mean / 6.0 max, taking it 0.05 / 0.2, a region add 0.07 / 0.2; CPU per
tick p50 1.2 / p95 3.2 / p99 6.1 / max 28.8 ms; page frames p50 100 / p99 183 / worst 267 ms (software
rendering: they say nothing of a GPU; real browsers **NOT RUN**).

**The unreachable chase** (`tests/slow/test_unreachable_chase.gd`: 20 soldiers chasing a giant that
wades in the pond's 5 m deep water for 20 s): CPU per tick p50 2.3 / p95 **3.9** / p99 5.1 / max 8.5 ms
(the budget p95 <= 8 ms met); 228 re-paths, at most 8 in a tick (twenty at once: 8, 8, 4), one agent's
never closer than 6 ticks without a failure; the soldiers stood on the bank (the deepest 1.15 m of
water). The tick that served eight re-paths at once took 8.5 ms: a full budget of eight human-layer
queries costs about 6-12 ms, so the budget bounds the count, not the worst tick (P30 and P39 watch it).

**Determinism** (`tests/gate/test_world_determinism.gd`): two world walks with AI on in two processes
(the wolf pack chasing the giant over the x = -256 seam, six chunks with twenty navmeshes streaming in
over x = 0) give identical AUTOPILOT_RESULT lines (timings aside) and 107 identical AI trace lines;
with async iterations on, the walks part by two ticks.

### The real world (P25)

Built by `tools/builders/world.gd` in 38-42 s (64 chunks; `--chunks=c2_6` with its neighbours 18 s);
two builds write the same bytes. Container, indicative.

| Item | Bytes | Notes |
| --- | --- | --- |
| Chunk data (`assets/world/chunks/`) | 831,880 | 64 files, 7.2-23.5 KB (the Greywood's dense chunks the largest) |
| Navmeshes (`assets/world/nav/`) | 933,444 | 206 files: human 38,153, large 28,218, titan 22,487 polygons; gate regions 542; at most 4,305 polygons in a chunk (c2_2, the Greywood) |
| Structures (`assets/world/structures/`) | 143,236 | 35 merged vertex-coloured meshes, 14,720 triangles |
| Props scenes (`scenes/world/chunks/`) | 193,634 | 36 parts of at most 150 nodes |
| Skyline, landmarks, index, map, shared, root scene | 288,175 | 86,117 + 66,831 + 68,144 + 52,433 + 9,078 + 5,572 |
| **Total** | **2,390,369** | the 5.0 MB budget: met |

The release web export (`tools/build_web.sh`, preset Web): `index.pck` 9,781,704 bytes, 7,355,066
gzipped, 9.35 MB as shipped; the world's generated files (`assets/world/`, the chunk parts and
`world.tscn` as exported, the map's texture) are 2,365,395 bytes of its 9,601,570 bytes of packed
files (24.6 %), the audio 43 %.
The shipped pck is over the 7.5 MB M6 budget the script still applies (the M7 budget is 21 MB).

**Static draw calls** (Xvfb 640 x 360, `low`, no director, the stage-3 camera turned through four
directions at each viewpoint, the most of the four; `tests/support/world_draw_probe.gd`):

| Viewpoint | Static world | With the giant |
| --- | --- | --- |
| The Kingsgate shelf | 30 | 38 |
| Millford's green | 27 | 35 |
| Brannock's green | 28 | 36 |
| Hollowmere's green | 31 | 39 |
| Fort Aldmere's gate | 23 | 31 |
| Skarn's green | 33 | 41 |
| Harrok's Hall | 19 | 27 |

**World walk** (carried at 16 m/s along the King's Road from the shelf to Fort Aldmere, headless,
`--mode=world --new-game --scenario=world_walk`): 1,842 m, 0 errors, at most 15 chunks loaded, 251 m
of loaded ground ahead at the least, 0 thrash, streaming work per frame p50 0.42 / p99 3.3 / max 9.5
ms (the max is the first load of a props dependency, the shrine scene), CPU per tick p95 1.8 ms.

### The world's music on the web (the M7 gate)

The release build of the gate's fixes (`tools/build_web.sh --preset=Web --out=builds/web_m7`:
`index.pck` 16,172,712 bytes, 16,682,352 as shipped in two parts, the audio 60 % of its files) and
`stream_check.mjs --world --audio` (the command under "Commands"), headless Chromium with SwiftShader
on the container's 4 cores, alone in the container. Indicative: software WebGL.

| Route (walked with the stick, AI on, 1280 x 720) | Music recorded, borders | Holes over 50 ms (longest) | Placed on the main thread | Page frames p50 / p99 / worst | Margin, thrash, most loaded | Streaming work max | Draw calls p50 / max | Result |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **The gate's**: -200:360, -210:280, -250:220, -380:220, -452:300, -470:420 (506 m in 61 s of game time, 127 s of wall time; Play to the walk 28.5 s) | 98.5 s, 3 (Crownmarch -> Drowned Steps -> Greywood -> Crownmarch) | 301 (281.5 ms) | all 301 (458 long tasks, the longest 440 ms) | 217 / 317 / 450 ms | 223.7 m, 0, 16 | 5.3 ms | 39 / 57 | OK; the criterion NOT MET |
| -200:360, -200:200, -380:200 (278 m in 28 s) | 42.5 s, 1 | 130 (261.2 ms) | all 130 | 200 / 267 / 383 ms | **199.9 m**, 0, 16 | 10.9 ms | 38 / 47 | failed: too short, and the margin |
| The same, back north to -380:360 and -200:360 (674 m in 69 s) | 125.8 s, 3 | 397 (394.7 ms) | all 397 | 233 / 367 / 433 ms | **199.9 m**, 0, 16 | 4.6 ms | 40 / 52 | failed: the margin |
| **M7 polish, the world's default route** (no `--route`: `walk_route`, -200:360, -210:280, -250:220, -345:216, -295:300, -280:360; 397 m in 47.4 s of game time, 106 s of wall time; Play to the walk 30.2 s; the polish's release build, 15.92 MB shipped in two parts) | 75.3 s, 4 (Crownmarch -> Drowned Steps -> Greywood -> Drowned Steps -> Crownmarch) | 207 (330.9 ms) | all 207 (357 long tasks, the longest 379 ms) | 200 / 300 / 383 ms | 225.4 m, 0, 16 | 9.0 ms | 40 / 47 | OK; the criterion NOT MET |

The music played across every border with no hole the main thread does not explain: every silent run
over 50 ms lies where the main thread was drawing a frame of 100-450 ms and the no-threads build's
mixer waited for it, as on the Valley's (M6, `docs/systems/P23.md`). The default form therefore
passes, and the plan's criterion (no silent run over 50 ms) is **NOT MET in this container**; the
`--strict` form is for a machine with a GPU (**NOT RUN**, the owner's; `docs/plans/FOLLOWUPS.md`).
The peak live sample bytes stayed at 57.2 MB of the world's 67.9 MB cap (167.81 registered seconds
x 353 KB + 12 MB). The console stayed clean while the game ran (0 errors; the line at exit is the
engine's audio teardown, as above). The other two routes came 199.9 m from unloaded ground (the
walk check wants 200 m) after the walk's stuck-walk teleports (two on each, the same headless): a
miss of the route, not of the music or the streaming work; the gate's route keeps 223.7 m. The
engine's own frames sat at their 133 ms cap. The M7 polish's default route (the last row) has no
stuck-walk teleport (headless the gate's route has one, where its third leg runs into a trunk at
(-346, 221)) and keeps
225.4 m; its peak live sample bytes 57.0 MB, 0 console errors while the game ran.

The gate's searches within the path-query budget (`docs/systems/P24b.md`, "M7 gate") are on the
desktop side: the reviewer's world walk at stage 4 past the Raiders' Hollow to Brannock (headless)
went from `cpu_tick_ms` max 36.1 to 10.4-14.0 ms (two runs) and p99 7.4 to 5.6-5.7 ms.

### The M7 polish (lane B): civilians within the path-query budget

A town's folk fleeing at once (`docs/systems/P24b.md`, "M7 polish"): Brannock turned hostile with a
stage-4 giant on its street and all eight villagers deciding in the same tick (the worst their
decision phases allow), headless, the slow suite's measurement
(`tools/gd.sh --headless --path . --fixed-fps 60 res://tests/run_tests.tscn -- --no-user-settings
--no-audio --slow --filter=test_m7_polish_world`):

| | Path queries in the worst tick | Ticks over the budget of 8 | The actors' phase, worst tick | Every villager in shelter |
| --- | --- | --- | --- | --- |
| Before (two runs) | 16 counted by NavQuery + 8 agent paths it did not count (24) | 1 | 7.9-8.4 ms | yes, the last after 16.7 s |
| After (three runs) | 8, the agent paths counted | 0 | 3.6-8.4 ms (noisy: the container) | yes, the last after 16.7 s |

With the villagers' natural decision phases the same flight spent at most 6 counted queries a tick
before the change. P37's Millford raid and P39's performance capture re-measure with raiders in the
town.

### The M7 polish (lane B): the human map's edge merge

Every chunk's navmeshes of a layer on one map, as `NavMaps` sets it up (`docs/systems/P24b.md`, "M7
polish"), the navigation server's own counts after one sync: the human map 70,832 edges, 45,015
merged, 455 connections between regions and 16 edge errors (c4_1, c4_2, c5_2 and c6_6, four each)
before the explicit merge scale; 70,840, 45,023, 455 and 0 after. The large (53,251 / 32,408 / 355)
and titan maps (43,909 / 25,796 / 572, gate regions included) are the same either way, as are the
test world's three. (Counted with the toll fort's tower on its new place, lane B's c5_5 rebuild; before
it the human map had 70,841 / 45,021 edges with the default scale, 70,849 / 45,029 with the explicit
one, the large map 53,249 / 32,407.) A carried walk at 16 m/s through the four chunks printed four edge-error warnings
before (one per region sync) and none after:

```
tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings --no-audio --mode=world --new-game \
  --scenario=world_walk --graphics=low --autoplay=1200 --walk-speed=16 \
  "--route=-300:780;60:450;120:-350;150:-650;380:-400;620:600;200:330"
```

### The 0.7.0-m7 release (the M7 gate and its polish)

The play link's build after the M7 polish merge (`tools/build_web.sh`, preset `Web`, no test content;
every record validates without `data/test`), checked in headless Chromium with SwiftShader on the
container's 4 cores (indicative: software WebGL). The merge's own check (`tools/check.sh --build
--slow --gate --audio`): 205 suites, 37,537 checks, 0 failures (default 48.3 s, slow 165.8 s, gate
267.4 s), the seams (64 chunks, 112 seams), 441 audio files bit-exact, the 120 s soak with 0 errors.

| Item | Result |
| --- | --- |
| `index.wasm` | 37,700,666 bytes; 12,528,700 as shipped (gzip, base64) |
| `index.pck` | 16,188,664 bytes (12,522,869 gzipped); 16,697,160 as shipped in two parts of 8,348,580 bytes: 15.92 MB of the M7 budget of 21 MB; the audio 61 % of its files |
| The page's download | about 29.2 MB (the engine 12.5 MB, the pck 16.7 MB) |
| `stream_check.mjs --world --audio` (the world's default route, no `--route`) | OK in its default form: 396.9 m in 47.4 s of game time (124.5 s of wall time), 4 region borders (Crownmarch, Drowned Steps, Greywood, Drowned Steps, Crownmarch), 0 thrash, at most 16 chunks loaded, 223.6 m of margin, streaming work max 7.7 ms, draw calls p50 40 / max 47, 0 console errors; 86.7 s of music with 283 holes over 50 ms (the longest 322.2 ms), every one placed on the main thread; peak live samples 57.0 MB of the 67.9 MB cap. The plan's criterion NOT MET here (the strict form is the owner's, on a GPU) |
| `audio_check.mjs` (the Valley) | OK in its default form: sound 0.3 s after the Hollow's music begins, 60.2 s of music with 179 holes over 50 ms (the longest 168.3 ms), every one placed on the main thread; peak live samples 37.0 MB of the 48.0 MB cap; 0 console errors. Criterion NOT MET here, as at M6 |
| The launcher's open-world start | One press arms the button ("Press again to start a new game in the open world"; the game does not start); the second starts the engine (5.9 s) with `--mode=world`; the first save, 21.6 s later, holds `"level": "level.world"`, respawn `world.cp.kingsgate_shelf`, stage 3, level 6; 0 console errors. Play still opens the title |
| Linux export (`builds/linux/Giantborn.x86_64`, 88,530,232 bytes) | The 120 s soak headless: 0 errors (fence breaks 2, loot 2, debris 10). An assisted novice Valley run (`--scenario=valley --bot-village=intimidate --bot-skill=novice --bot-seed=1 --bot-assist`): completed in 446.4 s of simulated time, 0 deaths, 0 breaches, 0 invariant failures, 0 errors, 0 warnings, CPU per tick p95 3.5 ms |
| Windows export (`builds/windows/Giantborn.exe`, 122,113,832 bytes, and `Giantborn.console.exe`) | Built; not launched (no Windows here) |

### The W21 merge (P35 and P36): the four regions' content

The Greywood and the Drowned Steps (P35) and the Aldmere March and the Stonehold (P36) replaced P25's
light content; their measurements, from `docs/systems/P35.md` and `docs/systems/P36.md` (plan §3.19,
§3.20), carried here at the merge.

**Static draw calls at `low`** (Xvfb, llvmpipe, `tests/support/world_draw_probe.gd`'s method: the
static world, the camera turned through four directions, the most of the four; with the giant in view
8 more each). Each package measured on its own branch. On the merged build the slow tier's
`tests/slow/test_world_build` (the settlements' budget of 40) read the Kingsgate shelf 33, Millford 35,
Brannock 40, Hollowmere 37, Fort Aldmere 40, Skarn 36 and Harrok's Hall 19 (with the giant 8 more each):
every settlement within 40.

| Viewpoint | Before (W20) | After | Package |
| --- | --- | --- | --- |
| Hollowmere's green (a settlement: budget 40) | 30 | 36 | P35 |
| The den's waystone | 34 | 39 | P35 |
| The Troll Den | 34 | 41 | P35 |
| The woodcutters' camp | 41 | 57 | P35 |
| The Needle | 37 | 36 | P35 |
| The great pines | 37 | 51 | P35 |
| The Hidden Grove | 38 | 38 | P35 |
| The Mere, south | 38 | 53 | P35 |
| The ferry landing | 40 | 42 | P35 |
| The drowned bell tower | 38 | 54 | P35 |
| The Titan's Bones | 34 | 52 | P35 |
| The sunken vault | 40 | 56 | P35 |
| The Kingsgate shelf | | 33 | P36 |
| Millford | | 35 | P36 |
| Brannock | | 40 | P36 |
| Fort Aldmere | | 40 | P36 |
| Skarn | | 35 | P36 |
| Harrok's Hall | | 19 | P36 |

The rise at P35's places (about 15 at the Mere and the camp) is its new breakables, each an intact mesh
and a frame or rack mesh within 220 m; every settlement holds the 40 budget. P36's engines are not drawn
beyond 300 m and the siege of Skarn's line exists only while the siege runs (before those, Skarn read 55
and Fort Aldmere 41).

**The web pck** (the release, `tools/build_web.sh --preset=Web`, no test content, every record
validating without `data/test`):

| Build | `index.pck` raw | As shipped | Share against W20 (a9f4cc0) |
| --- | --- | --- | --- |
| W20's merge (a9f4cc0) | 16,830,716 | 16.26 MB | |
| P35's branch | 17,142,508 | 16.38 MB in 2 parts | +311,792 raw, about +0.12 MB shipped (the chunks' props parts, the regions' data, scripts) |
| P36's branch | 17,078,996 | 16.34 MB in 2 parts | +248,280 raw, +82,148 shipped (0.08 MB) |
| **The W21 merge** (`--out=builds/web_w21`) | **17,390,820** (12,944,810 gzipped) | **17,259,748 bytes, 16.46 MB in 2 parts of 8,629,874** | +560,104 raw, about +0.20 MB shipped; the audio 56 % of its files |

16.46 MB of the 21 MB budget. The merge's check (`tools/check.sh --build --slow --audio --gate`): the
world rebuilt from both regions' layouts (a second build leaves the tree unchanged), the seams (64
chunks, 112 seams), 441 audio files bit-exact, 239 suites, 42,683 checks, 0 failures (default 56.2 s,
slow 201.0 s, gate 376.8 s), the 120 s soak with 0 errors.

### The M8 gate, lane m8y (boss actors and the yield prompt): the suites

The lane added five suites and one test (`docs/systems/P34.md`, "M8 gate"): `test_yield_prompt_input`
(0.10 s), `test_boss_no_grab` (0.19 s) and the F11 test in `test_yield_protocol` (0.15 s in all) in the
default tier; `test_yield_prompt_mashing` (1.3 s), `test_yield_prompt_wall_clock` (9.7 s: the review's
mashes in real time, by design) and `test_boss_sight` (3.3 s) in the slow tier. The lane's check
(`tools/check.sh --slow --gate --audio`, on wave 21 with the lane's commits): 244 suites, 44,445 checks,
0 failures; default 59.5 s (W21's merge: 56.2 s; budget 75 s), slow 221.7 s (201.0 s; 8 minutes), gate
380.3 s (376.8 s; 50 minutes); the 120 s soak with 0 errors. No frame-time or draw-call measurement
changes: the AI change (F36) acts only while a target in reach is hidden, and the 30 seeded boss runs
never meet that case.

### The M8 gate, lane m8b (battles and the encounter director): the suites

The lane added six suites and one test (`docs/systems/P30.md`, `P32.md`, `P34.md`, `P36.md`, "M8 gate"):
`test_formation_freed_members` (0.13 s), `test_battle_caps` (0.16 s), `test_battle_kill_xp` (0.19 s),
`test_condition_forge_factions` (0.04 s) and the F33 test in `test_boss_disengage` (0.30 s in all) in the
default tier; `test_iron_regiment_world` (8.9 s: the real world three times - the bailey's corners on
the desktop, the web battle with the gate garrison alive and come from Ballista Ridge) and
`test_fort_gate_world` (11.7 s: the banner and the parley with Aldmere at war, the road up from the war
camp) in the gate tier. The lane's check (`tools/check.sh --only=world,big --build-args=--chunks=c6_3,c5_1
--slow --gate`, on the round-1 merge with the lane's commits): the two chunks and the big builder's
scenes rebuilt (no committed file changes), the seam check (16 chunks, 23 seams), 254 suites, 44,950
checks, 0 failures; default 57.9 s (budget 75 s), slow 210.7 s (8 minutes), gate 415.0 s (50 minutes;
the lane's two gate suites are 20.6 s of it); the 120 s soak with 0 errors (2 fences broken, 2 loot
awards, the debris pool at 10). Path queries: a formation's re-path is one of NavQuery's eight queries
a tick, not two (F25). The battle's room (`EncounterDirector.p34_reserve`, `p34_make_room`) walks the
battle's planned units (about 40) only while a battle is engaged; no frame-time or draw-call
measurement changes.

### The M8 gate, lane m8s (saves, shrines, the HUD message line and world layout): the suites

The lane added seven suites, one test and two rows ("M8 gate" in `docs/systems/P13.md`, `P20.md`,
`P27.md`, `P33.md` and `P35.md`). In the default tier: `test_shrine_choices_saved` (F15, 0.51 s),
`test_shrine_panel_fit` (F17, 0.39 s), `test_hud_messages` (F30, 0.14 s: all 109 shipped refusal,
size-gate and notice texts on the message line at 1280 x 720), the drive-out rows of
`test_checkpoint_triggers` (F38; 0.32 s in all) and the F5 test of `test_npc_talker` (0.07 s in all).
In the slow tier: `test_world_talkers` (F5, 0.08 s). In the gate tier: `test_den_checkpoints` (F38,
1.7 s), `test_world_shrine_pads` (F4, 0.74 s) and `test_bell_reach` (F45, 1.0 s);
`test_drowned_walkthrough` now rings its bells with real light swings (4.3 s in all).

The lane's check (`tools/check.sh --slow --gate --only=world --build-args=--chunks=c1_4,c4_4`, run on
round 1's merge (46bce55) with the lane's commits):
- The world rebuilt c1_4 and c4_4 with their neighbours (18 chunks, 21.7 s) and left the tree
  unchanged. The seams held (18 chunks, 27 seams).
- 255 suites, 44,833 checks, 0 failures. Default 55.1 s (lane m8y: 59.5 s; budget 75 s), slow
  214.5 s (221.7 s; budget 8 minutes), gate 398.0 s (380.3 s; budget 50 minutes).
- The 120 s soak had 0 errors. The whole check took 12 min 7 s.

No frame-time or draw-call measurement changes, and none was re-measured:
- A wrapped message is still one label, and the message labels keep the HUD's batching rules
  (`test_hud_layout`).
- The turned Greywood shrine and the lowered fourth bell (3 m lower) add no mesh.

### The M8 gate, lane m8q (quests, dialogue and tutorials): the suites

Lane m8p owned this file in round 3, so the round's merge records lane m8q's suites from the lane's check
("M8 gate" in `docs/systems/P13.md`, `P27.md`, `P29.md`, `P32.md`, `P35.md` and `P36.md`). In the default
tier: `test_m8_gate_quests` (new; F39, F6, F22, F29, F34, F42, F46: 111 checks, 0.68 s), three F28 and
F32 tests in `test_tutorial` (123 checks, 4.55 s in all; 1.10 s on the base) and the F22 test in
`test_journal` (0.08 s in all). In the slow tier: `test_m8_gate_tutorials` (new; F28, F32: main.tscn, a
New Game in the world and the Kings' Door, 35 checks, 17.4 s). In the gate tier:
`test_main_thread_combinations` rewritten for F3 (eight orders through the deeds' own writers, a
checkpoint and reload after every stage: 876 checks, 10.7 s; 207 checks and 2.9 s on the base), three F39
and F6 tests in `test_aldmere_walkthrough` (237 checks, 4.6 s in all; 4.3 s on the base), and
`test_drowned_walkthrough` (F42, 4.6 s) and `test_stonehold_walkthrough` (F29, 23.0 s) with their new
checks.

The lane's check (`tools/check.sh --slow --gate --only=world --build-args=--chunks=c4_2,c3_1`, on round
2's merge (29ec501) with the lane's commits, e3efe26): the world rebuilt c4_2 and c3_1 with their
neighbours and left the tree unchanged; the seams held (14 chunks, 20 seams); 263 suites, 45,819 checks,
0 failures; default 60.9 s (the base 56.4 s; budget 75 s), slow 229.1 s (211.8 s; 8 minutes), gate
445.2 s (424.1 s; 50 minutes); the 120 s soak with 0 errors (2 fences broken, 2 loot awards, the debris
pool at 10). The whole check took 13 min 16 s. The lane re-measured no frame time or draw calls: the size
gates' longer messages are text in two props parts (c4_2, c3_1), and the other fixes are data and quest
and tutorial logic.

### The M8 gate, lane m8p (streaming steps, draw calls and the 0.8.0-m8 text)

**F26: the props dependencies load behind the loading screen.** A chunk's props sub-scenes depend on the
world's runtime scripts (FortBattle, StoneThrone, ForgeFire, ConditionForge, BeaconFire, ...) and shared
scenes (the siege engines, the rockfall, the toppled statue, the crate, the shrine, ...); TerrainChunk loaded
each the first time a chunk that uses it streamed in, one `props_dep` step each, synchronously in
deterministic streaming (headless) and on the web (no loader thread). `level.world`'s `preload` list (the
44 dependencies) is now loaded by `WorldRoot` at `_ready`, inside the level build behind the loading screen,
and kept for the process's life (`docs/systems/P24a.md`, "M8 gate").

The review's stage-6 walk (headless, deterministic streaming, carried at 16 m/s from Aldmere into the
Stonehold, 1,111 m; the command below), two runs each on the round-2 merge (29ec501) and on the lane:

| | `props_dep` steps (the walk) | `props_dep` max | Worst work frame | Work p99 | Heaviest other step |
| --- | --- | --- | --- | --- | --- |
| The review (56d5242, three machines' loads) | 5 | 9.8-17.6 ms | 9.9-17.6 ms | | |
| Before (29ec501) | 5 | 11.06 / 10.33 ms | 11.07 / 10.34 ms | 5.53 / 7.23 ms | `props_load` 2.35 / 2.40 ms |
| After (lane m8p) | 0 | - | 4.58 / 4.00 ms | 3.60 / 2.62 ms | `props_load` 3.10 / 2.42 ms |

The first-time loads of the run (the review's timing patch on the base: the starting ring's and the first
point's, then the walk's five - moot_arena.gd, forge_fire.gd, size_gate.gd, stone_throne.gd,
siege_catapult.tscn): fort_battle.gd 18.8 ms, forge_fire.gd 14.0, stone_throne.gd 11.6, beacon_fire.gd
10.1, rockfall.tscn 9.5, condition_forge.gd 8.9, toppled_statue.tscn 8.8, size_gate.gd 5.9,
siege_catapult.tscn 4.4 (and smaller ones). The preload costs
155-187 ms headless on the first world load of a run (44 paths; 0 later: the cache outlives the level), and
static memory about +0.9 MB (the walk's peak 201.7 -> 202.6 MB). Streaming every chunk that has props, one
after another (`tests/slow/test_world_preload.gd`): before, 21 `props_dep` steps, max 20.5 ms, 155 ms in
all; after, none. Its heaviest steps after are the largest props parts' loads from the source tree's text
scenes: `c1_2_0.tscn` (78 KB) 10.0 ms, `c2_6_0` (68 KB) 8.7 ms, `c4_5_0` (59 KB) 7.5 ms, `c0_2_0` (50 KB)
7.0 ms (headless from the project folder; exports ship the scenes in binary form, and the web's
`props_load` measured below). The walk's CPU per tick: p95 4.2-4.3 ms (budget 8); its slowest ticks
12-19 ms are encounters spawning (the c6_2 tick that read 29 ms before reads 12-17 ms).

On the web (the release build of the lane, `tools/build_web.sh --out=builds/web_m8p`; `stream_check.mjs
--world --audio` on the review's Stonehold route at 8 m/s, stage 6; headless Chromium with SwiftShader on
the container's four shared cores, indicative; the review's run on 56d5242 is the before):

| | The review (56d5242) | Lane m8p |
| --- | --- | --- |
| `props_dep` steps | 5, max 41.7 ms (93.3 ms in all) | 0 |
| Streaming work p50 / p99 / max | 0.8 / 17.0 / 41.7 ms | 0.6 / 5.5 / 6.6 ms |
| The heaviest other steps | `rows` 11.1, `scenery` 7.7, `nav_add` 6.9, `props_add` 5.6 ms | `props_add` 6.6 (a props part's instancing), `ground` and `scenery` 2.4-2.5, `props_load` 1.7 ms |
| Page frames p50 / p99 / worst (walking) | 416.7 / 649.9 / 1,066.7 ms | 266.7 / 383.4 / 549.9 ms |
| Draw calls (rendered, actors in view) p50 / max | 51 / 141 | 42 / 126 |
| Play to the walk | 51.1 s | 42.4 s (the preload included) |
| The walk | 1,101.6 m, 11 loads, 7 unloads, 0 thrash, 236.2 m of margin | the same, 233.8 m of margin |
| Console errors while running | 0 | 0 |
| Music | criterion NOT MET (1,019 holes, every one on the main thread) | NOT MET (969 holes, every one on the main thread; the default form OK) |

The frames are software WebGL's on loaded shared cores (the frame budget is the owner's on a GPU); the
streaming steps are what the fix changes: no `props_dep` step during play on the web either.

**F27: the merge pass.** Plan §5.2's 40 static draw calls a view at `low` hold at every viewpoint, not
only the settlements. Attributing each view's calls to its nodes showed what the M8 places drew: the two
reward racks' weapons on display (six and seven parts) at any distance, every siege engine as four calls
(one per material), every framed prop (the bells, the den's wall) as two, and the waystones (two each),
the cairns and the ledge chests at any distance. Since the lane: WeaponRack's weapon fades with its rack
(P08.md), the siege builder merges an engine into one vertex-coloured mesh a state (P32.md), the breakable
kit draws a frame in its Intact and Broken meshes (P35.md), and the waystones, the cairns and the ledge
chests fade with the scenery (P25.md). Gameplay, collision and navigation are unchanged; the world rebuilt
25 chunk props parts and nothing else (`docs/systems/P25.md`, "M8 gate").

`tests/support/world_draw_probe.gd` (Xvfb 640 x 360, llvmpipe, `low`, no director, the stage-3 camera
turned through four directions, the most of the four; the M8 places after the shelf and the settlements,
so earlier views' chunks stay loaded as in play, up to 25):

| Viewpoint | The review (its own order) | Before (29ec501) | After (lane m8p) | With the giant |
| --- | --- | --- | --- | --- |
| The Kingsgate shelf | | 33 | 31 | 39 |
| Millford's green | | 35 | 33 | 41 |
| Brannock's green | | 40 | 38 | 46 |
| Hollowmere's green | | 37 | 29 | 37 |
| Fort Aldmere's gate | | 40 | 28 | 36 |
| Skarn's green | | 36 | 28 | 36 |
| Harrok's Hall | | 19 | 19 | 27 |
| The woodcutters' camp | 49 | 53 | 39 | 47 |
| The great pines | 59 | 59 | 40 | 48 |
| The bell tower | 50 | 50 | 30 | 38 |
| The Titan's Bones | 50 | 50 | 31 | 39 |
| The sunken vault | 59 | 59 | 40 | 48 |
| The Mere of Kings | 47 | 47 | 40 | 48 |
| The troll den | 48 | 48 | 36 | 44 |
| The war camp | 46 | 46 | 26 | 34 |
| The Moot battery | 38 | 38 | 27 | 35 |
| Ballista Ridge | 45 | 45 | 30 | 38 |

The great pines, the sunken vault and the Mere sit at 40 exactly; what is left there is terrain (8-11
calls), water (3-6), scenery and the structures meshes (12-14), the skyline (2) and props within 220 m
(the supply crates and the rockfalls two calls each, the great pines two, a bell, a cairn). Their next
levers, for whoever adds a prop there: one vertex-coloured mesh for the crate (P08's world_props
builder), the rockfall and the great pine (P26's world_props2), each one call fewer. With actors in view
the total stays within 250 (the review's battles peaked at 150 at `low`, before the HUD's about 10, with
the engines' four calls each; they are one each now).

**F31.** `config/version` 0.8.0-m8: `tools/build_web.sh` applies the 23 MB budget; the release build
ships `index.pck` 17,417,588 bytes (12,970,337 gzipped), 17,293,784 bytes as shipped, 16.49 MB in two
parts of 8,646,892 (the audio 57 % of its files); the page's download about 29.0 MB with the engine (12.5
MB), so the launcher's "About 30 MB" holds.

**The lane's suites:** `test_world_preload` (19 ms), `test_world_draw_merge` (52-180 ms) and
`test_launcher_notes` (7 ms) in the default tier; `test_world_preload` (slow, 1.1-1.7 s: the world built
and every chunk with props streamed); `test_world_build` renders seventeen views now (19.2 s, 774
checks; it was 10.6 s with seven on the base). `tools/check.sh --only=siege,world --slow --gate` on the
lane's code (13.5 minutes): the siege and world builders wrote the same bytes as the committed outputs
(a second build), the seam check passed (64 chunks, 112 seams), 265 suites and 45,329 checks with 0
failures - default 59.0 s (the base 56.4), slow 227.5 s (211.8), gate 443.6 s (424.1) - and the 120 s
autoplay had 0 errors.

### The M8 gate, fix-up round 1 (lane m8-fixup-1): the suites and the merge's check

The audit's fix-up lane left this file to the merge (its merge notes), so the merge records its suites from
the merge's check, against round 3's merge (f231b95). The fixes and their tests are in the "M8 gate" and
"Fix-up 1" notes of `docs/systems/P05.md`, `P11b.md`, `P13.md`, `P20.md`, `P34.md`, `P35.md`, `P36.md`
and `P37.md`.

- **Default tier:** `test_world_quest_saves` (new; N4.1, N4.2: 50 checks, 0.48 s) and the lane's tests in
  eight suites - `test_checkpoint_triggers` (F38), `test_world_events` (N4.4, N4.8; F2's test now steps
  past the director's own check), `test_m8_gate_quests` (N2.3, N3.2), `test_yield_prompt_input` (N3.1),
  `test_wander_director` (N3.3), `test_civilians_factions` (N4.7), `test_boss_disengage` (N4.5, N4.6) and
  `test_shrine` (F4): 171 checks and about 0.7 s more (3.25 s in all; the eight took 2.53 s on the base).
- **Gate tier:** `test_den_checkpoints` (F38 with the whelps aware: 51 checks, 3.8 s; 22 checks and 1.8 s
  on the base), `test_world_shrine_pads` (F4: 14 checks, 1.9 s; 7 and 0.8 s), `test_stonehold_walkthrough`
  (N4.6: 95 checks, 24.6 s; 87 and 22.9 s) and `test_drowned_walkthrough` (N2.2: 50 checks, 4.4 s; 48 and
  4.5 s): 46 checks and about 4.8 s more. No slow suite changed.

The lane's check (`tools/check.sh --slow --gate` on its head, f5c6e4f, with another lane's check running on
the machine): 268 suites, 46,260 checks, 0 failures; default 64.0 s, slow 235.0 s, gate 432.2 s; the 120 s
soak with 0 errors.

The merge's check (`tools/check.sh --build --slow --audio --gate` on the merge, 520a7c0, after an import,
a full build and an import of its own): both full builds (every builder, the world included) wrote the
committed outputs byte for byte, so nothing was regenerated; the seam check passed (64 chunks, 112 seams);
the audio pipeline's 35 tests passed and its 441 files regenerated bit-exact; 268 suites, 46,260 checks
(round 3's merge: 267 and 46,042), 0 failures; default 58.1 s (round 3's merge: 59.8 s; budget 75 s), slow
238.0 s (236.1 s; 8 minutes), gate 468.4 s (436.0 s; 50 minutes: `test_valley_audio_determinism`, which the
lane did not touch, took 12.6 s more, the lane's gate suites 4.8 s); the 120 s soak with 0 errors (2 fences
broken, 2 loot awards, the debris pool at 10). The whole check took 17 min 29 s. No frame time or draw
calls were re-measured: the lane changed no builder, layout, chunk, generated output or audio.

### The M8 gate, fix-up round 2 (lane m8-fixup-2): the suites and the merge's check

The re-audit's fix-up lane left this file to the merge (its merge notes), as round 1's did, so the merge
records its suites from the merge's check, against fix-up round 1's merge (e3aa0ea). The fixes and their
tests are in the "M8 gate" notes of `docs/systems/P27.md`, `P34.md`, `P36.md` and `P37.md` (N4.4: a world
event left behind leads nothing after the campaign; N4.6: the way out to Harrok's challenge stone is the
fight's ground).

- **Default tier:** `test_world_events` (N4.4: 125 checks, 0.46 s; 105 and 0.33 s on the base) and
  `test_boss_disengage` (N4.6: 53 checks, 0.91 s; 42 and 0.35 s): 31 checks and about 0.7 s more.
- **Gate tier:** `test_stonehold_walkthrough` (N4.6, the walk from the ring to the challenge stone and
  back: 104 checks, 21.9 s, and 22.1 s in the lane's check; 95 checks and 24.6 s in fix-up round 1's
  merge's check): 9 checks more. No slow suite changed.

The lane's check (`tools/check.sh --slow --gate` on its head, d05f9e9): 268 suites, 46,300 checks, 0
failures; default 60.2 s, slow 239.8 s, gate 425.6 s; the 120 s soak with 0 errors (2 fences broken, 2 loot
awards, the debris pool at 10).

The merge's check (`tools/check.sh --build --slow --audio --gate` on the merge, 241bf80, after an import,
a full build and an import of its own): both full builds (every builder, the world included) wrote the
committed outputs byte for byte, so nothing was regenerated; the seam check passed (64 chunks, 112 seams);
the audio pipeline's 35 tests passed and its 441 files regenerated bit-exact; 268 suites, 46,300 checks
(fix-up round 1's merge: 268 and 46,260), 0 failures; default 65.0 s (fix-up round 1's merge: 58.1 s;
budget 75 s: the merge's tree is the lane's head's, whose own check took 60.2 s, and the difference is
spread over the suites, the most in `test_ship_docs`, 1.9 s against 0.4 s), slow 238.7 s (238.0 s; 8
minutes), gate 414.5 s (468.4 s; 50 minutes); the 120 s soak with 0 errors (2 fences broken, 2 loot awards,
the debris pool at 10). The whole check took 16 min 38 s. No frame time or draw calls were re-measured: the
lane changed no builder, layout, chunk, generated output or audio.

### The M8 screenshot pass, lane m8v (trees that fade, the lock line, the riders)

**V1: the trees' fade** (`docs/systems/P25.md`, "M8 screenshot pass"). The world's two tree meshes and
the Valley's tree MultiMeshes are drawn with `assets/shaders/scenery_fade.gdshader` instead of the vertex
material: the same MultiMeshes and the same number of draw calls (another material, no node more), a
world position per vertex, and per fragment two cone tests and, inside a cone or near the camera, an
ordered-dither discard. Its cost, measured in one process with the trees switched between the fade and
the old material every 40 frames (six rounds, 240 frames each; Xvfb 1280 x 720, llvmpipe on the
container's shared cores, `low`; the viewport's measured render time, which on llvmpipe is the CPU's
rasterising - indicative, the frame budget is the owner's on a GPU):

| Place (stage 4, the arm at 15.5 m) | Render p50 / mean, the fade | The old material | Frame p50 / mean, the fade | The old material |
| --- | --- | --- | --- | --- |
| The Hollowmere waystone (the Greywood's pines all round, several in the cones) | 185.6 / 188.4 ms | 172.4 / 181.7 ms | 206.2 / 211.5 ms | 197.7 / 207.6 ms |
| The way into the Matriarch's den | 128.7 / 130.5 ms | 128.5 / 130.1 ms | 160.2 / 161.4 ms | 158.9 / 161.4 ms |

At most about 4 % of a frame (the render mean +3.7 % among the densest pines; nothing at the den), from
the fragments of the trees on screen. The draw calls the before and after captures counted at the same
views: Hollowmere 83 and 83, the den approach 121 and 121. The web build (`tools/build_web.sh
--out=builds/web_m8v`, the release preset) ships `index.pck` 17,441,828 bytes (12,982,854 gzipped),
17,310,472 as shipped, 16.51 MB in two parts of the 23 MB budget; the shader and its four materials
are a few kilobytes. `node tools/web/stream_check.mjs --build=builds/web_m8v --world` (headless
Chromium, SwiftShader, the world's default 397 m route across four region borders): OK - console errors
0 (the shader compiles in WebGL2), failed requests 0; streaming work p50 0.8 / p99 5.7 / max 9.3 ms, 6
loads, 3 unloads, no thrash, 224.1 m of margin; draw calls p50 38, max 54; page frames p50 266.7, p99
400.0 ms (software WebGL, indicative); Play to the walk 45.0 s.

**The lane's suites** ("M8 screenshot pass" in `docs/systems/P25.md`, `P26.md`, `P27.md`, `P32.md`,
`P34.md` and the others it names). In the default tier: `test_scenery_fade` (new; V1: 110 checks,
0.11 s), V2's test in `test_hud_layout` (0.40 s in all), V3's in `test_battle_boss` (0.41 s in all) and
`test_cavalry` (0.10 s in all). In the slow tier: `test_tree_fade_world` (new; V1: four places on the
real world and the Valley, 38 checks, 4.2 s) and `test_world_cavalry` (new; V3: Fort Aldmere's Charge and
the war camp on the real world, 19 checks, 10.6 s). No gate suite changed; `test_bosses_seeded`,
`test_iron_regiment_world` and `test_world_events_real` pass with the battle's alert and the riders'
leash. `tools/check.sh --slow --gate --only=valley,world` on the lane's code (09377c3, 13.9 minutes): the
valley and world builders wrote the same bytes as the committed outputs, the seam check passed (64
chunks, 112 seams), 270 suites and 46,249 checks with 0 failures - default 64.1 s (budget 75 s), slow
253.4 s (8 minutes), gate 439.0 s (50 minutes) - and the 120 s autoplay had 0 errors (2 fences broken, 2
loot awards, the debris pool at 10).

**The fix-up** (the verifier's two findings: "M8 screenshot pass" in `docs/systems/P32.md`, `P10a.md` and
`P25.md`). In the default tier: `test_scenery_fade` gains the shader's own rule run against `SceneryFade`
(`tests/support/shader_rule.gd`; 150 checks, 0.25 s in all), `test_cavalry` a rider beside the giant at
its leash's edge (42 checks, 0.12 s in all) and `test_encounter_director` an alert group's freshest
knowledge (1.10 s in all). In the slow tier: `test_world_cavalry` gains the giant among the war camp's
pickets (23 checks, 15.4 s in all). No frame cost to speak of: the leash's turn tries at most eleven
bearings, and only when the leash's edge would leave the giant inside a rider's charge window; the alert
share reads every member of an active alert group each tick (it read until the first aware one); the
shader is unchanged. `tools/check.sh --slow --gate --only=valley,world` on 24be0e3 (about 14 minutes): the
valley and world builders wrote the same bytes as the committed outputs, the seam check passed (64 chunks,
112 seams), 270 suites and 46,305 checks with 0 failures - default 58.0 s (budget 75 s), slow 250.5 s (8
minutes), gate 427.7 s (50 minutes) - and the 120 s autoplay had 0 errors (2 fences broken, 2 loot awards,
the debris pool at 10).

**The merge's check** (`tools/check.sh --build --slow --audio --gate` on the merge with the FOLLOWUPS rows
after it, 9a47f2d, after an import, a full build and an import of its own): both full builds (every
builder, the world with the lane's tree materials included) wrote the committed outputs byte for byte, so
nothing was regenerated (the rebuild-twice check); the seam check passed (64 chunks, 112 seams); the audio
pipeline's 35 tests passed and its 441 files regenerated bit-exact; 271 suites, 46,563 checks (fix-up round
2's merge: 268 and 46,300), 0 failures; default 63.3 s (fix-up round 2's merge: 65.0 s; budget 75 s), slow
256.5 s (238.7 s; 8 minutes: the lane's two new slow suites), gate 423.8 s (414.5 s; 50 minutes); the 120 s
soak with 0 errors (2 fences broken, 2 loot awards, the debris pool at 10). The whole check took 17 min 6 s.

### The 0.8.0-m8 release (the M8 gate, its fixes and the release patch)

The play link's build after the M8 gate, its fix-up rounds and the screenshot pass's lane m8v
(`tools/build_web.sh`, preset `Web`, no test content: `pck_files.py` finds none of the 2,746 packed files
in `scenes/test/`, `assets/test_world/` or `data/test/`; every record validates without `data/test`),
checked in headless Chromium with SwiftShader on the container's 4 cores, which another agent's checks
shared (indicative: software WebGL). The merge's own check (`tools/check.sh --build --slow --audio --gate`
on 9a47f2d; the release's base, 47a2fe8, adds only that check's record, above): 271 suites, 46,563 checks,
0 failures (default 63.3 s, slow 256.5 s, gate 423.8 s), both full builds byte for byte, the seams (64
chunks, 112 seams), 441 audio files bit-exact, the 120 s soak with 0 errors. The release's own
`tools/check.sh` (the default tier, with the launcher's notes, the new check tool and this record): 204
suites, 36,577 checks, 0 failures - default 88.4 s, over its 75 s budget only under another agent's Godot
runs on the 4 cores (load average 6-8; the merge's check took 63.3 s) -, the 120 s soak with 0 errors (2
fences broken, 2 loot awards, the debris pool at 10), 2 min 22 s in all. The launcher's notes (lane m8p's)
gained the trees that fade between the camera and the giant, Fort Aldmere's portcullis, which holds the
giant in the bailey until the Iron Regiment is beaten (the one arena he cannot walk out of), and what the
scripted runs cover (every pair of oaths in either order).

**The release patch (lane m8r).** The release check of the candidate (5e8e972) found a blocker, R1: a
checkpoint request held back before Fort Aldmere's battle by aware enemies was committed mid-battle the moment
the Wall's last unit fell, and after a death, or a quit and Continue, the next attempt shut the giant in the
bailey with a Wall the director never brought back (Wall 0/24, the battle stuck engaged, the crown's breach
lost for that save). Lane m8r fixed it, with two smaller items (`docs/systems/P34.md`, `P06.md`, `P36.md`,
`P19.md` and `P20.md`, "M8 release"):

- **R1.** No checkpoint is committed while a boss fight or a battle is engaged (GameSession's fight blocker:
  ordinary and completion requests and travel wait for the fight's end, its reset or a disengage, and a death
  drops them with the attempt); the fight's own end is still checkpointed. A battle starts every attempt
  afresh, repairs a save written mid-battle as it loads (the portcullis open, the Wall whole), and never waits
  on units that will never come. Harrok's talk ending chosen mid-duel ends the duel without a victory
  (`boss_disengaged` "yielded_talk": the yield stinger and the end checkpoint `boss_yielded_talk`, no
  defeated flag). New suites: `test_battle_reload` (default, 83 checks, 1.07 s), `test_fight_checkpoints`
  (default, 62 checks, 0.23 s) and `test_iron_regiment_reload` (gate, the real fort, 87 checks, 2.9 s); more
  checks in `test_checkpoint_triggers`, `test_audio_director` and `test_title_checkpoint_names`. Each new
  test fails on the candidate.
- **R2.** The title's saved-game line names where Continue wakes the giant (an m7 save after the Brannock
  force: "at the Kingsgate shelf waystone").
- **R3.** `docs/plans/FOLLOWUPS.md` ("From the M8 release check"): the novice bot does not win the Iron
  Regiment unassisted at stage 4 or 5; its difficulty is left for P39's balance pass.

The merge's check (`tools/check.sh --build --slow --audio --gate` on the merge, a0d59b7, after an import, a
full build and an import of its own): both full builds (every builder, the world included) wrote the committed
outputs byte for byte, so nothing was regenerated; the seam check passed (64 chunks, 112 seams); the audio
pipeline's 35 tests passed and its 441 files regenerated bit-exact; 274 suites, 46,823 checks (the release's
merge, 9a47f2d: 271 and 46,563), 0 failures; default 64.9 s (budget 75 s), slow 249.0 s (8 minutes), gate
423.5 s (50 minutes); the 120 s soak with 0 errors and 0 warnings (2 fences broken, 2 loot awards, the debris
pool at 10). The whole check took about 17 min. The web release was rebuilt from the merge
(`tools/build_web.sh`, preset `Web`; still no test content in the 2,746 packed files, every record valid
without `data/test`) and checked again in headless Chromium (the machine otherwise idle, load average under
1.5); the table gives the patch's numbers, with the candidate's where they differ. No frame time or draw
calls were re-measured natively: the lane changed no builder, layout, chunk, generated output or audio.

| Item | Result |
| --- | --- |
| `index.wasm` | 37,700,666 bytes; 12,528,700 as shipped (gzip, base64), as at 0.7.0-m7 |
| `index.pck` | 17,457,348 bytes (12,998,617 gzipped); 17,331,492 as shipped in two parts of 8,665,746 bytes (the host's cap is 15 MB a part): 16.53 MB of the M8 budget of 23 MB; the audio 9.28 MB, 56.6 % of its files (the candidate: 17,452,804 bytes, 17,326,012 as shipped in two parts of 8,663,006, 16.52 MB) |
| The page's download | about 29.9 MB (the engine 12.5 MB, the pck 17.3 MB; 28.5 MB on the launcher's meter, which counts in MiB), so its "About 30 MB" holds |
| `stream_check.mjs --world --audio` (the world's default route, no `--route`) | The patch: OK in its default form: 396.9 m in 47.4 s of game time (124.5 s of wall time; Play to the walk 36.7 s), 4 region borders, 3 seams, 6 loads, 3 unloads, 0 thrash, at most 16 chunks loaded, 226.3 m of margin, streaming work p50 0.8 / p99 6.1 / max 13.2 ms, draw calls p50 38 / max 58, 0 console errors while the game ran (the one at exit is the engine's audio teardown), 0 failed requests; 86.7 s of music with 279 holes over 50 ms (the longest 403.4 ms), every one placed on the main thread (357 long tasks, the longest 458 ms); peak live samples 57.1 MB of the 67.9 MB cap; page frames p50 233.4 / p99 333.4 / worst 449.9 ms. The candidate: OK in its default form: 396.9 m in 47.4 s of game time (160.4 s of wall time; Play to the walk 47.8 s), 4 region borders (Crownmarch, Drowned Steps, Greywood, Drowned Steps, Crownmarch), 3 seams, 6 loads, 3 unloads, 0 thrash, at most 16 chunks loaded, 225.1 m of margin, streaming work p50 0.8 / p99 6.1 / max 7.0 ms, draw calls p50 38 / max 58, 0 console errors while the game ran (the one at exit is the engine's audio teardown, as at M7), 0 failed requests; 111.9 s of music with 354 holes over 50 ms (the longest 478.9 ms), every one placed on the main thread (355 long tasks, the longest 499 ms); peak live samples 57.1 MB of the 67.9 MB cap; page frames p50 300.0 / p99 466.6 / worst 516.6 ms. The plan's criterion NOT MET here (the strict form is the owner's, on a GPU) |
| `audio_check.mjs` (the Valley) | The patch: OK in its default form: Play to the title's music 5.5 s, New Game to the Hollow 6.8 s, sound 0.34 s after the Hollow's music begins, 60.2 s of music with 153 holes over 50 ms (the longest 246.7 ms), every one placed on the main thread (432 long tasks, the longest 315 ms); peak live samples 37.0 MB of the 48.0 MB cap; 0 console errors, 0 failed requests. The candidate: OK in its default form: Play to the title's music 5.3 s, New Game to the Hollow 8.4 s, sound 0.28 s after the Hollow's music begins, 60.3 s of music with 241 holes over 50 ms (the longest 409.3 ms), every one placed on the main thread (302 long tasks, the longest 471 ms); peak live samples 37.0 MB of the 48.0 MB cap; 0 console errors, 0 failed requests. Criterion NOT MET here, as at M6 and M7 |
| The launcher's two starts (`tools/web/world_start_check.mjs`, new) | The patch: OK. Play starts the engine (6.0 s) with no game arguments, no save at the title, and Enter writes the Valley's first save 18.9 s later; one press of "Start in the open world" only arms it (nothing of the engine fetched) and it disarms 6 s later; two presses start the engine (6.9 s) with `['--', '--mode=world']`, and the first save, 7.3 s later, holds `"level": "level.world"`, respawn `world.cp.kingsgate_shelf`, stage 3, level 6; 0 console errors and 0 failed requests in both. The candidate: OK. Play starts the engine (5.9 s) with no game arguments; the title writes no save, and Enter (New Game) writes the Valley's first save 30.1 s later (`"level": "level.valley"`, respawn `valley.shrine.hollow`). One press of "Start in the open world" only arms it ("Press again to start a new game in the open world"; the gate stays and nothing of the engine is fetched), and it disarms 6 s later; two presses start the engine (7.1 s) with `['--', '--mode=world']`, and the first save, 7.7 s later, holds `"level": "level.world"`, respawn `world.cp.kingsgate_shelf`, stage 3, level 6. 0 console errors and 0 failed requests in both |
| Linux export (`builds/linux/Giantborn.x86_64`, 89,896,096 bytes) | The candidate's (not rebuilt for the patch). The 120 s soak headless: 0 errors, 0 warnings (fence breaks 2, loot 2, debris 10). An assisted novice Valley run (`--scenario=valley --bot-village=intimidate --bot-skill=novice --bot-seed=1 --bot-assist --perf`): completed in 446.4 s of simulated time, as at 0.7.0-m7, 0 deaths, 0 breaches, 0 invariant failures, 0 errors, 0 warnings (one stuck moment on the causeway, cleared by a side-step jump; no teleport); CPU per tick p50 2.7 / p95 9.4 ms with another agent's Godot runs on the 4 cores (load average 6-8; 3.5 ms p95 at 0.7.0-m7) |
| Windows export (`builds/windows/Giantborn.exe`, 123,479,696 bytes, and `Giantborn.console.exe`, 188,928 bytes) | The candidate's (not rebuilt for the patch). Built; not launched (no Windows here) |

### The M9 performance captures (P39, plan §6.3)

Plan M6-M9 §6.3's captures that need no merged code, on the measurement lane's branch (`pkg/P39`: `wave-22` with
P39's tuning, its bot fixes and the measurements below; the game code of commit `00a2bad`). The container as above: 4
shared CPU cores, no GPU, a debug build from the project folder (text scenes). **Two sets, both indicative.** The
numbers below are the second set, taken on 13 November after a container restart, one process at a time with nothing
else running on the machine (the other W23 lane, P39f, had finished; the first runs after the restart read the
game's files from a cold cache). The first set, taken on 12 November while lane P39f worked beside them and, for
the rendered captures and the chase, two of P39's own bot runs shared the cores (load average 3-4; the headless
walk and the headless formation stress on an idle machine), is given in brackets where it differs. The confirmation
phase repeats them on the merged code. The web world (`world_check.mjs`, `stream_check.mjs --world --audio`) is lane
P39f's (`docs/systems/P39f.md`).

**The world walk** (§6.3: "a route through every region at stage 6 sprint, a settlement and a border walk"). The
world's default route (`walk_route`, about 400 m) is the web checks', so the capture gives its tour with `--route`:
from the Kingsgate shelf down the King's Road through Brannock's green, a border walk across the Crownmarch and the
Drowned Steps east of Brannock, the Drowned Steps' Mere road west into the Greywood to Hollowmere, back east past the
bell tower and the Titan's Bones, Fort Aldmere's gate and the Ironway, up the ramp to Skarn and along the high
Ironway past the Moot battery to Harrok's Hall: 50 points, 5,555 m, every region (the Crownmarch, the Drowned Steps,
the Greywood, the Drowned Steps again, Aldmere, the Stonehold), 25 seams, carried at 16 m/s (the stage-6 sprint) at
stage 6, AI on (the encounters on the way engage the invulnerable giant). The command is under "Commands" below.

| | Headless (deterministic streaming: every step on the main thread) | Rendered (Xvfb 640 x 360, llvmpipe, `low`; threaded resource loads) |
| --- | --- | --- |
| Walk | 5,555.3 m in 342.6 s, finished, 0 errors, 0 warnings, no check failure | the same, 5,555.7 m |
| Streaming | 62 loads, 56 unloads, 0 thrash, at most 16 chunks loaded, the least margin 250.3 m; work per frame p50 0.52 / p99 6.91 / max 12.48 ms [0.63 / 7.50 / 17.72]; the heaviest step a `props_load` 12.47 ms (43 loads, 155.1 ms in all: a props part's text scene parsed, P39f's finding) [17.71 ms; and a `data` step of 13.82 ms, 0.41 ms now]; `nav_load` at most 1.53 ms | 0 thrash, the least margin 248.7 m; work per frame p50 0.10 / p99 4.24 / max 6.77 ms [0.08 / 4.14 / 4.60] (the resource loads off the main thread: `nav_request` steps) |
| CPU per tick | p50 2.79 / p95 5.81 / p99 7.87 / max 22.5 ms [2.57 / 5.32 / 7.18 / 19.3] (the slowest ticks in the Drowned Steps' c3_3 and the Greywood's c1_4 and c1_3: encounters spawning); `sim_ms` p95 4.74 | p50 4.30 / p95 7.83 / p99 10.0 / max 41.4 ms [3.17 / 6.13 / 8.09 / 31.7, two bot runs beside it]: llvmpipe renders on the same four cores, so the headless column is the budget's |
| Path queries per tick | p50 0 / p95 1 / max 4 (20,552 ticks) | the same |
| Active combatants | mean 6.3, at most 12 | mean 6.2, at most 12 |
| Nodes, objects | nodes p50 2,886 / max 3,599, objects p50 8,110 / max 9,483; orphans at most 1 | the same within 0.1 % |
| Static memory | p50 259.5 / max 280.3 MB | p50 267.0 / max 287.7 MB |
| Draw calls (`low`, the HUD included) | - | p50 40 / p95 63 / p99 79 / max 91 (both sets: c6_1, the top of the Ironway ramp east of Skarn); primitives at most 121,460; render objects at most 1,734 |
| Per chunk (the probe's sections) | CPU per tick p95 at most 7.33 ms (c4_1, the high Ironway east of the Giant's Stair) and 7.27 ms (c5_1, Skarn) | draw calls at most 91 (c6_1), 86 (c5_1, Skarn), 74 (c3_1, the Moot battery) |

Against §5.2's budgets: CPU per tick p95 under 8 ms, the margin over 200 m, no thrash, at most 25 chunks, draw calls
far under 250 - **met**; the streaming work's 4 ms a frame is **not met** in either form: rendered, with the loads on
the loader thread, p99 4.2 ms and the worst frame 6.8 ms (the first set's 4.6), and in deterministic headless
streaming, where one `props_load` (the parse of a large text props part) takes up to 12.5 ms (the first set's 17.7) -
just over §6.4's 12 ms for the headless work frame. Exports ship the props parts as binary scenes, whose parse is about
a tenth of the text's (`docs/systems/P39f.md`, "The heaviest streaming step").

**The unreachable chase** (P24b's slow test, `tests/slow/test_unreachable_chase.gd`: 20 soldiers chasing a giant that
wades in the test world's pond for 20 s), three runs:

| Run | CPU per tick p50 / p95 / p99 / max (ms) | [first set, beside the rendered walk] | Re-paths |
| --- | --- | --- | --- |
| 1 | 2.38 / 4.44 / 5.89 / 11.7 (the first Godot run after the bot runs) | [2.16 / 4.57 / 6.61 / 8.16] | 228; at most 8 in a tick (twenty asking at once served 8, 8, 4); 1 path failure |
| 2 | 2.02 / 3.20 / 3.97 / 6.12 | [2.10 / 4.31 / 5.99 / 9.08] | the same |
| 3 | 2.20 / 3.55 / 4.85 / 9.51 | [2.14 / 4.73 / 6.85 / 9.14] | the same |

The budget's p95 8 ms: **met** (P24b measured 3.9 ms on an idle machine).

**The formation stress with two engines** (`--level=res://scenes/test/formation_test.tscn --scenario=stress
--stress-formations --autoplay=60 --graphics=low`). P39 adds two of the siege test level's engines to the stress case
(plan §6.3): the stress bot places its west ballista and west catapult (the same scenes, `StressScenario.P39_ENGINES`)
31 m and 49 m behind the giant's walk along the regiments' front and activates their three crews
(`encounter.formation_test_engines`), so the 40 members at tier 0 are measured with two crewed engines turning, aiming,
shooting and reloading. 60 s, both runs: the 40 members spawned, every sample at tier 0 (4,800), 12 promoted, both
regiments braced 3 times, the ballista shot 7 times and the catapult 5, both crewed the whole minute, 3 counted
combatants (the crews), the giant never dead, 0 errors - in all four runs alike.

| | Headless | Rendered (Xvfb, llvmpipe, `low`) |
| --- | --- | --- |
| CPU per tick p50 / p95 / p99 / max | 2.97 / 4.58 / 5.98 / 100.1 ms [2.78 / 4.21 / 5.38 / 10.8, an idle machine]: the 100 ms is one tick, tick 462, the same tick as the first set's third slowest (8.9 ms); no other tick over 10.4 ms | 3.44 / 5.07 / 6.41 / 15.0 ms [3.20 / 5.92 / 8.07 / 15.2, a bot run and the rendered walk beside it] |
| Draw calls p50 / p95 / max | - | 63 / 94 / 100 (both sets) |
| Nodes | 1,894-1,900 | the same |

P30's stress case without the engines: 3.69 ms p95 over 40 s. The budget's p95 8 ms and 250 draw calls: **met**.

**The bot batches by region** (§6.3: "`--perf` on every balance run: CPU per tick p95 per region"). Since this part
the world bot's probe files its samples under the region the giant stands in and the result keeps them
(`perf.sections`; `python3 tools/bot_report.py <batch> world_perf`). The matrix's novice half (the novice on seeds 1-2
of the three presets and the three first-oath orders, tag `p39_rep_world`, on 13 November: two streams of one run
each and nothing else on the machine; the two conqueror novices made again the same way after the report's review,
`p39_fx1_world`, on `331d3b4`), CPU per tick p95 in ms by the region the giant stood in, with the seconds it spent
there:

| Run | The Crownmarch | The Greywood | The Aldmere March | The Stonehold | Whole run |
| --- | --- | --- | --- | --- | --- |
| w_peaceful_novice_1 | 6.14 (807 s) | 5.23 (236 s) | 6.93 (103 s) | 5.80 (349 s) | 6.03 |
| w_peaceful_novice_2 | 6.36 (725 s) | 5.23 (237 s) | 6.59 (104 s) | 5.79 (451 s) | 6.08 |
| w_conqueror_novice_1 | 7.33 (395 s) | 6.00 (487 s) | - | - | 6.80 |
| w_conqueror_novice_2 | 7.10 (337 s) | 5.72 (460 s) | - | - | 6.50 |
| w_mixed_novice_1 | 6.07 (216 s) | - | 11.27 (377 s) | 7.02 (444 s) | 9.61 |
| w_mixed_novice_2 | 6.32 (192 s) | - | 10.84 (437 s) | 7.02 (446 s) | 9.50 |
| w_order_march_novice_1 | 6.95 (622 s) | - | 7.46 (262 s) | 6.67 (499 s) | 6.98 |
| w_order_wood_novice_1 | 6.87 (421 s) | 5.84 (325 s) | 7.62 (118 s) | 6.93 (412 s) | 6.81 |
| w_order_crown_novice_1 | 5.80 (220 s) | - | 9.27 (1,054 s) | - | 8.99 |
| **Median of the runs (largest)** | 6.36 (7.33) | 5.72 (6.00) | 7.62 (11.27) | 6.80 (7.02) | 6.81 (9.61) |

The Drowned Steps have no column: the main path only crosses them (the world walk above measures them). Against the
budget's p95 8 ms: the Crownmarch, the Greywood and the Stonehold **met** in every run; the Aldmere March **met** on
the way through (6.6-7.6 ms) and **not met** in its two big fights - the war camp's sabotage in the mixed runs (10.8
and 11.3 ms; the two runs were in the camp at the same time, on the same four cores) and the Iron Regiment's battle
(9.3 ms over 1,054 s: the bailey's four formations, the wall's crews and ballistae and the riders). Each run's worst
streaming work frame was 19.0-41.0 ms (its heaviest single steps a props part's load, up to 14.3 ms, as on the world
walk), the loaded margin 253.9-254.9 m with no thrash, path queries a tick p95 1 and at most 6-8, at most 12 counted
combatants. The expert's runs (iteration 3's, on the code before the region sections) read 5.9-11.5 ms for the whole
run, beside the other lane's checks.

### The M9 confirmation (W23, the merged code; plan §6.3)

The captures above again on the merged W23 code - `wave-23` (lane P39's tuning and bot, lane P39f's fixes and its rebuilt
world) with the Iron Regiment's threshold fix (commit `a7da72d`; `docs/BALANCE_LOG.md`, "M9 confirmation") - on 13
November, one process at a time with nothing else running on the machine, before the confirmation matrix. The container
as above (4 shared CPU cores, no GPU, a debug build, text scenes): indicative. The commands are P39's ("Commands"); the
logs are in the confirmation phase's evidence folder (`m9_w23/confirm/perf/`, `web/`). P39's quiet set on `pkg/P39` in
the right-hand column.

| Capture | The merged code (W23 confirmation) | P39's quiet set (`pkg/P39`) |
| --- | --- | --- |
| World walk, headless: the walk | 5,530.5 m in 342.6 s on the same 50 points (the rebuilt world's ground), finished; 25 seams, every region; 0 errors, 0 warnings | 5,555.3 m |
| World walk, headless: streaming | 62 loads, 56 unloads, 0 thrash, at most 16 chunks loaded, the least margin 250.3 m; work per frame p50 0.51 / p99 6.97 / max 12.19 ms, 19 work frames over 4 ms; the heaviest step a `props_load` 12.18 ms (43 of them, 158.9 ms in all), then `props_add` 2.86 and `nav_load` 1.49 ms | the same counts; work 0.52 / 6.91 / 12.48 ms, `props_load` 12.47 ms |
| World walk, headless: CPU per tick | p50 2.89 / p95 5.89 / p99 8.00 / max 30.5 ms (the slowest ticks in the Drowned Steps' c3_3: encounters spawning); by chunk at most 7.22 ms (c4_1, the high Ironway) and 7.20 ms (c5_1, Skarn) | 2.79 / 5.81 / 7.87 / 22.5 ms |
| World walk, headless: the rest | path queries a tick p50 0 / p95 1 / max 4 (20,552 ticks); active combatants mean 6.3, at most 12; nodes p50 2,843 / max 3,490, objects max 9,257, orphans at most 1; static memory p50 259.6 / max 278.3 MB | the same within 3 % |
| World walk, rendered (Xvfb 640 x 360, llvmpipe, `low`) | draw calls p50 39 / p95 63 / p99 79 / max 91 (c6_1; c5_1 86, c3_1 73); work per frame p99 4.12 / max 4.77 ms (the loads on the loader thread); CPU per tick p95 7.69 ms (llvmpipe shares the cores); the least margin 249.0 m; 0 errors | draw calls 40 / 63 / 79 / 91; work 4.24 / 6.77 ms; CPU 7.83 ms |
| Unreachable chase (P24b's slow test, three runs) | CPU per tick p95 3.32 / 3.33 / 3.32 ms (max 7.2-10.9); 228 re-paths, at most 8 a tick (twenty asking at once served 8, 8, 4) | 4.44 / 3.20 / 3.55 ms |
| Formation stress with two engines | headless CPU per tick p50 2.93 / p95 4.39 / max 12.9 ms; rendered p95 5.47 ms, draw calls p50 63 / p95 94 / max 100; the 40 members at tier 0 in all 4,800 samples, both regiments braced 3 times, both engines crewed the whole minute (7 bolts, 5 stones), 0 errors | 4.58 ms headless (one 100 ms tick), 5.07 rendered; draw calls 63 / 94 / 100 |

Against §5.2 and §6.4: CPU per tick p95 under 8 ms headless, the margin over 200 m, no thrash, at most 25 chunks loaded,
draw calls far under 250 - **met**; the streaming work's 4 ms a frame **not met** (rendered p99 4.1 ms, the worst frame
4.8 ms; deterministic headless the worst frame 12.19 ms, one `props_load` - the parse of a large text props part, which
exports ship binary - so §6.4's 12 ms is **not met** by 0.2 ms).

**The web** (plan §6.3, §6.6): the release build (`env -u XDG_DATA_HOME tools/build_web.sh --out=builds/confirm_web`, no
test content) in headless Chromium with software WebGL, one check at a time:

| Check | Result |
| --- | --- |
| The pck | 17,567,168 bytes (13,106,092 gzipped), shipped 17,474,792 bytes = **16.67 MB of the 23 MB budget**, in 2 parts of 8,737,396 bytes (at most 15 MB each: met); 2,752 packed files, no test content, every record valid without `data/test`; the audio 9.28 MB of the pck's 16.75 MB (55 %); the engine 37,700,666 bytes (12,528,700 shipped) |
| `audio_check.mjs` | OK in its default form: Play to the title's music 6.2 s, New Game to the Hollow 6.5 s, sound 0.34 s after the Hollow's music; 60.3 s of `music.valley_calm` with **204 holes over 50 ms** (the longest 226.4 ms), every one while the main thread left the mixer unserved (page frames p50 150 ms); peak live samples 37.0 of 48.0 MB; 0 console errors. The plan's criterion: **NOT MET here** |
| `stream_check.mjs --world --audio` | OK in its default form: a 397.5 m walk across four region borders, 95.3 s of music with **322 holes over 50 ms** (the longest 388.9 ms), every one on the main thread; page frames p50 250 / p99 383 / worst 450 ms (the indicative 25 / 45 ms: missed); streaming work max 5.6 ms, the least margin 225.8 m, 0 thrash; draw calls max 58; peak live samples 57.1 of 67.9 MB; 0 console errors (one page error after the result, at exit). The criterion: **NOT MET here** |
| `world_check.mjs` (first run) | **FAILED** in its default form on one hole the recorder did not place on the main thread (403.4 ms at 103.2 s of the page; the other 604 holes over 50 ms were the main thread's, one of them cut by the walk's end); otherwise as lane P39f's runs: the fixture Continued with one Enter (11.5 s to control), the fast travel to the King's Road waystone 5 s with no refusal, a 787.7 m walk across three region changes in 80.7 s of game time, 0 stuck; page frames p50 433 / p99 683 / worst 1,017 ms; streaming work max 16.3 ms (22 of 145 work frames over 4 ms; the heaviest steps `scenery` 13.8, `rows` 13.3, `nav_request` 13.2 ms), the least margin 211.8 m, 0 thrash; peak live samples 57.3 of 67.9 MB; 0 console errors, no engine warning (neither load reached the 8 s ring warning). The load average was 5.6-6.7 during it (Chromium's own threads) |
| `world_check.mjs` (again, after the bot runs, nothing else running) | **OK** in its default form (alone, once the bot runs had ended; 5 min 40 s of wall): the fixture Continued with one Enter (14.4 s to control), the fast travel to the King's Road waystone 6.8 s with no refusal, the same 787.7 m walk in 80.7 s of game time across three region changes, 0 stuck; page frames p50 483 / p99 850 / worst 933 ms; streaming work max 26.6 ms (31 of 147 work frames over 4 ms; the heaviest steps `scenery` 26.0, `decode` 15.1, `rows` 8.2 and `props_load` 7.5 ms), the least margin 210.4 m, 0 thrash; 300 s of music with **605 holes over 50 ms** (the longest 882.4 ms), every one placed on the main thread; peak live samples 57.3 of 67.9 MB; 0 console errors, no engine warning, the game's own count 0 errors and 0 warnings. The first run's one unplaced hole did not come back: the default verdict depends on the machine's load (lane P39f's note, "The default form is load-dependent here"). The plan's criterion: **NOT MET here** |

The strict forms (no hole at all; `--strict` on all three checks) are the owner's on a machine with a GPU
(`docs/USABILITY_SCRIPT.md` §11): **NOT RUN**.

**The bot batches by region** (§6.3: "`--perf` on every balance run"): the confirmation's world matrix (`confirm_world`,
21 runs: the novice and the expert on seeds 1-3 of the three presets and the three first-oath orders; three Godot
processes at a time with nothing else on the machine), CPU per tick p95 in ms by the region the giant stood in, with the
seconds it spent there (`python3 tools/bot_report.py <batch> world_perf`):

| Run | The Crownmarch | The Greywood | The Aldmere March | The Stonehold | Whole run |
| --- | --- | --- | --- | --- | --- |
| w_peaceful_novice_1 | 6.89 (980 s) | 5.92 (250 s) | 8.30 (125 s) | 6.66 (560 s) | 6.86 |
| w_peaceful_novice_2 | 7.06 (964 s) | 6.01 (253 s) | 7.77 (125 s) | 6.64 (478 s) | 6.92 |
| w_peaceful_novice_3 | 6.68 (1,066 s) | 6.04 (282 s) | 8.45 (127 s) | 6.54 (470 s) | 6.77 |
| w_conqueror_novice_1 | 7.98 (403 s) | 6.59 (451 s) | - | - | 7.40 |
| w_conqueror_novice_2 | 8.10 (508 s) | 6.95 (451 s) | - | - | 7.65 |
| w_conqueror_novice_3 | 8.02 (385 s) | 7.21 (462 s) | - | - | 7.61 |
| w_mixed_novice_1 | 8.33 (341 s) | - | 11.77 (437 s) | 7.83 (516 s) | 10.18 |
| w_mixed_novice_2 | 7.78 (378 s) | - | 11.63 (444 s) | 7.91 (546 s) | 10.03 |
| w_mixed_novice_3 | 7.99 (406 s) | - | 12.54 (509 s) | 7.75 (586 s) | 10.64 |
| w_order_march_novice_1 | 6.75 (802 s) | - | 8.39 (180 s) | 6.77 (285 s) | 7.08 |
| w_order_wood_novice_1 | 6.80 (491 s) | 5.79 (282 s) | 8.48 (136 s) | 6.18 (306 s) | 6.83 |
| w_order_crown_novice_1 | 6.66 (368 s) | - | 8.82 (259 s) | - | 7.92 |
| w_peaceful_expert_1 | 9.99 (1,464 s) | 7.64 (540 s) | 9.88 (117 s) | 8.50 (675 s) | 9.45 |
| w_peaceful_expert_2 | 9.65 (1,346 s) | 7.28 (321 s) | 9.79 (125 s) | 9.03 (352 s) | 9.33 |
| w_peaceful_expert_3 | 9.15 (1,840 s) | - | - | - | 9.15 |
| w_conqueror_expert_1 | 7.25 (584 s) | 5.31 (785 s) | - | - | 6.44 |
| w_conqueror_expert_2 | 7.49 (618 s) | 5.55 (665 s) | 8.47 (113 s) | 6.78 (938 s) | 6.91 |
| w_conqueror_expert_3 | 7.14 (616 s) | 5.43 (785 s) | - | - | 6.47 |
| w_mixed_expert_1 | 7.91 (609 s) | - | 11.35 (953 s) | 8.43 (563 s) | 10.19 |
| w_mixed_expert_2 | 7.00 (348 s) | - | 11.21 (462 s) | 7.68 (640 s) | 9.51 |
| w_mixed_expert_3 | 7.54 (467 s) | - | 12.16 (660 s) | 8.23 (738 s) | 10.40 |
| **Median of the runs (largest)** | 7.54 (9.99) | 6.02 (7.64) | 9.79 (12.54) | 7.71 (9.03) | 7.65 (10.64) |

The Drowned Steps have no column (the main path only crosses them; the world walk measures them). Against the budget's
p95 8 ms: the Greywood **met** in every run (5.3-7.6 ms); the Crownmarch and the Stonehold in most runs - not in the
Crownmarch for two conqueror novices (8.02 and 8.10 ms), the first mixed novice (8.33) and the peaceful experts' long
fights at the toll fort (9.15-9.99), nor in the Stonehold for four experts (8.23-9.03); the Aldmere March **not met** in
the war camp's sabotage (11.2-12.5 ms in the six mixed runs) and on the way through in all but one run (7.77-9.88 ms).
Three runs at a time on the four cores read higher than lane P39's
two at a time (its novice runs above: the Crownmarch's median 6.36 ms, the same seeds' peaceful novices 6.14-6.36 against
6.89-7.06 here): indicative, the reference PC is the measure. Each run's worst streaming work frame was 17.9-33.9 ms (a
props part's load), the loaded margin 252.7-255.3 m with no thrash, path queries a tick p95 at most 1 and at most 4-8.
The director's counted combatants stayed at 12 or fewer in 14 runs; in the six conqueror runs they reached 13-17 for
0.02-0.35 s (the Crownmarch turning hostile at the march's force) and in `w_mixed_novice_3` 16 for 43.6 s (the war camp
turning hostile in the sabotage): members already in the world when their faction turns count, and new spawns wait for
room (the director's rule: `docs/systems/P39f.md`, "The war camp's 16 counted combatants"); no counted member spawned at
the cap (the bot's budget invariant held in every run). Lane P39's set: 12 in every run.

### The 0.9.0-m9 release (the M9 gate's final code)

The play link's build for `0.9.0-m9` (P40's ship step): the M9 gate's final code (`7502770`) with the release's
version (`f904d68`, `config/version` 0.9.0-m9) and the launcher's 0.9.0-m9 notes, built with
`env -u XDG_DATA_HOME tools/build_web.sh` (preset `Web`, into `builds/web`; no test content: `pck_files.py` finds
none of the 2,754 packed files in `scenes/test/`, `assets/test_world/` or `data/test/`, and every record validates
without `data/test`) and checked in headless Chromium with SwiftShader (indicative: software WebGL draws a world frame
in hundreds of milliseconds). The machine's 4 cores were shared with the M9 gate's own check, its bot batches and the
world tour, which had priority: each check below gives the 1-minute load average at its start and end. Two checks failed
their default form on one hole each that the recorder did not place on the main thread, at loads of 12-17; the load
stayed above 4 for more than 20 minutes after them (4.3-8.2 in a per-minute log from 03:16 to 03:37 UTC, the gate's three bot runs and the ship step's world tour, with none of the build run's checks or export runs going),
so they are marked **timing under load** and are re-run on the quiet machine by the ship step's finish run. The
evidence (each check's console output and `--json` report, the build's log, the exports' logs) is in the ship step's
`w24/web/` and `w24/exports/` folders.
The launcher's notes were rewritten for the build: what M9 and its gate bring (the world bot and the balance pass on
its runs, the Matriarch's second phase, Harrok's Strike, lone soldiers fleeing a giant of 36 ft and more, Fort Aldmere's
gateway and breach, the Iron Regiment's phases and its ballistae line, the war camp's wall, the leash, the music and
the HUD), "Sound on." as README §5 has it (the Valley, every region and every boss have their own score; towns and camps
keep their region's music), what the build is not yet, and the next step (playtests by people, then M10).
The release's default tier (`tools/check.sh` on this tree with the new notes and build line; load 3.9-4.7): 209 suites,
37,996 checks, 0 failures, default 63.4 s (budget 75 s), the 120 s soak with 0 errors and 0 warnings (2 fences broken,
2 loot awards, the debris pool at 10), 1 min 38 s in all.

| Item | Result |
| --- | --- |
| `index.wasm` | 37,700,666 bytes (9,396,523 gzipped); 12,528,700 as shipped (gzip, base64), as since M5 |
| `index.pck` | 17,591,244 bytes (13,125,035 gzipped); 17,500,048 as shipped (`PCK_SIZE preset="Web" raw=17591244 gzip=13125035 shipped=17500048 shipped_mb=16.69 budget_mb=23 parts=2`) in two parts of 8,750,024 bytes: **16.69 MB of the 23 MB budget** (decision 8; the 26 MB raise is M10's), the largest part 8,750,024 bytes of the host's 15 MB; the audio 9.28 MB of the pck's 16.78 MB (55 %, 882 files) |
| The page's download | 30,433,990 bytes, about 30.4 MB (the engine 12.5 MB, the pck 17.5 MB, `index.js` 0.3 MB, the two audio worklets and the poster); the launcher's meter counts the two packed files, 30,028,748 bytes (28.6 MiB), so its "About 30 MB" holds |
| `audio_check.mjs` (the Valley; load 2.0 at its start, 13.4 at its end as the gate's runs began) | **OK** in its default form: Play to the title's music 9.5 s, New Game to the Hollow 98.9 s, sound 1.76 s after the Hollow's music begins; 67.9 s of `music.valley_calm` with **54 holes over 50 ms** (the longest 10,092 ms), every one while the main thread left the mixer unserved (71 long tasks, the longest 10,144 ms; page frames p50 166.7 ms); peak live samples 37.0 MB of the 48.0 MB cap; 0 console errors, 0 failed requests. The plan's criterion: **NOT MET here** (the strict form is the owner's, on a GPU) |
| `stream_check.mjs --world --audio --build=builds/web` (the world's default route; load 12.2 at its start, 17.3 at its end) | **FAILED** in its default form - **timing under load**: one hole of 760.5 ms at 62.5 s of the page that the recorder did not place on the main thread; the other 355 holes over 50 ms were the main thread's. Otherwise as at 0.8.0-m8: 397.5 m in 47.6 s of game time (373.8 s of wall time; Play to the walk 102.1 s), 4 region borders (Crownmarch, Drowned Steps, Greywood, Drowned Steps, Crownmarch), 3 seams, 6 loads, 3 unloads, 0 thrash, at most 16 chunks loaded, 222.1 m of margin, streaming work p50 0.9 / p99 13.2 / max 15.3 ms, draw calls p50 38 / max 58; 270.8 s of music with **356 holes over 50 ms** (the longest 3,349.5 ms; 369 long tasks, the longest 3,347 ms); peak live samples 57.1 MB of the 67.9 MB cap; page frames p50 666.6 / p99 2,083.3 / worst 3,349.9 ms; 0 console errors while the game ran (one page error at exit, the engine's audio teardown, as before), 0 failed requests. Re-run on the quiet machine by the finish run |
| `world_check.mjs` (load 13.0 at its start, 14.7 at its end; 27 min of wall time) | **FAILED** in its default form - **timing under load**: one hole of 252.5 ms at 151.8 s of the page not placed on the main thread; the other 578 holes over 50 ms were the main thread's. The fixture (`v2_world_check_aldmere_shrine.json`, level.world at the Aldmere shrine, stage 5) Continued with one Enter (Play to the title's music 10.6 s; **Enter to control 93.3 s**), the fast travel to the King's Road waystone **11.2 s** from the request to control with no refusal - both over the 8 s warning (the game printed "the world's starting ring was not ready after 8 s" for each load: its 2 warnings, 0 errors); a 787.7 m walk in 80.7 s of game time across three region changes (Drowned Steps, Aldmere March, Drowned Steps), 5 seams, 0 stuck; streaming work p50 0.9 / p99 24.3 / max 41.6 ms (35 of 146 work frames over 4 ms; the heaviest steps `props_load` 41.5, `scenery` 24.1, `rows` 20.1, `decode` 16.8 ms), 9 loads, 3 unloads, 0 thrash, at most 15 chunks loaded, 209.1 m of margin; draw calls p50 40 / max 57; 1,277.5 s of music across 3 borders with **579 holes over 50 ms** (the longest 11,557.7 ms); peak live samples 57.3 MB of the 67.9 MB cap; page frames p50 1,350 / p99 9,133 / worst 12,149.5 ms; 0 console errors, 0 failed requests. Re-run on the quiet machine by the finish run |
| The launcher's two starts (`world_start_check.mjs`; load 15.8 at its start, 19.3 at its end) | **OK**. Play starts the engine (9.5 s) with no game arguments, no save at the title, and Enter writes the Valley's first save 60.8 s later (`"level": "level.valley"`, respawn `valley.shrine.hollow`); one press of "Start in the open world" only arms it (nothing of the engine fetched) and it disarms 6 s later; two presses start the engine (12.1 s) with `['--', '--mode=world']`, and the first save, 18.8 s later, holds `"level": "level.world"`, respawn `world.cp.kingsgate_shelf`, stage 3, level 6; 0 console errors and 0 failed requests in both |
| Linux export (`builds/linux/Giantborn.x86_64`, 90,036,432 bytes) | The 120 s soak headless (`--headless --fixed-fps 60 -- --no-user-settings --autoplay=120`), twice: at a load of 16.1-19.5, **0 errors** and 1 warning - Jolt's "job system exceeded the maximum number of jobs ... Waiting for jobs to become available", the physics' worker threads starved on the loaded cores (109 s of wall time); again at a load of 4.2, **0 errors, 0 warnings** (15 s of wall time); both: attacks 41, hits 33, kills 4, fence breaks 2, loot 2, debris 10. An assisted novice Valley run (`--mode=valley --new-game --scenario=valley --bot-village=intimidate --bot-skill=novice --bot-seed=1 --bot-assist --perf`; load 16-18 throughout, 25 min of wall time): **completed** in 452.4 s of simulated time (human estimate 691.2 s), 0 deaths, 0 breaches, 0 invariant failures, 0 duplicated rewards, 0 teleports, 0 errors, 0 warnings (one stuck moment on the causeway, cleared by a side-step jump, as at 0.8.0-m8); CPU per tick p50 2.84 / p95 91.4 ms on the loaded cores (indicative only; 9.4 ms p95 at 0.8.0-m8 at a load of 6-8) |
| Windows export (`builds/windows/Giantborn.exe`, 123,620,032 bytes, and `Giantborn.console.exe`, 188,928 bytes) | Built; not launched (no Windows here) |

The strict forms (no hole at all; `--strict` on the three music checks) are the owner's on a machine with a GPU
(`docs/USABILITY_SCRIPT.md` §11): **NOT RUN**.

### The 0.9.0-m9 release (quiet machine)

These are plan §6.3's captures again, on the release's commit `dfdfdfc`
(`dfdfdfcb5cab96c40199d8cf2e2804a7e982dfd1`: the M9 gate's final code `7502770` with the version, the release
docs and the launcher). They ran on 14 November 2026 from 04:55 to 06:14 UTC in a scratch worktree of that
commit, one process at a time with nothing else on the machine.

- **The quiet gate:** each capture started only once the 1-minute load average was below 1.5. Its loads at the
  start and the end are given below.
- **The rendered runs:** they raise the load themselves (llvmpipe renders on the same four cores).
- **The container:** as above, 4 shared CPU cores, no GPU, a debug build, text scenes. The numbers are
  indicative.
- **The commands:** the P39 captures' ("Commands"), the same tour (`$TOUR`), with the Xvfb screen and the
  window size as written there. The game reports the same 1280 x 720 viewport as W23's logs.
- **Comparisons:** the W23 confirmation's value on `a7da72d` ("The M9 confirmation") is beside each number.
- **Evidence:** the ship step's `w24/perf/` folder holds each capture's console output with its start and end
  loads; the web checks' re-runs below are in its `w24/web/` folder (`*.run2.json`, `*.run2.log`, `loadavg.run2.log`).

| Capture (loads at start / end) | 0.9.0-m9 (`dfdfdfc`, quiet) | W23 confirmation (`a7da72d`) |
| --- | --- | --- |
| World walk, headless, `low`: the walk (0.08 / 1.12; 186 s of wall) | 5,530.5 m in 342.6 s on the 50 points, finished; 25 seams, every region (5 region changes); 0 errors, 0 warnings, no check failure, 0 stuck teleports | 5,530.5 m, the same |
| World walk, headless, `low`: streaming | 62 loads, 56 unloads, 0 thrash, at most 16 chunks loaded, the least margin 250.3 m; work per frame p50 0.47 / p99 6.76 / **max 11.06 ms**, 24 of 723 work frames over 4 ms; the heaviest step a `props_load` 11.05 ms (43 of them, 150.2 ms in all), then `props_add` 6.75 and `rows` 3.31 ms | 62 / 56 / 0 / 16, 250.3 m; work 0.51 / 6.97 / 12.19 ms, 19 frames over 4 ms; `props_load` 12.18 ms (158.9 ms in all) |
| World walk, headless, `low`: CPU per tick | p50 2.66 / **p95 5.34** / p99 7.23 / max 21.4 ms (the slowest tick in c2_4, then c3_3, c4_5, c2_1, c4_1); `sim_ms` p95 4.37; by chunk at most 6.81 ms (c5_1, Skarn) and 6.51 ms (c1_4) | 2.89 / 5.89 / 8.00 / 30.5 ms; by chunk at most 7.22 (c4_1) and 7.20 ms (c5_1) |
| World walk, headless, `low`: the rest | path queries a tick p50 0 / p95 2 / max 4 (20,552 ticks); active combatants mean 6.4, at most 12; nodes p50 2,844 / max 3,494, objects max 9,268, orphans at most 1; static memory p50 263.4 / max 282.2 MB | path queries p95 1 / max 4; combatants 6.3, 12; nodes 2,843 / 3,490, objects 9,257; memory 259.6 / 278.3 MB |
| World walk, headless, the default preset (`medium`; the same command without `--graphics=low`; 1.49 / 1.05) | the same walk, 0 errors; CPU per tick p50 2.69 / p95 5.50 / p99 7.48 / max 21.5 ms; work max 10.82 ms (`props_load` 10.80), p99 7.07 ms, 0 thrash, margin 250.3 m | - (not captured at W23) |
| World walk, rendered (Xvfb, llvmpipe), `low` (0.95 / 2.29; 676 s of wall) | **draw calls p50 39 / p95 63 / p99 79 / max 91** (c6_1 91, c5_1 86, c3_1 73, c4_5 70); primitives at most 118,626, render objects at most 1,743; work per frame p99 4.11 / max 4.28 ms (27 of 849 frames over 4 ms; the loads on the loader thread; the heaviest step `props_add` 2.97 ms); CPU per tick p50 3.70 / p95 6.70 / p99 8.67 ms (llvmpipe shares the cores); the least margin 249.0 m; 0 errors, 0 warnings | draw calls 39 / 63 / 79 / 91 (c6_1; c5_1 86, c3_1 73); work 4.12 / 4.77 ms; CPU p95 7.69 ms; 249.0 m |
| World walk, rendered, the default preset (`medium`: shadows to 120 m, scenery to 220 m, MSAA 2x; 1.38 / 3.16; 1,635 s of wall) | **draw calls p50 90 / p95 168 / p99 211 / max 292** (c5_1 Skarn 292, c6_1 252, c3_1 236, c3_6 235); primitives at most 182,768, render objects at most 1,802; work p99 4.23 / max 5.05 ms; CPU per tick p95 7.98 ms; margin 249.2 m; 0 errors, 0 warnings | - (W23 and P39 rendered the tour at `low` only) |
| Unreachable chase (P24b's slow test), three runs (1.05 / 1.04) | CPU per tick p95 **3.55 / 3.20 / 3.10 ms** (p50 2.09 / 2.04 / 2.08, max 8.72 / 7.35 / 6.42); 228 re-paths, at most 8 a tick (twenty asking at once served 8, 8, 4), 1 path failure; 32 checks, 0 failures each | p95 3.32 / 3.33 / 3.32 ms (max 7.2-10.9); 228 re-paths, 8, 8, 4 |
| Formation stress with two engines, headless (1.04 / 1.10) | CPU per tick p50 2.76 / **p95 4.00** / p99 5.21 / max 16.7 ms (one tick, 1594; the next 10.9 ms); the 40 members at tier 0 in all 4,800 samples, 12 promoted at most, both regiments braced 3 times, both engines crewed 59.9 s (the ballista 7 shots, the catapult 5), 3 counted combatants (the crews), 0 deaths, 0 errors; nodes 1,896-1,902 | p50 2.93 / p95 4.39 / max 12.9 ms; the same counts |
| Formation stress with two engines, rendered (Xvfb, `low`; 1.10 / 1.28) | **draw calls p50 63 / p95 94 / p99 98 / max 100**; CPU per tick p95 4.42 ms; the same counts, 0 errors | draw calls 63 / 94 / 100; CPU p95 5.47 ms |
| The Aldmere March's fights: the war camp's sabotage (`tools/run_bots.sh w.mixed:novice:1 --jobs=1 --timeout=10800 --tag=w24perf_mixed --extra=--perf`, alone; 1.35 / 1.05; 998 s of wall) | completed (1,375 s simulated, human estimate 30.5 min, 4 deaths, Harrok spared); CPU per tick p95 by region: **the Aldmere March 9.98 ms over 729 s** (p50 6.55, p99 12.42, max 29.1), the Crownmarch 7.54 (204 s), the Stonehold 6.33 (441 s), the whole run 9.15 (p50 5.49, p99 11.52); streaming worst work frame 20.09 ms, the least margin 254.1 m, 0 thrash; path queries a tick p95 1 / max 6; counted combatants at most 12 (0 s over the cap); 0 errors, 0 warnings, 0 invariant failures | `w_mixed_novice_1`: the Aldmere March 11.77 ms (437 s), the six mixed runs 11.2-12.5 ms; three Godot processes at a time |
| The Aldmere March's fights: the Iron Regiment's battle (`tools/run_bots.sh w.order_crown:novice:1 --jobs=1 --timeout=10800 --tag=w24perf_crown --extra=--perf`, alone; 1.05 / 1.08, sampled 1.03-1.40 throughout; 593 s of wall) | stopped by the bot's death rule (exit 1, `bot_failed: quest.world_main:oaths`, 6 deaths in five attempts at `battle.iron_regiment`, as on the gate's code); CPU per tick p95 by region: **the Aldmere March 10.00 ms over 494 s** (p50 6.14, p99 12.65, max 47.4), the Crownmarch 7.31 (274 s), the whole run 9.48; streaming worst work frame 16.99 ms, the least margin 254.0 m, 0 thrash; path queries p95 1 / max 4; counted combatants at most 12; 0 errors, 0 warnings | `w_order_crown_novice_1`: the Aldmere March 8.82 ms (259 s); P39's quiet set (two at a time) 9.27 ms over 1,054 s |
| The world's load, headless (New Game to the giant's control; a scratch probe outside the repository, three runs; 1.03 / 0.95) | **702, 760 and 795 ms: the median 760 ms**. The probe counts from `main.tscn`'s `_ready`, where "Loading..." goes up, to the first frame on which `main.is_loading()` is false and the tree is unpaused. That is 9-10 frames. It covers the level's build, the starting ring (`WorldRoot.is_ready()`), the sample registration and the navigation sync. The world was ready and the giant in the tree in all three. The engine's own boot before it was 2.07-2.13 s | - (no headless world load time was recorded before) |

**The commands** (from the repository root; `TOUR` as in "Commands"):

```
tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings --mode=world --new-game \
  --scenario=world_walk --autoplay=900 --graphics=low --walk-stage=6 --walk-speed=16 "--route=$TOUR"
xvfb-run -a -s "-screen 0 640x360x24" tools/gd.sh --path . --fixed-fps 60 --resolution 640x360 \
  --audio-driver Dummy -- --no-user-settings --mode=world --new-game --scenario=world_walk --graphics=low \
  --autoplay=900 --walk-stage=6 --walk-speed=16 "--route=$TOUR"
# the default preset: both commands above without --graphics=low (--no-user-settings: medium)
tools/gd.sh --headless --path . --fixed-fps 60 res://tests/run_tests.tscn -- --no-user-settings --no-audio \
  --slow --filter=test_unreachable_chase
tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings \
  --level=res://scenes/test/formation_test.tscn --scenario=stress --stress-formations --autoplay=60 --graphics=low
xvfb-run -a -s "-screen 0 640x360x24" tools/gd.sh --path . --fixed-fps 60 --resolution 640x360 \
  --audio-driver Dummy -- --no-user-settings --level=res://scenes/test/formation_test.tscn --scenario=stress \
  --stress-formations --autoplay=60 --graphics=low
tools/run_bots.sh w.mixed:novice:1 --jobs=1 --timeout=10800 --tag=w24perf_mixed --extra=--perf
tools/run_bots.sh w.order_crown:novice:1 --jobs=1 --timeout=10800 --tag=w24perf_crown --extra=--perf
python3 tools/bot_report.py ".userdata/godot/app_userdata/Giantborn- Age of Titans/bot_runs/<tag>" world_perf
tools/gd.sh --headless --path . -s <scratch>/load_probe.gd -- --no-user-settings --mode=world --new-game
tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings \
  --level=res://scenes/test/stress_arena.tscn --scenario=stress --autoplay=300 --graphics=low
```

**Against §5.2 and §6.4** (container, indicative):

- **CPU per tick p95 under 8 ms: met on every capture.**
  - The tour: 5.34 ms headless.
  - The formation stress with two engines: 4.00 ms.
  - The chase: 3.10-3.55 ms.
  - The 300 s stress route: 2.17 ms.
- **CPU per tick in the Aldmere March's two big fights: not met, alone on a quiet machine.**
  - The war camp's sabotage: 9.98 ms.
  - The Iron Regiment's battle: 10.00 ms.
  - The quiet machine takes the sabotage from W23's 11.2-12.5 ms (three processes at a time) to 10.0 ms, but not
    under 8. The reference PC is the measure (owner, NOT RUN).
- **The margin, thrash and chunks: met.**
  - The margin: over 200 m everywhere (249.0-254.1 m).
  - No thrash.
  - At most 16 chunks loaded (the budget is 25).
- **Draw calls at `low`: met, far under 250.** The tour reaches at most 91 and the formation stress 100.
- **Draw calls at the desktop default `medium`: over 250 in two views.**
  - The tour reaches 292 at c5_1 (Skarn) and 252 at c6_1; its p99 is 211.
  - §5.2's 250 is the web `low` budget, and the web always runs `low`. Before this, `medium` had been measured on
    the Valley only (P22's walk at most 473).
- **The streaming work's 4 ms a frame: not met.**
  - Rendered, the loads run on the loader thread: p99 4.11 ms, the worst frame 4.28 ms.
  - Headless (deterministic), the worst frame is 11.06 ms: one `props_load`, the parse of a large text props part,
    which exports ship as binary.
- **§6.4's worst work frame of at most 12 ms headless: met on the tour, not met in the campaign.**
  - The tour: 11.06 ms, W23's 12.19.
  - The two bot runs: 20.09 and 16.99 ms, alone (W23's 17.9-33.9 ms three at a time).

**The 300 s stress route** (plan §6.2; README §6's first performance command; P18 ran it at M5):

- **The command:** `tools/gd.sh --headless --path . --fixed-fps 60 -- --no-user-settings --level=res://scenes/test/stress_arena.tscn --scenario=stress --autoplay=300 --graphics=low`.
- **The run:** headless on `dfdfdfc`, 56.5 s of wall time, loads 1.28 / 1.35.
- **Exit 0**, and the scenario's own checks all passed: `scenario_ok`, no check failure.
- **The route:** 300 s at stage 2, six laps (ending at 42.4, 87.0, 132.1, 175.4, 216.5 and 258.9 s).
- **Combatants:** 12 active (mean 11.8, never below 10; 11 respawns).
- **Breakables:** all 20 broken at least once (138 breaks).
- **Debris:** up to 40 (mean 8.0).
- **The rest:** 391 hits resolved, 0 deaths, **0 errors, 0 warnings**.
- **CPU per tick:** p50 1.36 / p95 2.17 / p99 3.15 ms (max 9.3 ms); the simulation alone p95 1.54 ms.
- **Nodes and memory:** nodes 1,145-1,169, static memory p50 190.0 MB.
- **At M5:** P18 (`docs/M2_M5_HANDOFF.md` §6.2) had 12 active (mean 11.8, never below 9; 12 respawns), 138 breaks,
  debris 40, 419 hits, CPU p50 2.22 / p95 3.69 / p99 5.13 ms, 79 s of wall time.

**The web checks again, on the quiet machine** (the ship step's finish run, 14 November 07:10-07:19 UTC, on the release
build above, `dfdfdfc`'s `builds/web`; one check at a time with no Godot process running; the 1-minute load at each
start and end, which the browser raises itself, since SwiftShader draws on the same four cores). The two checks the
build run marked **timing under load** pass their default form here; the strict forms stay the owner's (**NOT RUN**).

| Check (loads at start / end) | 0.9.0-m9, quiet |
| --- | --- |
| `stream_check.mjs --world --audio --build=builds/web` (0.12 / 4.05; 133.5 s of wall) | **OK** in its default form: 397.5 m in 47.6 s of game time (Play to the walk 38.5 s) across 4 region borders, 3 seams, 6 loads, 3 unloads, 0 thrash, at most 16 chunks loaded, 225.9 m of margin; streaming work p50 0.8 / p99 5.8 / max 6.8 ms; draw calls p50 38 / max 58; 94.2 s of music with **308 holes over 50 ms** (the longest 371.5 ms), every one placed on the main thread (357 long tasks, the longest 437 ms; page frames p50 250 / worst 433 ms); peak live samples 57.1 MB of the 67.9 MB cap; 0 console errors (one page error at exit, the engine's audio teardown, as before), 0 failed requests. The plan's criterion: **NOT MET here** |
| `world_check.mjs` (4.05 / 6.91; 306.2 s of wall) | **OK** in its default form: the fixture Continued with one Enter (Play to the title's music 6.2 s; **Enter to control 13 s**), the fast travel to the King's Road waystone **7.2 s** from the request to control with no refusal, and neither load printed the 8 s warning (the game's own count: 0 errors, 0 warnings); a 787.7 m walk in 80.7 s of game time across three region changes, 5 seams, 0 stuck; streaming work p50 0.8 / p99 9.1 / max 13.1 ms (24 of 145 work frames over 4 ms; the heaviest steps `nav_request` 13.0, `props_load` 7.5 ms), 9 loads, 3 unloads, 0 thrash, at most 15 chunks loaded, 210.4 m of margin; draw calls p50 40 / max 61; 270.2 s of music across 3 borders with **603 holes over 50 ms** (the longest 894 ms), every one placed on the main thread; peak live samples 57.3 MB of the 67.9 MB cap; 0 console errors, 0 failed requests. The plan's criterion: **NOT MET here** |
| `audio_check.mjs` (6.91 / 6.62; 80.1 s of wall) | **OK** in its default form: Play to the title's music 6.4 s, New Game to the Hollow 6.7 s, sound 0.38 s after the Hollow's music begins; 60.2 s of `music.valley_calm` with **194 holes over 50 ms** (the longest 249.6 ms), every one placed on the main thread (396 long tasks, the longest 359 ms); peak live samples 37.0 MB of the 48.0 MB cap; 0 console errors, 0 failed requests. The plan's criterion: **NOT MET here** |

So on the release build every Chromium check passes its default form: `audio_check.mjs`, `stream_check.mjs --world
--audio` and `world_check.mjs` here, `world_start_check.mjs` in the build run.

### The giant's assets (P41, W25)

The realistic giant's generated assets (`assets/giant/`, `docs/systems/P41.md`) on P41's branch, 14 November 2026.
Container as above; the other W25 lane's rendered suites and a render job shared the machine (loads 3.6-6.7).

**The Web test export** (`tools/build_web.sh --out=<scratch>`, the `Web` preset, P41's code only):

| | Bytes | |
| --- | --- | --- |
| `index.pck` raw / gzipped / shipped | 21,891,284 / 15,210,277 / **20,280,372** (19.34 MiB of 23) | two parts of 10,140,186 |
| The base (0.9.0-m9), shipped | 17,499,328 (16.69 MiB) | measured before W25 |
| `GIANT_SHARE` | **2,768,912 shipped (2.64 MiB)**, 4,292,544 raw, 22 files | the floor's <= 2.9 MiB: met; cap 4.6 |
| The giant's largest files, raw | the imported glTF 1,415,948; `designs` (four 512 px DXT5 layers with mipmaps) 1,398,308; the 512 px normal, masks and the hair atlas 349,604 each; albedo and ORM 174,828 each; the three detail maps 21,924 each; the model scene 11,597 | `pck_files.py --giant-share --verbose` |
| `tex_hi/` if the Web kept it | 2,097,296 raw, **1,814,464 shipped (1.73 MiB)** | excluded from both Web presets in W25 |

`build_giant.py --budget` estimated 2.85 MiB for the same files.

**Meshes, draw calls and primitives** (the index and the imported LODs: one surface a mesh):

| Mesh | Triangles | The LODs' triangles (Godot's error, m) |
| --- | --- | --- |
| `Body_Head` | 8,654 | 4,326 (0.004) ... 270 (0.055), 134 (0.094), 66 (0.171), 32, 16 |
| `Body_Torso` | 3,296 | 1,648 (0.016) ... 206 (0.105), 102 (0.200), 50, 24, 12 |
| `Body_Limbs` | 15,154 | 7,576 (0.008) ... 472 (0.128), 236 (0.254), 118, 58, 28, 14, 6 |
| `Eyes` | 1,120 | 560 (0.002) ... 8 (0.071) |
| `Hair_long_back` | 5,580 | 2,700 (0.143), 702 (0.214) |
| `Hair_crop` | 3,200 | 552 (0.054) |
| `Beard_full` / `Beard_short` | 3,360 / 1,280 | 1,106 / 280 / 14 and 304 / 40 |
| Garments | 388-3,130 (the boots 2,500) | 2-6 levels each |

| Look | Meshes | Triangles | LOD 1 | Coarsest |
| --- | --- | --- | --- | --- |
| Default (braies, belt, long hair, full beard) | 9 | 38,996 | 18,832 | 870 |
| Warrior (tunic, jerkin, belt, bracers, boots) | 12 | 47,630 | 23,146 | 1,268 |
| Chieftain (braies, belt, furs, jerkin, boots) | 12 | 45,126 | 21,896 | 1,290 |

Godot draws a mesh's coarsest LOD whose error, projected at the camera's distance, stays under one pixel
(`mesh_lod_threshold` 1.0; the error scales with the model, so these are stage 1's). At 120 m with the default 75°
vertical field of view that is an error of 0.256 m at 1280 px
wide and 0.171 m at 1920 px: the warrior draws 2,078 and 4,802 triangles; at 1920 px it falls under 4,000 from
about 151 m, where the long hair's 0.214 m LOD replaces its 2,700-triangle one. The giant is the player's own
character, so it is seldom that far from the camera; P45's probe gives the rendered numbers.

**Load and instance, headless** (`tools/gd.sh --headless --path . -s <scratch>/measure.gd`, two runs at loads
of 3.7 and 4.0):

| | Run 1 | Run 2 |
| --- | --- | --- |
| First load of `giant_model.tscn` (the script, the scene, the preloaded glTF) | 17.1 ms | 18.3 ms |
| The glTF again with the cache ignored, median of 5 | 6.3 ms | 6.7 ms |
| The nine Web-tier textures, first load (headless: no upload) | 2.1 ms | 2.1 ms |
| The two `tex_hi/` maps, first load | 1.3 ms | 1.1 ms |
| Instance, enter the tree (`_ready`: layers and defaults), free: the first / the median of 7 | 0.46 / 0.19 ms | 0.50 / 0.18 ms |

**The pipeline** (`nice -n 19`, Cycles at 2 threads): `--verify --skip-bake` 72 s (the cheap passes 50 s: the
normal 18.4, the albedo 8.3, the rest position 7.7; the designs 14 s; the export 4 s; the pack 3 s) and `--verify`
223 s (AO 104 s, thickness 48 s), both `GIANT VERIFY OK` with 12 files bit-exact; the pipeline's 13 tests 1.4-2.1 s.
On a fresh checkout (`git archive`) with an empty `GIANT_CACHE`: `--verify --skip-bake` 67 s and `--verify` 217 s,
both bit-exact. The normal bake jitters by a texel in about one bake in five (`TOLERATED`, `docs/systems/P41.md`).

### The W25 merge (P41 and P42)

P41 then P42 merged on the integration branch, 14 November 2026, with one fix-forward (`TipMatching.RMAX_USE`
0.97 -> 0.95: the exported palm is the knuckle line, so two end-of-arc samples at stage 3 turned the weapon 16-17°
off; `docs/systems/P42.md`). Container as above, loads 3.4-5.8 (the giant pipeline's verify ran inside the check).

**The check** (`tools/check.sh --build --slow --giant --require --strict-times`, then the 120 s soak):

| | Base (0.9.0-m9) | P41 merged | W25 merged (the failing run) | W25 merged (final) |
| --- | --- | --- | --- | --- |
| Default tier | 78.3 / 79.8 s (209 suites) | 64.2 s (210 suites) | 65.3 s | **70.4 s** (under 75: no re-run) |
| Slow tier | - | - | 321.6 s | **323.9 s** (budget 8 min) |
| Suites, checks, failures | 209, 38,005, 0 | 210, 38,320, 0 | 281, 49,645, 3 (`test_tip_matching`'s exported landmarks) | **281, 49,644, 0** |
| `--giant`: `--verify --skip-bake` | - | - | 67 s, `GIANT VERIFY OK` | 72 s, `GIANT VERIFY OK`; `--budget` 2.85 MiB |
| Soak | - | - | - | 120 s, 7,201 frames, `"errors":0` |

The suites that skip until both packages are in ran on the merged tree: `test_giant_look_real` 1,168 checks;
`test_tip_matching` over the exported landmarks, 1,004 samples, median 7.10°, worst 12.94° (the default landmarks
7.08° / 12.66°); `test_giant_shaders` on the real model (tier web; the Face and Hair framings of the long hair and
full beard drawn, `validate()` empty).

**Each package's cost** (the runner's per-suite times, the final run and the failing one; plan M10 §1.7):

| | Default (cap) | Slow (cap) | Gate |
| --- | --- | --- | --- |
| P41 | `test_giant_assets` 0.027-0.031 s; `test_web_presets` and `test_ship_docs` within their base noise: about **0.03-0.04 s** (0.4) | `test_design_array` 0.08-0.09 + `test_giant_tooling` 0.32-0.34: **0.40-0.42 s** (5) | 0 |
| P42 | eight new suites 0.52-0.53 s (`test_tip_matching` 0.14 and `test_giant_look_real` 0.06 now that the model exists) + `test_save_slots` and `test_save_migration` +0.06-0.08: **0.58-0.60 s** (0.6) | `test_appearance_random` 5.2-5.5, `test_giant_shaders` 4.8-6.4, `test_appearance_shrine` 0.11: **10.1-12.0 s** (20); the five moved suites 6.7-7.4 s more | 0 |
| The suites that load the giant (`test_rig_merge`, `test_growth`, `test_growth_456`, `test_camera_review_fixes`, `test_grab_throw`, `test_weapons`, `test_session_flow`) | 5.65-5.72 s against 6.13 / 6.63 on the base: no increase | | |
| P42's headroom | the five default suites it cut (`test_tutorial`, `test_boss_arena`, `test_schemas_v2`, `test_wolf`, `test_boss_disengage`) 4.05-4.17 s against 11.86-12.00 on the base: **7.7-8.0 s out of the default tier** (at least 3) | | |

**The real model's frame** (`tests/support/giant_shader_probe.tscn` under Xvfb, the Compatibility renderer, llvmpipe
at 2 threads, 320x240, the whole giant in the default look, web tier; P43 sets its caps from it):

| Run | Wall per frame | Render CPU | Render GPU |
| --- | --- | --- | --- |
| The check's rendered suite, failing run / final run | 41.9 / 54.4 ms | - | - |
| The probe alone, three runs (loads 3.9-4.2) | 41.2, 47.2, 34.3 ms | 45.9, 42.4, 39.2 ms | 46.4, 42.9, 40.0 ms |

On the same machine the stand-in of spheres and a card drew in 9.2-16.1 ms (P42's lane): the real model costs about
three times as much in software rendering, 34-54 ms a frame at loads of 4-6. At 960x720 with the hi tier one run
took 109 ms a frame.

### The skinned giant (P43, W26)

The skinned giant (`docs/systems/P43.md`) on P43's branch, 14 November 2026. Container as above; two Blender renders
shared the machine through all of it (about 3.7 of the 4 CPUs, loads 4-7), so these are a busy machine's times. The
base is the W25-merged tree (`2b55676`), whose default and slow tiers ran on the same machine the same day (74.0 s and
368.4 s); its gate tier is the 0.9.0-m9 ship check's (W24, 687.0 s), the last gate run of the same gate suites.

**The skin's CPU** (plan M10 §3.3 item 8; the cap 0.10 ms a frame): `SkinnedRig._drive_tree`, the `AnimationTree`'s
advance, the skeleton's update and `PoseBrainModifier`, timed around the calls on the final code:

| | Idle | Walking | A tip-matched heavy |
| --- | --- | --- | --- |
| Native, tight loops (the best of five batches of 200; two runs) | **0.057 ms** | **0.063 ms** | **0.085 ms** (0.100 in the noisier run) |
| Of which the modifier | 0.022 ms | 0.022 ms | 0.049 ms (the tip match, the two-bone solve and the wrist limit's re-solves) |
| In the game's frames (300 frames each, p10 / p50 / p90) | 0.105 / 0.122 / 0.178 ms | 0.123 / 0.146 / 0.195 ms | 0.151 / 0.175 / 0.231 ms (the lights) |

In the test runner (`--fixed-fps 60`, first person, a load of 4-5) a tick took 0.90 ms with the layers on against
0.62 ms with them off. Run back to back with the layers on and off, `test_grab_first_person` took 987 / 1,131 ms
against 1,032 / 917 ms and `test_weapons` 1,306 / 1,170 ms against 1,168 / 1,041 ms: the layers cost those two
suites at most about 0.15 s each.

**The rendered suites** (Xvfb, the Compatibility renderer, llvmpipe at 2 threads, 320x240; the final check's run):

| Suite | Base | P43 | |
| --- | --- | --- | --- |
| `test_skinned_rig_render` (slow, new) | - | 10.0 s | stage 1: 9 frames, 51.7 ms a frame of the whole giant (43.8 alone; P42's probe 34-54 ms) |
| `test_skinned_rig_stages` (gate, new) | - | 26.7 s | stages 4 and 6 with the reinforced club, and the pressed-close passage |
| `test_world_build` (`world_draw_probe`) | 29.9 s | 31.0 s (34.6 in the first final check) | the giant's first shader compiles; the giant adds 10 draw calls to each viewpoint (the stylized giant 8): at most 50 (48) |
| `test_formation_perf` (`formation_draw_probe`) | 10.0 s | 10.6 s | 90 calls near a stage-4 giant, as before; 8 far (10) |
| `test_rig_draw_calls` (`rig_draw_probe`) | 3.9 s | 4.6 s | the twelve rigs: 77 calls, as before |

**The determinism gate** (`tests/gate/test_giant_determinism.gd`, 177.0 s): the seeded 120 s soak without the skin,
with the skin and the Wanderer's look and with the Ash Raider's printed byte-identical `AUTOPILOT_RESULT` lines; the
skin's runs posed 7,204 frames with 254 rig footfalls and showed different meshes for the two looks. The seeded Valley
run (intimidate, novice, seed 3, 150 s) printed the same result with and without the skin (but for the PerfProbe's
timings and the node samples): 4 grabs, 3 throws, 252 held-visual writes, 9,001 posed frames. Every child run: 0
errors, 0 warnings, nothing leaked at exit.

**The check** (`tools/check.sh --build --slow --gate --giant --require --strict-times`, then the 120 s soak). The
first run failed five checks of the slow tier's route suites: the crosshair probe's per-bone boxes of the torso lay on
the third-person centre ray where the surface was not; the probe now tests the bones' triangles (`docs/systems/P43.md`,
"Tests"), and the second run passed:

| | Base | P43, first run | P43, final |
| --- | --- | --- | --- |
| Default tier | 74.0 s (the W25 merge: 70.4 s) | 70.6 s | **72.0 s** (under 75: no re-run) |
| Slow tier | 368.4 s | 366.3 s | **361.5 s** (budget 8 min) |
| Gate tier | 687.0 s (W24) | 919.4 s | **881.6 s** (budget 50 min) |
| Suites, checks, failures | 281, 49,839, 0 (no gate tier) | 316, 53,613, 5 | **316, 53,619, 0** |
| `--build` | - | every scene rebuilt, none changed; the world's seams ok | the same |
| `--giant` | `--verify --skip-bake` 72 s, 12 files; `--budget` 2.85 MiB (W25) | 68 s, 13 files with the clips (3.0 s) | 75 s, `GIANT VERIFY OK`, 13 files; `--budget` **2.87 MiB** (cap 4.6) |
| Soak | - | - | 120 s, 7,201 frames, `"errors":0`, 2 fence breaks, 2 loot, 10 debris |

**The package's cost** (plan M10 §1.7 rule 2: its own suites plus the change in the suites that load the giant,
from the runner's per-suite times of the final run against the base; `python3 tools/giant_suites.py` lists 125
default, 44 slow and 23 gate suites besides P43's own):

| Tier (cap) | Its own suites | The suites that load the giant | Cost |
| --- | --- | --- | --- |
| Default (0.6 s) | `test_skinned_rig` 0.283 + `test_skin_rules` 0.039: **0.32 s** | the eight it changed or that load the giant by name (`test_rig_merge`, `test_growth`, `test_growth_456`, `test_camera_review_fixes`, `test_grab_throw`, `test_weapons`, `test_session_flow`, `test_grab_first_person`): +0.08 s (the two first-person suites +0.48 and +0.51, `test_growth` -0.43, `test_grab_throw` -0.35); all 125: -4.8 s | **0.40 s** |
| Slow (45 s) | `test_skinned_rig_render` 10.0 + `test_skinned_rig_motion` 2.0: **12.1 s** | the rendered suites (`test_world_build` +1.1, `test_formation_perf` +0.7, `test_rig_draw_calls` +0.7) and the probe's routes (`test_growth_route` +0.9, `test_growth_route_456` +1.5): +4.9 s; all 44: -19.0 s | **17.0 s** |
| Gate (6 min) | `test_giant_determinism` 177.0 + `test_skinned_rig_stages` 26.7: **203.7 s** | all 23 against W24's run: -7.2 s | **3.4 min** |

The sums over all the suites that load the giant are the machine's noise (the base's default tier ran at 74.0 s, the
final run's at 72.0 s with P43's suites in it), so the costs above count the suites P43 changed or drew; `test_anchors`
(every script compiled) took 12.6 s against 11.1.

**The capture tour** (`--scenario=capture_m10 --skin` with `--write-movie`, Xvfb, llvmpipe; `docs/systems/P43.md`):
2,331 frames at 30 fps (77.7 s of video at 1280x720; the 38 frames at the window's 960x540), every beat played,
`"errors":0`, in 8 min 30 s of wall time beside the two renders (the plan assumed 4 minutes). Headless (no frames)
it runs in 11 s.

### The W26 merge (P43 and P44)

P43 then P44 merged on the integration branch, 14 November 2026 (tag `wave-26-merged` on the second merge, `wave-26`
on the final commit), with one fix-forward: `GiantModel.play_idle()`, which P44's preview calls and P43's branch had
not added, so that the creator's giant idles (`docs/systems/P43.md`, `P44.md`). Container as above. The next wave's
two lanes and another session's render shared the machine from the second merge on: loads 4.3-5.6 during the merges'
default tiers, 5.1-6.5 during the final check's default and slow tiers, 6.5-13.6 during its gate tier.

**The check** (`tools/check.sh --build --slow --gate --giant --require --strict-times`, then the 120 s soak; the two
merges ran `--build` and the default tier):

| | Base (W25 merged) | P43 merged | W26 merged (both) | W26 final (with the fix) |
| --- | --- | --- | --- | --- |
| Default tier | 74.0 s | 65.4 s | 63.8 s | **69.0 s** (under 75: no re-run) |
| Slow tier | 368.4 s | - | - | **365.6 s** (budget 8 min) |
| Gate tier | 687.0 s (the 0.9.0-m9 ship check, 29 suites) | - | - | **960.0 s** (31 suites; budget 50 min) |
| Suites, checks, failures | 281, 49,839, 0 | 220, 40,909, 0 | 224, 41,207, 0 | **323, 54,069, 0** |
| `--giant`: `--verify --skip-bake` | 72 s, 12 files | - | - | 72 s, `GIANT VERIFY OK`, 13 files (the clips 3.1 s); `--budget` 2.87 MiB |
| Soak | - | - | - | 120 s, 7,201 frames, `"errors":0`, 2 fence breaks, 2 loot |

The three full builds left the tree unchanged (64 chunks, 112 seams); no suite printed a skip note. One more default-tier
run alone, after the check and at loads 11-13, read 85.5 s (224 suites, 0 failures): on this machine the tier's time
follows the load, and the check's own run decides.

**Each package's cost** (the runner's per-suite times; plan M10 §1.7; three default runs - P43 merged, both merged,
final - and the final check's slow and gate tiers):

| | Default (cap) | Slow (cap) | Gate (cap) |
| --- | --- | --- | --- |
| P43 | `test_skinned_rig` 0.23-0.27 + `test_skin_rules` 0.02-0.03: **0.26-0.29 s** own (0.6). The eight named suites that load the giant 6.14-6.87 s against 6.99 on the base: `test_grab_first_person` +0.19 to +0.46 and `test_weapons` +0.22 to +0.34 (the suites that turn the layers on; P43's back-to-back runs put the layers at 0.15 s each at most), the other six 0.8-1.4 s faster (noise): no net increase | `test_skinned_rig_render` 9.9 + `test_skinned_rig_motion` 1.6 = 11.5 s own; the five rendered and probe suites +4.7 s (`test_world_build` 34.3 against 29.9, `test_formation_perf` +0.5, `test_growth_route` +0.2, `test_rig_draw_calls` and `test_growth_route_456` -0.3 each): **16.1 s** (45) | `test_giant_determinism` 190.3 + `test_skinned_rig_stages` 27.9: **218.2 s, 3.6 min** (6 min) |
| P44 | `test_creator_screen` 0.32-0.43, `test_shrine_appearance` 0.18-0.19, `test_giant_preview` 0.12-0.13, `test_creator_layout` 0.06-0.10: **0.69 s** own on the merge (loads about 5) and **0.84 s** in the final check (loads about 6) (0.8: at the cap); the six rewritten suites 2.41-2.79 s against 2.90 on the base: no increase | `test_appearance_render` 12.4 (131 tiles, 8.9 s in the probe), `test_shrine_appearance_saves` 0.44, `test_creator_controls` 0.19: **13.0 s** (40) | 0 (0) |
| The suites that load the giant (`tools/giant_suites.py`: 128 default, 46 slow, 23 gate with W26's own) | 43.7 / 41.5 / 46.2 s against 51.1 on the base | 263.6 s against 287.7 | 373.6 s against 335.0 (0.9.0-m9) and 327.8 (P43's lane): the gate tier ran at loads up to 13.6 |
| The 29 gate suites that existed before | | | 741.8 s against 687.0 (0.9.0-m9) and 677.9 (P43's lane): +55 s under the load (`test_world_bot_smoke` +26, `test_valley_audio_determinism` +13, `test_war_camp_leash` +8) |

`test_anchors` (every script compiled) took 10.4-10.9 s against 11.1 on the base: the two packages' scripts are
inside its noise.

**The creator's idle** (the fix-forward): `play_idle()` costs 0.07 ms for a preview at best and 0.10-0.19 ms on
average (a run-time `AnimationPlayer` with the clip library; 12 models, twice) and 0.007-0.008 ms a frame headless.
The creator's two default suites ran four times with it and four times without, alternating, at loads of 11-13:
`test_creator_screen` 355-574 ms with and 407-488 ms without - no difference outside the noise. In the game's window
(Xvfb, llvmpipe, 1280x720, `--mode=world --creator`, 170 frames at 30 fps) the preview's giant moves and repeats
every 60 frames: frames 60 frames apart are identical, frames 13 apart differ in 6,161 pixels of the giant's outline.

**On the merged tree** the option check draws the same shares as on
P44's branch (still tiles stand in the relaxed pose: preset min 0.0254, beard 0.0702, hair 0.0910, dye 0.0289; best in
the views tattoo 1,844 px in first person and 127 from behind, paint 1,416 and 56, mark 180 and 37, scar 1 and 3 - the
known miss), `test_skinned_rig_render` drew the whole giant at stage 1 in 43.5 ms a frame, `test_giant_shaders` in
60.9 ms, and the determinism gate's three soaks and two Valley runs were byte-identical with the creator's code in
(7,204 posed frames and 254 rig footfalls; 4 grabs, 3 throws, 252 held-visual writes).

### The M10 Web build and its budgets (P45, W27)

P45 (`docs/systems/P45.md`) on its branch, in two sittings: the realistic skinned giant and the creator in the Web
release, with the owner's answer 1 applied (the Web pack keeps the 1024 px maps; the budget for `-m10` is 26 MB and
the giant's share 7.6 MB). Container as above (4 shared CPUs, no GPU, a debug build). **The native captures** were
taken on 14 November 2026 on the package's code before `wave-26` was merged into the branch, the machine shared
with the other lane, the owner's preview and two reviewers (1-minute loads 9-18): their times are a busy machine's
and indicative, their counts are not affected. **The exports and the Chromium checks** are of 18 November 2026, on
the branch with `wave-26` merged (it adds `GiantModel.play_idle()`), each check alone on the machine (loads 1-8,
which are Chromium's own software rendering). The version is still `0.9.0-m9`, so **every export was measured with
`tools/build_web.sh --budget-mb=26`** (the share's cap follows: 7.6); at the version's own default of 23 MB the
same build also passes (21.36 of 23; the share 4.45 of 4.6).

**The exports** (the final code; `tools/build_web.sh --budget-mb=26`, then `--preset="Web (test)"`):

| | `Web` (the release) | `Web (test)` |
| --- | --- | --- |
| `index.pck` raw / gzipped / shipped | 24,231,460 / 16,796,974 / **22,395,968 (21.36 MiB of 26; the target <= 24.3)** | 25,339,992 / 17,613,331 / 23,484,444 (22.40 MiB) |
| Parts (at most 15 MB each) | two of 11,197,984 | two of 11,742,222 |
| `GIANT_SHARE` (cap 7.6) | 6,461,793 raw, **4,669,688 shipped (4.45 MiB)**, 32 files | 4,668,748 shipped (4.45 MiB), 32 files |
| Audio | 9.28 MB of the 23.11 MB pck (40 %) | 9.28 MB of 24.17 MB (38 %) |
| Files; test content | 2,839; `pck_files.py --check-no-test`: none; the release's data validates without `data/test` | 122 test files packed |
| `index.wasm` | 37,700,666 (packed 12,528,700) | the same engine |

The W25 test export shipped 19.34 MiB with a share of 2.64 MiB (the 512 px maps only; P41 measured `tex_hi/` at
1.73 MiB shipped if the Web kept it); P43's clips and P44's creator brought the estimate to 2.87 MiB. With `tex_hi/`
in the pack the share is 4.45 MiB: 3.15 MiB under its cap, which is P46's room for styles.

**`tex_hi/` in the packs.** `python3 tools/pck_files.py builds/web/index.pck` lists
`assets/giant/tex_hi/normal.png.import` and `orm.png.import` (their imported textures are the remaps' targets, counted
in the share) and no `assets/giant/manifest.json`. A Linux pack (`godot --headless --export-pack "Linux"`,
25,627,184 bytes, of 14 November) lists the same two, the 512 px tier and the manifest: 33 giant files, 4.46 MiB as the Web would
ship them. **The tier in the running Web build**: the game's probe prints the tier each giant's materials were built
with (`GiantLook.built_tier`); the release export in headless Chromium printed `"tiers":["hi"]` in the creator's
preview, in the Valley after Begin and in the world after Continue, in every run below.

**Draw calls, primitives and memory, native** (Xvfb, the Compatibility renderer, llvmpipe at 2 threads, 640x360;
the commands of "Commands" above with `--skin`, and the probe's tours of `docs/systems/P45.md`):

| What | `low` (the Web's preset) | `medium` | Budget |
| --- | --- | --- | --- |
| The Valley walk (`--scenario=valley_walk --walk-teleport`), draw calls p50 / p95 / p99 / max | **94 / 139 / 143 / 152** (before M10: 93 / 143 / - / 154) | 228 / 323 / 365 / 395 (P22's last `medium` walk: 317 / 412 / 443 / 473) | <= 250: met at `low`; `medium` was never within it in the Valley (the sun's shadow passes) |
| The Valley walk, primitives at most; CPU per tick p95 | 49,398; 12.3 ms at loads 9-13 beside llvmpipe (not a quiet figure) | 141,436; 17.3 ms | - |
| The stress arena with the giant (`--scenario=stress`, 45 s), draw calls p50 / p95 / p99 / max | **75 / 126 / 147 / 153**; CPU per tick p95 4.18 ms, twelve combatants throughout, 0 errors | 344 / 583 / 649 / 674 (the arena's own sun: four shadow cascades whatever the preset, and twelve merged rigs in each); CPU per tick p95 8.83 ms at loads 14-17 | <= 250: met at `low`, the Web's preset; **a miss at `medium`** (the shadow passes; the stress arena was never measured at `medium` under a window before) |
| The world's viewpoints (`tests/slow/test_world_build.gd`'s `world_draw_probe`) | 18-40 static over the 17 viewpoints (the most: the woodcutters' camp), **28-50 with the giant** (+10 at every viewpoint) | - | <= 250: met |
| The giant alone in the Valley, the fullest look (the Northern Chieftain: 12 meshes) - the frame's counts with his models shown and hidden (P45's branch; re-measured on the candidate in "The M10 gate, lane web": 12 and 20,578) | **12 draw calls, 20,678 primitives** | 36 draw calls, 62,034 primitives (three passes: the sun's two shadow cascades) | <= 13 calls and <= 55,000 primitives at `low`: met |
| Texture memory (the rendering server's monitor, the sandbox arena): without the skin / the 512 px tier / the 1024 px tier | 7.47 / 10.20 / **11.70 MB**: the giant adds 2.73 MB at the Web tier of W25-W26 and **4.23 MB with the 1024 px maps** | - | <= 9 MB: met |
| Mesh buffers: the model alone, every mesh shown | **3.33 MB** (the whole sandbox: 10.08 MB) | - | <= 3.5 MB: met |

In the sandbox arena, whose own sun casts four shadow cascades whatever the preset, the same giant costs 60 calls
(five passes of 12); the Wanderer's nine meshes 45.

**The skin's CPU a frame** (`--ui-probe-bench`: `SkinnedRig._drive_tree`, the tree's advance, the skeleton's update
and `PoseBrainModifier`'s pass in a tight loop inside the running game, the best of five batches of 200, the giant
idle):

| Where | A frame | Budget |
| --- | --- | --- |
| Native, headless, the sandbox (load 12) | 0.071 ms | <= 0.10: met |
| Native under Xvfb, the sandbox, the 512 px / 1024 px tier (load 11) | 0.074 / 0.078 ms | <= 0.10: met |
| **The Web** (the release export, headless Chromium, SwiftShader, 640x360; 1,000 modifier runs timed each): the Valley after Begin, the player alone | **0.127 ms** (0.2155 ms on 14 November at loads 9-18) | <= 0.35: met |
| The Web: the world after Continue, the player alone | **0.116 ms** | <= 0.35: met |
| The Web: the creator's preview open over the shrine (two skinned giants in the tree; the player's rig timed) | **0.128 ms** | <= 0.35: met |

**Shader stalls** (§2.12: each first frame at most 3x the run's median frame; the probe's marks: the longest of the
three frame intervals after the mark against the median of the forty after them):

| Mark | Native (Xvfb, llvmpipe, 640x360) | Web (headless Chromium, SwiftShader, 640x360) | |
| --- | --- | --- | --- |
| The title's worst frame until its buttons enable | 2,220.8 ms against 5.6 ms (394x) | 1,081.5 ms against 16.7 ms (64.8x) before New Game; 651.0 ms against 25.6 ms (25.4x) before Continue | **a miss by design**: this frame is the title's own warm-up of the giant's shaders behind "Preparing...", with New Game and Continue held until it is done |
| The creator's first frame (New Game) | 396.1 ms against 155.3 ms (2.55x) | **524.8 ms against 150.0 ms (3.50x)**; 591.3 against 518.1 (1.14x) on 14 November at loads 9-18 | met natively; **a miss on the Web in the quiet run** (half a median frame over the rule), within 3x in the busy one, where every frame was slow |
| A level's first frame: the Valley after Begin | 211.7 ms against 127.8 ms (1.66x); the load's worst frame 441.8 ms | 506.2 ms against 189.4 ms (2.67x); the load's worst frame 2,691.9 ms. On 14 November at loads 9-18: 8,803 against 1,014.5 (8.68x), the load's worst frame 60.4 s | met in the quiet run; the busy run's first frame is the machine's (the same build, the same shaders) |
| A level's first frame: the world after Continue | 257.2 ms against 210.4 ms (1.22x); the load's worst frame 354.0 ms | 1,353.5 ms against 552.6 ms (2.45x); the load's worst frame 2,724.1 ms | met |
| The first "Change your look..." at a shrine | 267.3 ms against 174.7 ms (1.53x) | 281.5 ms against 214.4 ms (1.31x) | met |

**No warm-up was added to the loading screen.** §3.5 asks for one only if the shrine path or Continue stalls above
3x the median: Continue's first frame is 1.22x natively and 2.45x on the Web, the shrine's "Change your look..."
1.53x and 1.31x. P44's title warm-up already draws the giant's variants in a hidden viewport before New Game and
Continue enable, which is the frame the first row reports. The one miss it leaves is the creator's first frame on
the Web's New Game path in the quiet run (3.50x: 525 ms, about 375 ms over a median frame; what in
that frame costs it was not isolated). It is recorded as a miss, not warmed: the
loading screen is not on that path, and software WebGL's frame times decide the ratio (1.14x under load). The
native tours' frames are llvmpipe's at 640x360 (128-210 ms a frame), so their ratios, not their
milliseconds, are the result.

**The five Chromium checks on the release build** (`builds/web`, the branch with `wave-26` merged, 18 November; `stream_check`
on `builds/web_test`; one after another, nothing else on the machine; the loads at each check's start and end):

| Check | Result |
| --- | --- |
| `creator_check.mjs --size=640x360` (1.3 / 7.1; 167 s) | **OK**, 3 budget misses reported (the title's frame twice, the creator's first frame 3.50x; the tables above). New Game: the title ready 9 s after Play, the creator open, PageDown from Presets to Skin, R, Ctrl+Z (undone), Ctrl+Enter: the Valley loaded, one pointer-lock request, inside the gesture, locked; the first save holds `level.valley` and a look; the tier `["hi"]`. Shrine: the fixture Continued, the shrine screen open after 3 tries of E, Appearance, "Change your look...", the creator over the shrine. 0 console errors, 0 failed requests; the engine's 8 s starting-ring warning once on Continue (listed apart) |
| `world_start_check.mjs` (7.1 / 7.1; 153 s) | **OK**: Play starts the engine with no arguments in 8.4 s and writes no save at the title; Enter, then Ctrl+Enter in the creator: the first save 26.9 s later holds `level.valley` and a look. "Start in the open world": one press arms it (no engine file fetched) and it lapses after 6 s; two presses start the engine with `["--","--mode=world","--creator"]`, no save while the creator shows, and Ctrl+Enter saves `level.world` (stage 3, level 6, a look) 36 s later. 0 console errors, 0 failed requests |
| `audio_check.mjs`, first run (7.1 / 8.4; 99 s) | **FAILED** in its default form on one hole the recorder did not place on the main thread (206.1 ms at 29.1 s of the page; the other 192 holes over 50 ms were the main thread's, the longest 484.7 ms; page frames p50 283 ms). One Ctrl+Enter; the Hollow's music 23.6 s after New Game |
| `audio_check.mjs`, second run (0.6 / 5.3; 89 s) | **OK** in its default form: 60.3 s of `music.valley_calm`, the Hollow's music 15 s after New Game (the creator between them), sound 0.23 s after it, **269 holes over 50 ms** (the longest 336.7 ms), every one while the main thread left the mixer unserved (333 long tasks, the longest 296 ms; page frames p50 183 ms); peak live samples 37.1 MB of the 48.0 MB cap; 0 console errors, 0 failed requests. The plan's criterion: **NOT MET here** |
| `world_check.mjs` (8.4 / 7.1; 516 s) | **OK** in its default form: the fixture Continued with one Enter (Play to the title's music 7.2 s, Enter to control 19.8 s), the fast travel to the King's Road waystone 6.5 s with no refusal; a 787.7 m walk in 80.7 s of game time across three region changes, 5 seams, 0 stuck; streaming work p50 0.9 / p99 15.3 / max 24.7 ms (18 of 143 work frames over 4 ms; `props_add` 24.7, `props_load` 16.1, `nav_request` 15.3 ms), 9 loads, 3 unloads, 0 thrash, 213.2 m of margin; draw calls p50 42 / max 63 (0.9.0-m9: 40 / 61); page frames while walking p50 **766.7 ms**; 470.1 s of music across 3 borders with **607 holes over 50 ms** (the longest 1,683 ms), every one placed on the main thread; peak live samples 57.3 MB of the 67.9 MB cap; 0 console errors, the engine's starting-ring warning once. The plan's criterion: **NOT MET here** |
| `stream_check.mjs --build=builds/web_test --world --audio` (7.1 / 4.7; 149 s) | **OK** in its default form: a 397.5 m walk in 47.6 s of game time, Play to the walk 43.9 s; streaming work p50 0.9 / p99 4.6 / max 6.1 ms, 6 loads, 3 unloads, 0 thrash, 226.1 m of margin; draw calls p50 40 / max 60; page frames p50 283.3 ms; 104.3 s of music across 4 borders with **353 holes over 50 ms** (the longest 574.7 ms), every one placed on the main thread; peak live samples 57.1 MB of 67.9; 0 console errors (one page error at exit, not counted, as before). The plan's criterion: **NOT MET here** |
| `test_creator_check.mjs`, `test_audio_check.mjs` | 34 checks and 26 checks, 0 failures |

So the five checks pass their default forms on the release build, `audio_check.mjs` on its second run: its first
failed on a single unplaced hole, the kind of miss the Web build checklist's M6 row records for this machine
(`docs/plans/FOLLOWUPS.md`). The world's walk draws two calls more than on 0.9.0-m9 at p50 and at most, and
its page frames take 0.77 s at p50 on SwiftShader at 1280x720. The first round of the creator check on 14 November
(loads 9-18) passed New Game with the stalls of the tables above and broke in the shrine part (the page crashed
during a screenshot once the world had loaded; with `--no-skin` Continue did not load the world in time at all); the
shrine part passed on the quiet machine.

**The check and the package's cost** (`tools/check.sh --build --slow --giant --require --strict-times`, then the
120 s soak; 18 November, loads 1.4-5.3, on the branch with `wave-26` merged):

| | W26 final | P45 |
| --- | --- | --- |
| Default tier | 69.0 s | **69.9 s** (under 75: no re-run) |
| Slow tier | 365.6 s | **366.6 s** (budget 8 min) |
| Suites, checks, failures (default and slow) | - | **293, 50,955, 0** |
| `--giant` | 72 s, 13 files; `--budget` 2.87 MiB of 4.6 | 15 pipeline tests; 68 s, `GIANT VERIFY OK`, 13 files; `--budget` **4.64 MiB of 7.6** (the Web keeps `tex_hi/`; the real share 4.45) |
| Soak | 120 s, 7,201 frames, `"errors":0` | 120 s, 7,201 frames, `"errors":0`, 2 fence breaks, 2 loot |

The build left the tree unchanged (64 chunks, 112 seams) and no suite printed a skip note. The first run of this
check stopped at the giant pipeline's tests: P41's `BudgetTest` still expected the rule from before the owner's
answer 1 (23 MiB, a cap of 4.6, `tex_hi/*` excluded on the Web); it now expects 26, 7.6 and the Web keeping the
maps (`docs/systems/P45.md`).

P45's cost by the runner's per-suite times (plan M10 §1.7; caps 0.1 s / 10 s / 0): default `test_giant_web_presets`
**0.011 s** (new; `test_web_presets` 0.024 s as before, `test_build_web_budget` 0.209 s against 0.425); slow
`test_giant_tooling` 0.549 s against 0.427, **+0.12 s**; gate none. The suites that load the giant
(`tools/giant_suites.py`): default 47.3 s against 46.2 on the W26 merge, slow 271.9 s against 263.6 - none of them
runs this package's code (the probe exists only with `--ui-probe`), so the differences are the runs'. `test_anchors`
11.3 s against 10.9.

### The W27 merge (P45 and P46)

P45 then P46 merged on the integration branch, 18 November 2026 (tag `wave-27` on the final commit), with one
fix-forward: `GiantLook.sway`, P46's hair sway, read world transforms while the giant was out of the tree for a
frame of the sandbox's reset - three engine errors in the skinned 120 s soak, which the gate tier's
`test_giant_determinism` counts (`docs/systems/P46.md`, "After the W27 merge"). Container as above, the machine
quiet: loads 0.1-1.6 during the merges and the checks, 0.7-6.8 during the Chromium checks (their own software
rendering). One conflict, in `docs/plans/FOLLOWUPS.md` (each package's section kept); the giant's assets and its
tools are P46's, with P45's budget test (26 MB, the share's cap 7.6, the Web keeping `tex_hi/`) merged into
`tools/giant/test_giant_tools.py` by git.

**The check** (`tools/check.sh --build --slow --gate --giant --require --strict-times`, then the 120 s soak; the
two merges ran `--build` and the default tier; `--giant-full` and `--audio` are left to the gate and to P47):

| | Base (W26 final) | P45 merged | W27 merged (both) | First full check (both merged) | W27 final (with the fix) |
| --- | --- | --- | --- | --- | --- |
| Default tier | 69.0 s | 73.7 s | 69.1 s | 69.0 s | **70.2 s** (under 75: no re-run) |
| Slow tier | 365.6 s | - | - | 358.0 s | **360.3 s** (budget 8 min) |
| Gate tier | 960.0 s (31 suites, loads up to 13.6) | - | - | 898.6 s | **899.7 s** (31 suites; budget 50 min) |
| Suites, checks, failures | 323, 54,069, 0 | 225, 41,265, 0 | 225, 42,732, 0 | 324, 55,692, **4** (`test_giant_determinism`: the two skinned soaks' errors and their results against the run without the skin) | **324, 55,698, 0** |
| `--giant`: `--verify --skip-bake` | 72 s, 13 files; `--budget` 2.87 MiB of 4.6 | - | - | 74 s, 13 files | 15 pipeline tests; 75 s, `GIANT VERIFY OK`, 13 files (the two normal maps one texel off by 1/255, the bake's own jitter, in both runs); `--budget` **5.92 MiB of 7.6** |
| Soak | 120 s, 7,201 frames, `"errors":0` | - | - | not reached | 120 s, 7,201 frames, `"errors":0`, 2 fence breaks, 2 loot |

The four full builds left the tree unchanged (64 chunks, 112 seams); no suite printed a skip note. After the fix the
three soaks of the determinism gate are byte-identical again (7,204 posed frames and 254 rig footfalls with the
skin) and its Valley run is identical with and without the skin (4 grabs, 3 throws, 252 held-visual writes).

**Each package's cost** (the runner's per-suite times; plan M10 §1.7; four default runs - P45 merged, both merged,
the first full check, the final - and the two full checks' slow and gate tiers):

| | Default (cap) | Slow (cap) | Gate (cap) |
| --- | --- | --- | --- |
| P45 | `test_giant_web_presets` (new): **0.009-0.010 s** (0.1). The two changed suites did not grow: `test_web_presets` 0.021-0.024 s against 0.024, `test_build_web_budget` 0.22-0.24 s against 0.43 | `test_giant_tooling` 0.56 / 0.60 s against 0.43: **+0.13 to +0.18 s** (10) | 0 (0) |
| P46 | no suite of its own; its five changed suites (`test_appearance_schemas`, `test_giant_look`, `test_giant_assets`, `test_rig_merge`, `test_camera_review_fixes`) 0.33-0.35 s against 0.33 on the base: **+0.01 to +0.02 s** (0.1), the fix's new test in `test_giant_look` included (0.037 s against 0.032). The 0.176 s that suite read in P46's own check is the first load's noise: it read 0.385 s on the P45 merge, which has none of P46's code | `test_appearance_render` (P44's option check, now 176 tiles in 11 grids) 13.5 / 13.1 s against 12.4: **+0.7 to +1.2 s** (+10) | 0 (0) |
| The suites that load the giant (`tools/giant_suites.py`: 128 default, 46 slow, 23 gate) | 47.4 / 47.5 / 46.9 / 47.7 s against 46.2 on the base (P45's lane 47.3, P46's lane 43.1): +0.7 to +1.5 s over 128 suites, inside the runs' spread | 264.8 / 265.3 s against 263.6 | 340.2 / 343.2 s against 373.6 (the base ran at loads up to 13.6) |
| The eight named suites | 7.16 / 7.44 / 7.29 / 7.40 s against 6.87 (P45's lane 7.29, P46's 6.59) | | |

`test_anchors` (every script compiled) took 10.6-11.1 s against 10.9 on the base. The gate tier is a minute
shorter than at W26 on the quiet machine (`test_giant_determinism` 175.5 s against 190.3, `test_world_bot_smoke`
88.7 against 104.6).

**P46's look on the merged tree** (llvmpipe, the web tier, 320x240; the quiet machine P46's own check did not
have): the whole giant at stage 1 draws in **37.7-38.5 ms a frame** (`test_skinned_rig_render`) against 34.5 ms
on P45's branch the same day, without P46's hair: about a tenth more for the second pass; the shader suite's model
frame 39.2 ms against 38.4; the option check 537-558 ms a grid of 16 tiles against 535. The option check draws the
shares of P46's table (preset min 0.0436, beard 0.0283, hair 0.0561, scar 0.0003; best in the views tattoo 4,440 px
in first person and 129 from behind, paint 1,439 and 62, mark 183 and 37, scar 1 and 63), with no known miss.

**The capture tour on the merged candidate** (`--scenario=capture_m10 --skin` under Xvfb with `--write-movie`,
llvmpipe at 2 threads): 38 beats, 38 frames saved, no beat refused, 2,328 frames (77.6 s of video), `"errors":0`,
0 warnings, 7 min 17 s of wall time.

**The candidate's Web exports** (`tools/build_web.sh --budget-mb=26`, then `--preset="Web (test)"`; the version
is still `0.9.0-m9`):

| | `Web` (the release) | `Web (test)` |
| --- | --- | --- |
| `index.pck` raw / gzipped / shipped | 25,791,588 / 17,645,654 / **23,527,540 (22.44 MiB of 26; the target <= 24.3)** | 26,900,120 / 18,461,754 / 24,615,672 (23.48 MiB) |
| Parts (at most 15 MB each) | two of 11,763,770 | two of 12,307,836 |
| `GIANT_SHARE` (cap 7.6) | 8,016,851 raw, **5,796,784 shipped (5.53 MiB)**, 32 files | 5,798,232 shipped (5.53 MiB), 32 files |
| Audio | 9.28 MB of the 24.60 MB pck (38 %) | 9.28 MB (37 %) |
| Files; test content | 2,839; `pck_files.py --check-no-test`: none; the release's data validates without `data/test` | the test levels packed |
| `tex_hi/` | `assets/giant/tex_hi/normal.png.import` and `orm.png.import` listed; no `assets/giant/manifest.json` | the same |

P45's branch shipped 21.36 MiB with a share of 4.45; P46's target catalogue adds 1.08 MiB to both, as its second
export predicted (5.53 and 22.42). 2.07 MiB of the share and 3.56 MiB of the budget are left.
`web/launcher.html`'s `BUILD` line carries this release export's byte counts.

**The five Chromium checks on the candidate** (the exports above, headless Chromium with SwiftShader, one after
another, nothing else on the machine; software WebGL, so the timings are indicative; the loads at each check's
start and end):

| Check | Result |
| --- | --- |
| `creator_check.mjs --size=640x360` (0.7 / 5.5; 111 s), and once more (110 s) | **OK** both times, **4 budget misses** reported each time. New Game: the title ready 9.5 s after Play (warmed), the creator open, Presets to Skin, R, Ctrl+Z (undone), Ctrl+Enter: the Valley loaded 8.9 / 8.5 s later, one pointer-lock request inside the gesture, locked; the first save holds `level.valley` and a look; the tier `["hi"]`. Shrine: the fixture Continued (5.3 / 5.5 s), the shrine screen after 3 tries of E, Appearance, "Change your look...", the creator over the shrine. 0 console errors, 0 engine warnings, 0 failed requests. Stalls (first frame against the median): the title 83.5x and 85.8x / 89.1x and 33.2x (by design: P44's warm-up); **the creator's first frame 3.31x / 3.10x** (530 / 480 ms against 160 / 155; P45's branch 3.50x); the Valley after Begin 1.45x / 1.08x; **the world's first frame on Continue 3.54x / 3.69x** (938 / 915 ms against 265 / 248; P45's branch 2.45x, 1,354 ms against 553); "Change your look..." 2.31x / 1.80x. The skin's CPU a frame: 0.109 / 0.135 ms in the Valley, 0.105 / 0.123 ms in the world, 0.098 / 0.107 ms with the creator's preview over the shrine (<= 0.35) |
| `world_start_check.mjs` (5.5 / 5.3; 114 s) | **OK**: Play starts the engine with no arguments in 7.5 s and writes no save at the title; Enter, then Ctrl+Enter in the creator: the first save 17.3 s later holds `level.valley` and a look. "Start in the open world": one press arms it (no engine file fetched) and it lapses after 6 s; two presses start the engine with `["--","--mode=world","--creator"]`, no save while the creator shows, and Ctrl+Enter saves `level.world` (stage 3, level 6, a look) 20.7 s later. 0 console errors, 0 failed requests |
| `audio_check.mjs` (5.3 / 6.8; 91 s) | **OK** in its default form on the first run: 60.4 s of `music.valley_calm`, the Hollow's music 16.8 s after New Game, sound 0.33 s after it, **264 holes over 50 ms** (the longest 258.3 ms), every one while the main thread left the mixer unserved (331 long tasks, the longest 311 ms; page frames p50 183 ms); peak live samples 37.1 MB of the 48.0 MB cap; 0 console errors, 0 failed requests. The plan's criterion: **NOT MET here** |
| `world_check.mjs` (6.8 / 6.8; 357 s) | **OK** in its default form: the fixture Continued with one Enter (Play to the title's music 6.8 s, Enter to control 12.1 s), the fast travel to the King's Road waystone 7.3 s with no refusal; a 787.7 m walk in 80.7 s of game time across three region changes, 5 seams, 0 stuck; streaming work p50 0.8 / p99 9.3 / max 149.2 ms (23 of 146 work frames over 4 ms; one `scenery` step of 147.4 ms, then `props_load` 13.1, `nav_request` 7.6, `props_add` 6.2 ms; P45's run: max 24.7 ms), 9 loads, 3 unloads, 0 thrash, 210.3 m of margin; draw calls p50 42 / max 63 (as on P45's branch); page frames while walking p50 533.3 ms; 321.3 s of music across 3 borders with **606 holes over 50 ms** (the longest 1,170 ms), every one placed on the main thread; peak live samples 57.5 MB of the 67.9 MB cap; 0 console errors. The plan's criterion: **NOT MET here** |
| `stream_check.mjs --world --audio` on the `Web (test)` export (6.8 / 5.3; 163 s) | **OK** in its default form: a 397.5 m walk in 47.6 s of game time, Play to the walk 42.8 s; streaming work p50 0.8 / p99 5.1 / max 11.3 ms, 6 loads, 3 unloads, 0 thrash, 225.9 m of margin; draw calls p50 40 / max 60; page frames p50 283.3 ms; 115.9 s of music across 4 borders with **356 holes over 50 ms** (the longest 716.9 ms), every one placed on the main thread; peak live samples 57.1 MB of 67.9; 0 console errors (one page error at exit, not counted, as before). The plan's criterion: **NOT MET here** |
| `test_creator_check.mjs`, `test_audio_check.mjs` | 34 checks and 26 checks, 0 failures |

So the five checks pass their default forms on the candidate, `audio_check.mjs` on its first run this time. **One
reading changed with the merge: the world's first frame on Continue is over the stall rule on the Web in both
runs** (3.54x and 3.69x, where P45's branch read 2.45x and added no warm-up on that ground; plan M10 §3.5 asks for
the loading screen's warm-up when Continue stalls above 3x). The first frame itself is shorter than on P45's
branch (0.92-0.94 s against 1.35 s); the median frame it is compared with fell further (0.25-0.26 s against
0.55 s). It is recorded as a miss for the gate's Web lens, with the creator's first frame (3.1-3.3x), which P45
already lists.

**The same marks natively on the candidate** (Xvfb, llvmpipe at 2 threads, 640x360, the probe's tours of
`docs/systems/P45.md`): the creator's first frame 1.66x (234 ms against 141), the Valley after Begin 1.12x, the
title's warm-up frame 336x (by design). With `--continue` on the command line (no title, so no title warm-up)
and an **empty shader cache**: the world's first frame 2.97x (451 ms against 152) and the first "Change your
look..." **12.05x** (1,744 ms against 145); the same tour twice more, the cache filled: 1.84x and 1.79x, and
1.20x and 1.22x. P45's native figures (1.22x and 1.53x) were taken with a filled cache. A player reaches Continue
through the title, whose warm-up draws the giant first; a start with `--continue` on a fresh machine does not.

**Memory and the skin natively on the candidate** (P45's captures repeated with P46's model; Xvfb, llvmpipe at 2
threads, 640x360, `low`, the sandbox arena; the rendering server's monitors):

| What | P45's branch | The candidate | Budget |
| --- | --- | --- | --- |
| Mesh buffers: the model alone, every mesh shown | 3.33 MB | **5.87 MB** (25 meshes against 17; `giant.glb` 4,475,468 bytes against 2,568,348) | <= 3.5 MB (plan M10 §2.12, set for the floor's 17 meshes): a miss. **The M10 gate accepted it and set the row again at <= 6.0 MB for the target catalogue**: every style's mesh is resident whichever a look shows (25 meshes, 12 drawn at most); 5.87 MB reproduced exactly: **met**. After the gate's hair changes (LC-6: 340 fringe cards on four styles; `giant.glb` 4,561,876 bytes) **5.98 MB: met**, with 0.02 MB to spare. Loading a style's mesh on demand is M11's |
| Mesh buffers: the whole sandbox | 10.08 MB | 12.61 MB (+2.53) | - |
| Texture memory: without the skin / the 512 px tier / the 1024 px tier | 7.47 / 10.20 / 11.70 MB | 7.47 / 10.87 / **12.37 MB**: the giant adds 3.40 MB at the 512 px tier and **4.90 MB with the 1024 px maps** (six design layers, the second scar layer) | <= 9 MB: met |
| The skin's CPU a frame (`--ui-probe-bench`, the best of five batches of 200) | 0.074 / 0.078 ms at loads 11-12 | **0.070 / 0.062 ms** at the 512 / 1024 px tier, the machine quiet | <= 0.10: met |

The mesh buffers are the one budget of plan M10 §2.12 the target catalogue breaks: its figure (3.04 MB measured
for the floor's model) had no room for the eight meshes P46 added (five hair and beard styles and three garments) and its
denser hair cards, which are all in memory whichever of them a look shows. It is recorded as a miss for the gate.

### The M10 gate, lane web

The gate's Web and tools lane on the candidate (`wave-27` and this lane's commits), 18 November 2026. Container as
above; the machine was shared with the gate's two other fix lanes and their checks throughout (1-minute loads
5-11), so every time here is a busy machine's and every verdict is a ratio or a count.

**The world's first frame on Continue (gate finding LD-2).** The merge read 3.54x and 3.69x on the Web, the review
3.05x, the verifier 2.85x in a full run and 4.15x, 4.46x and 4.61x in three runs of the shrine part alone (the
rule: 3x the median frame). The cause was the camera, not a shader the title had not compiled: `CameraRig` follows
the giant in `_process`, which a paused tree does not run, so through the whole load it stood where the level's
scene has the giant - and a Continue's save sets him down at his shrine and grows him. Every frame behind
"Loading..." drew another part of the world; the first frame of play drew the giant at his saved size and
everything around him for the first time. (New Game's Valley, where the giant stands at the level's start, was
never over the rule.) `main.gd`'s loading gate now ends with `hold_until_drawn`: the camera is put on the giant
and the finished level drawn three times behind the loading screen, the tree paused (plan M10 §3.5 item 5).

| The world's first frame on Continue | Before | After |
| --- | --- | --- |
| Web: `creator_check.mjs --parts=shrine --size=640x360` (headless Chromium, SwiftShader), the merge's export and this lane's run in turn on the same busy machine (loads 6.3-9.6) | **4.10x** (1,473.9 ms against a median frame of 359.6 ms) and **4.34x** (1,441.3 against 332.0): a stall both times | 2.51x (1,637.6 against 652.7, in the machine's busiest minute: loads 8.4-9.0, the load's worst frame 10.7 s), 0.45x (230.0 against 513.1), 0.36x (86.7 against 242.3) and 0.45x (106.9 against 236.4): **no stall in four runs**; the frame that cost 1.4 s is now behind the loading screen (the load's worst frame 1,360-1,490 ms in the two quieter runs) |
| Native (Xvfb, llvmpipe at 2 threads, 640x360), the title's Continue with an **empty shader cache** (`--ui-probe=continue`, a fresh user folder) | 2.04x (333.9 ms against 163.4; of the first frame 288.0 ms were the rendering server's draw, against 140.8 ms of a median frame) | 1.19x (234.3 against 197.0), 1.08x (165.4 against 153.0), 1.07x (156.1 against 146.4) and 1.18x (186.9 against 158.4) in four runs; the first frame's draw 117.8-151.1 ms against 124.4-174.7 ms of a median frame |
| Native, three more frames behind the loading screen but the camera left where it stood | | 1.91x and 2.47x (the first frame's draw 261.4 and 339.3 ms): the frames alone do nothing |

The whole check on this lane's export (`creator_check.mjs --size=640x360`, loads 5.7-6.3, 107 s): **OK**, 3 budget
misses - the title's warm-up frame twice (85.7x and 80.9x, by design) and the creator's first frame after New
Game (3.46x: 518.7 ms against 149.8, P45's row, unchanged). The Valley's first frame after Begin 1.00x (178.2
against 178.0; the Valley loaded 8.6 s after Begin, one pointer-lock request inside the gesture, locked, the first
save `level.valley` with its look), **the world's first frame on Continue 0.36x** (74.8 against 206.7; the world
loaded 7.6 s after Continue), "Change your look..." 2.23x, the skin 0.11-0.13 ms, 0 console errors, 0 engine
warnings, 0 failed requests, the renderer's peak 1,001 MB.

The other marks of the four shrine runs did not move: the first "Change your look..." at the shrine 1.67x, 1.92x,
2.02x and 2.76x after (1.96x and 2.36x before), the skin's CPU 0.11-0.28 ms in the world and 0.11-0.16 ms with the
creator's preview open (<= 0.35), 0 console errors. The creator's first frame after New Game is not on this path
(`docs/plans/FOLLOWUPS.md`). The probe's stall lines now carry the first frames and their draw time (`first`,
`first_draw`, `median_draw_ms`), which is how the camera was found: the extra time was in the draw, and three more
drawn frames did not remove it.

**The page's memory under a starved browser (gate finding LD-1).** The review's two runs of `creator_check.mjs` on
the candidate at loads 8-22 never finished: after Begin the page's renderer process grew by 20-58 MB a second
(444 MB in the creator, 1.8 GB a minute after Begin, 6.6 GB five minutes after) until the kernel's OOM killer
took the browser with the machine at 0 MB available. The verifier's runs separate the cases:

| Run (headless Chromium, SwiftShader; the renderer's anonymous memory) | The candidate (`wave-27`) | 0.9.0-m9 |
| --- | --- | --- |
| A quiet machine (loads 2-7), `creator_check.mjs` | passes in 114 s, the renderer's peak 1,059 MB | - |
| 10 busy loops beside it (loads 10-15) | the Valley loaded 50 s after Begin; peak about 1.6 GB, settled about 1.5 GB | settles at 1.0-1.1 GB |
| 24 busy loops (loads 27-30) | loaded in about 43 s, settled about 1.26 GB; `creator_check.mjs --parts=new_game` OK in 173 s | settles at 1.0-1.1 GB |
| The whole browser on one CPU beside 4 busy loops (`taskset -c 3`) | **never left the creator in 110 s; 424 to 2,267 MB, about 18 MB a second, stopped by a 2.5 GB watchdog** | **the same: 419 to 2,427 MB in 125 s after New Game, about 16 MB a second, stopped at 2.5 GB** |

So the growth without bound is the single-threaded Web build's level load in a browser starved far enough, the
0.9.0-m9 build included; it is not the realistic giant's, and a load average alone does not bring it on. It is
the renderer process's anonymous memory only (the GPU process stays at about 240 MB, no shared memory, the JS heap
65 MB). What inside the page allocates it was not isolated (M11: `docs/plans/FOLLOWUPS.md`). What M10 does add
under the same moderate load is 0.2-0.5 GB after New Game. This lane met the same growth twice with the browser
at `nice -n 19` beside two other lanes' checks (loads 5.3-9.2): the page passed 3.3 GB before the world had loaded
and 3.6 GB a minute after it had - and both runs ended with the new guard's line instead of an OOM kill:
`creator_check: FAILED - the page's renderer holds 3304 MB of memory (over the guard's 3072 MB): the run was
stopped before the machine ran out of memory ...`. The same check at normal priority on the same busy machine then
ran through five times (the table above; the renderer's peak 988-1,680 MB).

The guard (`tools/web/memory_guard.mjs`): each of the five Chromium checks reads, once a second, the renderer
processes among its own child processes from `/proc` and stops when one holds more than 3,072 MB
(`GIANT_WEB_GUARD_MB`; 0 = off): a FAILED line naming the memory, its own browser killed, exit 1. Each report
carries `memory_guard: {limit_mb, renderer_peak_mb}`. `tools/web/test_memory_guard.mjs` (21 checks: the rules, the
five checks start it, a page that keeps 16 MB more every 50 ms stopped at its limit in 2 s with its process gone,
a calm page left alone) and three cases of `test_creator_check.mjs` (38 checks).

**The giant alone, re-measured (gate finding LD-6).** The probe's level tour read the frame's draw calls once
with the giant shown and once four frames after hiding him in a running level, where the scene's own count moves
by about 4 between the two: on the candidate it printed 15 calls for the Storm Herald's 11 meshes in one run and
11 in another, 5 and 9 for the Wanderer's 9. Both counts are now the median of five frames of the paused level.
Twice each (Xvfb, llvmpipe, 640x360, the Valley from New Game, `--ui-probe=level --skin`), every reading still
(no frame of either count differed) and the two runs equal:

| Look (`low` unless said) | Shown meshes and their surfaces | The frame with / without the giant | The giant: draw calls, primitives | Budget (§2.12) |
| --- | --- | --- | --- | --- |
| The Northern Chieftain (the fullest look) | 12, 12 | 111 / 99 | **12, 20,578** | <= 13 calls, <= 55,000 primitives: met |
| The Storm Herald | 11, 11 | 110 / 99 | 11, 15,006 | met |
| The Wanderer | 9, 9 | 108 / 99 | 9, 17,878 | met |
| The Northern Chieftain at `medium` (one run) | 12, 12 | 216 / 180 | 36, 61,734 (three passes: the sun's two shadow cascades) | the budget is `low`'s |

This replaces the row "The giant alone in the Valley" of P45's table above (12 calls and 20,678 primitives on
P45's branch, before P46's content).

**The tools' own fixes.** The rendered rig probe at 960x540 with one rasterizer thread (134-139 ms a frame), stage
6, the reinforced club: before, exit 0 with `heavy_windup` and `heavy_recovery` drawn, no `heavy_active`, 1 swing
sample (gate finding LC-8: the simulation ran on behind each slow draw); after (the tree paused for a draw), all
nine frames, 71 samples, 0 ticks passed in any of 10 draws. The M10 capture tour (LC-7) rendered at 640x360: 38
frames, no "Click the game to control the camera" in any, no beat refused, 0 errors; headless it runs in 13 s
(`tests/gate/test_capture_m10_tour.gd`).

**Test time added by this lane** (the runner's per-suite times on this busy machine): default
`test_giant_web_presets` +1 test (the suite 19 ms in all); slow `test_capture_m10` 0.2 s and
`test_loading_warm_up` 0.4 s, `test_skinned_rig_render` unchanged in work (three more asserts on its one probe
run); gate `test_capture_m10_tour` 13.4 s, `test_skinned_rig_stages` one more assert a stage.

**The lane's final check** (`tools/check.sh --build --slow --giant --require --strict-times` on its last code
commit, loads 1.2-3.1): passed - every scene rebuilt, the world's seams, the giant pipeline's tests and
`--verify --skip-bake` (13 files bit-exact or within the bake's tolerance: the two normal maps one texel off by
1/255, as at the merge), the estimated share 5.92 of 7.60 MiB; 295 suites, 52,573 checks, 0 failures, 0 warnings;
**default 64.9 s, slow 350.7 s** (one run each: neither tier was over its budget); the 120 s soak 0 errors. The
gate suites this lane touches, by name: `test_capture_m10_tour` 13 checks (12.9 s), `test_skinned_rig_stages` 46
(25.6 s), `test_giant_determinism` 52 (171.0 s: the seeded soak and the Valley bot print the same result with and
without the skin, as before the loading screen's warm-up, which does not run headless), 0 failures. The checks'
own tests: `test_memory_guard.mjs` 21, `test_creator_check.mjs` 38, `test_world_check.mjs` 29,
`test_stream_check.mjs` 23, `test_audio_check.mjs` 26 checks, 0 failures.

### The 0.10.0-m10 release (the M10 gate's final code)

The release build for `0.10.0-m10` (P47's ship step, plan M10 §3.7 and §4.3): the M10 gate's final code (`m10-gate`,
`348a7bf`) with the release's version (`c4e3804`: `config/version` 0.10.0-m10, the description, the launcher's
0.10.0-m10 notes). 18 November 2026, container as above (4 shared CPU cores, no GPU, a debug build; headless Chromium
with SwiftShader, llvmpipe under Xvfb): the numbers are indicative. The evidence (the build's log, the built files,
each check's console output and `--json` report, the exports' logs and frames) is in the ship step's `w28/web/`,
`w28/exports/` and `w28/shots/` folders.

**The budget from the version.** `env -u XDG_DATA_HOME tools/build_web.sh`, with no `--budget-mb`: the script reads
`-m10` and applies the 26 MB budget and the giant's 7.6 MB share (the owner's answer 1, plan M10 §0.6); P45 and the
gate measured the same pack with `--budget-mb=26` while the version read 0.9.0-m9. Built twice (the launcher's
download note changed between the two): the same bytes both times.

| Item | Result |
| --- | --- |
| `index.wasm` | 37,700,666 bytes; 12,528,700 as shipped (gzip, base64), as since M5 |
| `index.pck` | 25,841,308 bytes (17,689,852 gzipped); 23,586,472 as shipped (`PCK_SIZE preset="Web" raw=25841308 gzip=17689852 shipped=23586472 shipped_mb=22.49 budget_mb=26 parts=2`): **22.49 MB of the 26 MB budget** (the plan's target total <= 24.3: met), the raw pack 64 bytes and the shipped text 32 bytes more than the gate's candidate build (the version and the description). Against 0.9.0-m9's 17,500,048 shipped: +6,086,424 bytes (5.80 MB), the whole of M10 |
| Parts | **two of 11,793,236 bytes** (the host's cap: 15 MB a part) |
| `GIANT_SHARE` | `giant_bytes=8058899 shipped=5845364 shipped_mib=5.57 files=33 cap_mb=7.6`: **5.57 MB of the 7.6 MB share** (2.03 MB to spare) |
| Audio | 9.28 MB of the pck's 24.64 MB (38 %, 882 files; 55 % at 0.9.0-m9: the same audio in a larger pack) |
| Files; test content | 2,840 packed files; `pck_files.py --check-no-test`: none; every record validates without `data/test`; the pack lists `assets/giant/tex_hi/normal.png.import` and `orm.png.import` and no `assets/giant/manifest.json` |
| The page's download | 36,520,414 bytes, about 36.5 MB (the engine 12.5 MB, the pck 23.6 MB, `index.js` 0.3 MB, the two audio worklets and the poster); the launcher's meter counts the two packed files, 36,115,172 bytes (34.4 MiB), and its note now reads "About 36 MB" (30 MB at 0.9.0-m9) |
| Linux export (`builds/linux/Giantborn.x86_64`, 98,321,032 bytes; 90,036,432 at 0.9.0-m9) | The preset embeds its pack in the binary, so the listing is of the same preset's pack on its own (`godot --headless --export-pack "Linux" <file>.pck`, 27,245,160 bytes): `python3 tools/pck_files.py --sizes` lists 2,983 files, **`assets/giant/tex_hi/normal.png.import` and `assets/giant/tex_hi/orm.png.import` among them** (with the 512 px tier's four maps and the manifest: 34 giant files, `GIANT_SHARE giant_bytes=8093356 shipped=5855064 shipped_mib=5.58`). The pack inside the binary (cut from its end by the trailer's size field, 27,245,156 bytes) lists the same 2,983 paths. Given the binary itself, `pck_files.py` stops at the first `GDPC` bytes it finds, the engine's own ("unsupported pack format"): it reads packs, not binaries with one embedded |
| Linux export, the 120 s soak headless (`--headless --fixed-fps 60 -- --no-user-settings --autoplay=120`; loads 5.1 / 5.6, 13 s of wall time) | **0 errors, 0 warnings**; attacks 41, hits 33, kills 4, fence breaks 2, loot 2, debris 10 - 0.9.0-m9's counts |
| Linux export, an assisted bot run headless (`--mode=valley --new-game --scenario=valley --bot-village=intimidate --bot-skill=novice --bot-seed=1 --bot-assist --perf --autoplay=2400`; loads 5.6 / 8.9, 159 s of wall time) | **completed** in 452.4 s of simulated time (human estimate 691.2 s), 0 deaths, 0 breaches, 0 invariant failures, 0 duplicated rewards, 0 teleports, **0 errors, 0 warnings** (one stuck moment on the causeway, cleared by a side-step jump) - to the tenth of a second 0.9.0-m9's run on its export: the giant's new body changes no gameplay number; CPU per tick p50 2.21 / p95 3.75 / p99 5.56 ms |
| Linux export, once under Xvfb with `--skin` (`LP_NUM_THREADS=2 xvfb-run -a -s "-screen 0 1280x720x24" builds/linux/Giantborn.x86_64 --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --audio-driver Dummy -- --no-user-settings --scenario=capture_m10 --skin --capture-dir=<folder>`; loads 8.9 / 9.5, 607 s of wall time) | the M10 capture tour on the export (the Compatibility renderer, llvmpipe): complete, **38 frames saved** (idle to the death fall, stages 1-6, first person ahead and down), no beat refused, 77.6 s simulated, **0 errors, 0 warnings** by the game's count (the engine's one line at start: "Could not set V-Sync mode", Xvfb's driver); `docs/screenshots/m10/11_linux_export_club_heavy.jpg` is one of its frames |
| Windows export (`builds/windows/Giantborn.exe`, 131,904,632 bytes, and `Giantborn.console.exe`, 188,928 bytes) | Built, 0 errors in the export's log; not launched (no Windows here) |
| The release's default tier (`tools/check.sh` on this tree) | 225 suites, 42,894 checks, 0 failures, default 67.9 s (budget 75 s), the 120 s soak with 0 errors (2 fences broken, 2 loot awards, the debris pool at 10), `CHECK PASSED`, 1 min 46 s in all at loads 2.6 / 1.4 (the quiet machine, after the Chromium checks) |

**The five Chromium checks** on that build (`--build=builds/web`, each check's own defaults), twice. The first run
shared the machine with the release candidate's own Chromium checks (1-minute loads 7-14):
three checks failed there, each on timing. The second run began each check only once the 1-minute load was under
2.5 (the loads at each start and end are given; the browser raises them itself, since SwiftShader draws on the same
four cores): **all five pass their default form**. The strict forms (no hole at all; `--strict`) are the owner's on
a machine with a GPU (`docs/USABILITY_SCRIPT.md` §11): **NOT RUN**.

| Check | Quiet run (loads at start / end) | Busy run (loads at start / end) |
| --- | --- | --- |
| `creator_check.mjs` (960x540) | **OK** (2.25 / 5.04; 151 s), 2 budget misses, both the title's warm-up frame (71.8x and 60.7x: by design, behind "New Game" and "Continue" until they enable). Play to the title 9.4 s; New Game opens the creator (first frame 2.78x the median: 507.9 against 182.9 ms); Begin to the Valley 14.7 s, **the Valley's first frame 1.07x** (372.1 against 349.0 ms), one pointer-lock request inside the gesture, locked; the first save `level.valley` with its look. Continue the Aldmere fixture: the world in 10.5 s, **its first frame 1.34x** (510.0 against 380.4 ms); the shrine's "Appearance (new)" tab and "Change your look..." 1.61x. The skin's CPU 0.12-0.14 ms a frame (<= 0.35); the giant's texture tier `["hi"]` in the Valley and the world; 0 console errors, 0 engine warnings, 0 failed requests; the renderer's peak 968 MB (the guard: 3,072) | **OK** (13.3 / 7.4; 278 s), 3 budget misses: the title's warm-up twice (40.7x, 59.9x) and the Valley's first frame 3.93x (1,999.4 against 508.4 ms; Begin to the Valley 85.6 s on the starved browser); the world's first frame on Continue 0.41x; the skin 0.11-0.13 ms; tier `["hi"]`; 0 console errors; the renderer's peak 1,193 MB |
| `world_start_check.mjs` (1280x720) | **OK** (2.40 / 4.69; 113 s). Play starts the engine (7.9 s) with no game arguments, no save at the title; Enter, then Ctrl+Enter in the creator: the Valley's first save 20.8 s later (`"level": "level.valley"`, respawn `valley.shrine.hollow`, version 0.10.0-m10, a look). One press of "Start in the open world" only arms it (nothing of the engine fetched) and it disarms 6 s later; two presses start the engine (7.9 s) with `["--","--mode=world","--creator"]`, no save in the creator, and Ctrl+Enter's first save, 25.4 s later, holds `"level": "level.world"`, respawn `world.cp.kingsgate_shelf`, stage 3, level 6, a look; 0 console errors and 0 failed requests in both | **FAILED** (9.3 / 13.3; 222 s) - **timing under load**: both parts did what the quiet run did (first saves 58.4 s and 75.3 s later, the same contents), but the open-world part counted the game's own line "the world's starting ring was not ready after 8 s; continuing" as 2 console errors |
| `audio_check.mjs` (the Valley; 640x360) | **OK** in its default form (2.41 / 6.36; 95 s): Play to the title's music 7.9 s, New Game through the creator (one Begin) to the Hollow 17.3 s, sound 0.51 s after the Hollow's music begins; 60.3 s of `music.valley_calm` with **260 holes over 50 ms** (the longest 319.3 ms), every one while the main thread left the mixer unserved (284 long tasks, the longest 382 ms; page frames p50 200 ms); peak live samples 37.1 MB of the 48.0 MB cap; 0 console errors, 0 failed requests. The plan's criterion: **NOT MET here** | **FAILED** (7.4 / 12.0; 617 s) - **timing under load**: "timed out waiting for the Hollow's music". The title's music came 6.9 s after Play and the page then drew 3,999 frames at p50 16.7 ms: the game sat at its title. The check presses Enter once, 1.5 s after the title's music, and under load that fell before New Game enabled (the title's warm-up frame); its four Begin presses then had no creator to act on. A weakness of the check, not of the page (`world_start_check.mjs` gives the title 8 s before its Enter and presses again when nothing follows; it passed that step minutes earlier at the same loads), and a thin margin on a quiet machine too: the warm-up frame alone is 1.3-1.5 s in this browser |
| `stream_check.mjs --world --audio` (the world's default route; 1280x720) | **OK** in its default form (2.19 / 4.40; 188 s): 397.5 m in 47.6 s of game time (Play to the walk 55.6 s, through the creator) across 4 region borders, loads 6, unloads 3, 0 thrash, at most 16 chunks loaded, 225.1 m of margin; streaming work p50 0.7 / p99 5.6 / max 6.8 ms; **draw calls p50 40 / max 60** (38 / 58 at 0.9.0-m9); 127.7 s of music with **357 holes over 50 ms** (the longest 548.6 ms), every one placed on the main thread (357 long tasks, the longest 620 ms; page frames p50 333 / worst 617 ms); peak live samples 57.1 MB of the 67.9 MB cap; 0 console errors (one more at exit, not counted), 0 failed requests. The plan's criterion: **NOT MET here** | **OK** in its default form (12.0 / 11.4; 356 s): the same walk and counts; streaming work p50 0.8 / p99 12.1 / max 14.3 ms; draw calls p50 40 / max 60; 248.3 s of music with 355 holes (the longest 1,506.4 ms), every one placed on the main thread; page frames p50 667 / worst 1,583 ms; 57.1 MB; 0 console errors |
| `world_check.mjs` (1280x720) | **OK** in its default form (2.33 / 6.84; 423 s): the fixture (`v2_world_check_aldmere_shrine.json`, level.world at the Aldmere shrine, stage 5) Continued with one Enter (Play to the title's music 6.9 s; **Enter to control 11.3 s**), the fast travel to the King's Road waystone **9.7 s** from the request to control with no refusal - over the 8 s warning, which the game printed once (its own count: 0 errors, 1 warning; 13 s and 7.2 s with no warning on the quiet machine at 0.9.0-m9); a 787.7 m walk in 80.7 s of game time across three region changes, 5 seams, 0 stuck; streaming work p50 0.8 / p99 11.3 / max 14.0 ms (24 of 140 work frames over 4 ms; the heaviest steps `props_add` 14.0, `solids` 7.9 ms), 9 loads, 3 unloads, 0 thrash, at most 15 chunks loaded, 214.0 m of margin; **draw calls p50 42 / max 59** (40 / 61 at 0.9.0-m9); 380.3 s of music across 3 borders with **607 holes over 50 ms** (the longest 1,280 ms), every one placed on the main thread; peak live samples 57.5 MB of the 67.9 MB cap; 0 console errors, 0 failed requests. The plan's criterion: **NOT MET here** | **FAILED** in its default form (11.4 / 7.0, a second `world_check` beside it; 952 s) - **timing under load**: 50 of its 607 holes over 50 ms were not placed on the main thread (the first 3,439.5 ms at 92.7 s); Enter to control 46 s, the fast travel 18.1 s (the 8 s warning twice); streaming work max 102.4 ms (one `rows` step); the same walk, 0 console errors |

So on the release build every Chromium check passes its default form on the quiet machine: `creator_check.mjs`,
`world_start_check.mjs`, `audio_check.mjs`, `stream_check.mjs --world --audio` and `world_check.mjs`. Against the
gate's quiet run of the candidate (the same pack but for the version): the Valley's first frame after Begin 1.07x
(1.00x), the world's first frame on Continue 1.34x (0.36x; both far under the 3x rule), the skin's CPU 0.12-0.14 ms
(0.11-0.13).

**The release's screenshots** (`docs/screenshots/m10/`, 11 JPG of 61-103 KB at 1280x720; the release's code under
Xvfb, the Compatibility renderer on llvmpipe, `--skin`): the creator at New Game (two), the giant in the Valley and
in the world at the third-person camera with soldiers in view (the Kingsgate shelf at 26 ft, Fort Aldmere's gate
and its pikes at 36 ft), first person at stages 1 and 4 (a heavy swing and looking down), the stage 1-6 lineup, and
one frame of the Linux export's tour.

### The 0.10.0-m10 release, rebuilt after the owner's approval

18 November 2026, after the owner's "Approve" (no notes, so no game file changed after the final check): the Web
release built again in the main checkout for the play link and compared with the build the five Chromium checks
passed on (the section above; "the checked build"). The same container after a restart, nothing else running. The
evidence (the build logs, every check's console output and `--json` report, the two small scripts that read the
reports) is in the ship step's `w28/release/` folder; the published files are in `w28/web_release/`.

**The published build is the checked build, byte for byte.** `env -u XDG_DATA_HOME tools/build_web.sh` at the
release's commit, with the checked build's conversion of one scene in the export cache (below): `index.pck`
(25,841,308 bytes), its two parts (11,793,236 bytes each, 23,586,472 as shipped), `index.wasm` and its packed text,
`index.js`, the two audio worklets, `poster.jpg` and `play.html` are the same bytes as the checked build's, and the
build left `web/launcher.html` as committed (the same `BUILD` line). `PCK_SIZE preset="Web" raw=25841308
gzip=17689852 shipped=23586472 shipped_mb=22.49 budget_mb=26 parts=2`, `GIANT_SHARE giant_bytes=8058899
shipped=5845364 shipped_mib=5.57 files=33 cap_mb=7.6`, 2,840 packed files, no test content, every record valid
without `data/test`. So the five checks of the section above stand for the published files.

**Why the export cache matters: a Web export is not the same bytes in two checkouts.** The first rebuild here, with
the main checkout's own export cache, differed from the checked build in 23 bytes of `index.pck`: 8 bytes in one
packed file, the binary form of `scenes/player/giant_model.tscn` (its two nodes' ids), and 15 bytes of that file's
MD5 in the pack's directory. Every other of the 2,840 packed files, `index.wasm`, `index.js` and the worklets were
the same bytes. The scene files carry no node ids (the builders strip them, `tools/scene_kit.gd`), so the engine
gives each node a random id when it converts a text scene for export, and a checkout keeps its conversions in
`.godot/exported/` (not in git): the main checkout converted `giant_model.tscn` afresh in this build (it changed at
the gate, after this checkout's last export) and wrote ids 2040545137 and 1893704212, where the worktree of the
checked build had written 1171697090 and 35269261. Built twice in the main checkout: the same bytes both times.
With those 23 bytes the pack is one byte shorter gzipped (17,689,851; 23,586,468 as shipped, parts of 11,793,234).
The engine's source reads a node's id only when it packs a scene and to find a node of an inherited or instanced
scene that its name no longer finds (`scene/resources/packed_scene.cpp`, 4.6.3), and scripts cannot read one; no id
is used twice in either pack (3,329 ids in 107 scenes).

**The five checks on the first rebuild** (each started once the 1-minute load was under 2.5; the loads at each
start and end are given). Four pass their default form; `world_check.mjs` did not, in five runs of five:

| Check | Result on the first rebuild (loads at start / end) |
| --- | --- |
| `creator_check.mjs` (960x540) | **OK** (0.38 / 5.01; 154 s), 2 budget misses, both the title's warm-up frame (43.3x and 64.5x, by design). Play to the title 8.5 s; New Game opens the creator (first frame 2.73x the median: 517.9 against 190.0 ms); Begin to the Valley 14.3 s, the Valley's first frame 1.15x (423.7 against 370.0 ms), one pointer-lock request inside the gesture, locked; the first save `level.valley` with its look. Continue the Aldmere fixture: the world in 8.2 s, its first frame 0.19x (77.5 against 416.8 ms); the shrine's "Appearance (new)" tab and "Change your look..." 1.54x. The skin's CPU 0.12-0.14 ms a frame; the giant's texture tier `["hi"]`; 0 console errors, 0 engine warnings, 0 failed requests; the renderer's peak 965 MB |
| `world_start_check.mjs` (1280x720) | **OK** (2.29 / 4.71; 113 s). Play starts the engine (8.2 s) with no game arguments, no save at the title; Enter, then Ctrl+Enter in the creator: the Valley's first save 20.5 s later (`"level": "level.valley"`, respawn `valley.shrine.hollow`, version 0.10.0-m10, a look). One press of "Start in the open world" only arms it and it disarms 6 s later; two presses start the engine (7.9 s) with `["--","--mode=world","--creator"]`, no save in the creator, and Ctrl+Enter's first save, 26 s later, holds `"level": "level.world"`, respawn `world.cp.kingsgate_shelf`, stage 3, level 6, a look; 0 console errors and 0 failed requests in both |
| `audio_check.mjs` (the Valley; 640x360) | **OK** in its default form (2.41 / 5.89; 98 s): Play to the title's music 7.6 s, New Game through the creator (one Begin) to the Hollow 20.1 s, sound 0.36 s after the Hollow's music begins; 60.5 s of `music.valley_calm` with 225 holes over 50 ms (the longest 661.8 ms), every one while the main thread left the mixer unserved (258 long tasks, the longest 745 ms; page frames p50 216.7 ms); peak live samples 37.1 MB of the 48.0 MB cap; 0 console errors, 0 failed requests. The plan's criterion: **NOT MET here** |
| `stream_check.mjs --world --audio` (the world's default route; 1280x720) | **OK** in its default form (2.16 / 4.32; 196 s): 397.5 m in 47.6 s of game time (Play to the walk 56.8 s) across 4 region borders, loads 6, unloads 3, 0 thrash, at most 16 chunks loaded, 224.1 m of margin; streaming work p50 0.8 / p99 6.3 / max 7.3 ms; draw calls p50 40 / max 60; 134.7 s of music with 357 holes over 50 ms (the longest 519.5 ms), every one placed on the main thread (360 long tasks, the longest 606 ms; page frames p50 366.6 / worst 616.6 ms); peak live samples 57.1 MB of the 67.9 MB cap; 0 console errors (one more at exit, not counted), 0 failed requests. The plan's criterion: **NOT MET here** |
| `world_check.mjs` (1280x720) | **FAILED** in its default form in 5 runs of 5 (loads 2.22 / 6.94, then four started under 1.0: 0.85 / 6.84, 0.89 / 6.72, 0.84 / 6.75, 0.91 / 6.27; 424-489 s each), every time on the music's holes alone: "50 hole(s) over 50 ms not explained by the main thread" (the list holds 50; 79, 114, 339, 339 and 146 of 605-608 holes were not placed). Everything else as in the checked build's quiet run: the fixture Continued with one Enter (Enter to control 12.3-22.3 s), the fast travel to the King's Road waystone 9.7-11.2 s with no refusal (the 8 s warning in three of the five), the 787.7 m walk in 80.7 s of game time across three region changes, 5 seams, 0 stuck; streaming work p99 8.9-17.2 / max 11.8-24.6 ms, 0 thrash; draw calls p50 42 / max 59-63; 379-405 s of music with 605-608 holes over 50 ms; peak live samples 57.3-57.5 MB of the 67.9 MB cap; the renderer's peak 919-966 MB; 0 console errors, 0 failed requests |

**What failed in `world_check.mjs` is the recorder's clock, not a hole nobody explains.** The recorder maps the
audio clock onto the page's clock with one straight line between a reference taken when it arms and one when it
disarms (`placeHoles`, `tools/web/audio_recorder.mjs`) and places a hole on the main thread only when a driver read
the main thread handled ends it within 35 ms. In each failed run the audio context's clock fell behind the page's
clock in one step of 44, 31, 56, 68 and 84 ms (3 to 296 s into the walk): every hole on one side of the step then
lies up to that far from its read, and the rule lists it. With each hole moved by the median offset of the 21 holes
around it, the same rule places 605 of 608, 605 of 605, 604 of 606, 606 of 606 and 607 of 607 (the five left over
are the first holes of two recordings, at the step itself), 99 holes in 100 within 9 to 16 ms of the offset of
the holes around them. The checked build's busy run in the section above failed the same way (517 of 607 placed; 607 of 607 with the offset
taken out). The shorter recordings of `audio_check.mjs` (60 s) and `stream_check.mjs --audio` (135 s) stayed inside
the tolerance. The row is in `docs/plans/FOLLOWUPS.md`, "From the 0.10.0-m10 release".

**The same check on the checked build's bytes, in between** (the same machine, the same hour, each started under a
load of 1.0): **OK** in 4 runs of 5 - the checked build's folder three times (605 holes each, all placed; the
largest step 16, 14 and 11 ms), a fresh folder holding its pack once (606, all placed; 27 ms), and the main
checkout's build of the same bytes (the published bytes) once, **FAILED** by a small margin (36 of 605 holes not
placed: no step over 16 ms, but the offsets ran from -44.9 to 10.7 ms, 10 ms past the tolerance at one end; 605 of
605 with the offset taken out). The first rebuild's pack in a copy
of the checked build's folder: FAILED (a step of 194 ms). So 6 runs of 6 with the first rebuild's pack had a step of
31 ms or more and 5 runs of 5 with the checked build's pack had none over 27 ms. **Not explained**: the two packs
differ only in the two node ids and that file's MD5, which nothing reads while the game runs, and in the packed
text that follows from them (one byte shorter gzipped). On this machine today the audio clock also ran 229 to 273
parts in a million slow against the page's clock in every run of the checked build's pack (33 in its quiet run that
morning; more in the runs with a step), which is what left that one run outside the tolerance. Because of it the release
publishes the checked build's bytes and not the first rebuild's, and the reproducibility of the export is an M11
row (`docs/plans/FOLLOWUPS.md`, "From the 0.10.0-m10 release").

### M11 W29: the Web, tools and performance debts (P49)

P49 (`docs/systems/P49.md`; plan M11 §3.2) on its branch from the tag `m11-plan`, 18 November 2026: `0.10.0-m10`'s
code with the launcher's part-wise unpacking, the staged budget rule, the shadow proxy path, stable node ids in
every generated scene and the Web checks' fixes. Container as above (4 shared CPUs, no GPU, a debug build), **shared
all day with the other lane's bakes, renders and test runs** (a Cycles bake at 2 threads and a rendering Godot beside
almost every run: 1-minute loads of 3 to 12). Every heavy process of this package ran at `nice -n 19`, so its wall
times are a starved process's and indicative only; counts (draw calls, bytes, checks) are not affected. The model
has no `ShadowProxy` in this worktree (P48's lane): where a figure needs one it was taken with a **stand-in** (a
copy of the torso's mesh under the same skeleton, named `ShadowProxy`), and says so.

**The test tiers at the base** (`tools/check.sh --slow` on `m11-plan`, loads 2-6; the runner's per-suite times):
default **64.8 s** (224 suites, 42,788 checks), slow **352.4 s** (73 suites, 10,040 checks), 298 suites and 52,934
checks in all, 0 failures; the 120 s soak 7,201 ticks, 0 errors, attacks 41, hits 33, kills 4, fence breaks 2,
loot 2, debris 10. Where the default tier's time is: `test_anchors` (every script compiled) 11.40 s; ten more
suites over a second (`test_data_and_saves` 3.24, `test_growth` 2.09, `test_abilities_m2` 1.65, `test_archer` 1.53,
`test_wolf` 1.30, `test_weapons` 1.24, `test_boss_arena` 1.20, `test_grab_throw` 1.10,
`test_world_and_flow_integration` 1.08, `test_tutorial` 1.04: 15.5 s together); 42 suites of 0.3 to 1 s (22.9 s);
171 under 0.3 s (14.9 s). The heaviest single tests after the compile check: the first-person light chains at
stage 3 (0.91 s), the hold in first person (0.80 s), the reach at stages 2 and 3 (0.78 and 0.56 s), the wolves'
tokens (0.53 s), the audio effects' samples (0.62 s), the AI-name scan of the docs (0.54 s). The slow tier's
heaviest: `test_world_build` 35.7 s, `test_valley_walkthrough` 17.6, `test_appearance_render` 17.4,
`test_first_person_shoulders` 15.8, `test_m8_gate_tutorials` 15.3, `test_world_cavalry` 14.9, `test_world_seams`
14.1, `test_world_walk` 14.1, `test_stage_reach_bands` 11.3, `test_growth_route_456` 10.9, `test_siege_battery`
10.9, `test_formation_perf` 10.1.

**The headroom moves** (plan M11 §1.7 rules 2 and 3): 3.05 s of default-tier simulation to `tests/slow/` (the
first-person light chains 0.91 s, the two reach tests 1.34 s, `test_grab_first_person` 0.80 s) and
`test_world_cavalry` (14.9 s) from the slow tier to the gate tier. This package's own suites: default
`test_predeclared_m11` 0.008 s and `test_build_web_budget` +0.07 s (0.31 against 0.24); slow
`test_giant_shadow_proxy` 5.3 s, `test_build_web_parts` 2.3 s, `test_export_reproducible` 0.7 s,
`test_loading_warm_up` +0.1 s. **After** (`tools/check.sh --build --slow --giant --require --strict-times` on the package's head, loads 4-12 with the other lane's renders beside it): default **57.3 s**, slow **317.7 s**, 303 suites, 53,231 checks, 0 failures; the 120 s soak 7,201 ticks, 0 errors, attacks 41, hits 33, kills 4, fence breaks 2, loot 2, debris 10 (as at the base). The scene build is deterministic: `--build` regenerated every scene with no change in git. `test_world_cavalry` in the gate tier: 23 checks, 0 failures, 12.9 s.

**Probe 9: the launcher's unpacking at the last budget** (a 44.02 MiB packed stand-in in four parts, headless
Chromium, the renderer's resident memory read every 20 ms, three runs each; `docs/systems/P49.md`, "Probes"):

| Unpacker | Peak | Rise over the page at rest | To the whole 50.56 MB in hand |
| --- | --- | --- | --- |
| The joined text (0.10.0-m10) | 407-418 MB | 329-342 MB | 485-527 ms |
| A part at a time | 373-388 MB | 296-311 MB | 504-568 ms |
| **One stream, a network chunk at a time (shipped)** | **292-303 MB** | **214-225 MB** | **396-399 ms** |

About 100 MB of each rise is the unpacked pack and the buffer it is read into; the launcher's own share falls from
about 235 MB to about 120 MB at 44 MiB (at today's 22.5 MiB: about half of each).

**The exports** (`tools/build_web.sh`, then `--parts=4`, then `--preset="Web (test)"`; the version `0.10.0-m10`,
so the budget is 26 MB and the giant's share 7.6):

| | `Web` (the release) | `Web (test)` |
| --- | --- | --- |
| `index.pck` raw / gzipped / shipped | 25,843,836 / 17,693,914 / **23,591,888 (22.50 MiB of 26)** | 26,952,368 / 18,508,138 / 24,677,520 (23.53 MiB) |
| Parts (at most 15,000,000 bytes) | two of 11,795,944; with `--parts=4` four of 5,897,972 | two of 12,338,760 |
| `GIANT_SHARE` (cap 7.6) | 8,058,775 raw, **5,847,700 shipped (5.58 MiB)**, 33 files | 5,844,396 shipped (5.57 MiB) |
| `PEOPLE_SHARE` (no cap before m13) | 0 files, 0 bytes | 0 |
| Audio | 9.28 MB of the 24.65 MB pck (38 %) | 9.28 MB of 25.70 MB (36 %) |
| Files; test content | 2,840; none; the release's data validates without `data/test` | 122 test files packed |
| `index.wasm` | 37,700,666 (packed 12,528,700) | the same engine |

The pack is 5,416 bytes larger shipped than the 0.10.0-m10 release's (23,586,472): the 4,297 node ids in the
converted scenes and this package's scripts. The page's whole download is 36,564,774 bytes (the packed engine and
pack, `index.js`, the two worklets, the launcher and the poster; 36,520,414 at the release); the launcher's note
reads "About 36 MB to download." from the build's own counts.

**Two exports of one commit** (`PCK_SHA256`, the pack's checksum; plan M11 §3.2 item 5):

| Export | Checkout and import | `PCK_SHA256` |
| --- | --- | --- |
| Stable node ids in the scenes, the conversion cache emptied: twice in this worktree (its `.godot` copied from the main checkout at the wave's start) | one import | `ae8f4531...2a71d`, twice: **the same** (at 0.10.0-m10 a fresh conversion of one scene differed in its two node ids) |
| The same commit in a second checkout with its own fresh import | a second import | `f41e37b0...7d64`: **different, in one packed file** - `.godot/imported/giant.glb-<hash>.scn`, 128 bytes (28 node ids and the file's checksum): the glTF importer packs the scene it built and gives its nodes random ids at every import |
| With `tools/normalize_imports.gd` run by the build (the imported scene's ids made from the source file's and each node's path; the import's `.md5` record updated, so the editor imports nothing again): this worktree, three exports (the release, `--parts=4`, again) | one import | `582e4fb9...290605`, three times |
| The second checkout (the tool rewrote its 28 ids: `"rewritten":1,"nodes":28`; this worktree's run found nothing to do) | the second import | `582e4fb9...290605`: **the same bytes in two checkouts with separate imports** |

The imported scene rewritten by the tool was compared with the importer's own, node by node: 28 nodes, the same
classes and stored properties, the same vertex, skin and LOD data in every surface, the same skins and bones; only
the ids differ (and 124 bytes of its compressed size).

**Draw calls at `medium` with the shadow proxy** (Xvfb, the Compatibility renderer, llvmpipe at 2 threads, 640x360,
`--skin`; the commands of "Commands" above with `--graphics=medium`; p50 / p95 / p99 / max over the run):

| Run | 0.10.0-m10's shadow path (measured again here: the same counts as the M10 record) | With the proxy (the stand-in) | Plan M11 §2.12's row |
| --- | --- | --- | --- |
| The Valley walk (`--scenario=valley_walk --walk-teleport`; 2,182 frames; the sun's two cascades) | 228 / 323 / 365 / **395** | 213 / 307 / 349 / **379** | at most 330: **a miss by 49** |
| The stress arena (`--scenario=stress`, 45 s; 2,640 frames; four cascades whatever the preset) | 344 / 583 / 649 / **674** | 312 / 551 / 617 / **642** | at most 620: **a miss by 22** |

The proxy does what it was built for: the giant's shadow costs one draw a cascade instead of his nine shown meshes
(`test_giant_shadow_proxy`: 9 against 1 with one shadow map, 36 against 4 with four), which is exactly the 16 and
the 32 the two runs fell by at every percentile; with the fullest M10 look (12 meshes) it would be 22 and 44. The
row's 330 and 620 asked for 65 and 54: more than the giant's shadow holds in either run. What is left at `medium`
is not the giant: the static world's own shadow casters (up to 221 calls a view at `medium`) and every enemy's box
rig, which is five to seven meshes drawn again in each cascade (twelve combatants in four cascades in the arena) -
the people's one shadow draw a cascade (plan M11 §2.9; P60) is what cuts that. `low`, the Web's preset, is within
250 everywhere (with the proxy's path in: the stress arena at most 153, p50 75, p95 126; the Valley walk at most 152, p50 94, p95 139).

**The package's final export** (`tools/build_web.sh` on the head, with the preview's Web cap at 2): `PCK_SHA256
3b1ed89c...00d19e`; 23,591,860 bytes shipped (22.50 MiB of 26) in two parts of 11,795,930; `GIANT_SHARE` 5.58 MiB
of 7.6; `PEOPLE_SHARE` 0; `NORMALIZE_IMPORTS` found nothing to rewrite (this worktree's import already had its
stable ids). `Web (test)`: 24,677,536 shipped (23.53 MiB).

**The five Chromium checks on that export, default forms** (headless Chromium, SwiftShader; each started at a
1-minute load under 3, the other lane's renders resuming during them):

| Check | Result | Notes |
| --- | --- | --- |
| `creator_check.mjs` (960x540) | OK, 2 misses reported | the title's own warm-up frame 42.9x and 44.4x (by design, as in M10); the creator after New Game **2.74x** (504.3 ms against 184.4; 98 % of it the draw; its first three frames compiled 20 shaders and linked 10 programs), the shrine's creator after Continue 1.77x, the levels 1.11x and 0.32x; renderer peak 960 MB |
| `world_start_check.mjs` | OK | |
| `audio_check.mjs` | OK | one Enter at the title (ready 2.9 s after the page), 7 clock references, largest step -9.2 ms; criterion NOT MET on software WebGL as always (247 holes, every one placed on the main thread); renderer peak 914 MB |
| `world_check.mjs` | OK | 398 s of music, 41 clock references, largest step 17.8 ms, 0 holes across a step, 0 holes unplaced; criterion NOT MET (602 holes, all on the main thread); renderer peak 952 MB |
| `stream_check.mjs --world --audio` (`builds/web_test`) | OK | 132.9 s of music over 4 borders, 15 references, largest step 27.4 ms; criterion NOT MET (357 holes, all on the main thread); renderer peak 649 MB |

0 console errors and 0 failed requests in all five. The Web tools' own tests on a quiet machine:
`test_launcher_parts` 345 checks, `test_creator_check` 46, `test_audio_check` 39, `test_stream_check` 24,
`test_world_check` 56, `test_memory_guard` 21, 0 failures.

**The preview's pixel scale on the Web** (`creator_check.mjs --parts=new_game --size=1920x1080
--args=--preview-scale=N`, loads 2.7-3.0 at the start): the creator's first frame against its median frame -
1: 537.5 / 254.1 ms (2.12x); 1.5: 620.1 / 340.3 ms (1.82x); 2: 654.9 / 455.1 ms (1.44x). Every scale is within
the stall rule, so `GiantPreview.WEB_MAX_PIXEL_SCALE` is 2.0 (the desktop's); the steady creator frame on
software WebGL grows by 1.8 times from 1 to 2. Renderer peaks 942, 971 and 1,106 MB.

**The page under a starved browser (LD-1)** (`tools/web/memory_probe.mjs --pin-cpu=3 --busy=4`): the renderer
from 485 to 1,800 MB in 95 s (14 MB a second) while the page ran no animation frame after its first two seconds
and its WebAssembly (138 MB) and JS (12 MB) heaps stayed the same; the same with the engine's position reporters
unconnected; without an `AudioContext` the engine does not start. Not the game's (no game code runs while it
grows); the checks' 3 GB guard stays. `docs/systems/P49.md`, item 7.

**The `--continue` warm-up natively** (Xvfb, llvmpipe, `MESA_SHADER_CACHE_DISABLE=true`): the shrine's first
creator 15.6-16.3x on this branch against 16.8x at the base, and 19.8x after the title's own warm-up: the
loading screen's warm-up gives `--continue` what the title gives, and neither covers the creator's first frame
on llvmpipe with no driver cache (a follow-up for the creator's package).

### M11 W29: the merged measurements (P48 and P49)

The W29 merge (P49, then P48, on the tag `m11-plan`; 18 November 2026): P48's body pipeline II (the core
`giant.glb`, 21 parts loaded on demand, the 71-bone skeleton, the `ShadowProxy`, the free cape, 28 clips) with
P49's shadow proxy path, launcher, budget rule and stable ids. Container as above (4 shared CPUs, no GPU, a debug
build); the merge ran alone on the machine (1-minute loads under 2 at the start of most runs; given where higher).

**The check** (`tools/check.sh --slow --giant --web-tools --require --strict-times`, after the import, the full
build and the import; the build left the tree unchanged): **CHECK PASSED** - the giant pipeline's 27 tests,
`--verify --skip-bake` OK in 82 s (34 files, the normal maps' one texel `TOLERATED`), `GIANT_ESTIMATE` 6.43 MiB
of 7.6, the launcher's 345 checks and the clock's 18; **305 suites, 53,942 checks, 0 failures**; **default
64.3 s, slow 334.8 s** (plan §2.12: 72 and 400); the 120 s soak 7,201 ticks, 0 errors. The first run, straight
after the build, read default 81.7 s and slow 356.7 s and failed `test_export_reproducible` on its M10 floor
for `giant.glb`'s nodes (fixed at the merge: the file now holds the skeleton and five meshes). **The seeded soak
against `0.10.0-m10`**: the tag's 120 s soak in a fresh worktree and the merge's print the same
`AUTOPILOT_RESULT` in all 28 keys (41 attacks, 33 hits resolved, 4 enemy kills, 2 fence breaks, 7,201 ticks,
0 errors).

**The shadow proxy, P48's real one** (`test_giant_shadow_proxy`, rendered): the rig finds the model's own
`ShadowProxy` (one surface); the giant's default look (9 surfaces) casts 9 shadow draws without it and **1** with
it with one shadow map, 36 and **4** with four.

**Draw calls** (Xvfb, the Compatibility renderer, llvmpipe at 2 threads, `--skin`; the commands of P49's section
above; p50 / p95 / p99 / max):

| Run | `medium`, the merge (the real proxy) | `medium`, P49 (a stand-in proxy) | `low`, the merge | Plan M11 §2.12 |
| --- | --- | --- | --- | --- |
| The Valley walk (2,182 frames) | 213 / 307 / 349 / **379** | 213 / 307 / 349 / 379 | 94 / 139 / 143 / **152** | `medium` at most 330: **a miss by 49**; `low` at most 250: met |
| The stress arena (45 s, 2,640 frames) | 312 / 551 / 617 / **642** | 312 / 551 / 617 / 642 | 75 / 126 / 147 / **153** | `medium` at most 620: **a miss by 22**; `low` at most 250: met |

The real proxy gives exactly the stand-in's counts: both are one mesh in each cascade for the giant's nine shown
meshes. The rest at `medium` is the static world's casters and the enemies' box rigs (P60's row).

**The giant's mesh buffers** (`tests/support/giant_parts_probe.tscn`, the renderer's
`RENDERING_INFO_BUFFER_MEM_USED` under Xvfb; in brackets `GiantModel.mesh_bytes`' count): the body, the eyes
and the proxy **1.11 MB**; **the default look 2.14 MB** (1.80); **the fullest look 2.60 MB** (2.13; eight parts);
every part loaded 5.83 MB (M10 kept all resident: 5.98). Plan §2.12: at most 4.5 MB in play - **met**. A part's
first load: read and bound in 2.4 ms, drawn 24.5 ms after the call.

**The Web export** (`tools/build_web.sh`, the `Web` preset, version `0.10.0-m10`, budget 26):
`PCK_SIZE raw=26459248 gzip=18291825 shipped=24389100` (**23.26 MiB of 26**) in **two parts** of 12,194,550;
`GIANT_SHARE` 8,661,666 raw, **6,628,496 shipped (6.32 MiB of 7.6)**, 75 files; `PEOPLE_SHARE` 0 files;
`PCK_SHA256 05868ddb336767c60bedb315484e71a23977a1b0e19a36321410c262ac6f815f`; `NORMALIZE_IMPORTS` gave
stable ids to the 22 imported glTF scenes (`giant.glb` and the 21 parts, 92 nodes). `Web (test)`: 25,475,560
shipped (24.30 MiB), `PCK_SHA256 a1a849b1...316868a`. Against the 0.10.0-m10 release (22.49 MiB, the share 5.57): +0.77 MiB, of it the
giant's share +0.75 MiB (plan §2.12's arithmetic for these items: 0.35; the parts' own skeletons about 0.28 MiB).

**The five Chromium checks, default forms** (headless Chromium, SwiftShader; each started at a load under 3):

| Check | Result | Notes |
| --- | --- | --- |
| `creator_check.mjs` (960x540) | OK, 3 misses reported | the creator after New Game **3.78x** (560.8 ms against 148.6; 99 % the draw; 20 shaders compiled and 10 programs linked in its first three frames, as on P49's branch), 3.38x on a quiet re-run (load 1.3); the shrine's creator 1.93x and 1.69x; the title's own warm-up frames 22-64x (by design); renderer peak 994 and 937 MB |
| `world_start_check.mjs` | OK | renderer peak 960 MB |
| `audio_check.mjs` | OK | 8 clock references, largest step 9.8 ms; criterion NOT MET on software WebGL (245 holes, all on the main thread); peak 929 MB |
| `world_check.mjs` | OK | 392 s of music, 41 references, largest step 123.9 ms (7 holes placed across a step); criterion NOT MET (607 holes, all on the main thread); peak 1,091 MB |
| `stream_check.mjs --world --audio` (`Web (test)`) | OK on a quiet re-run | the first run (load 2.6 at the start, the machine busier during it) failed on one hole of 313.5 ms at 5.1 s not placed on the main thread; the quiet re-run (load 1.3): 123.9 s of music over 4 borders, 14 references, largest step 18.8 ms, 357 holes all on the main thread (criterion NOT MET); peak 680 MB |

0 console errors and 0 failed requests in every run. The creator's first frame after New Game is now over the
3x rule by its ratio: the frame itself is what it was on P49's branch (about 500 ms, the same 20 shaders), and the
creator's steady frame fell from about 184 to 146-149 ms with one shadow draw for the giant. The Web tools' own
tests: `test_launcher_parts` 345, `test_world_check` 56, `test_creator_check` 46, `test_audio_check` 39,
`test_stream_check` 24, `test_memory_guard` 21 checks, 0 failures.

### M11 W30: the giant's motion (P50)

P50 (`docs/systems/P50.md`; plan M11 §3.3) on its branch from the tag `wave-29`, 18 November 2026, beside P51.
Container as above (4 shared CPUs, no GPU, a debug build; loads 1-2 at most runs).

**The skin's CPU a frame with secondary motion** (plan §2.12: native at most 0.12 ms, Web 0.45): the rig's drive
(`SkinnedRig._drive_tree`), the tree's advance and the skeleton's modifier pass run by `Skeleton3D.advance(dt)` in
manual mode (so the springs and their limits are in it, which `--ui-probe-bench` leaves out), headless in a test
world, the best of five batches of 200, the giant idle:

| Look | A frame (two runs) | |
| --- | --- | --- |
| The crop, the short beard, the wanderer's clothes (no chain) | 0.105 / 0.105-0.113 ms | the tree's sources and the hand's turn onto the handle: about +0.035 ms over M10's 0.07 |
| The long braided hair, the braided beard, the wayfarer's cape (seven chains) | 0.107-0.109 / 0.107-0.116 ms | the springs and limits on seven chains: +0.002-0.004 ms |
| Budget | native at most 0.12 ms: **met**; the Web not measured (probe 4's +0.030 ms on M10's 0.127: about 0.17 of 0.45, inferred; FOLLOWUPS for P57) | |

**The seeded soak**: the 120 s soak `--no-skin` and `--skin --skin-stats --appearance=appearance_preset.wanderer`
print byte-identical `AUTOPILOT_RESULT` (41 attacks, 33 hits resolved, 4 enemy kills, 2 fence breaks, 7,201 ticks,
0 errors: wave-29's); SKIN_STATS 7 flinches, 7,203 secondary-motion frames, 9 teleports the springs reset on.

### M11 W30: the merged measurements (P50 and P51)

The W30 merge (P51, then P50, on the tag `wave-29`; 18-19 November 2026): P51's look pass II (shells, braided
tubes and loose strands, the graded skin with the subsurface lookup, the eyes, scars and cloth) with P50's motion
(the legs' new sources, flinches, the springs, the reach, first person). Container as above (4 shared CPUs, no
GPU, a debug build); loads given where above 2.

**The check** (`tools/check.sh --slow --gate --giant --web-tools --require --strict-times`; the gate tier because
W30 is Part A's last wave, plan §1.2): **CHECK PASSED** - the giant pipeline's 32 tests, `--verify --skip-bake`
OK (38 files bit-exact), `GIANT_ESTIMATE` 6.48 MiB of 7.6, the launcher's 345 checks and the clock's 18;
**343 suites, 57,520 checks, 0 failures**; **default 60.0 s, slow 361.0 s, gate 794.6 s** (plan §2.12: 72, 400
and 50 minutes); the 120 s soak 7,201 ticks, 0 errors. The first run (with `--build`, which left the tree
unchanged) read default 66.6 s, slow 377.8 s, gate 866.7 s. No suite changed tier: the slow tier is under 400 with
`test_hair_render` (22.5 s, over P51's 5 s cap; FOLLOWUPS) in it. **The seeded soak** prints the same
`AUTOPILOT_RESULT` as the W29 merge in all 28 keys (41 attacks, 33 hits resolved, 4 enemy kills, 2 fence breaks,
7,201 ticks, 0 errors).

**P51's deviations from plan §2.4, measured merged:**

| Item | Plan | As built | Cost |
| --- | --- | --- | --- |
| The skin's curvature | in `masks.png`'s spare alpha | its own map, `tex/curvature.png` 256 px (the alpha spoiled the masks' RGB under VRAM compression: the brows' tint drew blocks on the forehead) | 22 KB in the repository, about 25 KB shipped |
| Shell layers on the Web | twelve (probe 6) | `SHELL_LAYERS_WEB` 6 (the desktop 12); one draw call a style either way, stacked at load time, no shipped bytes for the layers, no shadow | the crop's stack about 0.13 MB of mesh on the Web, 0.26 on the desktop |

**The Web export** (`tools/build_web.sh`, `Web`, budget 26): `PCK_SIZE raw=26723540 gzip=18421930
shipped=24562576` (**23.42 MiB of 26**) in **two parts** of 12,281,288; `GIANT_SHARE` 8,868,521 raw,
**6,729,000 shipped (6.42 MiB of 7.6)**, 84 files; `PEOPLE_SHARE` 0 files;
`PCK_SHA256 bf14554bcd265f9d44270ba99fe576de0089d47ddc39d8a10d5b4e50afc1a893`. Against the W29 merge: +0.16 MiB,
of it the giant's share +0.10 (plan §2.12's Part A arithmetic for P51's items: about 0.8). `Web (test)`:
25,650,164 shipped (24.46 MiB), `PCK_SHA256 dfd13b5c...47c03890f`.

**The five Chromium checks, default forms** (each started at a 1-minute load under 3; no re-run was needed):

| Check | Result | Notes |
| --- | --- | --- |
| `creator_check.mjs` | OK, 3 misses reported | the creator after New Game **3.28x** (544.5 ms against 165.8; 20 shaders and 10 programs in its first three frames); the shrine's creator 1.74x; the title's warm-up frames 30-53x (by design); renderer peak 1,005 MB |
| `world_start_check.mjs` | OK | peak 939 MB |
| `audio_check.mjs` | OK | 7 references, largest step 5.3 ms; criterion NOT MET (274 holes, all on the main thread); peak 971 MB |
| `world_check.mjs` | OK | 39 references, largest step 27.3 ms; criterion NOT MET (605 holes, all on the main thread); peak 959 MB |
| `stream_check.mjs --world --audio` (`Web (test)`) | OK | 14 references, largest step 32.2 ms; criterion NOT MET (356 holes, all on the main thread); peak 683 MB |

0 console errors and 0 failed requests in every run.

**The skin's CPU a frame** (plan §2.12 with secondary motion: native at most 0.12 ms, Web at most 0.45).
`--ui-probe-bench` now also times the loop with the skeleton in manual mode, advanced and updated at once, so every
modifier runs - the brain's, the springs and `SecondaryMotion`'s limits - and `skeleton_updated`'s handlers (the
hair's sway) with them; before, it called the brain's modifier by hand and left the springs out. The same New Game
tour (the Wanderer: the hair and beard chains), natively under Xvfb at 960x540 and in `creator_check.mjs`:

| | 0.10.0-m10 (same loop, same machine) | W29 merge (Web) | The merge: the M10 loop | The merge: every modifier |
| --- | --- | --- | --- | --- |
| Native, two runs | 0.075 / 0.079 ms | - | 0.178 / 0.181 ms | **0.291 / 0.292 ms** - **missed** (0.12) |
| Web (`creator_check`), three readings | - | 0.11-0.15 ms | 0.25-0.29 ms | **0.39-0.42 ms** - met, with 0.03-0.06 to spare (0.45) |

Natively, by part (a test world, headless, best of five batches of 200; the Wanderer / the seven-chain look):
`_drive_tree` 0.034 / 0.032 ms, the tree's advance 0.069 / 0.068, the brain's modifier 0.048 / 0.047, the limits
0.007 / 0.020, the hair's sway (P46's, every pose update) 0.061 / 0.060, the skeleton's update with every modifier
0.142 / 0.162 (0.138 / 0.152 without the springs). P50's own reading (0.105-0.109 ms) timed a smaller loop; the
rise over 0.10 is the tree's larger chain of sources and the hand's turn onto the handle, not the springs
(0.004-0.010 ms). FOLLOWUPS.

**Draw calls** (Xvfb, llvmpipe at 2 threads, `--skin`, 640x360; p50 / p95 / p99 / max): the Valley walk `medium`
213 / 307 / 349 / **379**, `low` 94 / 139 / 143 / **152**; the stress arena `medium` 312 / 551 / 617 / **642**,
`low` 75 / 126 / 147 / **153** - the W29 merge's counts exactly (the default look's meshes are unchanged; a shell
style is one draw call and casts no shadow). `low` at most 250: met; `medium` 330 and 620: missed by 49 and 22
(P60's row).

**The giant's mesh buffers** (`giant_parts_probe`, the renderer's measure; counted in brackets): the body, eyes and
proxy **1.11 MB**; the default look **2.15 MB** (1.81); the fullest look **2.60 MB** (2.13; eight parts); every
part 5.28 MB (W29: 5.83). Plan §2.12: at most 4.5 MB in play - **met**. A part's first load (the braided hair):
1.9 ms read and bound, 23.6 ms to its first frame.

### M11 Gate A: the merged measurements (the look and motion lanes)

The Gate A merge (the look lane - the skin in the world's light, first person's shadow, the braies' rim - then the
motion lane - the skin's CPU, the arms' rate limit, the eyes' look - on the tag `wave-30`; 19 November 2026).
Container as above (4 shared CPUs, **no GPU**: every frame and figure is the software renderer's, Mesa llvmpipe or
SwiftShader; a debug build).

**The check** (`tools/check.sh --build --slow --gate --giant --web-tools --require --strict-times`): **CHECK
PASSED** - the build left the tree unchanged, the giant pipeline's tests and `--verify --skip-bake` OK, the launcher's
345 checks and the clock's 18; **344 suites, 57,578 checks, 0 failures**; default 73.5 s, **slow 375.3 s**, gate
885.2 s. The default figure ran beside a file search the merge had left running (its rise was spread over unrelated
suites: the Valley's ambience +3.3 s, the sound banks +1.4); the default tier again on a quiet machine (load 1.42,
`--require --strict-times`): **62.8 s** (W30 merge 60.0), 227 suites, 0 failures. No suite changed tier (plan §1.7:
72 / 400 s; `test_skin_world_render` adds 4.3 s to the slow tier). **The seeded soak** prints the W30 merge's
`AUTOPILOT_RESULT` in all 28 keys (41 attacks, 33 hits resolved, 4 enemy kills, 2 fence breaks, 7,201 ticks, 0 errors),
both runs.

**The Web export** (`tools/build_web.sh`, `Web`, budget 26): `PCK_SIZE raw=26735908 gzip=18432680
shipped=24576908` (**23.44 MiB of 26**) in two parts; `GIANT_SHARE` 8,868,607 raw, **6,724,464 shipped (6.41 MiB of
7.6)**, 84 files; `PEOPLE_SHARE` 0; `PCK_SHA256 c1fcce1126c47924f063b05224854915902bfdfd3b4ce6585eea7f060d9d2222`.
`Web (test)`: 25,661,860 shipped (24.47 MiB), `PCK_SHA256 550abc66...6b9890f8115`.

**The five Chromium checks** (each started at a 1-minute load under 3; no re-run): `creator_check` OK, 3 misses
reported (the creator after New Game **3.3x**, 506.8 ms against 153.8; the shrine's creator 2.21x; the title's warm-up
frames 64-75x by design; renderer peak 1,062 MB); `world_start_check` OK (peak 1,042 MB); `audio_check` OK, criterion
NOT MET (264 holes, all on the main thread; largest clock step 11.2 ms); `world_check` OK, criterion NOT MET (604
holes; 32 references, largest step 23.5 ms; peak 1,160 MB); `stream_check --world --audio` (`Web (test)`) OK,
criterion NOT MET (340 holes; peak 690 MB). 0 console errors and 0 failed requests in every run.

**Plan §2.12, measured on the merged code:**

| Budget | Measured | |
| --- | --- | --- |
| The giant's CPU a frame with secondary motion, native (0.12 ms) | `--ui-probe-bench` `skin_springs_ms`, the New Game tour, the Wanderer's two chains, Xvfb 960x540, four runs at loads 1.29-1.44: **0.136-0.143 ms** (the M10 loop `skin_ms` 0.106-0.110, one run 0.206); W30 merge 0.291 | **missed**; within the motion lane's proposed 0.15 |
| The same on the Web (0.45 ms) | `creator_check`: **0.230 / 0.248 ms** after the level (M10 loop 0.186 / 0.161), 0.171 with the shrine's two giants; W30 merge 0.39-0.42 | met |
| Draw calls at `low` (250) | the Valley walk p50 / p95 / p99 / max 94 / 139 / 143 / **152**; the stress arena 75 / 126 / 147 / **153** | met |
| Draw calls at `medium` (Valley 330, stress 620) | the Valley 213 / 307 / 349 / **379**; the stress arena 312 / 551 / 617 / **642** - the W30 merge's counts exactly (third person: the shadow proxy's layer change adds a shadow draw in first person only) | missed by 49 and 22 (unchanged) |
| The giant's mesh buffers in play (4.5 MB) | `giant_parts_probe`: the body, eyes and proxy 1.11 MB; the default look 2.15 (1.81 counted); the fullest 2.60 (2.13); every part 5.28 | met |
| The creator's first frame (3x the median) | 3.3x after New Game (W30 3.28x); the shrine's creator 2.21x (W30 1.74x) | missed (unchanged) |

**Open decision (the gate's):** the native skin CPU misses §2.12's 0.12 ms by 0.016-0.023 ms in these runs (it was
0.291 at the W30 merge). The motion lane proposes **0.15 ms natively** as the budget (the measured floor with every
feature on and this container's run-to-run spread), the Web's 0.45 unchanged; the plan's figure is not edited here.
The alternative is to keep 0.12 and give P57 the brain's modifier (0.046-0.051 ms of the frame; FOLLOWUPS).

### The 0.11.0-m11 release (Part A's final code)

The release build for `0.11.0-m11` (P52's ship step, plan M11 §3.5 and §4.3): Gate A2's final code (`m11-gate-a2`,
`d0db605`) with the release's version (`117b713`: `config/version` 0.11.0-m11, the description, the launcher's notes)
and the owner's native budget (`d37228c`: plan §2.12's row and a comment). 19 November 2026, container as above (4
shared CPUs, no GPU, a debug build; headless Chromium with SwiftShader, llvmpipe under Xvfb), shared with P53's lane:
the numbers are indicative. The evidence (the builds' logs, the built files, each check's console output and
`--json` report, the exports' logs and frames) is in the ship step's scratch folders.

**The budget from the version.** `env -u XDG_DATA_HOME nice -n 19 tools/build_web.sh --out=<folder>`, no
`--budget-mb`: the script reads `-m11` and applies the 26 MiB budget and the giant's 7.6 MiB share (plan §2.12).
Built five times (a trial before the launcher's BUILD line was set, two builds, and two more after the launcher's
static download note was corrected from 38 to 37 MB): **the same `PCK_SHA256` every time**; each pair equal in every
file, the pairs differing only in `play.html` (the launcher is not in the pack). The Chromium checks ran on the first
pair, the published files are the second.

| Item | Result |
| --- | --- |
| `index.wasm` | 37,700,666 bytes; 12,528,700 as shipped (gzip, base64), as since M5 |
| `index.pck` | 26,739,748 bytes (18,434,864 gzipped); 24,579,820 as shipped (`PCK_SIZE preset="Web" raw=26739748 gzip=18434864 shipped=24579820 shipped_mb=23.44 budget_mb=26 parts=2`): **23.44 MiB of the 26 MiB budget** (plan §2.12: about 24.0 planned). Against `0.10.0-m10`'s 23,586,472 shipped: +993,348 bytes (0.95 MiB), the whole of Part A; against Gate A2's candidate +20 bytes (the version and the description) |
| `PCK_SHA256` | `0f61a02bdec5fb840854e2f46cd49337f601cfe491b87cb13ad881e10e65a21e`, on all five builds |
| Parts | **two of 12,289,910 bytes** (`PCK_PARTS parts=2 part_bytes=12289910`; the host's cap: 15,000,000) |
| `GIANT_SHARE` | `giant_bytes=8872395 shipped=6726120 shipped_mib=6.41 files=84 cap_mb=7.6`: **6.41 MiB of the 7.6 MiB share** (1.19 to spare; 5.57 at `0.10.0-m10`); `PEOPLE_SHARE` 0 files |
| Audio | 9.28 MiB of the pck's 25.24 MiB (37 %, 882 files) |
| Files; test content | 2,895 packed files; `pck_files.py --check-no-test`: none; every record validates without `data/test`; `NORMALIZE_IMPORTS` 22 imported scenes, none rewritten (their ids already stable) |
| The page's download | 37,513,762 bytes, about 37.5 MB (the engine 12.5 MB, the pck 24.6 MB, `index.js` 0.3 MB, the two audio worklets and the poster; 36.5 MB at `0.10.0-m10`; plan §2.12: at most 40.2); the launcher's note reads "About 37 MB" (the engine and the pck as shipped, which its script rounds) and its BUILD line is this build's |
| Linux export (`Giantborn.x86_64`, 99,243,280 bytes; 98,321,032 at `0.10.0-m10`) | `godot --headless --export-release "Linux"`, 0 errors in the export's log |
| Linux export, the 120 s soak headless (`--headless --fixed-fps 60 -- --no-user-settings --autoplay=120`; load 1.5 at its start, 15 s of wall time) | **0 errors, 0 warnings**; `AUTOPILOT_RESULT` identical in all 28 keys to Gate A2's check (41 attacks, 33 hits resolved, 4 enemy kills, 2 fence breaks, 2 loot awards, the debris pool at 10, 7,201 frames) |
| Linux export, an assisted bot run headless (`--mode=valley --new-game --scenario=valley --bot-village=intimidate --bot-skill=novice --bot-seed=1 --bot-assist --perf --autoplay=2400`; loads 1.7 to 2.9, 199 s of wall time) | **completed** in 452.4 s of simulated time (human estimate 691.2 s), 0 deaths, 0 breaches, 0 invariant failures, 0 duplicated rewards, 0 teleports, **0 errors, 0 warnings**, one stuck moment on the causeway cleared by a side-step jump - to the tenth of a second the run of `0.9.0-m9` and `0.10.0-m10` on their exports; CPU per tick p50 2.84 / p95 4.94 / p99 6.53 ms (8 ms: met) |
| Linux export, once under Xvfb with `--skin` (`LP_NUM_THREADS=2 xvfb-run -a -s "-screen 0 1280x720x24" Giantborn.x86_64 --rendering-driver opengl3 --fixed-fps 30 --resolution 1280x720 --audio-driver Dummy -- --no-user-settings --scenario=capture_m11 --part=a --skin --capture-dir=<folder>`; loads 2.9 to 2.8, 575 s of wall time) | the M11 capture tour on the export: **complete, 163 frames** (43 beats, every one; no note), 83.9 s simulated, **0 errors, 0 warnings** by the game's count (the engine's one line at start: "Could not set V-Sync mode", Xvfb's driver); its measures: the four flinch sides, the legs' sources as P50 lists them, the grip (the handle 0.0000 x k from the fist, its axis 29.9 degrees off at most, the wrist 45.3), seven spring chains over 2,354 frames at most 0.036 degrees past a limit, the reach (the clavicle 0.08 x k, the lean 0.75 degrees, the pelvis 0.041 m). `docs/screenshots/m11/` holds ten of its frames |
| Windows export (`Giantborn.exe`, 132,826,880 bytes, and `Giantborn.console.exe`, 188,928 bytes) | Built, 0 errors in the export's log; not launched (no Windows here) |
| The release's final check | **CHECK PASSED** - `nice -n 19 tools/check.sh --build --slow --gate --giant-full --audio --require --strict-times` on `b36fc37`, 15:14-15:48 UTC (loads 1.9 / 1.0): scenes rebuilt with no diff, 64 chunks and 112 seams ok, `AUDIO VERIFY OK` (441 files), `GIANT VERIFY OK` (38 files, every bake pass, 236 s; the two normal maps one texel within the jitter), **344 suites, 57,657 checks, 0 failures, default 71.1 s, slow 420.6 s, gate 978.7 s** (the slow tier over plan §1.7's 400 s, within the script's 8 minutes), the soak's `AUTOPILOT_RESULT` byte-identical to Gate A2's. The first run (`9cbbf96`) failed `test_web_presets` on the page's download note (38 MB written, 37 from the script; fixed) at 68.3 / 416.7 / 1,028.8 s |

**The five Chromium checks** on that build (`--build=<the first of the two builds>`, each check's own defaults and
`--json`), each started once the 1-minute load was under 3 (the loads at each start and end are given; P53's lane
shared the machine, and the browser raises the load itself). The strict forms (no hole at all; `--strict`) are the
owner's on a machine with a GPU: **NOT RUN**.

| Check | Result (loads at start / end; wall time) |
| --- | --- |
| `creator_check.mjs` (960x540) | **OK** (2.76 / 5.30; 127 s), 3 budget misses reported: the title's warm-up frame twice (48.1x and 27.1x: by design, behind "Preparing...") and **the creator's first frame after New Game, 3.59 times the median** (611.6 against 170.6 ms; 98 % of it the renderer's draw; 20 shaders and 10 programs in its first three frames; Gate A read 3.3x). The Valley's first frame after Begin 1.21x; Continue the Aldmere fixture: the world's first frame 0.46x; the shrine's creator 2.18x. One pointer-lock request inside Begin's gesture, locked. **The skin's CPU** (`--ui-probe-bench`): after the Valley 0.160 ms a frame, **0.2365 ms with secondary motion** (chains beard, hair); after the world 0.194 / **0.279**; with the shrine's two giants 0.163 / **0.2005** (plan §2.12, the Web: 0.35 and 0.45: met). The giant's texture tier `["hi"]`; 0 console errors, 0 engine warnings, 0 failed requests; the renderer's peak 1,136 MB (the guard: 3,072; §2.12: 1.4 GB) |
| `world_start_check.mjs` (1280x720) | **OK** (2.55 / 4.93; 111 s). Play starts the engine (8.6 s) with no game arguments, no save at the title; Enter, then Ctrl+Enter in the creator: the Valley's first save 18.4 s later (`level.valley`, respawn `valley.shrine.hollow`, version `0.11.0-m11`, a look). One press of "Start in the open world" only arms it and disarms 6 s later; two presses start the engine (7.9 s) with `["--","--mode=world","--creator"]`, no save in the creator, Ctrl+Enter's first save 23 s later holds `level.world`, `world.cp.kingsgate_shelf`, stage 3, level 6, a look; 0 console errors and 0 failed requests in both; the renderer's peak 1,089 MB |
| `audio_check.mjs` (the Valley; 640x360) | **OK** in its default form (2.99 / 5.80; 94 s): the Hollow plays `music.valley_calm`, sound 0.18 s after it; 60.3 s of music with **242 holes over 50 ms** (the longest 339.6 ms), every one while the main thread left the mixer unserved (272 long tasks, the longest 412 ms; page frames p50 216.6 ms); 8 clock references, the largest step 50.2 ms; peak live samples 37.1 MB of the 48.0 MB cap; 0 console errors, 0 failed requests; the renderer's peak 1,064 MB. The plan's criterion: **NOT MET here** |
| `world_check.mjs` (1280x720) | **FAILED** in its default form, twice - **one hole of about 600 not placed on the main thread each time**, under the other lane's load. First run (2.74 / 7.69; 490 s): the fixture Continued with one Enter (Play to the title's music 7.4 s; Enter to control 15.7 s), the fast travel to the King's Road waystone 9.8 s with no refusal (the game's own "starting ring was not ready after 8 s" warning once; its count 0 errors, 1 warning), the 787.7 m walk in 80.7 s of game time across 3 region changes, 5 seams, 0 stuck; streaming work p50 0.9 / p99 20.5 / max 81.6 ms (a `nav_request` step), 9 loads, 3 unloads, 0 thrash, at most 15 loaded, 207.8 m of margin; **draw calls p50 42 / max 63**; 442.6 s of music with 607 holes over 50 ms, 606 placed on the main thread and **one not** (1,068.1 ms at 382.2 s; the clock's largest step 18.3 ms over 46 references); 0 console errors, 0 failed requests; the renderer's peak 1,042 MB. The re-run (2.68 / 8.43, the 5-minute load 4.73 at its start; 511 s): Enter to control 11.7 s, the fast travel 7.0 s with no warning (0 errors, 0 warnings by the game's count), the same walk and counts, streaming max 24.7 ms, draw calls p50 42 / max 63, 609 holes with **one not placed** (798.2 ms at 249.0 s; the largest clock step 27.4 ms), page frames up to 8.5 s, the renderer's peak 1,584 MB. Gate A's merge passed the same check on the same pack but for the version (604 holes, all placed; loads 2.72 at its start). The plan's criterion: **NOT MET here**. A third run on a quiet machine was not possible while P53's lane ran (FOLLOWUPS, "From the 0.11.0-m11 release (P52)") |
| `stream_check.mjs --world --audio` (the world's default route, on the release build; 1280x720) | **OK** in its default form (2.59 / 5.98; 218 s): 397.5 m in 47.6 s of game time (Play to the walk 64.2 s, through the creator) across 4 region borders, loads 6, unloads 3, 0 thrash, at most 16 chunks loaded, 224.5 m of margin; streaming work p50 0.9 / p99 11.4 / max 15.9 ms; **draw calls p50 40 / max 60**; 148 s of music with **357 holes over 50 ms** (the longest 635.6 ms), every one placed on the main thread (358 long tasks, the longest 785 ms; page frames p50 400 / worst 800 ms); 16 clock references, the largest step 12.4 ms; peak live samples 57.1 MB of the 67.9 MB cap; 0 console errors (one more at exit, not counted), 0 failed requests; the renderer's peak 651 MB. The plan's criterion: **NOT MET here** |

So on the release build four Chromium checks pass their default form and `world_check.mjs` failed its default form
twice on a single hole each time, with every functional part of it (the Continue, the fast travel, the walk, the
streaming, the draw calls, the memory, the console) as Gate A recorded. Against Gate A's merge (the same pack but for
the version): the creator's first frame 3.59x (3.3x), the Valley's first frame 1.21x, Continue 0.46x, the shrine's
creator 2.18x (2.21x); the skin with secondary motion 0.2005-0.279 ms (0.230-0.248).

**After the release package: `world_check.mjs` run again with the other lane finished.** Seven more runs, each started
with the machine otherwise idle (the check itself raises the load to 5-7), alternating the release build with Gate
A's merge as a control:

| Build | Runs | Default form |
| --- | --- | --- |
| The release build (0.11.0-m11) | 3 | FAILED once (one hole, 510.8 ms at 265.5 s), then OK twice (603 and 608 holes, every one placed on the main thread) |
| Gate A's merge (before the second fix round) | 3 | OK twice (606 holes each), then FAILED once (one hole, 557.3 ms at 182.5 s) |

So over the day the release build failed 3 runs of 5 and Gate A's merge 1 of 3, each failure on a single hole of about
600 at a different time, and both builds pass and fail. This reads as the recorder's placing on a machine whose frames
run to a second, not as a change the second fix round made; it is not proven, and the row in `FOLLOWUPS.md` stays open.

### M11 W33: Web and performance for the wardrobe (P57)

Taken on P57's head after the look lane's merge (the W33look assets: garments pushed by what is worn under them,
parts without their own skeleton). Method: `tools/build_web.sh --version=0.12.0-m12` (under the shared heavy-work
lock); `tools/web/creator_check.mjs` on that build (960x540, SwiftShader); `wardrobe_render_probe.tscn --budget`
under Xvfb at 1920x1080 (the Wanderer and the fullest look of the data: the Huscarl's mail, ten garments, an iron
torc, an iron arm ring, a drinking horn; the camera three-quarter from the front); `--ui-probe=level
--ui-probe-bench --mode=valley --new-game --appearance=<preset> --graphics=low` under Xvfb at 1280x720 (the Valley).
Before the merge the same rows read within a few per cent (`docs/systems/P57.md`).

| Row (plan §2.12) | Budget | Measured | Status |
| --- | --- | --- | --- |
| `PCK_SIZE` | 32 MB at -m12 | 31,385,032 bytes shipped, 29.93 MB, 3 parts of 10,461,678 | met |
| `GIANT_SHARE` | 13.6 MiB | 13,405,180 bytes shipped, 12.78 MiB, 184 files | met |
| The creator's first frame on the Web | 3x the median | 0.20x (0 shaders compiled; 0.17-0.23x before the merge; the base build 2.47x here) | met |
| A grid's first frame on the Web (`grid`) | 3x | the outfits 2.72x, the armour 0.85x (names: no picture on the Web) | met |
| A part's first show in the creator on the Web (`pick`) | 3x | 0.86x and 0.90x (a part's load 1-11 ms) | met |
| The thumbnails on the Web | 3x | before the rule: a grid's first frame 9.7-197x, a picture's read-back 0.7-3.9 s | not met: the Web shows names (plan §2.7's rule) |
| The shrine's creator, the levels on the Web | 3x | 1.24x; the Valley 0.89x, the world 0.39x | met |
| The giant's draw calls at `low`, a typical preset | 14 | the Wanderer 9 (the Valley), 6 in the probe's main pass | met |
| The giant's draw calls, the fullest look | 24 | the Huscarl 20 (the Valley); 16 in the probe's main pass | met |
| Draw calls in the Valley's view at `low` | 250 | 112 (the Wanderer), 119 (the Huscarl) | met |
| The giant's primitives at 4 m, the fullest look | 70,000 | 34,600 (1920x1080, LODs) | met |
| The giant's primitives beyond 120 m | 4,000 | the Wanderer 10,952 at 121 and 130 m (the long hair 5,942: its cards keep every triangle at every LOD; the limbs 1,894; the full beard 1,848); the fullest look 15,616 | **not met** (M10's gate: 3,920) |
| The crop's shell stack | (measured) | the whole giant with the crop 27,180 / 19,070 / 7,370 primitives at 30 / 60 / 120 m | recorded |
| Texture memory, the giant | 9 MB | 4.85 MB at the web tier; 6.95 MB with the hi tier's maps added | met |
| Mesh buffers in play | 4.5 MB | the Wanderer 1.90 MB, the fullest look 2.66 MB (recent parts 0.76 MB apart) | met |
| The skin's CPU natively with secondary motion | 0.15 ms | the Wanderer 0.160-0.174 ms (2 chains), the Huscarl 0.176-0.183 ms (7 chains: the cloak's three) at loads 1.3-5 | **not met** (Gate A 0.136-0.144 at 0.3-2.2; P57 did not change the rig's code) |
| The skin's CPU on the Web | 0.45 ms | 0.245-0.268 ms with the springs; 0.171-0.214 without | met |
| The Web page's peak renderer memory | 1.4 GB | 1,156 MB | met |
| A whole look applied (`test_giant_preview`) | 1 ms | 0.34 ms (the look lane's head 1.10, P57 before the merge 0.32) | met |

### The 0.12.0-m12 release (Part B's final code)

The release build for `0.12.0-m12` (P58's ship step, plan M11 §3.11 and §4.3): the W33frame merge (`2a91c8b`, the code
the owner approved at checkpoint B) with the release's version (`2350dd1`: `config/version` 0.12.0-m12, the
description, the launcher's notes) and the BUILD line (`286e9aa`). 21 November 2026, container as above (4 shared
CPUs, no GPU; headless Chromium with SwiftShader, llvmpipe under Xvfb), no other lane's heavy work beside it but
P58's own runs: the numbers are indicative. The evidence (the builds' logs, the built files, each check's console
output and `--json` report, the exports' logs) is in the ship step's scratch folders.

**The budget from the version.** `env -u XDG_DATA_HOME nice -n 19 tools/build_web.sh --out=<folder>
--version=0.12.0-m12`: the script reads `-m12` and applies the 32 MiB budget and the giant's 13.6 MiB share (plan
§2.12). Built four times (once before the launcher's BUILD line was set, twice after, and once on the final check's
commit `8bf2241`): **the same `PCK_SHA256` every time**; the last three equal in every file, the first differing from
them only in `play.html` (the launcher is not in the pack). The Chromium checks ran on the second build; the files to
publish are the fourth.

| Item | Result |
| --- | --- |
| `index.wasm` | 37,700,666 bytes; 12,528,700 as shipped (gzip, base64), as since M5 |
| `index.pck` | 33,126,020 bytes (23,811,762 gzipped); 31,749,016 as shipped (`PCK_SIZE preset="Web" raw=33126020 gzip=23811762 shipped=31749016 shipped_mb=30.28 budget_mb=32 parts=3`): **30.28 MiB of the 32 MiB budget**. Against `0.11.0-m11`'s 24,579,820 shipped: +7,169,196 bytes (6.84 MiB), the whole of Part B; against P57's measurement in W33 (31,385,032) +363,984 bytes, the later look lanes and the body |
| `PCK_SHA256` | `565ef0f10db1956fe9973b6a79e3951ce4673a82b493cdc800a0559d67278dc5`, on all four builds |
| Parts | **three**: 10,583,006, 10,583,006 and 10,583,004 bytes (`PCK_PARTS parts=3`; the host's cap: 15,000,000) |
| `GIANT_SHARE` | `giant_bytes=15120468 shipped=13768208 shipped_mib=13.13 files=184 cap_mb=13.6`: **13.13 MiB of the 13.6 MiB share** (0.47 to spare; 6.41 at `0.11.0-m11`); `PEOPLE_SHARE` 0 files |
| Audio | 9.28 MiB of the pck's 31.59 MiB (29 %, 882 files) |
| Files; test content | 3,012 packed files; `pck_files.py --check-no-test`: none; every record validates without `data/test` |
| The page's download | 44,682,958 bytes, about 44.7 MB (the engine 12.5 MB, the pck 31.7 MB, `index.js` 0.3 MB, the two audio worklets and the poster; 37.5 MB at `0.11.0-m11`); the launcher's note reads "About 44 MB" (the engine and the pck as shipped, which its script rounds) and its BUILD line is this build's |
| Linux export (`Giantborn.x86_64`, 105,875,936 bytes; 99,243,280 at `0.11.0-m11`) | `godot --headless --export-release "Linux"`, 0 errors in the export's log |
| Linux export, the 120 s soak headless (`--headless --fixed-fps 60 -- --no-user-settings --autoplay=120`; 15 s of wall time) | **0 errors, 0 warnings**; `AUTOPILOT_RESULT` identical in all 28 keys to `0.11.0-m11`'s (41 attacks, 33 hits resolved, 4 enemy kills, 2 fence breaks, 2 loot awards, the debris pool at 10, 7,201 frames) |
| Windows export (`Giantborn.exe`, 139,459,536 bytes, and `Giantborn.console.exe`, 188,928 bytes) | Built, 0 errors in the export's log; not launched (no Windows here) |
| The capture tour's part B from source under Xvfb (`--scenario=capture_m11 --part=b --skin`, 1280x720, `LP_NUM_THREADS=3`) | complete, 68 frames (24 beats), 0 errors and 0 warnings by the game's count (the engine's ALSA line at start: no sound device); 3 min 17 s of wall time |
| The release's final check | **CHECK PASSED** - `nice -n 19 tools/check.sh --build --slow --gate --giant-full --web-tools --audio --require` on `8bf2241`, 00:59-01:35 UTC (loads 0.3 / 1.3): scenes rebuilt with no diff, 64 chunks and 112 seams ok, `AUDIO VERIFY OK` (441 files), the giant's 40 tool tests, `GIANT VERIFY OK` (88 files bit-exact, every bake pass, 243 s), the Web tools' tests, **361 suites, 78,409 checks, 0 failures, default 66.3 s, slow 408.1 s, gate 1,142.4 s**, no skip note, the soak's `AUTOPILOT_RESULT` identical to the export's in all 28 keys. The first run (`01ffea1`) failed `test_predeclared_m11` (build_web.sh's last default budget 26, not -m12's 32; fixed in `2e4a77b`, every version's budget unchanged) at 65.5 / 404.8 / 1,156.2 s |

**The five Chromium checks** on that build (`--build=<the second build>`, each check's own defaults and `--json`),
run one after another; the 1-minute load at each start and end is given (the browser raises the load itself). The
strict forms are the owner's on a machine with a GPU: **NOT RUN**.

| Check | Result (loads at start / end; wall time) |
| --- | --- |
| `creator_check.mjs` (960x540) | **OK** (0.84 / 4.91; 208 s), 2 budget misses reported, both the title's warm-up frame (72.65x and 98.57x: by design, behind "Preparing..."). **The creator's first frame after New Game 0.24x the median** (37.4 against 155.4 ms; 0 shaders compiled, 0 programs linked in its first three frames; `0.11.0-m11` read 3.59x); the outfits' grid's first frame 2.71x, the armour's 0.66x (names on the Web); the first outfit put on 0.96x, the first armour 1.02x; the Valley's first frame after Begin 1.54x; Continue the Aldmere fixture: the world's first frame 0.43x; the shrine's creator 0.93x (2.18x at `0.11.0-m11`). One pointer-lock request inside Begin's gesture, locked. **The skin's CPU** (`--ui-probe-bench`): after the Valley 0.189 ms a frame, **0.2485 ms with secondary motion** (chains beard, hair); after the world 0.2415 / **0.276**; with the shrine's two giants 0.1545 / **0.200** (plan §2.12, the Web: 0.35 and 0.45: met). The texture tier `["hi"]`; 0 console errors, 0 engine warnings, 0 failed requests; the renderer's peak 1,202 MB (§2.12: 1.4 GB) |
| `world_start_check.mjs` (1280x720) | **OK** (4.91 / 5.18; 116 s). Play starts the engine (8.3 s) with no game arguments, no save at the title; Enter, then Ctrl+Enter in the creator: the Valley's first save 16.5 s later (`level.valley`, respawn `valley.shrine.hollow`, `build_version` `0.12.0-m12`, a look). One press of "Start in the open world" only arms it and disarms 6 s later; two presses start the engine (7.3 s) with `["--","--mode=world","--creator"]`, no save in the creator, Ctrl+Enter's first save 21.7 s later holds `level.world`, `world.cp.kingsgate_shelf`, stage 3, level 6, a look; 0 console errors and 0 failed requests in both; the renderer's peak 1,147 MB |
| `audio_check.mjs` (the Valley; 640x360) | **OK** in its default form (5.18 / 6.69; 92 s): the Hollow plays `music.valley_calm` from three pck parts, sound 0.34 s after it; 60.3 s of music with **264 holes over 50 ms** (the longest 261.2 ms), every one while the main thread left the mixer unserved (359 long tasks, the longest 295 ms; page frames p50 166.7 ms); 7 clock references, the largest step 7.5 ms; peak live samples 37.1 MB of the 48.0 MB cap; 0 console errors, 0 failed requests; the renderer's peak 1,105 MB. The plan's criterion: **NOT MET here** |
| `world_check.mjs` (1280x720) | **OK** in its default form (6.69 / 7.23; 336 s): the Aldmere fixture Continued with one Enter (Play to the title's music 6.3 s; Enter to control 11.8 s), the fast travel to the King's Road waystone 6.1 s with no refusal, the 787.7 m walk in 80.7 s of game time across 3 region changes, 5 seams, 0 stuck; streaming work p50 0.9 / p99 6.0 / max 7.4 ms, 9 loads, 3 unloads, 0 thrash, at most 15 loaded, 211.9 m of margin; **draw calls p50 42 / max 63**; 299.1 s of music with **603 holes over 50 ms, every one placed on the main thread** (the longest 920.1 ms; the clock's largest step 37.2 ms over 31 references); peak live samples 57.5 MB of 67.9; 0 console errors, 0 engine warnings, the game's count 0 errors and 0 warnings, 0 failed requests (one page error at exit, not counted, as before); the renderer's peak 1,020 MB. The plan's criterion: **NOT MET here** |
| `stream_check.mjs --world --audio` (the world's default route, on the release build; 1280x720) | **OK** in its default form (7.23 / 4.58; 159 s): 397.5 m in 47.6 s of game time (Play to the walk 50.5 s, through the creator) across 4 region borders, loads 6, unloads 3, 0 thrash, at most 16 chunks loaded, 225.4 m of margin; streaming work p50 0.9 / p99 6.6 / max 9.3 ms; **draw calls p50 40 / max 60**; 104.3 s of music with **354 holes over 50 ms** (the longest 641.5 ms), every one placed on the main thread; 12 clock references, the largest step 12.6 ms; peak live samples 57.1 MB of the 67.9 MB cap; 0 console errors (one more at exit, not counted), 0 failed requests; the renderer's peak 718 MB. The plan's criterion: **NOT MET here** |

So on the release build all five Chromium checks pass their default form, with every functional part (the starts
through the creator, the grids, the Continue, the fast travel, the walks, the streaming, the draw calls, memory and
the console) as P57 and `0.11.0-m11` recorded, the creator's first frame within the stall rule since P57, and the
plan's audio criterion not met on software WebGL as in every record.

## Reference PC results (owner: NOT RUN)

| Run | Machine (CPU, GPU, driver) | Frame ms p50 / p95 / p99 | GPU ms p50 / p95 | CPU render ms p95 | Sim CPU per tick p95 / p99 | Draw calls max | Exit code |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Stress, low, V-Sync on | | | | | | | |
| Stress, low, `--disable-vsync` | | | | | | | |
| Valley walk, low, V-Sync on | | | | | | | |
| Valley walk, low, `--disable-vsync` | | | | | | | |

## Findings and recommendations

1. **Sim CPU per tick is within its budget** in the container: p95 4.88 ms in the stress route
   (twelve engaged combatants, debris at its cap) and 3.37 ms on the Valley walk, against 8 ms, in a
   debug build. Real-PC numbers: NOT RUN.
2. **Draw calls (P27: the HUD batched; P22: the actors are merged and fade to boxes by distance).**
   See "Draw calls after P27": the HUD costs about 10 draw calls a view instead of about 120, and the
   Valley walk at `low` is at p50 93, p95 143, max 154 - under the budget everywhere. Before it, "Draw
   calls after P22": a rig costs about 6 draw calls, and beyond its record's distance one; the Valley
   walk at `low` was at p50 201, p95 251, max 268 (Thornwick's square with thirteen people). Before P22 (P17b):
   the props are merged and faded with the scenery and `low` has no sun shadows, so a
   static view costs at most 93 draw calls at `low` and 221 at `medium`; the walk was at p50 256,
   max 656 at `low`, views with about five or more full-rig enemies over 250 (about 33 each).
   P14's original finding follows. **Draw calls were 2-4 times over the 250 budget** in the Valley
   (p50 493, max 1,084 at `low`) and the stress arena (p50 860). Draw calls do not depend on the
   GPU, so this holds on the reference PC.
   What makes them: the props (each prop scene is several meshes: posts, rails, leaves, stones,
   frames) and the sun's shadows, which roughly double every view; the scenery trees (MultiMeshes)
   and the district geometry are small. Twelve full enemy rigs add about 250. Recommendations, in
   order of effect, for the owners of the presets (P17b, P18) and the builders (P08's props, P15's
   dressing):
   - turn the sun's shadows off in the `low` preset: `render.low.shadow_distance_m: 0` in the level
     records (supported since P14; it changes the look, so it is the tuning owner's call) - **done
     in P17b**;
   - build each prop's visuals as one mesh per material and stage (merge the boxes of fences, gates,
     carts and houses) or as MultiMeshes for repeated props - **done in P17b** (one mesh per group);
   - switch `cast_shadow` off on small props and decor, and give small props a visibility range -
     P17b gave every prop the scenery's range instead (its shadows go with the `low` preset).
3. **Encounter spawn hitch.** An encounter activation instances its members in one tick: 13-25 ms per
   activation in the container, and the first spawn of an enemy kind also loads its scene during play
   (loading alone: wolf 124, soldier 104, archer 135, mage 105, ogre 97, Ogre King 152 ms); the walk's
   forced activation of five encounters at once took 387 ms. Recommendation (the director's owner):
   load the level's enemy scenes with the level (behind the "Loading..." frame) and spread a spawn
   over a few ticks.
4. **AI LOD.** Tier 2 is where the savings are (above). Tier 1 costs about what tier 0 costs for
   idle members, which still move and collide every tick; it pays off only for pursuing members
   (fewer sight rays and re-paths), and engaged members always run tier 0. So the web override that
   starts tier 1 at 30 m changes little; a nearer tier 2 on the web (for example from 70 m) would
   save more, but needs a `web_overrides` field the `level` schema does not have yet. The tuning pass
   changed no constant: near 40 m, mid 90 m, a 30-tick check, a budget of 12 (CPU per tick stays well
   inside its budget with all twelve engaged).
5. **Debris** reaches its cap of 40 in bursts (a dense corner breaking) and averages 8 pieces; with
   twelve combatants the stress route stays at 4.88 ms p95.
6. **Measuring.** `Performance.TIME_PHYSICS_PROCESS` and `TIME_PROCESS` are per-second maxima in
   Godot 4.6, not per-frame values (see PerfProbe); compare runs by `cpu_tick_ms`.
7. **The world (P39, M9; "The M9 performance captures (P39)").** On the container the world stays inside its CPU
   budget on the tour through every region (p95 5.8 ms headless) and in the campaign everywhere but Fort Aldmere's
   two big fights: the war camp's sabotage (p95 10.8-11.3 ms in the mixed runs) and the Iron Regiment's battle (9.3
   ms) - the places with the most formations, crews and engines at once. Recommendations for whoever measures the
   merged code next: run the confirmation matrix's Aldmere fights with the probe's sections (they come with the bot
   run) on a quiet machine before deciding anything, and on a real PC (NOT RUN). The streaming work frame is
   the text props parts' parse (12.5-17.7 ms headless on the tour, 19-33 ms frames in the campaign runs): measure
   it on an export, whose binary scenes parse in about a tenth of the time, before splitting the parts further.

## Web build checklist (P18: Chromium with software WebGL; real browsers NOT RUN)

The play link is the single-threaded web export (`tools/build_web.sh`, `web_nothreads_release`).
P18 served `builds/web/` locally and drove `play.html` with Playwright's Chromium 153 using
SwiftShader (software WebGL) on the container's shared CPU: headless for the boot, New Game, the
save and Continue, headed under Xvfb for the mouse capture. Frame times and load times there say
nothing about a real GPU; they are listed only to show the build works.

| Check | P18 in the container | Real browser |
| --- | --- | --- |
| The page fits without a sideways scroll | Met at 1280 px (scroll width = client width) | NOT RUN |
| Play downloads, unpacks and starts the engine | Met: the engine started 5.7 s after Play (4.6 s after a reload); about 14 MB to download. Now (the 0.8.0-m8 release, its patch): about 29.9 MB to download (the engine 12.5 MB, the pck 17.3 MB in two parts); the engine started 6.0 s after Play | NOT RUN |
| The title screen, then New Game into the Valley | Met: the title shows build 0.5.0-m5; New Game reaches the Hollow, its first checkpoint stored after 14.2 s | NOT RUN |
| The Valley loads in at most 6 s behind the "Loading..." frame (plan §5.4) | Not judged (software rendering; 14.2 s includes the storage sync) | NOT RUN |
| The save survives a page reload (IndexedDB) | Met: `/userfs/godot/app_userdata/Giantborn- Age of Titans/saves/valley_1.json` is in IndexedDB before and after the reload; the title then offers Continue ("Saved game: level 1, stage 1 ...") and Continue loads the Valley at the Hollow Shrine | NOT RUN |
| The title's button that starts a mode takes the mouse (pointer lock inside the click) | Met (headed): no lock on the title or after a click on Settings; locked after the New Game click and in the Valley; Esc releases it | NOT RUN |
| The build runs the `low` preset whatever the saved setting says | Met: the Valley renders without sun shadows (the `low` preset); `test_graphics_quality` covers the web forcing `low` over a `medium` setting (the Settings row's lock is tested under `--graphics`) | NOT RUN |
| AI tier 1 starts at 30 m (`level.valley` `web_overrides.ai_tier1_m`) | Covered by `test_graphics_quality` (forced web) | NOT RUN |
| The packed `.pck` is at most 4 MB (plan §5.4; since decision 8 the milestone's budget, 23 MB from M8, in parts of at most 15 MB) | Met: 1.26 MB gzipped, 1.68 MB as shipped. Now (the 0.8.0-m8 release, its patch): 12.40 MB gzipped, 16.53 MB as shipped in two parts of 8,665,746 bytes, of 23 MB | - |
| No errors in the browser console | Met headless (0 through boot, New Game, walking, reload and Continue); headed: one "404 (File not found)" with no failed request of the page itself (most likely the browser's own favicon request) | NOT RUN |
| Walk the Cradle -> forest trail -> Grove and the village square with the browser's frame meter (Chrome DevTools > Rendering > Frame rendering stats): frame time and hitches, especially when an encounter first appears | NOT RUN (software WebGL here: about 2 frames a second) | NOT RUN |
| A gamepad inside the page (browsers expose a pad after its first button press) | NOT RUN | NOT RUN |
| Record the browser, the machine and the numbers in this file | Above | Owner |
| **M6: the web audio check's criterion** - no silent run over 50 ms in 60 s of the Hollow's music (`node tools/web/audio_check.mjs --strict`; P23) | **Not met here** (software WebGL: every run has 166-213 holes over 50 ms, the longest 241-618 ms, each placed on the main thread drawing a frame while the no-threads build's mixer waits; the default form passes those, under load it fails as well, and of the gate's last two runs on its final release one failed it on a single 78 ms hole placed 1.7 ms past the tolerance); the report now prints the criterion's verdict and a failed run keeps its trace (`tools/web/test_audio_check.mjs`); since W23 the default form also passes a hole the recording's end cut short with no driver read inside it (`holes_cut_at_disarm`, reported apart) | **NOT RUN** (a machine with a GPU: the owner, before M6 is declared passed) |
| **M7: the world's music across a region border** - no silent run over 50 ms in 60 s of the world's music across a region border, on the release build (`node tools/web/stream_check.mjs --world --audio --strict`; the M7 gate) | **Not met here** (software WebGL: the gate's route had 98.5 s of music across three borders and 301 holes over 50 ms, the longest 281.5 ms, every one placed on the main thread drawing a frame while the no-threads build's mixer waited; the default form passes those; "The world's music on the web (the M7 gate)"); the recorder's verdicts are tested on a stub launcher (`tools/web/test_stream_check.mjs`); since W23 the default form also passes a hole the recording's end cut short with no driver read inside it (`holes_cut_at_disarm`, reported apart) | **NOT RUN** (a machine with a GPU: the owner, before M7 is declared passed) |
| **M9: the world as a returning player meets it** - a world save Continued from the title, a fast travel, 60 s of walking across region borders; the frames, streaming hitches, music holes over 50 ms, peak live samples and console errors (`node tools/web/world_check.mjs --strict`; W23, lane P39f) | **Not met here** (software WebGL, the machine shared: the Continue and the travel load and the walk finishes - 787.7 m, 3 region changes, 211 m of margin, 0 thrash, 57.3 of 67.9 MB of samples, 0 console errors - but the page's frames run 1.7 s at p50 and the music has 608 holes over 50 ms, the longest 4,377 ms, every one placed on the main thread; the default form passes those, one of them cut short at the recording's end (`holes_cut_at_disarm`: an allowance W23 added to all three checks' default forms); under load the default form fails too - the verifier's run at a load average of 8-9 FAILED on 50 holes the placement missed; both loads end on the starting ring's 8 s warning; `docs/systems/P39f.md`, "Part web") | **NOT RUN** (the owner: `docs/USABILITY_SCRIPT.md` §11; that strict run is the one that counts) |

## The people's assets (P59)

Measured on 21 November 2026 on `pkg/P59` (4 shared CPUs, no GPU). `tools/build_web.sh --version=0.13.0-m13` (the
release preset, judged as 0.13: the 44 MiB budget, the giant's 13.6 and the people's 12.0 MiB shares) on the branch
with the people's six roles:

    PCK_SIZE preset="Web" raw=38774316 gzip=28633289 shipped=38177720 shipped_mb=36.41 budget_mb=44 parts=3
    GIANT_SHARE giant_bytes=15120468 shipped=13764608 shipped_mib=13.13 files=184 cap_mb=13.6
    PEOPLE_SHARE people_bytes=5641743 shipped=6409624 shipped_mib=6.11 files=53 cap_mb=12.0

| File (imported) | Raw | Shipped (gzip -9, base64) |
| --- | --- | --- |
| `soldier.glb` (4 variants, 5 crowd poses, the far mesh) | 751,525 | 992,668 |
| `villager.glb` (5 variants, ...) | 855,969 | 1,129,214 |
| a role's albedo (512 px, S3TC with mipmaps) | 174,828 | about 131,000 |
| a role's normal map (256 px, RGTC) | 87,460 | about 67,500 |
| a role's ORM map (256 px, lossless: the band decodes exactly) | about 56,800 | about 75,000 |
| `people_clips.glb` (12 clips, 23 bones) | 53,770 | about 71,500 |
| `gear.glb` | 19,778 | about 26,300 |

Mesh data barely compresses: a role's scene ships at 1.32 times its imported size, about 43 bytes a glTF vertex
(LODs, shadow meshes and skeletons included) - `build_people.py --budget`'s `RATE_VERTEX_B`. A variant (about 2,400
glTF vertices for about 4,000 triangles) costs about 274 KB with its share of the role's poses and far mesh, against
probe 10's 282 KB; an atlas set about 273 KB against its 240 KiB (the ORM map lossless: 75 KB, 26 KB as VRAM).
The estimate reads 6.31 MiB. The people's manifest ships (about 25 KB): the Web preset does not exclude it yet.

## The people's first look pass (P59b)

Measured on 21 November 2026 on `pkg/P59b` (4 shared CPUs, no GPU, beside P63). The same build with eight roles and
27 variants (P59b's notables and riders added) and the horse:

    PCK_SIZE preset="Web" raw=41330468 gzip=30658826 shipped=40878436 shipped_mb=38.98 budget_mb=44 parts=3
    GIANT_SHARE giant_bytes=15271115 shipped=13947300 shipped_mib=13.30 files=190 cap_mb=13.6
    PEOPLE_SHARE people_bytes=8198508 shipped=8910408 shipped_mib=8.50 files=84 cap_mb=12.0

Ten more variants cost about 1.8 MiB: the atlas's seams are now the high mesh's own, so a variant has 2,700-3,400
glTF vertices for 3,700-4,500 triangles (P59: 4,000-4,800), and a variant ships at about 210 KB with its share of the
poses (P59: about 274 KB). The atlas sets keep their sizes (512 / 256 / 256 px). `build_people.py --budget` reads
7.83 MiB. See `docs/systems/P59b.md`.

## The people in play (P60)

Measured on 21 November 2026 on `pkg/P60` (4 shared CPUs, no GPU, P61 running beside it). The rendered numbers are
`tests/support/people_probe.gd --probe=render` (llvmpipe, 640x480, the stage-1 giant's own camera, the sun's shadows
off); the CPU split is a headless bench of the same forty soldiers with the people on (the editor binary).

| Case | Draw calls (the view) | Primitives (the view) | The people's CPU a frame |
| --- | --- | --- | --- |
| The view with one skinned soldier | +2 (the body, the sword) | | |
| Forty soldiers at about 30 m, the cap at 0 (all crowd instances) | 13 | 16,012 | instanced rigs 0.33 ms, the renderer 0.56 ms |
| The same forty with the sixteen nearest skinned | 45 | 48,111 | skinned rigs 0.75-0.79 ms, instanced 0.12 ms, the renderer 0.37-0.39 ms: about 1.3 ms |
| The formation stress (two regiments of 19 and a banner, a stage-4 giant 9 m away; `formation_draw_probe`, 640x360) | 44 (16 skinned) | 36,059 | |

A skinned person costs about 50 µs a frame here (the brain about 20, the clip's seek and advance about 16, the arms
and the gear about 12), an instanced one about 5 µs and about 15 µs of the renderer. The levels are decided every
second frame; an instanced person poses no pivots. The plan's native 0.6 ms is not met on this machine; P64's Web
bench and a release export on the reference PC decide the row (`docs/systems/P60.md`, "Measurements").


## The townsfolk, the riders and the rival giants in play (P62)

Measured on 21 November 2026 on `pkg/P62` (4 shared CPUs, no GPU: llvmpipe, the editor binary; the other lane's asset
builds beside it). `tests/support/townsfolk_probe.gd` at the `low` preset, 640x480, `--fixed-fps 60`.

| Case | Draw calls | The people's CPU a frame (rigs, horses and renderers) |
| --- | --- | --- |
| One rider added to the view (the horse, the rider, the lance) | +3 (plan §2.10: 3): **met** | |
| One named character without gear | +1 | |
| A town of 15 people (7 villagers, 7 named talkers, Corvane) and 2 riders before a stage-1 giant (`--probe=town`, no sun shadows) | 35 | 1.8-2.1 ms (15 skinned, 2 horses) |
| The rival giant added (its look and its axe) | +23 | |
| Harrok added | +26 | |
| Millford's green, the stage-3 camera through four directions (`--probe=settlements`, the world with its director) | 101 | 1.04 ms (7 skinned) |
| Brannock | 107 | 1.31 ms |
| Hollowmere | 99 | 1.25 ms |
| Fort Aldmere | 102 | 0.82 ms |
| Skarn | 118 | 0.49 ms |
| Harrok's Hall | 131 | 0.12 ms |
| The Moot test level (Harrok, two watchers, the giant) | 226 | 0.14 ms (no people; the giants are SkinnedRigs) |

Every settlement is within the 250 draw calls at `low` (worst Harrok's Hall, 131); the Moot test level draws 226,
of which the three rival giants about 75. The people's CPU is the editor binary's GDScript on this machine (the CPU
figure is a timed second call of each rig's `_process`, as P60's probe does): the plan's native 0.6 ms with 16
skinned is not met here either (P60's finding; P64's Web bench decides it). At most 8 horses animate every frame (the
rest every third frame). The giants' draw calls are their looks' meshes plus the axe's: over the player's "typical
preset at most 14", inside the fullest look's 24 for the rival giant, two over it for Harrok (no budget names the
rival giants; recorded for P64).


## The brutes, the bosses and the wolves in play; the people on the Web (P64)

Measured on 21 November 2026 on `pkg/P64` (4 shared CPUs, no GPU: llvmpipe natively with the editor binary,
SwiftShader in headless Chromium; the other lane's work beside it). Natively: a scratch harness on the formation test
level (its sun's four shadow cascades), the stage-1 game camera. On the Web: `tools/web/people_check.mjs` on the
`Web (test)` build at `low`, 960x540.

| Case | Draw calls | CPU a frame |
| --- | --- | --- |
| An ogre, a troll or a whelp added (body, club; its shadow in four cascades) | +6 (2 and 4 shadow draws) | 0.30-0.32 ms native (the rig with its box brain) |
| The Ogre King or the Troll Matriarch added (body, gear, club; shadow) | +7 | 0.26-0.30 ms native |
| A wolf or a dire wolf added (`medium`: coat, fur shell; shadow) | +6 (+5 at `low`: no shell) | 0.42-0.47 ms native |
| Web: forty soldiers 25 m ahead, 12 skinned (the `low` tier) and 28 crowd | 46 | the people's 1.70 ms (Web budget 2.5: **met**) |
| Web: the same with sixteen skinned (before the tier, a busier machine) | 54 | 4.95 ms (not met: hence the tier) |
| Web: and five wolves and a dire wolf, all skinned | 52 | 2.69 ms with the creatures (the people's 1.64) |
| Web: the village test level (6 skinned) | 117 | 0.81 ms |
| Web: first frames against the median | the first formation 1.1x, the first wolf 1.43x, the level 0.51x, the village 1.07x | (3x: met) |
| Web: the renderer process's peak | 659 MB (1.4 GB: met); 0 console errors | |

The release build (`tools/build_web.sh --version=0.13.0-m13`): `PEOPLE_SHARE` 11,442,236 bytes shipped (**10.91
MiB** of 12.0), `GIANT_SHARE` 13.30 MiB, the pack 43,522,428 bytes shipped (**41.51 MiB** of 44, 3 parts). Every view
is within the 250 draw calls at `low`. At most eight brutes and wolves are skinned at once (`CreatureSlots`), the rest
show their far meshes. Details: `docs/systems/P64.md`, "Measurements".


## The second look pass (P65b)

Measured on 21 November 2026 on `pkg/P65b` (4 shared CPUs, no GPU, beside P64). `tools/build_web.sh
--version=0.13.0-m13` (into a scratch folder; `web/launcher.html` untouched):

    PCK_SIZE preset="Web" raw=44117908 gzip=32807387 shipped=43743184 shipped_mb=41.72 budget_mb=44 parts=3
    GIANT_SHARE giant_bytes=15244986 shipped=13910852 shipped_mib=13.27 files=190 cap_mb=13.6
    PEOPLE_SHARE people_bytes=11056244 shipped=11759616 shipped_mib=11.21 files=116 cap_mb=12.0

| | P65a | P65b |
| --- | --- | --- |
| `PEOPLE_SHARE` (people and creatures) | 10.91 MiB | **11.21 MiB** (+0.30: the elders' two women, about 0.23; the rest the rebuilt roles and the horse) of 12.0 |
| `GIANT_SHARE` | 13.30 MiB | 13.27 MiB (the hide mantle open in front) of 13.6 |
| The pack | 41.40 MiB | **41.72 MiB** of 44, 3 parts |
| `build_people.py --budget` | 10.39 MiB | 10.62 MiB (29 variants) |
| `build_giant.py --budget` | 13.54 MiB | 13.51 MiB |
| `elder.glb` | 714,780 bytes | 1,209,752 bytes (four variants) |

The horse's gallop (keyed legs, the swing in the horse's own space) costs no measurable CPU over P62's solve (the same
two-bone solve a leg, a Catmull-Rom of four angles in the swing). See `docs/systems/P65b.md`.

## The third look pass (P65c)

Measured on 21 November 2026 on `pkg/P65c` (4 shared CPUs, no GPU, beside another lane). `tools/build_web.sh
--version=0.13.0-m13` (into a scratch folder; `web/launcher.html` untouched):

    PCK_SIZE preset="Web" raw=44194748 gzip=32866918 shipped=43822560 shipped_mb=41.79 budget_mb=44 parts=3
    GIANT_SHARE giant_bytes=15244986 shipped=13911296 shipped_mib=13.27 files=190 cap_mb=13.6
    PEOPLE_SHARE people_bytes=11074349 shipped=11762696 shipped_mib=11.22 files=117 cap_mb=12.0

| | P65b | P65c |
| --- | --- | --- |
| `PEOPLE_SHARE` (people and creatures) | 11.21 MiB | **11.22 MiB** (+3 KB: the wolf's teeth, the troll's longer cloak) of 12.0 (the brief's 11.8) |
| `GIANT_SHARE` | 13.27 MiB | 13.27 MiB (unchanged files) of 13.6 |
| The pack | 41.72 MiB | **41.79 MiB** of 44, 3 parts |
| `build_people.py --budget` | 10.62 MiB | 10.63 MiB (29 variants) |
| `wolf` / `wolf_shell` triangles | 4,592 / 1,800 | 4,772 (teeth 180) / 1,685 (none over the mouth) of 6,000 |
| `troll_matriarch_gear` triangles | 1,908 | 2,152 of `GEAR_TRIS_MAX` 3,000 |
| `wolf.glb` / `troll.glb` | 422,056 / 1,410,264 bytes | 428,356 / 1,481,116 bytes |

No triangle budget changed; the draw calls and the rigs are as P64's (the teeth are part of the wolf's one mesh).
See `docs/systems/P65c.md`.


## Gate C's asset fixes (P65d)

Measured on 21 November 2026 on `pkg/gateC-assets` (4 shared CPUs, no GPU, beside other lanes). `tools/build_web.sh
--version=0.13.0-m13` (into a scratch folder; `web/launcher.html` untouched):

    PCK_SIZE preset="Web" raw=44235980 gzip=32906771 shipped=43875696 shipped_mb=41.84 budget_mb=44 parts=3
    GIANT_SHARE giant_bytes=15244986 shipped=13911416 shipped_mib=13.27 files=190 cap_mb=13.6
    PEOPLE_SHARE people_bytes=11099811 shipped=11794752 shipped_mib=11.25 files=117 cap_mb=12.0

| | P65c | P65d |
| --- | --- | --- |
| `PEOPLE_SHARE` (people and creatures) | 11.22 MiB | **11.25 MiB** (+31 KB: the soldiers' surcoats) of 12.0 (the brief's 11.8) |
| `GIANT_SHARE` | 13.27 MiB | 13.27 MiB (the design array's new claws: +139 bytes in the file) of 13.6 |
| The pack | 41.79 MiB | **41.84 MiB** of 44, 3 parts |
| `build_people.py --budget` | 10.63 MiB | 10.66 MiB (29 variants) |
| `soldier.glb` | 1,173,052 bytes | 1,225,776 bytes |
| the soldiers' variants (triangles) | 3,713-3,981 | 3,944-4,133 of 5,000 (the crowd poses 600, the far mesh 147 of 150) |

No budget changed; no file was added; the soldiers' atlas is bit-identical (the surcoat uses the faction tile), and so
are every role's but for the meshes. See `docs/systems/P65d.md`.


## The creatures' cost on the Web (P64b)

Measured on 21 November 2026 on `pkg/P64b` (4 shared CPUs, no GPU, beside the asset lane). `people_check.mjs` on the
`Web (test)` build (`tools/build_web.sh --preset="Web (test)" --version=0.13.0-m13`), headless Chromium, SwiftShader,
960x540, `low`; "before" is `66826f1`'s rigs with this package's probe (the median of thirty bench runs), built and
run alternately with "after", twice each.

| View | Before | After |
| --- | --- | --- |
| Forty soldiers 25 m ahead (12 skinned, 28 crowd) | 1.2 / 2.1 ms | 1.5 / 1.3 ms |
| And five wolves and a dire wolf 20 m from the camera, all skinned | **2.5 / 3.05 ms** (the creatures 1.05 / 1.25) | **2.1 / 1.95 ms** (the creatures 0.5 / 0.5): within 2.5 |
| The village test level | 0.5 / 0.9 ms | 0.7 / 0.5 ms |
| Draw calls (the level, the formation, the pack, the village) | 20, 46, 52, 117 | the same |
| The renderer's peak; console errors | 652 / 661 MB; 0 | 676 / 660 MB; 0 |

Natively (a scratch bench of the rigs' `_process`, headless, the machine quiet): a standing wolf 0.145 -> 0.055 ms, a
trotting wolf 0.174 -> 0.125 ms, an idle ogre 0.06 -> 0.04 ms, the slots' allocation 0.10 -> 0.06 ms a frame for
eight creatures. What changed: the hidden box rig's pivots are no longer posed while a skinned body shows, a standing
wolf keeps its legs' solve (bit for bit), and a creature out of view (or far and idle) poses at half rate (not the
pack above, at 20 m). See `docs/systems/P64b.md`.

## The 0.13.0-m13 release (Part C's final code)

The release build for `0.13.0-m13` (P66's ship step, plan M11 §3.19 and §4.3): Gate C's merge (`b808eef`, the code
the owner approved) with the release's version (`b7129f3`: `config/version` 0.13.0-m13, the description, the
launcher's notes, -m13's budget the script's last branch) and the BUILD line (`c239e85`). 22 November 2026, container
as above (4 shared CPUs, no GPU; headless Chromium with SwiftShader, llvmpipe under Xvfb), every heavy run alone: the
numbers are indicative. The evidence (the builds' logs, each check's console output and report, the exports' logs,
the tour's frames and the sheet's pages) is in the ship step's scratch folders.

**The budget from the version.** `env -u XDG_DATA_HOME nice -n 10 tools/build_web.sh` (the release, into
`builds/web/`): the script reads `-m13` and applies the 44 MiB budget, the giant's 13.6 MiB share and the people's
12.0 MiB share (plan §2.12).

| Item | Result |
| --- | --- |
| `index.wasm` | 37,700,666 bytes; 12,528,700 as shipped (gzip, base64), as since M5 |
| `index.pck` | 44,254,876 bytes (32,927,985 gzipped); 43,903,980 as shipped (`PCK_SIZE preset="Web" raw=44254876 gzip=32927985 shipped=43903980 shipped_mb=41.87 budget_mb=44 parts=3`): **41.87 MiB of the 44 MiB budget**. Against `0.12.0-m12`'s 31,749,016 shipped: +12,154,964 bytes (11.59 MiB), the whole of Part C |
| `PCK_SHA256` | `338d82f18d8aa13562761d188d29abb8de33677188c4cb584e95b9a779f0189a`, on both builds (on `b7129f3`, and on `e118922`, the final check's commit: the files to publish, in `builds/web/`) |
| Parts | **three** of 14,634,660 bytes each (`PCK_PARTS parts=3`; the host's cap: 15,000,000) |
| `PEOPLE_SHARE` | `people_bytes=11099811 shipped=11794708 shipped_mib=11.25 files=117 cap_mb=12.0`: **11.25 MiB of the 12.0 MiB share** (0.75 to spare) |
| `GIANT_SHARE` | `giant_bytes=15244986 shipped=13911024 shipped_mib=13.27 files=190 cap_mb=13.6`: **13.27 MiB of the 13.6 MiB share** (13.13 at `0.12.0-m12`; the rival giants' garments and rings) |
| Audio | 9.28 MiB of the pck's 42.20 MiB (22 %, 882 files) |
| Files; test content | 3,165 packed files; `pck_files.py`: no test content; every record validates without `data/test` |
| The page's download | 56,837,922 bytes, about 56.8 MB (the engine 12.5 MB, the pck 43.9 MB, `index.js` 0.3 MB, the two audio worklets and the poster; 44.7 MB at `0.12.0-m12`): within the owner's "about 60". The launcher's note reads "About 56 MB" (the engine and the pck as shipped, 56,432,680 bytes, which its script rounds) and its BUILD line is this build's |
| The `Web (test)` build | `raw=45363408 shipped=44990332 shipped_mb=42.91 budget_mb=44 parts=3`; `PEOPLE_SHARE` 11.25 MiB, `GIANT_SHARE` 13.27 MiB (for `people_check.mjs`, which needs the test levels) |
| Linux export (`Giantborn.x86_64`, 117,037,896 bytes; 105,875,936 at `0.12.0-m12`) | `godot --headless --export-release "Linux"`, 0 errors in the export's log |
| Linux export, the 120 s soak headless (`--headless --fixed-fps 60 -- --no-user-settings --autoplay=120`) | **exit 0, 0 errors, 0 warnings**; `AUTOPILOT_RESULT` (28 keys): 41 attacks, 33 hits resolved, 4 enemy kills, 2 fence breaks, 7,201 frames, the baseline's |
| Windows export (`Giantborn.exe`, 150,621,496 bytes, and `Giantborn.console.exe`, 188,928 bytes) | Built, 0 errors in the export's log; not launched (no Windows here) |
| The capture tour's part C from source under Xvfb (`--scenario=capture_m11 --part=c --skin`, 1280x720, `LP_NUM_THREADS=3`) | complete, 264 frames (66 beats, four views each), 0 errors and 0 warnings by the game's count, no note; 9 min 11 s of wall time |
| The people sheet (`tools/character_sheet.tscn -- --sheet=c`, 1920x1080, four runs) | c1 and c2 4 min 11 s, c3 50 s, c4 6 min 9 s, c5 2 min 10 s; each exit 0 (the tool's watchdog 30 minutes) |
| The release's final check | **CHECK PASSED** - `nice -n 10 tools/check.sh --build --slow --gate --giant --people --people-full --web-tools --require` on `e118922`, 03:15-03:58 UTC (loads 0.65 / 1.17): scenes rebuilt with no diff, 64 chunks and 112 seams ok, `GIANT VERIFY OK` (91 files, the cheap passes, 123 s), `PEOPLE VERIFY OK` (55 files, every pass, 176 s; the budget 45 minutes), the Web tools' tests, **378 suites, 80,460 checks, 0 failures, default 71.4 s, slow 441.5 s, gate 1,649.8 s**, no skip note, the soak's `AUTOPILOT_RESULT` identical to the export's in all 28 keys. The first run (`6e4085b`) failed `test_giant_tooling` (three checks: forced budgets read as -m13; fixed in `e118922`) at 73.1 / 455.1 / 1,681.4 s |
| The repository's growth (the tracked files' sizes summed, `git ls-tree -r -l`) | from the `0.12.0-m12` tag to Gate C's merge 21,507,350 bytes (21.51 MB; the generated people and creatures 16.44 MB, the added CC0 targets 3.87 MB); to this release's head (the screenshots, 1.2 MB, and these documents) about 22.75 MB: within the 30 MB |

**The six Chromium checks**, one after another with nothing else running (each check's own defaults and `--json`);
the 1-minute load at each start is given (the browser raises the load itself). The strict forms are the owner's on a
machine with a GPU: **NOT RUN**.

| Check | Result (load at start; wall time) |
| --- | --- |
| `people_check.mjs` (the `Web (test)` build, 960x540) | **OK** (0.62; 90 s). The formation test level: 20 draw calls, 23,246 primitives; **forty soldiers 25 m before the giant: 46 draw calls, 48,934 primitives, 12 skinned and 28 crowd, the people's CPU 2.0 ms a frame**; with five wolves and a dire wolf 12 m before him: 52 draw calls, 56,086 primitives, 6 creatures skinned, **2.1 ms**; textures 12.2-13.0 MB, buffers 29.9-31.8 MB. The village test level: 117 draw calls, 80,642 primitives, 6 skinned and 1 far, 0.5 ms. First frames: the level 1.06x, the first formation 1.03x, the first wolf 1.87x, the village 0.84x (no stall). 0 console errors, 0 engine warnings, 0 failed requests; **the renderer's peak 665 MB** |
| `creator_check.mjs` (960x540) | **OK** (3.31; about 3.5 min), 2 budget misses reported, both the title's warm-up frame (75.52x and 43.33x: by design, behind "Preparing..."). **The creator's first frame after New Game 0.29x the median** (45.8 against 158.6 ms; 0 shaders compiled, 0 programs linked in its first three frames); the outfits' grid's first frame 2.7x, the armour's 0.75x (names on the Web); the first outfit put on 0.94x, the first armour 1.0x; the Valley's first frame after Begin 1.98x; the world's first frame after Continue 0.29x; the shrine's creator 0.95x. One pointer-lock request inside Begin's gesture, locked. **The skin's CPU**: after the Valley 0.1805 ms a frame, **0.27 ms with secondary motion**; after the world 0.264 / **0.2265**; with the shrine's two giants 0.151 / **0.2085** (the Web's 0.45: met). The texture tier `["hi"]`; 0 console errors, 0 engine warnings, 0 failed requests; **the renderer's peak 1,215 MB** |
| `world_start_check.mjs` (1280x720) | **OK** (4.91; 113 s). Play starts the engine (9.8 s) with no game arguments, no save at the title; Enter, then Ctrl+Enter in the creator: the Valley's first save 20.5 s later (`level.valley`, respawn `valley.shrine.hollow`, `build_version` `0.13.0-m13`, a look). One press of "Start in the open world" only arms it and disarms 6 s later; two presses start the engine (8.3 s) with `["--","--mode=world","--creator"]`, no save in the creator, Ctrl+Enter's first save 25.9 s later holds `level.world`, `world.cp.kingsgate_shelf`, stage 3, level 6, a look; 0 console errors and 0 failed requests; **the renderer's peak 1,091 MB** |
| `audio_check.mjs` (the Valley) | **OK** in its default form (4.75; 95 s): the Hollow plays `music.valley_calm` from three pck parts, sound 1.18 s after it; 60.3 s of music with **231 holes over 50 ms** (the longest 516.6 ms), every one while the main thread left the mixer unserved (279 long tasks, the longest 516 ms; page frames p50 199.9 ms); 8 clock references, the largest step 5.9 ms; peak live samples 37.1 MB of the 48.0 MB cap; 0 console errors, 0 failed requests; **the renderer's peak 1,118 MB**. The plan's criterion: **NOT MET here** |
| `world_check.mjs` (1280x720) | **OK** in its default form (5.70; 386 s): the Aldmere fixture Continued with one Enter (Play to the title's music 7.6 s; Enter to control 13.8 s), the fast travel to the King's Road waystone 9.6 s with no refusal, the 787.7 m walk in 80.7 s of game time across 3 region changes, 5 seams, 0 stuck; streaming work p50 0.8 / p99 7.6 / max 14.5 ms, 9 loads, 3 unloads, 0 thrash, at most 15 loaded, 212.5 m of margin; **draw calls p50 42 / max 57**; 345.5 s of music with **605 holes over 50 ms, every one placed on the main thread** (the longest 1,079.7 ms; the clock's largest step 11.6 ms over 36 references); peak live samples 57.5 MB of 67.9; 0 console errors, 0 engine warnings, the game's count 0 errors and 0 warnings, 0 failed requests (the engine's exit lines not counted, as before); **the renderer's peak 1,112 MB**. The plan's criterion: **NOT MET here** |
| `stream_check.mjs --world --audio` (the world's default route, the release build; 1280x720) | **OK** in its default form (6.22; 171 s): 397.5 m in 47.6 s of game time (Play to the walk 56.7 s, through the creator) across 4 region borders, loads 6, unloads 3, 0 thrash, at most 16 chunks loaded, 224.1 m of margin; streaming work p50 1.0 / p99 5.7 / max 12.9 ms; **draw calls p50 40 / max 60**; 113.6 s of music with **357 holes over 50 ms** (the longest 447 ms), every one placed on the main thread; 13 clock references, the largest step 9.5 ms; peak live samples 57.1 MB of the 67.9 MB cap; 0 console errors (one more at exit, not counted), 0 failed requests; **the renderer's peak 719 MB**. The plan's criterion: **NOT MET here** |

So on the release build all six Chromium checks pass their default form: a formation of forty and a wolf pack within
the people's draw-call and CPU budgets on the Web, the starts through the creator, the Continue, the fast travel, the
walks, the streaming, the draw calls, memory and the console as `0.12.0-m12` recorded; the plan's audio criterion is
not met on software WebGL, as in every record.

## C1: the land beyond the rim and the colossi on the Web (0.16.0-m16)

The real `tools/build_web.sh` (preset Web): `index.pck` shipped 50,183,068 bytes (**47.86 MB** of -m16's 56; 0.15 shipped
47.25 MB), the giant's share 13.86 MiB (cap 15.0), the people's and creatures' 15.26 MiB (cap 16.0), the page's
download 62.71 MB. Headless Chromium, software WebGL (SwiftShader: frame times indicative only), `low`, 1280x720, on
the package's 4-CPU machine with nothing else running:

| Run | Result |
| --- | --- |
| `world_check.mjs` - **the walk through the Breach**: the 0.15 build's completed save (with act two begun, so its finale does not play over the walk) Continued at the Standing Stones, a fast travel to the Moot foot waystone, then 952 m with the stick in 93.5 s of game time along the Rim Road, up the Breach and into the Hoarfell to the Fallen King, at stage 6 | **OK** (the audio criterion not met, every hole on the main thread, as on every software-WebGL run). One region change (into the Hoarfell; the music Stonehold -> the Hoarfell's), 5 seams, 0 stuck; **streaming work p50 0.7 / p99 8.9 / max 18.5 ms**, 29 of 176 work frames over the 4 ms budget (the heaviest a nav request 18.5 ms, a request 8.9, a nav load 7.3, a decode 6.6), 13 loads, 8 unloads, **0 thrash**, at most 15 chunks loaded, **margin 233.6 m**; **draw calls p50 34, p95 78, max 84**; **the renderer's peak 1,044 MB** (B4: 1.1-1.25 GB); peak live samples 59.2 MB (cap 69.6); 0 console errors; one engine warning (the starting ring after a Continue) |
| `stream_check.mjs --world --walk-stage=8` (the default route walked by a 96 ft (29.3 m) colossus, its camera 36 m out behind and above it) | **OK**: 402.6 m in 34.2 s, streaming work p50 1.0 / p99 5.4 / max 7.1 ms, 5 loads, 3 unloads, 0 thrash, margin **210.0 m**; draw calls p50 39 / max 65; renderer peak 771 MB |
| `world_check.mjs` (its own config: the Aldmere fixture, the King's Road, three regions) | **OK** (the audio criterion not met, every hole on the main thread) |
| `world_start_check.mjs`, `creator_check.mjs` | **OK** both (the creator: 2 budget misses reported, the title's warm-up, by design) |
| `people_check.mjs` (the `Web (test)` build) | **OK**: forty soldiers 46 draw calls, with the wolves 52, the town 117; the people's CPU 1.6-1.9 ms a frame (on the release build, which has no test levels, it reads 268 / 299 and fails: run it on `Web (test)` as P64 did) |
| the same carried at 16 m/s, stage 8 / stage 6 | margin 187.2 / 185.3 m against the check's 200 (**FAILED alike**: the carried case on the Web is not a colossus's regression - stage 6 misses it by as much; no one walks at 16 m/s, a colossus walks 9.1 m/s); work max 5.2 / 13.1 ms; draw calls max 65 / 61 |

A colossus's height does not cost the streamer: its ring is the chunk ring round the giant (load ring 1), the same 15
chunks; the far skyline draws the rest. What its camera sees beyond the ring is the skyline's silhouettes and the
depth fog, as at stage 6.

## C1b: the land beyond the rim's look pass on the Web (0.16.0-m16)

The real `tools/build_web.sh` (preset Web) on C1b's code: `index.pck` shipped **51,266,420 bytes (48.89 MB)** of -m16's
56 (C1: 50,183,068, 47.86 MB; +1.08 MB: the Hoarfell's weathered works and merged scatter in its chunks' structures
meshes, three shaders), raw 50,851,100; the giant's share 13.86 MiB (cap 15.0) and the people's and creatures' 15.26 MiB
(cap 16.0), both as at C1 (pck sha256 a66158283392eac8b22d5bd285d5e33e4063c41cd0b79aac4edb9f89af3842b1); audio 9.33 MB as at C1 (no sound added; the world's registered 172.86 s of 175); **the page's
download 63,795,120 bytes** (wasm 12,528,700 + pck 51,266,420 packed; the launcher says about 64 MB). Headless Chromium,
software WebGL (SwiftShader: frame times indicative only), `low`, 1280x720, the package's 4-CPU machine, each run alone:

| Run | Result |
| --- | --- |
| `world_check.mjs` - **the walk through the Breach** (C1's: the 0.15 build's completed save with act two begun, the fast travel to the Moot foot, 952 m up the Rim Road and the Breach to the Fallen King at stage 6) | **OK** (the audio criterion not met, every hole on the main thread). Draw calls **p50 36, p95 79, max 85** (C1 34 / 78 / 84); **the renderer's peak 1,127 MB** (C1 1,044); streaming work **p50 0.8 / p99 15.9 / max 17.5 ms** (C1 0.7 / 8.9 / 18.5), 37 of 185 work frames over 4 ms, the heaviest a nav request 17.5, a decode 14.1, a rows step 14.0, a solids batch 11.9 ms - none a step C1b changed; 13 loads, 8 unloads, **0 thrash**, at most 15 loaded, **margin 230.9 m** (C1 233.6); page frames p50 983 ms (C1 567: SwiftShader rasterising the frost shaders on the same 4 CPUs, which preempts the main thread inside those steps). The first two runs on heavier versions of the look (three-octave noise, faceted stones, the smoke's full preprocess) read p99 16.8 / 21.2 ms and max 21.4 / 35.1 ms (a props step of 35 ms: the preprocess) - cut before the third |
| `world_check.mjs` (its own config: the Aldmere fixture, the King's Road, three regions) | **OK** (the audio criterion not met, every hole on the main thread): draw calls p50 42 / max 57, work p50 0.8 / p99 9.9 / max 15.6 ms, 0 thrash, margin 209.9 m, peak 1,183 MB |
| `world_start_check.mjs` | **OK**: peak 1,151 MB |
| `stream_check.mjs --world --walk-stage=8` (the default route walked by a 96 ft colossus) | **OK**: 402.6 m in 34.2 s, work p50 0.9 / p99 4.5 / max 5.8 ms, 5 loads, 3 unloads, 0 thrash, margin **206.6 m** (C1 210.0); draw calls p50 39 / max 65; peak 774 MB |
| the carried 16 m/s check on the **0.15 release** (bb73c37's `stream_check.mjs --world --walk-speed=16 --walk-stage=6` on `0.15.0-m15`'s Web build) | **FAILED the same as C1's**: margin 185.3 m against 200 (work max 5.9 ms, 0 thrash, 15 loaded; draw calls max 61): the miss is older than C1 (FOLLOWUPS "From C1") |

The static world's draw calls at low (`test_world_build`, 17 views of the Old Kingdom) stay at most 40: the storm on the
Hoarcrown is drawn only within 1,600 m of its summit (the woodcutters' camp read 41 when it was drawn from anywhere).

## C2: the Broken Warden and his keep on the Web (0.16.0-m16)

The real `tools/build_web.sh` (preset Web): `index.pck` shipped 52,833,764 bytes (**50.39 MB** of -m16's 56; C1's tree
built the same day: 51,266,420, 48.89 MB), the giant's share 14.07 MiB (cap 15.0), the people's and creatures'
16.43 MiB (cap 18.0 from -m16, decision C2-7), the page's download 65,362,464 bytes (about 65 MB). Headless Chromium,
software WebGL (SwiftShader: frame times indicative only), `low`, 1280x720, on the package's 4-CPU machine with
nothing else running:

| Run | Result |
| --- | --- |
| `world_check.mjs` (its own config: the Aldmere fixture, the King's Road, three regions) | **OK in 1 run of 3; FAILED in 2** on one music hole each (569 and 717 ms) the main thread did not explain, among 605-607 that it did; C1's tree, built and run the same way the same afternoon, was OK twice. The walk never comes within 220 m of the keep (his encounter is not active); the difference is the pack's size and data, not his fight - an unexplained hole on this machine, not reproduced every run, recorded as found. The passing run: 787.7 m in 80.7 s of game time, 3 region changes, 5 seams, 0 stuck; **streaming work p50 0.9 / p99 7.7 / max 12.1 ms**, 18 of 140 work frames over 4 ms, 9 loads, 3 unloads, **0 thrash**, at most 15 chunks, **margin 212.5 m**; **draw calls p50 42 / max 58**; **renderer peak 1,179 MB** (the failing runs 1,213 and 1,161; C1's tree 1,091 and 1,214); peak live samples 59.0 MB (cap 69.6); 0 console errors |
| `world_check.mjs --travel=world.cp.aldmere_road`, the route past the toll fort's east side and up the warden way to the keep's road (ends 53 m from his yard: his encounter active within 160 m) | the walk 389.0 m in 38.3 s of game time, 3 seams, 1 stuck teleport (on the road's climb); streaming work p50 0.9 / p99 9.2 / max 12.8 ms, 0 thrash, margin 216.4 m; **draw calls p50 52 / p95 76 / max 83**; **renderer peak 1,174 MB**; active combatants at most 12; 0 console errors. Its verdict FAILED only on the check's own walk rule (a walk must cross a region border; this one stays in the Aldmere March) |
| `world_start_check.mjs` | **OK** (the new game in the open world, the intro, the first save; 0 console errors) |

## C3: playability on the Web (0.16.0-m16)

The real `tools/build_web.sh` (preset Web): `index.pck` shipped 52,996,232 bytes (**50.54 MB** of -m16's 56; C2's
50.39 MB), the giant's share 14.07 MiB (cap 15.0), the people's and creatures' 16.44 MiB (cap 18.0), the page's download
65,524,932 bytes (about 65.5 MB). Headless Chromium, software WebGL (SwiftShader: frame times indicative only), `low`,
1280x720, the package's 4-CPU machine with nothing else running:

| Run | Result |
| --- | --- |
| `sfx_check.mjs` (new: the sandbox's autopilot for 40 s, every effect cue traced and its output measured) on C2's build, the music and ambience muted | **every effect silent: -200 dBFS** through 14 swings, 12 hits, 90 footfalls and the interface's cues; the engine's bus log showed `add_bus(-1)` reordering the page's bus graph (decision C3-1) |
| the same on C3's release build | **OK**: 14 / 14 swings heard (median -21.3 dBFS RMS, -8.6 peak), 12 / 12 hits (-20.9, -5.6), 87 / 87 footfalls, 50 / 50 other cues; with the music on, its bed -33.9 dBFS RMS: swings and hits 12-13 dB over it |
| `world_check.mjs` (its own config) | **FAILED on its music criterion**, 6 holes the main thread did not explain (C2's: 2 runs of 3 the same way); 787.7 m, 3 region changes, 0 stuck; streaming work p50 0.9 / p99 14.5 / max 61.1 ms, 0 thrash, margin 213.5 m; draw calls p50 43 / max 61; renderer peak 1,179 MB; 0 console errors. C2's build the same evening: OK (all holes on the main thread), p99 14.3 / max 113.0 ms, draw calls 43 / 58, peak 1,096 MB |
| `world_check.mjs`, C3's first build | renderer peak **1,543 MB** - the aim indicator planned a swing (a dozen swept capsule queries) every second frame with nothing near; it now plans only with something strikable within reach, every third frame: 1,179 MB |
| `world_start_check.mjs` | **OK**, peak 1,139 MB, 0 console errors |

The static world's draw calls at low (`test_world_build`, 17 views): at most 40 (the great pines 40, the woodcutters'
camp 39): the monuments and smithies draw to 240 m, the forge's light fades out beyond 45 m and its embers beyond 90 m;
before that tuning they read 41-43 in three views.

## C3b: the playability follow-up on the Web (0.16.0-m16)

The real `tools/build_web.sh` (preset Web) on the package's final code: `index.pck` shipped 53,031,460 bytes (**50.57 MB** of -m16's 56; C3's 50.54 MB), the
giant's share 14.07 MiB (cap 15.0), the people's and creatures' 16.44 MiB (cap 18.0), audio 9.34 MB of the pack, the
page's download 65,560,160 bytes ("About 66 MB"). Headless Chromium, software WebGL
(SwiftShader: frame times indicative only), `low`, 1280x720 unless said, the package's 4-CPU machine with nothing else
running:

| Run | Result |
| --- | --- |
| `sfx_check.mjs --mute=Music:Ambience` (stage 1, the effects alone) | **OK**: 16 / 16 swings (median -24.9 dBFS RMS, -8.5 peak), 14 / 14 hits (-23.9, -7.3), 84 / 85 footfalls, 59 / 60 other cues; none started at gain zero but 7 far footfalls and 2 far voices (3D voices); the near voices: swings 1 left, 12 right, 3 centred, hits 10 right, 4 centred, footfalls 11 left, 2 right, 64 centred (at most 6 dB either way); every near voice's gains set by the end of its starting task; renderer peak 733 MB; 0 console errors |
| `sfx_check.mjs` (stage 1, the full mix) | **OK**: the bed -34.3 dBFS RMS; 16 / 16 swings (-23.4: 10-13 dB over the bed), 14 / 14 hits (-23.1: 10-12 dB over), the giant's footfalls -27.9 (6.4 over); peaks at most -3.2 dBFS; renderer peak 762 MB |
| `sfx_check.mjs --args=--sandbox-stage=4` | **OK**: bed -33.5; his whoosh -21.9 (11.6 over), hits -20.7 to -22.6 (11-13 over), his footfalls -23.5 (10 over); peaks at most -4.4 dBFS; 772 MB |
| `sfx_check.mjs --args=--sandbox-stage=6` | **OK**: bed -33.3; his whoosh -19.3 (14 over), hits -16.2 to -23.9 (9-17 over), his footfalls -21.1 (12 over); peaks at most -3.1 dBFS; 802 MB. Before the mix's fixes the same run read his whoosh -29.5 (a far 3D voice: 5 of 11 heard over the bed) and a blow's stack peaking at +0.7 dBFS |
| `sfx_check.mjs --args=--sandbox-stage=8` | **FAILED on its minimum count only**: the autopilot landed 2 blows in 45 s at stage 8 (the check wants 3); both heard (12.7 and 6.6 dB over the bed -30.6); his whoosh -20.1 (10.5 over), his footfalls -20.0 (10.6 over); peaks at most -3.8 dBFS; 733 MB |
| `world_start_check.mjs` | **OK** (the Valley's and the open world's New Game, the creator, the intro, the first saves; 0 console errors; renderer peak 1,185 MB) |
| `world_check.mjs` run 1 (its own config: the Aldmere fixture, the King's Road, three regions) | **OK** (the audio criterion not met: 603 holes, every one placed on the main thread - 6 of them inside a long page frame with no read ending them); 787.7 m in 80.7 s, 3 region changes, 5 seams, 0 stuck; streaming work **p50 0.9 / p99 17.1 / max 60.4 ms** (a props load), 0 thrash, margin 211.8 m; **draw calls p50 44 / max 62**; renderer peak **1,192 MB**; peak live samples 59.5 MB (cap 70.1); 0 console errors |
| `world_check.mjs` run 2 | **OK** (607 holes, every one on the main thread - 16 inside a long page frame); p50 1.0 / p99 12.6 / max 39.2 ms; 0 thrash, margin 211.1 m; draw calls 44 / 62; renderer peak **1,175 MB**; 0 console errors |
| `world_check.mjs` run 3 | **OK** (606 holes, every one on the main thread - 9 inside a long page frame); p50 0.9 / p99 12.1 / max 18.1 ms; 0 thrash, margin 210.3 m; draw calls 44 / 62; renderer peak **1,218 MB**; 0 console errors |

**The music holes (decision C3b-7).** `world_check.mjs` on C3's build (this package's base), with the hole trace:
the page's frames ran **p50 800 ms** (the main thread 99 % of the time in long tasks), **79 % of the recording was
silent**: 598 holes over 50 ms against 599 gaps in the main thread's service of the driver longer than the stream's
186 ms buffer. 585 were placed on the main thread, **13 were not** - each beside a read burst at a frame's end, ending
70-850 ms before the next one with no read handled: the frame's mixing lands in parts. The same build at 640x360:
frames p50 350 ms, 474 holes, 5 not placed. Re-placed with the page's frames (a hole inside a frame longer than the
buffer is the main thread's), both runs place every hole. C2 failed the same way before C3's bus change and near
voices; no effect voice can make the whole output silent.

The static world's draw calls at low (`test_world_build`, 17 views): at most 40 (the great pines 40, the woodcutters'
camp 40, the sunken vault 39): an unreached waystone's grey column draws 150-300 m; drawn to 2.4 km the woodcutters'
camp read 43, to 600 m the great pines 42 and the sunken vault 41; a forge's fire glow was dropped for the same reason.

## C4: settlement development on the Web (0.16.0-m16)

The real `tools/build_web.sh` (preset Web) on the package's final code: `index.pck` shipped 53,646,400 bytes (**51.16 MB**
of -m16's 56; C3b's 50.57 MB), the giant's share 14.07 MiB (cap 15.0), the people's and creatures' 16.44 MiB (cap 18.0),
audio 9.39 MB of the pack (the settlements' three sounds), the page's download 66,175,100 bytes (C3b's 65,560,160). The
world's data 4.94 MB of 5.0 (the settlements' flagged meshes saved beside the structures meshes, decision C4-6).
Headless Chromium, software WebGL (SwiftShader: frame times indicative only), `low`, 1280x720, the package's 4-CPU
machine with nothing else running:

| Run | Result |
| --- | --- |
| `world_start_check.mjs` | **OK**, 0 console errors, renderer peak 1,314 MB. The first final build's run failed on six start-up data warnings (the Hearth raid's protect targets, the Hearth's folk, are a fixed encounter's people the world index does not hold): the data check now knows them |
| `world_check.mjs` (its own config: the Aldmere fixture, the King's Road) | **OK** (the audio criterion not met as before: 604 holes, every one on the main thread); 787.7 m, 0 stuck; streaming work **p50 0.9 / p99 12.7 / max 21.8 ms**, 0 thrash, margin 211.1 m; **draw calls p50 44 / max 62** (C3b's 44 / 62); renderer peak **1,313 MB** (C3b 1,175-1,218); 0 console errors |
| `world_check.mjs --config=tools/web/world_check_c4.json` (new: Last Hearth at tier 3, every tier settled; travel to the Breach-top, walk back through the camp, round the hall, past the beacon to the Colossus Anvil) | **OK**; 723 m in 75.7 s, 6 seams, **2 stuck teleports** (the walk's straight legs against the camp's huts and folk; not placed); streaming work **p50 0.8 / p99 10 / max 12.5 ms**, 0 thrash, margin 212.1 m; **draw calls p50 56 / max 121** in the camp (its folk, archers, fires and dressing in one view: the static world's are 28 at low); renderer peak **1,315 MB**; 0 console errors |
| `sfx_check.mjs --mute=Music:Ambience` | **OK**: 16 / 16 swings (median -25.4 dBFS RMS), 14 / 14 hits (-23.6); renderer peak 757 MB; 0 console errors |
| `sfx_check.mjs` (the full mix) | **OK**: the bed -33.3 dBFS RMS; swings -23.0, hits -23.0 (about 10 dB over it); renderer peak 721 MB; 0 console errors |

The static world's draw calls at low (`test_world_build`, 21 views): at most 40 as before; Last Hearth at tiers 0-3 reads
22 / 23 / 26 / 28 (32-38 with the giant).

## The milestone C gate on the Web (0.16.0-m16)

The release build on the gate's final code (`docs/systems/Cgate.md`, "Verification"): the pack 51.23 MB of 56, the giant's
share 14.07 MiB, the people's 16.43 MiB, the page's download 66,246,116 bytes. Headless Chromium, software WebGL, `low`:

| Run | Result |
| --- | --- |
| `world_start_check.mjs` | **OK**, 0 console errors, renderer peak 1,255 MB |
| `world_check.mjs` (the King's Road) | **OK**; 787.7 m, 0 stuck, draw calls p50 44 / max 62, streaming p99 10 ms, margin 209.9 m, peak 1,192 MB |
| `world_check.mjs --config=tools/web/world_check_c4.json` (Last Hearth at tier 3; the route by the gate, the fixture's raid runs spent) | **OK**; 725.9 m, **0 stuck** (C4: 2), **draw calls p50 58 / max 91** (C4: 56 / 121, a raid in the camp), streaming p99 12.7 ms, margin 211.6 m, peak 1,293 MB |
| `sfx_check.mjs --mute=Music:Ambience`, the full mix | **OK** both: swings -25.3 / -24.5 dBFS RMS, hits -23.9 / -22.8, the bed -33.6; peaks 756 / 749 MB |

At Last Hearth the draw calls are the skinned folk's (the capture tour's `--tour-draws`: about 50 of the 97 of the camp's
far view at `low` on the desktop); the settlement's meshes, fires and lights are 8-12.


## The milestone D gate on the Web (0.17.0-m17)

The release build on the gate's final code (`docs/systems/Dgate.md`, "Verification"): the pack 54.82 MB of 56 (57,478,352
bytes, four parts; D3's 57,465,280), the giant's share 14.42 MiB of 15.0, the people's 19.11 MiB of 19.5, audio 9.54 MB of
the pack, the page's download 70,007,052 bytes (D3's 69,993,980). Headless Chromium, software WebGL, `low`, 1280x720:

| Run | Result |
| --- | --- |
| `world_start_check.mjs` | **OK**, both starts, 0 console errors, renderer peak 1,260 MB |
| `world_check.mjs --config=tools/web/world_check_d3.json` (the 0.16 stage-9 fixture, Continue at the Rimstone, the fast travel, the walk to Last Hearth and back) | **OK**; Continue in 19.3 s, the travel in 10.9 s, 810.1 m, 0 stuck, streaming p99 11.5 / max 12.0 ms, 0 thrash, margin 234.9 m, draw calls p50 67 / max 98, 0 console errors (the audio criterion not met on software WebGL: 510 holes, all on the main thread) |
| `sfx_check.mjs` | **OK**; 16 swings and 14 hits sounded, 0 console errors, renderer peak 757 MB |

The Stormstair's pools are three meshes of about 1,900 vertices each in one blended material (`storm_water_shore`),
drawn only while their chunks are loaded; the tarn's water one of about 1,150.


## F3: the Worldbreaker's modelled body (0.18.0-m18)

The release build with his body (`docs/systems/F3.md` §5): the pack 58.82 MB of -m18's 60 (61,680,448 bytes, five parts of
12,336,090; F2's 58,361,452 in four), the giant's share 14.42 MiB of 15.0, the people's and creatures' 22.29 MiB of 23.0
(F2: 19.11 of 19.5), the page's download 74,209,148 bytes (F2: 70,890,152). His own files ship 3.34 MB.

**His draw calls and primitives** (the model alone, Xvfb with llvmpipe, 1920 x 1080, one sun; a probe placing
`WorldbreakerModel` at 60 m and a camera at 30 m height at each distance; the empty scene's own subtracted):

| Distance | Colour pass: draw calls / primitives | With the sun's shadow (four splits): draw calls / primitives |
| --- | --- | --- |
| 30 m, 45 m | 5 / 32,965 (most of him out of frame) | 35 / 168,803 - 171,225 |
| 70 m | 10 / 36,035 | 34 / 164,447 |
| 110 m, 200 m | 12 / 37,335 | 31 / 109,683; 21 / 72,730 |
| 400 m | 12 / 25,267 (the importer's LODs) | 12 / 25,267 (beyond the shadow) |

Twelve meshes (the body, six plates, the beard, the dressing, the wrap, the eyes, his heart's hollow; the bare heart and
its glow add two after the Sundering), one surface each: as F2's body (13 meshes standing, its four finger meshes two of
them). His triangles 40,215 (F2: 36,960). The fight's view is one titan, the giant and the arena (the Web check below:
draw calls p50 51, max 65 with him in view).

**The Web build beside him** (`node tools/web/world_check.mjs --config=tools/web/world_check_f3.json`: F1's 0.18 fixture -
a stage-10 giant at the Hornstone, him crouched at the Horns' foot -, Continue, the fast travel to the Hornstone's shrine
and loops 90-130 m from him outside his engage area; headless Chromium, software WebGL, `low`, 1280 x 720, nothing else
running): **OK**; Continue in 18.9 s, the travel in 8.6 s, 470.6 m in 65.3 s of game time, 5 stuck teleports (the loops
turn among the Hornstone's rocks), 0 streaming work (the chunks were loaded), at most 6 chunks, margin 286.2 m; **draw
calls p50 51 / p95 63 / max 65**; **renderer peak 1,517 MB** of the guard's 3,072 (a first run whose walk was 2 s short
of the config's then 45 s: 1,359 MB); 0 console errors. Page frames p50 983 ms, p99 1,767 ms on SwiftShader with a
60 m titan, the stage-10 giant and the cliffs filling the view (indicative only: no GPU; the engine's capped frame 133 ms);
the audio criterion not met on software WebGL (484 holes, all on the main thread). No run of the earlier body at the same
place exists to compare the peak with (the D gate's checks elsewhere peaked at 1,192-1,293 MB). (The check ran on the package's build
before its last two look changes - the hands' rest curl and a lighter albedo -, which change no mesh's size or map's
resolution.)

## G1: the Worldbreaker at 80 m (`docs/systems/G1.md`)

His body keeps F3's 24,000 triangles; his pieces 12,524 (11,608 in F3). The Web pack 59.00 MB of 60 (58.82), the
people's and creatures' share 22.46 MiB of 23.0. The towering framing's cost: five sphere sweeps a frame for the framing
it eases to, and a search of up to 50 framings (5 sweeps each) every 0.3 s while one is blocked - not measured on the
Web build (FOLLOWUPS "From G1"). His bigger size draws more of the screen at the fight's distances; the colour pass's
draw calls are F3's (the same meshes).

## G2: the framing's search bounded (`docs/systems/G2.md`)

The towering framing's search makes at most 40 sphere sweeps a frame (a longer search goes on in the next frames) and,
where no framing is clear, searches again every 0.3 s instead of every frame. Measured headless (`test_g2_camera`'s worst
case: walls round the giant, nothing clear, 300 frames): 2.9 sweeps and 0.20 ms a frame on average, at most 40 sweeps and
2.3 ms in one frame; G1's code in the same place 55 sweeps and 2.3 ms every frame. The way between framings adds two
sweeps a frame while the camera eases. The Web check beside him (`world_check_f3.json`, him asleep): OK, draw calls p50
51 / max 65, renderer peak 1,321 MB of 3,072 (F3: 1,517). The Web pack 59.01 MB of 60.

## H3: smooth motion and the crush (`docs/systems/H3.md`)

Frame cost and draw calls in the sandbox (stage 1, 1280 x 720, software rendering, llvmpipe; `tools/h3_jitter.gd --perf`,
200 frames, two runs each): smooth motion off 153.1 and 154.7 ms a frame on average (median 152.3 / 153.8, 95th
percentile 171.4 / 171.2), on 153.1 and 148.3 ms (median 152.7 / 146.8, 95th 171.2 / 168.2): the same within the runs'
spread; draw calls 164.3 a frame in all four. The interpolation itself is the engine's per opted-in body (a transform
blend a frame); the teleport watch reads each opted-in body's place once a tick, only while smooth motion is on.

Judder (per frame, how far the drawn giant strays from a steady move, RMS / largest, cm; headless, frames paced in real
time): stage 1 walking, 60 Hz 0.99 / 8.69 -> 0.01 / 0.01, 144 Hz 4.10 / 5.02 -> 0.00 / 0.01, Web-like frames
(19.8 +- 7.8 ms) 2.59 / 8.15 -> 0.01 / 0.01; stage 10 sprinting, 60 Hz 3.25 / 26.2 -> 0.09 / 0.92, 144 Hz 10.9 / 15.0 ->
0.07 / 0.43, Web-like 8.44 / 24.9 -> 0.01 / 0.04. The crush is a box query and a few footprints on a jump's landing
only. The Web pack 59.14 MB of 60 (H2: 59.12); the giant 14.39 MiB, the people 22.45 MiB, audio 9.54 MB (unchanged).

## LOOK6: the sun's shadows on `low`, the haze, the ground and the cliffs (`docs/systems/LOOK6.md`)

Back to back with `60fd547` (the commit before), software OpenGL (llvmpipe) under Xvfb, 640 x 360 (the walks and the
probes) and 1280 x 720 (the stills); every draw-call count below came out the same in both runs where two were made.
The cost is the sun's caster pass: one split draws the near casters once more (two splits twice).

`low`, the Web default:

| Measure | Before | After |
| --- | --- | --- |
| The Valley walk (`--scenario=valley_walk --walk-teleport`): draw calls p50 / p95 / max | 92 / 127 / 149 | 125 / 165 / 192 (+36 / +30 / +29 %) |
| The Valley walk: `cpu_render_ms` p50 (two runs each) | 33.3, 33.8 | 47.8, 46.6 |
| The Valley walk: `idle_ms` p50 (two runs each) | 6.7, 6.9 | 7.3, 7.0 |
| The static Valley (`tools/draw_call_probe.tscn --q=low`): the largest of 16 views | 91 | 123 (+35 %; every view +23 to +51 %, +32 on average) |
| The world walk (stage 6, the 50-point tour at 16 m/s, one run each, before the bean patch's trim below): draw calls p50 / p95 / max | 51 / 86 / 145 | 66 / 119 / 190 (+29 / +38 / +31 %) |
| The world walk: `cpu_render_ms` p50 / `idle_ms` p50 | 59.0 / 7.8 | 80.4 / 8.9 |
| The static world (`tests/support/world_draw_probe.gd`, 21 views): the largest view | 40 | 63 (without the shadows 40, unchanged) |

The giant's stills (1280 x 720, the HUD and the giant in view), draw calls before -> after: Giant's Hollow 111 -> 142,
the trail 82 -> 112, the Old Wood 107 -> 141, the fields 104 -> 127, the village 95 -> 136, the river 94 -> 126, a slope
52 -> 75, the wide view 103 -> 128 (`medium` the same before and after in every view); the world, the Kingsgate
shelf's four headings 53 / 41 / 33 / 37 -> 63 / 51 / 40 / 44 and Millford's 60 / 87 / 65 / 46 -> 72 / 109 / 86 / 62
(`medium` the same, but for Millford's second heading: 141 -> 129, the casters left out below).

`cpu_render_ms` under llvmpipe includes drawing the shadow map and the shaders on the CPU, so it rises more than a
GPU's would; the draw calls are the measure that carries over. `medium` (shadows already on, two splits): the static
Valley's 16 views and the medium Valley walk's draw calls are identical before and after (walk p50 / p95 / max 193 /
260 / 300); its `cpu_render_ms` p50 143.0 -> 155.3 (the noise in the ground and rock shaders, per pixel on the CPU).

Fewer casters (one split to 50 m, the Valley's eight still views, the casters switched off group by group): the
shadows with nothing casting cost 0-4 draw calls; the districts' merged boxes 7-13 a view, the props 5-15, the trees
3-9, the actors 1-8. No prop under 5 m costs a shadow draw call; without any prop the views save 4-15 and lose the
gates', the fences' and the fallen trees' shadows. 30 m instead of 50 m saves 2-11; 80 m costs 5-33 more; two splits
9-19 more. In the world the bean patch (21 small meshes) and the millpond's bank and lilies, all on the ground, no
longer cast: Millford's static view 59 -> 48. The rest of the world's increase is its chunks' scenery MultiMeshes and
props parts near the camera (the streaming code builds them; left as they are).

The level warm-up draws the level with the real sun, so the shadow and rock shader variants in view at load are
compiled behind the loading screen; a material first drawn later compiles its shadowed variant then.

The files: `valley_rock.gdshader` 2.3 KB (new); the ground, terrain and skyline shaders about 1.5 KB more in all.

Weapons in a hand no longer cast a shadow (`WeaponVisuals.build`; a club on the giant's shoulder smudged his back; a
rack's weapon still casts): the Valley's eight stills, before -> after, `low` 142 / 112 / 141 / 127 / 136 / 126 / 75 /
128 -> 141 / 111 / 140 / 126 / 135 / 125 / 74 / 127 (one draw call less a view), `medium` 194 / 169 / 235 / 216 / 244
/ 195 / 97 / 217 -> 192 / 167 / 232 / 214 / 242 / 193 / 95 / 215 (2-3 less); the world, Millford's four headings at
`low`, 72 / 109 / 86 / 62 -> 71 / 108 / 85 / 61. The stone and sky colour changes cost
nothing (`docs/systems/LOOK6.md`, section 6).

### LOOK6: the Web's 3D resolution cap (`max_3d_mp`)

The Web canvas is drawn at the screen's devicePixelRatio (2 gives 2,560 x 1,440 for a 1,280 x 720 page: 3.69
megapixels, four times the pixels). The presets now cap the 3D view on the Web (`Viewport.scaling_3d_scale`, bilinear;
the UI keeps the whole canvas): `low` 1.5 megapixels (0.63 of 2,560 x 1,440: 1,612 x 907, 40 % of the pixels; 0.85 of
1,920 x 1,080; 1.0 up to 1,600 x 900), `medium` 2.3 (0.78 of 2,560 x 1,440). The Valley's still views, `low`, the Web
forced on, back to back with `60fd547`, two runs each (llvmpipe; frame / render ms, the mean of the views; the draw
calls are the same capped or not):

| The canvas | Before | After, uncapped | After, capped |
| --- | --- | --- | --- |
| 2,560 x 1,440, 8 views | 268 / 209 | 323 / 263 | 229 / 169 (-15 / -19 % against before) |
| 1,920 x 1,080, 4 views | 152 / 113 | 200 / 155 | 179 / 136 (+17 / +21 %) |
| 1,280 x 720, 4 views | 135 / 96 | 166 / 126 | the same (no cap; +24 / +31 %) |
| `medium`, 2,560 x 1,440, 8 views | 877 / 828 | 879 / 822 | 658 / 602 (-25 / -27 %) |

At devicePixelRatio 2 the cap more than pays for LOOK6's shadows and shaders; at 1.5 it pays back about 40 % of them;
at 1 they cost what the table above says. How the cap works, and what a still at devicePixelRatio 2 showed:
`docs/systems/LOOK6.md`, section 5.

## Smoothness after the titans' bodies (2026-12-08)

The owner: the Web build "doesn't seem to be running smooth" (desktop Chromium, `low`). Measured in the container
(4 CPUs shared with another package's Godot and Xvfb runs, load 2-7 through the session: every pair below ran back to
back and alternated, ABBA) against 540b71e, the code before the nine titans' own bodies and the four gear sets, and on
the Web build.

**No regression from the titans' bodies or the gear sets.** Headless with the rigs built (`--skin`), `low`, 60 fps
fixed, two runs of each, alternated:

| Run | `cpu_tick_ms` p50 / p95 / p99 / max | `idle_ms` p50 / p95 / p99 / max |
| --- | --- | --- |
| Valley walk, 60fd547 | 2.03 / 6.27 / 8.29 / 54.2; 2.28 / 5.22 / 8.22 / 36.1 | 3.93 / 7.91 / 12.2 / 50.8; 4.59 / 8.63 / 13.8 / 120.4 |
| Valley walk, 540b71e | 2.03 / 5.53 / 7.80 / 39.3; 2.19 / 5.32 / 8.35 / 72.0 | 3.96 / 7.61 / 11.7 / 64.1; 4.32 / 8.47 / 12.9 / 62.6 |
| World walk (a new game, 397.5 m, 4 region changes), 60fd547 | 1.59 / 3.54 / 5.47 / 15.2; 1.63 / 4.47 / 7.35 / 14.0 | 4.59 / 9.32 / **102.5** / 148.5; 4.55 / 8.97 / **107.3** / 128.5 |
| World walk, 540b71e | 1.51 / 3.11 / 4.90 / 18.2; 1.62 / 3.96 / 7.75 / 39.6 | 4.46 / 7.75 / **98.3** / 150.8; 4.60 / 9.10 / **101.5** / 159.2 |

The world walk's frame step was long in both: 97 of its 2,955 frames took 60-175 ms, every 30th frame.

**The stall: the compass's quest marks (fixed).** Those frames were all `HudCompass._process`, which recomputes
`QuestMarks.world_marks()` every 30 frames (H6): in the open world 39-77 ms a call (headless, debug), in the Valley 2-5
ms - which is why the Valley's numbers never showed it. Each person's conversation tried every waiting quest's
condition under every choice's effects, over 1,700 evaluations a call. Now the waiting quests are worked out once a
call and shared, a conversation's answer is shared by the people who have it, a choice that sets no flag and no item
is skipped, and a choice's effects are tried only on the quests whose condition reads a flag they set
(`QuestConditions.reads()`), about a dozen evaluations a call. The marks are the same: every conversation's mark and
the world's marks were identical before and after in ten saves (both new games, the Valley, the Aldmere shrine, the
Last Hearth, the Cinder Road, the Worldbreaker awake, the campaign complete, a mixed world). The FPS1 readout showed
the stall as its "slowest" frame (one every half second, so always in its two seconds) while the frame rate hardly
moved.

| Measure (back to back, alternated) | Before | After |
| --- | --- | --- |
| `world_marks()`, median of 9 calls, two rounds: the open world (a new game) | 58.9; 77.4 ms | **6.6; 6.8 ms** |
| the same, the Aldmere fixture / the Cinder Road fixture | 56.7; 54.5 / 61.1; 48.2 ms | 6.5; 10.2 / 10.2; 8.3 ms |
| the same, the Valley (a new game) | 4.0; 4.4 ms | 2.6; 2.8 ms |
| World walk headless (as above), four runs: `idle_ms` p50 / p95 | 3.66-4.20 / 7.2-9.0 | 3.91-4.37 / 6.8-8.8 |
| the same, `idle_ms` p99 / max | **72.5-92.7 / 122.6-166.1** | **16.3-18.2 / 32.5-38.6** |
| the same, `idle_ms` mean; `cpu_tick_ms` p95 | 6.22-6.97; 2.67-5.27 | 4.50-4.85; 2.87-5.12 |
| Web build, `world_check.json`'s route at 640 x 360 (software WebGL), two runs: the engine's `idle_ms` p95 / p99 / max | 52.8 / 148.8 / 225.9; 47.6 / 146.2 / 267.7 | 36.5 / 65.0 / 124.2; 41.3 / 68.4 / 124.5 |

What is left in the world walk's slow frames: the compass's recompute (now about 7-13 ms every 30th frame headless),
the streamer's work frames (a props part, up to 35 ms) and once an audio voice (16 ms). The quest giver marks over the
people near the giant (every 15 frames) cost 0.3-2.4 ms in the same saves; a checkpoint save 2.2-4 ms (8 KB), the same
on 540b71e. On software WebGL the page's own frames are 317-333 ms at the median either way, so they do not show the
difference; the engine's `idle_ms` does.

**A titan coming into view, and a gear set put on (not changed).** When a titan spawns his own body's files load
(TitanBody.read: the director preloads the encounter's scene, not what the model loads in its build) and when he is
first drawn the GL makes his shaders' programs. Xvfb with llvmpipe at 640 x 360, each titan built hidden, then shown
(the first frame he is drawn, over the frames after it), twice in one process:
  - with Mesa's own shader cache warm (as a browser's program cache would be on a second visit), two runs each,
    alternated - 60fd547: the Stoneback 266 / 237 ms (the first to draw the shared `storm_body` shaders), the
    Stormcaller 117 / 197, the Hollow 269 / 273, the others 34-160; 540b71e: the Frostbound 121 / 169, the Hollow
    200 / 287, the Worldbreaker 183 / 160, the others at most 96; the second time at most about 100 ms on both;
  - with the cache off (60fd547, two runs): 1.2-6.3 s the first time (the Hollow 5.7 / 6.0 s, the Stoneback 3.4 /
    3.3 s), and **again 1.3-3.6 s each time a titan is built anew** in the same process - the programs are made
    again for each new model (the Cinder Titan aside: the probe's camera did not frame him). (A probe keeping his
    Shader resources loaded between the two seemed not to change that; it never kept them - its option was not read.
    Kept, they do: "A titan's first sight" below.)
His build: 28-76 ms with his own body (540b71e: 12-44); the Hollow's and the Worldbreaker's 0.58-1.23 s the first time
in both (their scenes and maps load in the build). On the Web build, `world_check_e2.json` (the Cinder Titan comes
into his 220 m range): one frame of **6.8 s** with 24 programs made at once and one of 5.6 s after it (540b71e: 5.0 s
with 18, then 4.3 s); on the walk's second approach 2.4 s with 6 programs - software WebGL's compiler, indicative
only; the rest of the walk p50 567 / p95 1,017 ms (533 / 1,083). A gear set put on through the inventory's path
(Armour.equip, refresh_player): 18-57 ms to put the four pieces on, then a first frame of 0.75-1.4 s with the cache
off every time a set goes on (0.24-0.87 s with it warm) - in the menu where it is worn, not in play. (Both changed
since: "A titan's first sight" below.)

**Loading and the download.** Play to the title 23.4 s (540b71e 22.6 s), Continue to play 45.5-55.5 s (50.8 s) on
software WebGL; the pack 135.39 MB shipped (540b71e: 68.03 MB) - twice the download, once.

**On the owner's machine (not measured here).** The Web canvas draws at the screen's pixel ratio (`allow_hidpi` and
the canvas resize policy): at 1280 x 720 CSS pixels and a ratio of 2 the canvas is 2,560 x 1,440 (measured in
Chromium) - four times the pixels at the same preset, on a laptop's GPU likely the steady limit. FPS1's two numbers
tell the cases apart: a steady rate below 60 with a "slowest" near its frame time is the GPU or the pixel ratio; 60
with a "slowest" of 100 ms or more every few seconds was this stall (or now a titan's first sight, a region's
streaming); a rate between 30 and 60 with a "slowest" of about 33 ms is frames just missing the display's refresh
(the browser shows each one at the next refresh).

## A titan's first sight (2026-12-08)

The section above left a titan's first frame in view making his shaders' GL programs: 1.6-8.3 s on a software GPU
without a shader cache, frames of 5-6.8 s on the Web build as the Cinder Titan spawned, and again 1.7-3.6 s each time
a titan was built anew in the same process. Measured in the container as above (4 CPUs shared with another package's
Godot runs, load 2-9 through these runs, which is the noise in every time below), Xvfb with llvmpipe at 640 x 360 and
Mesa's own shader cache off (`MESA_SHADER_CACHE_DISABLE=true`: each process compiles as a first visit does; a fresh
user directory, so Godot's own program cache is empty too), pairs back to back and alternated; the Web build at 640 x
360 on software WebGL (SwiftShader), with no native run beside it.

**Why a titan compiled again (fixed).** Godot's GLES3 programs belong to the `Shader` resource. Each titan's model made
its `ShaderMaterial`s with `load(path)`, and `load()` returns the cached `Shader` only while something still holds it:
when the last titan drawing with a shader was freed (his encounter despawned, a fight over), his materials went and the
`Shader` with them, and the next titan built - the next of his kind, or the same one met again - loaded a new `Shader`
whose programs were made again in his first frame in view. Not a Shader made per build (his materials are, which
costs nothing), nor a different variant per build: the same file loaded anew. `TitanBody.kept_shader` now loads each
titan shader once a session and keeps it; the nine models take theirs through it, with the same parameters, so the
look is the same. The second build's first frame (each titan built hidden, shown, freed, then built and shown again in
the same process; two runs each; the steady frames 170-300 ms throughout):

| Titan | Before | After |
| --- | --- | --- |
| Stoneback | 1,782 / 2,178 ms | 216 / 228 ms |
| Ogre King | 1,829 / 2,518 | 225 / 228 |
| Rootwarden | 1,752 / 1,944 | 210 / 248 |
| Bastion Titan | 2,012 / 1,729 | 156 / 212 |
| Frostbound Titan | 2,147 / 2,088 | 250 / 199 |
| Stormcaller | 2,721 / 2,719 | 232 / 180 |
| Cinder Titan | 3,110 / 3,626 | 267 / 152 |
| Hollow Titan | 3,363 / 3,406 | 296 / 186 |
| Worldbreaker | 2,448 / 3,434 | 186 / 265 |

The first build in a process is cheaper too where titans share a shader (in that order): before, the Stoneback 3,271 /
3,439 ms, the Ogre King 1,570 / 1,970, the Rootwarden 1,600 / 2,283, the Bastion 1,981 / 2,095, the Frostbound 1,607 /
1,555, the Stormcaller 2,925 / 3,050, the Cinder 7,876 / 8,272, the Hollow 4,874 / 5,080, the Worldbreaker 2,378 /
2,581; after, the Ogre King, the Rootwarden, the Bastion and the Frostbound 203-321 ms (the programs the Stoneback's
shaders made serve them), the Stormcaller 975 / 1,123, the Worldbreaker 1,039 / 1,470, and the Stoneback (3,222 /
3,700), the Cinder (8,613 / 8,782) and the Hollow (5,449 / 5,567) still their own first compile. On the Web the walk's
second approach to the Cinder Titan (below) made his programs again before (8-10 programs, frames of 1.1-3.3 s) and
makes one now.

The giant's gear had the same cause: `GiantLook.piece_material` loaded the two piece shaders anew whenever a set went
on after the giant had worn none, and keeps them now. Each of the four generated sets put on through the inventory's
path (Armour.equip), its first frame, then the same again in the same process; two runs each, the steady frames
170-260 ms:

| Set | Before, first time | Before, again | After, first time | After, again |
| --- | --- | --- | --- | --- |
| Wayfarer | 912 / 1,155 ms | 971 / 880 | 1,401 / 951 | 263 / 385 |
| Tanner | 847 / 902 | 719 / 831 | 340 / 334 | 297 / 407 |
| Bonewright | 1,103 / 716 | 806 / 682 | 750 / 410 | 309 / 353 |
| Plate | 1,532 / 1,277 | 1,296 / 1,015 | 953 / 793 | 260 / 281 |

**Warming the titans (TitanWarmUp).** As PeopleWarmUp warms the people: each titan's model, built as his rig builds
it, shrunk to a few centimetres (0.0005, his lights' reach with him) and stood inside the giant's body - hidden by it,
its shadow inside his - is drawn three frames under the level's own lights, fog and shadows, then freed; his programs
stay, as his shaders are kept. Only the titans the level can show (`EncounterDirector.showable_spawns`): in the Valley
the Ogre King until he falls; in the world each titan whose encounter is not cleared and whose flags allow him now -
six at the start, the Stormcaller from act two, the Worldbreaker once he wakes, none already fought - looked at again
as the flags change. Never without a display, and each once a process.

Behind the loading screen (`Main.hold_until_drawn`, beside PeopleWarmUp) only the titans whose ground loads with the
level: the Valley's Ogre King, and in the world a titan whose encounter's chunk is within the streamer's load ring of
the giant's. **Every other titan in the world is warmed in play, as his chunk starts streaming in** (the giant comes
within the load ring of it), one titan a look (every 0.5 s), shown a shader at a time - one more each frame - so a
frame makes one shader's programs, not a titan's. His encounter runs on a loaded chunk only and with the giant within
its reach (160-300 m), and the giant is a chunk (256 m) or more from it as the chunk starts streaming, so the chunk's
whole load lies between the warm-up and the first frame he can be seen in. The look in play walks the director's
encounters: 0.45 ms every half second natively (at most 1.2 ms). A level that loads beside a titan's ground pays for
him behind its loading screen, as he can be seen at once.

Why not behind the loading screen: there it cost far more than the 2 s allowed, natively and on the Web, for a Continue
at the Breach-top (E2's Cinder Road fixture, two chunks from the Cinder Titan's):

| Continue at the Breach-top | Time to control | Its programs' frames |
| --- | --- | --- |
| native, before (kept shaders only; four runs) | 34.4 / 31.7 / 34.7 / 40.3 s | the loading screen's frame 7.0-8.2 s |
| native, the six titans at load | 44.9 / 48.4 s | 22.7 / 22.9 s |
| native, those within the load ring and one: the Cinder Titan | 41.8 / 55.7 s | 16.6 / 17.2 s |
| Web build, the Cinder Titan at load | 40.4 s (31.6 s without him, at the same load) | 59 programs in one frame of 8.0 s, then 5.4 s (without him: 26 programs, 3.3 s, then 3.4 s) |
| native, as committed (nothing to warm at load there) | 31.2 / 30.8 s (before, the same pairs: 31.4 / 32.3 s) | 6.9 / 6.8 s (6.8 / 7.1 s) |
| Web build, as committed | 81.0 / 152.6 s (before: 96.1 / 24.1 s: the Web runs' Continue swings with the machine's load and disk) | 43 / 63 programs, at most 26 in a frame (before: 43 / 36, at most 26 / 30; the count varies between runs of one build with what is in view as the world loads) |

A New Game in the Valley warms the Ogre King at load: natively 35.3 / 34.4 s to control against 33.8 / 33.6 s (+0.8 to
+1.5 s); on the Web build Play to control 36.2 / 31.0 s against 35.5 / 39.4 s (a noise of 4 s), the frame with his
programs 30 programs in 3.3 / 2.3 s where it had 12 in 1.3 / 1.7 s (+0.5 to +2.0 s). About the 2 s, and the Valley is
not streamed: kept at load.

**The Cinder Titan on the Web (`world_check_e2.json`).** The walk is the same 695 frames in each run, so its frames
line up (each run's median frame in brackets; the frames' times swing with the machine's load, the programs and the
time in the GL's compile calls do not):

| Walk frames | Before (2 runs: p50 583 / 933 ms) | After (2 runs: p50 600 / 900 ms) |
| --- | --- | --- |
| #189-195, the Cinder Titan spawns (in his 220 m) | **5,066 ms**, 24 programs (2.0 s in compile calls), then 3,433 and 2,666 ms; **3,766 ms**, 24 programs (1.7 s), then 4,049 and 2,533 ms | 2,283 ms, 1 program (0.06 s), among frames of 0.9-1.9 s; 1,466 ms, 1 program (0.07 s) |
| #61-70, his chunk starts streaming in | 0.9-1.7 s, 6 + 5 programs (the region's own); 0.7 s, 9 | 0.7-2.9 s, 51 programs over six frames (0.14-0.63 s of compile calls each); 1.1-4.7 s, 43 over seven (0.15-0.46 s) |
| #454-458, the second approach | 10 programs, 1.5 + 1.1 s; 8, 3.3 + 3.0 s (his programs made again) | 1 program (one run 12 + 3 there, 1.1 + 1.0 s) |
| The walk's worst frame | 5,066 / 4,767 ms | 4,883 / 5,333 ms (frames with no program: the machine's load 6.7-7.8 then) |

The spawn's stall is gone and the second approach's too; his programs are made where his chunk starts streaming in, a
shader a frame (all at once there - a variant measured once - was one frame of **6.8 s with 39 programs**, then 4.5 s,
at a p50 of 300 ms). The warm-up draws him close by, so it makes more programs than his spawn at 220 m did (his shadow's
among them), and on this software WebGL six or seven frames of 5-13 programs are still 1-5 s each: a hitch spread
over the chunk's streaming rather than one stall in his sight. Natively, warmed where the giant stands in play, the
frame he is first drawn in all at once (his build included) was the Stoneback 3,321 ms, the Stormcaller 1,391, the
Hollow 5,645 (781 of them his build: his maps load), the Worldbreaker 2,185 (1,065 his build) and the others 261-314
ms (their programs made already); a shader at a time, as committed (two runs, steady frames 175-205 ms), the worst
frame of each: the Stoneback 1,528 / 1,321 ms (three frames of 1.0-1.5 s), the Stormcaller 1,146 / 1,086, the Cinder
3,085 / 3,305 (his first shader; then five frames of 0.6-1.7 s; all at once 8.6-8.8 s, above), the Hollow 1,843 /
1,996 (his build in it; then 0.6-1.8 s), the Worldbreaker 1,448 / 973, the others a steady frame.

**The gear sets are not warmed.** A set's first frame is once a session now (0.3-1.4 s on this driver), in the
inventory where it is put on, not in play; warming the four would draw them on the giant's skeleton behind every
loading screen, about 2.5-3.4 s of first frames on this driver (their first-time frames above, together), for a
once-a-session frame in a menu - not cheap. (Since: "The gear's first wear" below - one piece of each of their three
shaders, not the four sets.)

The HiDPI canvas and the render scale are not touched here.

## The gear's first wear (GEAR1, `docs/systems/GEAR1.md`)

The first time a set was put on, its shaders' programs were made in that frame, in the world and again in the
inventory's preview. Three shaders draw the gear the giant's own look does not: the worn parts of two sides
(`giant_piece`), of one side (`giant_piece_one_sided`, the Plate set) and the armour sets' forged plates
(`giant_plate`). `GearWarmUp` draws one piece of each, shrunk inside the giant's body, behind the loading screen
(`Main.hold_until_drawn`, once a process), and the title's warm-up wears the same pieces (`GearWarmUp.look`). Not the
four sets as above: one small piece a shader, so the cost is three shaders' programs, not four sets' files.

The title's warm-up also drew without MSAA while the preview draws with 2x natively (none on the Web), and the
renderer made every shader of the preview again for it. It now draws its first studio frame with the preview's MSAA
(`GiantPreview.viewport_msaa()`), its second without (the creator's thumbnail tiles), and the level's light with the
preview's again.

Xvfb, llvmpipe at 640 x 360, Mesa's shader cache off; a Valley New Game, then each set put on through the inventory's
path and in a `GiantPreview` as the inventory makes it; the first frame over the median of the frames before it:

| | Before (fde89a2) | After |
| --- | --- | --- |
| In the world: Wayfarer / Tanner's / Bonewright / Plate / Iron | +990 / +49 / +76 / +615 / +1,140 ms | +74 / +86 / +65 / +31 / +59 ms |
| In the preview: Wayfarer / Tanner's / Bonewright / Plate / Iron | +532 / -3 / +37 / +424 / +616 ms | +73 / -2 / +49 / -30 / +2 ms |
| A preview after the title's warm-up alone: its first two frames | 134 + 2,628 ms | 113 + 127 ms |
| Start to control, New Game | 35.4 s | 33.7 s (noise) |

The world's rows include the equip call (12-26 ms); a set whose files were not in the disk's cache read them in that
call the first time (Tanner's 664 ms in a run just after the machine started, 25 ms after). The loading screen's warm
frames are cut at `WARM_LIMIT_S` on this driver before and after alike (one frame of three); a start without the
title draws two of the preview warm-up's four frames there (the studio light both ways).

