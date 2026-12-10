# POL2 — Smoother titan wakes, feats polish, Hard difficulty for every titan

A package on `pkg/pol2` from `311359e`. Three parts: (1) the one-off hitch when a titan wakes, (2) polish for the
giant feats (Camp Stomp grows with the giant, the meal ring is easy to see, felled trees grow back, a new feat kind:
Roar Rout), and (3) Hard difficulty checked against every titan, with two titans tuned for Hard only. No file under
`assets/creatures/` or `assets/wardrobe/` was touched. Old saves load as before (no save format change: the new feat's
best is one more `feat.best.<site>` flag, the camp tiers use `feat.best.<site>.t2` / `.t3`).

## 1. Hitches when things wake

**What ran in the hitch frame.** A titan's encounter spawns its enemies two a tick (`EncounterDirector`). The titan's
scene is cached. The cost in the wake frame is his rig building his presentation model when it enters the tree
(`*_rig.gd` → `*Model.new()`: a few hundred nodes, meshes and materials). In the headless simulation that costs 0–4 ms,
which is why the headless walks only see 9–14 ms frames there. With a renderer (measured with llvmpipe at 640x360, the
main thread's own CPU time from `/proc/thread-self/schedstat`, so other processes' load does not count) the build is
20–50 ms in that one frame:

| Titan | old: spawn frame (model build) | new: spawn frame (warm model reused) |
|---|---|---|
| Stoneback | 20.8 ms | 0.0 ms |
| Ogre King | 22.4 ms | 4.0 ms |
| Frostbound | 20.2 ms | 2.1 ms |
| Hollow Titan | 49.8 ms | 4.0 ms |
| Worldbreaker | 39.8 ms | 4.0 ms |

That matches BUG2's one-off 27–48 ms spikes.

**The fix: the warm model is kept for the titan's first spawn.** `TitanWarmUp` already builds each titan's model ahead
of time and draws it, shrunk, inside the giant, behind the loading screen or as his chunk starts streaming in (so his
shaders are compiled before he is seen). Before, it then freed that model. Now `_done()` parks it (`_park`): back to
its own size and light ranges, hidden, `PROCESS_MODE_DISABLED`, under a `TitanPool` node of the level (freed with the
level). Every titan rig now asks `TitanWarmUp.take_model(<ModelScript>)`, which returns the parked model once (and
takes it out of the pool), or builds a new one as before. At most `POOL_MAX` (3) models are kept; the oldest is freed
first. So the first wake of each titan (the one a player feels) no longer builds the model in the wake frame; later
respawns build as before.

**Other recurring spikes, scanned.** Scripted walks, main-thread CPU per frame, headless, `--fixed-fps 60`:

| Walk | frames | worst | p99 | frames > 16.7 ms | frames > 33 ms |
|---|---|---|---|---|---|
| Valley (`valley_walk`, 3 runs) | ~20,000 | 31.2–35.5 ms | 10.5 ms | 14–16 | 0–2 |
| Old Kingdom world, Kingsgate → Millford and back | 7,158 | 64.7 ms | 13.1 ms | 20 | 2 |

The Valley's worst frame is the walk's own forced activation of a 12-member level-of-detail group (832 nodes), not
something a player meets. The world's worst frame is six physics catch-up ticks after a slow frame on a loaded
machine. Chunk streaming, town arrival, feat stones and level-ups did not show up among the frames over 16.7 ms.
These headless walks do not build titan models, so the pool does not change their numbers; the table above (with a
renderer) is the before/after for the wake.

## 2. Feats polish

**Camp Stomp grows with the giant.** The camp is rebuilt for the giant's size when the feat starts (and while he
stands near the stone):

| Tier | From stage | Pieces | Stone watch posts (only a stomp, a landing or a swing breaks them) | Spread | Par | Time |
|---|---|---|---|---|---|---|
| small camp | 1 | 8 | 0 | 1.0 | 20 s | 60 s |
| raiders' camp | 3 | 12 | 2 | 1.6 | 28 s | 60 s |
| great war camp | 6 | 16 | 4 | 2.3 | 36 s | 75 s |

