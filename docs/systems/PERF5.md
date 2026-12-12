# PERF5 — Far places sleep

A package on `pkg/perf5` from `032ebce` (after HOME3). Goal: the game's logic far from the giant goes to sleep and
wakes before he gets there - the useful part of a game of zones, without its loading screens or borders. Nothing may
pop, freeze in view or behave differently. Nothing under `assets/creatures/` was touched. No save format change: a
sleeping thing keeps everything a save writes, and old saves load as before. No new setting.

## 1. How it was measured

The PERF4 method: a probe (`-s` script, not in the repository) boots the world natively and headless at a spot
(`--new-game --start=<checkpoint>`, `--tp=x,z` for a spot between, or `--continue` on a copy of a save), with the
people's skinned layers on, waits for the loading gate and 300 frames of settling, then over 600-900 uncapped frames
measures the frame interval and the main thread's CPU time. Its attribution mode takes over every scripted node's
`_process` / `_physics_process` and replays `Sim.step` itself, timing each script, actor kind and Sim hook, keyed by
the node's flat distance from the giant (bands: under 60, 120, 240, 480 m, beyond 480 m, no position). Before and
after: the base commit's tree beside the worktree, run in turns (base, current, base, current) at each spot.

The browser runs the same scripts 3-5x slower on its one thread, and at 30 frames a second it runs two Sim ticks a
frame, so every millisecond of Sim work counts twice there.

## 2. What still worked far from the giant

