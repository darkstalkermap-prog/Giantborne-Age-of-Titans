# PERF6 — The work around the giant

A package on `pkg/perf6` from `af473cb`. Goal: less main-thread work right around the giant (the HUD, the quests,
the settlements, the encounter director, the rigs) and no frame much longer than the rest because a periodic job
of the game's logic fell on it. Nothing may look or behave differently. Nothing under `assets/creatures/` was
touched. No save format change, no new setting, no engine change.

## 1. How it was measured

The PERF4/PERF5 method: a probe (a `-s` script, not in the repository) boots the world natively and headless at a
spot (`--new-game --start=<checkpoint>`, `--tp=x,z` for a spot between, or `--continue` on a copy of a save), with the
people's skinned layers on, waits for the loading gate and 300 frames of settling, then measures 600-900 uncapped
frames: the frame interval (mean, p50, p95, p99, max, and how many frames took over twice the mean) and the main
thread's CPU time. Its attribution mode takes over every scripted node's `_process` / `_physics_process` and replays
`Sim.step` itself, timing each script, actor kind and Sim hook, with each one's longest single call. While working,
temporary timers inside the functions split the costs further; none of them is in the repository. Before and after:
the base commit's tree beside a clean export of the branch, run in turns (base, current, base, current).

The machine is a shared 4-CPU virtual machine with no GPU. The same tree moves 10-30 % between two runs (one base run
at Millford's checkpoint took 4.9 ms a frame, the next 6.4 ms), so a change of a few percent of the frame cannot be
told from noise in the frame numbers; the attribution numbers (the script's own time) are steadier.

## 2. Where the time went (Millford's checkpoint, base)

A frame of about 3.6-4.2 ms natively (much more in the browser, where the scripts run 3-5x slower on one thread):

| part | cost natively | periodic spike |
|---|---|---|
| the people's rigs (`person_rig`, 10 skinned) | 0.37-0.44 ms a frame | - |
| the giant's rig (`skinned_rig`: its script, then the AnimationTree) | 0.27-0.30 ms a frame | - |
| the HUD's widgets (all of them) | about 1.0 ms a frame (1.0-1.3 ms with the HUD switched off) | several, see below |
| the giant's actor in the Sim | 0.31 ms a tick (`move_and_slide` 0.09 of it) | - |
| the quests' clock evaluation | 0.10 ms a tick on average | 1.4-1.8 ms every 20 ticks |
| the settlements' watch | 0.02 ms a tick on average | 0.5-0.7 ms every 30 ticks |
| the encounter director | 0.065 ms a tick on average | 0.85-1.05 ms every 30 ticks |
| the compass's craft marks (`CraftMarks.refresh`) | 0.03 ms a frame on average | 0.9-1.5 ms every 30 frames |

## 3. What changed

### The quests' clock evaluation (`scripts/quests/quests.gd`, `quest_conditions.gd`)

Every 20 ticks the quests read every quest's conditions at once (58 quests in the world: 1.4-1.8 ms in one tick
natively, 4-7 ms in the browser). Now:

* A change still brings the whole evaluation on the next tick, as before (a flag, an item, the growth, a quest event,
  a dialogue: everything that marks the quests dirty).
* Between changes, the clock reads **a share of the quests each tick** (`watch_share`: the count over 20, so every
  quest is still read within the same 20 ticks) and only if one of them **would change** (start, abandon, finish a
  stage) does it run the whole evaluation, at once, on that tick. So a quest that finishes by the clock (where the
  giant stands, his level, a weapon) still finishes within its 20 ticks; the whole evaluation is what it always was.
* A quest whose conditions to read now are **clock-free** (`QuestConditions.clock_free`: they change only with a flag,
  an item or the growth stage, each of which marks the quests for evaluation at once) is read by the clock only every
  sixth round, as a backstop. 13 of the 58 world quests need the clock at a time; the rest wait for their events.
* What the quest system did on the clock besides the quests (the follower of the main quest, the titan hunt's
  arrival) still runs once a round.
* **Flags or items replaced without an event** (a save read in place, a reset) bring the whole evaluation on the next
  tick: the quests keep which stores they last read and their sizes.

The quests' cost per tick on average is about what it was; the spike of 1.4-1.8 ms every 20 ticks is gone (the
longest tick now 0.4-0.7 ms, when a share holds the costliest quests).

### The settlements' watch (`scripts/world/settlement_watch.gd`)

Every 30 ticks it polled every settlement at once (0.5-0.7 ms in one tick). Now each settlement is polled on a tick
of its own within the 30 (`poll_slot`): still every 30 ticks each, never all on one tick.

### The encounter director (`scripts/world/encounter_director.gd`, `wander_director.gd`)