Each tier keeps its own best (`feat.best.<site>`, `.t2`, `.t3`). Finishing under par gives 1.5 times the XP and shows
**UNDER PAR!** on the result card; otherwise the card shows the par. The Feats page says "At your size: the great war
camp - 16 pieces, par 36 s."

**The meal ring.** The ring under the sheep the giant can eat is a broader band, lifted above the grass, and grows
with him (1 + 0.6 x (height / 3.66 m - 1), at most 3.5 times: about 3.5 m across at stage 3, 7 m at stage 6) and pulses
gently. The meal is often at the giant's feet, behind his own body from his camera, so the ring is drawn through
him (slightly see-through). That sheep also wears a soft gold rim (a slightly larger shell drawn behind it, `FoodSource._glow`), so it
stands out of the flock even when the ring takes in a neighbour.

**Tree Toppler: trees grow back.** A felled tree (`PlayerTrees`) grows back after 90 s when it is out of sight (more
than 35 m away and outside the camera's view) and the giant is not standing in its place; it grows up over 1.5 s. A
Tree Toppler finish makes the trees in its area due again at the stone's cooldown, so the feat can be played again.
Setting: **Felled trees grow back (out of sight, after a while)**, `trees_regrow`, on by default (Settings → Advanced,
"Giant feats"). Off: felled trees stay down for the visit, as before.

**New kind: Roar Rout** (`roar`). Five raider patrols, three raiders each, stand at their posts in a fan beyond the
stone. A Thunder Roar that reaches a patrol scatters it (the raiders turn and run, then are gone); it forms again at
its post after 6 s. Score: patrols scattered in 40 s, more is better. It needs Thunder Roar (level 4): the stone says
"Learn Thunder Roar first (it comes at level 4)." While the feat runs, Thunder Roar's cooldown is 2 s and a roar that
scatters a patrol gives its essence back. A new best adds 1 iron ingot and 1 wood scrap. Sites:

- Valley: the raiders in the north fields (45, 125).
- Old Kingdom world: the raiders in the Kingsgate meadows (-180, 600); the raiders outside the walled town (120, 620).

Each site was checked in a still (open ground, no enemy camp in reach). The Feats page lists the kind like the others.

## 3. Hard difficulty for every titan

`tests/titans/test_pol2_hard.gd` runs the seeded bot duel (as `test_g2_outgrown`) for each titan on Normal and on
Hard at the stage the Normal suite uses ("base") and one stage up. Before POL2, Hard made every titan take 0.9 times
damage (BAL1). Results, seeds 1 / 2 / 3, time in s and the giant's health lost (% of max; "died (him N%)" = the titan's
health left):