Most of the far world already rested before this package: the chunk streamer keeps only the chunks within one of
the giant's (256 m chunks, unloaded beyond three), the encounter director spawns an encounter's foes only within its
activation radius (90-160 m for most) and takes them away beyond its deactivation radius (160-400 m), road life builds
its walkers within 330 m, and the people beyond view are instanced or dormant. What was still at work far away
(attribution, Millford's checkpoint and the other spots, the base commit):

| kind | where | cost natively | done here |
|---|---|---|---|
| the world's feats (`giant_feat`, 21) | everywhere, 15 of them beyond 480 m at Millford | a physics step each frame, 0.05-0.08 ms in all | sleep |
| the flocks (`food_source`, 3) | the pastures | a physics step each frame, 0.08-0.11 ms in all | sleep |
| the encounter director's half-second update | 79 encounters, most far away | 0.07-0.13 ms a tick, most of it the half-second update (about 2 ms at Millford) | far encounters passed over |
| a sleeping titan's sight (late game, Worldbreaker asleep) | his grove | 0.24 ms a tick | worked out on the ticks it is used |
| CPU particles (the forges' fire and embers, the beanstalk site's rain and flames, chimney smoke, a fallen titan's glint) | each forge, site and town | a few hundredths of a ms each natively | a quarter of the rate far away |
| the forge's and the waystones' looks (`_process`) | each forge and stone | a few µs each | sleep |
| the titan near Millford (240-480 m) | his territory | 0.10 ms actor + 0.09 ms rig | stays awake |
| the siege engines (mid game, up to 480 m) | the besieged walls | 0.14 ms a tick | stay awake |
| the beanstalk site and the home site (`_process`) | their landmarks | 0.04 and 0.007 ms | stay awake |

So the far world was not where most of the frame went: at Millford the far part (beyond 240 m) was about 0.3-0.4 ms
of a frame of about 4.5 ms natively, the director's update included. The frame is the giant, his rig, the people
near him, the HUD and the Sim's near work (section 6).

## 3. The rule

`scripts/world/far_sleep.gd` (`FarSleep`, a runtime node of the world level, in the Sim's PRE_ACTORS phase before the
encounter director):

* A sleeper is **awake within 320 m** of the giant (flat distance) **times the square root of his distance scale**
  (the people's pose distances use the same factor: 1 at his first size, about 2.3 full grown), and goes to **sleep
  only beyond 1.25 times that**. Between the two it keeps what it was, so nothing flickers at the edge: at the first
  size it wakes at 320 m and sleeps at 400 m; full grown it wakes at about 730 m and sleeps at about 910 m.
* 320 m lies beyond the farthest scenery the presets draw (220 m at low, 300 m at medium): whatever sleeps is out of
  sight or a speck, and a sleeper ahead of the giant is awake at least 20 m before it can show.
* Every 10 ticks it looks where the giant is; once he has moved 8 m since the last check (a step, a fast travel, a
  load) or every 60 ticks while he stands, it measures each sleeper. He walks at most about 11 m a second: between two
  looks he covers under 2 m, far less than the 80 m or more of the margin. Its own cost is about 0.004 ms a tick.
* A sleeper may **hold itself awake** when it would fall asleep (a feat that runs, a sheep on her way home, a beam
  still fading) and one that must act while asleep **wakes itself** (a waystone whose state changed far off).
* On waking a sleeper is told **how long it slept** (Sim time, so a pause is not slept) and catches up: a feat's and
  a flock's clocks move on by that much; a flock's regrowth already follows the Sim's clock.
* A distant **particle system** keeps running at 15 frames a second (its `fixed_fps`) instead of every frame: its
  particles still move and still emit, nothing freezes. A system whose particles spread over a town (the chimney
  smoke) is measured to the edge of its spread.

### What sleeps

* **The world's feats** (`giant_feat.gd`): the physics step stops; the clock catches up on waking, the shown state is
  set again and the feat is set on the ground if it was not yet. A late site (its own rules build its props within
  420 m and hide them beyond 520 m) has its own base of 580 m, so it sleeps only well beyond where it hides them and
  wakes before it builds them. A feat that runs, is the active one, is cheering, or has a target toppled or scattered
  stays awake.
* **The flocks** (`food_source.gd`): the physics step stops, the ring hides; a frightened sheep or one not back home
  keeps the flock awake.
* **The forge's look and the waystones' looks** (`forge_look.gd`, `waystone_look.gd`): their `_process` stops; a
  stone whose state changes wakes and fades its beam in, and sleeps again once the beam is done.
* **Particles at a quarter rate**: the forges' smoke and embers, Jack's fires and rain at the beanstalk site, the
  towns' chimney smoke, a fallen titan's glint.
* **Far encounters in the director**: an encounter dormant beyond its activation radius (or cleared) with no member
  in the world and no forced activation asked is passed over by the half-second update; every step of the update
  would leave it as it is. The giant entering its radius, a forced activation (a quest event) or a spawn brings it
  back at once. The budget counts skip such encounters (no member has a body to count).

### What stays awake (the must-stay-awake list)

Not sleepers, by design: the titans (awake, asleep in their groves or hunting), chasing foes and the encounters'
members (they rest by their encounter's own radii, as before), the quests and their timers and objectives (including
a far quest event: a forced activation is never passed over), escorts and followers, carried or held things,
projectiles in flight, the weather and the day, the siege engines (they may bombard a wall the giant is not near),
road life (it already sleeps by its own distances: built within 330 m, freed beyond 450 m), the beanstalk site and the
home site (landmarks whose looks are seen from far away; only their particles slow), the settlements' watch, the
shrine, discovery and every other Sim hook, and anything a save keeps. A source scan in the tests checks that only
the four sleeper scripts join the sleepers' group.

## 4. The town's frame

* **The director's half-second update** (`encounter_director.gd`): besides passing over far encounters, a titan's
  reserved seat reads its record's `reserve_seat` once (it was asked of the record for every encounter every update),
  and room in the budget is made for a reserved unit only while one is still to come - not in the world, not killed,
  a formation member or one that counts (that is when `p34_make_room` can do anything; it counted every member of the
  world each time). The update went from about 2 ms to about 0.7 ms natively at Millford, every 30 ticks.
* **A sleeping titan's sight** (`titan_territory.gd`): asleep (B3) and already seen, he only marks his grove found
  again every 60th tick; his line of sight over the ground is now worked out only on those ticks (0.24 to 0.016 ms a
  tick in a late save near the Worldbreaker's grove).

## 5. Before and after

Native, headless; base (`032ebce`) and current run in turns, two pairs a spot, 900 frames after 300 of settling, the
people's skinned layers on (frame ms mean / p50 / p95, main-thread CPU ms per frame; the same people and foes on both
sides).

| spot (people skinned / instanced, foes) | before (032ebce), two runs | after, two runs | change of the means |
|---|---|---|---:|
| Millford, the checkpoint (10 / 1, 3) | 4.65 / 4.45 / 7.07, 4.41 and 4.52 / 4.30 / 6.88, 4.29 | 4.27 / 4.10 / 6.08, 4.11 and 5.01 / 4.80 / 7.15, 4.82 | +1 % (noise) |
| Millford, the market (-306, 705; 8 / 8, 7) | 3.91 / 3.71 / 5.48, 3.77 and 3.77 / 3.57 / 5.20, 3.63 | 3.76 / 3.54 / 5.29, 3.61 and 3.75 / 3.56 / 5.32, 3.66 | -2 % |
| Brannock, the checkpoint (12 / 5, 8) | 4.12 / 3.91 / 5.62, 4.02 and 4.61 / 4.50 / 6.70, 4.48 | 3.99 / 3.75 / 5.55, 3.92 and 4.31 / 4.11 / 6.31, 4.16 | -5 % |
| a quiet spot, Shepherd's Watch (4 / 0, 4) | 4.65 / 4.48 / 6.62, 4.50 and 4.16 / 3.96 / 5.95, 4.10 | 4.55 / 4.33 / 6.95, 4.46 and 4.24 / 4.06 / 6.36, 4.17 | 0 % |
| between the towns (-120, 590; 8 / 0, 8) | 5.17 / 4.85 / 7.78, 5.00 and 4.52 / 4.29 / 6.85, 4.41 | 4.02 / 3.88 / 6.19, 3.94 and 4.45 / 4.23 / 6.78, 4.30 | -13 % |
| late game, the hall (Worldbreaker asleep; 0 / 0, 1) | 5.88 / 4.90 / 10.40, 5.69 and 5.54 / 4.72 / 10.02, 5.33 | 5.13 / 4.30 / 9.53, 4.93 and 5.24 / 4.43 / 9.80, 5.06 | -9 % |
| mid game, a siege save (0 / 0, 0) | 3.75 / 3.36 / 6.73, 3.70 and 3.97 / 3.57 / 6.77, 3.90 | 3.48 / 3.09 / 6.14, 3.43 and 3.46 / 3.10 / 5.78, 3.37 | -10 % |

The machine's load moves one run by up to 0.5 ms (Millford's checkpoint: 4.27 and 5.01 ms for the same tree), so
in the towns the change is within the noise; the clearer gains are where the far work was a larger share (between
the towns, the late and mid saves). The scripts' own time, from the attribution mode (the same runs in turns, sums
of the timed scripts per frame and of the Sim per tick), is the steadier measure:

| spot | physics scripts, ms a frame (feats + flocks) | the director, ms a tick | a sleeping titan's sight, ms a tick | the Sim, ms a tick |
|---|---|---|---|---|
| Millford, the checkpoint | 0.140 to 0.118 (0.122 to 0.096) | 0.126 to 0.078 | - | 1.336 to 1.329 |
| between the towns | 0.144 to 0.126 (0.126 to 0.108) | 0.114 to 0.085 | - | 1.303 to 1.298 |
| a quiet spot, Shepherd's Watch | 0.171 to 0.041 (0.149 to 0.021) | 0.134 to 0.082 | - | 1.540 to 1.312 |
| late game, the hall | 0.402 to 0.279 (0.186 to 0.090) | 0.086 to 0.035 | 0.243 to 0.016 | 1.188 to 0.826 |
| mid game, a siege save | 0.149 to 0.050 (0.130 to 0.033) | 0.065 to 0.026 | - | 1.112 to 0.995 |

FarSleep's own hook costs 0.004-0.005 ms a tick. The flocks and feats near the giant (at Millford two flocks and six
feats stayed awake) stay awake, so a town keeps most of its own physics work. The processed scripts' totals
(2.0-3.1 ms a frame) moved by a few tenths both ways from run to run, the people's and the giant's rigs with them
(work not touched here), so they are the machine's load, not this package; the Sim's totals carry the same noise
(at Shepherd's Watch the soldiers' share alone moved from 0.34 to 0.27 ms a tick). Counting only what this package
changed: in the browser (3-5x, two ticks a frame) the late save's 0.28 ms a tick less (the titan's sight and the
director) is roughly 1.7-2.8 ms of a frame; Millford's 0.05 ms a tick in the director and 0.02 ms a frame in physics
roughly 0.4-0.6 ms; a quiet spot's 0.05 ms a tick and 0.13 ms a frame roughly 0.7-1.2 ms.