PERF5 had the half-second update pass over a far encounter (dormant beyond its radius, nothing of it in the world).
Now an encounter found asleep is not even looked at again until the giant could have walked to its activation radius
(the room he had then; a cleared one until its state changes), unless a forced activation is asked, its centre, radius
or state changed. The wandering events' check reads the hold reasons the same tick already worked out, instead of
working out whether each event can start a second time, and builds the quests' condition context once for all of
them. The director's average fell a little (0.024 to 0.018 ms a tick); its update still loops over the 79 encounters.

### A fallen titan's site (`scripts/world/titan_salvage.gd`)

The compass works the craft marks out every half second, and for each fallen titan the site of his remains walked
every encounter's spawns (about 1 ms every 30 frames at Millford, 1.5 ms at most). The site is now kept per titan for
the data's revision (the data changing drops it). 0.031 to 0.002 ms a frame; its spike of 0.9-1.5 ms is gone.

### The HUD

* **The hotbar** (`ui/hud.gd`): between its full passes (every 8 frames) the cooldown sweeps were worked out every
  frame for every slot. A cooldown now has a revision (`Cooldowns.revision`: it moves on when one starts or they are
  cleared); while every slot shown is ready and nothing moved, the sweeps rest. A cooldown that starts shows on the
  next frame as before. The components that give the slots' preview parameters are found again only when the giant's
  components change (they were looked for on every full pass).
* **The quest tracker** (`ui/hud/quest_tracker.gd`): its lines were worked out every 10 frames from the same objective
  memo. The clock pass now runs only when what its lines read moved on: the objective memo's stamp (its key, which
  moves on every 15 frames, with the giant's 4 m square or the data; or a drop), the quests' state, the craft marks or
  the HUD style. A quest, flag, item or tracking change still redraws it on the next frame.
* **The XP bar** (`ui/hud/xp_bar.gd`): its fill and words are worked out only when the level, the experience, the
  gain shown, the style or the data changed.

Tried and left out: the hotbar's full pass spread over its 8 frames, a slot or two a frame (each share cost more
than an eighth of the whole: the pass gets its speed from doing all its slots together); skipping the place labels'
and the aim indicator's visibility toggles (no measurable gain).

## 4. Before and after

Native, headless; base (`af473cb`) and current run in turns, 900 frames after 300 of settling, the people's skinned
layers on; four pairs at Millford's checkpoint, Brannock and the siege, two elsewhere. Frame ms: mean / p95 / p99 /
max, averaged over the runs, and the frames over twice their run's mean (summed over the runs).

| spot (people skinned / instanced, foes) | before (af473cb) | after | mean | p95 | max |
|---|---|---|---:|---:|---:|
| Millford, the checkpoint (10 / 1, 3) | 4.90 / 6.95 / 8.80 / 13.7, 15 | 4.51 / 6.35 / 7.42 / 10.0, 10 | -8 % | -9 % | -27 % |
| Millford, the market (-306, 705; 8 / 8, 7) | 4.05 / 6.05 / 7.28 / 8.7, 6 | 3.71 / 5.29 / 6.20 / 7.0, 2 | -8 % | -13 % | -19 % |
| Brannock, the checkpoint (12 / 5, 8) | 3.66 / 5.12 / 6.21 / 9.2, 9 | 3.45 / 4.84 / 5.71 / 7.8, 5 | -6 % | -5 % | -16 % |
| a quiet spot, Shepherd's Watch (4 / 0, 4) | 3.27 / 4.83 / 7.65 / 12.8, 12 | 3.70 / 5.30 / 6.17 / 7.8, 3 | +13 % (noise) | +10 % | -40 % |
| between the towns (-120, 590; 8 / 0, 8) | 3.66 / 5.89 / 7.29 / 10.7, 20 | 3.30 / 5.01 / 6.20 / 9.6, 9 | -10 % | -15 % | -11 % |
| the late save, the hall (Worldbreaker awake) | 4.01 / 7.40 / 9.74 / 13.5, 61 | 4.02 / 7.26 / 9.59 / 12.6, 53 | 0 % | -2 % | -7 % |
| the mid save, the siege | 3.24 / 5.49 / 6.80 / 10.1, 61 | 3.58 / 6.09 / 7.95 / 10.2, 73 | +11 % (noise) | +11 % | +1 % |

The single runs scatter widely (Millford's checkpoint, before: 4.94, 6.42, 4.32, 3.92 ms; after: 3.94, 6.14, 4.25,
3.72 ms; the siege, before: 3.21, 3.09, 3.42, 3.22; after: 4.14, 3.57, 3.51, 3.11). The scripts' own time, from the
attribution runs (the same pairs in turns), is steadier:

| spot | scripts' `_process` before -> after (ms a frame) | Sim before -> after (ms a tick) | longest `_process` frame | longest Sim tick |
|---|---|---|---|---|
| Millford, the checkpoint (two pairs) | 2.05 -> 1.79, 2.17 -> 1.91 | 1.14 -> 1.11, 1.24 -> 1.17 | 10.1 -> 8.0, 8.8 -> 5.9 | 3.5 -> 4.5, 3.9 -> 4.6 |
| Brannock | 1.83 -> 1.55 | 1.09 -> 1.00 | 4.5 -> 4.3 | 3.7 -> 2.2 |
| the siege | 1.60 -> 1.41 | 0.86 -> 0.83 | 11.3 -> 7.2 | - |

So the scripts' per-frame time fell 12-15 % (0.25-0.3 ms natively, about a millisecond in the browser) and the Sim's
3-8 %; on the frame that is the 6-10 % the town spots show, well short of the 30 % aimed at (section 5).

The periodic spikes (the longest single call in the attribution runs, before -> after):

| job | before | after |
|---|---|---|
| the quests' clock evaluation (every 20 ticks) | 1.3-2.8 ms | 0.4-0.7 ms at idle (a change still brings a whole evaluation, 1.4-1.7 ms, as before: Millford's runs saw such events) |
| the settlements' watch (every 30 ticks) | 0.57-0.77 ms | 0.22-0.42 ms |
| the encounter director's update (every 30 ticks) | 1.15-1.42 ms | 0.73-0.80 ms |
| the compass (the craft marks every 30 frames) | 1.6-3.1 ms | 1.0-1.7 ms |
| the quest tracker | 0.7-4.6 ms | 0.8-1.2 ms |

Averages moved the other way for two of the spread jobs: the quests' hook takes about 10 % more a tick on average
(0.105 -> 0.116 ms) and the settlements' watch 0.018 -> 0.03 ms a tick: the same work in pieces costs more than in
one go (cold caches, each piece's own setup). Their longest ticks fell to a third.

The HUD stills (1280 x 720, Millford's checkpoint, the opengl3 renderer under a virtual display: the HUD as play
starts, one second after the first slot's cooldown starts and once it is ready again) are identical pixel for pixel
before and after.

## 5. What still dominates

* **The people's rigs** (0.37-0.44 ms a frame for ten skinned people near the camera) and **the giant's rig**
  (0.27-0.30 ms, a third of it the engine's AnimationTree): PERF4 already poses far people less often; what is left
  is the near people's clips, arms and gear, each a few hundredths of a millisecond a person.
* **The HUD** is still about 0.8 ms a frame: the markers that follow the camera (compass, objective marker, place
  marker, aim indicator, quest giver marks) project and place themselves every frame - the work a moving camera
  needs - and each is now 0.08-0.15 ms. Their periodic jobs (the objective memo every 15 frames, the compass's choice
  every 10, the marks' recheck) still meet on some frames.
* **The giant's actor** in the Sim (0.27-0.35 ms a tick, `move_and_slide` a third of it) and the people and foes'
  actors (0.1 ms a kind).
* **The quests' evaluation** on a change (a flag, an item): the whole evaluation, 1.4-1.7 ms in one tick, as before.

## 6. Risks

* The spread evaluation finds a clock change up to 20 ticks after it happens, as the clock did; a quest that depends
  only on the clock between two changes is read once a round. A clock-free quest whose condition is in fact changed
  by something other than a flag, an item or the growth without an event would be noticed only every sixth round
  (2 s): the types counted clock-free are those the quests already hear about at once. A type added later is not
  clock-free until it is named in `CLOCK_FREE_TYPES`.
* The director passes over a sleeping encounter on the giant's flat distance; something that moves an encounter's
  centre, radius or state without the director (none does today) also clears the skip, since those are compared.
* `TitanSalvage.site` returns a kept dictionary: its callers read it and must not change it.
* The hotbar's sweeps rest on `Cooldowns.revision`; code that writes a cooldown's ticks other than through
  `start` / `clear` (none does) would not be shown until the next full pass (8 frames).

## 7. Tests

`tests/integration/test_perf6.gd`: the share of the spread evaluation and the clock-free rule; which quests the clock
must read as their state and stage move on; a quest finishing by a clock condition (the giant's level, no event)
within one round, with more quests than a tick reads; flags replaced without an event finishing a quest on the next
tick; each settlement polled on a tick of its own and every one within the round (more settlements than ticks too);
the director passing over a sleeping encounter no longer than the giant could walk, waking it when he is within its
radius, and a forced activation waking a passed-over one; a titan's site kept and worked out again when the data
changes; the hotbar's sweep showing a cooldown at once, following it down and resting once all is ready; the quest
tracker's clock pass waiting for something new, and new words in the data shown within its 10 frames; the XP bar
following the giant's experience.