| Titan | Stage | Normal | Hard |
|---|---|---|---|
| Ogre King | 2 | won 120.0 / 111.5 / 135.4 (30 / 24 / 16%) | won 157.7 / 135.6 / 119.9 (44 / 72 / 93%) |
| Ogre King | 3 | won 71.7 / 65.7 / 78.4 (15 / 21 / 21%) | won 72.1 / 83.1 / 103.2 (49 / 42 / 39%) |
| Stoneback | 5 | won, died, won | died x3 |
| Stoneback | 6 | won 141.1 / 132.9 / 139.2 (23 / 17 / 49%) | won 157.6 / 147.2 / 142.9 (88 / 37 / 29%) |
| Rootwarden | 5 | won, died, won | died x3 |
| Rootwarden | 6 | won 319.1 / 292.5 / 272.4 (44 / 28 / 42%) | won 385.0 / 390.3 / 384.9 (69 / 72 / 52%) |
| Bastion (the Broken Warden) | 5 | won, died, won | died x3 |
| Bastion (the Broken Warden) | 6 | won 240.3 / 211.5 / 203.4 (67 / 38 / 33%) | before: died / won / died; tuned: won 268.6 / 173.7 / 262.5 (87 / 60 / 93%) |
| Frostbound | 7 | won, died, won | died x3 |
| Frostbound | 8 | won 196.9 / 148.8 / 131.0 (31 / 23 / 24%) | won 161.9 / 249.3 (71 / 91%), died (him 27%) |
| Orrik | 8 | won, won, died | died x3 |
| Orrik | 9 | won 100.9 / 88.8 / 96.0 (31 / 35 / 47%) | won 128.0 / 99.2 / 117.0 (62 / 47 / 64%) |
| Stormcaller | 8 | won x3 | died x3 |
| Stormcaller | 9 | won 94.5 / 115.4 / 139.2 (29 / 38 / 29%) | won 168.4 / 156.4 / 122.0 (84 / 70 / 66%) |
| Cinder Titan | 9 | won x3 | died x3 |
| Cinder Titan | 10 | won 92.2 / 105.9 / 70.3 (18 / 26 / 14%) | won 114.6 / 82.0 / 80.9 (49 / 27 / 30%) |
| Hollow Titan | 9 | won x3 | died x3 |
| Hollow Titan | 10 | won 38.8 / 48.0 / 36.5 (12 / 12 / 12%) | won 42.9 / 41.8 / 52.3 (20 / 14 / 26%) |
| Worldbreaker | 10 | won 119.8 / 116.1 / 120.3 (53 / 55 / 56%) | before: won / died / died; tuned: won 100.7 / 90.0 / 88.2 (66 / 68 / 48%) |

So on Hard each titan is still won one stage later than on Normal, with more health lost (or a longer fight). Two were
too hard and are tuned for Hard only, in their data (Normal is unchanged):

- `hard_damage_taken_mult` (default 0.9): the damage a titan takes on Hard. `hard_blow_mult` (default 1.0): his
  blows' damage on Hard (status `status.hard_titan_blows`, outgoing damage).
- Bastion: takes 1.0, blows 0.8. Worldbreaker (stage 10 is the top, so no stage up): takes 1.0, blows 0.9.

`Difficulty.keep_titan` applies both statuses with these magnitudes on Hard and removes them otherwise.

The suite's test (`test_every_titan_is_won_on_hard_with_more_effort`, seed 1, base + 1 stage): the giant wins on Hard
and loses more health, or takes longer, than on Normal (or Normal was lost). `--pol2-table` prints the full table.

## Settings

| Setting | Default | Where |
|---|---|---|
| Felled trees grow back (out of sight, after a while) — `trees_regrow` | on | Settings → Advanced → Giant feats |

## Tests

- New `tests/integration/test_pol2.gd`: camp tiers (pieces, posts, spread, par, tier best), Roar Rout (needs the
  roar, scatter, essence back, cooldown, reform, result card, Feats page), meal ring size and glow, trees regrow out of
  sight / not with the setting off / Tree Toppler makes them due, Hard per-titan magnitudes, the warm model pool.
- New `tests/titans/test_pol2_hard.gd`: the Hard duels above (titans tier).
- Changed `tests/slow/test_titan_warm_up.gd`: rigs may build their model through `TitanWarmUp.take_model(...)`, and
  after warming the level keeps the warm model parked (hidden, disabled) in `TitanPool` instead of nothing.

## Known limits

- Only a titan's first spawn after his warm-up reuses the model; a respawn builds a new one, as before.
- In the windowed probe the Worldbreaker's first drawn frame in place still costs about 0.43 s with llvmpipe, before
  and after (a draw path the shrunk warm draw does not cover). Not changed here.
- On Hard the "base" stage is mostly lost for every titan; Hard expects one more stage. Frostbound at stage 8 is won
  2 of 3 seeds.
- The hitch tables come from llvmpipe and headless runs; a GPU and the web build will differ in size, not in kind.