## 6. What dominates now

Natively at Millford's checkpoint, per frame (process) or per tick (Sim), after the package: the giant's actor 0.31
(his movement 0.09, his grab 0.04), the giant's skinned rig 0.26, the people's rigs 0.42 for 10 skinned people, the
HUD about 1.0 in all (the HUD 0.19, the compass 0.18, the place marker 0.14, the objective marker 0.14, the aim
indicator 0.09, the quest-giver marks 0.09, the tracker 0.07, the XP bar 0.04), the titan 0.19 (actor and rig), the
camera 0.08, the soldiers 0.11 and the civilians 0.13 a tick; the quests' evaluation (about 1.4 ms every 20 ticks)
and the settlements' watch poll (about 0.5 ms every 30 ticks). It is spread thinly; none of it is far away.

## 7. Tests

* New `tests/integration/test_perf5.gd`: the rule and its margin; the distance following the giant's growth; the
  wake distance beyond every preset's scenery distance, and a walk at full speed waking a sleeper before it can show;
  a sleeper told how long it slept; no flicker at the edge; a sleeper holding itself awake, the switch, waking an awake
  node; a running feat and a feat with a toppled target staying awake, a feat's physics step off and on, the late
  feats' own distance; a frightened or wandering flock staying awake, and what was eaten growing back while asleep; a
  far waystone fading its beam in after a state change, then sleeping again; far particles at 15 frames a second and
  their own rate back near, the spread of the chimney smoke; the source scan of the sleepers; and the director
  passing over a far encounter, a forced activation (a quest's far event) still activating it, a spawn clearing the
  mark, the counts, and the giant entering its radius activating it.
* No existing test's expectation changed.

## 8. Known limits

* The far world was already mostly asleep: the gain here is a few tenths of a millisecond natively, more in the
  browser (3-5x, Sim work twice a frame). The frame's bulk is near the giant and spread thinly (section 6).
* The siege engines and the titans stay awake at any distance their own rules keep them; a siege far away still costs
  about 0.14 ms a tick.
* The quests' evaluation, the settlements' watch poll and the HUD's widgets were not changed here.
* After a fast travel or a load a sleeper at the new spot wakes at the next look, within 10 ticks (a sixth of a
  second).
