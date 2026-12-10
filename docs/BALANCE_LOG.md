# Balance log

Every tuning change of the Valley slice, with its reason and the measurement before and after
(plan §5.6). P17b ran the loop; later packages append below.

**How it is measured.** One matrix per step: `tools/run_bots.sh --preset=balance --tag=<tag>` (22
unassisted runs, three at a time, 900 s of wall time at most each: novice x {help_cache, help_ogre,
intimidate} x seeds 1-5, novice x force x seeds 1-3, expert x the four policies x seed 1), headless
at `--fixed-fps 60` in the development container. A run stops on a watchdog breach (240 s on one
main-quest stage, 480 s on the boss, more than 5 deaths on one stage) and then counts as not
completed. The tables come from `python3 tools/bot_report.py <batch folder> [section]`; the batch
folders are `user://bot_runs/<tag>/` (`.userdata/godot/app_userdata/Giantborn- Age of Titans/bot_runs/`
in a worktree). The bot and its profiles are described in `docs/systems/P17a.md` and
`docs/HOW_IT_PLAYS.md`. Targets: plan §5.6 (novice, unassisted, median over seeds).

Damage shares of maximum health are estimates (the giant's maximum health at the segment's end,
rebuilt from the run's level and stage). Medians of segment times and totals are over the completed
runs; deaths, completion and death causes over all runs.

## Baseline (tag `base`): P17a's game and bot at the start of P17b

| Skill | Policy | Completed | Human est. median (min) | Raw median (min) | Deaths median (boss) | Max deaths in another segment |
| --- | --- | --- | --- | --- | --- | --- |
| novice | force | 0 / 3 | - | - | 9 (6) | 3 |
| novice | help_cache | 2 / 5 | 20.3 | 14.0 | 6 (4) | 1 |
| novice | help_ogre | 0 / 5 | - | - | 6 (6) | 1 |
| novice | intimidate | 0 / 5 | - | - | 7 (6) | 1 |
| expert | force | 0 / 1 | - | - | 2 (0) | 2 |
| expert | help_cache | 1 / 1 | 23.1 | 16.4 | 5 (3) | 1 |
| expert | help_ogre | 1 / 1 | 18.3 | 12.9 | 2 (0) | 2 |
| expert | intimidate | 0 / 1 | - | - | 10 (6) | 4 |

- Novice deaths (120): the Ogre King 89 (slam 42, combo 47), the soldiers' brace counter 17, archer
  shots 4, the ogres 6, others 4. Expert deaths (19): the King's slam 9, the brace 5, archers 4, a mage 1.
- By segment (novice): boss 89, ruins 16, forest 9, village 5, return 1. Completed novice runs: 2 of 18.
- Segment damage / maximum health (median, completed runs): forest 1.40, village 1.94, ruins 1.42;
  per boss attempt 1.23.
- Growth: soldiers in HOLD 0 % at stage 1, 60 % at stage 2; FLEE or ROUTED 42 % at stage 3;
  soldier time-to-kill 21.1 s at stage 1, 12.6 s at stage 2 (ratio 0.69).
- CPU per tick p95: median 7.04 ms, max 8.11 ms (budget 8). Hits from attackers off camera at their
  windup: median 15 %, max 31 %; within 0.45 s of the telegraph: 0.

**Diagnosis.** Replays of the boss deaths (`--continue` from each run's last save, with
`--bot-trace`) showed (1) the bot spent all its stamina on swings, so the dodge it planned against
the slam was refused for want of stamina (10 of 11 refused dodges in one expert replay came at 0
stamina); (2) it started heavies that a planned dodge then waited for; (3) the giant's light chain
landed well short of `melee_reach_m` (about 3.3 / 4.0 / 3.5 m by stage against a soldier, P17a's
measurement): each stage tilts its arcs down to reach the giant's feet, so a stage-2 giant could not
strike a holding soldier from beyond the brace counter's 4.2 m, and the bot stood 0.45 into the
band (about 2.9 m), inside the brace. The force branch's return leg put 16 hostiles round the giant
(FOLLOWUPS).

## Fixes before tuning (tag `fix`)

Not tuning: fixes to the game and to the bot so that the matrix measures the game.

| Change | Where | Why |
| --- | --- | --- |
| The swing's vertical aim: a light or heavy at the lock (or the soft target) tilts up from the stage's tilt just enough to reach it, up to 16 deg | `scripts/actors/player/player_attack.gd` (game) | Blows now land at about the §4.8 reach: 3.5 m at stage 1, 5 m at stage 2 (the overhead third blow 4.6 m), 6.5 m at stage 3 with a reforged club; a wolf at the feet keeps the default tilt (`test_vertical_aim`) |
| A hostile faction's armed members count toward the director's 12-active budget | `scripts/world/encounter_director.gd` (game) | The force branch's return leg (FOLLOWUPS): peak hostiles within 40 m 16 -> 12 |
| Only the expert keeps a dodge's stamina in reserve | `scripts/debug/bot_combat.gd` | The refused dodges above; a reserve for the novice too made it wait out whole forest-ogre fights between blows (it timed out there), so the novice spends freely, as plan §5.1 describes it |
| No heavy starts when a planned dodge falls inside its commitment (60 ticks) | `bot_combat.gd` | The heavies that ate the slam's dodge |
| The reach band is measured over the aim's tilts, through the target's core (half its radius), and the bot stands 0.8 into it | `bot_combat.gd` | The aim moved the band; P17a's 0.45 was chosen for the short fixed tilt |

| Skill | Policy | Completed | Human est. median (min) | Raw median (min) | Deaths median (boss) | Max deaths in another segment |
| --- | --- | --- | --- | --- | --- | --- |
| novice | force | 1 / 3 | 21.4 | 16.3 | 6 (5) | 1 |
| novice | help_cache | 2 / 5 | 20.1 | 14.2 | 6 (3) | 2 |
| novice | help_ogre | 4 / 5 | 16.1 | 10.8 | 2 (0) | 2 |
| novice | intimidate | 2 / 5 | 23.7 | 18.2 | 8 (6) | 5 |
| expert | force | 0 / 1 | - | - | 1 (0) | 1 |
| expert | help_cache | 1 / 1 | 18.6 | 13.5 | 1 (0) | 1 |
| expert | help_ogre | 1 / 1 | 16.5 | 11.9 | 0 (0) | 0 |
| expert | intimidate | 0 / 1 | - | - | 0 (0) | 0 |

- Completed novice runs 2 -> 9 of 18; the expert died 19 -> 2 times (two arrows) and finished
  help_cache and help_ogre; its intimidate run stood at the courtyard for 240 s with nothing in
  reach, its force run timed out on the return leg's Deadfall stage.
- Novice deaths 120 -> 99: the King's slam 33, combo 18, charge 3; the brace 20, archer shots 15,
  mage bolts 5, others 5. By segment: boss 54, ruins 39, forest 5, return 1.
- **The courtyard got harder**: the ruins' novice deaths 16 -> 39, the courtyard stage's median
  time 109 -> 172 s and damage 1,284 -> 2,121 (intimidate, which arrives at level 4 with the plain
  club: 0-1 -> 1-8 deaths). Standing 0.8 into the aimed band put the giant at 4.2 m, on the brace
  counter's edge, where a holding soldier keeps its guard up; and with every planned dodge holding
  heavies back, the courtyard's archer and mage kept it from breaking guards. The courtyard's
  archer on the west terrace (out of melee reach) killed the novice 15 times (3 in the baseline).
- Peak hostiles within 40 m: 12 (the force branch included). CPU per tick p95: median 6.47 ms, max
  8.82 ms (one run). Off-camera hits: median 20 %, max 53 % (one run). Growth: HOLD 54 % at stage 2,
  FLEE or ROUTED 39 % at stage 3, time-to-kill ratio 0.58.

## Iteration 1 (tag `iter1`)

Commits `a26fc40` (bot) and `c080d6c` (data).

| Change | Before -> after | Why |
| --- | --- | --- |
| `ability.boss_slam` power | 75 -> 60 (126 -> 101 damage to a stage-2 giant) | The slam killed the novice 33 times in 18 runs (42 in the baseline); 126 of a stage-2 giant's 740 was a sixth of its health for one mistake |
| `ability.boss_slam` windup | 1.3 -> 1.5 s | A novice who sees it (250 ms latency, 70 % dodge) gets 1.25 s to move instead of 1.05 s; still unblockable |
| `ability.boss_slam` recovery | 1.4 -> 1.8 s | A longer punish window after a dodged slam: the reward for reading it |
| `ability.boss_combo_1` / `_2` power | 45 / 55 -> 40 / 46 (76 / 92 -> 67 / 77) | 18 combo deaths; a combo taken whole was 168 |
| `enemy.ogre_king` strike pause | 0.3-0.6 -> 0.6-1.0 s | Back-to-back attacks left no time to recover stamina or reposition (spec §10: difficulty from readable threats, not overlapping damage) |
| `ability.soldier_brace` power | 30 -> 24 (35 -> 28 damage) | 20 deaths; the courtyard's three soldiers in formation brace together |
| `ability.archer_shot` power | 22 -> 18 (25 -> 21 damage) | 15 novice deaths, all of them to the courtyard's terrace archer, which shoots through the whole fight |
| The bot walks on from an encounter whose last members are out of its reach (fleeing, elevated, unreachable) after 8 s: to the stage's other way out (the courtyard's causeway) or to its objective (the barrow's crown) | `scripts/debug/valley_bot.gd` | Bot fix: two timeouts of 240 s spent standing at the courtyard |
| The bot stands at the plan's 0.8 x reach (+ half the target's radius), inside the light's band: 3.0 / 4.0 / 5.4 m by stage against a soldier | `bot_combat.gd` | Bot fix: plan §5.1's rule; 0.8 into the aimed band was 4.2 m, the brace counter's edge |
| Only a dodge planned against a blow from within 10 m holds a heavy back | `bot_combat.gd` | Bot fix: an arrow from 20 m kept the bot from breaking guards at all |

Tests that pin these numbers follow them: `test_boss` (slam 101, windup 1.5 s, combo 67 / 77),
`test_awe_brace` (brace 28), `test_npc_rules` (brace P24), `test_ranged_brains` (shot P18).

| Skill | Policy | Completed | Human est. median (min) | Raw median (min) | Deaths median (boss) | Max deaths in another segment |
| --- | --- | --- | --- | --- | --- | --- |
| novice | force | 0 / 3 | - | - | 1 (0) | 1 |
| novice | help_cache | 4 / 5 | 15.6 | 10.3 | 1 (0) | 1 |
| novice | help_ogre | 5 / 5 | 16.0 | 10.7 | 1 (0) | 1 |
| novice | intimidate | 3 / 5 | 14.8 | 10.4 | 2 (0) | 1 |
| expert | force | 0 / 1 | - | - | 3 (0) | 3 |
| expert | help_cache | 0 / 1 | - | - | 3 (0) | 3 |
| expert | help_ogre | 0 / 1 | - | - | 3 (0) | 3 |
| expert | intimidate | 0 / 1 | - | - | 2 (0) | 2 |

- **The Ogre King stopped killing**: 0 novice deaths at the boss (54 in `fix`); the novice kills him in
  34-48 s, its health falling to 3-37 % of its maximum on the way (median 18 %): a close race, not a
  walkover. The boss segment is 1.3 min (target 2.5-6, "typically one retry").
- **The courtyard is fixed**: ruins deaths 39 -> 9, the ruins' damage 2.88 -> 1.08 x maximum health,
  the segment 4.7 -> 2.8 min.
- Completed novice runs 9 -> 12 of 18. **The forest is now where runs end**: 13 of the 24 novice
  deaths (the ogre's smash 8, the hunters' chop 4, a wolf 1) and three novice timeouts on the
  `ogre` stage (seeds 2 and 5: two deaths and the walk back from the Hollow's shrine use up its
  240 s). **All four expert runs died to the forest's hunters** (11 deaths: chop 8, slash 3): the
  expert runs share seed 1, so they share one forest, and in it both hunters reached the giant's
  legs together; a replay (`--continue --bot-trace=3`) shows the expert standing between them at
  2 m, blocking and parrying both, its stamina going to the guard and its dodge reserve, its health
  falling about 15 per second until a chop got through.
- Other stops: the force branch's return leg twice on its Deadfall stage (the stage-3 giant fights
  the village's guards, the militia and the return patrol, and twice got stuck in the village yard's
  navmesh pocket, the known one from P17a), and one crown stage where the giant chased a harassing
  barrow wolf it never hit until the watchdog.
- Novice deaths by cause: the ogre's smash 8, the brace 5, archer shots 4, the hunters' chop 4, mage
  bolts 2, a wolf 1. Growth: HOLD 60 % at stage 2, FLEE or ROUTED 55 % at stage 3 (target met; 39 %
  in `fix`), time-to-kill ratio 0.57. CPU per tick p95: median 5.66 ms, max 7.96 ms. Off-camera hits:
  median 21 %.
- **Boss health was tried and left at the spec's 1,500.** Replays of two `fix` boss checkpoints
  (level 5; the reinforced club, and the plain sword of the intimidate path) with iteration 1's
  numbers: at 1,500 health both win the first attempt (38 and 41 s) with 120 and 20 health left; at
  1,800 the club wins with little left and the sword loses six attempts in a row; at 2,400 both lose
  six in a row. The bot's fight with the king is a race it either always wins or always loses, so
  "1-2 deaths at the boss" cannot be dialled in for it; 1,500 leaves the novice winning narrowly,
  which a person playing less evenly than the bot will often not do.

## Iteration 2 (tag `iter2`)

Commits `80dc086` (bot) and `322de67` (data).

| Change | Before -> after | Why |
| --- | --- | --- |
| `ability.ogre_smash` power | 50 -> 40 (58 -> 46 damage to a stage-1 giant; the ogre is shorter than the giant, so no size bonus) | 8 of the novice's 13 forest deaths; the forest ogre is a stage-1 fight with no healing yet |
| `enemy.soldier` strike pause | 0.8-1.4 -> 1.2-1.8 s | Two hunters at the giant's legs alternate blows faster than a stage-1 guard and stamina can take: every expert run died there. Soldiers hold and brace from stage 2 on, so this is mostly the stage-1 soldiers' pace (spec §10: they "pause between strikes") |
| The bot gives up a fight that takes no health off its target for 20 s and leaves that enemy alone for 30 s (never the boss) | `scripts/debug/valley_bot.gd` | Bot fix: the crown-stage timeout chasing a harassing wolf |

No test pins either number.

| Skill | Policy | Completed | Human est. median (min) | Raw median (min) | Deaths median (boss) | Max deaths in another segment |
| --- | --- | --- | --- | --- | --- | --- |
| novice | force | 2 / 3 | 16.0 | 12.1 | 1 (0) | 1 |
| novice | help_cache | 5 / 5 | 16.6 | 11.1 | 1 (0) | 1 |
| novice | help_ogre | 5 / 5 | 16.1 | 10.6 | 1 (0) | 1 |
| novice | intimidate | 5 / 5 | 12.9 | 8.7 | 0 (0) | 0 |
| expert | force | 1 / 1 | 21.8 | 17.9 | 1 (0) | 1 |
| expert | help_cache | 1 / 1 | 18.3 | 13.2 | 0 (0) | 0 |
| expert | help_ogre | 1 / 1 | 18.1 | 13.4 | 0 (0) | 0 |
| expert | intimidate | 1 / 1 | 17.7 | 13.5 | 1 (0) | 1 |

- Completed novice runs 12 -> 17 of 18; **the expert completes all four policies with 0-1 deaths**
  (it died twice in all four runs: an arrow and a brace).
- **The forest settled**: its novice deaths 13 -> 5 (a wolf 3, the smash 2) and no forest timeout;
  the segment's damage 1.62 -> 1.39 x maximum health.
- Novice deaths 24 -> 18: the brace 7, archer shots 3, wolves 3, the ogre's smash 2, the King 2, a
  mage bolt 1; by segment: ruins 11, forest 5, boss 2. One run (intimidate seed 5) died twice at the
  King before beating him; the others won the first attempt with 1-29 % of their health left
  (median 18 %).
- The one novice that did not finish (force seed 3) stood at the barrow for 240 s: it gave up on the
  two harassing wolves in turn (every 20 s) but each came back after the 30 s it left them alone, so
  the crown was never reached. The bot now leaves a given-up enemy alone for 90 s (commit `25c1fb7`,
  measured by the confirmation matrix below).
- Growth: HOLD 58 % at stage 2, FLEE or ROUTED 55 % at stage 3, time-to-kill ratio 0.54 (all three
  targets met). CPU per tick p95: median 5.74 ms, max 6.86 ms. Off-camera hits: median 27 %.

**No third tuning iteration.** What is still off target is either a property of the bot (the boss
race above; Sweeping Blow, which the bot's ability rules rarely reach because Heavy Footfall comes
first; the off-camera share, which counts the archers and mages behind the giant's back that the
novice cannot see by design) or pacing that only content could add: the human estimate is 15-16
minutes against 20-30 because the bot neither explores nor learns, and the Hollow, the forest and
the Grove, where a first-time player spends that time, are floors in the estimate
(`docs/HOW_IT_PLAYS.md`). The segment damage targets (0.6 x maximum health in the forest and the
ruins) are missed by the novice model's design: it takes a quarter of the blockable blows and 30 % of
the dodgeable ones whole, so damage piles up in long fights while deaths, the measure that matters
to a player, stay at about one a run.

## Confirmation (tag `final`)

The build of commit `25c1fb7`: iteration 2's game, the bot leaving a given-up enemy alone for 90 s.

| Skill | Policy | Completed | Human est. median (min) | Raw median (min) | Deaths median (boss) | Max deaths in another segment |
| --- | --- | --- | --- | --- | --- | --- |
| novice | force | 2 / 3 | 16.6 | 12.7 | 2 (0) | 1 |
| novice | help_cache | 5 / 5 | 16.5 | 11.0 | 1 (0) | 1 |
| novice | help_ogre | 5 / 5 | 15.6 | 10.3 | 1 (0) | 1 |
| novice | intimidate | 5 / 5 | 12.9 | 8.7 | 0 (0) | 0 |
| expert | force | 1 / 1 | 20.3 | 16.6 | 1 (0) | 1 |
| expert | help_cache | 1 / 1 | 18.3 | 13.2 | 0 (0) | 0 |
| expert | help_ogre | 1 / 1 | 18.1 | 13.4 | 0 (0) | 0 |
| expert | intimidate | 1 / 1 | 18.0 | 13.7 | 1 (0) | 1 |

- The force seed-3 run that stalled at the barrow in `iter2` now gets past it and, on this
  trajectory, runs out of the Deadfall stage's 240 s on the return leg instead (the village's guards
  and militia and the return patrol on the road; 2,460 damage taken in the stage). The other 21
  runs finish in both batches; ten are identical, eleven took another path where a chase was given
  up (deaths the same in all but two: help_cache seed 5 3 -> 1, intimidate seed 5 3 -> 4).
- Novice deaths 19: the brace 6, archer shots 4, wolves 3, the ogre's smash 2, the King 3 (two
  runs), a mage bolt 1; by segment: ruins 10, forest 5, boss 3, return 1.
- The §5.6 targets, met and missed, are tabled in `docs/HOW_IT_PLAYS.md`.

## P22 (wave 13): the Valley items after P22 (tags `p22_base`, `p22_after`, `p22_iter1`)

**How it is measured.** The M6-M9 matrix (plan §6.4): novice and expert x {help_cache, help_ogre,
intimidate, force} x seeds 1-3, 24 unassisted runs, three at a time (`tools/run_bots.sh --tag=<tag>
--timeout=1500 --autoplay=2400 --jobs=3` with the 24 `policy:skill:seed` runs), on P22's base
(`ae6e143`, tag `p22_base`) and on P22's build (`p22_after`), in the development container while
the other lane worked beside it. One `p22_after` run (intimidate novice seed 3) crashed in the
audio mixing thread at the Grove (FOLLOWUPS, "From P22"); it was run again with the same seed and
finished; that rerun is in the tables. The plan's targets: plan §3.4 design 9.

### What P22 changed that the bot sees

No balance number: the guard posts and the step-back (Thornwick), the yard fill, the ranged units'
front arc and off-camera aim time (`tactics.front_arc_deg` 150, `off_camera_aim_s` 1.2), the merged
rigs and the distance LOD.

| Skill | Policy | Completed, base -> P22 | Human est. median (min), base -> P22 | Deaths median (boss), base -> P22 |
| --- | --- | --- | --- | --- |
| novice | force | 3 / 3 -> 3 / 3 | 14.2 -> 14.8 | 1 (0) -> 0 (0) |
| novice | help_cache | 3 / 3 -> 3 / 3 | 14.9 -> 15.7 | 1 (0) -> 1 (0) |
| novice | help_ogre | 3 / 3 -> 3 / 3 | 14.7 -> 15.0 | 1 (0) -> 1 (0) |
| novice | intimidate | 2 / 3 -> 3 / 3 | 13.9 -> 12.7 | 1 (0) -> 1 (0) |
| expert | force | 1 / 3 -> 3 / 3 | 19.1 -> 18.3 | 1 (0) -> 0 (0) |
| expert | help_cache | 3 / 3 -> 3 / 3 | 19.0 -> 17.2 | 1 (0) -> 1 (0) |
| expert | help_ogre | 3 / 3 -> 3 / 3 | 20.3 -> 18.0 | 1 (0) -> 0 (0) |
| expert | intimidate | 3 / 3 -> 2 / 3 | 19.3 -> 16.8 | 3 (0) -> 0 (0) |

| Item (plan §3.4 design 9, design 8) | Target | Base | P22 |
| --- | --- | --- | --- |
| Off-camera hits (attacker outside the camera's view at its windup), median share of the hits taken | under 20 % | 25 % (max 38 %) | **16 %** (max 37 %) |
| Thornwick hostile at the end of a help or intimidate run (`faction_hostile`) | never | (not recorded) | **never** (18 unassisted runs and the two assisted runs below) |
| The novice's tries at the Ogre King (deaths there, median) | 1-2 deaths | 0 | 0 (one death in 12 runs) |
| Damage per segment, forest (x maximum health, novice median) | <= 0.6 | 1.27 | 1.27 (no ranged enemy there: unchanged) |
| Damage per segment, ruins | <= 0.6 | 1.00 | 1.23 |
| The force branch's return leg inside the 240 s watchdog | 3 of 3 | novice 3 / 3, expert 1 / 3 | **novice 3 / 3, expert 3 / 3** |
| The expert on seeds 1-3 | runs | 10 / 12 completed | 11 / 12 completed (intimidate seed 3: the crown stage's watchdog) |

- Novice deaths 9 at P22 (base 9): wolves' lunges 4, the brace 2, a mage bolt 1, the King's slam 1,
  an archer's shot 1; by segment: forest 4, ruins 4, boss 1. Expert deaths 6 (base 14).
- Growth (novice median): HOLD 57 % at stage 2, FLEE or ROUTED 40 % at stage 3 (base 40 %; target
  50 %), time-to-kill ratio 0.56. CPU per tick p95 median 4.59 ms, max 7.81 ms; 0 errors, 0
  invariant failures.
- **Thornwick, assisted** (the plan's check: `help_cache:novice:1:assist`,
  `intimidate:novice:1:assist`, tag `p22_assisted`): both complete with 0 deaths, `faction_hostile`
  false, the village outcome as chosen, 0 errors and 0 warnings.

### Iteration 1 (tag `p22_iter1`, reverted)

| Change | Before -> after | Why |
| --- | --- | --- |
| `enemy.ogre` strike pause | 0.6-1.2 -> 1.2-1.8 s | The forest's damage: the ogre's smash and sweep come back to back |
| `enemy.wolf` strike pause | 0.6-1.2 -> 1.0-1.6 s | Wolves' lunges were 4 of the 9 novice deaths |
| `enemy.soldier` strike pause | 1.2-1.8 -> 1.6-2.2 s | The ruins' damage: the brace counter follows the same pause |
| `enemy.archer` strike pause | 0.6-1.2 -> 1.0-1.6 s | The courtyard's terrace archer shoots through the whole fight |

The novice half of the matrix answered it (11 runs; one crashed in the audio thread like the one
above; the expert half was stopped):

| Measure | P22 | Iteration 1 |
| --- | --- | --- |
| Forest damage per seed (novice, seeds 1 / 2 / 3) | 694 / 522 / 1,022 | 776 / 740 / 1,055-1,581 |
| Forest damage / maximum health, median | 1.27 | 1.42 |
| Forest deaths (novice runs) | 4 | 6 |
| Runs stopped by the forest's 240 s watchdog | 0 | 2 (help_cache novice seed 3, help_cache expert seed 1) |
| Ruins damage / maximum health, median | 1.23 | 1.15 |

Slower enemies make longer fights, not cheaper ones: the novice model takes the same share of the
blows whole, and the openings it punishes come less often, so the forest's fights ran longer and
cost more, and two of them ran out of the stage's 240 s. **Reverted** (the records keep P17b's
pauses). No second iteration: the remaining levers are the attacks' damage, which the novice
model's design (it takes a quarter of the blockable blows and 30 % of the dodgeable ones whole,
P17b) would need halved to reach 0.6, and the boss race P17b measured (the bot either always wins
or always loses at a given health) cannot be dialled to 1-2 deaths by a number. The segment damage
and the boss items stay missed, as at the end of P17b; the off-camera share, Thornwick and the
force branch's return leg are met.

## M6 gate (wave 14): the Valley matrix after the gate's fixes (tag `m6gate_final`)

**How it is measured.** As P22's: the M6-M9 matrix (novice and expert x {help_cache, help_ogre,
intimidate, force} x seeds 1-3, 24 unassisted runs, three at a time: `tools/run_bots.sh
--tag=m6gate_final --timeout=1500 --autoplay=2400 --jobs=3` with the 24 `policy:skill:seed` runs),
plus `intimidate:expert:4`, `:5` and `:6` (three more seeds of the cell the gate's review found
failing) and the plan's two assisted Thornwick runs (`help_cache:novice:1:assist`,
`intimidate:novice:1:assist`): 29 runs on the gate's code (`013dd9c`), with nothing else running in
the container. The review ran the same 24 + 2 runs on the merged wave (`17dbed3`); its numbers are
quoted where it gave them.

### What the gate changed that the bot sees

- **Seeded runs replay exactly, with or without audio** (the review's finding 2): the loading gate
  also waits for the level's navigation map, the autopilot and the bot do nothing while it holds,
  and headless runs sync navigation on the main thread. Every run's timeline moved, so a seed here
  is not the same run as that seed in an earlier batch: the tables compare cells, not runs.
- **A wolf pack broken by a giant that outmatches it routs** instead of coming back to harass
  (`tactics.outmatched_rout`; the wolf's ratio is 6, so from stage 2 on) (finding 4).
- **The bot's stall at an encounter** (P17b: with every living member out of reach for 8 s it walks
  on or takes its objective) now lasts while the giant stays within 15 m of the encounter, where a
  dodge past 6 m restarted it (finding 4).
- No balance number changed. The threat alerts' mix class (finding 3) is audio only.

### The matrix

| Skill | Policy | Completed: P22 -> review (`17dbed3`) -> gate | Human est. median (min), P22 -> gate | Deaths median (boss), P22 -> gate |
| --- | --- | --- | --- | --- |
| novice | force | 3 / 3 -> 3 / 3 -> 3 / 3 | 14.8 -> 15.2 | 0 (0) -> 0 (0) |
| novice | help_cache | 3 / 3 -> 3 / 3 -> 3 / 3 | 15.7 -> 15.0 | 1 (0) -> 0 (0) |
| novice | help_ogre | 3 / 3 -> 3 / 3 -> 3 / 3 | 15.0 -> 13.9 | 1 (0) -> 0 (0) |
| novice | intimidate | 3 / 3 -> 3 / 3 -> 3 / 3 | 12.7 -> 12.7 | 1 (0) -> 0 (0) |
| expert | force | 3 / 3 -> 3 / 3 -> 3 / 3 | 18.3 -> 18.4 | 0 (0) -> 0 (0) |
| expert | help_cache | 3 / 3 -> 3 / 3 -> 3 / 3 | 17.2 -> 18.5 | 1 (0) -> 0 (0) |
| expert | help_ogre | 3 / 3 -> 3 / 3 -> 3 / 3 | 18.0 -> 17.5 | 0 (0) -> 0 (0) |
| expert | intimidate | 2 / 3 -> 1 / 3 -> **3 / 3** | 16.8 -> 16.4 | 0 (0) -> 0 (0) |

### The review's finding 4: the expert's crown stage on the intimidate path

| Measure (expert, intimidate, seeds 1-3) | Review (`17dbed3`) | Gate |
| --- | --- | --- |
| The crown stage (s; its watchdog is 240 s) | 225.4 / watchdog / watchdog | **55.1 / 39.6 / 55.4** |
| "Gave up chasing" a Barrow warden wolf | 3-4 a run | 0 |
| Aware wolves near the giant at stage 3 (s, all of a run's): outmatched (harassing) / in Flee | 505-634 / 161-231 | 64-125 / 48-72 |

The review's base for comparison (`22ed6ca`, the same seeds): 156, 118 and 78 s. The novice's
intimidate crown took 107 and 74 s in the review, 45-50 s here; the help paths' 35-56 s there,
29-53 s here; the force runs' 50-99 s. Seeds 4 and 6 of the expert cell take the crown in 92.8 and
48.3 s (seed 5 stopped earlier, below). The gate tier replays the pre-crown save with this bot
(`tests/gate/test_barrow_crown.gd`): seeds 1 and 2 claim the crown in 90.2 and 85.7 s; with the
wolves' rout but the bot's 6 m stall both ran out the 240 s, a lone unbroken wolf harassing the
giant at the crown.

### The plan's Valley items

| Item (plan §3.4 design 9, design 8; §6.4) | Target | P22 | M6 gate |
| --- | --- | --- | --- |
| Off-camera hits (attacker outside the camera's view at its windup), median share of the hits taken | under 20 % | 16 % (max 37 %) | **20 %** (20.4 %, max 29.5 %): a miss by 0.4 points; the novice's runs 16.8 %, the expert's 20.9 % |
| Thornwick hostile at the end of a help or intimidate run (`faction_hostile`) | never | never | **never** (18 unassisted runs and the two assisted runs; the six force runs end hostile, as that branch means) |
| The novice's tries at the Ogre King (deaths there, median) | 1-2 deaths | 0 (one death in 12 runs) | 0 (one death in 12 runs) |
| Damage per segment, forest (x maximum health, novice median) | <= 0.6 | 1.27 | 1.23 |
| Damage per segment, ruins | <= 0.6 | 1.23 | 1.00 |
| The force branch's return leg inside the 240 s watchdog | 3 of 3 | novice 3 / 3, expert 3 / 3 | novice 3 / 3, expert 3 / 3 (the Deadfall stage 80-124 s and 86-178 s) |
| The expert on seeds 1-3 | 3 of 3 a policy, at most 2 deaths each | 11 / 12 completed | **12 / 12**, no death |

- Novice deaths 6 (P22 9): the brace 2, an archer's shot 2, a mage's bolt 1, the King's combo 1; by
  segment: ruins 5, boss 1. Expert deaths 0 (P22 6).
- Growth (novice median): HOLD 56 % at stage 2, FLEE or ROUTED 52 % at stage 3 (P22 40 %; target
  50 %), time-to-kill ratio 0.51. CPU per tick p95 median 3.63 ms, max 4.02 ms; 0 errors, 0
  warnings, 0 invariant failures, 0 teleports; 21 stuck events, all recovered.
- **Thornwick, assisted** (`help_cache:novice:1:assist`, `intimidate:novice:1:assist`): both
  complete with 0 deaths, `faction_hostile` false, the village outcome as chosen, 0 errors and 0
  warnings.
- **The off-camera share** is reported as a miss (plan §6.4). Each run here is a new run (the
  timelines moved) and a run's share spreads from 4 % to 30 %, so a 24-run median moves by a few
  points between batches; the gate's changes do not reach the ranged units (the expert intimidate
  cell's seeds 1-3 took the same hits, off camera and all, with and without the wolves' rout and the
  bot's stall: 10 of 37, 14 of 96, 17 of 98). P39's loop measures it again at M9 (FOLLOWUPS).
- **Seed 5 of the expert intimidate cell** (outside the plan's seeds) stopped in the forest at stage
  1: `quest.main:ogre` ran past its 240 s watchdog (a death to a hunter's slash, a rest at the
  Hollow's shrine, the forest's fight again), before the village - every policy of that seed plays
  the same forest - and before any of the gate's changes act (the wolves are not outmatched at stage
  1, and a kill objective never stalls). Recorded for P39 (FOLLOWUPS).

## M9 (P39), iteration 0: the world and the Valley before tuning (tags `p39_iter0_world`, `p39_iter0_valley`)

Plan M6-M9 §6.2-§6.4. The game as W22 left it (`wave-22`, 1c33b8e) with nothing tuned, measured by the
world bot after P39's measurement fixes (below; `docs/systems/P38.md`, "P39 (W23)"), on the bot of commit
`b6fc032`. Every Godot run went through `tools/gd.sh`, two at a time on the 4-CPU container beside the
other W23 lane's work, so wall times and the CPU and streaming numbers are indicative.

**How it is measured.**

```
# §6.2 stability
tools/run_bots.sh --preset=world_stability --jobs=1 --timeout=5400 --tag=p39_world_stability3   # w.peaceful:novice:1:assist --bot-loop, 3,600 s
tools/run_bots.sh --preset=stability --jobs=1 --timeout=2700 --tag=p39_valley_stability
tools/run_bots.sh w.campaign:novice:1:assist --jobs=1 --timeout=5400 --tag=p39_campaign
# §6.4 item 1: the world matrix (the novice on seeds 1-2: the plan's rule when wall time is short)
tools/run_bots.sh w.{peaceful,conqueror,mixed}:novice:{1,2} w.{peaceful,conqueror,mixed}:expert:{1,2,3} \
  w.order_{march,wood,crown}:novice:1 --jobs=2 --timeout=3600 --tag=p39_iter0_world        # 18 runs, --autoplay=7200
# the Valley matrix (regression), as the M6 gate ran it: 24 runs, two at a time (two --jobs=1 streams
# of the same tag, so the full check could run beside the first)
tools/run_bots.sh {help_cache,help_ogre,intimidate,force}:{novice,expert}:{1,2,3} --jobs=1 --timeout=1500 \
  --autoplay=2400 --tag=p39_iter0_valley
python3 tools/bot_report.py ".userdata/godot/app_userdata/Giantborn- Age of Titans/bot_runs/p39_iter0_world" \
  world_targets world_summary world_segments world_bosses world_growth world_lone world_deaths
```

(the brace expansions are written out as single runs on the command line)

### What P39 changed in the bot before measuring (plan §3.23: measurement mistakes and mechanics the bot never tried)

All listed in `docs/systems/P38.md`, "P39 (W23)", each with its slow test (`tests/slow/test_bot_measures_p39.gd`):

| Change | Why (what P38's runs or P39's first runs showed) |
| --- | --- |
| Formation lock samples only while a formation is engaged with the giant | P38 counted every lock while any formation lived in the loaded world |
| §6.4's growth shares measured directly (lone humans, formations with their banner, lesser-only music), and the lone humans by archetype and state | P38 had them only through the AI-state histogram, where pikemen and a lone soldier share an archetype |
| The boss fights' damage by source | the M8 release check's question (the Iron Regiment's ballistae, about 85 %) |
| An engine's throw is no slotted ability in the ability share | it inflated the share's denominator |
| Siege disruption at stage 6 (strike, seize, throw an engine) | P38's runs threw 0-1 engines (§6.4: at least 2 per run reaching stage 6) |
| Waystones and shrines within 50 m walked into on the way | P38's runs lit few stones, so fast travel never had a visited stone near a far goal |
| A loop's next game counts its rewards afresh | the first 60-minute run stopped at its first loop on a false "reward granted twice" |
| The abilities' look waits for a free tick from stage 4 | the novice's light chains spent its looks: Titan Stomp 0 of 9 ready windows |
| Shots at an enemy above reach only along a clear line, from a spot chosen by it | the second 60-minute run stood 964 s under the toll fort's tower, every bolt striking its deck |
| A lone big foe (boss, troll, rival giant) within reach draws the roar and the area blows from stage 4 | the first two matrix runs died 6 and 7 times to Harrok with Earthquake never used |
| Load node counts kept with the level and place | a world load's count depends on the chunks around it |

### Stability (plan §6.2)

| Run | Result | Notes |
| --- | --- | --- |
| The Valley, 30 minutes (`--preset=stability`: help_cache novice assisted, `--bot-loop`) | **pass** | 1,800 s simulated in 832 s of wall; three loops completed (help_cache 507 s, help_ogre 473 s, intimidate 490 s); exit 0; no breach, no `world_blocked`, no duplicated reward, no invariant failure; nodes after each load 1,552 / 1,559 / 1,559 / 1,552 (0.5 %), orphans 0; 0 errors, 0 warnings; 0 deaths, 0 teleports, 2 stuck events (recovered); CPU per tick p95 5.18 ms |
| The campaign hand-over (`w.campaign:novice:1:assist`: the Valley's New Game, the Kings' Door, Brannock's oath, then on) | **pass** | the Valley in 503 s, the Kings' Door, the march sworn to Edda at 612 s, and on to the Stone Throne (2,016 s simulated, 1,152 s wall, campaign complete); exit 0, no breach, no invariant failure, 0 errors, 0 warnings, 0 deaths; its two loads are two levels (the Valley 1,552 nodes, the world 1,118) |
| The world, 60 minutes (`--preset=world_stability`) - first try (the P38 bot) | stopped (exit 3) | a false "reward granted twice" at the loop's second game: the bot's fix (above); not a game fault |
| The world, 60 minutes - second try | the plan's criteria held but one: the node count | 3,600 s simulated, the first game complete in 2,346 s, the second (conqueror) under way; exit 0, no `world_blocked`, no duplicated reward, no invariant failure, 0 errors, 0 warnings; one `bot_failed` breach (the march's toll fort tower, 964 s: the bot's fix above) and its reload by the toll fort (1,810 nodes against the start's 1,116 - a different place, see the load samples' change); the two starts 1,116 / 1,123 (0.6 %) |
| The world, 60 minutes - on the matrix's bot (`p39_world_stability3`, `9e2105b`) | **pass** | 3,600 s simulated in 2,439 s of wall, exit 0; two loops completed (peaceful in 1,591 s and conqueror in 1,280 s, both with 0 deaths; the mixed one under way at the end); no breach, no `world_blocked`, no duplicated reward, no invariant failure (the lock and targeting invariant included); 3 loads, 1,116 / 1,123 / 1,123 nodes at the Kingsgate shelf (0.6 %), orphans 0; 0 errors and 0 warnings; 0 teleports, 8 stuck events (recovered); CPU per tick p95 7.77 ms |

The world processes print, after their `AUTOPILOT_RESULT`, Godot's exit report of leaked resources
("ObjectDB instances leaked at exit", "N resources still in use at exit", Jolt shapes and dummy meshes):
static caches (`EncounterDirector._scene_cache`, `WorldRoot._preloaded`) still hold their scenes at quit.
They come after the run's own error count (0) and W22's smoke run printed them too; the other W23 lane's
P38 hand-over reports them. The table's 0 errors and 0 warnings are the run's own counter; the exit report is a
separate open item (FOLLOWUPS, "From the M9 gate review (lane review)", owner P40; M9 gate, lane review).

### The world matrix (plan §6.4 item 1)

18 unassisted runs, `--autoplay=7200` and 3,600 s of wall time each, two at a time: the novice on seeds
1-2 of the three presets, the expert on seeds 1-3, and `world_orders` (each oath first, seed 1). No run
crashed, met an invariant failure, an error or a warning, or a duplicated reward; one stop was
diagnosed `world_blocked` (below). Every run but one stopped on its watchdog: six deaths on one main
stage, or the stage's time limit.

| Skill | Assisted | Preset | Oaths | Completed | Human est. median (min) | Raw median (min) | Deaths median | world_blocked |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| expert | no | conqueror | march:force,wood:slay | 0 / 3 | - | - | 2 | 1 |
| expert | no | mixed | march:intimidate,crown:sabotage | 0 / 3 | - | - | 5 | 0 |
| expert | no | peaceful | march:help,wood:drive | 0 / 3 | - | - | 5 | 0 |
| novice | no | conqueror | march:force,wood:slay | 0 / 2 | - | - | 7 | 0 |
| novice | no | mixed | march:intimidate,crown:sabotage | 0 / 2 | - | - | 7 | 0 |
| novice | no | peaceful | crown:breach,wood:slay | 0 / 1 | - | - | 5 | 0 |
| novice | no | peaceful | march:help,crown:parley | 0 / 1 | - | - | 6 | 0 |
| novice | no | peaceful | march:help,wood:drive | 1 / 2 | 41.0 | 30.9 | 6 | 0 |
| novice | no | peaceful | wood:drive,march:force | 0 / 1 | - | - | 6 | 0 |

Where each run stopped:

| Run | Stage reached | Stopped at | Why | Deaths (by whom) | Human est. (min) |
| --- | --- | --- | --- | --- | --- |
| w_peaceful_novice_1 | 6 | Harrok's duel | 6 deaths | 6 (Harrok 6) | 37.4 |
| w_peaceful_novice_2 | 6 | - | completed | 5 (Harrok 4, troll 1) | 41.0 |
| w_conqueror_novice_1 | 5 | the den | 6 deaths | 7 (the Matriarch 6, soldier 1) | 20.2 |
| w_conqueror_novice_2 | 5 | the den | 6 deaths | 7 (the Matriarch 6, troll 1) | 19.8 |
| w_mixed_novice_1 | 5 | the crown's meeting | 6 deaths | 6 (ballistae 5, soldier 1) | 19.9 |
| w_mixed_novice_2 | 6 | Harrok's duel | 6 deaths | 8 (Harrok 6, rival_giant 2) | 28.5 |
| w_peaceful_expert_1 | 6 | Harrok's duel | watchdog | 5 (Harrok 4, soldier 1) | 66.7 |
| w_peaceful_expert_2 | 4 | the march (toll fort) | 6 deaths | 6 (the toll fort 5, soldier 1) | 22.9 |
| w_peaceful_expert_3 | 4 | the march (toll fort) | watchdog | 5 (the toll fort 4, mage 1) | 24.3 |
| w_conqueror_expert_1 | 5 | the den | watchdog | 2 (ogre 1, the Matriarch 1) | 25.9 |
| w_conqueror_expert_2 | 5 | the den | watchdog | 1 (ogre 1) | 26.7 |
| w_conqueror_expert_3 | 5 | the den | watchdog | 2 (archer 1, troll 1) | 26.1 |
| w_mixed_expert_1 | 6 | Harrok's duel | watchdog | 5 (Harrok 4, troll 1) | 34.1 |
| w_mixed_expert_2 | 6 | Harrok's duel | watchdog | 5 (Harrok 5) | 35.7 |
| w_mixed_expert_3 | 6 | Harrok's duel | watchdog | 4 (Harrok 4) | 32.3 |
| w_order_wood_novice_1 | 4 | the den | 6 deaths | 6 (the Matriarch 6) | 17.2 |
| w_order_crown_novice_1 | 4 | the crown's meeting | watchdog | 5 (ballistae 5) | 25.1 |
| w_order_march_novice_1 | 6 | Harrok's duel | 6 deaths | 6 (Harrok 6) | 31.2 |

`w_conqueror_expert_2`'s stop is the matrix's one `world_blocked`: its den stage ran out of time with
the giant 375 m south-west of the den, where the diagnosis found no titan path back (layers 112, the
stage-5 mask) - the bot had left the den in its last 180 s, which no note records (no trace was taken).
The other two conqueror experts ran out the same stage in the den.

### The targets (plan §6.4 item 2)

`python3 tools/bot_report.py <p39_iter0_world> world_targets`:

| Target (plan §6.4) | Value | Met |
| --- | --- | --- |
| Completion, novice: at least 2 of 3 seeds per preset | peaceful 1 / 2, conqueror 0 / 2, mixed 0 / 2 | **miss** |
| Completion, expert: 3 of 3, at most 2 deaths each | peaceful 0 / 3 (deaths max 6), conqueror 0 / 3 (deaths max 2), mixed 0 / 3 (deaths max 5) | **miss** |
| Every first-oath order completes | crown no (breach), march no (breach), wood no (breach) | **miss** |
| Human estimate of the main path 75-140 min (novice median, completed runs) | 41.0 min (raw 30.9; per preset peaceful 41.0, conqueror -, mixed -) | **miss** |
| Each §5.15 segment within its range (novice median) | Opening 4.3 (7-14); First oath 9.1 (10-30); Second oath 11.2 (18-35); Growth to 5, roaming 5.6 (0-40); Stonehold 10.9 (15-32) | **miss** |
| Deaths: 1-3 per boss attempt sequence (novice median) | battle not met; matriarch median 3.0 (runs 6/6/0/0); harrok median 6.0 (runs 6/6/4) | **miss** |
| Deaths: at most 2 in any other segment (novice) | max 6 (w_mixed_novice_1 Second oath) | **miss** |
| Lone humans flee or rout >= 70 % of their engaged time, stages 4-6 (pooled) | 3 % (melee only, archers and mages left out as §5.14 keeps them at range: 0 % of 256 s) | **miss** |
| Formations hold or brace >= 50 % of their engaged time while the banner lives (pooled) | 82 % | met |
| At least half of the locks at stages 4-6 are formation groups or banners while a formation is engaged (pooled) | 75 % | met |
| At least 2 engines thrown per run that reaches stage 6 | 7 of 7 runs (per run 8/4/4/4/4/4/4) | met |
| Off-camera share of the hits taken under 20 % | median 12 % (pooled 12 % of 3129 hits) | met |
| Music in combat under 25 % of stage 4-6 time among only lesser enemies (pooled) | 38 % | **miss** |
| Every slotted ability used at least once a run | never used when ready, by runs: boulder_hurl 14, sweeping_blow 12, crag_hurl 8, titan_stomp 7, crushing_grip 7, heavy_footfall 5, formation_sweep 4, rampart_grip 4, stone_skin 3, titan_surge 2, thunder_roar 1 | **miss** |
| No ability over 40 % of ability damage | max 65 % (titan_stomp, w_conqueror_novice_1) | **miss** |
| Worst streaming work frame <= 12 ms (headless; two runs at a time on 4 shared CPUs) | 33.6 ms | **miss** |
| Loaded margin >= 200 m and no thrash | min 254 m, thrash 0 | met |
| CPU per tick p95 <= 8 ms | median 7.16 ms, max 9.92 ms | **miss** |

The rows the report does not judge: the XP and equipment budget tests (margins of at least 50 XP) pass
in the default tier of this commit's check; the Valley's items are the Valley matrix's (below).

### Why the misses (iteration 0)

Each cause below is what the runs show; "bot" marks a miss that measures the bot rather than the game
(plan §3.23: fixed in the bot before iteration 1's matrix), "game" one the tuning plan answers in data.

- **Harrok (game).** Every run that reached the Moot stopped at its duel but one: the novice died there
  6, 6 and 6 times (`w_peaceful_novice_1`, `w_mixed_novice_2`, `w_order_march_novice_1`) and 4 times
  in the one completed run, which won on its fifth try; the expert's peaceful run and its three mixed
  ones ran out the duel's 626 s after 4-5 deaths each. The overhead chop is the killing blow in 28 of
  the matrix's 39 deaths to Harrok and deals most of what he deals to the novice (63-77 % of the damage
  taken in his duel; the expert's 38-52 %). It is unblockable, 120 power, an 18 m line 5.8 m wide after a 1.4 s windup: at
  stage 6 (capsule radius 3.7 m) it strikes anything within 6.6 m of its line, so only a dodge timed into
  its i-frames (0.10-0.30 s of the roll) or carried 6.6 m sideways escapes it; the novice dodged 7 and
  12 times in its two peaceful runs. Each death reloads at the Moot's foot and the duel starts again
  from his full 5,000 health: the novice's attempts reached his phase 2 (half health or two poise
  breaks) in 1 of 6, 1 of 6, 3 of 6 and 2 of 5 (the won run), the expert's in 1-2 of 5-6.
- **The Troll Matriarch (game).** Driven out at stage 4 (`w_order_wood_novice_1`, the wood's oath
  first) she killed the novice 6 times (her stomp 4, her sweep 2) and never reached her phase 2 or the
  drive-out's 60 %. Slain at stage 5, both conqueror novices died 6 times in her bowl
  (11 of their 12 attempts reached her phase 2; the killing blows: her stomp 4, the whelps and their
  throws 4, the frenzy 3, the sweep 1); the three conqueror experts took 0-2 deaths but never brought her to phase 2
  in the den's 745 s (13,989 / 25,347 / 17,180 damage dealt in the den, whelps included): her
  regeneration (25 hp/s, 40 in phase 2, stopped only by 8 s of Burning beside one of three braziers)
  matches what the giant deals, as the M8 gate's F37 measured at stage 4. Driven out (the peaceful
  path, at stage 5) she fled in 112 s with no death.
- **Ballistae: the Ballista Ridge and the Iron Regiment (game).** `w_mixed_novice_1` died 5 times in a
  row to the ridge's ballistae on the way to the crown's meeting at stage 5, 50-75 s apart (the run
  counts 5 engines destroyed over those tries). `w_order_crown_novice_1` (the crown breached first, at
  stage 4) fought the Iron Regiment five times and died five times, every time to a fort ballista: the
  ballistae dealt 4,233 of the 5,472 the giant took in the battle (77 %; the M8 release check's 85 %),
  the battle never reached the Charge, and the bot gave up its ranged blows at the east and west
  ballistae and at the wall's two crews 15 times (8 s each without harm: from the bailey at stage 4
  nothing it throws reaches them). The bar the Wall leaves is 62 % of 14,080 (the M8 release check's
  8,760: the Charge, the Last Stand, four ballistae and the two crews), above the Charge's 60 %: with
  no engine or crew broken, the Charge never comes. The bolt is 90 power, 140 poise, unparryable,
  along a 140 m line.
- **The toll fort for the expert (bot).** The expert's runs that died there (`w_peaceful_expert_2`, 6
  deaths; `_3`, 5 deaths and the stage's watchdog) swung 68 and 56 light attacks in the whole run where
  the novice runs swung 213-253, and blocked 197 and 221 times: P17a's expert answers every blow aimed at
  it within 12 m and every shot at any range (a rule set for the Valley's handfuls of enemies), so before
  a pike formation with a tower of archers over it there is always a block or a dodge planned within
  20 ticks and it seldom attacks; the abilities' look also waits for the giant out of a block, so
  Sweeping Blow was used 0 and 1 times in 216 and 198 ready windows. The novice runs crossed the same
  fort at the same stage with no death. Its archers dealt 4,939 and 4,180 of the 9,090 and 8,500 the
  expert took in those runs. The skill ceiling is therefore not one in the world yet: the expert's
  completion row measures this rule, not the game.
- **Pace (game content and the bot's straight path).** The one completed novice run took 41.0 minutes
  by the human estimate (30.9 raw); its segments: the opening 4.3 min (target 7-14), the first oath 9.1
  (10-30), the second 11.2 (18-35), the growth to 6 and roaming 5.6 (0-40, met), the Stonehold 10.9
  (15-32). The bot walks straight from objective to objective (`--bot-explore` 0, as the matrix's
  presets): exploration is measured in the targeted run below.
- **Lone humans (game, and the measure's scope).** Pooled over the runs, lone humans fled or routed
  3 % of their engaged time at stages 4-6, the melee ones 0 % of 256 s (by archetype, `lone_states`:
  archers 7,010 s engaged and 2 % fled, mages 1,134 s and 10 %, soldiers 302 s and none). A lone soldier's awe costs 35
  of its 70 morale once, leaving 35 above its flee threshold of 25, so a lone soldier fights a stage-4
  giant to the end (the soldier record is shared with the Valley, where awe applies from stage 3: its
  ratio to a stage-3 giant is 4.4). Most of the pooled time is the toll fort's tower archers, which hold
  the tower by design (M7b B3) and shoot on: the two experts that stalled at the fort had lone humans
  engaged with them for 1,339 and 1,500 s.
- **Music among lesser enemies (audio data).** 38 % of the time among only lesser enemies at stages
  4-6 was in `combat` (target under 25 %): all of it in the mixed runs' Aldmere stretches
  (`w_mixed_novice_2` 65.8 of 65.9 s, `w_mixed_expert_2` 20.4 of 20.4 s, the ridge and its crews), 48 % of
  `w_peaceful_expert_2`'s, 0-23 % elsewhere. Not a §6.4 data lever (the music's
  intensity rules are P28's mix data): reported for the music's owner.
- **Abilities (bot).** Never used when ready, by runs (of 18): Boulder Hurl 14 (its rule wants a locked
  archer beyond 10 m or an elevated target), Sweeping Blow 12, Crag Hurl 8, Titan Stomp 7, Crushing
  Grip 7, Heavy Footfall 5, Formation Sweep 4, Rampart Grip 4, Stone Skin 3, Titan Surge 2, Thunder
  Roar 1; with few abilities used, one
  takes most of the ability damage (Titan Stomp 65 % in `w_conqueror_novice_1`). P17b kept every player
  number; this is the bot's ability policy.
- **Streaming and CPU (the container).** The worst work frame (33.6 ms) and the runs' CPU per tick p95
  over 8 ms (median 7.16 ms, max 9.92 ms) were measured with two bot runs and the other lane's builds on 4 CPUs; the
  loaded margin (254 m minimum) and thrash (0) are met. The other W23 lane measures the world walk's
  work frame alone (P39f, "web").

### Targeted measurements (plan §6.4 item 3; FOLLOWUPS "From the M8 release check" and "From the M8 gate review")

On the bot of `9e2105b` (the matrix's, plus each boss attempt's lowest health share), the novice
unassisted, one run at a time beside the 60-minute run; `tools/run_bots.sh <run> --jobs=1 --timeout=3600
--tag=<tag> --extra="<args>"`:

| Tag | Run and arguments | What it measures |
| --- | --- | --- |
| `p39_ir4` | `w.order_crown:novice:2`, `--bot-until=oath.crown.done` | the Iron Regiment at stage 4 (the crown breached first; seed 1 is the matrix's `w_order_crown_novice_1`) |
| `p39_ir5` | `w.peaceful:novice:1`, `--bot-oaths=march:help,crown:breach --bot-until=oath.crown.done` | the Iron Regiment at stage 5 |
| `p39_mat4_slay` | `w.peaceful:novice:1`, `--bot-oaths=wood:slay,march:intimidate --bot-until=oath.wood.done` | the Troll Matriarch slain at stage 4 |
| `p39_mat4_drive` | `w.order_wood:novice:2`, `--bot-until=oath.wood.done` | the Matriarch driven out at stage 4 (seed 1 is the matrix's `w_order_wood_novice_1`) |
| `p39_skarn5`, `p39_skarn6` | `w.peaceful:novice:1`, `--bot-skarn=5` / `6`, `--bot-until=world.skarn.saved` | the siege of Skarn at stages 5 and 6, its five engines broken first |
| `p39_explore30` | `w.peaceful:novice:1:assist`, `--bot-explore=0.3` | what exploring adds to the pace |

**The Iron Regiment (the M8 release check's R3).** Neither stage wins it, and the bar never falls far:

| Run | Stage | Battle attempts | Each attempt's lowest bar | Deaths (all in the crown's stage) | Damage the giant took in the battle |
| --- | --- | --- | --- | --- | --- |
| `w_order_crown_novice_1` (matrix) | 4 | 5 | not measured (before `lows`) | 5, all fort ballistae | 5,472: ballistae 4,233 (77 %), soldiers 1,239 |
| `p39_ir4` (`order_crown`, seed 2) | 4 | 5 | 87 %, 90 %, 80 %, 75 %, 76 % | 5: ballistae 3, the pikes' brace 2 | 4,161: ballistae 2,822 (68 %), soldiers 1,339 |
| `p39_ir5` (peaceful, then the breach) | 5 | 1 | 84 % | 6: ballistae 5 (three before the battle engaged, two after), a wall archer 1 | 281 in the one engaged attempt; 7,899 in the battle's stage |

No run reached the Charge (no phase change), broke an engine (0 destroyed, 0 thrown: siege
disruption is a stage-6 permission) or harmed a wall crew: the bot gave up its ranged blows at the
fort's ballistae and the wall crews 15 times in each stage-4 run and 4 times at stage 5. Unassisted, the
novice does not fell the Wall either (its lowest bars 75-90 %; the M8 release check's assisted run
reached 62 %, the Wall felled and nothing that shoots). The ballistae are the battle's killer at both
stages (147 engine shots at the giant in the stage-5 run). Iteration 1's ballista and Charge changes
(the plan, below) answer this; the battle's lows are the check.

**The Troll Matriarch at stage 4 (the M8 gate's F37, deferred to P39).** With the stall gone (F36) and
the bot's fire rule (a brazier broken while she stands within 8 m of it):

| Run | Resolution | Attempts | Each attempt's lowest health | Deaths | Result |
| --- | --- | --- | --- | --- | --- |
| `w_order_wood_novice_1` (matrix) | drive | 6 | not measured | 6 (her stomp 4, her sweep 2) | stopped on its sixth death; no attempt reached her phase 2 (half health) |
| `p39_mat4_drive` (`order_wood`, seed 2) | drive | 4 | 66 %, 70 %, 69 %, 60 % | 3 (her sweep 3) | driven out on the fourth attempt (fled at 0.596), 342 s in the den |
| `p39_mat4_slay` (peaceful, the wood slain first) | slay | 6 | 77 %, 46 %, 53 %, 50 %, 49 %, 48 % (open) | 6 (her frenzy 3, her stomp 2, her sweep 1) | stopped: phase 2 in four attempts, never under 46 % |

At stage 4 the drive-out is within reach (one run of two, with 3 deaths) and the slay is not: in her
phase 2 (40 hp/s) the giant held her at 46-53 % until her frenzy killed it. Iteration 1's regeneration
change (25 / 40 -> 15 / 25 hp/s) is aimed there; the slay and drive runs above are its check, with the
den's 1-3 deaths per sequence as the target.

**The siege of Skarn (FOLLOWUPS: "The siege of Skarn's pace is untuned").** The bot takes Ulfra's plea
on its way to the Standing Stones (stage 5) or arrives at stage 6, then breaks the line's five engines
nearest first while defending:

| Run | Stage | Siege | Deaths | Engines broken | What happened |
| --- | --- | --- | --- | --- | --- |
| `p39_skarn5` | 5 | started 70,080 (1,168 s), not ended when the run stopped 525 s later | 6 (catapult stones 3, ballista bolts 2, a rider's charge 1) | 3 (the same ballista three times: each death's reload brings the line back as the last checkpoint saw it) | the line's 119 shots went at the giant, so no longhouse fell (the event's fail needs two) and the line never broke |
| `p39_skarn6` | 6 | started on arrival (the bot fast-travelled to Skarn's waystone from the Standing Stones: the first fast travel in P39's runs), saved 60 s later | 0 | 5 of 5, all seized and thrown | 6 shots at the giant, 1,065 damage taken, the line routed as its last engine fell |

At stage 6 the siege is a minute of throwing engines, the growth showing; at stage 5 the line's five
engines and its riders kill the novice before it breaks them (catapult stones 2,424 and ballista bolts
2,573 of the damage taken there). The siege is the player's choice at stage 5 (Ulfra's plea), so it is
tuned for a fair fight rather than removed: iteration 1's ballista change and a lighter catapult stone
(below), checked with `p39_skarn5` again; the halls' health and the fail timer stay (no longhouse fell
in either run).

**The Iron Regiment's web aggregate (11,740 against the plan's about 12,300; FOLLOWUPS).** Kept for
iteration 0. The battle's phases are fractions of its own aggregate, so the web's composition (the
Wall's formations at 0.7, the guard at 0.5, so the bailey fits the web's 20 formation members) moves no
phase threshold; its 4.6 % short of the plan's figure is a shorter Wall and Last Stand, not a different
fight. The battle is not yet won on either composition (above), so the web aggregate is revisited with
iteration 1's Charge threshold, which is set from both aggregates. (Corrected after the report part's review:
the thresholds stay the same fractions, but the web's smaller Wall leaves the bar at about 0.67 of its aggregate
after the Wall against the desktop's 0.622, so the web's composition does change how far the bar sits from the
Charge's 0.6. The aggregate was kept by decision; the threshold that both compositions need is in "Left for the
confirmation phase" below.)

### P38's findings (the hand-over in `docs/systems/P38.md`)

- **Engines thrown**: met. P39's siege disruption at stage 6 (strike, seize, throw) gives 4-8 engines
  thrown in each of the 7 runs that reached stage 6 (P38: 0-1).
- **The formation lock share**: met, 75 % pooled. P38 sampled every lock while any formation lived in
  the loaded world (4-41 %); P39 samples only while one is engaged with the giant, and the bot's lock
  rule (the Valley's) already locks the group it fights.
- **Fast travel**: never used in the matrix (0 in 18 runs), though the bot now walks into the waystones
  and shrines within 50 m of its way (4-13 lit a run); the targeted stage-6 Skarn run used it once (from
  the Standing Stones' shrine to Skarn's waystone, the siege's goal). Its rule takes the map's Travel to
  a goal more than 600 m off with a visited stone within 200 m of the goal; every far goal of every preset's main path
  is a first visit (the oaths' places, the Ironway, the Stones, the Moot), and a death's reload puts
  the giant at the checkpoint beside its fight. Fast travel is a player's return trip (a forge, a
  shrine, an old oath's place), which the main path does not make (the exploration run below made none
  either). Not a balance item.
- **Fights the bot gives up** (by rule, 0-15 a run): chases given up after 20 s (trolls of the
  woodcutters' camp and the wanderers 15, the toll fort's pikes and archers 7, scouts 4, the raider
  ogre 3), and ranged blows given up after 8 s without harm - all but three of them the Iron Regiment's
  fort ballistae and wall crews in `w_order_crown_novice_1` (15), which is that battle's stop (above).
  The toll fort's tower archers took 5 failed shot spots in `w_peaceful_expert_3` (the clear-line rule
  moving on, as designed).
- **The pace** (§6.4: the human estimate of the main path 75-140 min; P38: 23-42 min, "a bot's, not a
  player's"). The target is judged, as written, on the novice's unassisted runs that complete: 41.0
  min (the one completed run, 30.9 raw). What exploring adds was measured on one seed with the assist
  (so that no run stops on the way): explore 0 (the 60-minute run's first game) 36.0 min, 26.5 raw;
  `--bot-explore=0.3` (30 % of each oath region's places before its oath, `p39_explore30`) 39.5 min,
  29.6 raw, 21 places discovered, no death, no fast travel - 3.5 minutes more. Neither is near 75: the
  main path is short when played straight, and the rest of §5.15's estimate is content the main path
  does not ask for (sealed places, cairns, side quests, the third oath). No §6.4 data lever lengthens
  the main path without slowing growth or adding fights the targets do not ask for, so this miss is
  the report's (`docs/HOW_IT_PLAYS.md`), not the tuning plan's; the 100 % exploration run
  (`targeted.sh explore100`) is left for when the report wants the upper bound.

### The Valley matrix (regression; plan §6.4 item 1)

The M6 gate's matrix again (novice and expert x the four outcomes x seeds 1-3, 24 unassisted runs,
`--timeout=1500 --autoplay=2400`), on this branch's bot (its P39 changes act from stage 4 or in the
world only, so the Valley's rules are W22's); tag `p39_iter0_valley`, `python3 tools/bot_report.py
<batch> summary targets growth`:

| Skill | Policy | Completed: M6 gate -> P39 | Human est. median (min), M6 gate -> P39 | Deaths median (boss), M6 gate -> P39 |
| --- | --- | --- | --- | --- |
| novice | force | 3 / 3 -> 3 / 3 | 15.2 -> 14.9 | 0 (0) -> 0 (0) |
| novice | help_cache | 3 / 3 -> 3 / 3 | 15.0 -> 15.0 | 0 (0) -> 0 (0) |
| novice | help_ogre | 3 / 3 -> 3 / 3 | 13.9 -> 14.0 | 0 (0) -> 0 (0) |
| novice | intimidate | 3 / 3 -> 3 / 3 | 12.7 -> 12.6 | 0 (0) -> 0 (0) |
| expert | force | 3 / 3 -> **2 / 3** | 18.4 -> 18.1 | 0 (0) -> 0 (0) |
| expert | help_cache | 3 / 3 -> 3 / 3 | 18.5 -> 18.8 | 0 (0) -> 0 (0) |
| expert | help_ogre | 3 / 3 -> 3 / 3 | 17.5 -> 17.2 | 0 (0) -> 0 (0) |
| expert | intimidate | 3 / 3 -> 3 / 3 | 16.4 -> 16.4 | 0 (0) -> 0 (0) |

| Item (plan §3.4, §6.4; `docs/HOW_IT_PLAYS.md`) | Target | M6 gate | P39 iteration 0 |
| --- | --- | --- | --- |
| Off-camera hits, median share of the hits taken | under 20 % | 20 % (a miss by 0.4 points) | 19 % |
| Thornwick hostile at the end of a help or intimidate run | never | never | never (18 runs) |
| The novice's tries at the Ogre King (deaths there, median) | 1-2 deaths | 0 | 0 |
| Damage per segment, forest / ruins (x maximum health, novice median) | <= 0.6 | 1.23 / 1.00 | 1.23 / 1.00 |
| The force branch's return leg inside the 240 s watchdog | 3 of 3 | novice 3 / 3, expert 3 / 3 | novice 3 / 3 (the Deadfall 80, 124 and 221 s), expert **2 / 3** (113 and 115 s; seed 2 ran out the watchdog, below) |
| The expert on seeds 1-3 | 3 of 3 a policy, at most 2 deaths each | 12 / 12, no death | 11 / 12, no death |
| Soldiers in FLEE or ROUTED at stage 3 (novice median) | at least 50 % | 52 % | **38 %** (runs 11-61 %) |

- Novice deaths 5 (M6 gate 6), all in the ruins: the brace 2, an archer's shot 2, a mage's bolt 1.
  CPU per tick p95 median 5.47 ms, max 5.93 ms; 0 errors, 0 warnings, 0 invariant failures; one
  teleport (`force_expert_3`), 26 stuck events, all recovered.
- **The stage-3 flee share** read 40 % at P22 and 52 % at the M6 gate: a run's share spreads 11-61 %,
  so a 12-run median moves by more than the target's margin between batches. The world soldier record
  of iteration 1's plan would leave the Valley's soldiers as they are; if the Valley's share is to be
  held above 50 %, the shared `enemy.soldier`'s awe loss is the lever for both (a stage-3 giant is 4.4
  times a soldier's height), checked with this matrix.
- **The expert's force run on seed 2** stopped on the Deadfall stage's 240 s watchdog with no death
  (health 525 of 935). Replayed with a trace (`p39_valley_trace`, `--bot-trace=2`; the same stop at
  the same tick): about 206 s of the stage went to fights with the ruins' patrol and gate guards on the
  way back from Kingsfall (the patrol's mage and archers, the gate soldiers in HOLD, the patrol captain),
  and the giant was 17 m from the deadfall when the watchdog ran out. The expert's other two force runs
  took 113 and 115 s, the M6 gate's 86-178 s; the novice's seed 3 took 221 s. A slow expert fight, not
  a blocked path: the bot changes of iteration 1's plan (the expert's answers to blows) are re-checked
  on this seed.

### The plan for iteration 1

**The bot first** (plan §3.23: these misses measure the bot; each with its slow test, then the expert's
nine runs again before any number is judged):

| Bot change | Why (iteration 0) |
| --- | --- |
| From stage 4 the expert answers only blows that can land on it soon (its attacker within the blow's range of the giant's capsule, a shot only when no blow of its own is under way), and a planned answer never holds its attack off for more than about a second | the toll fort: 68 and 56 light attacks a run against the novice's 213-253, 197 and 221 blocks, 6 and 5 deaths where the novice had none |
| The abilities' look from stage 4 may release a block to cast | Sweeping Blow 0 and 1 of 216 and 198 ready windows in those runs, the expert blocking at every look |
| The ability policy covers every slotted ability: Boulder Hurl and Crag Hurl at shooters on walls and towers and at engines, Sweeping Blow and Formation Sweep at a formation's front, Heavy Footfall / Titan Stomp at a crowd or a big foe | of 18 runs, 14 never used Boulder Hurl when ready, 12 Sweeping Blow, 8 Crag Hurl, 7 Titan Stomp; one ability took 65 % of a run's ability damage |
| The Matriarch slain: with no brazier within 8 m of her, the giant draws her to one (stands beyond it) before breaking it | F37 asks for the fire "used as designed, a human-like policy"; the experts' 745 s at the den never reached her phase 2 |

**Then the data** (plan §6.4 item 3; every number within the spec's windup floors, no behaviour
removed):

| Change | From -> to | Reason | Checking runs |
| --- | --- | --- | --- |
| `ability.harrok_chop` power | 120 -> 95 | the killing blow in 28 of 39 deaths to Harrok and 63-77 % of what he dealt to the novice; the windup (1.4 s) and the 18 m line stay | `w.{peaceful,mixed}:novice:{1,2}` and the mixed and peaceful experts (the five runs that reached him): deaths per duel 1-3 (novice median), the expert at most 2 |
| `enemy.harrok` health | 5,000 -> 4,300 | the novice's attempts reached his phase 2 in 1-3 of 5-6; the yield comes at 25 % or the third poise break | as above, with each attempt's lowest health share (`lows`, P39) |
| `enemy.troll_matriarch` `regeneration.hp_per_s` / `phase_hp_per_s.2` | 25 / 40 -> 15 / 25 | her regeneration matches the giant's damage (F37 at stage 4, the conqueror experts at stage 5); `brazier_burn_s` stays 8 | `w.conqueror:{novice,expert}:{1,2,3}`, the stage-4 slay and drive runs (`p39_mat4_*`): deaths in the den 1-3 |
| the Matriarch's phase-2 `summon` | 3 -> 2 | 11 of the conqueror novices' 12 attempts died in her phase 2; the whelps and their throws were 4 of the 12 killing blows | as above |
| `ability.ballista_bolt` power / poise | 90 / 140 -> 60 / 100 | 5 deaths in a row on the Ballista Ridge (`w_mixed_novice_1`); about 85 % of the Iron Regiment's damage (the M8 release check) | `w.mixed:novice:{1,2}`, the Iron Regiment runs (`p39_ir4`, `p39_ir5`, `w_order_crown`): at most 2 deaths outside a boss, the engines' share of the battle's damage under half |
| the Iron Regiment's Charge: its phase's `below` (`tools/data/world/aldmere.json`, the battle arena; a world rebuild of its chunk) | 0.6 -> 0.64 | the Wall's fall leaves the bar at 0.622 of 14,080 with no engine or crew broken, and nothing the giant throws from the bailey at stage 4 reached the fort's ballistae or the wall's crews (15 ranged tries given up); the web composition's bar after the Wall is worked out the same way and the threshold set above both | `p39_ir4`, `p39_ir5`, `w.order_crown:novice:1`: the Charge reached, the battle's lows, deaths 1-3 |
| `ability.catapult_stone` power | 110 -> 85 | the siege of Skarn at stage 5: 3 of the novice's 6 deaths and 2,424 damage (the line's 119 shots went at the giant); the 2.0 s windup and the 6 m circle stay | `p39_skarn5` (and `p39_skarn6`, saved in 60 s, unchanged): the siege won at stage 5 with at most 3 deaths |
| a world soldier record for the world's encounters: `enemy.soldier`'s numbers with `tactics.awe_morale_loss` 50 (a lone soldier at 70 morale falls to 20, under its flee threshold of 25) | 35 -> 50, the world only | lone melee humans fled 0 % of 256 s at stages 4-6 (target at least 70 %); the Valley keeps `enemy.soldier` (its awe applies from stage 3, ratio 4.4, and the Valley's stage-3 numbers are met); a formation's members keep their banner's morale | the novice matrix's growth row (melee only), re-measured on the merged W23 (the other lane changed the raiders' rout from a far giant) |

Neither the XP curve nor the wander weights change in iteration 1: every run grew on time for its path
(stage 5 at 270-750 s, stage 6 at 820-1,490 s on the novice's runs) and the pace is the report's
(P38's findings, above), not the wanderers'.

## M9 (P39), iteration 1: the bosses, the engines and the bot's answers and abilities (tags `p39_i1d_*`, `p39_i1_world`)

Plan M6-M9 §6.4 item 3: the data of iteration 0's plan (above) and the bot's measurement fixes, checked by
the world matrix again. Every number below is data within the spec's windup floors (no windup, telegraph or
behaviour changed); the bot changes act from stage 4 only, so the Valley's rules (and its matrix) are
iteration 0's.

**What changed, and why** (commits `a2da78e` data, `1537836` and `b20617f` bot):

| Change | From -> to | Reason (iteration 0) |
| --- | --- | --- |
| `ability.harrok_chop` power | 120 -> 95 | the killing blow in 28 of the matrix's 39 deaths to Harrok, 63-77 % of what he dealt the novice; the 1.4 s windup and the 18 m line stay |
| `enemy.harrok` health | 5,000 -> 4,300 | the novice's attempts reached his phase 2 in 1-3 of 5-6; he yields at 25 % or his third poise break, as before |
| `enemy.troll_matriarch` regeneration (`hp_per_s` / phase 2) | 25 / 40 -> 15 / 25 hp/s | her regeneration matched what the giant deals (F37 at stage 4; the conqueror experts at stage 5 never reached her phase 2; the stage-4 slay held at 46-53 % by 40 hp/s); `brazier_burn_s` stays 8 |
| the Matriarch's phase-2 `summon` | 3 -> 2 whelps | 11 of the conqueror novices' 12 attempts died in her phase 2, the whelps and their throws 4 of the 12 killing blows |
| `ability.ballista_bolt` power | 90 -> 60 | five deaths in a row on the Ballista Ridge (`w_mixed_novice_1`); the Iron Regiment's ballistae 68-77 % of the damage the giant took in the battle. Its poise stays 140: plan decision 21 and P32's test want a bolt to stagger a stage-4 giant (iteration 0's plan had 140 -> 100, which would end that) |
| `ability.catapult_stone` power | 110 -> 85 | the siege of Skarn at stage 5: 3 of the novice's 6 deaths and 2,424 of the damage it took; the 2.0 s windup and the 6 m circle stay |
| Bot: from stage 4 the expert answers only blows that can land, an arrow holds no blow off, and answers hold its blows off one second at most (`BotCombat`, `docs/systems/P38.md`) | P17a's rules | the toll fort: the expert swung 68 and 56 lights a run against the novice's 213-253, and died there 6 and 5 times where the novice did not |
| Bot: from stage 4 every slotted ability takes its turn (one unused for 20 s is used when nothing refuses it), and the two area blows alternate | P17a's rules | of 18 runs, 14 never used Boulder Hurl when ready, 12 Sweeping Blow, 8 Crag Hurl, 7 Titan Stomp; Titan Stomp took 65 % of one run's ability damage |
| Bot: in the slay the giant draws the Matriarch to a standing brazier before breaking it | P38's rule (a brazier broken only when she stands beside one) | F37: the fire used as designed; the conqueror experts' 745 s in the den never reached her phase 2 |

Not changed in iteration 1, though iteration 0's plan listed them:

- **The Iron Regiment's Charge threshold** (the battle arena's phase `below`, 0.6) is in the world layout
  (`tools/data/world/aldmere.json`), which this lane does not touch while the other W23 lane rebuilds the
  world; it is the confirmation phase's (below, "Left for the confirmation phase").
- **The lone soldier's awe** (`tactics.awe_morale_loss`): its share must be measured again on the merged W23
  (the other lane changed the raiders' rout from a giant they do not see), and the lone humans' pooled share
  is the toll fort's tower archers', which hold the tower by design (M7b B3): see iteration 2.

**How it was measured.**

```
# the data alone on iteration 0's bot (a2da78e): the Iron Regiment at stage 4, as p39_ir4
tools/run_bots.sh w.order_crown:novice:2 --jobs=1 --timeout=3600 --tag=p39_i1d_ir4 --extra="--bot-until=oath.crown.done"
# the matrix's 18 runs on b20617f (the data and the bot), two at a time, from a snapshot of that commit
tools/run_bots.sh <iteration 0's 18 runs> --jobs=2 --timeout=3600 --tag=p39_i1_world
python3 tools/bot_report.py <p39_i1_world> world_targets
```

The matrix was stopped after 11 of its 18 runs (the novice's six, the peaceful experts' three, the
conqueror experts' seeds 1-2): by then Harrok had stopped every run that reached him and iteration 2's
changes were clear; the mixed experts and the three first-oath orders run in iteration 2's matrix, on the
same Matriarch, engine and bolt numbers.

**The Iron Regiment at stage 4 with the bolt at 60** (`p39_i1d_ir4`, the iteration-0 bot): 5 deaths (fort
ballistae 4, a soldier 1), the ballistae 66 % of the damage the giant took in the battle (iteration 0's
`p39_ir4`: 68 %), no Charge, and the crown's meeting stage ran out its 1,040 s; ranged blows given up at
the fort's ballistae 5 times and at the wall crews 6 times. A lighter bolt does not open the battle at
stage 4: the bar the Wall leaves (0.622) is above the Charge's 0.6 and nothing the giant throws from the
bailey harms an engine or a crew. The threshold (`tools/data/world/aldmere.json`) is the confirmation
phase's.

**The runs** (iteration 0 -> iteration 1; deaths by killer):

| Run | Iteration 0 | Iteration 1 | Bosses (attempts, each attempt's lowest health share) |
| --- | --- | --- | --- |
| w_peaceful_novice_1 | Harrok's duel, 6 deaths (Harrok 6) | the wood's oath (stage 4): 6 deaths to the woodcutters' two trolls | - |
| w_peaceful_novice_2 | **completed**, 5 deaths (Harrok 4, troll 1), 41.0 min | **completed**, 3 deaths (Harrok 2, archer 1), 40.2 min | the Matriarch driven out at 0.59 in 1 attempt; Harrok spared on the 3rd (0.48, 0.42, 0.25) |
| w_conqueror_novice_1 | the den, 7 deaths (Matriarch 6) | Harrok's duel, 10 deaths (the den 4, Harrok 6) | the Matriarch 4 (0.38, 0.29, 0.37, 0.34), fled; Harrok 6 (0.64-0.39), yielded twice, struck, not slain |
| w_conqueror_novice_2 | the den, 7 deaths (Matriarch 6) | Harrok's duel, 9 deaths (the den 2, archer 1, Harrok 6) | the Matriarch 2 (0.64, 0.26), fled; Harrok 6 (0.46-0.33), yielded three times, not slain |
| w_mixed_novice_1 | the crown's meeting, 6 deaths (ridge ballistae 5) | Harrok's duel, 6 deaths (Harrok 6) | Harrok 6 (0.62-0.30), never yielded |
| w_mixed_novice_2 | Harrok's duel, 8 deaths (Harrok 6) | Harrok's duel, 6 deaths (Harrok 6) | Harrok 6 (0.60-0.26), never yielded |
| w_peaceful_expert_1 | Harrok's duel, watchdog, 5 deaths | the Raiders' Hollow, 6 deaths (mage 3, archer, soldier, ogre) | - |
| w_peaceful_expert_2 | the toll fort, 6 deaths | the Raiders' Hollow, 6 deaths (archer 2, soldier 2, mage, ogre) | - |
| w_peaceful_expert_3 | the toll fort, watchdog, 5 deaths | the Raiders' Hollow, 6 deaths (archer 3, ogre 2, soldier) | - |
| w_conqueror_expert_1 | the den, watchdog, 2 deaths | Harrok's duel, watchdog, 7 deaths (Harrok 5) | the Matriarch 2 (0.81, 0.57), fled; Harrok 6 (0.68-0.26) |
| w_conqueror_expert_2 | the den, watchdog (`world_blocked`), 1 death | Harrok's duel, watchdog, 5 deaths (Harrok 4) | the Matriarch 1 (0.59), fled; Harrok 5 (0.56-0.34) |

What iteration 1 did:

- **The Ballista Ridge** (bolt 90 -> 60): `w_mixed_novice_1` crossed it with no death (iteration 0: five
  deaths in a row there); no run died to an engine outside the Iron Regiment.
- **The den** (regeneration 15 / 25, two whelps, the lure): every run that reached it got through - the
  conqueror novices with 4 and 2 deaths (iteration 0: 6 and 6, stopped), the experts with 1 and 0 (iteration
  0: 745 s without her phase 2). But in all four the lure broke the den's three braziers, the three nests
  burned, the woodfolk opened the back wall and she fled at 60 %: the conqueror's slay became a drive-out.
  Iteration 2's bot keeps the last brazier standing in the slay.
- **Harrok** (health 4,300, chop 95): every run that reached him but one stopped there - the novice's
  deaths per duel 6, 6, 6, 6 and 2 (median 6; iteration 0 median 6), its attempts' lowest shares 0.25-0.67
  (median about 0.40, where he yields at 0.25 or at his third poise break); the conqueror novices brought him to
  yield 2 and 3 times and then could not finish him. Of the 35 deaths to him in the 11 runs the chop is
  still the killing blow in 17 (the falling stones of his phase 2 8, his frenzy 7, his charge 3) and 59 % of the
  damage he deals (36,308 of 61,675).
- **The peaceful experts** reached the Raiders' Hollow (two of them crossed the toll fort, where iteration 0
  stopped them) and died there six times each: the light-shot rule took the raiders' mage's slowing bolt
  (20 power, a spell) for an arrow, so the expert struck through it, was slowed and caught (the mage 3 of
  `w_peaceful_expert_1`'s killing blows). Iteration 2: an arrow is the only light shot.
- **The woodcutters' trolls** (two at the Greywood's woodcutters' camp, on the way to Sedge at stage 4)
  killed `w_peaceful_novice_1` six times; iteration 0's run on the same seed walked past them. Its abilities
  now hurt them, so its 20 s chase give-up never ran out. One run of eleven: watched, not tuned (the troll
  record is shared by every troll, and the camp's second troll stands in the Greywood's solids until the
  other W23 lane's fix merges).
- **Abilities**: never used when ready, by runs (of 11): Boulder Hurl 11 (slotted at stage 3 in the world's
  opening, where the rotation did not act), Rampart Grip 7, Sweeping Blow 7, Earthquake 6, Titan Stomp 6,
  Heavy Footfall 5, Crushing Grip 5, Stone Skin 4, Titan Surge 2, Formation Sweep 1 (iteration 0, of 18:
  Boulder Hurl 14, Sweeping Blow 12, Crag Hurl 8, Titan Stomp 7, Crushing Grip 7). The largest share 100 %
  (Runic Bolt in `w_peaceful_expert_1`, which died before stage 5), else 29-52 %.

**The targets after iteration 1** (`world_targets`, 11 runs): completion novice peaceful 1 / 2, conqueror
0 / 2, mixed 0 / 2; expert 0 / 5; human estimate 40.2 min (the one completed run); segments Opening 4.3,
First oath 11.0 (met), Second oath 9.9, Roaming 5.7 (met), Stonehold 9.4; deaths per boss: the Matriarch
median 1.0 (runs 3 / 1 / 0, met), Harrok median 6.0; other segments max 6 (the woodcutters' trolls);
lone humans 2 % (melee 0 % of 210 s); formations hold 84 % (met); group locks 88 % (met); engines thrown
7 of 7 (met); off-camera 11 % (met); lesser-enemy music 51 %; abilities as above; worst work frame 172.4 ms
and CPU per tick p95 median 8.78 ms (two runs at a time beside the other lane's checks); margin 254 m,
thrash 0 (met).

## M9 (P39), iteration 2: Harrok, and the bot's arrows, abilities and the slay (tag `p39_i2_world`)

**What changed, and why** (commits `6726c18` data, `65293ad` bot):

| Change | From -> to | Reason (iteration 1) |
| --- | --- | --- |
| `enemy.harrok` health | 4,300 -> 3,400 | the novice's attempts ended at 0.25-0.67 of his health (median about 0.40) where he yields at 0.25: about 60 % of 4,300 dealt a try, which is 75 % of 3,400 |
| `ability.harrok_chop` power | 95 -> 75 | still the killing blow in 17 of the 35 deaths to him and 59 % of the damage he dealt; the 1.4 s windup and the 18 m line stay |
| Bot: an arrow is the only light shot (a projectile under 20 power that is no spell) | every projectile under 30 | the raiders' mage's slowing bolt (20, a spell) was taken for an arrow: the three peaceful experts, slowed while they struck, died six times each at the Raiders' Hollow |
| Bot: the rotation takes Stone Skin and Titan Surge too, and acts in the world at any stage | the heal, Stone Skin and Surge on their own rules; stage 4 on | Boulder Hurl (slotted in the world's stage-3 opening) never used in 11 of 11 runs; Stone Skin never used in 4, Titan Surge in 2 (their rules want a boss or three enemies) |
| Bot: the slay keeps the den's last brazier standing (neither lured to nor broken) | every brazier broken by the slay | with the three nests burned the woodfolk open the back wall and she flees at 60 %: all four conqueror runs drove her out instead of slaying her |

**How it was measured**: the matrix's 18 runs on `65293ad` from a snapshot, two at a time (`--tag=p39_i2_world`);
stopped after 11 runs (the novice's six, the three peaceful experts, the conqueror experts' seeds 1 and 3 - seed
2 was stopped in Harrok's duel, past the den, to free its slot) once iteration 3's den and expert changes were
clear; the mixed experts and the orders run in iteration 3.

| Run | Iteration 1 | Iteration 2 | Bosses (attempts, each attempt's lowest health share) |
| --- | --- | --- | --- |
| w_peaceful_novice_1 | the woodcutters' trolls, 6 deaths | **completed**, 2 deaths (Harrok 2), 35.7 min | the Matriarch driven out at 0.58 (1 attempt); Harrok spared on the 3rd (0.32, 0.37, 0.25) |
| w_peaceful_novice_2 | completed, 3 deaths | **completed**, 1 death (Harrok 1), 32.9 min | driven out at 0.59 (1); Harrok spared on the 2nd (0.61, 0.25) |
| w_conqueror_novice_1 | Harrok, 10 deaths | **completed**, 6 deaths (a troll 1, Harrok 5), 35.0 min | the Matriarch slain in 1 attempt; Harrok slain on the 6th (0.62, 0.36, 0.20, 0.33, 0.09, 0) |
| w_conqueror_novice_2 | Harrok, 9 deaths | the den, 7 deaths (the Matriarch's sweep 2 and frenzy 2, her whelps 2, a raider 1) | the Matriarch 6 (0.34, 0.47, 0.35, 0.33, 0.49, 0.36): not slain |
| w_mixed_novice_1 | Harrok, 6 deaths | **completed**, 2 deaths (Harrok 2), 24.7 min | Harrok spared on the 3rd (0.46, 0.43, 0.25) |
| w_mixed_novice_2 | Harrok, 6 deaths | **completed**, 3 deaths (Harrok 3), 25.3 min | Harrok spared on the 4th (0.45, 0.36, 0.35, 0.25) |
| w_peaceful_expert_1-3 | the Raiders' Hollow, 6 deaths each | the Raiders' Hollow, 6 deaths each (soldiers 5, archers 5, mages 5, the ogre 3 in all) | - |
| w_conqueror_expert_1 | Harrok, watchdog | the den, watchdog, 2 deaths | the Matriarch 2 (0.48; open at 0.48) |
| w_conqueror_expert_3 | (stopped) | the den, watchdog, 2 deaths | the Matriarch 2 (0.80; open at 0.49) |

What iteration 2 did:

- **Harrok** (3,400 health, chop 75): five of the six novice runs that reached him won the duel - spared
  on the 2nd-4th attempt (lowest shares 0.25 each time he yielded) or, in the conqueror run, slain on the
  6th; the novice's deaths per duel 5, 2, 3, 2, 1 (median 2: the target's 1-3). Five of the six novice
  runs completed (iteration 1: one of six).
- **The den, slain**: with the last brazier kept, the conqueror novices slew her once in one attempt
  (seed 1) and once not at all (seed 2: six attempts held at 0.33-0.49 in her phase 2), and both conqueror
  experts ran out the den's time near half her health (0.48, 0.49). The lure did not work: every brazier
  was given up at once ("not reached in 20 s") because each lure's walk clock was left from an earlier
  attempt - a bot fault fixed in iteration 3. At 25 hp/s in her phase 2 she outheals a giant that fights her
  without fire; iteration 3 lowers it.
- **The peaceful experts** died six times each at the Raiders' Hollow again (the arrow-only light shot did
  not change it): the one-second hold cap had them strike through the answers due and be caught by the
  raiders' soldiers, ogre and archers. Iteration 3 drops the cap.
- The woodcutters' trolls killed no run (one death to a troll in all 11).

**The targets after iteration 2** (`world_targets`, 11 runs): completion novice peaceful 2 / 2, conqueror
1 / 2, mixed 2 / 2 (on seeds 1-2: the plan's rule when wall time is short); expert 0 / 5; human estimate
32.9 min (median of the five completed; raw 23.5); segments Opening 3.8, First oath 2.4, Second oath 8.6,
Roaming 5.6 (met), Stonehold 8.9; deaths per boss: Harrok median 2.0 (runs 5 / 2 / 3 / 2 / 1, **met**), the
Matriarch median 0.0 (runs 0 / 6 / 0 / 0); other segments max 1 (**met**); lone humans 2 % (melee 0 % of
237 s); formations 89 % (met); group locks 92 % (met); engines thrown 5 of 5 (met); off-camera 10 % (met);
lesser-enemy music 45 %; never used when ready: Titan Stomp 6 runs, Earthquake 5, Heavy Footfall 5,
Rampart Grip 4, Crag Hurl 3, Boulder Hurl 3, Crushing Grip 1, Formation Sweep 1; the largest share 90 %
(Runic Bolt in a peaceful expert that died at stage 4), the novice's runs 31-51 %; worst work frame 61.0
ms and CPU per tick p95 median 17.3 ms (two runs at a time while the other lane's full checks ran);
margin 253 m, thrash 0 (met).

## M9 (P39), iteration 3: the Matriarch's regeneration and the expert's answers (tag `p39_i3_world`)

The last of §6.4's three iterations. **What changed, and why** (commit `cee2edd`):

| Change | From -> to | Reason (iteration 2) |
| --- | --- | --- |
| `enemy.troll_matriarch` regeneration (`hp_per_s` / phase 2) | 15 / 25 -> 12 / 15 hp/s (a troll's 12; her phase 2 still regenerates faster) | the slay held at 0.33-0.49 for the conqueror novice (seed 2, six attempts) and at 0.48 / 0.49 for the conqueror experts, who ran out the den's time: in her phase 2 she outhealed a giant fighting her without fire |
| Bot: the expert's one-second hold is dropped (an answer due holds its blows off again, as P17a's did; arrows still hold nothing off, and blows that cannot land are still not answered) | iterations 1-2's hold cap | the three peaceful experts died six times each at the Raiders' Hollow in both iterations, struck mid-blow by the raiders' soldiers, ogre and archers while the answer they had planned was due |
| Bot: a lure taken up again after a gap (0.5 s) starts its walk and wait afresh | the walk clock kept from an earlier attempt | iteration 2's den runs gave every brazier up at once ("not reached in 20 s") on clocks left from an earlier attempt, so no fire was drawn |

**How it was measured**: the runs that iteration 2 left or missed, on `cee2edd` from a snapshot, two at a time:

```
tools/run_bots.sh w.conqueror:novice:2 w.order_crown:novice:1 w.order_wood:novice:1 w.order_march:novice:1 \
  w.{conqueror,peaceful,mixed}:expert:{1,2,3} --jobs=2 --timeout=3600 --tag=p39_i3_world
tools/run_bots.sh force:expert:2 --jobs=1 --timeout=1500 --autoplay=2400 --tag=p39_i3_valley   # the Valley replays
```

| Run | Before (iteration 1 or 2) | Iteration 3 | Bosses (attempts, each attempt's lowest health share) |
| --- | --- | --- | --- |
| w_conqueror_novice_2 | the den, 7 deaths (i2) | the den, 7 deaths (the Matriarch's frenzy 3, stomp 2, a whelp 1, a raider 1) | the Matriarch 6 (0.48, 0.32, 0.24, 0.38, 0.84, 0.36): not slain |
| w_order_crown_novice_1 | the crown's meeting, 5 deaths (iteration 0) | the crown's meeting, 6 deaths (fort ballistae 5, a soldier 1) | the battle 6 (0.85, 0.79, 0.65, 0.69, 1.0, 0.69): no Charge |
| w_order_wood_novice_1 | the den, 6 deaths (iteration 0) | **completed**, 3 deaths (the den's troll 1, Harrok 2), 30.1 min | the Matriarch driven out at stage 4 on the 1st attempt (0.59); Harrok spared on the 2nd (0.47, 0.25) |
| w_order_march_novice_1 | Harrok's duel, 6 deaths (iteration 0) | **completed**, 4 deaths (Harrok 4), 32.3 min | Harrok spared on the 5th (0.44, 0.38, 0.30, 0.34, 0.25) |
| w_conqueror_expert_1 | the den, watchdog (i2) | Harrok's duel, 7 deaths (an archer 1, Harrok 6) | the Matriarch slain in 1 attempt; Harrok 6 (0.53, 0.34, 0.07, 0.22, 0.18, 0.35): yielded, struck, not slain |
| w_conqueror_expert_2 | (i2: stopped in Harrok's duel) | the den, 7 deaths (the den 3, a troll 3, an ogre 1) | the Matriarch 4 (0.47, 0.48, 0.35, 0.49): not slain |
| w_conqueror_expert_3 | the den, watchdog (i2) | Harrok's duel, 8 deaths (the den 1, a soldier 1, a Stonehold troll 1, Harrok 5) | the Matriarch slain on the 2nd (0.87, 0); Harrok 6 (0.49-0.19): not slain |
| w_peaceful_expert_1-3 | the Raiders' Hollow, 6 deaths each (i2) | the Raiders' Hollow, 6 deaths each - the same runs to the tick as iteration 2 | - |
| w_mixed_expert_1 | Harrok's duel, watchdog (iteration 0) | **completed**, 1 death, 29.1 min | Harrok spared on the 2nd (0.45, 0.25) |
| w_mixed_expert_2 | Harrok's duel, watchdog (iteration 0) | **completed**, 1 death, 27.0 min | Harrok spared on the 2nd (0.28, 0.25) |
| w_mixed_expert_3 | Harrok's duel, watchdog (iteration 0) | **completed**, no death, 26.6 min | Harrok spared on the 1st (0.25) |

What iteration 3 did:

- **The den** (12 / 15 hp/s, the lure's clock fixed): the conqueror experts slew her in two of three runs
  (1 and 2 attempts; iteration 2: neither); the drive-out at stage 4 (`w_order_wood_novice_1`) took one
  attempt with no death in the den (iteration 0: six deaths, stopped). The conqueror novice on seed 2 still
  could not slay her (six attempts, down to 0.24; her frenzy 3 of its 6 den deaths), while seed 1 slew her
  in one attempt in iteration 2: one of two conqueror novices slays her.
- **The peaceful experts** replayed iteration 2's runs to the tick: the hold cap was never what killed them
  at the Raiders' Hollow (no hold lasted a second there). What does is still open - the expert's world
  rules (the arrows, the blows not answered) or its abilities; the M6 gate's Valley-tuned expert has no
  world equivalent yet. Reported for the confirmation phase.
- **Harrok** with the experts: the mixed experts, who spare him, all three completed with at most one
  death; the conqueror experts, who strike him when he yields and fight on, brought him to 0.07-0.25 and
  died five and six times. The slay path is the harder one by design (a duel to the death from the yield);
  no fourth iteration is allowed to tune it.
- **The Iron Regiment at stage 4** is unchanged: six attempts at 0.65-1.0 with five deaths to the fort's
  ballistae, no Charge (see "Left for the confirmation phase").

**Targeted checks on the final numbers** (`cee2edd`, `tools/run_bots.sh <run> --jobs=1 --tag=<tag> --extra=...`, the
iteration-0 groups of `targeted.sh`):

- **The Valley replays** (`force:expert:2 --timeout=1500 --autoplay=2400`, tag `p39_i3_valley`): iteration 0's
  run to the tick - 933.33 s simulated, 32 kills, 472 hits, the same flags hash (`58420dccc2cd`) and the
  same Deadfall watchdog. None of the three iterations acts in the Valley, so its matrix (iteration 0's,
  above) stands.
- **The siege of Skarn at stage 5** (`p39_i3_skarn5`, `w.peaceful:novice:1 --bot-skarn=5`): 6 deaths
  (riders' charges 2, catapult stones 2, a rival giant 1, a pike brace 1) and the siege not ended, as in
  iteration 0 (6 deaths: stones 3, bolts 2, a rider 1). Lighter shots moved its killers from the engines to
  its riders; the siege at stage 5 is Ulfra's plea, a choice (at stage 6 it took 60 s, no death).
- **The Iron Regiment at stage 5** (`p39_i3_ir5`, `w.peaceful:novice:1 --bot-oaths=march:help,crown:breach`):
  five attempts (0.73, 0.90, 0.60, 0.71, 0.71), the Charge begun in one of them (iteration 0: one engaged
  attempt at 0.84, no Charge), 6 deaths (ballistae 3, the shields' brace 2, a rider 1), the ballistae 74 %
  of the damage taken in the battle.

## M9 (P39): where the targets stand after three iterations

The latest run of each of the matrix's 18 slots (`python3 tools/bot_report.py <set> world_targets`): iteration
3's thirteen (the conqueror novice seed 2, the three orders, the nine experts, on `cee2edd`) and iteration
2's five novice runs it did not repeat (peaceful 1-2, conqueror 1, mixed 1-2, on `65293ad`: the same data but
the Matriarch's 15 / 25 regeneration, which only the conqueror slay meets - and seed 1 slew her in one
attempt on it). Iteration 0's value in brackets.

| Target (plan §6.4) | After iteration 3 | Met |
| --- | --- | --- |
| Completion, novice: at least 2 of 3 seeds per preset | peaceful 2 / 2, conqueror 1 / 2, mixed 2 / 2 (1 / 2, 0 / 2, 0 / 2) | peaceful and mixed met; conqueror **miss** (the den's slay on seed 2) |
| Completion, expert: 3 of 3, at most 2 deaths each | mixed 3 / 3 (deaths 1, 1, 0); conqueror 0 / 3; peaceful 0 / 3 (0 / 9) | mixed met; **miss** |
| Every first-oath order completes | march yes, wood yes, crown no (none) | **miss** (the Iron Regiment at stage 4) |
| Human estimate of the main path 75-140 min | 32.9 min, completed novice runs (41.0) | **miss** (the report's: the main path played straight) |
| Each §5.15 segment within its range | Opening 3.8, First oath 2.4, Second oath 8.6, Roaming 5.6, Stonehold 8.9 | **miss** (as above) |
| Deaths: 1-3 per boss attempt sequence (novice median) | Harrok 2 (runs 5 / 2 / 3 / 2 / 1; the orders 4 and 2) (6); the Matriarch 0 (runs 0 / 6 / 0 / 0) (3); the battle not won | Harrok met; the Matriarch under the range on three runs of four; the battle **miss** |
| Deaths: at most 2 in any other segment (novice) | max 1 (6) | met |
| Lone humans flee or rout >= 70 % of their engaged time | 3 %; melee 0 % of 280 s (3 %; 0 % of 256 s) | **miss** (left for the merged W23: below) |
| Formations hold or brace >= 50 % while the banner lives | 85 % (82 %) | met |
| Group or banner locks >= half with a formation engaged | 86 % (75 %) | met |
| At least 2 engines thrown per run that reaches stage 6 | 10 of 10 runs (7 of 7) | met |
| Off-camera share of the hits taken under 20 % | median 11 % (12 %) | met |
| Music in combat under 25 % among only lesser enemies | 45 % (38 %) | **miss** (P28's mix data: reported) |
| Every slotted ability used at least once a run | never used when ready, by runs of 18: Titan Stomp 10, Rampart Grip 9, Earthquake 8, Heavy Footfall 6, Boulder Hurl 5, Formation Sweep 4, Crag Hurl 3, Crushing Grip 2 (Boulder Hurl 14, Sweeping Blow 12, Crag Hurl 8, Titan Stomp 7, Crushing Grip 7) | **miss** |
| No ability over 40 % of ability damage | 90 % (Runic Bolt in a peaceful expert dead at stage 4); the novice's completed runs 31-51 % (65 %) | **miss** |
| Worst streaming work frame <= 12 ms | 63.5 ms (33.6 ms) | **miss** (two runs beside the other lane's checks on 4 CPUs) |
| Loaded margin >= 200 m, no thrash | 253 m, 0 | met |
| CPU per tick p95 <= 8 ms | median 10.22 ms (7.16 ms) | **miss** (as the work frame) |

The rows the report does not judge: the XP and equipment budget tests (margins of at least 50 XP) pass in
this branch's check (no XP was tuned); the Valley's items hold as iteration 0 measured them - no change of
the three iterations acts in the Valley (the data is the world's bosses, engines and the Matriarch, and every
bot change acts from stage 4 or in the world only), which the Valley's force:expert:2 replay above confirms. Four tests encoded tuned numbers and now read them
from the records (their behaviour unchanged): `test_matriarch` and `test_boss_disengage` (her phase-2 call and
regeneration), `test_yield_protocol` (Harrok held at 25 % of his health) and the gate's `test_bosses_seeded`
(its scripted blows 8 % of Harrok's health, as P34's 400 were of 5,000).

### Left for the confirmation phase (and why no fourth iteration)

- **The Iron Regiment's Charge** (`tools/data/world/aldmere.json`, the battle arena's phase `below`: 0.6).
  The Wall's fall leaves the bar at 0.622 of the desktop aggregate (and about 0.67 of the web's 11,740),
  above the Charge's 0.6, and at stage 4 nothing the giant throws from the bailey harms the fort's
  ballistae or the wall's crews: every stage-4 attempt in four iterations stopped at 0.65-1.0, five or six
  deaths to the fort's ballistae. A lighter bolt (60) did not change it. The threshold is a layout number
  (a chunk rebuild) that this lane leaves to the merge with the other W23 lane's world rebuild: set it
  above both aggregates' post-Wall bars (desktop 0.622, web about 0.67, so about 0.70), rebuild the arena's
  chunk, and re-run `w.order_crown:novice:1` and `p39_ir4`.
- **The lone humans** (§6.4 at least 70 %): a lone soldier's awe costs 35 of its 70 morale, leaving it above
  its flee threshold of 25, so it fights a stage-4 giant to the end (melee lone humans fled 0 % in every
  iteration); the pooled share is the toll fort's tower archers', which hold the tower by design (M7b B3).
  The lever is `tactics.awe_morale_loss` (46 or more makes a lone soldier flee on sight at stage 4, as §5.14
  says), for the world's soldiers only - the Valley's stage-3 share is a separate item - measured on the
  merged W23, where the other lane changed the raiders' rout from a giant they do not see.
- **The peaceful experts at the Raiders' Hollow**: six deaths each in iterations 1-3 (iteration 0: two of
  three died at the toll fort before it). The expert's world rules (from stage 4: arrows hold no blow off,
  blows that cannot land are not answered; the rotation) let it past the toll fort but not the Hollow; a
  trace of `w.peaceful:expert:1` (`--bot-trace=60`) is the next step, a bot change for the confirmation
  phase.
- **The conqueror's slay** of the Matriarch (one novice of two) and of Harrok (no expert of three):
  the slay paths are the harder ones by design (the den without its third brazier; Harrok fought to the
  death after his yield). Every iteration has been used; the confirmation matrix measures them as they are.
- **Ability use**: Titan Stomp, Earthquake and Rampart Grip are never used when ready in 8-10 runs of 18:
  their windows come while the novice is mid-blow (the readiness is sampled every 6 ticks in combat, the
  bot looks once a second at a free tick). A bot question for the confirmation phase.
- **Music and streaming**: not §6.4 data levers (the music's intensity rules are P28's mix data; the work
  frame and the CPU per tick were measured with two runs beside the other lane's full checks).

## M9 (P39): the report's set - the novice's runs again on the final numbers (tag `p39_rep_world`)

The table above combines runs of two codes: iteration 3's thirteen (`cee2edd`) and iteration 2's five novice runs
(`65293ad`, the Matriarch at 15 / 25 hp/s). For `docs/HOW_IT_PLAYS.md` the novice's nine runs were made again on
the final numbers, on commit `00a2bad` (`cee2edd`'s game, with the bot's probe filing its CPU per tick by region:
`docs/PERFORMANCE.md`), from a snapshot, two streams at once with nothing else running on the machine, and the
Matriarch's slay at stage 4 with them:

```
tools/run_bots.sh w.peaceful:novice:1 w.conqueror:novice:1 w.mixed:novice:1 w.order_march:novice:1 \
  w.order_crown:novice:1 --jobs=1 --timeout=3600 --tag=p39_rep_world
tools/run_bots.sh w.peaceful:novice:2 w.conqueror:novice:2 w.mixed:novice:2 w.order_wood:novice:1 \
  --jobs=1 --timeout=3600 --tag=p39_rep_world
tools/run_bots.sh w.peaceful:novice:1 --jobs=1 --timeout=3600 --tag=p39_rep_mat4_slay \
  --extra="--bot-oaths=wood:slay,march:intimidate --bot-until=oath.wood.done"
```

| Run | In the set above (its code) | On the final numbers (`p39_rep_world`) |
| --- | --- | --- |
| w_peaceful_novice_1 | completed, 2 deaths, 35.7 min (`65293ad`) | completed, 1 death, 34.3 min: the Matriarch driven out at 0.60, Harrok spared on the 2nd attempt (0.39, 0.25) |
| w_peaceful_novice_2 | completed, 1 death, 32.9 min (`65293ad`) | completed, 3 deaths, 34.6 min: the Matriarch driven out at 0.58, Harrok spared on the 4th (0.42, 0.41, 0.34, 0.25) |
| w_conqueror_novice_1 | completed, 6 deaths, 35.0 min: the Matriarch slain in one attempt (`65293ad`) | **stopped in the den**, 7 deaths: the Matriarch 6 attempts (0.46, 0.48, 0.85, 0.26, 0.28, 0.29), five of them into her phase 2 |
| w_conqueror_novice_2 | the den, 7 deaths (`cee2edd`) | the same run to the tick |
| w_mixed_novice_1, w_mixed_novice_2 | completed, 2 and 3 deaths (`65293ad`) | the same runs to the tick (no change of iteration 3 meets them) |
| w_order_march_novice_1, w_order_wood_novice_1, w_order_crown_novice_1 | completed, completed, the Iron Regiment (`cee2edd`) | the same runs to the tick |

The runs that met a change came out differently; every other came out to the tick (the same simulated seconds,
kills and flags hash), which also shows that the probe's region sections leave the game alone. So the report's
set is these nine with iteration 3's nine expert runs (`p39_report_set`).

**The conqueror novice on seed 1** slew the Matriarch in one attempt in iteration 2 and fails in six on the final
numbers, although her regeneration fell between them (15 / 25 -> 12 / 15 hp/s). The run is the same to the den. In
it, iteration 3's bot draws her to a standing brazier before breaking it (the lure, whose walk clock iteration 3
fixed): in its first attempt (tick 33,201) it gave up walking her to the den's second brazier after 20 s, and that
attempt and the five after it failed, five of the six in her phase 2 (her sweep and stomp 5,279 of the 9,038
damage it took in the den, her whelps 1,696; iteration 2's single attempt took 244 from her blows). The lure gave
the conqueror experts two slays of three (none in iteration 2); for the novice it cost the fight - confirmed by the
report's review, and since fix-up 1 the lure is the expert's alone (the next section, with the novice's den made
again without it).

**The Matriarch slain at stage 4** (`p39_rep_mat4_slay`; iteration 0's `p39_mat4_slay` at 25 / 40 hp/s: six deaths,
her phase 2 held at 0.46-0.53): not slain on the final numbers either - six attempts (0.82, 0.79, 0.45, 0.46,
0.64, 0.47), three of them into her phase 2, and the run stopped on its sixth death (her frenzy 2, sweep 1 and stomp
1, her whelps 2; 5,523 of the 8,089 damage taken in the den from her blows, 2,566 from the whelps, thrown or
swiping). The bot's log has no lure given up in this run. The novice's slay is a miss at stage 4 as at stage 5; the
drive-out at stage 4 takes one attempt (`w_order_wood_novice_1`).

**The targets on the report's set** (`python3 tools/bot_report.py <p39_report_set> world_targets`; the set above in
brackets where it differs; fix-up 1's final set, `p39_report_set_fx1`, in the next section): novice completion
peaceful 2 / 2, conqueror 0 / 2 (1 / 2), mixed 2 / 2; the experts as above; the orders march and wood complete, the
crown does not; the human estimate of the main path 29.8 min (32.9); Harrok's deaths per duel median 2.5 (2), the runs
1 / 3 / 2 / 3 and the orders' 4 and 1 - **met**; the Matriarch driven out with no death in the den at stage 4 or 5,
slain by no novice at stage 5 (one of two) or at stage 4 - **miss**; other segments at most 1 death; formations 84 %
(85 %), group locks 87 % (86 %), engines thrown 9 of 9 runs at stage 6 (10 of 10); off camera 13 % (11 %); the music
among lesser enemies 44 % (45 %); lone humans 3 %; the abilities as above. CPU per tick and the work frame on a quiet
machine: `docs/PERFORMANCE.md`, "The M9 performance captures (P39)".

## M9 (P39), fix-up 1: the lure is the expert's; the novice's den again (tags `p39_fx1_world`, `p39_fx1_mat4_slay`)

**What the report's review found.** It ran the report's code (`01a650f`) with only iteration 3's four lines of the
lure's walk clock removed - iteration 2's lure on the final numbers, every number unchanged - on
`w.conqueror:novice:1`: the novice slew the Matriarch on its fifth attempt (lows 0.46, 0.50, 0.17, 0.39, 0) and
completed the campaign (9 deaths, 1,813 s simulated, Harrok slain), where the report's run had stopped in the den after
six attempts and seven deaths. The lure is a rule of play this lane added (iteration 1; its clock in iteration 3), and
as iteration 3 left it the novice played worse with it: not a measurement fix (plan §3.23).

**What changed** (commit `331d3b4`, the bot only): the lure is the expert's alone (`WorldBot._lures`); the novice
fights her where she stands and breaks a brazier only while she stands within 7.5 m of it (P38's rule, the last one
kept). The expert's den is the same code as before, so its runs - and its two slays of three - stand. Tested in
`tests/slow/test_bot_measures_p39.gd`.

**How it was measured**: the report's commands on `331d3b4` from a snapshot, two streams at once with nothing else
running, and for comparison the review's variant on seed 2 (`01a650f` with the review's `lure_revert.diff`):

```
tools/run_bots.sh w.conqueror:novice:1 --jobs=1 --timeout=3600 --tag=p39_fx1_world
tools/run_bots.sh w.conqueror:novice:2 --jobs=1 --timeout=3600 --tag=p39_fx1_world
tools/run_bots.sh w.peaceful:novice:1 --jobs=1 --timeout=3600 --tag=p39_fx1_mat4_slay \
  --extra="--bot-oaths=wood:slay,march:intimidate --bot-until=oath.wood.done"
tools/run_bots.sh w.conqueror:novice:2 --jobs=1 --timeout=3600 --tag=p39_fx1_variant_b   # the review's variant
tools/run_bots.sh w.conqueror:expert:1 --jobs=1 --timeout=3600 --tag=p39_fx1_expert_replay
```

The expert's run replayed iteration 3's to the tick on `331d3b4` (2,486.8 s simulated, 37 kills, the same flags hash
`a17760418412`): the expert's den is unchanged and the experts' nine runs of `p39_i3_world` stand.

| The den, slain (each attempt's lowest health share) | Iteration 3's lure (the report, `00a2bad`) | Iteration 2's lure on the final numbers (the review's variant) | No lure for the novice (fix-up 1, `331d3b4`) |
| --- | --- | --- | --- |
| w_conqueror_novice_1 (stage 5) | 6 attempts, not slain: 0.46, 0.48, 0.85, 0.26, 0.28, 0.29; stopped, 7 deaths | **slain** on the 5th: 0.46, 0.50, 0.17, 0.39, 0; **completed**, 9 deaths | 6 attempts, not slain: 0.28, 0.38, 0.20, 0.04, 0.37, 0.15; stopped, 7 deaths |
| w_conqueror_novice_2 (stage 5) | 6 attempts, not slain: 0.48, 0.32, 0.24, 0.38, 0.84, 0.36; stopped, 7 deaths | 6 attempts, not slain: 0.48, 0.23, 0.22, 0.25, 0.35, 0.29; stopped, 7 deaths | 6 attempts, not slain: 0.33, 0.17, 0.28, 0.28, 0.27, 0.33; stopped, 7 deaths |
| The slay at stage 4 (`w.peaceful:novice:1`, the wood's oath first) | 6 attempts: 0.82, 0.79, 0.45, 0.46, 0.64, 0.47; 6 deaths | - | 6 attempts: 0.65, 0.43, 0.48, 0.43, 0.47, 0.48; 6 deaths |

What it showed:

- **Iteration 3's lure made the novice's den worse**: its attempts ended highest (two of the twelve at 0.84-0.85, the
  median 0.37 against 0.28 without the lure) and on seed 1 it lost the slay that iteration 2's lure won. The review's
  finding holds for seed 1.
- **Without the lure the novice still does not slay her**: it brings her lower than with either lure (to 0.04 and
  0.17) but dies sooner (the runs stopped on the sixth den death at 883 and 798 s simulated, against 1,012 and 981 s
  with the lure), every attempt into her phase 2 - her frenzy 5, sweep 4 and stomp 1 of the 12 den deaths, a whelp she
  threw 1, a whelp's swipe 1. Iteration 2's lure did not slay her on seed 2 either. At stage 4 she never fell below
  0.43 (her stomp 3, frenzy 2, a thrown whelp 1).
- So one run of six (two seeds, three ways of fighting the den) slew her at stage 5: on the final numbers the
  novice's slay is a narrow miss there, decided by the bot's way of fighting the den as much as by her numbers, and a
  clear miss at stage 4. No data change follows (the plan allows three iterations); her phase 2 is the lever
  (`docs/plans/FOLLOWUPS.md`, the Matriarch's row), and the confirmation phase measures the slay as it now is.

**The report's final set** (`p39_report_set_fx1`: these two conqueror novices with `p39_rep_world`'s other seven
novice runs, which never meet the lure, and `p39_i3_world`'s nine experts; `python3 tools/bot_report.py <set>
world_targets`) is the report's set above but for the conqueror novices' own numbers: novice completion peaceful
2 / 2, conqueror 0 / 2, mixed 2 / 2; the orders march and wood complete, the crown does not; the human estimate of the
main path 29.8 min; Harrok's deaths per duel median 2.5 - **met**; the Matriarch driven out with no death in the den at
stage 4 or 5, slain by no novice at stage 4 or 5 - **miss**; other segments at most 1 death; formations 84 %, group
locks 87 %, engines thrown 9 of 9 runs at stage 6; off camera 13 % (pooled 9 % of 3,406 hits); the music among lesser
enemies 43 % (44 %); lone humans 3 %; the abilities as above. The conqueror novices' CPU per tick p95 for the whole run
6.80 and 6.50 ms (6.70 and 6.34 with the lure), their worst streaming work frames 41.0 and 24.0 ms (33.0 and 27.1):
`docs/PERFORMANCE.md`, "The M9 performance captures (P39)".

## M9 confirmation (W23, the merged code: tags `confirm_*`)

Plan §6.4 item 3's confirmation matrix, the stability runs of §6.2 and the targeted crown runs, on the merged W23 code:
`wave-23` (lane P39's three iterations, its bot and fix-up 1; lane P39f's fixes and its rebuilt world) with one layout
defect fixed first (below; commit `a7da72d`, the code every run here played). No tuning: lane P39 used its three
iterations. Every run unassisted unless named, `--perf` on each (the world bot's probe files CPU per tick by region),
three Godot processes at a time on the 4-CPU container with nothing else running (one job pool,
`m9_w23/confirm/scripts/pool.sh`; the performance captures and the web checks ran first, alone: `docs/PERFORMANCE.md`,
"The M9 confirmation"). The batches are kept in `m9_w23/confirm/runs/<tag>/`. Seeded runs replay exactly on the same
code, so where a run differs from lane P39's on the same seed the merged code is the cause: lane P39f's changes that
the bot meets are the raiders that keep no target rather than rout from a giant they do not see, the rebuilt world
(no scenery or trunk on roads and in clearings, the hard road surface, the navmeshes baked again: about 2 % fewer
polygons, the fort gate's nav links snapped to them), the placed fights moved out of solids (the war camp's shield wall
and banner 4 m into the camp), the leash return's detour round a body in its way, and the world bot's events invariant
(events in play).

```
# the crown order first (plan: "measure the crown order (novice, stages 4 and 5) before the matrix")
tools/run_bots.sh w.order_crown:novice:1 --jobs=1 --timeout=3600 --tag=confirm_world --extra=--perf
tools/run_bots.sh w.order_crown:novice:2 --jobs=1 --timeout=3600 --tag=confirm_ir4 "--extra=--perf --bot-until=oath.crown.done"
tools/run_bots.sh w.peaceful:novice:1 --jobs=1 --timeout=3600 --tag=confirm_ir5 \
  "--extra=--perf --bot-oaths=march:help,crown:breach --bot-until=oath.crown.done"
# the matrix: --preset=world_balance's runs one at a time in the pool - novice and expert x the three presets x
# seeds 1-3, the three orders once (the crown order is the run above): 21 runs
tools/run_bots.sh w.<preset>:<novice|expert>:<1-3> --jobs=1 --timeout=3600 --tag=confirm_world --extra=--perf
tools/run_bots.sh w.order_march:novice:1 w.order_wood:novice:1 ...   # the same options
# §6.2
tools/run_bots.sh --preset=world_stability --jobs=1 --timeout=7200 --tag=confirm_world_stability --extra=--perf
tools/run_bots.sh --preset=stability --jobs=1 --timeout=2700 --tag=confirm_valley_stability --extra=--perf
tools/run_bots.sh w.campaign:novice:1:assist --jobs=1 --timeout=5400 --tag=confirm_campaign --extra=--perf
# the Valley matrix: --preset=balance's 22 runs and the expert on seeds 2-3 (plan §6.4: the expert on seeds 1-3), 30
tools/run_bots.sh <policy>:<skill>:<seed> --jobs=1 --timeout=1500 --autoplay=2400 --tag=confirm_valley --extra=--perf
# P38's acceptance runs: each oath first, assisted (--preset=world_orders)
tools/run_bots.sh w.order_<march|wood|crown>:novice:1:assist --jobs=1 --timeout=3600 --tag=confirm_world_orders --extra=--perf
```

### The Iron Regiment's phase thresholds: a layout defect, fixed before the matrix (commit `a7da72d`)

**The design.** Plan §5.13 gives the battle three phases by its bar - the Wall (100 % -> 60 %), the Charge (<= 60 %:
"six cavalry charge from the stables in pairs; all four ballistae fire; surviving formations regroup on their
banners"), the Last Stand (<= 25 %) - and §2.10 makes the bar the aggregate of what spawned, the engines included.
P34's BattleBoss begins a phase at its fraction or, so that "no composition stalls", once every unit of the phases so
far has fallen (the phase-spent rule). The ballistae are meant to stand into the Charge (they "fire" in it), and
nothing in the plan, P34 or P36 asks the giant to break them or their crews before a phase may begin: the phases are
meant to follow from the fall of the phase before. So the numbers were a layout defect, not a design that wants the
ballistae broken first - and the fix is the threshold, for every composition, not a message to the player.

**Why the Charge never came.** The four ballistae count 3,600 in the bar (25.6 % of the desktop aggregate) and the two
crews of the inner pair are members of the Wall's encounter; the gate bastions' pair stands 16 m up, beyond a stage-4
giant's blows and throws (lane P39: every ranged try at them given up). With the engines and those crews standing,
the bar after a phase's fighting units fall is (BattleBoss's own planned units, `test_aldmere_stonehold_content`):

| Composition | Aggregate | After the Wall (the Charge was at 0.60) | After the Wall and the Charge (the Last Stand was at 0.25) |
| --- | --- | --- | --- |
| Desktop (stages 4-6) | 14,080 | 0.622 | 0.452 |
| Web (stages 4-6) | 11,740 | 0.670 | 0.465 |

Neither threshold could be reached that way, and the phase-spent rule waited on the crews: a giant who did not hunt
the two crews at the bailey's far corners never saw the Charge (lane P39's crown-first runs, four iterations; the M8
release check's assisted run stopped at 62 % "with the Wall felled and nothing that shoots"), and no giant who could
not break the ballistae would have seen the Last Stand by its fraction.

**The fix** (`tools/data/world/aldmere.json`, the battle arena's phases; chunk `c6_3` rebuilt with `tools/check.sh
--only=world --build-args=--chunks=c6_3`, its seams checked: only the FortBattle node's two numbers changed): the Charge
at 0.70 and the Last Stand at 0.50, the smallest round fractions above both compositions' bars (3 and 3.5 points of
margin on the web). `scripts/world/battle_boss.gd`'s header says so. Two tests guard it:

- `test_aldmere_stonehold_content.test_every_battle_phase_begins_once_the_phases_before_it_fall` (integration, new):
  for every battle of the layout, both compositions and stages 4-6, each phase's `below` is at or above the bar the
  phases before it leave with every engine and its crew standing; it failed 12 times on the old numbers. The battle's
  existing content test now expects [1.0, 0.7, 0.5] (the change is deliberate).
- `test_iron_regiment_world.test_the_phases_follow_the_wall_and_the_charge_with_the_ballistae_standing` (gate, new,
  desktop and web): in the real bailey the Wall's members but its two crews fall - the Charge begins with every
  ballista and crew standing; its six riders fall - the Last Stand begins. 4 failures on the old numbers.

No data of the units changed: this is not a fourth tuning iteration. The Charge now begins when about 79 % of the
Wall's health is gone on desktop (91 % on the web), the Last Stand when about 72 % (83 %) of the riders' is gone.

### The crown order at stages 4 and 5 (before the matrix)

| Run | Stage | Result |
| --- | --- | --- |
| `confirm_world/w_order_crown_novice_1` (the matrix's crown-first order) | 4 | **stopped at 627.3 s on a stuck** (`bot_failed`): "no progress toward (649.8, 57.9, -88.6) after every recovery" - its smash task in the gateway (from z -82.4), after a death's reload by the fort; the battle engaged once (its lowest bar 0.94), 1 death (the north-east bastion's ballista). On the way a stuck at the war camp's south entrance (521, 155) was recovered only by a teleport. It reached the fort gate's waystone at tick 26,670 (lane P39's same seed: 16,316, a run that went on into the battle) |
| `confirm_ir4/w_order_crown_novice_2` (until the crown's oath is done) | 4 | **the battle not won**: six attempts, their lowest bars 0.85, 0.79, 0.91, 0.90, 0.78 and 0.83 at the stop - the bar never reached the Charge's 0.70, so no phase change; six deaths (the fort's ballistae 5, the Regiment's shield brace 1), the ballistae 3,335 of the 4,521 damage taken in the battle (74 %); 1,369.8 s simulated |
| `confirm_ir5/w_peaceful_novice_1` (`--bot-oaths=march:help,crown:breach`) | 5 | **stopped at 968.9 s on a stuck** at the fort gate (650.1, -86.9) on the way to the hurl point by the west bastion's ballista (709, -219.3); the battle never engaged; 1 death (in the march, the Hollow's shield brace) |

**Why the stage-5 run and the crown-first run stopped at the gate.** A replay of the ir5 run's last save (`--continue`,
`--bot-trace=1`; `m9_w23/confirm/ir/probe_ir5_gate.log`) has the giant fight the gate garrison, reach the gateway at
24-29 s and enter at 65 s, then stand 85 s against the west bastion's bailey face going for its hurl point. A probe (a
temporary gate test, `ir/probe_gate.log`) walked a stage-5 (radius 2.90 m) and a stage-4 (2.20 m) giant straight south
from (650, -60) through the broken gate: each stopped dead at z -73 to -75 against the gate garrison's pike formation
(`gate_pike_1-10` 2.5-4.4 m and the banner 6.6-7.5 m from his centre), with its AI on or off. The giant's own path from
(650, -60) runs (650, -84) -> (650, -87) -> (650, -105): straight through the formation, and the gateway between the
bastions is 18 m wide with the formation about 8 m wide in its mouth, about 5 m beside each flank against a 4.4-5.8 m
wide giant. Lane P39's runs had the same stuck spots ((650, -75.5), (649.4, -83.5)) and recovered each by a sidestep and
jump; on the merged world (the fort gate's nav links snapped to the rebaked navmeshes) two of three runs did not. The
garrison is meant to hold the gate; a giant who does not break the formation first, or a path round its flanks, is
what stops - a question of the bot's recoveries and the gate's room (FOLLOWUPS, "From the M9 confirmation").

So at stage 4 the battle is still not won: the novice brings the bar to 0.78 at best against the Charge's 0.70 - the
fort's four ballistae kill it five times in six (74 % of the damage taken), as in lane P39's runs - and the Charge's
threshold is no longer what holds it back. The crown order's stage-4 battle stays a miss, with its cause the ballistae,
reported for P40 (FOLLOWUPS: the M8 release check's Iron Regiment row, annotated).

### Stability (plan §6.2)

| Run | Result | Notes |
| --- | --- | --- |
| The world, 60 minutes (`--preset=world_stability`: the assisted novice, `--bot-loop` through the presets from `--mode=world --new-game`; `confirm_world_stability`) | **pass** | 3,600 s simulated in 2,305 s of wall, exit 0; two campaigns completed back to back (peaceful in about 1,480 s, conqueror in 1,430 s) and the third (mixed) at its grow6 stage at the end; 0 deaths in the hour; no breach, no `world_blocked`, no duplicated reward, no invariant failure (the lock and targeting invariant included); 3 loads at the Kingsgate shelf, 1,107 / 1,114 / 1,107 nodes (0.6 %), orphans 0; 0 errors, 0 warnings on the run's own counter (Godot's exit report after each completed campaign is a separate open item: FOLLOWUPS, "From the M9 gate review (lane review)", owner P40); the last campaign's 5 stuck moments all recovered by a sidestep and jump, no teleport; CPU per tick p95 6.93 ms |
| The Valley, 30 minutes (`--preset=stability`; `confirm_valley_stability`) | **pass** | 1,800 s simulated in 998 s of wall, exit 0; three slices completed (help_cache 506.9 s, help_ogre 472.9 s, intimidate 489.7 s - lane P39's 507, 473 and 490 s) and the fourth (force) under way; 0 deaths; no breach, no duplicated reward, no invariant failure; 4 loads, 1,554 / 1,561 / 1,561 / 1,561 nodes (0.5 %), orphans 0; 0 errors, 0 warnings on the run's own counter; 2 stuck moments (recovered), no teleport; CPU per tick p95 6.52 ms |
| The campaign's hand-over (`w.campaign:novice:1:assist`: the Valley's New Game, the Kings' Door, the world; `confirm_campaign`) | **pass** | the Valley in 504 s (its seven segments), the march's meeting with Edda at 765 s, the Stone Throne at 1,972 s simulated (1,129 s of wall), campaign complete; exit 0, no breach, no invariant failure, 0 errors, 0 warnings on the run's own counter (the exit report after the completed campaign a separate open item, as above), 0 deaths; its two loads are two levels (the Valley 1,554 nodes, the world 1,109) |

As in lane P39's runs, each world process prints Godot's exit report of leaked resources after its `AUTOPILOT_RESULT`
(static caches holding their scenes at quit): after the run's own error count (0), lane P39f's recorded item. The 0 errors
and 0 warnings of these §6.2 rows are the run's own counter; the process's exit report is a separate open item
(FOLLOWUPS, "From the M9 gate review (lane review)", owner P40; M9 gate, lane review).

### The world matrix (`confirm_world`, 21 runs)

The novice and the expert on seeds 1-3 of the three presets and the three first-oath orders (the novice), unassisted;
lane P39's report set (`p39_report_set_fx1`: the novice on seeds 1-2, the expert on seeds 1-3) beside it. 12 of the 21
reach the Stone Throne (P39's set: 9 of 18):

| Run | Done | Human est. (min) | Deaths | Stopped at | The bosses (attempts: each attempt's lowest health share) | P39's set, the same seed |
| --- | --- | --- | --- | --- | --- | --- |
| w_peaceful_novice_1 | yes | 42.8 | 6 | | the Matriarch driven out (1: 59 %); Harrok spared (4: 40, 30, 40, 25 %) | yes, 34.3 min, 1 death |
| w_peaceful_novice_2 | yes | 41.3 | 4 | | the Matriarch driven out (1: 58 %); Harrok spared (3: 40, 37, 34 %) | yes, 34.6 min, 3 |
| w_peaceful_novice_3 | yes | 43.3 | 4 | | the Matriarch driven out (1: 60 %); Harrok spared (3: 35, 35, 25 %) | - |
| w_conqueror_novice_1-3 | no | 20.5-24.0 | 6, 7, 6 | the oaths: the den, six deaths each | the Matriarch (6 attempts each, lowest 9, 14, 12 %) | no, the den (4 and 17 % on seeds 1-2) |
| w_mixed_novice_1 | yes | 30.4 | 6 | | Harrok spared (5: 33, 43, 37, 38, 25 %) | yes, 24.7 min, 2 |
| w_mixed_novice_2 | no | 30.2 | 7 | the champion: six deaths | Harrok (6: 38, 60, 35, 33, 40, 46 %) | yes, 25.3 min, 3 |
| w_mixed_novice_3 | yes | 34.2 | 6 | | Harrok spared (5: 52, 42, 33, 40, 25 %) | - |
| w_order_march_novice_1 | yes | 31.4 | 2 | | Harrok spared (1: 25 %) | yes, 32.3 min, 4 |
| w_order_wood_novice_1 | yes | 29.8 | 1 | | the Matriarch driven out at stage 4 (1: 58 %); Harrok spared (1: 25 %) | yes, 30.1 min, 3 |
| w_order_crown_novice_1 | no | 15.1 | 1 | the oaths: stuck at Fort Aldmere's gate | the battle (1: 94 %) | no, the battle (6: 65-100 %) |
| w_peaceful_expert_1 | yes | 57.8 | 7 | | the Matriarch driven out (1: 57 %); Harrok spared (3: 43, 37, 25 %) | no, the Hollow (six deaths) |
| w_peaceful_expert_2 | yes | 46.3 | 5 | | the Matriarch driven out (1: 59 %); Harrok spared (1: 25 %) | no, the Hollow |
| w_peaceful_expert_3 | no | 39.4 | 10 | the oaths: the march's resolve, six deaths (the toll fort's tower archers four) | - | no, the Hollow |
| w_conqueror_expert_1, _3 | no | 29.1, 30.8 | 3, 4 | the oaths: the den's 744 s | the Matriarch (4 attempts each: 37-50 %) | slain in 1 and 2 attempts; then Harrok's duel (6 deaths, the duel's time) |
| w_conqueror_expert_2 | no | 48.4 | 8 | the champion: the duel's time | the Matriarch driven out (3: 50, 43, 48 %); Harrok (6: 47, 11, 22, 30, 18, 95 %) | no, the den's time |
| w_mixed_expert_1-3 | yes | 44.0, 31.7, 40.1 | 7, 1, 6 | | Harrok spared (3, 2, 4 attempts) | yes, 29.1, 27.0, 26.6 min; 1, 1, 0 deaths |

No run crashed, met an invariant failure, an error or a warning in its own count, or granted a reward twice; no stop
was `world_blocked` (each was `bot_failed`: a path existed). Godot's exit report of leaked resources follows every
world run's result, as in lane P39's runs.

### The targets (plan §6.4) on the merged code

`python3 tools/bot_report.py <confirm_world> world_targets` beside lane P39's report set (`world_targets` of
`p39_report_set_fx1` with this phase's `bot_report.py`, so both read the same rules). This phase changed one row's
reading: the deaths per boss attempt sequence count the first-oath orders' novice runs too (the battle is met only in the
crown-first order) and are taken per resolution - the Matriarch driven out or slain, Harrok spared or slain - with how
many of the sequences won; before, the orders were left out and a drive-out with no death and a slay stopped on its
sixth death averaged into one median (the Matriarch's 6/6/0/0 read "median 3, met"):

| Target (plan §6.4) | The merged code (W23 confirmation) | Lane P39's report set | Met |
| --- | --- | --- | --- |
| Completion, novice: at least 2 of 3 seeds per preset | peaceful 3 / 3, conqueror 0 / 3, mixed 2 / 3 | peaceful 2 / 2, conqueror 0 / 2, mixed 2 / 2 (miss) | **miss** |
| Completion, expert: 3 of 3, at most 2 deaths each | peaceful 2 / 3 (deaths max 10), conqueror 0 / 3 (deaths max 8), mixed 3 / 3 (deaths max 7) | peaceful 0 / 3 (deaths max 6), conqueror 0 / 3 (deaths max 8), mixed 3 / 3 (deaths max 1) (miss) | **miss** |
| Every first-oath order completes | crown no (breach), march yes, wood yes | crown no (breach), march yes, wood yes (miss) | **miss** |
| Human estimate of the main path 75-140 min (novice median, completed runs) | 41.3 min (raw 30.3; per preset peaceful 42.8, conqueror -, mixed 32.3) | 29.8 min (raw 21.4; per preset peaceful 34.5, conqueror -, mixed 25.0) (miss) | **miss** |
| Each §5.15 segment within its range (novice median) | Opening 5.3 (7-14); First oath 12.3 (10-30); Second oath 8.7 (18-35); Growth to 5, roaming 5.9 (0-40); Stonehold 10.3 (15-32) | Opening 4.0 (7-14); First oath 5.4 (10-30); Second oath 8.0 (18-35); Growth to 5, roaming 3.5 (0-40); Stonehold 8.8 (15-32) (miss) | **miss** |
| Deaths: 1-3 per boss attempt sequence (novice median, by resolution; the orders included) | battle breached median 1.0, won 0 of 1 (runs 1); matriarch driven out median 0.0, won 4 of 4 (runs 0/0/0/0); matriarch slain median 6.0, won 0 of 3 (runs 6/6/6); harrok spared median 2.5, won 7 of 8 (runs 4/6/4/3/2/2/0/0) | battle breached median 6.0, won 0 of 1 (runs 6); matriarch driven out median 0.0, won 3 of 3 (runs 0/0/0); matriarch slain median 6.0, won 0 of 2 (runs 6/6); harrok spared median 2.5, won 6 of 6 (runs 2/3/1/3/4/1) (miss) | **miss** |
| Deaths: at most 2 in any other segment (novice) | max 2 (w_peaceful_novice_1 Stonehold) | max 1 (w_conqueror_novice_1 Second oath) (met) | met |
| Lone humans flee or rout >= 70 % of their engaged time, stages 4-6 (pooled) | 4 % (melee only, archers and mages left out as §5.14 keeps them at range: 0 % of 371 s) | 3 % (melee only, archers and mages left out as §5.14 keeps them at range: 0 % of 280 s) (miss) | **miss** |
| Formations hold or brace >= 50 % of their engaged time while the banner lives (pooled) | 79 % | 84 % (met) | met |
| At least half of the locks at stages 4-6 are formation groups or banners while a formation is engaged (pooled) | 89 % | 87 % (met) | met |
| At least 2 engines thrown per run that reaches stage 6 | 11 of 12 runs (per run 4/4/4/4/4/4/4/4/4/4/4/0) | 9 of 9 runs (per run 4/4/4/4/4/4/4/4/4) (met) | **miss** |
| Off-camera share of the hits taken under 20 % | median 16 % (pooled 16 % of 5599 hits) | median 13 % (pooled 9 % of 3406 hits) (met) | met |
| Music in combat under 25 % of stage 4-6 time among only lesser enemies (pooled) | 43 % | 43 % (miss) | **miss** |
| Every slotted ability used at least once a run | never used when ready, by runs: rampart_grip 12, formation_sweep 11, titan_stomp 9, earthquake 8, heavy_footfall 7, crushing_grip 7, crag_hurl 5, boulder_hurl 4, titan_surge 1 | never used when ready, by runs: rampart_grip 9, titan_stomp 9, earthquake 6, heavy_footfall 6, boulder_hurl 5, formation_sweep 4, crag_hurl 3, crushing_grip 2 (miss) | **miss** |
| No ability over 40 % of ability damage | max 98 % (runic_bolt, w_peaceful_expert_3) | max 90 % (runic_bolt, w_peaceful_expert_1) (miss) | **miss** |
| Worst streaming work frame <= 12 ms (headless; the batch's runs share 4 CPUs) | 33.9 ms | 63.5 ms (miss) | **miss** |
| Loaded margin >= 200 m and no thrash | min 253 m, thrash 0 | min 253 m, thrash 0 (met) | met |
| CPU per tick p95 <= 8 ms | median 8.40 ms, max 10.64 ms | median 8.79 ms, max 11.51 ms (miss) | **miss** |

**One target that held in lane P39's report set misses here: the engines thrown at stage 6** (11 of 12 runs that reached
stage 6 threw at least 2; P39: 9 of 9). The run that threw none (`w_peaceful_expert_2`) spared Harrok on its first
attempt without a death and finished, so it never came back past the Moot battery. In lane P39's set every run's walk
from the Standing Stones (where the giant grows to 6) to the Moot fought the battery - that main-quest stage dealt
34,000-38,000 damage in 44-144 s in all eleven of its runs that got there. In the confirmation's runs ten of fourteen
walked it in 30-44 s and dealt nothing: traced on `w.mixed:novice:1` (`m9_w23/confirm/moot/`), the giant's leg from the
Standing Stones runs north of the battery, its nearest point 49.5 m from the first ballista and 51.2 m from the second -
just beyond the bot's siege reach (`SIEGE_SEEK_M`, 45 m: an engine further off is not sought) - while the battery shoots
at it. Lane P39f's rebuild is the change on that ground: chunk `c3_1`'s titan navmesh went from 263 to 323 polygons (the
trunks and rocks in the clearings and on the road gone), so the leg takes another line. The engines were still seized
and thrown in every other run that reached stage 6: during that walk in the four that fought there, and in the duel's
stage in the rest - each of which died in the duel at least once and came back. Not a game defect (the battery fires on
a stage-6 giant on its plateau as it should; a player who walks by is shot at); the bot's reach is a rule of play, so no
fix here: reported (FOLLOWUPS) with the plan's measure, which assumes the battery is met.

Every other target that held in lane P39's set holds: at most 2 deaths in any other segment (max 2), formations hold
or brace 79 % (84 %), group locks 89 % (87 %), the off-camera share 16 % (13 %), the loaded margin 253 m with no
thrash. The misses are lane P39's misses, with their numbers moved by the merged code as below.

### What the merged code changed in the runs

The confirmation's runs replay lane P39's seeds on new code, so they part from P39's runs early. Where a result moved,
these are the changes the bot met, each traced or counted (the evidence beside each):

- **The Raiders' Hollow on the way to Brannock** (every preset). After stage 4 the bot walks the King's Road from the
  Kingsgate shrine to Edda. On the merged world its leg follows the road's bend at (-60, 582) and passes about 23 m
  from the Hollow's shield wall, which holds its post at (-85, 565-571); on lane P39's world the same seed's leg ran
  about 25 m further north, 45 m or more from the wall. Traced on `w.mixed:expert:3` on both codes (`--bot-trace=1`,
  P39's tree `8583a46` replayed from an archive: `m9_w23/confirm/hollow/`): at 167 s the merged run is at (-92, 596)
  and the next second turns to fight `raider_shield_4`, 22.9 m off and aware of it - the bot fights any aware enemy
  within its engage radius (28 m at stage 4) - where P39's run passed at (-98, 624) and (-72, 612) and met Edda at 181
  s. No trunk or scenery changed there (chunk `c3_6`'s 27 trunks and 72 scenery instances are the same before and
  after lane P39f's rebuild); its navmeshes were baked again (the titan layer 287 -> 286 polygons) and the leg's line
  is the change. So the march's meeting, for the runs that take the march first, took a median 226 s (94-874) against
  54 s (53-88) in P39's set; 47 stuck moments fell in the Hollow's two cells (P39's set: 8); deaths to the Hollow's
  members in runs whose oath does not ask for the Hollow are 6 (P39's set: 4). Not a game defect: the raiders see a
  giant 23 m off on the road, as they should. Whether the bot should leave its road for a formation that holds its
  post and does not come for it is the bot's rule (FOLLOWUPS); the time it adds moves the first oath's segment into
  the plan's range (12.3 min, range 10-30; P39 5.4).
- **The war camp's shield wall stands across the King's Road** at the camp's south entrance. Lane P39f moved the wall
  and its banner 4 m into the camp (out of a tent: P39f, "Placed fights stand on open ground"); the King's Road runs
  into the camp from (545, 232) to (522, 160) and on to (520, 120), and the wall's front rank now stands at z 164
  across its line. The giant walking the road through the camp at peace presses against the neutral front rank: 30
  stuck moments at (518-523, 155-167) in the confirmation's world runs (P39's set: none), 8 in one run
  (`w_mixed_expert_3`), one recovered only by a teleport (the crown-first run). Not a defect against the plan (a
  camp's wall where the road comes in), but a giant at peace has to squeeze past a wall of neutral shields on the main
  road (FOLLOWUPS).
- **The Troll Matriarch's den is a clearing now.** Lane P39f's grids fix removed every trunk and scenery instance from
  the places' clearings; within the den arena's 45 m, 15 trunks are gone (P39f's trunk probe before the fix:
  `m9_w23/P39f/world/probes/trunk_probe_before.log`), three of them 2.8-5.8 m from the three braziers. The expert's
  brazier lure (lane P39's iterations 1-3: the giant draws her into a brazier's reach before breaking it) was made
  and measured on the den with those trunks: there the conqueror experts slew her in two runs of three (in 1 and 2
  attempts); on the merged code in none of three - every attempt ends at 37-50 % of her health, two runs stop on the
  den's 744 s limit after four attempts (three and four deaths), and the third drives her out (all three braziers
  burned) after three. The novice, who does not lure, is where it was (six attempts on each seed, down to 9, 14 and
  12 %; P39's set 4 and 17 % on seeds 1-2). A trace of the expert's den (`m9_w23/confirm/den/`) shows the attempts
  but not why the lure no longer pays; the den without its trunks is the merged code's change in that fight, the lure
  a bot rule built on the old den (FOLLOWUPS).
- **The walk to the Moot passes the Moot battery out of the bot's siege reach** (the engines thrown, above). Chunk
  `c3_1`'s titan navmesh went from 263 to 323 polygons with the rebuild; the giant's leg from the Standing Stones now
  runs 49.5-51.2 m from the battery's ballistae, beyond `SIEGE_SEEK_M` (45 m).
- **Fort Aldmere's gate** (the crown's breach): above, "The crown order".
- **The peaceful experts** get past the Raiders' Hollow now (P39's set: six deaths each there, all three stopped) and
  two of three complete; their deaths moved to the toll fort's tower archers (10 of 22) and pikes (4) on the march's
  help - the third stops there on its sixth death.
- **What did not move.** The Millford raid ends as in P39's set (defended or abandoned; no death to a raid's raider
  in either set). Harrok's duels cost the novice as many deaths as before (spared: median 2.5, P39's set 2.5). The
  novice's den is the same narrow miss. The Valley (below) is unchanged.

So the mixed experts, whose three runs P39's set had complete with 1, 1 and 0 deaths, complete with 7, 1 and 6: the
Hollow on the road (an archer each in two runs), the war camp's sabotage (153, 200 and 486 s against 63-83 s; its
riders twice, a camp ballista and a wandering pike column, four deaths in two runs) and the Stonehold (a clan scout
twice, the battery's catapult once, Harrok four times against twice).

### The Valley matrix (`confirm_valley`, 30 runs; plan §6.4 item 1, the regression)

`--preset=balance`'s 22 runs (the novice on seeds 1-5 of `help_cache`, `help_ogre` and `intimidate` and on seeds 1-3 of
`force`, the expert on seed 1 of the four) and the expert on seeds 2-3 of the four (plan §6.4: the expert on seeds 1-3),
`--timeout=1500 --autoplay=2400`; `python3 tools/bot_report.py <batch>` on all 30 and on the 24 of seeds 1-3, which are
lane P39's matrix's runs (`p39_iter0_valley`, on W22's Valley rules: no later change of lane P39 acts in the Valley):

| Skill | Policy | Completed: lane P39 -> the confirmation, seeds 1-3 (all seeds) | Human est. median (min), lane P39 -> seeds 1-3 (all) | Deaths median (boss) |
| --- | --- | --- | --- | --- |
| novice | force | 3 / 3 -> 3 / 3 | 14.9 -> 14.9 | 0 (0) |
| novice | help_cache | 3 / 3 -> 3 / 3 (5 / 5) | 15.0 -> 15.0 (15.2) | 0 (0) |
| novice | help_ogre | 3 / 3 -> 3 / 3 (5 / 5) | 14.0 -> 14.0 (14.0) | 0 (0) |
| novice | intimidate | 3 / 3 -> 3 / 3 (5 / 5) | 12.6 -> 12.6 (13.2) | 0 (0) |
| expert | force | 2 / 3 -> 2 / 3 | 18.1 -> 18.0 | 0 (0) |
| expert | help_cache | 3 / 3 -> 3 / 3 | 18.8 -> 18.8 | 0 (0) |
| expert | help_ogre | 3 / 3 -> 3 / 3 | 17.2 -> 17.2 | 0 (0) |
| expert | intimidate | 3 / 3 -> 3 / 3 | 16.4 -> 16.4 | 0 (0) |

| Item (plan §3.4, §6.4; `docs/HOW_IT_PLAYS.md`) | Target | Lane P39 (`p39_iter0_valley`) | The confirmation: seeds 1-3 (all 30 runs) | Held |
| --- | --- | --- | --- | --- |
| Off-camera hits, median share of the hits taken | under 20 % | 19 % | 19 % (19 %; at most 29 %) | yes: met |
| Thornwick hostile at the end of a help or intimidate run | never | never (18 runs) | never (18; 24) | yes: met |
| The novice's tries at the Ogre King (deaths there, median) | 1-2 deaths | 0 | 0 (0: none in 18 runs) | yes (under the range, as since P22) |
| Damage per segment, forest / ruins (x maximum health, novice median) | <= 0.6 | 1.23 / 1.00 | 1.23 / 1.00 (1.39 / 1.00) | yes (over, as since P17b; P22 1.27 / 1.23) |
| The force branch's return leg inside the 240 s watchdog | 3 of 3 | novice 3 / 3, expert 2 / 3 | novice 3 / 3 (the Deadfall 80, 124 and 221 s), expert 2 / 3 (113 and 85 s; seed 2 ran out the watchdog again) | yes (the expert's seed 2: **miss**, as in lane P39's matrix) |
| The expert on seeds 1-3 | 3 of 3 a policy, at most 2 deaths each | 11 / 12, no death | 11 / 12, one death (the force run on seed 2, on the road back) | yes (force 2 of 3: **miss**, as in lane P39's matrix) |
| Soldiers in FLEE or ROUTED at stage 3 (novice median) | at least 50 % | 38 % | 38 % (46 % over the 18 novice runs; runs 11-64 %) | yes (**miss**, as in lane P39's matrix) |

- The novice's deaths on seeds 1-3 are lane P39's five (all in the ruins: the brace 2, an archer's shot 2, a mage's bolt
  1); seeds 4-5 add six (the ruins 3, and on seed 5 the forest ogre's wolf's lunge in all three policies). The expert's
  one death: the force run on seed 2, to the village road's ambush archer on the way back, before the same Deadfall
  watchdog as in lane P39's matrix (241.6 s of the stage).
- CPU per tick p95 median 5.65 ms, max 6.31 ms (three at a time; lane P39's two at a time 5.47 and 5.93); 0 errors, 0
  warnings, 0 invariant failures, no teleport; 33 stuck moments, all recovered (13 at the Hollow's way out, nine of them
  on seeds 4-5).
- **What the merged code changed there.** 17 of the 24 runs replay lane P39's to the tick (the same simulated seconds,
  kills, hits and world flags hash); seven part from them - the expert's on seed 1 of `force` (the same ticks, another
  flags hash), seeds 2-3 of `force`, seeds 1-2 of `help_cache`, seed 1 of `intimidate`, and the novice's `intimidate`
  seed 3 - first at the ruins' courtyard (two runs) or on the way back (the Deadfall, the crown). Of the merged changes
  only one acts in the Valley by its code: lane P39f's leash return (`0445b85`: a member sent home rides round a body in
  its way, and after six path failures ends its return where it is and fights on); the others act on units with targets
  of their own, templates, world events, the world's chunks, the HUD and the web tools. Checked: the merged code with
  only that commit's change to `scripts/actors/enemy_actor.gd` reverted, in a copy of the tree (`m9_w23/confirm/leash/`:
  `git archive a7da72d` with the import cache, the commit's diff applied in reverse), replays lane P39's runs to the
  tick for three of the seven (the expert's `help_cache` seed 2 and `intimidate` seed 1, the novice's `intimidate` seed
  3: the same simulated seconds, kills, hits and flags hash). No item moved.

### P38's acceptance orders, assisted (`confirm_world_orders`; `--preset=world_orders`'s three runs)

The novice, seed 1, assisted (damage taken x0.25), each oath first, at the end of the pool (two of them beside the
Valley matrix's last runs, then the crown run alone); P38's acceptance runs on W22 beside them (`docs/systems/P38.md`,
"The acceptance runs (M9)"), where all six completed:

| Run | Oaths | Result | Human est. (min) | Deaths | Stuck moments (teleports) | P38's run (W22) |
| --- | --- | --- | --- | --- | --- | --- |
| order_march | march help, crown parley | **completed**: Harrok spared at his first attempt, the throne at 1,119 s simulated | 28.0 | 0 | 9 (0) | completed, 28.7 min |
| order_wood | wood drive, march force | **completed**: the Matriarch driven out at stage 4 at her first attempt, Harrok spared, the throne at 1,252 s | 30.2 | 0 | 18 (2) | completed, 27.6 min |
| order_crown | crown breach, wood slay | **stopped** (`bot_failed`): the crown oath's stage ran out its 1,320 s at 1,472 s simulated, the battle not won | 29.8 | 2 | 30 (4) | completed, 41.5 min (Corvane spared) |

**The battle's phases follow now** (the threshold fix, in a real run): the Charge began at 621 s and the Last Stand 139 s
later at 760 s, the bar at 0.499; the giant died 5 s into the Last Stand (a rider's charge, `regiment_rider_2`). After
the reload the battle took up again at the Charge (949 s), the Last Stand came back at 1,081 s (0.495), and the giant
died in it again at 1,270 s (the east bastion's ballista); the third approach ran out the stage's time at the Charge
(0.67). Of the 3,483 damage taken in the battle the ballistae dealt 58 %, the riders 31 %. Each of the three walks in
from the fort gate's waystone stopped against the gate garrison in the gateway's mouth ((650, -76): a sidestep, a
replan, a far replan, then a teleport, 18 s each time; the row on the gate in FOLLOWUPS), and at the end the bot found
no path from where it stood in the bailey ((629.6, -129.5)) to its goal, though one existed from the gateway's inner end
(its diagnosis: "a pocket the bake did not connect"; not probed further here). So P38's acceptance of the crown order
does not hold on the merged code: the battle at stage 4 is the M8 release check's row (FOLLOWUPS, annotated), the gate
the new row on the garrison.

### Every target of plan §6.4 and §6.2 on the merged code

| Target | Measured (the merged code) | Met | Why, where it misses (the row in `docs/plans/FOLLOWUPS.md`, "From the M9 confirmation", unless named) |
| --- | --- | --- | --- |
| §6.2 the world, 60 minutes: no crash, no `world_blocked`, no duplicated reward, no unrecoverable targeting state, no invariant failure, nodes after each load within 10 % of the first, 0 errors and warnings | all held (`confirm_world_stability`; nodes within 0.6 %; 0 errors and 0 warnings on the run's own counter) | met | Godot's exit report after each completed campaign is a separate open item (FOLLOWUPS, "From the M9 gate review (lane review)", owner P40) |
| §6.2 the Valley, 30 minutes | all held (`confirm_valley_stability`; nodes within 0.5 %) | met | |
| §6.2 the campaign's hand-over | the Valley's New Game to the Stone Throne, assisted (`confirm_campaign`; 0 errors and 0 warnings on the run's own counter) | met | the exit report after the completed campaign: as above |
| Completion: the novice at least 2 of 3 seeds per preset | peaceful 3 / 3, conqueror 0 / 3, mixed 2 / 3 | **miss** | the conqueror's slay of the Matriarch: six attempts on each seed, down to 9-14 % of her health - her phase 2 (frenzy, whelps) kills the novice as she nears the end (a narrow miss, as in lane P39's set) |
| Completion: the expert 3 of 3, at most 2 deaths each | peaceful 2 / 3 (deaths 7, 5, 10), conqueror 0 / 3 (3, 8, 4), mixed 3 / 3 (7, 1, 6) | **miss** | the peaceful experts die to the toll fort's tower archers on the march's help; the expert's brazier lure no longer pays on the den the rebuild cleared; the mixed experts meet the Raiders' Hollow on the road and the war camp's riders |
| Every first-oath order completes | the march first and the wood first yes, the crown first no (assisted too: P38's acceptance order, which completed on W22) | **miss** | the Iron Regiment at stage 4 (unassisted, the fort's ballistae: five deaths of six, the bar at 78 % at best; assisted, the Last Stand reached twice and lost to a rider and a ballista, the oath's time out) and the gate garrison in Fort Aldmere's gateway (two crown runs of three stopped on a stuck; the assisted run teleported out of it three times) |
| The main path 75-140 minutes (human estimate) | 41.3 (raw 30.3) | **miss** | the bot walks from objective to objective (no exploring, sealed places, cairns or side quests); a timed human run is the measure (owner, NOT RUN) |
| Each §5.15 segment within its range | the first oath 12.3 (10-30) and the roaming 5.9 (0-40) in; the opening 5.3 (7-14), the second oath 8.7 (18-35) and the Stonehold 10.3 (15-32) under | **miss** | as the main path's |
| Deaths 1-3 per boss attempt sequence | Harrok spared 2.5 (won 7 of 8); the Matriarch driven out 0, slain 6 (not won); the battle 1 (not won) | **miss** | Harrok in range; the Matriarch's drive-out costs nothing, her slay and the battle are not won (above) |
| At most 2 deaths in any other segment | at most 2 | met | |
| Lone humans flee or rout at least 70 % of their engaged time | 4 % (the melee lone humans 0 % of 371 s) | **miss** | a lone soldier's awe (35 of 70 morale) leaves it above its flee threshold; the lever is the world soldiers' awe loss (46 or more) |
| Formations hold or brace at least 50 % while their banner lives | 79 % | met | |
| At least half of the locks are group or banner locks with a formation engaged | 89 % | met | |
| At least 2 engines thrown per run that reaches stage 6 | 11 of 12 preset runs (with the orders 13 of 14) | **miss** (held in lane P39's set: 9 of 9) | the walk to the Moot passes the battery 49.5-51.2 m off on the rebuilt world, beyond the bot's siege reach (45 m); the one run that won the duel at once never came back past it |
| The off-camera share of the hits under 20 % | the world 16 %; the Valley 19 % (the 30 runs' median, at most 29 % in a run) | met | |
| The music in combat under 25 % among only lesser enemies | 43 % | **miss** | P28's intensity rules count any engaged enemy (the mix data) |
| Every slotted ability used at least once a run | Rampart Grip unused in 12 runs of 18, Formation Sweep 11, Titan Stomp 9, Earthquake 8, Heavy Footfall and Crushing Grip 7 | **miss** | the bot's rotation: the windows come while the novice is mid-blow |
| No ability over 40 % of the ability damage | 98 % at most (Runic Bolt, an expert); the novice's completed runs 40-79 % | **miss** | the bot's policy (the expert leans on Runic Bolt) |
| The worst streaming work frame at most 12 ms headless | the world walk alone 12.19 ms; the bot runs 17.9-33.9 ms (three at a time) | **miss** | a large props part's text parse (lane P39f's row; exports ship binary scenes) |
| The loaded margin at least 200 m, no thrash | 250.3 m on the walk, 252.7-255.3 m in the runs; thrash 0 | met | |
| CPU per tick p95 at most 8 ms | the captures 5.89 (the walk), 4.39 (40 members and two engines), 3.32 ms (the chase); the bot runs' median run 8.40 ms, the Aldmere March's fights 11.2-12.5 ms | **miss** in the runs' big fights (met on the captures) | three runs at a time on 4 CPUs; the war camp's 21 members with four crewed engines; a reference PC is the measure (owner, NOT RUN) |
| The XP and equipment budget tests pass (margins at least 50 XP) | the five budget suites pass (`test_world_xp_budget`, `test_world_budgets_wood`, `test_world_budgets_crown`, `test_world_equipment_budget`, `test_xp_budget`: 178 checks, run alone on this code and in the full check); the smallest margin 70 XP (two oaths to stage 6), stage 4 by 100, stage 5 by 160-170, the finale by 300 | met | |
| The Valley's items hold as P22 left them | no item moved: 17 of lane P39's 24 runs replay to the tick, seven changed by lane P39f's leash return; no novice death at the Ogre King (P22: 0); the forest and ruins damage 1.23 and 1.00 of maximum health (P22 1.27 and 1.23); the force branch's return leg: the novice 3 of 3, the expert 2 of 3 (P22 3 and 3); the stage-3 flee share 38 % (P22 40 %) | held (the items that missed before still miss) | the expert's force seed 2 runs out the Deadfall's watchdog (since lane P39's iteration 0), the segment damage is over 0.6 (since P17b), the Ogre King costs the novice no try (since P22) and the stage-3 share is under 50 %: the M6 gate's Valley row and "From the M9 confirmation" |

## M9 gate (lane aldmere): Fort Aldmere's gateway, the King's Road through the war camp and the crown-first order (tags `aldmere_*`)

Three items from the M9 confirmation (FOLLOWUPS, "From the M9 confirmation (W23)"), on `wave-23` (`f851b0d`). Two were
layout defects a player hits on the main path - fixed in the encounters' data, with gate-tier tests - and the third was
the crown-first order, which the first fixed at its cause. One change of the battle's composition follows plan §5.13,
and the battle now tells the giant which ballistae shoot (below). No number was tuned. The runs here: one or two Godot processes at a time beside the other M9 gate lane's on
the 4-CPU container, `--perf --bot-trace=1` on each; the batches are in the lane's evidence folder
(`m9_gate/aldmere/runs/<tag>/`; `exp/<name>/` holds the code each experiment ran). A seeded run replays exactly on the
same code: `aldmere_base_crown_assist` (the confirmation's code, `w.order_crown:novice:1:assist`) replayed
`confirm_world_orders`' crown run to the tick.

```
# the confirmation's code, then each change (the same command on each copy)
tools/run_bots.sh w.order_crown:novice:1:assist --jobs=1 --timeout=3600 --tag=aldmere_<base|fix1|e5>_crown_assist "--extra=--perf --bot-trace=1"
tools/run_bots.sh w.order_crown:novice:2:assist --jobs=1 --timeout=3600 --tag=aldmere_fix1_crown_assist_s2 "--extra=--perf --bot-trace=1 --bot-until=oath.crown.done"
tools/run_bots.sh w.order_crown:novice:2 --jobs=1 --timeout=3600 --tag=aldmere_<fix1|e5>_ir4 "--extra=--perf --bot-trace=1 --bot-until=oath.crown.done"
tools/run_bots.sh w.peaceful:novice:1 --jobs=1 --timeout=3600 --tag=aldmere_<fix1|e5>_ir5 \
  "--extra=--perf --bot-trace=1 --bot-oaths=march:help,crown:breach --bot-until=oath.crown.done"
```

### Fort Aldmere's gateway (commit `1855c3a`)

Every titan path into the bailey crosses the gate on its nav link from (650, -87) to (650, -105) - the bailey has no
other way in - and the gate garrison's pike formation (ten pikes and a banner, `encounter.aldmere_fort_gate`) stood on
that line 5-9 m before it (pivot (650, -79.1)): a wall of bodies 8 m wide in the 18 m gateway, about 5 m beside each
flank against a 4.4-5.8 m wide giant. Breached, the pikes advance 6 m and brace; at the parley they hold their post -
either way the giant stood against their front rank. The formation now stands in front of the west bastion beside the
road's approach (pivot (626, -75)); the archers, the bastions' crews and every rule of the garrison are as they were.
No rebuild: no builder reads an encounter's spawns (the world index keeps encounter centres only).
`tests/gate/test_fort_gateway.gd` walks the giant's own titan path from the gate's waystone:

| Walk (garrison alive, AI on) | The old post (pivot (650, -79.1)) | Now (pivot (626, -75)) |
| --- | --- | --- |
| the breach, stage 4 / 5 / 6 (radius 2.2 / 2.9 / 3.7 m), 25 s | stopped at z -72.2 / -71.6 / -71.2 | through the gate to z -127.1 each, the pikes' 11 alive and advancing as it passed |
| the parley (the gate opened), stage 4 / 6, 35 s to the forge | stopped at z -75.5 / -74.4 (152 m short) | at the forge (3.0 m) each, past the pikes at their post |
| the suite | 31 checks, 13 failures | 31 checks, 0 failures (21.7 s) |

### The war camp's shield wall and the King's Road (commit `ea95089`)

Lane P39f moved the wall 4 m into the camp, out of a tent, onto the road's line (pivot (520, 163); the road runs from
(545, 232) to (522, 160) and on to (520, 120)): a giant at peace walking the road through the camp stood against the
neutral front rank. The wall and its banner now stand on open ground west of the road between the camp's tents (pivot
(500, 163); its nearest post 18.9 m from the road's line). `tests/gate/test_war_camp_road.gd` (stages 4 and 6, both
ways along the road, the wall in the world): on the old post 9 failures of 17 (0.1 m from the road's line; the giant
held 30-34 s at (522-524, 159-167)); now 0 (never held more than 1 s).

### The crown-first order: why the Last Stand killed the assisted giant

The confirmation's assisted crown order (`confirm_world_orders`, replayed as `aldmere_base_crown_assist`) reached the
Last Stand twice (bars 0.499 and 0.495) and died in it, then ran out the crown oath's 1,320 s. The trace:

- Each of the three walks in from the fort gate's waystone stopped against the gate garrison in the gateway's mouth -
  13 stuck moments there, three of them freed only by a teleport (18 s each) - and the giant reached the bailey late
  and hurt. The first death: a rider's charge 5 s into the Last Stand, the giant at 44 health after a 139 s Charge
  fought under the four ballistae (three quarters of its health lost within 20-60 m of a bastion ballista). The second:
  the east bastion's ballista, after the bot had stood some 190 s by the gateway trying to lock the bastions'
  ballistae from a hurl point 26 m off, where a stage-4 giant does not see them (its ranged give-up rule restarts on
  each dodge). The battle's damage: the ballistae 2,018 (58 %), the riders 1,069 (31 %), soldiers 396.
- So the cause was the gateway, not the phases: the thresholds (0.7 / 0.5) and `a7da72d`'s tests stay as they are, and
  every phase stays reachable (`test_aldmere_stonehold_content`, the gate's `test_iron_regiment_world`).

With the gateway and the camp fixed (`fix1`):

| Run (assisted, P38's spec) | Result | Deaths | The battle | Stuck moments (gate, camp; teleports) |
| --- | --- | --- | --- | --- |
| `aldmere_base_crown_assist` (seed 1, the confirmation's code) | **stopped**: the crown oath's stage out at 1,472 s | 2 | three attempts; the Last Stand twice (0.499, 0.495), no yield | 30 (13 at the gate, 4 at the camp; 4) |
| `aldmere_fix1_crown_assist` (seed 1) | **completed** the order (crown breach, wood slain, the throne) at 2,006 s simulated, 42.9 minutes of human estimate | 0 | one attempt: the Charge at 673 s, the Last Stand at 803 s, Corvane spared at 858 s (the crown oath's stage 710 s); the battle's damage 1,306 (ballistae 821) | 21 (2 at the gate, 0 at the camp; 0) |
| `aldmere_fix1_crown_assist_s2` (seed 2, until the crown's oath) | **done** at 711 s | 0 | one attempt, spared; the battle's damage 970 | 6 (3 at the gate; 0) |

The bot still stands by the gateway trying to hurl at the bastions' ballistae it cannot see (two give-ups of 8-10 s in
each run): its ranged rule, the other M9 gate lane's (`scripts/debug/world_bot.gd`), costs time but no longer the order.

### The crown-first order unassisted, with the gateway fixed (`fix1`)

| Run | Stage | Result |
| --- | --- | --- |
| `aldmere_fix1_ir4` (`w.order_crown:novice:2`, until the crown's oath) | 4 | **the battle not won**: six deaths (`bot_failed` at 1,183 s), five attempts engaged at lows of 0.94, 0.95, 0.79 and 0.91 (the bar never at the Charge's 0.70); the gateway's stuck moments 5 (none freed by a teleport; `confirm_ir4`: 25, six teleports) |
| `aldmere_fix1_ir5` (`w.peaceful:novice:1`, the march's help then the breach) | 5 | **the battle reached** (`confirm_ir5` stopped on a stuck at the gate before it ever engaged): four attempts entered the bailey with 914, 736, 675 and 697 of 1,355 health and each died 27-43 s later, in the Wall; the run was stopped at 1,399 s by an operator's mistake (killed with the wrong process), so it has no result file - its trace is kept (`runs/aldmere_fix1_ir5_partial/`) |

**Why the stage-4 novice still loses.** Every death reloads the fort gate's waystone, a checkpoint taken before the
breach (no checkpoint is committed while the battle is engaged, and the breach's own request waits on the aware
garrison and then on the battle: the M8 release's rule), so each attempt breaks the gate again under the gate
garrison's four wall archers and the bastions' two ballistae, with the 678 health (60 %) the death floor gives back:

| Attempt (`aldmere_fix1_ir4`) | The garrison's pikes | The gate's smash | Into the bailey with |
| --- | --- | --- | --- |
| 1 (390 s, 554 health) | 20 s | 76 s, -429 | 234 |
| 2 (555 s) | 26 s | 68 s, -387 | (died before the bailey) |
| 3 (670 s) | 22 s | 67 s, -391 | 147 |
| 4 (803 s) | 16 s | 71 s, -425 | 203 |
| 5 (943 s) | 24 s | 71 s, -379 | 281 |
| 6 (1,059 s) | 23 s | 67 s, -379 | 70 |

The run's damage taken: the wall archers' arrows 4,185 (the largest share), the pikes' brace 1,368, the ballistae's
bolts 1,125, the shields' brace 569; in the engaged battle the ballistae 1,035 and soldiers 434. The confirmation's
run (`confirm_ir4`, the old post) met the same gate after each death but was teleported past the garrison's front
rank into the gateway by the bot's recoveries (six times) and took 341 from arrows. The assisted runs take a quarter of
it (`status.bot_assist`) and win. So the battle's own numbers are not what holds the unassisted novice back at stage
4: the gate after each death is. At stage 5 (`fix1_ir5`) the gate cost nothing: the march's help gives the giant
Brannock's banner, and while he carries it near the standing gate the garrison stands down, so he broke the gate at full
health with no one aware of him and the reloads came back with the gate broken and full health (the breach's checkpoint
committed); the crown-first giant fights the garrison from his first blow on the gate, which keeps the breach's
checkpoint waiting until the battle drops it. At stage 5 the Wall killed the novice 27-43 s after each entry (the
garrison's pikes, roused by the breach, cost it 428 health before the first).

### The Wall's ballistae as plan §5.13 has them (commits `812e626`, `82eab0b`)

Plan §5.13: "The Wall ... two wall ballistae fire", "The Charge ... all four ballistae fire". All four shot from the
Wall's first blow: the Wall's encounter crews the bailey's two inner ballistae, and the gate garrison's wall crews -
which the battle keeps at its own engines when it stands the garrison out (the M8 gate's F9) - served the bastions'
pair, 16 m up behind a giant at the bailey's gate end, which a stage-4 giant can neither reach nor see from there (the
bot's ranged tries at them were given up twice in every run). The bastions' pair now holds its fire until the Charge
(`BattleBoss.engine_phase`: the Charge's record names the pair in its `engines` list, with no crew of its own); the
garrison's crews stay at their places and the pair joins as the Charge begins. The bar is unchanged (the four engines
count in it as before): `test_iron_regiment_world` reads 0.622 / 0.452 (desktop) and 0.670 / 0.465 (web) after the
Wall and the riders, with the inner pair alone in the fight in the Wall and all four from the Charge (2 failures on the
old code). A first try - the Charge bringing two crews of its own and the garrison's leaving - lost both new crews off
the bastions' tops within 3 s (a crew more than 3 m from its place paths, and from a top with no navmesh the path's
first point is on the ground; `exp/e3_charge_crews`); the hold keeps the garrison's crews, which follow their engine's
turn a step at a time as they always did.

| Run (`w.order_crown:novice:2`, unassisted, until the crown's oath) | `aldmere_fix1_ir4` (all four from the first blow) | `aldmere_e5_ir4` (two in the Wall) |
| --- | --- | --- |
| Result | 6 deaths, `bot_failed` at 1,183 s | 6 deaths, `bot_failed` at 1,323 s |
| Attempts engaged; their lows | 5; 0.94, 0.95, 0.79, 0.91 | 5; 0.97, 0.88, 0.95, 0.79 |
| Into the bailey with (of 1,130-1,160) | 234, -, 147, 203, 281, 70 | 234, 401, 205, 287, -, 284 |
| Time in the battle's stage (from the gate's fall: 146 -> 252 s of it before the battle engaged) | 243 s | 361 s |
| Time engaged in the bailey (five entries, one seed) | 88 s | 102 s |
| Deaths in the bailey (killer) | 5 (the west bastion's ballista 2, the north-west 2, a pike) | 5 (the inner pair: the north-east 3, the north-west 2) |
| Deaths at the gate | 1 (a wall archer) | 1 (a wall archer) |
| Damage taken in the engaged battle | 1,469 (ballistae 1,035, soldiers 434) | 1,853 (ballistae 970, soldiers 883) |

(`aldmere_e5_ir4` and the other `e5` runs ran commit `812e626`; `82eab0b` changes only what the hold does to the
engine's `crewed` - its crew stays counted, so no crowd "abandon" cue as the battle engages - and lets the held pair
haul its reload, so it is loaded when the Charge frees it.)

Assisted, the crown-first order completes on this code as well: `aldmere_e5_crown_assist` (seed 1, P38's spec)
completed the order at 1,996 s simulated (42.7 minutes of human estimate) with no death; the battle was won at the first
attempt - the Charge at 613 s, the Last Stand at 689 s, Corvane spared at 789 s (the crown oath's stage 641 s) - and
took 815 damage in it (the ballistae 380, the riders 342, soldiers 93; `fix1`: 1,306, the ballistae 821); 2 stuck
moments at the gate, none at the camp, no teleport.

At stage 5 (`aldmere_e5_ir5`, `w.peaceful:novice:1` with the march's help, then the breach; the same command as
`fix1_ir5`) the battle reached the Charge for the first time in this lane's unassisted runs, but the novice still lost:

| `aldmere_e5_ir5` (stage 5, 1,355-1,385 health) | Result |
| --- | --- |
| The run | `bot_failed` at 1,612 s simulated (six deaths at the fort; one more on the road at 228 s, a raider) |
| Attempts 1-2 (from 885 s) | into the bailey with 914 and 1,045 health; **the Charge** each time (the bar at 0.641 and 0.628); died to the riders 50 and 71 s in (`fix1_ir5`: every attempt died in the Wall 27-43 s after entering) |
| Attempts 3-4 (from 1,153 s) | died outside the broken gate (the garrison's pikes), 130 s each, never reaching the gate |
| Attempts 5-6 (from 1,420 s) | into the bailey with 759 and 739; died in the Wall 41 and 39 s in (a pike, the north-west ballista; bar 0.745, 0.816) |
| The battle's damage | the ballistae 2,541 (60 %), soldiers 1,302, the riders 420 |

Attempts 3-4 are the stage-5 form of the gate after a death: the breach's checkpoint committed (the garrison stood
down for Brannock's banner while the gate stood), so the reload comes back at the fort gate's waystone (650, -59) with
the gate broken - but the breach roused the garrison (its stand-down needs the gate standing), and it stands 25-30 m
from the waystone: the giant fought its pikes and archers in the gateway's mouth from 3 s after each reload (the run's
13 stuck moments at the fort: 10 in the gateway's mouth, 3 in the gate, each freed by a sidestep or a replan, no
teleport) and twice never reached the gate. Attempts 2, 5 and 6 got
through it in 50-56 s with 200-600 health spent.

So the composition follows the plan - at stage 4 the engaged battle is not measurably longer: 88 -> 102 s over five
entries on one seed, with the giant entering with more health (187 -> 282 on average) and taking damage no slower (16.7
-> 18.2 per s) (M9 gate (final), the early audit's A6) - and the giant reaches the Charge (stage 5), but the novice still
loses: at stage 4 it enters with at most about a third of its health (205-401 of 1,145-1,160 in aldmere_e5_ir4) and the bar
never goes below 0.79; at stage 5 the riders end the attempts that reach the Charge. The lever is not the battle's
numbers: it is the gate after each death (above) - the breach's checkpoint and the roused garrison at the waystone, the
garrison's arrows and bolts on a giant breaking the gate, or the bot's answer to them - which this lane leaves to P40
with the measurements (FOLLOWUPS, the M8 release check's Iron Regiment row). No number of the battle was tuned.

**Telling the player** (commit `40afc4e`): the ballistae take most of the giant's health in the battle, and the
quest's word for them ("smash the wall ballistae", `quest.iron_regiment`'s waiting text) was only in the journal's
Waiting section. As the battle engages the HUD now says which of its standing engines shoot and how many more join
later - "Smash the ballistae: two shoot now, two more at the Charge." - and as the Charge frees the bastions' pair,
"Two more ballistae open fire." (BattleBoss.engines_line, phase_engines_line: built from the engines' phases, so the
line follows the composition, and a wrecked engine is not counted). The engagement's line is one line long, so it
and the portcullis's two fit the HUD's three-line message box together (a longer first wording pushed the
portcullis's line out). The two in the Wall stand on the bailey's floor at its far corners, where a stage-4 giant
reaches them. `test_iron_regiment_world` asserts both lines on desktop and the web and the box holding the two
engagement lines together (102 -> 109 checks; 4 failures on the code before the lines). The bot does not read the
HUD, so its runs are unchanged by the lines.

### What the changes touch, measured again

The war camp's wall moved, which can touch the crown's sabotage order (the camp's fight, and a giant walking through
the camp at peace); the battle's changes touch only the battle. The sabotage order, `w.mixed:novice:N` until the crown's
oath, three seeds on the lane's code (`aldmere_e5_mixed`: seed 1 on `812e626`; `aldmere_e6_mixed`: seeds 2 and 3 on
`40afc4e`), against the confirmation's runs of the same seeds (`confirm_world`, which went on to the campaign's end; the
stages compared are the same):

```
tools/run_bots.sh w.mixed:novice:1 --jobs=1 --timeout=3600 --tag=aldmere_e5_mixed "--extra=--perf --bot-trace=1 --bot-until=oath.crown.done"
tools/run_bots.sh w.mixed:novice:2 w.mixed:novice:3 --jobs=2 --timeout=3600 --tag=aldmere_e6_mixed "--extra=--perf --bot-trace=1 --bot-until=oath.crown.done"
```

| Seed | The camp's stage (time, damage, deaths) | The ridge's stage | The crown's oath met | Held at the camp's wall |
| --- | --- | --- | --- | --- |
| 1, the confirmation | 112 s, 751, 0 | 173 s, 456, 0 | 714 s | - |
| 1, now | 207 s, 1,852, 0 | 262 s, 2,351, 1 (a camp rider) | 897 s | 6 s at (504, 166) |
| 2, the confirmation | 122 s, 716, 0 | 169 s, 180, 0 | 757 s | - |
| 2, now | 102 s, 694, 0 | 171 s, 840, 0 | 766 s | 5 s at (504, 166) |
| 3, the confirmation | 124 s, 1,038, 0 | 169 s, 792, 0 | 852 s | about 60 s at (519, 166), the old post on the road |
| 3, now | 47 s, 120, 0 | 104 s, 120, 0 | 726 s | - |

Seed 1's camp stage ran long: the camp's riders, two wandering riders and a patrol in the fight, and a walk to the
shrine to rest in the middle of it (the riders' charges 2,184 of the run's damage); seeds 2 and 3 met the oath about as
fast as the confirmation's or faster. So on these three seeds the camp's sabotage is not harder for the wall's new
post. What the new post does: a giant walking at peace from the road's north toward the Aldmere road's waystone and the
shrine - the bot's line to them, diagonally through the camp - meets the wall's east end at (504, 166) and is held there
5-6 s until it steps aside (seeds 1 and 2; seed 3 kept to the road), where the old post held a giant on the road itself
(the confirmation's seed 3: about 60 s). A post a few metres further west, outside the tents' ring, would clear that
line too; not made here (FOLLOWUPS, the war camp's row).

## M9 gate (lane ironreg): the Iron Regiment's phases, the breach after a death and the war camp's wall (tags `ironreg_*`)

Three items at the M9 gate, on lane aldmere's head (`5c57636`): the review's major finding - the battle's phases moved
with its ballistae's health - and the two levers lane aldmere left for the unassisted novice at Fort Aldmere (the
breach after a death at stage 4; the roused garrison at the waystone a death gives back at stage 5), then the war
camp's wall a few metres further west (lane aldmere's "Left:"). No unit's or ability's number was tuned and nothing
was rebuilt (no layout or builder data changed). The runs here: one or two Godot processes at a time beside the other
M9 gate lanes' on the 4-CPU container (load average 4-10), `--perf --bot-trace=1` on each; the lane's evidence is in
`m9_gate/ironreg/` (`exp/<name>/` holds the code each batch ran: `base` is `5c57636`, lane aldmere's head; `after` is
`10c5058`, this lane's code - the lane's later commits are a comment, docs and a `.uid` file). Fix-up 1 (the lane's
verifier; "Fix-up 1" below) took back one part of commit `23d4d3c` - the start of an oath's road as a completion
request - and measured again the runs it could touch (`fix1_*`, on `bb8fab5`; its evidence in `m9_gate/ironreg/fixup-1/`).

```
# lane aldmere's head (base), then this lane's code (after): the same command on each copy
tools/run_bots.sh w.order_crown:novice:2 --jobs=1 --timeout=3600 --tag=ironreg_<base|after>_ir4 "--extra=--perf --bot-trace=1 --bot-until=oath.crown.done"
tools/run_bots.sh w.peaceful:novice:1 --jobs=1 --timeout=3600 --tag=ironreg_<base|after>_ir5 \
  "--extra=--perf --bot-trace=1 --bot-oaths=march:help,crown:breach --bot-until=oath.crown.done"
# this lane's code
tools/run_bots.sh w.order_crown:novice:1:assist --jobs=1 --timeout=3600 --tag=ironreg_after_crown_assist "--extra=--perf --bot-trace=1"
tools/run_bots.sh w.order_crown:novice:2:assist --jobs=1 --timeout=3600 --tag=ironreg_after_crown_assist_s2 "--extra=--perf --bot-trace=1 --bot-until=oath.crown.done"
tools/run_bots.sh w.order_crown:expert:1 --jobs=1 --timeout=3600 --tag=ironreg_after_crown_expert "--extra=--perf --bot-trace=1 --bot-until=oath.crown.done"
tools/run_bots.sh w.mixed:novice:<1|2|3> --jobs=1 --timeout=3600 --tag=ironreg_after_mixed_s<1|2|3> "--extra=--perf --bot-trace=1 --bot-until=oath.crown.done"
```

### The phases with the ballistae broken (commit `baaf6a8`; the review's major finding)

The battle's bar (`BattleBoss.aggregate`) counts the fort's four ballistae - 3,600 of the desktop's 14,080 and of the
web's 11,740 - and its phases began by the bar's fraction: the Charge at 0.7, the Last Stand at 0.5 (the layout's
thresholds since the M9 confirmation, set above what the Wall and the riders leave with every engine standing). A giant
who broke ballistae moved the phases with them - the plan's way to fight the battle (smash the ballistae) began phases
the units had not reached:

| Case (the real bailey, `test_iron_regiment_world`) | The old rule | Now |
| --- | --- | --- |
| desktop, the gate bastions' pair broken before the battle | the Wall's fall left the bar at 0.494: **the Charge and the Last Stand together** | the Charge alone (the Last Stand once the riders fall, the bar at 0.324) |
| web, all four broken before | the bar 0.693 as the battle engaged: **the Charge with the Wall standing**; after the Wall 0.363: the Last Stand with the Charge | the Wall alone, then the Charge (0.363), then the Last Stand (0.158) |
| desktop, the north-west ballista broken mid-Wall | the bar down 900 at once: **the Charge with 7 of the Wall's units standing** (0.688) | the Charge once the Wall's units fall (0.558) |
| every ballista standing (desktop / web) | the Charge at 0.622 / 0.670, the Last Stand at 0.452 / 0.465 | the same |

The phases now go by `BattleBoss.phase_fraction`: the units' current health with the engines counted whole (each at
its full health, standing or wrecked), over the same total. With every engine whole it is the bar's fraction, so the
measured sequence with all four standing is unchanged, and an engine's wear or wreck never moves a phase. The bar
shown is unchanged (it counts the engines' current health, a wrecked one nothing), as are the thresholds (a layout
number) and P34's phase-spent rule; so with ballistae broken the bar runs ahead of its notches at 0.7 and 0.5 (0.494
after the Wall with the gate pair broken, under the Last Stand's notch, while the pips show the Charge). The gate's
`test_iron_regiment_world.test_the_phases_follow_the_units_whatever_becomes_of_the_ballistae` asserts each case at
stages 4, 5 and 6, one phase at a time and in order: 12 failures of 226 checks on the old rule (the four marked above at
each stage), 0 now; the suite's first test (the sequence with every ballista standing) is unchanged and passes. The
review's own probe (`test_zz_m9g_ir_ballistae_first`, in the review's evidence: 2 failures of 12 on the reviewed code)
passes on this lane's code, 0 of 12 - the web with the gate pair broken too (0.516 after the Wall: the Charge alone).

### The breach after a death, and the garrison at the waystone (commit `23d4d3c`)

**Stage 4: a death undid the breach.** The gate's fall starts `quest.iron_regiment` (the crown's breach), and the
start of a world quest asked for an ordinary checkpoint. An ordinary request waits while an enemy within 40 m is aware
of the giant - the whole garrison was, from his first blow on the gate - then on the battle he walked into (none is
committed while a boss fight is engaged), and a death drops a waiting request (the M8 release's rule). So every death
reloaded the fort gate's waystone with the gate whole (lane aldmere's runs: six breaks of 65-77 s each). Three ways
were weighed:

- the gate staying broken through a death reload - rejected: a reload restores one consistent checkpoint (the XP and
  loot of the garrison's fallen, Aldmere's standing, which the breach offends, and the quest the gate's fall starts),
  and a structure kept outside it would split them;
- a respawn nearer the bailey - none to give: the next waystones are the Aldmere road's (470, 60), 215 m off, and
  the shrine (420, -40), 230 m, both through the war camp;
- **the breach's own checkpoint no longer waiting on the garrison** - made, by the garrison's stand-down after the
  breach (the stage-5 paragraph below): once the gate has fallen no one of the garrison is aware of the giant, and the
  breach's ordinary request is committed at once (in the gate test 9 ticks after the gate fell: the director weighs the
  stand-downs every half second), before he can reach the bailey and its battle. The respawn stays where it is. The
  lane first made it a rule of its own too - the start of an oath's road, `quest.iron_regiment` and
  `quest.war_engines` (`GameSession.settles_an_oath`), a completion request taken at once whoever is aware about - and
  fix-up 1 took that back (below): it committed the war camp's first wreck mid-fight, and a death came back to the
  roused camp's fire; for the breach it added nothing the stand-down does not give.

A death in the bailey now reloads the breach: the gate broken, the giant at the fort gate's waystone with at least the
death floor's 60 % of his health. A quit and Continue after the breach does the same (the save is the checkpoint).

**Stage 5: the roused garrison at the waystone.** With Brannock's banner the breach's checkpoint was already committed
(the garrison stood down for the banner while the gate stood, so no one was aware of him), but the breach roused the
garrison for good - its stand-down needed the gate standing - and the reload put the giant 25-35 m from its pikes and
archers: lane aldmere's `aldmere_e5_ir5` fought them there 130 s twice and died without reaching the gate. The gate
garrison's `stand_down_when` has a second branch now: the gate destroyed, the giant not yet in the bailey
(`world.area.fort_bailey`, entered this visit - a load or a death reload starts a new one) and the battle not settled
(`boss.corvane.outcome`). Once the gate falls the garrison falls back to its posts and stands down (P29: neutral, at
its post, never aware; its engines with it) until the giant enters the bailey - where the battle engages and stands
it out, its two wall crews serving the bastions' ballistae for the battle (held until the Charge, as lane aldmere made
it) - or strikes one of its members (the encounter's provoked flag ends a stand-down for good). The garrison still
fights a giant breaking the gate, and the breach still offends Aldmere. On a death in the bailey the reload comes back
to a standing-down garrison and the giant walks in to a fresh attempt.

`tests/gate/test_fort_breach_reload.gd` (new; 2 tests and 60 checks as the lane first made it, 11 s in the full check; 3
tests and 91 checks since fix-up 1) breaks the gate at stage 4 with the garrison aware (the crown first) and at stage 5
with Brannock's banner, and asserts: the breach checkpointed within 2 s - since fix-up 1, with the garrison standing
down and none of it aware as it is taken; the garrison standing down at its posts, none aware; after a death, the gate
still broken and the garrison standing down at the waystone; the walk from the waystone into the bailey untouched by
it; the battle engaging again for a full attempt; the garrison's wall crews serving their ballistae for Aldmere, and
from the Charge the bastions' pair shooting. On lane aldmere's code 16 failures of the first 60: at stage 4 the breach
was never checkpointed (blocked by the 17 aware), so after the death the gate stood whole and the walk ended at z -92
against it; at stage 5 the 17 were aware of the giant at the waystone and a wall archer hit him on the way in. One test
was changed on purpose, as the behaviour it encodes changed:
`test_aldmere_stonehold_content.test_fort_aldmere_has_its_real_gate_and_garrison` asserted that the garrison does not
stand down once the gate is breached (now: it does while the giant has not entered the bailey, and not once he has or
the battle is settled). The lane had changed `test_iron_regiment_reload` too, for the completion request; fix-up 1
gave it back as lane aldmere left it, and it passes (87 checks): a request deferred by an aware enemy before the battle
is held by that enemy through the gate's fall, then by the battle, and is still uncommitted after the Wall's fall.

### The crown-first order unassisted, before and after

The same two commands on lane aldmere's head (`base`; lane aldmere's own `e5` runs ran `812e626`, before the hold's
last change and the HUD lines, and came out alike) and on this lane's code (`after`). Per attempt, from the trace
(`m9_gate/ironreg/gate_fights.py`: the seconds locked on the gate garrison and the health lost between the fort and
the bailey):

| Stage 4 (`w.order_crown:novice:2`, until the crown's oath) | `ironreg_base_ir4` | `ironreg_after_ir4` |
| --- | --- | --- |
| Result | **lost**: 6 deaths, `bot_failed` at 1,273 s | **lost**: 6 deaths, `bot_failed` at 921 s |
| After each death (attempts 2-6) | the gate whole again: 30-54 s locked on the garrison and the gate's smash (65-69 s), 375-513 health lost on the way, 103-141 s from the reload to the bailey | the gate broken and the garrison at its posts: 12-17 s from the reload to the bailey, none of it locked on the garrison (0-55 health lost, a bolt as the battle engages) |
| Into the bailey with (of 1,160) | 234, 273, 303, 165, 245, 221 | 162 (the first breach), 641, 641, 641, 696, 696 |
| The battle's lows (the first five attempts) | 0.96, 0.92, 0.83, 0.82, 0.92 - **no Charge** | 0.98, 0.69, 0.65, 1.0, 1.0 - **the Charge twice** (584 s, 663 s) |
| Deaths (killer) | the inner pair's ballistae 3 (north-east, north-west twice), the Wall's pikes 2, a shield 1 - all in the bailey | the inner pair's ballistae 4 (north-east twice, north-west twice), a shield 1, a rider 1 - all in the bailey |
| The run's damage taken: arrows / bolts / the pikes' brace / the shields' brace | 3,818 / 1,602 / 1,479 / 695 | 881 / 2,873 / 1,359 / 753 |
| Damage taken in the engaged battle | 2,060 (the ballistae 1,302, soldiers 758) | 4,504 (the ballistae 2,873 - 64 %, soldiers 1,521, the riders 110) |

At stage 4 the gate after a death is gone - the wall archers' arrows, the run's largest share before (3,818), are now the
first breach's alone (881) - and every attempt after the first enters the bailey with 641-696 health where it had
165-303; two of them reach the Charge (none did before, nor in lane aldmere's or the confirmation's stage-4 runs). The novice
still loses the battle: four of its six deaths are the inner pair's bolts, and in attempts 4 and 5 it stood in the
gateway's inner mouth (z -103 to -111) against the Wall's pikes, which had advanced to it, mostly without a lock (its
battle target the far ballistae, past the braced pikes; 7 stuck moments there, each freed by a sidestep or a replan)
and killed nothing before the north-west ballista killed it (the bar at 1.0 both times). That is the bot's battle play,
the other M9 gate lane's (`scripts/debug/world_bot.gd`), and the battle's own numbers (the inner ballistae, 64 % of the
damage taken in it); this lane changed neither.

| Stage 5 (`w.peaceful:novice:1`, the march's help then the breach) | `ironreg_base_ir5` | `ironreg_after_ir5` |
| --- | --- | --- |
| Result | **lost**: `bot_failed` at 1,681 s, 7 deaths (6 at the fort; one on the road, a raider) | **won**: the crown's oath met by the breach at 1,355 s - Corvane yielded and was spared at the third attempt; 3 deaths (2 at the fort; the same raider on the road) |
| Attempts | six: the Charge in three (0.66, 0.68, 0.67), died to a rider, the north-east ballista and the north-west twice in the bailey and a shield; the fourth died outside the broken gate to the garrison's pikes, never reaching the bailey | three, each into the bailey with full health (1,355: the breach's checkpoint was taken at full health): 1 - the Charge at 993 s, a rider's charge 26 s later; 2 - the Charge at 1,061 s, the west bastion's ballista; 3 - the Charge at 1,197 s, the Last Stand at 1,300 s, Corvane's yield at 1,355 s |
| The way from the fort to the bailey | every attempt fought the garrison, roused by the breach (the first too, once the gate fell): 25-94 s locked on it, 168-712 health lost on the way | none: 74 s the first time (the gate's smash, the garrison standing down for the banner, then at its posts), 7 s after each reload, no health lost |
| Damage taken in the engaged battle | 4,229 (the ballistae 2,555, soldiers 1,619, the riders 55) | 5,442 (the ballistae 3,290, the riders 1,159, soldiers 993) |

At stage 5 the novice wins the battle unassisted for the first time in any run (lane aldmere's `aldmere_e5_ir5`:
`bot_failed` at 1,612 s, the Charge twice). The riders ended one attempt of three and dealt 1,159 of the 5,442 the
giant took in the battle; they are not the only cause of the deaths (a bastion ballista ended another) and the
battle was won, so no rider number was touched. The levers if the stage-5 battle should be easier still: the riders' charge
(`ability.cavalry_charge`, 1,085 of the run's damage) and the bastions' pair from the Charge (the west one's bolt
ended attempt 2).

### The crown-first order assisted (P38's spec), and the expert

| Run (this lane's code) | Result | The battle |
| --- | --- | --- |
| `ironreg_after_crown_assist` (`w.order_crown:novice:1:assist`, the whole order) | **completed** the order (the crown's breach, the wood slain, the throne) at 1,816 s simulated, 39.6 minutes of human estimate, **no death** (lane aldmere's `aldmere_e5_crown_assist`: 1,996 s, 42.7 minutes, no death) | one attempt: the Charge at 577 s, the Last Stand at 707 s, Corvane spared at 754 s; 1,052 damage taken in it (the ballistae 558, the riders 333, soldiers 161); no engine broken |
| `ironreg_after_crown_assist_s2` (`w.order_crown:novice:2:assist`, until the crown's oath) | **done**: the crown's oath met at 1,069 s, **one death** (lane aldmere's `aldmere_fix1_crown_assist_s2`: 711 s, no death) | two attempts: the Charge at 540 s and the Last Stand at 675 s (the bar at 0.35), the giant at 64 health after the Charge, dead at 713 s to the west bastion's ballista; then from the reload (the breach kept: into the bailey 16 s after it, 668 health) the Charge at 825 s, the Last Stand at 965 s, Corvane spared at 1,069 s; 2,954 damage taken in it (the ballistae 1,504, the riders 1,129, soldiers 321) |
| `ironreg_after_crown_expert` (`w.order_crown:expert:1`, until the crown's oath) | **stopped**: the crown oath's stage out at 1,179 s (its 1,040 s), 4 deaths - three at the Raiders' Hollow beside the King's Road (its archers), the fourth to a gate pike before the breach | never reached: at the fort at 1,073 s with 416 health, it fought the garrison and began on the gate, died at 1,130 s, and the reload (from before the breach) gave the gate back whole; the stage ran out before it fell |
| `ironreg_after_crown_expert_s2` (`w.order_crown:expert:2`, until the crown's oath; seed 1 never reached the battle, so a second seed was run) | **lost**: 6 deaths at the fort, `bot_failed` at 947 s | the first death at the gate before the breach (a gate pike, after 89 s against the garrison; the reload gave the gate back whole) and the second in the bailey after breaking it (into it with 288 of 960 health); then four attempts from the reload with the gate broken - in the bailey 5 s after it with 696 health, the garrison at its posts - each ended by the inner pair's ballistae (the north-east three times, the north-west once) at lows of 0.73, 0.78 and 0.71: no Charge; the battle's damage 4,183, the ballistae's 3,472 (83 %) |

Seed 2's death follows from the phase rule doing what it is for: in its first attempt the giant broke the north-west
ballista during the Charge (637-657 s), which no longer takes 900 off the phases, so the Last Stand waited for the
riders - 135 s into the Charge (140 s in the second attempt) - and the riders wore the giant down to 64 health before
it. Lane aldmere's seed-2 run broke the north-east ballista in its Charge, and the old rule brought the Last Stand on
48 s into the Charge with riders still up (19 of its locks in the Last Stand were riders): the phases running together
that the review found. Both seeds complete; seed 1, P38's acceptance order, with no death.

### The war camp's wall off the diagonal (commit `0b6c233`)

Lane aldmere's post (pivot (500, 163)) left the wall's east end at (503, 164), on the giant's way at peace from the
road's south side to the Aldmere road's waystone (470, 60) and the shrine beyond it - diagonally through the camp's
south-west, the world bot's line to them (lane aldmere's runs: held 5-6 s there until it stepped aside). Each of the
wall's eleven posts moved 10 m west and 4 m south: pivot (490, 167), just outside the tents' ring (52 m about the
camp's centre (520, 120); the pivot 55.8 m), on open ground south of tent 6 (its banner 2.9 m off the tent's
footprint), inside the camp's 70 m leash with the wall's 10 m advance (69.1 m). Its nearest post stands 29.4 m from
the King's Road's line (18.9 before) and 11.5 m from the diagonal's (0.8 before). No rebuild (no builder reads an
encounter's spawns).

| `tests/gate/test_war_camp_road.gd` (a stage-4 and a stage-6 giant at peace, the wall in the world) | Lane aldmere's post (500, 163) | Now (490, 167) |
| --- | --- | --- |
| the King's Road through the camp, both ways | walked, never held | walked, never held |
| the diagonal from the road's south side (514, 192) to the Aldmere road's waystone, both ways (new) | every walk held 29-41 s at (502.5-504.6, 158.6-167.1), never arriving | walked, never held |
| the posts' distance off the diagonal's line (new; at least 8 m) | 0.8 m | 11.5 m |
| the suite | 34 checks, 9 failures | 34 checks, 0 failures (27 s in the full check) |

`test_placed_spawns` (every placed member's body clear of the world's solids): 273 members of 36 encounters, 0 bad.

**The camp's sabotage measured again** (`w.mixed:novice:N` until the crown's oath, the commands above; the stages
compared are the same as lane aldmere's table):

| Seed | The camp's stage (time, damage, deaths) | The ridge's stage | The crown's oath met | Held at the camp's wall |
| --- | --- | --- | --- | --- |
| 1, the confirmation | 112 s, 751, 0 | 173 s, 456, 0 | 714 s | - |
| 1, lane aldmere (`aldmere_e5_mixed`) | 207 s, 1,852, 0 | 262 s, 2,351, 1 | 897 s | 6 s at (504, 166) |
| 1, now (`ironreg_after_mixed_s1`) | 112 s, 751, 0 | 173 s, 456, 0 | 714 s | - |
| 2, the confirmation | 122 s, 716, 0 | 169 s, 180, 0 | 757 s | - |
| 2, lane aldmere (`aldmere_e6_mixed`) | 102 s, 694, 0 | 171 s, 840, 0 | 766 s | 5 s at (504, 166) |
| 2, now (`ironreg_after_mixed_s2`) | 122 s, 716, 0 | 169 s, 180, 0 | 757 s | - |
| 3, the confirmation | 124 s, 1,038, 0 | 169 s, 792, 0 | 852 s | about 60 s at (519, 166), the old post on the road |
| 3, lane aldmere (`aldmere_e6_mixed`) | 47 s, 120, 0 | 104 s, 120, 0 | 726 s | - |
| 3, now (`ironreg_after_mixed_s3`) | 47 s, 120, 0 | 104 s, 120, 0 | 726 s | - |

Seeds 1 and 2 now replay the confirmation's runs - the same stage times, damage taken and oath times: nothing in
them meets the wall any more (lane aldmere's post held both at its east end and their paths diverged from there) - and
seed 3, which kept to the road on lane aldmere's post too, replays lane aldmere's run. No run met the wall. So the
camp's sabotage is as the confirmation measured it, and not harder for either move of the wall. (These runs had the
sabotage's start as a completion request: it committed the first wreck mid-fight, which none of them paid for - none
died at the camp. "Changes nothing a run plays", as this paragraph first said, held only for them: a death in the camp's
fight came back to its fire; fix-up 1, below.)

### Fix-up 1: the start of the crown's roads is an ordinary request again (the lane's verifier)

The lane's verifier found two problems with commit `23d4d3c`'s checkpoint rule; both were reproduced on the lane's head
(`8ec41cb`; probes, logs and code copies in `m9_gate/ironreg/fixup-1/`).

- **The sabotage's first wreck was checkpointed mid-fight** (major). `GameSession.settles_an_oath` made the start of
  `quest.war_engines` a completion request as well as `quest.iron_regiment`'s, and the war camp's west catapult - whose
  wreck starts it and offends Aldmere - stands 18 m from the Aldmere road's waystone (470, 60). The verifier's probe
  (`test_zz_vir_camp`: a stage-4 New Game at that waystone, the catapult wrecked, then a death): on `8ec41cb` the
  checkpoint was committed in the wreck's tick (tick 93, `quest_started`) with `camp_crew_2` aware within 40 m; after the
  reload the giant stood at the waystone with the wreck kept and Aldmere at war, and the camp's two ballistae, its east
  catapult and two riders hit him 14 times - a giant standing still was dead within 40 s (976 damage). With the rule
  taken back (`bb8fab5`) the request waits on the aware crew and the death drops it: the reload has the camp at peace,
  nothing wrecked, and nothing hits him in 40 s.
- **No test failed without the rule** (minor). Reproduced: with the rule taken back, `test_fort_breach_reload` as the
  lane left it passed all 60 checks - once the gate falls the garrison stands down and no one is aware of the giant, so
  the breach's ordinary request commits within half a second (tick 180, 9 ticks after the gate fell). The rule was
  needed for nothing the stand-down does not give.

**The fix** (commit `bb8fab5`): the rule is taken back - `settles_an_oath` is gone and `_on_quest_started` asks for an
ordinary checkpoint again, as on lane aldmere's code (`game_session.gd` differs from it only in its notes). What keeps
the breach through a death is the garrison's stand-down: the breach's request is taken as the garrison stands down,
with nothing aware of the giant. A breach with another enemy aware within 40 m (a wandering Aldmere column or cavalry
squadron) waits for it as any ordinary request does, and a death before it is taken loses the breach, as before the
lane - the rule's one gain, and not worth a checkpoint taken mid-fight. `test_iron_regiment_reload`, which the lane had
changed for the rule, is lane aldmere's again and passes (87 checks): a request deferred by an aware enemy before the
battle is held by that enemy through the gate's fall, then by the battle.

**The tests** (`tests/gate/test_fort_breach_reload.gd`, 3 tests, 91 checks, about 20 s): the breach's checkpoint is
taken with the garrison standing down and none of it aware of the giant; at stage 4 a blow on a stood-down pikeman after
that checkpoint rouses the garrison (P29's provoked flag) but is not in it, and the death comes back to the garrison
standing down; and `test_the_war_camps_first_wreck_is_not_checkpointed_mid_fight` - the probe's case: the wreck starts
the sabotage and Aldmere's war, its request waits as an ordinary one while `camp_crew_2` is aware, a death reloads the
waystone with the catapult whole, the camp at peace and the sabotage not begun, and in 30 s there with the giant's own
health at stake no camp member or engine strikes him. On `8ec41cb`: 10 failures of 91 (the stage-4 breach committed at
tick 171 with 17 of the garrison aware; the camp's case 8 - the wreck committed, after the death the wreck and the war
kept and 12 hits in 30 s, the giant at 64 of 950). On `bb8fab5`: 0. With the garrison's stand-down taken out as well
(lane aldmere's `stand_down_when`): 18 failures of 89 (the breach never checkpointed at stage 4; at stage 5 the roused
garrison aware at the waystone and an archer's hit on the way in) - each half of the lane's fix fails the suite alone.

**The runs again** (`fix1_*` on `bb8fab5`; the commands as above, the tags `fix1_ir4`, `fix1_ir5`, `fix1_crown_assist`,
`fix1_crown_assist_s2`, `fix1_crown_expert_s2`, `fix1_mixed_s1`-`s3`): the change touches a run only where the gate
falls or a war engine is wrecked. The expert's seed 1 did neither (it died at the Raiders' Hollow and before the gate
fell), so it plays as `ironreg_after_crown_expert` did and was not run again.

| Run (`fix1_*`, `bb8fab5`) | The lane's (`ironreg_after_*`, `10c5058`) | Fix-up 1 |
| --- | --- | --- |
| `fix1_ir4` (`w.order_crown:novice:2`, until the crown's oath) | lost: 6 deaths (507, 588, 670, 744, 818, 921 s), the battle's lows 0.98 / 0.69 / 0.65 / 1.0 / 1.0, the Charge at 584 and 663 s; after each death into the bailey with the gate broken | **the same, to the tick** |
| `fix1_ir5` (`w.peaceful:novice:1`, the march's help, then the breach) | won at the third attempt: Corvane spared at 1,355 s, 3 deaths (a raider on the road, a rider, the west bastion's ballista) | **the same** |
| `fix1_crown_assist` (`w.order_crown:novice:1:assist`, the whole order) | completed at 1,816 s, no death | **the same** |
| `fix1_crown_assist_s2` (`w.order_crown:novice:2:assist`, until the crown's oath) | the crown's oath at 1,069 s, one death (the west bastion's ballista at 713 s; the reload kept the breach) | **the same** |
| `fix1_crown_expert_s2` (`w.order_crown:expert:2`, until the crown's oath) | lost: 6 deaths (478-947 s), lows 0.92 / 0.73 / 0.78 / 0.71 | **the same** |
| `fix1_mixed_s1`-`s3` (`w.mixed:novice:1-3`, until the crown's oath) | the crown's oath by sabotage at 714, 757 and 726 s; deaths 1, 0, 1, none at the camp | **the same** |

Every run ends with the same flags hash, XP and level and its deaths at the same ticks (`fixup-1/compare_*.txt`). The
breach's checkpoint is now taken a few ticks later, as the garrison stands down, and in every run the reloads after it
gave back the same state; no sabotage run died between its first wreck and the checkpoint after it. So the lane's
measurements above stand for this code.

**Left from it**: the sabotage's start is an ordinary request, and an ordinary request is committed as soon as no enemy
within 40 m is aware of the giant - after the first wreck, a giant who steps off the camp or chases a rider out of it has
the wreck and Aldmere's war checkpointed, and a death after that comes back to the Aldmere road's waystone under the
camp's fire. A probe (`fixup-1/probes/test_zz_fix1_camp_later.gd`: the wreck, the giant 80 m off at (400, 40), the request
committed at once, a death) found 12 hits in 30 s there and a standing giant at 64 of 950, on `bb8fab5` and on lane
aldmere's head `5c57636` alike: older than this lane, which only made it follow every death after the first wreck. Not
fixed here - Aldmere has no respawn guard (`respawn_guard_m`, `FactionState.respawn_refusal`) because one would refuse
the fort gate's waystone after the breach too; FOLLOWUPS has the row and the levers. No sabotage run died at the camp.

### Left

- **The battle at stage 4, unassisted** (the novice and the expert): with the gate after a death gone, what ends the
  attempts is the battle itself - the inner pair's ballistae (64 % of the damage the novice took in it, 83 % for the
  expert's seed 2) and the bot's play in the gateway's inner mouth (in some attempts it stands there against the Wall's
  advancing pikes without a lock, its target the far ballistae). Levers for P40: `ability.ballista_bolt` and
  `prop.siege_ballista` for the inner pair, the bot's battle target (`scripts/debug/world_bot.gd`, the other M9 gate
  lane's), the assist. No number was tuned here: the stage-5 novice now wins, and the stage-4 battle's numbers were not
  what this lane's items were about.
- **The riders at stage 5**: one attempt of three ended by a rider's charge (1,159 of the battle's 5,442); the battle is
  won, so no rider number was touched.
- **The bar's notches with ballistae broken**: the phases follow the units and the bar still counts the engines, so the
  bar can pass a notch before its phase begins (the pips show the phase). A player-facing detail for P40's polish if it
  reads wrongly in a playtest.
- **A death in the war camp's sabotage after its start was checkpointed** (fix-up 1, "Left from it" above): the Aldmere
  road's waystone under the roused camp's fire; older than this lane; FOLLOWUPS has the levers.

## M9 gate (lane "balance": the Matriarch's slay, lone humans, the music, the bot; tags `gate_world`, `gate2_world`, `gate3_world`, `gate4_world`, `gate5_world`, `gate5_valley`, `den_*`, `toll_probe*`; fix-up 1: `h_*`, `fx1_*`)

The M9 gate's fixes of the confirmation's misses this lane owns (FOLLOWUPS, "From the M9 confirmation (W23)"): the
Matriarch's slay for the novice, lone humans that do not flee, the music among lesser enemies, and five places where
the world bot measured wrong or never tried what a player would. Made on `wave-23` (`f851b0d`) in the worktree
`fix/m9-balance`; every number below is from runs of this lane's code (the evidence folder `m9_gate/balance/`: its
`snaps/` are the trees the runs played, `queue/done/` their commands). The world runs are `run_bots.sh <spec> --jobs=1
--timeout=3600 --tag=<tag> --extra=--perf` (two at a time on the 4 shared CPUs, the other fix lane's runs beside them);
the den runs `--mode=world --continue` from a den save (the waystone `world.cp.troll_den`, stage 5) with
`--bot-preset=conqueror --bot-until=oath.wood.done` (`scripts/den.sh`, `den2.sh`). Seeded runs replay exactly on the
same code, so a before and an after on one seed differ only by the changes listed here.

| Change | Where | Why | Test |
| --- | --- | --- | --- |
| Awe tiers: a soldier perceiving a target at least 6.0x its height loses 50 morale (the base 35 below it) | `tactics.awe_tiers` (enemy schema, `EnemyBrain.awe_loss_at`), `data/enemies/soldier.json` | §5.14: single humans flee a stage-4 giant on sight (6.1x a soldier); 35 of a lone soldier's 70 left it above its flee threshold of 25, so it did not flee - P30's outmatched rule routed it at once and for good, unseen by the measure (M9 gate (final), F6: the tier adds about 20 s of visible flight before the same rout; lone-soldier non-flee time 286 -> 276 s); a flat loss of 46 or more would also make the Valley's stage-3 soldiers (4.4x) flee | `test_m9_gate_balance` (stage 3: 35, stands; stage 4: 50, flees; a pikeman has no tier) |
| The music's combat radius capped at 40 m for a giant of 10 m or more | `intensity.combat_cap_m` / `combat_cap_min_height_m` (`data/audio/mix_default.json`, `AudioMath.intensity_target`) | the combat radius scales with the giant (35 m x 3.0 = 105 m at stage 4): formations and crews 40-120 m off - beyond the 40 m the bot's measure calls engaged - held the music in combat among lesser enemies | `test_m9_gate_balance` (a formation 50 m off: danger; 30 m: combat; a boss: combat; the Valley's stages keep the scaled radius) |
| The Matriarch's phase 2: regeneration 15 -> 13 hp/s, the roar's call 2 -> 1 whelp, the frenzy 55 + 65 -> 35 + 40 with its punish window 1.3 -> 3.0 s | `data/enemies/troll_matriarch.json`, `data/abilities/matriarch_frenzy_1.json`, `matriarch_frenzy_2.json` | no conqueror novice slew her (six deaths on each of three seeds) | gate `test_matriarch_phase_two` (her phase 2 regenerates faster, calls a whelp, the frenzy her heaviest blow; counting the whelp swiping throughout, 1.7x her first phase's damage per second, at most 2.2x - 3.0x on the confirmation's numbers fails it; her own phase-2 sequence alone brings 0.74x her phase 1's (18.3 against 24.6 per s; 1.18x on the confirmation's numbers), and since M9 gate (final) the test guards it at 0.7x or more) |
| The bot seeks an engine that shot at it in the last 20 s from 90 m (45 m otherwise) | `world_bot.gd` (`SIEGE_SHOT_SEEK_M`, `_shot_at_by`) | the walk to the Moot passes the Moot battery 49.5-51.2 m off since lane P39f's rebuild | `test_m9_gate_balance` |
| The bot walks past a formation that holds its ground off its way (formed or advancing, its encounter's ground not where the objective leads, its nearest member over 12 m off) | `world_bot.gd` (`_passing_by`, `_objective_place`) | the road to Brannock passes the Raiders' Hollow's shield wall at about 23 m and the bot left the road for it | `test_m9_gate_balance` |
| Rampart Grip reads as ready only with a body or an engine in reach; a slotted ability the run has not used yet is tried at the first free tick it fits | `bot_combat.gd` (`slot_reason`, `_first_use_slot`) | Rampart Grip "ready" with nothing to seize (unused in 12 runs of 18), Formation Sweep 11, Titan Stomp 9: their windows came while the novice was mid-blow | `test_m9_gate_balance` |
| A living enemy below the world (y < -30) is set back at its home | `EnemyActor.recover_from_void` | found by this lane's runs: a thrown shieldman fell through the ground and its encounter never cleared (below) | `test_m9_gate_balance` |
| From stage 4 the expert keeps its dodge reserve only while a dodge is planned or a boss or a medium or large body stands within 12 m | `BotCombat.reserve_needed` (`bot_combat.gd`) | the peaceful experts died at the toll fort: the reserve kept the expert from every blow before the pikes and the tower's archers (below) | `test_m9_gate_balance` |
| The bot's lock invariant waits out the tick a locked formation's last member routs in | `BotDiagnosis.lock_failure` | a rout is no death: the giant drops the group lock in its own next step, and the toll fort's pikes routing under it ended a peaceful novice's run at 410 s (FOLLOWUPS' row from lane P39's runs) | `test_m9_gate_balance` |
| The world bot walks past a placed member whose AI is off | `WorldBot._is_ignored` | the clans' giants watching the Moot (AI off, never striking) stood hostile: the giant's own blows at Harrok near the ring's wall struck a watcher 6 m outside it (a stage-6 giant reaches 13.6 m, and two blows within 30 s turn Skarn) - Harrok's death only sets `world.moot.empty`; a conqueror expert struck one for the throne stage's 306 s and stopped one step from the throne (M9 gate (final), F2: the watchers are spectators now; it walks past a member walking home on its leash too: below, "The reduced matrix") | `test_m9_gate_balance` |
| Fix-up 1: the Strike on a yielded Harrok lands before he rises and leaves him 10 % of his health | `yield_at.strike_health_frac` (enemy schema, `EnemyActor._p34_strike_wound`), `data/enemies/harrok.json` | the verification's major: with the Matriarch slain the conqueror novices stopped at Harrok's slay, six deaths each - every fight to the death after the duel lost (below, "Harrok's slay") | `test_m9_gate_balance` (the blow from his floor and from an honour yield, Spare lands nothing) |

### The Matriarch's phase 2 (the novice's slay)

**Before** (`confirm_world`, the conqueror novice, seeds 1-3): six attempts and six deaths on each seed, no slay; her
lowest per attempt 36/9/23/21/33/14 %, 36/14/28/24/26/26 % and 32/12/20/32/17/17 %; every attempt reached her phase 2;
the 18 den deaths: the whelps 7 (the roar's two and the den's), her frenzy 7, stomp 3, sweep 1. The novice arrived
at level 10-11.

**The den harness.** Each variant was played from the confirmation's three den saves (`--continue`, `den.sh`; the
novice, its seed): her phase-1 numbers untouched throughout (regeneration 12 hp/s, the sweep, stomp and whelp throw).
The lowest health per attempt, then the outcome:

| Phase-2 numbers (regeneration, the roar's whelps, the frenzy, its punish window) | Seed 1 | Seed 2 | Seed 3 |
| --- | --- | --- | --- |
| wave-23: 15 hp/s, 2, 55 + 65, 1.3 s | not slain, 6 deaths: 33, 19, 6, 20, 27, 34 | not slain, 6 deaths: 29, 31, 26, 17, 28, 27 | not slain, 6 deaths: 30, 19, 15, 34, 16, 13 |
| A: 8 hp/s, 1, 55 + 65, 1.3 s | not slain, 6 deaths: 28, 4, 26, 23, 26, 0 | not slain, 6 deaths: 26, 28, 13, 14, 19, 21 | - |
| C: 8 hp/s, 1, 40 + 45, 1.3 s | slain on the 2nd (1 death): 28, 0 | slain on the 4th (3 deaths): 19, 7, 5, 0 | not slain, 6 deaths: 15, 19, 22, 7, 20, 19 |
| D: 6 hp/s, 1, 45 + 50, 1.8 s | slain on the 3rd (2 deaths): 23, 18, 0 | slain on the 2nd (1 death): 19, 0 | slain on the 3rd (2 deaths): 18, 20, 0 |
| E: 12 hp/s, 1, 40 + 45, 1.8 s | not slain, 6 deaths: 28, 23, 8, 19, 10, 27 | slain on the 2nd (1 death): 24, 0 | - |
| F: 12 hp/s, 1, 45 + 50, 1.8 s | slain on the 3rd (2 deaths): 28, 23, 0 | slain on the 2nd (1 death): 24, 0 | slain on the 3rd (2 deaths): 22, 23, 0 |
| G: 13 hp/s, 1, 45 + 50, 1.8 s | slain on the 3rd (2 deaths): 29, 23, 0 | slain on the 2nd (1 death): 25, 0 | slain on the 3rd (2 deaths): 23, 24, 0 |

The roar's second whelp and the frenzy's 120 (55 + 65) with a 1.3 s window were what the novice could not live
through; her regeneration hardly mattered (D, F and G play the same fights, a few points apart). G kept her phase 2
regenerating faster than her first (13 > 12 hp/s: P34's `test_matriarch` and plan §5.13) and was committed (`b29ddb4`);
the same numbers on the wave-23 bot (`den_matGold`: seed 1 slain on the 3rd attempt) showed the data alone did it.

**The gate's own runs on G** (`gate_world`, this lane's code then: the conqueror novice, seeds 1-3) did not slay her:
six deaths on every seed, her lowest per attempt 25/29/14/10/26/27 %, 28/8/18/6/0/32 % and 24/14/12/7/9/26 %. The
novice reached the den a level lower than in the confirmation (level 10, 3,107 XP: the Millford raid was not settled
on the way - below, "Lone humans"), and at that level G was not enough: replayed from the gate run's den save
(`den2.sh`, `den_matG2`: seed 1) it lost all six attempts too (30/23/14/36/16/12 %). From that save (level 10; the
saves of seeds 1 and 2 play the same fights for a given seed):

| Phase-2 numbers | Seed 1 | Seed 2 | Seed 3 |
| --- | --- | --- | --- |
| G: 13 hp/s, 1, 45 + 50, 1.8 s | not slain, 6 deaths: 30, 23, 14, 36, 16, 12 | - | - |
| H: 13 hp/s, 1, 40 + 45, 2.2 s | not slain, 6 deaths: 21, 0, 27, 4, 21, 3 | slain on the 2nd (1 death): 19, 0 | slain on the 3rd (2 deaths): 25, 9, 0 |
| **H3: 13 hp/s, 1, 35 + 40, 3.0 s** | slain on the 2nd (1 death): 17, 0 | slain on the 5th (4 deaths): 12, 1, 26, 12, 0 | slain on the 3rd (2 deaths): 17, 25, 0 |

H3 is committed (`6c3d9db`): the frenzy combo is 75 (still her heaviest blow: her stomp is 70) and its punish window
3.0 s - the frenzy's second sweep is followed by the longest recovery of her kit, the opening a novice is taught to
take. Her own phase-2 sequence now brings 0.74x her first phase's power per second (18.3 against 24.6), because the
frenzy's 35 + 40 are among her lightest blows and its 3.0 s recovery is the longest window of her kit (on the
confirmation's numbers it was 1.18x); the phase's 1.7x (3.0x on the confirmation's numbers) comes from the one whelp her
roar calls, which the gate suite models as swiping throughout (22.6 power per s, 55 % of the figure), and her phase 1's
figure leaves out the den's two whelps. Phase 2 is the harder phase by its faster regeneration (13 > 12 hp/s, 1 hp/s
more on 3,200), its whelp and its heaviest blow, not by her own rate. The gate suite `test_matriarch_phase_two` keeps
those relations (it fails on the confirmation's numbers: 3.0x over its 2.2x ceiling) and, since the M9 gate's final
round, guards her own phase-2 rate at 0.7x her phase 1's or more - the current state on purpose, so that any further
easing of her own blows fails visibly (whether her phase 2 should feel like the escalation once its whelp is down is a
playtest question: FOLLOWUPS).

**After** (`gate3_world`, this lane's code: the conqueror novice, seeds 1-3, each arriving at level 10 as in the
confirmation, 2,700-2,716 XP; the Millford raid defended on the way in all three): **slain in every run** - on the
4th attempt with 3 deaths (her lowest 19, 1, 13, 0 %), the 3rd with 2 (24, 14, 0 %) and the 2nd with 1 (36, 0 %).
Deaths per attempt sequence 3, 2 and 1 (plan §6.4: 1-3, met); the drive-out is untouched (her phase 1 and the
drive-out rule did not change). With the den behind it the conqueror novice now reaches the Moot and stops at
Harrok's slay instead: in all three runs he yields (twice, twice, four times), is struck on, and kills the novice six
times (his lowest per attempt 95/34/17/6/37/40 %, 42/46/9/7/33/35 % and 42/31/17/11/25/34 %; in `gate2_world` seed 2
slew him on the sixth attempt with five deaths). The confirmation never measured it (no conqueror novice got past
the den); his spare and talk duels (the novice's median 2.5 deaths, met) share his numbers, so his slay is a change of
its own with its own measurement: fix-up 1, below.

### Harrok's slay (fix-up 1: the verification's major)

**Before** (`gate3_world`, the conqueror novice, seeds 1-3; the verification replayed seed 1 on the lane's head to the
tick - 99,020 ticks, the flags' hash `0d22cd44614d`): six deaths to Harrok in each run, no slay. He yields (two, two
and four times), is struck, and the giant dies in the fight to the death every time; his lowest health per attempt
95/34/17/6/37/40 %, 42/46/9/7/33/35 % and 42/31/17/11/25/34 %.

**The harness** (`m9_gate/balance/fixup-1/scripts/harrok.sh`, as `den2.sh` is the den's): from each of those runs' last
save - the waystone `world.cp.moot_foot`, stage 6, levels 14-15 - `--continue` with the conqueror novice of its seed
until `boss.harrok.outcome` holds (or the champion's six deaths). On the lane's head it plays the wall again: six deaths
on each seed, no slay, eleven struck yields lost (`h_base`). A probe of his hits (`h_probe`, seeds 1-2) shows why:
the giant came out of the duel into the fight to the death with 38-575 of its 1,600-1,615 health (2-36 %) and 0-7
stamina, against him at 850-1,226 of his 3,400 (25-36 %: the floor, or Wildheart's challenge of two poise breaks), and
all six of those fights were lost with him at 6-30 % - to his frenzy (1,564 of the damage), the chop (710; a stage-6
giant stands in three or four of its six pulses, 142 each) and the stones (542). The fight to the death is his whole
phase 2 again, so the slay was the duel and then a second duel the novice met with a fifth of its health on average; Spare
after the same duel costs the novice a median of 2.5 deaths (the confirmation). His phase 2 is one record shared
with those duels: no change to its stones, frenzy or chop leaves them as measured.

**The change** (`e35781c`): the yield's dialogue has the giant "Strike him down" before "he will rise and fight to
the death", but the Strike did not land - he rose with all he knelt with. Now `yield_at.strike_health_frac` (with
`on_strike` "fight", below the yield's `health_frac`): the Strike's blow lands first - the giant's hit `yield.strike`
through the ordinary resolution, sized to leave him that share of his health - and he rises from it to fight to the
death with all his kit (the stones, the frenzy, the chop: nothing taken away). Spare and the talk ending never meet
it. Harrok 0.1. From the Moot's foot (seeds 1-3, deaths before the slay): before 6, 6 and 6 with no slay; 0.15 (`h_v15`)
4, 1 and 2; **0.1** (`h_v10`) 0, 1 and 2 - the post-strike fights won but two of seed 3's, where he rose at 340 and
the giant, out of the duel nearly spent, met his frenzy's third stroke 4 s later.

**After** (`fx1_world`, the final code `bd541da`, the full runs): the conqueror novices complete the campaign on all
three seeds - Harrok slain on the 4th, 3rd and 4th attempt with 3, 2 and 3 deaths (his lowest per attempt 95/34/2/0,
42/46/0 and 42/4/2/0 %; seven, five and five deaths in the whole run, 36.2, 32.2 and 36.8 minutes of human estimate).
Each run replays the gate's until its first Strike (the same deaths before it; seed 1's third attempt is lost 4.2 s
after the Strike as before, its fourth won). Deaths per Harrok's slay: median 3 (plan §6.4: 1-3, met; before 6).
M9 gate, the final measurement: on the merged code the gate releases (`7502770`) the conqueror novice of seed 1
loses the slay again - six deaths, its one Strike landed - so the slay is not settled for the release ("M9 gate: the
final measurement", below).

### Lone humans (awe tiers)

**Before**: lone humans fled 4 % of their engaged time at stages 4-6 (the confirmation's 21 runs; in this lane's ten
runs of the same seeds `before/subset` 4 %: archers 4 % of 3,354 s, mages 6 % of 747 s, soldiers 0 % of 286 s). A lone
soldier perceiving a stage-4 giant (10.97 m: 6.1x its 1.8 m) lost 35 of its 70 morale to awe - above its flee
threshold of 25 - and did not flee: P30's outmatched rule already routed an aware lone soldier facing a stage-4+
giant at once and for good, and a rout clears awareness, so the share never counted it. The 30-40 s of lone soldier
time with no fleeing in each conqueror and peaceful run were the Millford raiders busy with folk and houses within
40 m of the giant (no awe or outmatched rule acts against a villager or a house; the runs that missed the raid show 0)
(M9 gate (final), the final audit's F6).

**The change** (`ada7ebd`, `18b2708`): awe tiers (`tactics.awe_tiers`, the largest ratio met wins). The soldier's
tier at 6.0x costs 50, so a lone soldier now flees a stage-4 giant into some 19-20 s of visible flight before the same
rout (or a formation's slot when one takes it with a leader present); below it (a stage-3 giant is 4.4x a
soldier: the Valley) the base 35 holds, so the Valley's stages 1-3 are unchanged. A formation's members are other
records (pikeman, shieldman, bannerman: no tier), and a living banner halves awe, so a soldier already in a formation
loses 25 and holds. The first runs (`gate_world`) showed what the flight alone did at the Millford raid: its
raiders (P37's target provider: they hunt the hamlet's folk and houses, the giant only within 20 m) fled him and,
regrouped round their commander, went back to the raid; Millford was warned or turned hostile in all three conqueror
runs (in the confirmation it stayed at peace and the raid was defended in all three), and the raid never settled -
its 100 XP and kills were lost to the novice before the den. So a unit whose awe was a tier's now ends its flight in
a formation's slot if one takes it (P30's joining: outmatched soldiers join formations) and otherwise routs: it does
not walk back to a giant it is no match for, and a rout settles an encounter or an event as a death does.
Fix-up 1 (the verification: with that rule taken out `test_m9_gate_balance` still passed - its lone soldier had no
leader and routed through the old `ai.rout_after_s` rule, while the rule acts only with a leader, as at the raid): the
suite now gives a tier-awed soldier a commander that stays alive; once its morale is back above `regroup_morale` its
flight ends in a rout straight away when no formation takes it, and in a formation's free slot when one does (taking
the rule out fails both: the soldier turns back to APPROACH; routing every tier-awed soldier fails the second).

**After** (the reduced matrix, `after/subset`: the ten runs of `before/subset`'s seeds and presets on this lane's
code - below, "The reduced matrix"): lone humans fled or routed 25 % of their engaged time (before 4 %); the
soldiers 66 % of 803 s (before 0 % of 286 s), archers 4 % of 1,308 s and mages 16 % of 458 s (before 4 % and 6 %);
on the final code (fix-up 1, `after2/subset`) 27 %: soldiers 65 % of 751 s, archers 4 % of 1,301 s, mages 31 % of 393 s.
The lone soldiers' non-flee seconds are unchanged (286 -> 276 s over the ten runs): the share rose from 0 % to 66 %
because 527 s of flight before the rout was added to its denominator, not because fewer soldiers fight the giant
(M9 gate (final), F6). A lone soldier now flees a stage-4 giant for about 20 s and does not come back: in the conqueror
novices' runs 33-42 % of all lone humans' engaged time is flight (before 0-13 %). The Millford raid was defended in
every conqueror novice run and in two of the three conqueror expert runs (`w_conqueror_expert_1` met the raiders at
about 390 s, walked on to the Greywood shrine, and the raid ended abandoned after 600 s with its chunk unloaded); in the
confirmation all six conqueror runs defended it (`gate_world` before the rout rule: warned or hostile, never settled). The Valley's stage-3
soldiers keep the base 35 (the three Valley runs replay the confirmation's - below). Formations: 70 % of
their engaged time holding or bracing (before 78 %; target 50 %, met) - the pooled share fell because the expert no
longer stands idle before a pike wall (its dodge reserve, "The bot" below): the confirmation's experts spent
1,770 s engaged with formations, 90 % of it with the formation holding before an expert that seldom struck, and this
lane's experts 556 s, 76 % of it holding; the novices' share rose (53 % of 813 s before, 64 % of 536 s after). A formation's members
have no awe tier (`test_m9_gate_balance`), so the tiers do not touch them.

Archers and mages keep their own ranges and behaviours (plan §5.14: "ballistae and archers keep range and take
positions the camera can see"; the toll fort's and Fort Aldmere's tower and wall archers hold their posts by design,
M7 polish): no tier was given to them. The plan's measure pools every lone human, and archers are most of that time
(3,354 of 4,387 s in the ten runs before), so it can only pass if archers flee a stage-4 giant too - a design change,
not a fix; the melee share is the one this lever moves (the report's own breakdown).

### The music among lesser enemies

**Before**: 43 % of the stage 4-6 time among only lesser enemies was in combat (the confirmation; this lane's ten
runs 32 %). P28's intensity scales the combat radius with the giant (35 m x height/3.66 m: 105 m at stage 4, 182 m
at stage 6). The lesser-only measure counts the enemies engaged within 40 m; the music counted a formation's members
or a siege crew (special, so counted whatever their size) well beyond. Traced on `w.mixed:novice:1` (a probe of why
the music was in combat in each such sample, `probe_music/why.patch`): of 27.6 s in combat among lesser enemies,
formations 40-59 m off 9.3 s, siege crews 40-59 m off 8.9 s, formations 80-120 m off 4.4 s, and a hit taken 5.0 s
(P28's rule: a blow keeps the music in combat 5 s). In `w.peaceful:novice:1` (11.7 s): the music's hold after a
fight 6.0 s, hits 5.0 s, the Matriarch engaged 0.7 s.

**The change** (`4be451d`, data): `intensity.combat_cap_m` 40 and `combat_cap_min_height_m` 10 in
`data/audio/mix_default.json` - from a 10 m giant (stage 4) the combat radius is capped at 40 m, the measure's own
engaged radius. A formation holding 50 m off raises danger, one 30 m off, a boss or a rival giant combat (their own
rules unchanged); the Valley's stages keep the scaled radius. M9 gate (final; the final audit's F4/F12): an engine's
shot was never one of "the hits of what counts" - its projectile belongs to the engine's prop entity, which the cue
router left out with every other prop - so since the cap a barrage from beyond 40 m (the Moot battery, the war camp's
engines, the toll fort's ballista, a siege train) stayed at danger; now a landed stone or bolt from a hostile crewed
engine counts as its crew's hit and raises combat for 5 s (`CueRouter._on_hit_resolved`).

**After** (`after/subset`): 11 % of the stage 4-6 time among only lesser enemies in combat (before 32 %;
target under 25 %, met); the bosses' and rival giants' fights keep combat (the Moot's and the den's stage-6 and
stage-5 music is combat as before: `world_music`). On the final code (fix-up 1, `after2/subset`, the same ten specs:
below, "The reduced matrix") 15 % (85.6 of 574.5 s): met.

**What the cap does on its own** (fix-up 1: the verification found the 32 -> 11 % given here as the cap's result,
when those runs also differ in play). The music changes nothing in play, so a run replays to the tick with the cap
taken out of the mix (`fx1_capoff`: `combat_cap_m` and `combat_cap_min_height_m` removed). On the final code, the
same ticks and flags' hash both ways: `w.mixed:novice:1` (68,953 ticks, `675c22f77957`) 100 % of its 21.1 s among
only lesser enemies in combat without the cap, 68 % (14.4 s) with it; `w.peaceful:expert:1` (99,435 ticks,
`7dab6d7ba4ef`) 17.4 % (12.3 of 70.8 s) both ways (the verification's replays 17.5 and 17.9 %: the music's own clock
moves a few tenths between replays of a run). Pooled over the two: 36 % -> 29 %. So the cap is a part of the drop,
not the drop: over the ten runs the lesser-only combat fell from 162.4 s (the confirmation) to 85.6 s (the final
code), and most of that is the runs themselves changing - the mixed expert's fights among lesser enemies alone went
from 62.6 s, all of it combat (the Raiders' Hollow fought on the road, the war camp), to 15.0 s (14.2 in combat), the
peaceful expert's combat from 19.9 to 12.3 s, the mixed novice's from 27.6 to 21.1 s without the cap and 14.4 s with
it; the conqueror runs now go on past the den, and lone soldiers flee a stage-4 giant (a routed one is no longer
engaged). With the cap the mixed runs still spend most of their lesser-only time in combat (`w.mixed:novice:1` 68 %,
`w.mixed:expert:1` 95 %): the probe of why (`fx1_why`, `fx1_capoff_why`: `probe_music/why.patch` on the final code)
puts 18.0 of `w.mixed:novice:1`'s 21.1 s without the cap on crews 40-59 m off and formations 80-139 m off and 3.1 s on
hits; with the cap 3.1 s are the hits (P28's rule: a blow keeps combat 5 s) and the other 11.3 s pass with no hit for
5 s and nothing that counts within 40 m (the probe, written before the cap, still names the crews 40-59 m off and the
formations 80-99 m off for them): the director's hold after a fight (`combat_hold_s`, 6 s after the target last
reached combat).
The pooled target stays met.

### The bot (measurement fixes, plan §3.23)

- **Engines thrown at stage 6.** The walk from the Standing Stones to the Moot passes the Moot battery 49.5-51.2 m
  off on the rebuilt world, beyond the bot's siege reach (45 m), so a run that won Harrok's duel at once walked by
  under fire. The bot now remembers the engines that shot at it (`Events.siege_engine_fired`) and seeks one that
  did in the last 20 s from 90 m (`73dad1c`). Every run of the reduced matrix that reached stage 6 threw the battery's four engines (ten of ten), on the walk from the Standing Stones to the Moot: its stage took 48-119 s against the 30-44 s of the runs that walked past in the confirmation, and the experts' traces show the siege task at the battery's ballistae and catapults during it.
- **The road to Brannock and the Raiders' Hollow.** The bot fought any aware enemy in its engage radius, so it left
  the King's Road for the Hollow's shield wall 23 m off. It now walks past a formation that holds its ground (formed
  or advancing) off its way - its encounter's ground not where the objective leads, its nearest member over 12 m
  off - and fights it once it closes, braces, or is where the objective is (the march's help clears the Hollow; the
  toll gate stands in the toll fort's pikes) (`73dad1c`). The march's meeting (the road to Brannock) took 55-144 s in this lane's runs (85, 144 and 93 s for the conqueror novices, 88, 96 and 89 s for the conqueror experts, 54-55 s for the others) against a median of 226 s (94-874 s) in the confirmation, and no run whose oath does not ask for the Hollow died to its members (the confirmation: six deaths).
- **Abilities never used when ready.** Rampart Grip read as ready whenever its cooldown and stamina allowed, with
  nothing to seize (its "windows" counted, the rotation pressed it on nothing); it now needs a body or an engine in
  reach, as Crushing Grip does. A slotted ability the run has not used yet is tried at the first free tick it fits
  (an area blow only at a foe within reach; the heal and charges keep their rules), not only at the novice's
  once-a-second look (`73dad1c`). Never used when ready (`world_growth`, `after/subset`): Earthquake in 9 of the ten runs, Formation Sweep, Sweeping Blow and Titan Stomp in 3, Crushing Grip and Rampart Grip in 2, Titan Surge in 1 (ten runs reach stage 6 now, five before, and Earthquake is a stage-6 ability) (before: Rampart Grip in 5 of the ten runs, Formation Sweep 4, Earthquake 4, Crushing Grip 4, Heavy Footfall 3, Boulder Hurl 3, Titan Stomp 2, Crag Hurl 2, Titan Surge 1); Earthquake (Titan Stomp's stage-6 evolution: 35 stamina, 14 s) has one to four windows in nine of the ten runs (none in `w_conqueror_novice_2`) and is used in eight of the ten
(1-5 times; not in `w_mixed_expert_1` or `w_peaceful_novice_1`), never inside a window. The largest single share of the ability damage 51 % (Crag Hurl, `w_mixed_novice_1`) (before 92 %, the expert's Runic Bolt). On the final code (fix-up 1, `after2/subset`): Earthquake in 9, Formation Sweep in 5, Titan Stomp in 4, Sweeping Blow in 3, Crushing Grip in 1; the largest share 63 % (Runic Bolt, `w_peaceful_expert_1`).
- **The expert's brazier lure** (not changed). In the confirmation the conqueror experts held her at 37-50 % in her
  phase 2 (two runs on the den's time, the third drove her out after burning the braziers). With her phase 2 eased
  the lure as it is draws her to the braziers and the experts slay her again (`gate5_world`): seed 1 at the second
  attempt, seed 3 at the first; seed 2 drove her out at its first attempt (49 %, her nests burned) - and all three
  went on to slay Harrok and complete (3, 2 and 2 deaths; on the final code, with the Strike's blow, 3, 1 and 1). What the trunks did for the lure was not isolated (the
  confirmation's row); on the cleared den it pays once her phase 2 is the gate's.
- **The lock invariant and a formation's rout** (FOLLOWUPS, lane P39's row). `gate3_world`'s `w.peaceful:novice:1`
  stopped at 410 s on "lock target formation:crownmarch_toll_fort.pikes has no living member": the toll fort's last
  pikes routed under the giant's group lock - a rout is no death, so the death signal did not drop the lock, and
  the giant drops it in its own next step, after the Sim's tick the invariant runs on. The invariant now lets such a
  lock pass in that tick and the next and fails it if it is held after that (`36d7938`, `BotDiagnosis.lock_failure`).
  On the fix the same seed completed with one death (`gate4_world`'s `w.peaceful:novice:1`: the toll fort in 70 s with no death); no run of the gate's matrix failed an invariant.
- **The clans watching the Moot.** With the Matriarch slain the conqueror expert reached Harrok's duel and slew him
  (`gate4_world`'s `w.conqueror:expert:1`: two attempts, one death) - a path no run took before - and then stopped one
  step from the Stone Throne: the clans' giants that watch the Moot are placed with their AI off (P36: they never
  deal damage) and stand 6 m outside the ring's 60 m wall, within a stage-6 giant's 13.6 m reach while it fights
  Harrok near the ring's stones: its own blows at Harrok struck a watcher, P11b counted each an offence, and two
  within 30 s turned Skarn hostile (Harrok's death only sets `world.moot.empty`, and the watchers stayed until the
  encounter deactivated) - M9 gate (final), the final audit's F2: they are spectators now, whose blows offend no
  faction, and they leave when Harrok is slain. The bot struck one 11.7 m off for the throne stage's
  whole 306 s (each blow that landed took a little health off it, so the chase give-up never ran out). The world bot
  now walks past a member the director placed with its AI off (`41fddb0`, `WorldBot._is_ignored`). On the fix the same seed completed, the throne claimed one second into its stage (`gate5_world`'s `w.conqueror:expert:1`), and the conqueror experts of seeds 2-3 slew Harrok and completed too.
  Fix-up 1 (the verification): the rule walks past more than the clans - a unit walking home on its leash has its AI
  off as well, and an encounter's task (`_encounter_task`, which skips only the fleeing and the routed) had taken such
  a member as its target and followed it home; `BotCombat.is_threat` leaves it out of the threats, not out of an
  encounter's members. `w.peaceful:expert:1` chased the Crownmarch raiders' mage walking home at tick 23,095 on
  `36d7938` and walks past it on `41fddb0`, so it plays differently from there (below, "The reduced matrix"); the
  comment on `_is_ignored` said leash-returners were already left out and now says this.
- **The peaceful experts at the toll fort.** In the confirmation they died there 4, 4 and 5 times (the tower's
  archers 10 of 14, the pikes 4; 465-565 s at the toll against the novice's 57-71 s with no death); on this lane's
  code before the fix `gate3_world`'s `w.peaceful:expert:1` died there six times and stopped (558 s at the toll).
  Traced (`--bot-trace=2`, and a probe of the expert's stamina and answers, `probe_toll/probe.patch`, from that
  run's save at the toll fort's waystone, `scripts/toll.sh`): the giant stood in the pikes' brace band without a
  blow 70 % of the fight - not held off by answers (an answer was due in 24 % of the samples), but by the
  expert's dodge reserve (P17b: no blow that would leave less than a dodge's 18 stamina). It came in from a sprint
  with no stamina; its blocks of the brace and its casts held the regeneration back, and its stamina stayed at
  0-24, under the 26 a light needs with the reserve, for whole fights, while the pikes' brace and the tower's
  arrows wore it down (the chase given up three times: 20 s without taking health off a pike). The reserve was
  made for the Ogre King's slams; a pike wall's brace is blocked and an arrow holds nothing off, so before them
  it only kept the expert from fighting. Now from stage 4 the expert keeps the reserve only while it may need the
  dodge - a dodge planned against a blow (an arrow's aside), or a boss or a medium or large body (an ogre, a
  rider, a whelp, a troll, a rival giant) within 12 m (`36d7938`, `BotCombat.reserve_needed`); the Valley keeps
  P17b's rule. From that save, the march's help to its end (`toll_probe` without the fix, `toll_probe2` with it; the
  expert, bot seeds 1-3): the toll gate taken in 122 and 135 s with one death each and 1,130 and 1,269 damage taken
  (seeds 1-2) without it; in 55, 62 and 56 s with no death and 386, 480 and 539 taken with it. In the full runs (`gate4_world`, `gate5_world`: the peaceful experts on seeds 1-3) the toll took 69, 65 and 66 s
  with no death there (the confirmation: 465, 539 and 565 s with 4, 4 and 5 deaths), and the runs completed with 1, 1 and
  1 deaths in all (the confirmation: 7, 5 and 10, the third stopped at the toll fort); seed 1 on the final code (fix-up 1)
  takes the toll in 64.5 s and completes with no death.

### A thrown enemy fell through the world (found by this lane's runs)

`gate_world`'s `w.peaceful:novice:1` stopped on the march's help: 919 s with the giant at the Raiders' Hollow's
centre, the encounter never cleared. A probe of its members (`probe_hollow/probe.patch`, the bot's trace) showed the
last one, the shieldman `raider_shield_4`, thrown about 30 m up over the giant, come down through the ground and fall
on (y -106 m 5 s later, -16,478 m when it went dormant), alive and out of every reach. The giant has a rule for this
(set back at its spawn below y -30); an enemy had none. Now a living enemy below -30 m is set back at its home on the
floor there (`e3aae55`, `EnemyActor.recover_from_void`). How the body passed through the ground is not found (a body
released in the air over the giant; another shieldman thrown the same way landed); FOLLOWUPS has the row.

### The reduced matrix (before and after)

**The runs.** The novice and the expert on the three presets at seed 1, the conqueror's seeds 2-3 (the Matriarch, the
lure) and the peaceful experts' seeds 2-3 (the toll fort), against the same specs in the confirmation (`before/subset`:
`confirm_world`'s ten runs of these specs; the peaceful experts' seeds 2-3 from `confirm_world` too). Each was run on
the code of its time, as the fixes came in:

| Tag | Code | Runs |
| --- | --- | --- |
| `gate3_world` | `18b2708` | `w.conqueror:novice:1-3`, `w.mixed:novice:1` (and `w.peaceful:novice:1`, `w.peaceful:expert:1`, stopped by the lock invariant and the toll fort: the fixes below) |
| `gate4_world` | `36d7938` (the expert's reserve, the lock invariant) | `w.peaceful:novice:1`, `w.peaceful:expert:1`, `w.mixed:expert:1` (and `w.conqueror:expert:1`, stopped one step from the throne) |
| `gate5_world` | `41fddb0` (the Moot's watching clans) | `w.conqueror:expert:1-3`, `w.peaceful:expert:2-3` |
| `gate5_valley` | `41fddb0` | `help_cache:novice:1`, `force:expert:2`, `intimidate:novice:3` |
| `fx1_world` (fix-up 1) | `bd541da` (the final code: `a933591` and a test, the Strike's blow, a comment) | the ten specs again but `w.mixed:novice:1`: `w.conqueror:novice:1-3`, `w.conqueror:expert:1-3`, `w.peaceful:novice:1`, `w.peaceful:expert:1`, `w.mixed:expert:1` |
| `fx1_base` (fix-up 1) | `a933591` (the lane's code before the fix-up) | `w.peaceful:novice:1` (which commit changed it: below) |
| `fx1_why`, `fx1_capoff`, `fx1_capoff_why` (fix-up 1) | `bd541da` with the music probe and/or the cap taken out (metrics only: the same play) | `w.mixed:novice:1` (cap on, probe), `w.peaceful:expert:1` and `w.mixed:novice:1` without the cap |

The lane said here that a run on an earlier commit stood for the final code, "none of which [later commits] the
novices' and the mixed expert's runs meet". The verification showed that wrong: `41fddb0` (`WorldBot._is_ignored`)
walks past more than the Moot's clans - a member walking home on its leash too (above, "The bot") - and
`w.peaceful:expert:1` plays differently on it from `gate4_world`'s run on `36d7938`. Fix-up 1 ran the specs again on
the final code (`fx1_world`; the after set is now `after2/subset`): `w.peaceful:expert:1` replays the verification's
head run to the tick (99,435 ticks, `7dab6d7ba4ef`, no death: the toll fort in 64.5 s, the march resolved in 366.8 s)
where `gate4_world`'s took 116,898 ticks and one death; `w.peaceful:novice:1` differs too (98,831 ticks against 83,640:
the march resolved in 354.9 s against 345.9, and Harrok spared on the fifth attempt with four deaths against the first
with none) - and the lane's own last commit before the fix-up replays that final run to the tick (`fx1_base` on
`a933591`: 98,831 ticks, `7a187070cdf4`, the same deaths, XP and AI states), so the change is `41fddb0`'s, the one
change of play between `36d7938` and `a933591` (the two runs part in the march's help's first minute, which begins at
141.1 s in both: level 8 comes with 1,754 XP at 182.7 s on `36d7938` and with 1,808 at 186.2 s on the final code);
`w.mixed:expert:1` (54,461 ticks, `ba11e900f988`) and `w.mixed:novice:1` (68,953 ticks, `675c22f77957`) replay
`gate4_world`'s and `gate3_world`'s exactly. The conqueror runs replay `gate3_world`'s and
`gate5_world`'s up to their first Strike on Harrok (the fix-up's one change of play) and part there. The peaceful
experts' seeds 2-3 stay `gate5_world`'s (`41fddb0`): what came after changes only what a Strike does, and they spare
Harrok. The Valley's three runs (`gate5_valley`) each replayed the confirmation's to the tick (ticks, deaths, XP, the
flags' hash, the AI states); nothing after `41fddb0` reaches the Valley (no Harrok there).

| Run | Before (`confirm_world`) | After (this lane, its commits of the time) | Final code (fix-up 1: `fx1_world`) |
| --- | --- | --- | --- |
| `w_conqueror_novice_1` | stopped at the den: the Matriarch not slain, 6 deaths | the Matriarch slain (3 deaths); stopped at Harrok's slay (6 deaths); 10 in all | **completed**, 7 deaths: the Matriarch slain (3), Harrok slain (3) |
| `w_conqueror_novice_2` | stopped at the den, 7 deaths | the Matriarch slain (2); stopped at Harrok's slay (6); 9 | **completed**, 5: the Matriarch (2), Harrok (2) |
| `w_conqueror_novice_3` | stopped at the den, 6 deaths | the Matriarch slain (1); stopped at Harrok's slay (6); 8 | **completed**, 5: the Matriarch (1), Harrok (3) |
| `w_peaceful_novice_1` | completed, 6 deaths | completed, 1 death (`36d7938`) | completed, 5 deaths (Harrok spared on the fifth attempt: 4) |
| `w_mixed_novice_1` | completed, 6 deaths | completed, 3 deaths | the same run (completed, 3) |
| `w_peaceful_expert_1` | completed, 7 deaths (the toll fort 4) | completed, 1 death (the toll fort none; `36d7938`) | completed, no death |
| `w_peaceful_expert_2` | completed, 5 deaths (the toll fort 4) | completed, 1 death | - (`gate5_world` stands: above) |
| `w_peaceful_expert_3` | stopped at the toll fort (six deaths to its pikes and archers on the march's help), 10 deaths | completed, 1 death | - (as seed 2) |
| `w_conqueror_expert_1` | stopped at the den (the den's time), 3 deaths | completed, 3 deaths (the Matriarch and Harrok slain) | completed, 3 (the same three deaths - a den whelp, a wandering troll, Harrok's stones - and Harrok slain on the 2nd attempt, as before) |
| `w_conqueror_expert_2` | stopped at Harrok's duel (its time), 8 deaths | completed, 2 deaths (the Matriarch driven out, Harrok slain) | completed, 1 (Harrok on the 2nd attempt; before the 3rd) |
| `w_conqueror_expert_3` | stopped at the den (the den's time), 4 deaths | completed, 2 deaths (the Matriarch and Harrok slain) | completed, 1 (Harrok on the 2nd attempt; before the 3rd) |
| `w_mixed_expert_1` | completed, 7 deaths | completed, 2 deaths | the same run (completed, 2) |

**The targets** (`python3 tools/bot_report.py <dir> world_targets`, on `before/subset`, `after/subset` and
`after2/subset`, the same ten specs; the last on the final code, fix-up 1):

| Target (plan §6.4) | Before | After (the lane's runs) | Final code (fix-up 1) |
| --- | --- | --- | --- |
| Completion, novice (2 of 3 per preset) | peaceful 1/1, conqueror 0/3, mixed 1/1 | peaceful 1/1, conqueror 0/3 (Harrok's slay), mixed 1/1 | peaceful 1/1, **conqueror 3/3**, mixed 1/1 |
| Completion, expert (3 of 3, at most 2 deaths each) | peaceful 1/1 (7 deaths), conqueror 0/3, mixed 1/1 (7) | peaceful 1/1 (1; seeds 2-3: 1 and 1), conqueror 3/3 (3, 2, 2), mixed 1/1 (2) | peaceful 1/1 (0; seeds 2-3: 1 and 1), conqueror 3/3 (3, 1, 1: seed 1's three are a den whelp's swipe, a wandering troll's stomp in the Stonehold and Harrok's stones, as before; seeds 2-3 no longer die a second time to Harrok), mixed 1/1 (2) |
| Human estimate, novice median (75-140 min) | 36.6 min | 29.9 min (the Hollow no longer fought on the road) | 36.2 min (the conqueror novices complete now: 36.2, 32.2 and 36.8) |
| Deaths per boss sequence (1-3, novice median by resolution) | the Matriarch slain: 6 (0 of 3 won, 6/6/6); Harrok spared: 3.5 (4/3) | the Matriarch slain: 2 (3 of 3 won, 3/2/1); Harrok slain: 6 (0 of 3, newly reached, 6/6/6); Harrok spared: 1 (2/0) | the Matriarch slain: 2 (3/2/1); **Harrok slain: 3 (3 of 3 won, 3/2/3)**; Harrok spared: 3 (2/4) |
| At most 2 deaths in any other segment (novice) | max 2: met | max 1: met | max 1: met |
| Lone humans flee or rout (70 %, pooled) | 4 % (soldiers 0 % of 286 s; 286 s not fleeing) | 25 % (soldiers 66 % of 803 s; 276 s not fleeing: the share grew by flight added before the same rout, F6) | 27 % (soldiers 65 % of 751 s) |
| Formations hold or brace (50 %) | 78 % | 70 % (the novices 53 % -> 64 %; the experts no longer idle before a wall) | 67 % |
| Formation locks (half) | 87 % | 63 % (the conqueror runs, which now go on past the den - the toll fort by force, Harrok's duel, the Moot: 13-67 %; the peaceful and mixed runs 73-80 % as before) | 62 % (the conqueror runs 13-67 %, the others 69-80 %) |
| Engines thrown, runs reaching stage 6 | 5 of 5 | 10 of 10 | 10 of 10 |
| Off-camera share (under 20 %) | median 4 % | median 8 % | median 9 % |
| Music in combat among lesser enemies (under 25 %) | 32 % | 11 % | 15 % (above, "The music among lesser enemies": the cap a part of the drop) |
| Every slotted ability used when ready | 9 abilities unused in 1-5 runs | Earthquake unused in 9 runs, six others in 1-3 | Earthquake unused in 9 runs, four others in 1-5 |
| No ability over 40 % | max 92 % (Runic Bolt) | max 51 % (Crag Hurl) | max 63 % (Runic Bolt, `w_peaceful_expert_1`) |
| Streaming work frame (12 ms), CPU per tick (8 ms) | 33.9 ms; median 7.51 ms | 150.7 ms; median 14.68 ms - not comparable: these runs shared the 4 CPUs with two other lanes' bot runs and full checks (a load of 6-11), the confirmation's three at a time with nothing else | 179.7 ms; median 16.82 ms - not comparable either: these runs too shared the 4 CPUs with other lanes' bot runs and checks |

The Valley (`gate5_valley`, three runs: `python3 m9_gate/balance/scripts/valley_cmp.py <confirm_valley> <gate5_valley>`):
each replayed the confirmation's run to the tick - the Valley's items stand as the confirmation measured them.

The full check on the lane's code (`tools/check.sh --slow --gate`, `41fddb0`): CHECK PASSED - 284 suites, 49,362
checks, 0 failures; the tiers 65.5 s (default), 288.3 s (slow) and 576.5 s (gate), within their budgets; the 120 s
autoplay with 0 errors.

## M9 gate (final): the Iron Regiment at stage 4 - one attempt on the ballistae's cadence, a miss (and the audits' corrections)

Item B of the final round: the integration's stage-4 runs of the crown-first order (`integ_ir4_novice`,
`integ_ir4_expert`, `w.order_crown:<skill>:2 --bot-until=oath.crown.done`) both lost with six deaths, the battle's
ballistae dealing 67 % and 76 % of the damage the giant took in it (the inner pair, the Wall's own crews, the ones that
shoot in the Wall: the bastion pair holds its fire until the Charge since lane aldmere). One tuning attempt on the
inner pair's cadence, measured on the same two specs at once (`--jobs=2`, `--perf --bot-trace=1`, nice 10, beside the
other lanes' runs; scratch worktrees of this lane's `af0b7b9`, the evidence `m9_gate/final/fix/runs/fin_ir4_*`):

| Run (`w.order_crown:<skill>:2`, stage 4) | Deaths (the simulated second each respawn shows in the trace) | Result |
| --- | --- | --- |
| baseline novice (this lane's code) | 408, 485, 552 and 650 s | stopped at 695 s with 4 deaths: the integration's run, which lost with 6 (deaths at 405, 482, 549, 647, 717 and 878 s), within 3 s |
| baseline expert | 487, 565, 646 and 718 s | stopped at 755 s with 4 deaths: the integration's run (deaths at 485, 563, 644, 715, 789 and 859 s: lost with 6) within 3 s |
| **the attempt** novice: `prop.siege_ballista`'s `engine.reload_s` 6.0 -> 10.0 | 410, 516, 639 and 755 s | 4 deaths by 755 s (stopped at 763 s): **over the plan's 1-3** |
| the attempt, expert | 494, 580, 671 and 747 s | 4 deaths by 747 s (stopped at 813 s) |

The cadence moves the battle - the novice's lives after its first were 18-56 s longer (106, 123 and 116 s against 77,
67 and 98 s), the expert's 4-10 s (86, 91 and 76 s against 78, 81 and 72 s) - but not to the target: the novice's fourth death came at 755 s, so the change could not be kept
(the gate's rule: keep it only if the stage-4 novice wins within 1-3 deaths and nothing else moves), and the assisted
crown order and the stage-5 run it would have needed were not run. **Reverted** (it never left the scratch worktree:
`data/props/siege_ballista.json` is as before). The reload is every ballista's (the toll fort's, the war camp's, the
ridge's, the Moot battery's), which is why it was the one attempt, not a fix to keep without those runs.

**The miss and its levers for M10** (FOLLOWUPS, "From the M9 gate's final round"): the stage-4 novice still loses the
battle at the gate's ballistae and the Wall; one attempt on the cadence alone is not enough. The levers, in the order
the runs point to them: (1) the inner pair's reach into the bailey's gate end, where the giant fights the Wall (their
range band 20-140 m covers the whole bailey); (2) the bot's play - its siege disruption does not break engines or hunt
their crews in the battle, though the HUD tells it to ("Smash the ballistae"); (3) a cadence change scoped to the
battle's engines (an engine record of their own) rather than every ballista, measured with the assisted order and a
stage-5 run as the gate asks; (4) the death reload's state (the giant re-enters with 678 health, the death floor).

**Corrections to the M9 gate's entries** (the final audit, F2-F7, and the early audit, A6-A7; made in place above,
each marked "M9 gate (final)"): the Moot's watching clans turned hostile by the giant's own blows near the ring, not by
Harrok's death (F2: the watchers are spectators now); the Matriarch's own phase-2 sequence is 0.74x her phase 1's
power per second, the 1.7x counting her whelp (F3/F5); the lone soldiers' 66 % is flight added before the same rout,
their non-flee time unchanged at 286 -> 276 s (F6); Harrok's spare duels in the gate's runs (0 and 2 deaths),
Earthquake's use (eight runs of ten) and the Millford raid (abandoned in one conqueror expert run) (F7); an engine's
landed shot now raises combat music as its crew's hit (F4/F12: the lesser-only share on the final code is the final
measurement's); the bastion hold's "half again as long" and "a quarter of its health" (A6/A7).

## M9 gate: the final measurement (the final code `7502770`; tags `final_after_*`)

Every plan §6.4 and §6.2 target on the code the M9 gate releases: `7502770` (tag `m9-gate-fixed`: the four lanes, the
integration, the catch-up and the final round with its merge; `docs/systems/P39.md`, "M9 gate (the final round)").
The main checkout was used read-only: a watcher sampled HEAD, the working tree and the load every 30 s from 02:29 to
04:51 UTC on 14 November (282 samples, every one `7502770` with a clean tree), and each run's start and end record the
same. The runs are the measurement's earlier set (measure-a, on `62dcf41`, the catch-up) made again on this code with
the same specs, seeds and `--extra=--perf`, and five runs measure-a had not made (the Valley's 30 minutes, the
campaign's hand-over and the three first-oath orders unassisted). Nothing was tuned: the final round's one attempt
(the ballistae's reload, "M9 gate (final)" above) was reverted before this. The evidence is in the gate's scratch
folder `m9_gate/final/measure-after/` (`TARGETS.md`, `reports/` with `tools/bot_report.py`'s tables of every batch,
`logs/`, `attr/`); the runs in `user://bot_runs/final_after_*/`.

```
# one scheduler, three Godot processes at a time, each run its own call; --timeout is a wall-clock guard only
tools/run_bots.sh w.<peaceful|conqueror|mixed>:<novice|expert>:1 --jobs=1 --timeout=10800 --tag=final_after_world_a --extra=--perf
tools/run_bots.sh <--preset=world_assisted's and --preset=world_orders' specs> --jobs=1 --timeout=10800 --tag=final_after_<assisted|orders> --extra=--perf
tools/run_bots.sh w.order_<march|wood|crown>:novice:1 --jobs=1 --timeout=10800 --tag=final_after_extra_orders --extra=--perf
tools/run_bots.sh --preset=world_stability --jobs=1 --timeout=14400 --tag=final_after_stability_a --extra=--perf
tools/run_bots.sh --preset=stability --jobs=1 --timeout=5400 --tag=final_after_extra_valley_stability --extra=--perf
tools/run_bots.sh w.campaign:novice:1:assist --jobs=1 --timeout=10800 --tag=final_after_extra_campaign --extra=--perf
tools/run_bots.sh <help_cache|help_ogre|intimidate>:novice:<1|2> <--preset=assisted's four> --jobs=1 --timeout=5400 --tag=final_after_valley_a --extra=--perf
tools/gd.sh --headless --path . --fixed-fps 60 res://tests/run_tests.tscn -- --no-user-settings --no-audio --filter=budget
```

| Batch | Runs | Result |
| --- | --- | --- |
| `final_after_world_a` | the novice and the expert on the three presets, seed 1, unassisted | 5 of 6 completed; `w_conqueror_novice_1` stopped (`bot_failed`: six deaths at Harrok's slay) |
| `final_after_assisted`, `final_after_orders` | P38's acceptance runs: the three presets and the three first-oath orders, the novice assisted, seed 1 | 6 of 6 completed, no death |
| `final_after_extra_orders` | the three first-oath orders, the novice unassisted, seed 1 | the march first and the wood first completed; the crown first stopped (`bot_failed`: six deaths, five in the Iron Regiment battle) |
| `final_after_stability_a`, `final_after_extra_valley_stability`, `final_after_extra_campaign` | plan §6.2's three stability runs | all passed |
| `final_after_valley_a` | the novice on seeds 1-2 of `help_cache`, `help_ogre` and `intimidate`, and `--preset=assisted`'s four outcomes | 10 of 10 completed |

**What these numbers are.** Seeds 2-3 of the world matrix were not run (as in measure-a: the owner asked for speed),
so every world verdict here is a seed-1 verdict, and "at least 2 of 3 seeds" is settled only where seed 1 decides it.
The watcher read a 1-minute load of 1.5-20.5 on the 4 CPUs from 02:29 to the last run's end at 04:36 (9.3-20.5 from
about 02:30 to 03:16, with the final full check and other release work beside the runs; 2.7-5.3 from 03:25), so every
CPU-per-tick and streaming number below is a shared-machine number, never a capture: the quiet-machine captures are
W23's (`docs/PERFORMANCE.md`, "The M9 confirmation") and the release's. "W23" is the W23 confirmation on `a7da72d`
(`confirm_*`): its seed-1 subset of the same six specs and, where it differs, its full 21-run matrix (the last matrix on
three seeds). measure-a's numbers on `62dcf41` are history - the final round's eight commits whose code can touch a
measured run came after them (six act in play; `3729d2e` acts only in the music and `c2644d4` only in the bot's
classification of a breach; a ninth, `b1f2d29`, changes only the HUD's engine lines) - and are named "62dcf41" where
they explain a move. Lane balance's "final code" in its section above is
its own fix-up 1 (`bd541da`); "the final code" here is `7502770`.

### What the gate changed between W23 and the final code

| Lane | What a run meets (commits) |
| --- | --- |
| aldmere | Fort Aldmere's gate garrison's pikes beside the gate's approach, not on its line (`1855c3a`); the war camp's shield wall off the King's Road (`ea95089`); the Iron Regiment's gate-bastion ballistae hold their fire until the Charge (`812e626`, `82eab0b`); the battle's HUD lines on the ballistae (`40afc4e`, `f041f7b`) |
| ironreg | the battle's phases follow its units, not its engines' health (`baaf6a8`); the breach kept through a death, the gate garrison standing down once the gate has fallen (`23d4d3c`; its fix-up 1, `bb8fab5`: the crown's roads start with an ordinary checkpoint again); the war camp's wall off the diagonal to the Aldmere road's waystone (`0b6c233`) |
| review | a leash return never ends early outside the leash: it waits off a body on its post and answers a blow (`0f89cdd`, `1623c00`); an old save's event tracker (`471f02d`); the discovery toast, the hotbar and the map's focus label (`6d06882`, `2c2ab0f`, `7b6cc19`); Reeve Tamsin's raid line (`47b63f2`); "the" mid-sentence (`1f1ba46`) |
| balance | awe tiers: a lone soldier flees a stage-4 giant and does not come back (`ada7ebd`, `18b2708`); the music's combat radius capped at 40 m from a 10 m giant (`4be451d`); the Matriarch's phase 2 (`b29ddb4`, `6c3d9db`); an enemy fallen through the world set back at its home (`e3aae55`); the bot's measurement fixes (`73dad1c`, `36d7938`, `41fddb0`, `bd541da`); fix-up 1: Harrok's Strike lands before he rises (`e35781c`) |
| integration | the bot's member scan skips a chunk whose unload is pending (`6e0c7a0`; the bot only) |
| the final round | routed planned units count as fallen for the battle's phases and bar, whose notches follow the phases (`55a56db`); the gate's fall lifts a provocation from before it (`504b989`); the Moot's watching clans are spectators and leave when Harrok is slain (`af0b7b9`); a hostile crewed engine's landed shot raises combat music as its crew's hit (`3729d2e`); a ranged member's firing points stay inside its leash (`6bdf7e5`); a rider's "way" wait backs off the body in its way and starts sooner (`771e00b`); only a hostile holder keeps a member off its leash (`71e18df`); the HUD's engine lines count a manned engine (`b1f2d29`); the diagnosis's far path check (`c2644d4`; the classification only) |

The numbers tuned at the gate, each with its before and after in its lane's section above: the Matriarch's phase 2
(13 hp/s, one whelp called, the frenzy 35 + 40 with a 3.0 s punish window), the soldier's awe tier (50 of its 70
morale before a giant 6x its height), the music's combat cap (40 m from a 10 m giant) and Harrok's
`yield_at.strike_health_frac` (0.1). Three encounters' data changed: Fort Aldmere's gate garrison (its pike post and
its `stand_down_when`), the war camp (its shield wall's post, twice) and the Moot's clans (spectator spawns).

### Plan §6.4: the world (seed 1)

N = the three novice runs, E = the three expert runs, all = the six runs of `final_after_world_a`; each verdict is
`tools/bot_report.py`'s `world_targets` on that batch, the orders row on it with `final_after_extra_orders`.

| Plan §6.4 target | Final code | Target | Met | Runs | W23 (seed 1; the full matrix where it differs) |
| --- | --- | --- | --- | --- | --- |
| Completion, novice, per preset | peaceful 1 / 1, conqueror **0 / 1**, mixed 1 / 1 | at least 2 of 3 seeds | **open** on one seed: the conqueror's seed 1 lost at Harrok's slay; peaceful and mixed need a second seed | N | 1 / 1, 0 / 1, 1 / 1; full 3 / 3, 0 / 3, 2 / 3 (missed) |
| Completion, expert | peaceful 1 / 1 (0 deaths), conqueror 1 / 1 (1), mixed 1 / 1 (2) | 3 of 3, at most 2 deaths each | **met on seed 1** | E | 1 / 1 (7), 0 / 1 (3), 1 / 1 (7); full 2 / 3, 0 / 3, 3 / 3 (missed) |
| Every first-oath order completes (unassisted) | march first yes (5 deaths), wood first yes (3), crown first **no**: six deaths, five of them in the Iron Regiment battle | every order | **missed** | `final_after_extra_orders` | crown first no (stuck in the gateway), march and wood yes (missed) |
| The same, assisted (P38's acceptance, M9) | 6 of 6 complete with no death, no breach, no invariant failure, 0 errors and warnings | every run | **met** | `final_after_assisted`, `final_after_orders` | the crown first stopped on its oath's time (missed) |
| Human estimate of the main path (novice median, completed runs) | 35.3 min (raw 26.5): peaceful 40.1, mixed 30.5 | 75-140 min | **missed** | N: peaceful, mixed | 36.6 min (raw 26.8); full 41.3 (30.3) |
| Each §5.15 segment within its range (novice median) | Opening 4.3 (7-14), First oath 6.1 (10-30), Second oath 10.9 (18-35), Growth to 5 and roaming 3.5 (0-40), Stonehold 10.6 (15-32) | every segment | **missed**: only the roaming segment is in range | N | 4.6, 9.4, 8.4, 3.6, 10.5; full 5.3, 12.3, 8.7, 5.9, 10.3 |
| Deaths per boss attempt sequence (novice median, by resolution) | the Matriarch driven out 0 (won 1 of 1), slain 3 (won 1 of 1); Harrok spared **4.0** (5 and 3; won 2 of 2), slain **6** (won 0 of 1); with the unassisted orders: the battle **5** (won 0 of 1), driven out 0.5 (0, 1), Harrok spared 3.0 (3, 5, 3, 1) | 1-3 | **missed**: Harrok's slay, Harrok's spare (3.0 with the orders) and the battle; the drive-out's 0 is under the range by design | N, `final_after_extra_orders` | driven out 0, the Matriarch slain 6 (0 of 1), Harrok spared 3.5 (4, 3); full: the battle 1 (0 of 1), the Matriarch slain 6 (0 of 3), Harrok spared 2.5 (7 of 8) |
| Deaths in any other segment (novice) | max 1 (`w_conqueror_novice_1`'s second oath: a Greywood wander troll) | at most 2 | **met** | N | max 2 (`w_peaceful_novice_1`, the Stonehold), both ways |
| Lone humans flee or rout, stages 4-6 (pooled) | 31 %: the soldiers 65 % of 367 s, the archers 17 % of 974 s, the mages 33 % of 248 s | at least 70 % | **missed** | all | 4 % (the soldiers 0 % of 142 s); full 4 % (0 % of 371 s) |
| Formations hold or brace while their banner lives (pooled) | 66 % | at least 50 % | **met** | all | 80 %; full 79 % |
| Group or banner locks at stages 4-6 with a formation engaged (pooled) | 66 % | at least half | **met** | all | 87 %; full 89 % |
| Engines thrown per run that reaches stage 6 | 6 of 6 runs, 4 each (the Moot battery's) | at least 2 | **met** | all | 4 of 4; full 11 of 12 (missed) |
| Off-camera share of the hits taken | median 14 % (pooled 11 % of 1,028 hits) | under 20 % | **met** | all | median 17 % (16 % of 1,910); full 16 % (16 % of 5,599) |
| Music in combat among only lesser enemies, stages 4-6 (pooled) | **9 %** | under 25 % | **met** | all | 43 % (missed) |
| Every slotted ability used at least once a run | unused when ready: Earthquake in all 6 runs, Formation Sweep and Titan Stomp 3, Rampart Grip 2, Crushing Grip, Crag Hurl and Sweeping Blow 1 | all used | **missed** | all | nine abilities unused (Rampart Grip in 4 runs, Earthquake, Formation Sweep and Boulder Hurl 3, ...); full Rampart Grip 12, Formation Sweep 11, Titan Stomp 9, Earthquake 8 |
| No ability over 40 % of ability damage | max 59 % (Runic Bolt, `w_peaceful_expert_1`); the novices' largest 28-52 % | at most 40 % | **missed** | all | 92 % (Runic Bolt); full 98 % |
| Worst streaming work frame, headless | 18.5-26.7 ms a run (the most in `w_conqueror_expert_1`, at a load of 9.4-19.0): shared machine | at most 12 ms | **missed** (a shared machine) | all | 29.1 ms; full 33.9 ms (three at a time; the world walk alone 12.19 ms) |
| Loaded margin and thrash | smallest margin 253 m, thrash 0 | at least 200 m, no thrash | **met** | all | the same |
| CPU per tick p95 | median 8.84 ms, max 14.89 ms (`w_conqueror_expert_1`): shared machine | at most 8 ms | **missed** (a shared machine) | all | median 8.43, max 10.19; full 8.40, 10.64 (three at a time, nothing else running) |
| The XP and equipment budget tests (margins at least 50 XP) | 6 suites, 191 checks, 0 failures (`test_world_budgets_crown`, `test_world_budgets_wood`, `test_world_equipment_budget`, `test_world_xp_budget`, `test_xp_budget`, `test_build_web_budget`); the smallest margin 70 XP (two oaths and the oaths stage: 3,320 against 3,250) | pass | **met** | `logs/budget_suites.out` (02:28 UTC) | the five budget suites passed (178 checks), the smallest margin 70 XP |
| The Valley: the Ogre King in 1-2 tries for the novice | one try in each of the six novice runs, no death at the boss | 1-2 tries | **met** as tries (P22 and W23 read it as 1-2 deaths: under that range, as since P22) | `final_after_valley_a` | no novice death at the boss |
| The Valley: segment damage at most 0.6 x maximum health (estimate; novice median) | the forest 1.12, the village 0.36, the ruins **0.81** | at most 0.6 each | **missed** in the forest and the ruins | `final_after_valley_a`: the six novice runs | the same six runs 1.12 / 0.36 / 0.93; the 18 novice runs 1.39 / 0.34 / 1.00 |
| The Valley: the force branch within its watchdog | `force_novice_1_assist` completed, no breach (13.1 min) - the unassisted force runs were not in the set | no breach | **met** (assisted only) | `final_after_valley_a` | the novice 3 of 3, the expert 2 of 3 (seed 2 out of the Deadfall's 240 s) |

Recorded beside the targets: the director's counted combatants (its cap 12) peaked at 16 in `w_conqueror_expert_1`
(0.3 s over) and in `w_mixed_expert_1` (43.9 s over) and at 12 in the other four (on `62dcf41`: 16 in the same two, 50.3
s over in the mixed expert's, and 14 in the conqueror novice's; W23's matrix: 13-17 for under 0.4 s in its six
conqueror runs and 16 for 43.6 s in `w_mixed_novice_3`); no run failed the bot's budget invariant (FOLLOWUPS, "The
director's counted combatants").

### The world runs one by one

| Run | Result | Deaths (killers) | Human estimate (raw) | Bosses (attempts: each attempt's lowest health) |
| --- | --- | --- | --- | --- |
| `final_after_world_a/w_peaceful_novice_1` | completed | 7 (Harrok 5, a Crownmarch raider mage, a scout giant) | 40.1 min (30.0) | the Matriarch driven out (1: 58 %); Harrok spared (6: 50, 37, 38, 30, 40, 25 %) |
| `final_after_world_a/w_conqueror_novice_1` | **stopped**: six deaths in Harrok's duel | 11 (Harrok 6, the Matriarch 2, her whelp, a Greywood wander troll, a scout giant) | 38.5 min (29.4) | the Matriarch slain (4: 48, 22, 6, 0 %); Harrok not settled (6: 32, 38, 40, 27, 6, 36 %; one yield, struck) |
| `final_after_world_a/w_mixed_novice_1` | completed | 4 (Harrok 3, a scout giant) | 30.5 min (22.9) | Harrok spared (4: 41, 62, 36, 25 %) |
| `final_after_world_a/w_peaceful_expert_1` | completed | 0 | 40.8 min (31.1) | the Matriarch driven out (1: 58 %); Harrok spared (1: 25 %) |
| `final_after_world_a/w_conqueror_expert_1` | completed | 1 (Harrok) | 38.2 min (28.7) | the Matriarch slain (1); Harrok slain (2; two yields, struck) |
| `final_after_world_a/w_mixed_expert_1` | completed | 2 (a Stonehold wander troll, Harrok) | 30.3 min (22.6) | Harrok spared (2: 29, 25 %) |
| `final_after_extra_orders/w_order_march_novice_1` | completed | 5 (Harrok 3, a Crownmarch raider mage, a scout giant) | 31.2 min (21.4) | Harrok spared (4: 43, 44, 41, 25 %) |
| `final_after_extra_orders/w_order_wood_novice_1` | completed | 3 (the Matriarch, a scout giant, Harrok) | 29.6 min (20.1) | the Matriarch driven out at stage 4 (2: 64, 59 %); Harrok spared (2: 60, 25 %) |
| `final_after_extra_orders/w_order_crown_novice_1` | **stopped**: six deaths on the crown's oath, stage 4 | 6 (a gate wall archer at the breach; then in the battle the Wall's pikes 3, the north-west ballista, a rider) | 17.6 min (12.8) | the Iron Regiment not won (5: 92, 66, 100, 100, 66 % of its bar; the Charge in two) |

None of the measurement's 28 runs crashed, met an invariant failure, an error or a warning in its own count, granted a
reward twice or was classified `world_blocked` (each stop was `bot_failed`: a path existed); one needed a teleport (the
assisted crown-first order, once, at the Stone Throne's ring). Fast travel was not used and no map screen opened (the
main path never returns far). Godot's exit report of leaked resources follows the result of every run that completed a
world campaign, as before (524 resources still in use; 559 after the hand-over from the Valley), and also of one that
stopped: `w_conqueror_novice_1`, a breach at Harrok's duel after 1,761 s (on `62dcf41` too, after 1,595 s). So it is not
only a completed campaign's; the crown-first order's stop at 769 s and the Valley's runs print none (FOLLOWUPS, "From
the M9 gate review (lane review)").

**Harrok's slay is not settled on the final code** (`w_conqueror_novice_1`). The novice began the duel at level 14
(5,277 XP). Four deaths came before any yield (his chop twice, the Moot's stones, his frenzy); in the fifth attempt he
yielded once, the conqueror struck (tick 101,510) and the Strike's blow landed (`yield.strike`, 510 damage, leaving him
his 10 %), but he rose and his frenzy killed the giant 3.9 s later; the sixth attempt ended on his chop. Lane balance's
fix-up runs of this seed on its own code (`fx1_world`, `bd541da`) slew him at the fourth attempt with three deaths; the
merged code parted from them on the King's Road (the war camp's wall that lane ironreg moved) and reached him a level
lower - measure-a on `62dcf41` already lost the same slay with two Strikes landed (1,020) - and on the final code the
run parts earlier still, at Edda's oath (the firing-point rule: "What moved", below). Seeds 2-3 were not run on the
final code. The Strike's rule works as written (it lands, and Spare and the talk ending never meet it); what is open is
the novice's fight against the risen Harrok (FOLLOWUPS, "Harrok's slay", owner M10).

**The crown-first order unassisted** (`w_order_crown_novice_1`) no longer stops in Fort Aldmere's gateway (W23: a stuck
there at 627 s, lane aldmere's fix). It died once at the gate (a wall archer's arrow) and then fought the Iron Regiment
at stage 4 in five attempts; each of its first five deaths brought it back to the fort gate's waystone with 60 % of its
health, the death floor (the sixth ended the run). The run's record of the second return reads 0.0 (tick 28,740): the
waystone took it one tick after the reload, before the bot's first sample of the reloaded giant, so the record kept the
dead giant's last reading. A replay of the run with the health printed (`m9_gate/final/record_fix2/probe/`: the same
ticks, deaths, flags hash and records) gave 0.600 there: the floor over the reloaded checkpoint's 0.179. The Charge
came in two attempts (the bar at 0.66 each time); in two others the Wall's pikes killed it in the gateway's inner mouth
before the bar moved (three stuck moments there, z -102 to -107). Of the 3,803 damage it took in the battle the
ballistae dealt 2,457 (65 %), the soldiers 1,236 (33 %), the riders 110 (3 %); the bot gave up its ranged blows at the
west bastion's ballista twice and broke no engine; the Wall's pikes killed the giant three times, the north-west
ballista and a rider once each. The final round's levers for it stand (FOLLOWUPS, "The Iron Regiment at stage 4", owner
M10). Its assisted run (`final_after_orders`) won the battle at the first attempt with no death, replaying the
measured run to the tick.

### Plan §6.2: stability

| Plan §6.2 target | Final code | Target | Met | Runs | W23 |
| --- | --- | --- | --- | --- | --- |
| The world, 60 minutes: no crash | exit 0, the full 3,600 s simulated (216,000 ticks; 3,257 s of wall at a load of 2.8-20.5) | no crash | **met** | `final_after_stability_a` (the assisted novice, `--bot-loop` through the presets from `--mode=world --new-game`, `--autoplay=3600`) | exit 0, 3,600 s |
| The world: no `world_blocked` | no breach, `world_blocked` 0 | none | **met** | the same | none |
| The world: no duplicated reward | 0 in each completed campaign and 0 in the unfinished one | none | **met** | the same | none |
| The world: no unrecoverable targeting state | no failure of the lock and targeting invariant (`invariants_ok` true) | none | **met** | the same | none |
| The world: no invariant failure | 0 | none | **met** | the same | 0 |
| The world: node count after each load within 10 % of the first | 3 loads at 1,107 / 1,114 / 1,107 nodes (0.6 %), 0 orphans | within 10 % | **met** | the same | 1,107 / 1,114 / 1,107 (0.6 %) |
| The world: 0 errors and warnings | 0 and 0 on the run's own counter (Godot's exit report of leaked resources after a completed campaign is a separate open item) | 0 and 0 | **met** | the same | 0 and 0, the same exit report |
| (what the world run played) | the peaceful campaign completed at 1,420.4 s (33.4 min), the conqueror's in 1,163.3 s (28.8 min), the mixed one at the Moot (1,016.3 s) when the time ran out; no death, no teleport; stuck moments 9, 8 and 7, all recovered | - | - | the same | the peaceful and conqueror campaigns (about 1,480 and 1,430 s), the mixed at grow6; no death |
| The Valley, 30 minutes (`--preset=stability`, as in M5) | exit 0, the full 1,800 s (108,001 ticks; 1,298 s of wall); help_cache completed at 509.8 s (13.3 min), help_ogre 481.5 s (12.7), intimidate 416.1 s (10.9), a fourth game at 392.5 s; no breach, invariant failure, duplicated reward, death or teleport; 4 loads at 1,554 / 1,561 / 1,561 / 1,561 nodes (0.5 %); 0 errors, 0 warnings; one stuck moment a game, recovered | the world run's checks | **met** | `final_after_extra_valley_stability` | passed: 506.9, 472.9 and 489.7 s, the fourth at 330.5 s |
| The campaign's hand-over (one assisted run from the Valley's New Game through the Kings' Door to Brannock's oath) | the Valley in 508.8 s, the Kings' Door at 509.5 s, Edda's offer of help at 652.6 s, the march sworn at 1,085.4 s, the Stone Throne at 2,045.3 s: the campaign complete (48.2 min of human estimate; 1,154 s of wall); exit 0, no breach, invariant failure or duplicated reward, 0 errors, 0 warnings, no death; its two loads two levels (the Valley 1,554 nodes, the world 1,109) | the hand-over, then the world's checks | **met** | `final_after_extra_campaign` (`w.campaign:novice:1:assist`) | passed: the Valley 503.6 s, Edda 764.8 s, the march sworn 966.6 s, the throne 1,972.0 s |
| CPU per tick and streaming (recorded, not a §6.2 target; a shared machine) | the world run p95 17.32 ms (p50 4.63; a load up to 20.5), loads 49, thrash 0, the smallest margin 253.3 m, the worst work frame 18.9 ms, the counted combatants at most 13 (0.05 s over 12); the Valley run p95 13.21 ms; the hand-over 6.43 ms | - | - | the three runs | 6.93, 6.52 and 6.41 ms (nothing else running) |

The world run's first campaign is `final_after_assisted/w_peaceful_novice_1_assist`'s game exactly (1,420.4 s); the
Valley run's first game is `final_after_valley_a/help_cache_novice_1_assist`'s (509.83 s).

### The Valley (the six novice runs and the four outcomes assisted, `final_after_valley_a`)

| Plan §5.6 row (the six novice runs, seeds 1-2) | Final code | The same six runs on W23 (and on `62dcf41`, to the tick) |
| --- | --- | --- |
| Human estimate (median, completed) | 13.6 min (raw 8.9), against 20-30 | 14.2 min (9.1) |
| Each policy completes | 2 / 2 each | the same |
| Deaths a run | 0-1 (`intimidate_novice_1`: a ruins soldier), none at the boss | 0-2 (`intimidate_novice_1` 2, `help_cache_novice_1` 1) |
| The boss's damage per attempt (x maximum health) | 0.90 | 0.97 |
| Soldiers in FLEE or ROUTED at stage 3 / in HOLD at stage 2 | 0.45 / 0.59 (target at least 0.5 each) | 0.41 / 0.58 |
| Off-camera share | 0.20 | 0.20 |
| CPU per tick p95 (a load of about 3) | 4.4-5.1 ms | 5.4-5.9 ms on W23 |

The four assisted outcomes completed with no death: help_cache 13.3 minutes of human estimate, help_ogre 12.5,
intimidate 11.5, force 13.1. Five of the six novice runs no longer replay W23's: they part where the road patrol's and
the ruins' archers and mages now pick their firing points inside their leash (below); `help_ogre_novice_2` replays its
measured run to the tick (32,356 ticks, flags hash `f1e9d88305a3`).

### Against W23: what the gate as a whole moved (seed 1)

Met now that W23's seed-1 runs missed: the expert's completion (0, 1 and 2 deaths against 7, 3 and 7, W23's conqueror
expert stopped by the den's time), the music among lesser enemies (9 % against 43 %) and, assisted, the crown-first
order (P38's acceptance: 6 of 6). Moved, still missed: lone humans (4 % to 31 %), the largest ability share (92 % to
59 %), the crown-first order unassisted (stopped in the gateway, now beaten in the battle). The Matriarch's slay went
from six deaths and no slay to three and a slay (met), which brought the conqueror novice to Harrok's slay: newly
reached, and lost (six). Harrok's spare went from 3.5 to 4.0 deaths. Held: the novice presets' completion on seed 1 (1,
0 and 1 - the conqueror's stop moved from the den to the duel), the engines thrown, the off-camera share, the margin
and thrash, at most two deaths in another segment, and formations holding and group locks over their targets (80 %
and 87 % to 66 % and 66 %: lane balance's runs traced the drop to the expert no longer standing idle before a pike
wall and the conqueror runs going on past the den). Still under: the human estimate (36.6 to 35.3 minutes) and four of
the five segments.

### What moved, and why (the final code against `62dcf41`)

The final round's code acts in every measured run: the firing-point rule (`6bdf7e5`), the "way" wait (`771e00b`) and
the hostile-holder rule (`71e18df`) in every leashed encounter of the world and the Valley, the spectators
(`af0b7b9`) in every world run at the Moot, the engine-hit rule (`3729d2e`) in the music of every run an engine hits,
and the routed units and the gate's fall (`55a56db`, `504b989`) in the breach. So all 23 measured runs were made again
and compared with their measured runs on ticks, deaths (each death's tick and killer), flags hash, XP and outcome: 2
replay to the tick (the assisted crown-first order: 118,554 ticks, flags hash `4dae5deecf83`, XP 8,349; and
`help_ogre_novice_2`), 21 part. Twelve short attribution runs played the final code with one of the three `EnemyActor`
commits taken out, in scratch worktrees since removed: with `6bdf7e5` out, all four specs tried (the mixed, peaceful
and conqueror novices and the Valley's `intimidate:novice:1`) play like their measured runs past their first parting -
the talent at tick 23,100, no raider mage's kill at 12,671, Edda's oath at 11,538, the village reached at 9,858; with
either of the other two out they play like the final code's runs. The partings are the firing-point rule's - leashed
archers and mages (the Crownmarch raiders, Brannock's gate, the Valley's road patrol and ruins) shoot from inside their
leash instead of stepping past it and being leashed home - and after a parting everything differs. The targets below
moved with the play, not through any tuning:

- **The music among lesser enemies: 26 % to 9 %, met.** Most of it is the play: `w_mixed_expert_1` spent 169 s among
  only lesser enemies with 4 s of combat music (42 s with 19 s on `62dcf41`), `w_mixed_novice_1` 67 s with 20 s (21 s
  with 14 s). The engine-hit rule alone moved the identically played crown-first order's combat by 0.1 s (92.0 s against
  92.1 s). It is the first measurement of the share with that rule: seed 1 only.
- **Lone humans 19 % to 31 %** (the soldiers 57 % of 313 s to 65 % of 367 s), formations holding 56 % to 66 %, group
  locks 62 % to 66 %, the off-camera share 16 % to 14 %.
- **The human estimate 31.9 to 35.3 minutes**; the second oath's segment 8.9 to 10.9. The mixed novice's crown sabotage
  took 783 s against 546 s, with three stuck moments at the war camp's south edge (x 513-541, z 57-74; the camp's
  centre (520, 120), its leash 70 m) where the measured run had none, and the mixed expert met the same edge once
  (traced only to the first parting: FOLLOWUPS, owner M10).
- **Harrok's spare costs the novice more**: a median of 2.5 to 4.0 deaths (the peaceful novice 3 to 5, the mixed 2 to
  3); with the two orders that spare him, 3.0. Harrok's slay for the conqueror novice stays lost (above).
- **The experts**: deaths 0, 2, 1 to 0, 1, 2 (peaceful, conqueror, mixed); every one completes on seed 1.
- **The largest ability share** 52 % (Crag Hurl) to 59 % (Runic Bolt, `w_peaceful_expert_1`).
- **The Valley**: the ruins' damage share 0.93 to 0.81, the human estimate 14.2 to 13.6 minutes, the boss's damage per
  attempt 0.97 to 0.90, the stage-3 flee share 0.41 to 0.45; no item crossed its target.
- **The M9 acceptance**: still 6 of 6 with no death (the peaceful 1,502 to 1,420 s, the conqueror 1,265 to 1,221, the
  mixed 935 to 1,145, the march first 1,092 to 1,042, the wood first 1,152 to 1,117; the crown first identical).
- **Stability**: the world run's counted combatants 17 (45.0 s over 12) to 13 (0.05 s); the mixed expert's 16 (50.3 s)
  to 16 (43.9 s).
- **Performance (shared machine)**: the world runs' CPU p95 median 17.00 to 8.84 ms and worst work frame 389.0 to 26.7
  ms - four of the six ran at a load of 3-5 here against 4-16 before: the machine, not the code. Both still miss.

Did not move: the novice's completion (open: the conqueror's seed 1), the segments' miss, Earthquake unused in every
run, the engines thrown (4 a run), the margin and thrash, the budget suites, the Ogre King's tries, the forest's damage
share (1.12) and the force branch.

### The misses, why, and who owns them (`docs/plans/FOLLOWUPS.md`)

| Miss on the final code | Why | Owner (the FOLLOWUPS row) |
| --- | --- | --- |
| The novice's completion: the conqueror's seed 1 | Harrok's fight to the death after the Strike (above); the 2-of-3 verdict needs seeds 2-3 on the final code, not run | M10 ("Harrok's slay", "From the M9 gate (lane balance)"; "The world matrix on seeds 2-3", "From the M9 gate's final measurement") |
| Every first-oath order: the crown first unassisted | the Iron Regiment at stage 4: the inner ballistae and the Wall's pikes, the bot's siege play in the battle; the final round's one cadence attempt missed | M10 ("The Iron Regiment at stage 4", "From the M9 gate's final round"; the crown-first order's and the M8 release check's rows) |
| Deaths per boss attempt sequence | Harrok's slay (6) and spare (4.0; 3.0 with the orders) and the battle (5); the drive-out's 0 by design | M10 ("Deaths per boss attempt sequence", "From the M9 confirmation") |
| The main path's pace and the §5.15 segments | the bot walks from objective to objective (no exploring, sealed places, cairns or side quests): a timed human run is the measure (NOT RUN) | P40 records it; the owner's timed run ("The main path's pace") |
| Lone humans flee or rout (31 %) | the archers and mages keep their range and posts by design (§5.14): 1,222 of the 1,589 lone seconds; the lone soldiers flee (65 %) before the rout P30 gives them, and a rout is unseen by the measure | M10: a design decision ("Lone humans do not flee a stage-4 giant") |
| Every slotted ability used; none over 40 % | the bot's rotation (Earthquake's few windows at stage 6) and the expert's Runic Bolt | M10 (the bot: "Ability use") |
| The worst streaming work frame and CPU per tick p95 | shared-machine numbers (a load of 1.5-20.5): the release takes the quiet-machine captures; headless, the work frame is a props part's text parse (exports ship binary scenes) | P40 (the quiet-machine captures; "The worst streaming work frame", "CPU per tick p95 over 8 ms") |
| The Valley's segment damage (the forest 1.12, the ruins 0.81) and stage-3 flee share (0.45) | since P17b and P22: the forest's fights and the ruins' courtyard; the shared soldier's awe loss for the stage-3 share | M10 ("The Valley's items that miss") |

## Gate B: the leash's contact rule (M11 Part B, an accepted gameplay change)

W32 (commit `d09f1d7`) added `EnemyActor.LEASH_CONTACT_M` (0.05 m) and `LEASH_CONTACT_WAY_S` (1 s): a leash return
outside its leash held pressed into a giant's body for 1 s on end begins its wait at once, instead of at its second
path failure. Why: in a third of the Sim's update phases the war-camp riders sent home through a giant stayed pressed
into him for 5 s or more and pinned him (FOLLOWUPS, `test_war_camp_leash`). Before and after, the 60-phase sweep of the
riders' trap: 20 of 60 phases failed a check (contact up to 6.8 s, two returns not ended in 30 s) to 0 of 60 (the
longest contact 3.5 s, every return ended within 11 s). The seeded 120 s soak is unchanged (41 attacks, 33 hits
resolved, 4 enemy kills, 2 fence breaks, 7,201 frames). Gate B kept it as a gameplay change (`docs/DECISIONS.md` §3.6);
`test_leash_waits` (slow tier) exercises the branch from two Sim phases.

## A2: Stoneback, the quarry titan (the expansion's first signature titan; tag-free, the package's branch)

**The claims** (the owner's): deadly to an under-grown giant (stages 3-4, 26-36 ft: dead in two or three of his
blows), beatable at stages 5-6 (48-62 ft) with skill in roughly 3-5 minutes; frontal blows on his intact plates do
little, his exposed weak points and his back win the fight.

**His numbers** (`data/enemies/stoneback.json`, `data/abilities/stoneback_*.json`):

| | |
| --- | --- |
| Body | 16.8 m, 6,200 health, armour 60, poise 450 (x3.5 in his recoveries), stability 14, walk 3.4 / run 7.4 m/s, turn 75 deg/s; strikes 2.0-2.8 s apart (phase 2: x0.6) |
| Breakable plates | shoulders 450 stone each (85 % kept from the body while whole; x2.2 once broken), back 600 (85 %; x2.8), brow 450 (90 %; x3.0); a Heavy cracks stone x1.5; a break staggers him 2.2-2.8 s |
| Armour only | his hide: torso 55 %, legs 50 %; forearms 60 %, shins 70 % |
| Smash | power 110, 1.7 s windup (rage 1.4 s, chained into the raging sweep), the root ball's 4.5 m impact 8 m ahead and a 2.5 m shock to 28 m, one hit a target; 1.8 s recovery |
| Sweep | power 70, 220 degrees, 13.5 m, 1.3 s windup (rage 0.95 s); blockable |
| Boulder | power 115, 2.4 s windup (the rip, then the draw), a 7 m circle committed where the giant stood |
| Charge | power 125, 1.4 s windup, 17 m/s for up to 75 m; against stone: 3.5 s of reeling |
| Against size | every blow x (16.8 / the giant's height) ^ 1.5: stage 3 x3.09, 4 x1.89, 5 x1.23, 6 x0.84 |

**Why**: the giant's health climbs only 890 -> 1,525 from stage 3 to 6 (the stage's required level, the bots' attribute
spending), so one set of powers cannot kill a stage-3 giant in two blows and leave a stage-6 one the six or seven
mistakes a 3-minute fight allows; his blows scale with his size against the target's instead (decision A2-3). His
smash then deals 754 / 476 / 309 / 211 at stages 3-6, the boulder about 790 / 485 / 323 / 220, the sweep 480 / 303 /
197 / 134 (half when blocked). His hide keeps half of every blow at his body; the plates keep 85-90 % until broken,
then multiply by 2.2-3: the bot's measured damage at stage 6 is 93-96 % weak points.

**How it was measured**: `tests/gate/test_stoneback_balance.gd` - one attempt each (no respawn; the arena's disengage
rule off, so a knock-back out of the bowl ends nothing), the titan's AI on, seeds 1-3, the giant readied by
`TitanDuel.prepare` (the stage's required level 5 / 7 / 9 / 11, strength and endurance in turn, the reinforced club at 3-4
and the titanforged club at 5-6) and played by `TitanDuelBot`: BotCombat's expert (its dodges, blocks, lock, light
chains and heavies, the abilities by rule) without its projectile and magic slots, plus the titan rules a skilled player
follows - out of each telegraph's way (sideways out of the smash's and the charge's line once he stops turning, out of
the sweep's reach or blocking it, out of the boulder's circle) and round to his back while he reels or recovers. The
duels print `A2_DUEL` lines; the table is the final code's in the definition-of-done check (`check.sh --build --slow
--gate --people --web-tools --require`, `test_stoneback_balance` 28 checks, 0 failures). Run alone, the suite's first
duels (stages 3 and 4) come out a little differently (stage 3: dead at 48.9 / 49.5 / 78.8 s; stage 4: dead at 235.7 /
94.3 / 127.3 s, 83-92 % left): whatever the earlier suites leave warm changes the first duels of a process; stages 5
and 6 were the same in both.

| Stage (health) | Seed | Outcome | Time | His blows taken | His health left | Plates broken |
| --- | --- | --- | --- | --- | --- | --- |
| 3 (890) | 1 / 2 / 3 | dead / dead / dead | 55.8 / 63.7 / 84.6 s | 3 / 3 / 4 (a smash 754 kills from 3/4 health) | 98 / 97 / 97 % | none (out of reach) |
| 4 (1,085) | 1 / 2 / 3 | alive at 240 s / dead / dead | - / 149.5 / 145.3 s | 5 / 6 / 5 (mostly sweeps, 151-303) | 81 / 88 / 90 % | none |
| 5 (1,280) | 1 / 2 / 3 | dead / dead / dead | 284.0 / 133.3 / 417.5 s | 10 / 7 / 10 | 60 / 88 / 47 % | the left shoulder in each |
| 6 (1,525) | 1 / 2 / 3 | **won** / dead / **won** | 166.9 / 163.0 / 152.8 s | 11 / 14 / 8 | 0 / 0.6 % / 0 | 3 / 3 / 2 |

**Where the claims stand**:

- **Stages 3-4: met.** Dead in eight duels of nine within four minutes (the ninth, at stage 4, alive at 240 s with
  him at 81 %), having taken his health to 97-98 % (stage 3) and 81-90 % (stage 4); a
  smash or a boulder kills a stage-3 giant from three quarters of its health and takes 44 % of a stage-4's, so the
  heavy blows kill in two or three. The stage-4 giants die mostly of the sweep, his lightest blow, in five or six (they
  can reach no plate: his shoulders stand 13.6 m up, a stage-4 giant's reach about 11 m).
- **Stage 6: met for 3 minutes, not 3-5** - two wins of three in 2:33-2:47 and a loss with 0.6 % left at 2:43. The
  fight is decided by the plates: each run broke two or three and dealt 93-96 % of its damage to weak points.
- **Stage 5: not shown by the bot.** It breaks the left shoulder in each duel and wears him to 47-88 % before he
  kills it at 2:13-6:58; it is hit by 7-10 of his blows (the sweeps, which it neither outruns at 11 m nor blocks
  early enough, and the smash's line it steps out of too late). Whether a skilled human wins at stage 5 is the owner's
  playtest to answer; the bot's limits are in `docs/plans/FOLLOWUPS.md` ("From A2"). Raising his health past 6,200
  pushed stage 6 toward 3-5 minutes (6,400: one win in three at 2:46) and made stage 5 hopeless for the bot; lowering
  it to 5,800 made stage 6 a 2-minute fight. 6,200 is the compromise.
- **The tuning path** (every row on the same harness): health 12,000 / armour 60 and no size scaling - every giant
  died in 30-60 s, 4-7 blows of about 215, the bot hitting his torso; the size scaling (exponent 1.2, then 1.5), the
  sweep's radius 17 -> 13.5 m and power 90 -> 70, the smash's impact 5.5 -> 4.5 m and power 130 -> 110, the strike
  pause 1.0-1.6 -> 2.0-2.8 s; his hide made armour (40 % then 55 / 50 %) when the bots' blows all landed on his torso;
  the plates' stone 900 -> 650 -> 450 when a stage-5 giant broke none; health 9,000 -> 6,000 -> 4,400 -> 5,200 ->
  6,400 -> 5,800 -> 6,200 as the giants' damage grew with each of those.

## A3: Stoneback at 17.7 m, in the world's terms (tag-free, the package's branch)

**The claims** (the owner's, unchanged): deadly to an under-grown giant (stages 3-4); stage 5 winnable by the expert
bot in at least one seed of three (a hard, long fight is fine); stage 6 in about 3-5 minutes.

**What changed and why**: he grew to 17.7 m (decision A3-1), so every blow's size scaling rose (x (17.7 / the giant's
height) ^ 1.5: stage 3 x3.34, 4 x2.05, 5 x1.33, 6 x0.91; A2's 3.09 / 1.89 / 1.23 / 0.84), and his smash's line now
starts where the root ball lands (9.5 m, was 8 m; its pulses 2.3 m wide, were 2.5). With A2's numbers otherwise, the
first run gave stage 6 one win in three and stage 5 none. Changes, each measured on the full harness:

| Run | Change | Stage 3 | Stage 4 | Stage 5 (his health left) | Stage 6 |
| --- | --- | --- | --- | --- | --- |
| 0 | A2's numbers at 17.7 m | 3 dead | 3 dead | dead (79 / 36 / 59 %) | 1 win (2:50), 2 dead |
| 1 | pause 2.3-3.1 s, phase 2 x0.7, exponent 1.3 | 3 dead | **1 dead** | dead (43 / 44 / 40 %) | 3 wins (2:01-2:36) |
| 2 | exponent 1.5, health 7,400, shoulders lowered | 3 dead | **1 dead** | dead (62 / 42 / 80 %) | 0 wins |
| 3 | pause back to 2.0-2.8; the bot closer (0.7 of its reach) | 3 dead | 3 dead | - | 0 wins (died at 44-72 %) |
| 4 | health 6,200; phase 2 x0.75; raging smash 1.6 s; bot closer only when short of him | 3 dead | 3 dead | dead (64 / 92 / 63 %) | 2 wins (2:34, 3:08) |
| 5 | the bot baits his charge | 3 dead | 3 dead | dead (63 / 71 / 70 %) | 2 wins (3:00, 2:52) |
| **6 (shipped)** | the bot's standoff back to A2's; the shoulders' hurtboxes boxes over the slabs and deltoid | **3 dead** | **3 dead** | **dead (49 / 77 / 81 %)** | **2 wins (2:54, 2:23)** |

**His numbers** (`data/enemies/stoneback.json`, `data/abilities/stoneback_*.json`): 17.7 m, health 6,200, armour 60,
poise 450; strikes 2.0-2.8 s apart, **phase 2 x0.75** (A2: x0.6); the **raging smash's windup 1.6 s** (A2: 1.4);
the smash's line from 9.5 m to 39 m, 2.3 m pulses; every other power, plate and stone as A2's.

**The shipped table**: the definition-of-done check's own run (`check.sh --build --slow --gate --people --web-tools
--require`, `test_stoneback_balance` 29 checks, 0 failures; seeds 1-3). Run alone (row 6 above) the first duels of the
process come out a little differently, as A2 found: stage 4 three dead (123.6 / 189.6 / 163.6 s), stage 5 49 / 77 /
81 % left, stage 6 two wins (2:54, 2:23) and a loss with 13.5 % left.

| Stage (health) | Seed | Outcome | Time | His blows taken | His health left | Plates broken | Reels (charges into stone) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 3 (890) | 1 / 2 / 3 | dead / dead / dead | 27.1 / 49.6 / 64.8 s | 2 / 3 / 3 | 98 / 97 / 97 % | none | 0 / 0 / 1 |
| 4 (1,085) | 1 / 2 / 3 | alive at 240 s / dead / dead | - / 155.1 / 106.2 s | 4 / 7 / 6 | 83 / 87 / 91 % | none | 0 |
| 5 (1,280) | 1 / 2 / 3 | dead / dead / dead | 367.6 / 395.1 / 359.8 s | 11 / 12 / 10 | 40 / 46 / 47 % | shoulder_l each | 1 / 1 / 1 |
| 6 (1,525) | 1 / 2 / 3 | **won / won / won** | 165.9 / 183.3 / 172.2 s | 11 / 12 / 13 | 0 / 0 / 0 | shoulder_r and back each | 1 / 2 / 0 |

In the real world (`tests/gate/test_stoneback_world.gd`) a stage-3 giant standing in his quarry's mouth is dead
16.9 s after he sights it, in two blows (a smash of 772 and a sweep of 491 against its 890).

**Where the claims stand**:

- **Stages 3-4: met** - dead in eight duels of nine (the ninth, at stage 4, alive at 240 s having taken him to 83 %),
  in two to seven of his blows, having taken 2-17 % of his health.
- **Stage 6: met at the low end** - three wins of three at 2:46, 3:03 and 2:52 in the check's run (alone: two wins at
  2:54 and 2:23, a loss with 13.5 % left). Each run broke a shoulder and his back; nine-tenths of the damage went to
  the weak points. The raging sweep (57-148 each) is what wears a stage-6 giant down.
- **Stage 5: not met by the bot.** It never wins: its best duels took him to 40-47 % over six to seven minutes. The
  measure shows why: a stage-5 giant deals 8-10 points a second to him (formation sweeps on a broken shoulder, Titan
  Stomp on his legs, a few armoured blows) against stage 6's 36 - its weapon's swing passes under his shoulder plates
  (13-16 m) at its standoff, landing on them a few times a duel, armoured; stage 6's lands dozens of times on the
  broken plates. No health keeps stage 6 near three minutes and lets stage 5 out-damage him in ten; the knobs that
  helped stage 5 (a longer pause, a smaller exponent) let stage-4 giants live (run 1: two of three alive at 240 s).
  The bot baits his charge into a rock (a reel a duel at stage 5, up to three at stage 6) but does not convert the
  reel into a broken back at stage 5. A skilled player's win at stage 5 is the owner's playtest to show; the
  follow-up is in `docs/plans/FOLLOWUPS.md` ("From A3").

## A4: Stoneback toppled - a stage-5 giant wins by breaking his legs (tag-free, the package's branch)

**The claims** (the owner's, A4): stage 3 never wins; stage 4 at most a rare win; stage 5 wins at least one duel of
three in a hard fight (roughly 4-7 minutes is fine); stage 6 wins most, in about 3-5 minutes; still deadly at
stages 3-4 - they can try his legs, but his blows kill them. The fix is a mechanic, not a number: his shin plates
break and drop him to a knee (`docs/systems/A4.md`, decision A4-1).

**Why A3's stage 5 could not win**: its swing passed under his shoulder plates (13-16 m) from its standoff; it dealt
8-10 a second against stage 6's 36. With the topple a stage-5 giant breaks a shin (2-3 m up: the swing tilts down to
it), he kneels, and his brow, shoulders and back come down to 8-11 m: within its comfortable swing.

**The tuning path** (each row the full matrix or the stage it moves, alone in a fresh process, seeds 1-3 unless
said; "5/5" counts seeds 1-5):

| Run | Change | Stage 4 | Stage 5 | Stage 6 |
| --- | --- | --- | --- | --- |
| 0 | the topple alone (shins 700 stone, 6 s down, again 450; health 6,200; A3's bot) | - | dead, 40 % left (the bot never swung during his downs: no stamina, running round to his back) | - |
| 1 | the bot's titan rules (heavies at the lowered plate, no run round, the shins struck in his recoveries) | dead 42-69 % left | 1 win of 3 (2:23) | 3 wins in 1:42-2:05 (too short) |
| 2 | health 11,500 (stage 6 toward 3 min) | dead 67-96 % | 0 wins (dies at 1:42-2:40: the raging sweep) | 3 wins in 2:52-3:50 |
| 3 | the bot backs out of his sweep as he rises; he is dazed 3 s, pause 2.4-3.2 s | dead 46-73 % | 1-2 wins of 5 | - |
| 4 | the kneel more upright (his crown 10.1 -> 11.8 m: the brow out of a stage-4 giant's comfortable swing) | dead 50-71 % | 1 win (3:35) | - |
| 5 | heavy x1.7, health 12,500 | dead 48-64 % | **5/5** in 2:13-2:39 (too easy) | 2 of 3 |
| 6 | heavy x1.5, health 13,000; again 180, immune 6 s | dead 39-86 % (5 seeds) | 2/5 | 2 of 5 (dies to the raging smash) |
| 7 | the shins' `lock_bias_m` -10: stage 6 topples him too | - | 3/5 | 5/5 in 1:45-2:34 |
| 8 | health 16,000 | dead 41-74 % | 4/5 in 3:22-4:16 | 5/5 in 2:42-3:22 |
| **9 (shipped)** | heavy x1.6 | **3 dead** | see below | see below |

**His numbers** (`data/enemies/stoneback.json`): 17.7 m, health **16,000** (A3: 6,200), armour 60, poise 450;
strikes **2.4-3.2 s** apart (A3: 2.0-2.8), phase 2 x0.75, his rage at 50 % or after **three** plates (A3: two); the
shins **breakable** (700 stone, 70 % kept while whole, x1.4 once broken, lock bias -10 m, a topple of 6 s, again
after 180 more damage), the forearms breakable (450, 60 %, x1.6, a 1.6 s stagger); `topple`: kneel 0.8 s, rise 1.2 s,
**x1.15 every blow and x1.6 a Heavy besides while he is down**, again regions `legs`, immune 6 s, dazed **3 s**
after he rises. The versus-size exponent stays 1.5; every attack's power is A3's.

**The shipped table** (the gate suite's warm process - `test_stoneback_balance` after the other Stoneback suites,
as the definition-of-done check runs it; the check's own run is under "In the check" below):

| Stage (health) | Seed | Outcome | Time | His blows taken | His health left | Downs | Plates broken |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 3 (890) | 1 / 2 / 3 | dead / dead / dead | 92.4 / 114.3 / 105.8 s | 3 / 4 / 4 | 92 / 79 / 86 % | 2 / 4 / 3 | a shin, a shoulder |
| 4 (1,085) | 1 / 2 / 3 | dead / dead / dead | 236.6 / 112.2 / 234.9 s | 6 / 3 / 6 | 48 / 73 / 46 % | 7 / 4 / 7 | a shin, a shoulder |
| 5 (1,280) | 1 / 2 / 3 | dead / dead / **won** | 166.0 / 170.0 / **201.6 s** | 9 / 7 / 9 | 43 / 3 / 0 % | 5 / 9 / 9 | a shin, the brow, both shoulders (and the other shin) |
| 6 (1,525) | 1 / 2 / 3 | **won / won / won** | 179.7 / 144.2 / 199.6 s | 6 / 3 / 5 | 0 | 8-9 | a shin, the brow, shoulders, the back |

Alone, seeds 1-5 (run 8, heavy x1.5): stage 5 won four of five in 3:22-4:16, stage 6 five of five in 2:42-3:22.

**Where the claims stand**:

- **Stage 3: met** - never wins; dead in 1:32-1:54 to three or four of his blows, having taken 8-21 % of him: it
  breaks a shin (his down is real at every size) and a shoulder when he kneels, but his charge and sweep (x3.34
  against it) end it.
- **Stage 4: met** - no win; dead in 1:52-3:57, having taken 27-54 % of him. Its downs (four to seven) are what
  keep it alive that long; his blows (x2.05) still kill it in three to six.
- **Stage 5: met, at the edge** - one win of three in the warm gate process (3:22), a loss with 3 % left, a loss with
  43 %; alone four of five. A hard fight - seven to nine of his blows taken, nine downs - but shorter than the 4-7
  minutes suggested: 3:20-4:15.
- **Stage 6: met at the low end** - three wins of three in 2:24-3:20 (alone 2:42-3:22). It now topples him too (the
  lock frames his shins first), so its fight is a stage 5's done faster.
- **The bot is the measure** (decision A4-3): its titan rules are a skilled player's (break a shin in his
  recoveries, punish the down with heavies, step out as he rises); a human who does not go for the legs will find
  stages 5 and 6 harder than A3's at 16,000 health. The owner's playtest should judge that.

**In the check** (the definition-of-done check's own run, `test_stoneback_balance` 30 checks, 0 failures): the table
above but for stage 3 seed 1, dead at 60.4 s having taken 2 % of him (one down); stage 5 won seed 3 at 3:22 and
stage 6 all three in 2:24-3:20, exactly as the warm gate run.

## B1: armour - the sets' numbers, and Stoneback's duels with and without it (tag-free, the package's branch)

**The targets** (the owner's): armour must matter but not trivialise - about 10-15 % less damage taken in a full Iron
set and 20-25 % in a full Quarry set at equal stage, with the weight's cost.

| Set (tier 1) | Armour | A physical blow | Poise | Weight: stamina recovery | Other |
| --- | --- | --- | --- | --- | --- |
| Iron (4) | 16 | **13.8 % lighter** | +21 (bonus 8) | 7: x0.92 | heavies +5 % (4 pieces) |
| Quarry (4) | 30 (26 + bonus 4) | **23.1 % lighter** | +39 (bonus 10); poise damage taken -25 % | 9: x0.88 | health +60, fire 3 % |
| Hide (3) | 6 | 5.7 % lighter | 0 | 2: x1.12 (bonus) | stamina costs -5 %, movement +5 % |
| Quarry at tier 3 | 37.8 | 27.4 % lighter | +48 | x0.88 | - |
| Iron at tier 3 | 20.8 | 17.2 % lighter | +25 | x0.92 | - |

The shares hold at every stage (the resolver keeps 100 / (100 + A): the same share of a stage-1 and a stage-6 blow,
`test_armour_rules`). With a talent's armour beside it (Stone Hide +15, the Stoneblood line +10) the shares add as armour
points: the Quarry set and Stone Hide 31 % lighter.

**Without armour: unchanged** - `tests/gate/test_stoneback_balance.gd`'s duels (seeds 1-3, the suite alone in one
process) on B1's head and on the dev head (`76645be`, the shipped 0.14.0-m14, run the same way from a clean archive)
printed the same A2_DUEL lines to the tick:

| Stage | Seed 1 | Seed 2 | Seed 3 |
| --- | --- | --- | --- |
| 3 | dead 92.4 s, him at 92 % | dead 76.1 s, 92 % | dead 59.0 s, 98 % |
| 4 | dead 270.5 s, 39 % | dead 112.2 s, 73 % | dead 234.9 s, 46 % |
| 5 | dead 166.0 s, 43 % | dead 170.0 s, 3 % | **won 201.6 s** |
| 6 | **won 179.7 s** | **won 144.2 s** | **won 199.6 s** |

**Stage 6 in the full Quarry set** (`test_stage_6_in_the_quarry_set`: he is dead by then in a real save - this is for the
next titans' tuning; each seed fought bare and then armoured in the same process, so the bare row is that process's,
not the table's above):

| Seed | Bare: time, his blows, damage taken (a blow) | Quarry set: time, his blows, damage taken (a blow) |
| --- | --- | --- |
| 1 | won 183.9 s, 5 blows, 721 (144) | won 174.5 s, 5 blows, 573 (115) |
| 2 | won 121.8 s, 2 blows, 339 (170) | won 187.9 s, 5 blows, 561 (112) |
| 3 | won 196.8 s, 4 blows, 470 (118) | won 190.8 s, 5 blows, 620 (124) |

Three wins of three either way; his blows land **about a fifth lighter** on the armour (117 against 144 a blow on
average: the 23 % less physical damage, less where the blow was a sweep the armour's poise does not change), the giant
has 60 more health (the heart-stone), and the fights run 2:55-3:11 against 2:02-3:17 bare: the bot's heavies wait a
little longer for the slower stamina (x0.88) and it takes more of his blows (five each) because it trades more
standing - it does not die. What this means for the next titans: a stage-6 giant in titan armour has about a quarter
more effective health against physical blows; a titan tuned to be a 3-5 minute fight for a bare giant stays one for an
armoured giant, a little shorter on his side and longer on the giant's.

**Not measured**: a human's fight in armour; the Hide set's stamina advantage in a long fight (the bot spends stamina by
rule, not by need); the Quarry Maul's Quarry Smash against him (the duels keep the campaign's weapon).


## B2: the Ogre King's trophies - his fight's band before and after (tag-free, the package's branch)

**The target** (the owner's): the King stays the fight a new player wins at stages 1-3; the trophies are for aimed
play. The band is **kept, not re-tuned**: no number of P11a's fight (his health 1,500, his strikes, windups,
recoveries, reach) changed; the trophies keep 25-40 % of a blow and none of its poise (decision B2-2).

**The Valley's bot batch** (`tools/run_bots.sh`, P17b's 15 runs: the four outcomes x novice seeds 1-3, each outcome
assisted, one expert; `--autoplay=2400`), on the dev head (`b00860b`, a clean archive) and on B2's head, the boss
segment read from each run's report:

| Measure | Before (`b00860b`) | After (B2) |
| --- | --- | --- |
| Runs done | 15 of 15 | 15 of 15 |
| Novice deaths at the King (14 runs, the assisted among them) | 0 of 14 | 0 of 14 |
| Novice: his damage a boss attempt, median (share of the giant's health) | 0.86 (0.70-1.06) | 0.85 (0.73-1.06) |
| Novice: the boss segment, median (raw s) | 53.2 (45.6-56.1) | 52.4 (47.6-57.5) |
| Assisted: his damage a boss attempt | 0.21-0.26 | 0.21-0.29 |
| Expert: damage, segment | 0.0, 78.1 s | 0.0, 75.3 s |
| Deaths elsewhere (a run) | 0-2 (force 2, intimidate 1) | 0-2 (the same runs) |

**The duels** (`tests/gate/test_ogre_king_fairness.gd`: the boss arena, a stage-2 giant readied as the Valley readies
it, his AI on, one attempt, 240 s):

| Duel | Seed 1 | Seed 2 | Seed 3 | Summary |
| --- | --- | --- | --- | --- |
| Novice, his trophies on | won 37.8 s, bell broken | died 45.2 s (him at 2 %), bell broken | won 40.1 s, bell broken | 2 wins, 39 s, 0.92 of its health |
| Novice, P11a's King (no plates) | won 41.0 s | died 32.3 s (him at 18 %) | died 40.7 s (him at 12 %) | 1 win, 41 s, 0.99 |
| Expert, aimed (the lock-switch's trophy, evasions) | won 172.0 s, bell | won 173.3 s, bell | won 157.4 s | 3 wins, 168 s, 0.31 |

The novice's lock frames the bell at stage 2 and breaks it (a weak point after): his trophies do not make him harder
for it, a little easier if anything. The aimed bot takes a third of the novice's damage but wins slowly: it evades
every telegraph and strikes only in his recoveries. Going round to his back for the keg (A2's rule) failed against
him - he turns on the giant faster than it gets there at half Stoneback's size (78 s of a 240 s duel spent going
round, no keg broken) - so the King's duels turn it off (`TitanDuelBot.round_to_back`), and its flank distances now
scale with a titan's height (1 for Stoneback: his duels unchanged).

**Not measured**: a human's fight; the keg and the crown in a bot's fight (no bot broke the keg: the chain to the
crown - keg, kneel, crown - is exercised by synthetic blows in `test_ogre_king_rig` and the capture tour); stage 3
against him (the Valley's fight is at stage 2).

## B3: the Rootwarden - deadly at stage 4, hard at 5, fair at 6 (tag-free, the package's branch)

**The target** (the owner's): a stage-4 giant dies to him; stage 5 is a hard fight it can win; stage 6 a fair one.
**The duels** (`tests/gate/test_rootwarden_balance.gd`): the grove test arena (his ring of trunks, four braziers
within his fire's reach), his AI on (the arena wakes him), a giant readied for the stage (`TitanDuel.prepare`) and
played by `TitanDuelBot`'s expert with the titans' rules - his knot first while it can reach it, a brazier smashed
while a wound of his is open, heavies while he kneels, out of his telegraphs and the falling trees' circles, out of
the stomp's ring. One attempt, no respawn; 480 s at stage 4, 600 s at 5 and 6.

**His numbers as shipped**: health 12,500; the lash 58, the phase-2 lash 41, the eruption 78, the snare 28 (rooted
2 s), the hurled tree 85, the stomp 72, a falling tree 25. The plates as `docs/systems/B3.md` §2.

| Stage (health) | Seed 1 | Seed 2 | Seed 3 | Summary |
| --- | --- | --- | --- | --- |
| 4 (1,085) | died 145.9 s, him at 85 % (shin_l, shoulder_l broken; 4 regrown) | died 94.2 s, him at 96 % | died 206.1 s, him at 63 % | 3 deaths of 3, 6-8 of his blows each (the lash and the stomp) |
| 5 (1,280) | won 525.4 s, 18 blows taken (knot, shin_l; a wound seared) | won 559.5 s, 19 blows | won 460.4 s, 16 blows (knot, shin_l, shoulder_l) | 3 wins in 7.7-9.3 min, phase 2 each time; his phase-2 lash the giant's worst |
| 6 (1,525) | died 252.3 s, him at 45 % (the knot only; the eruption 948 of its health) | won 388.7 s | won 412.0 s | 2 wins of 3 in 6.5-6.9 min |

**Iterations** (all at seeds 1-3; the earliest, more lethal ones were not logged in detail):

| His numbers | Stage 4 | Stage 5 | Stage 6 |
| --- | --- | --- | --- |
| health 12,500; lash 50, stomp 60, eruption 70, phase-2 lash 40 | 2 deaths; seed 3 alive at 480 s, him at 5 % (a win in reach) | 3 wins, 413-519 s | 3 wins, 320-342 s |
| lash 58, stomp 72, eruption 78, phase-2 lash 46 | 3 deaths (him at 63-96 %) | 1 win, at 584.8 s (near the limit) | 2 wins of 3 |
| phase-2 lash 41 (shipped) | 3 deaths (63-96 %) | 3 wins, 460-560 s | 2 wins of 3 |

The bot's fire rule hits the brazier with a heavy (its light passes over a brazier's bowl).

**Determinism**: the same seed fights the same first minute tick for tick (every hit, the plates' wounds, his
sequence, the fire); seed 5 differs from seed 2.

**Not measured**: a human's fight (the bot's expert reads every telegraph; a human may find the snare and the
eruption harder); the world fight in his grove (the duels are on the test arena's flat floor: the grove's trunks, the
pool and the dead trees are not in it); stages above 6. Stage 6 lost seed 1 while stage 5 won it: that duel broke
only his knot (no shin, so no topple) and took 948 of its health from the eruption - the bot's dodge of the line at the
larger giant's size, not a harder fight; it is recorded as it fell.

## B4: the milestone B gate - the King's aim fixed, the Rootwarden in his real grove (tag-free, the package's branch)

**The Ogre King** (decision B4-2: a swing locked on a trophy lands on it; no number of his changed). His duels
(`tests/titans/test_ogre_king_fairness.gd`, stage 2, one attempt, 240 s) before (the dev head `61d2b8a`) and after:

| Duel | Seed 1 | Seed 2 | Seed 3 | Summary |
| --- | --- | --- | --- | --- |
| Novice, his trophies on (before) | won 37.8 s, bell | died 45.2 s (him at 2 %), bell | won 40.1 s, bell | 2 wins, 39 s, 0.92 of its health |
| Novice, his trophies on (after) | won 40.9 s, bell | died 40.8 s (him at 12 %), bell | won 42.1 s, bell | 2 wins, 41.5 s, 0.88 |
| Novice, P11a's King (no plates; unchanged) | won 41.0 s | died 32.3 s (18 %) | died 40.7 s (12 %) | 1 win, 41 s, 0.99 |
| Expert, aimed (before) | won 172.0 s, bell | won 173.3 s, bell | won 157.4 s | 3 wins, 168 s, 0.31 |
| Expert, aimed (after) | won 145.3 s, bell | won 107.8 s, bell | won 123.5 s, bell | 3 wins, 126 s, 0.24 |

B2's band holds (the novice wins as often with his trophies as without, in a like time); aimed play is rewarded more
(its blows on the bell land on the bell). **The keg in a real fight** (`tests/titans/test_ogre_king_keg.gd`): the
stage-3 expert going round to his back in his openings with the keg as its plate breaks it from behind at 119.0 s
(seed 2) and he drops to his knee; the King left at 9 %. In scratch runs of the same bot at seeds 1-3 the stage-2
giant broke no keg (it seldom got behind him: his turn), the stage-3 one broke it in one duel of three: the keg is a stage-3 giant's
chance, as his keg's height (5.1 m, above a stage-2 giant's comfortable swing) says.

**The Rootwarden in his real grove** (`tests/titans/test_rootwarden_grove_duels.gd`; decision B4-4): the world
(deterministic streaming), the woodfolk's call set, the giant entering his hollow from the root arch's side, the same
expert bot as B3's duels; one attempt. Seeds 2 and 3 were run once by hand for this table (the suite runs seed 1).

| Stage | Seed 1 | Seed 2 | Seed 3 | On the arena floor (B3) |
| --- | --- | --- | --- | --- |
| 5 (1,280) | died 253.4 s, him at 73 % (knot, shin_l, shoulder_l; 616 of its health from the eruption) | died 311.9 s, 75 % | died 226.6 s, 69 % | 3 wins, 460-560 s (the eruption never landed) |
| 6 (1,525) | won 379.2 s | won 351.2 s | won 340.3 s | 2 wins of 3, 389-412 s |

Each suite run alone; in the titans' tier (after the King's and the arena's duels, as `check.sh` runs it) seed 1 gives
stage 5 alive at the 480 s limit with him at 18 % (the eruption 884 of its damage) and stage 6 won at 403.3 s - the
suites' order leaks into the titans' fights (B4.md G11) - but at stage 5 no seed wins either way.
He never left his territory (farthest 18-50 m from his grove's centre), never sank into the ground, nor did the
giant; the grove's braziers and resin pots were found (2-5 fires a duel). At stage 5 the giant deals about half the
damage a second it dealt on the floor and the eruption, which it always dodged there, lands. Not tuned.

**Unchanged**: the Rootwarden's arena duels (B3's table exactly, seeds 1-3 at stages 4-6). **Stoneback's**, run alone,
are A5's and B1's exactly (stage 3 dead at 92.4 / 76.1 / 59.0 s; stage 4 at 270.5 / 112.2 / 234.9 s; stage 5 seed 3 won
at 201.6 s; stage 6 won 179.7 / 144.2 / 199.6 s; in the Quarry set 174.5 / 187.9 / 190.8 s against 183.9 / 121.8 /
196.8 s bare). Run after the King's duels - as the titans' tier runs them, and on the dev head alike - stage 3 dies at
61.1-94.1 / 60.2-129.5 / 53.6-59.0 s and stage 4 seed 1 at 143.6 s (him at 78 %), the rest unchanged: an earlier
titan fight's state leaks into his (B4.md G11, FOLLOWUPS); the outcomes (no win at stages 3 and 4) are the same.

## B5: the gate's fix-up - every duel from one start, the Rootwarden in his real grove, the Valley after the aim fix (tag-free, the package's branch)

**The duels' start** (decision B5-1; `docs/systems/B5.md` §1): before B5 a duel waited for its whole second of Sim's
clock after its level was loaded, so its first tick depended on how long the earlier suites had run (Stoneback hunted
the giant for 0-59 ticks before the duel began) and the grove's duel never fixed its tick phase or reseeded Sim; and
every duel shared one physics space with the fights before it, whose freed bodies left its broadphase in another order
(a slide along a trunk a rounding apart, grown over minutes into another fight). Every titan duel now starts with
`TestWait.duel_start`, in its own physics space (`TestWait.duel_host`): **each suite gives the same numbers alone and
in the titans' tier**, those of a process's first duel (the check's run below against each suite run alone). Every
number recorded before B5 for Stoneback was one draw of that start; the tables below are the new truth.

**The Ogre King** (no number of his changed): his duels are B4's exactly, alone and in the tier - the novice with his
trophies won 40.9 s / died 40.8 s (him at 12 %) / won 42.1 s (2 wins, 0.88 of its health), P11a's King 41.0 s / died
32.3 s / died 40.7 s (1 win), the aimed expert 145.3 / 107.8 / 123.5 s (3 wins, 0.24); his keg broken from behind at
119.0 s and he kneels. (He waits for his arena to engage: the start's ticks never moved him.)

**Stoneback** (`tests/titans/test_stoneback_balance.gd`; decision B5-5): from the fixed start, with A5's numbers, his
stage-5 duels died at seeds 1-3 (116.6-189.9 s, him at 56 / 3 / 13 %) - A4's "wins at least one of three" had held on
one draw of the old start. Two changes: his smash's root ball strikes as wide as its line is telegraphed (impact
2.75 m, was 4.5: decision B5-3, the fault the Rootwarden's eruption had) - alone it did not bring a win (him at 56 /
3 / 13 % again) - and his health **16,000 -> 13,000** (15,000: 53 / 32 / 7 %; 14,000: 50 / 8 / 0.5 %).

| Stage (health) | Seed 1 | Seed 2 | Seed 3 | Seeds 4, 5 (by hand) | Before B5 (alone, A5) |
| --- | --- | --- | --- | --- | --- |
| 3 (890) | died 60.0 s, him at 98 % | died 60.2 s, 98 % | died 60.3 s, 98 % | - | died 92.4 / 76.1 / 59.0 s |
| 4 (1,085) | died 135.7 s, 74 % | died 182.3 s, 58 % | died 107.9 s, 92 % | died 72.2 s (92 %), 255.6 s (29 %) | died 270.5 / 112.2 / 234.9 s |
| 5 (1,280) | died 98.6 s, 46 % | **won 128.3 s** (5 blows taken) | **won 154.2 s** (6) | won 164.3 s; died 106.1 s (46 %) | seed 3 won 201.6 s |
| 6 (1,525) | won 147.6 s | won 132.5 s | won 137.6 s | - | won 179.7 / 144.2 / 199.6 s |
| 6 in the Quarry set | won 117.8 s (114 a blow) | won 173.2 s (85) | won 312.2 s (97) | - | 174.5 / 187.9 / 190.8 s |

Stage 3 never wins, stage 4 never wins (five deaths), stage 5 wins two of three (three of five) in 2:08-2:44 taking
five or six of his blows, stage 6 wins all three in 2:12-2:28 - **under A4's "about three to five minutes"** (the test's
100-330 s holds; FOLLOWUPS) - and the Quarry set takes less of a blow than bare (99 against 147 on average).

**The Rootwarden in his real grove** (decisions B5-2..B5-5; `docs/systems/B5.md` §2). How the grove's stage-5 duels
moved, each step on top of the one before (the grove's duel as `tests/titans/test_rootwarden_grove_duels.gd` fights it,
seeds 1-3, 600 s; "him" his health left):

| Step | Seed 1 | Seed 2 | Seed 3 | The giant's wall contacts |
| --- | --- | --- | --- | --- |
| B4 (the old start; alone) | died 253.4 s, him at 73 % | died 311.9 s, 75 % | died 226.6 s, 69 % | - |
| The duel's start fixed (G11) | **won 575.7 s** | died 217.6 s, 68 % | alive at 600 s, 5 % | 8-10 % of the time |
| The grove made fair (dead trees, south trunks), the bot's open-way evasions, the eruption's burst inside its telegraph | died 345.8 s, 27 % | died 168.7 s, 96 % | **won 545.9 s** | 2-3 % |
| The bot's lock-switch pick kept | died 432.6 s, 5 % | **won 479.2 s** | died 328.6 s, 43 % | 3-5 % |
| **His health 11,500, the phase-1 lash 66 (shipped)** | **won 402.3 s** (14 blows taken) | **won 450.3 s** (14) | died 328.6 s, him at 38 % | 3-5 % |

(The second seed of the third step: its lock flicked between his shins and his broken knot - 113 damage on the shins in
168 s, neither broken - which the fourth step answered.)

**His shipped table** (health 11,500; the lash 66, the phase-2 lash 41, the eruption 78 with its first burst 3.25 m,
the snare 28, the hurled tree 85, the stomp 72, a falling tree 25):

| Stage | Seed 1 | Seed 2 | Seed 3 | Summary |
| --- | --- | --- | --- | --- |
| 4, grove (by hand) | alive at 600 s, him at 96 % (a stand-off: 3 of his blows) | died 305.9 s, 45 % | died 209.1 s, 60 % | 2 deaths, no win |
| 4, arena | died 289.7 s, him at 47 % | died 273.6 s, 48 % | died 325.7 s, 44 % | 3 deaths of 3 (his lash 1,309-1,536 of the 1,085) |
| 5, grove | **won 402.3 s** | **won 450.3 s** | died 328.6 s, 38 % (the eruption 1,044) | **2 wins of 3, 6.7-7.5 min** |
| 5, arena | died 374.1 s, him at 31 % | won 474.2 s | won 472.3 s | 2 wins of 3, 7.9 min |
| 6, grove | won 322.1 s | won 351.2 s | won 258.9 s | **3 wins of 3, 4.3-5.9 min** |
| 6, arena | won 325.2 s | won 307.2 s | won 341.9 s | 3 wins of 3, 5.1-5.7 min |

The grove's seed-1 duels are the titans' tier's (`test_rootwarden_grove_duels`); seeds 2 and 3 and stage 4 in the grove
were run by hand with the same setup; the arena's are `test_rootwarden_balance`. B3's arena (before B5): stage 4
died 3 of 3 (63-96 %), stage 5 won 3 in 7.7-9.3 min, stage 6 won 2 of 3. **B3's oddity** (stage 6 lost seed 1, which
stage 5 won): that duel's giant, larger, backed into the braziers stepping off the eruption's line (two of its four eruption hits
came while it stood against one: 43-54 % of the 2.5 s before them; the eruption took 948 of its health) and its lock kept going back to his
broken knot, so it never toppled him; with the open-way evasions it wins (396.5 s before the tuning, 325.2 s after).

**The Valley's bot batch after the King's aim fix** (decision B4-2 changed where a swing locked on his trophy lands;
B2's batch was not re-run then): `tools/run_bots.sh` on B5's final Valley code (`--tag=b5_valley`, 2 at once, the
default `--autoplay=2400`), P17b's 15 runs as B2 counted them - the four outcomes x novice seeds 1-3, `help_cache` and
`force` novice seed 1 assisted, `help_cache` expert seed 1 - read with `tools/bot_report.py`'s run rows:

| Measure | B2 before (`b00860b`) | B2 after | B5 (the aim fix, B5's code) |
| --- | --- | --- | --- |
| Runs done | 15 of 15 | 15 of 15 | 15 of 15 (0 errors) |
| Novice deaths at the King (14 runs, the assisted among them) | 0 of 14 | 0 of 14 | **0 of 14** |
| Novice: his damage a boss attempt, median (share of the giant's health) | 0.86 (0.70-1.06) | 0.85 (0.73-1.06) | **0.91 (0.60-1.09)** |
| Novice: the boss segment, median (raw s) | 53.2 (45.6-56.1) | 52.4 (47.6-57.5) | **52.9 (46.2-61.4)** |
| Assisted: his damage a boss attempt | 0.21-0.26 | 0.21-0.29 | 0.23-0.24 |
| Expert: damage, segment | 0.0, 78.1 s | 0.0, 75.3 s | 0.0, 80.5 s |
| Deaths elsewhere (a run) | 0-2 (force 2, intimidate 1) | 0-2 (the same runs) | 0-2 (force seed 1: 2 in the ruins; intimidate seed 1: 1) |

**The band holds** - no novice dies to him, his fight takes as long, and his damage a boss attempt is 0.06 higher at the
median, inside the spread every batch has had (0.60-1.09 here, 0.70-1.06 and 0.73-1.06 before). The direction is the
aim fix's: a novice whose lock frames his bell now strikes the bell (a trophy keeps 25-40 % of a blow) until it breaks,
where before many of those swings struck his torso whole - though the stage-2 duels moved the other way (B4: 0.88 of
the novice's health against 0.92 before). Not moved against a new player: nothing was changed for it.

**In the check** (the definition-of-done run on the final code, the titans' tier as its own process after every other
tier: 6 suites, 164 checks, 0 failures, 691.4 s): every one of its 39 duel lines is identical to the same suite run
alone - the suites' numbers above are both.

## C1: the colossi (stages 7-8) and act two's XP (tag-free, the package's branch)

**Act one is not rebalanced** (decision C1-13): no act-one number moved. Its guaranteed XP gives level 12 at the
Stone Throne (`test_main_thread_combinations`); the world bot's campaign runs reached it at 14-16.

**Act two's XP before stage 8** (`tests/unit/test_c1_xp_budget.gd`, from the shipped data):

| Source | XP |
| --- | --- |
| `quest.act_two_main` to the trials (the council 100, the Breach 200, stage 7 300, the trials 200) | 800 |
| `quest.rim_colossus` (the stride, the engines, the Steps, Maera) | 550 |
| Maera's thanks | 150 |
| The Hoarfell's discoveries (the region 120 and nine POIs) | 630 |
| **Total** | **2,130** |
| Levels 13 to 15 need | 1,450 |

The thread's floors (`xp_floor_level`) lift a giant that arrives under-levelled: the Breach to level 13 (stage 7's),
the trials to 15 (stage 8's). A giant that ended act one at level 12 grows without grinding; one at 16 loses nothing.
Levels 16-20 are left to milestones D-F (the track's cap stays 20).

**The colossi's profiles** continue stage 6's curve by the body scale (6.5, 8.0): health +1,000 / +1,250, stamina +60
/ +70, reach 17.1 / 21.0 m, walk 8.6 / 9.1 m/s, lock range 95 / 110 m.

**Damage** (decision C1-4): the size multiplier's power law runs on past 28 m with its cap at 3.1 (was 2.5, reached at
28 m so stages 8-10 would have hit alike): stage 6 x2.05 (unchanged), 7 x2.32, 8 x2.55 (9 x2.78, 10 x3.02).

**Awe** (`awe_tiers`): soldiers, archers, pikemen, shieldmen, mages and bannermen break before a giant 13 times their
height (-200 morale: stage 7 is 13.2 x a 1.8 m man); crews and riders `awe_ratio` 13; Corvane's iron guard at 14.5
(-140: stage 8). Stages 1-6 untouched (stage 6 is 10.5 x).

**The new abilities**: Colossus Stride (stage 7: a vault 1.3 heights over anything up to half the height; its
landing pulse 0.6 x reach, knockback, no damage scaling beyond the size multiplier); Shattering Tread (stage 7, L13:
eight pulses along 48 m, poise 70, Siege), Mountain Hurl (stage 8, L15: to 100 m, splash 10 m, Siege), Worldshaking
Roar (stage 8, L15: 60 m, -100 morale, slow 40 % for 6 s). Their damage was not tuned against a fight: the Hoarfell's
encounters (rimkin, the Rimward, trolls, dire wolves) die to a stage-7 giant as act one's die to stage 6; the bots'
act-two runs measured the climb (the Breach in 44.8 s at stage 6), not the fights' bands.

## C2: the Broken Warden - deadly at stage 4, hard at 5, fair at 6 (tag-free, the package's branch)

**The target** (the owner's): a stage-4 giant dies to him; stage 5 wins about two duels of three in roughly three to
six minutes; stage 6 wins all three. **The duels** (`tests/titans/test_bastion_balance.gd`): the yard test arena
(`scenes/test/bastion_test.tscn`: a ring of rock, his keep's two wall pieces and gatehouse, the two crumbling towers
behind him), his AI on (the arena wakes him), a giant readied for the stage (`TitanDuel.prepare`) and played by
`TitanDuelBot`'s expert with the titans' rules and C2's two (the guard: heavies into it when the meter is nearly full,
else off his shield side and round to his back and broken right side; the tower: a crumbling tower within his
rubble's reach smashed), `see_obstacles` on. One attempt, no respawn; 600 s at every stage.

**His numbers as shipped**: health 9,000, poise 520; the bash 44, the hammer 64, the sweep 48, the charge 68, the stomp
55, the two-handed smash 78 and sweep 50. The shield 5,200 stone (92 % kept); the guard's arc 150 degrees turned 30 to
his left, top 17 m, meter 150 (a heavy x2.2, a light x0.35, an ability x1.2), open 5 s, stagger 3.2 s, the meter
draining 8 a second after 10 s; rubble 18 m, stagger 3.6 s, poise x1.4 for 12 s. The plates as `docs/systems/C2.md` §3.

| Stage | Seed 1 | Seed 2 | Seed 3 | Summary |
| --- | --- | --- | --- | --- |
| 4 | died 180.5 s, him at 97 % (15 blows caught by the guard, 1 guard break, 1 tower on him) | died 218.0 s, him at 98 % | died 174.8 s, him at 98 % | 3 deaths of 3, 7-10 of his blows each (the charge and the bash the worst); no plate broken |
| 5 | won 298.2 s, 8 blows taken (pauldron, greave, portcullis, shield, helm; 4 topples, 1 tower) | died 294.4 s, him at 6 % (13 blows; phase 2) | won 260.1 s, 13 blows (pauldron, greave, helm, shield) | 2 wins of 3 in 4.3-5.0 min, phase 2 each time; the loss within a blow or two of a win |
| 6 | won 192.4 s, 11 blows | won 212.9 s, 10 blows | won 182.3 s, 8 blows | 3 wins of 3 in 3.0-3.5 min |

**Iterations** (seeds 1-3; the earliest, guard-proof ones were not logged in detail):

| His numbers | Stage 4 | Stage 5 | Stage 6 |
| --- | --- | --- | --- |
| health 9,000; guard meter 260, then 200; heavy x1.6 (not logged in full) | deaths; the guard hardly ever broken | the bot never broke the guard (it wins by going round him) | not logged |
| meter 150, heavy x2.2, regen after 10 s at 8 a second; rubble 16 m | 3 deaths (118-146 s; one duel with 3 guard breaks) | 2 wins of 3 (246, 313 s); seed 2 died at 84 s, him at 83 % | 3 wins, 196-237 s |
| rubble 18 m (shipped: the keep's east tower was 16.4 m from his post) | 3 deaths (175-218 s) | 2 wins of 3 (260, 298 s); seed 2 died at 294 s, him at 6 % | 3 wins, 182-213 s |

**Determinism**: the same seed fights the same first minute tick for tick (every hit, the guard's meter, the plates,
his sequence); seed 5 differs from seed 2.

**The other titans**: C2 touched shared code (`PlateSet.prepare`/`absorb` for a guard, `TitanEnemy`'s step,
`TitanDuelBot`'s rules, `BotCombat.prefer_heavy`); none of it acts without a guard plate, a rubble block or a disarm
effect, and none of Stoneback's, the Ogre King's or the Rootwarden's records has one. Their duels (the titans' tier)
were run again (the titans' tier in C2's check): every duel of theirs ends at the same second as B5 logged it -
Stoneback's stages 3-6 (60.0-60.3, 135.7 / 182.3 / 107.9, 98.6 / won 128.3 / won 154.2, won 147.6 / 132.5 / 137.6 s, and
in the Quarry set 117.8 / 173.2 / 312.2 s), the Ogre King's (40.9 / 40.8 / 42.1 s; the aimed expert 145.3 / 107.8 /
123.5 s) and the Rootwarden's in his arena (stage 4 died 289.7 / 273.6 / 325.7 s, stage 5 died 374.1, won 474.2 / 472.3,
stage 6 won 325.2 / 307.2 / 341.9 s) and grove (its suite's checks all hold).

**Not measured**: a human's fight (the bot reads every telegraph and goes round him; a human may stand and hit the
shield, which is what the guard's meter is for); the world fight at the keep (the duels are on the yard arena's flat
floor); stages above 6. The bot breaks his guard almost only at stage 4: at 5 and 6 it is round him before the meter
fills (FOLLOWUPS "From C2").


## D1: the Frostbound Titan - deadly at stage 6, hard at 7, beatable at 8 (tag-free, the package's branch)

**The target** (the brief's): he reliably kills a stage-6 giant, is hard but fair at stage 7, beatable at stage 8.
**The duels** (`tests/titans/test_frostbound_balance.gd`): the frozen tarn test arena (`scenes/test/frostbound_test.tscn`:
70 m of ice in a ring of rock, two lit balefires on its shore, seracs), his AI on (the arena wakes him), a giant readied
for the stage (`TitanDuel.prepare`) and played by `TitanDuelBot`'s expert with the titans' rules and D1's cold rules
(a heavy to shatter a freeze; to a fire at 60 % rime until 12 %; out of open water), `see_obstacles` on. One attempt,
no respawn; 600 s at every stage. Seeds 1-3.

**His numbers as shipped**: health 14,000, poise 700; the rake 60, the fist 85 (34 x 9 m line), the breath power 5 with
rime 13, the stamp 65, the sweep 72, the hurl 95, the nova 75; phase 2 at 65 % (aura 30 m, 3 rime a second), phase 3 at
28 % (36 m, 3.5 a second), no aura while he is down; the ice's down 4.5 s, cooldown 20 s. The giant's rime factor by
stage: 6 x1.5, 7 x0.85, 8 x0.55.

| Stage | Seed 1 | Seed 2 | Seed 3 | Summary |
| --- | --- | --- | --- | --- |
| 6 | died 103.2 s, him at 75 % (27 blows taken, 4 freezes, 4 falls through the ice; crown broken) | died 242.2 s, him at 39 % (62 blows, 10 freezes, 9 falls; phase 2) | died 230.9 s, him at 36 % (50 blows, 8 freezes, 7 falls; phase 2) | 3 deaths of 3; never under a third of his health |
| 7 | died 258.9 s, him at 29 % (52 blows, 8 freezes, 7 falls; phase 2) | won 188.2 s (32 blows, 3 freezes, 6 falls; crown and greave) | won 283.8 s (40 blows, 7 freezes, 9 falls) | 2 wins of 3 in 3.1-4.7 min; the loss with him under a third |
| 8 | won 385.7 s (60 blows, 11 freezes, 12 falls) | won 150.1 s (9 blows, 1 freeze, 6 falls) | won 247.4 s (31 blows, 5 freezes, 10 falls) | 3 wins of 3 in 2.5-6.4 min, phase 3 each time |

Every duel had the rime at 100 at least once; the bot thawed at a balefire 1-11 times a duel. Most of his damage is the
breath's and the rake's at stage 6-7; the falls through the ice give the bot most of its crown damage (the crown's weak
x2.2 in reach while he kneels).

**Iterations** (seeds 1-3; condensed):

| His numbers | Stage 6 | Stage 7 | Stage 8 |
| --- | --- | --- | --- |
| health 16,000, breath power 9, rake 70, fist 95, wading 9 a second (the early rounds, not logged in full) | deaths | deaths (frozen in the water) | not logged in full |
| health 14,000, breath 5, rake 60, fist 85, factors 7: 0.85 and 8: 0.55, wading 3.5 | 3 deaths | 2 wins of 3 (200, 218 s) | 3 wins (190-217 s) |
| the aura applied while he was down (a test's change to the aura's guard) | 3 deaths | 3 deaths (him at 7-27 %) | 3 wins |
| shipped: no aura while he is down | 3 deaths (him at 36-75 %) | 2 wins of 3 | 3 wins |

**Determinism**: the same seed fights the same fight tick for tick (`test_a_seeded_duel_repeats`); another seed
another. `test_stoneback_seeded.gd` repeats his seeded first minute.

**The other titans**: D1 touched shared code only behind his record's keys (`ice`, `wake_action`, a phase's
`cold_aura`, the breath's hit shape) and the duel bot's cold rule (acts only with rime on the giant); the titans' tier
runs their duels again in the package's final check.

**Not measured**: a person's fight (the bot reads every telegraph, shatters every freeze at once and walks to a fire on
a rule); the world's tarn (66 m of ice, his home 22 m north of its middle, rising ground to its north) - the duels are
on the arena's 70 m of flat ice; a fight without the balefires (no lead).

## D2: the Stormcaller - deadly at stage 7, beatable at 8, outgrown at the stage-9 numbers (tag-free, the package's branch)

**The target** (the brief's): a stage-7 giant mostly dies, a stage-8 giant wins more often than it loses, a giant with
stage-9 numbers clearly wins. **The duels** (`tests/titans/test_stormcaller_balance.gd`): the Stormstair test arena
(`scenes/test/stormcaller_test.tscn`: three pools 6, 2.2 and 1.6 m deep on a flat floor, dry ground between them), his
AI on (the arena wakes him), a giant readied for the stage (`TitanDuel.prepare`; stage 9: `TitanDuel.prepare_stage9`, a
test profile only - stage 8's lengths x116/96, the Rimforged club, level 17; the game has no stage 9) and played by
`TitanDuelBot`'s expert with the titans' rules and D2's storm rules (out of the water to the nearest dry ground clear of
the bolts' circles on every warning; lure him into the deep pool and wait for his own bolt to ground him; no sprinting
in water), `see_obstacles` on. One attempt, no respawn; 600 s. Seeds 1-3.

**His numbers as shipped**: health 10,000, poise 800, armour 75; the slam 46, the sweep 36, the gust 10 (knockback 28/36
by size), the stamp 46, the bolt 18 (6 m, telegraph 2.0 s, the call's first bolt led 0.3 s), the shock 20 (x the wet
share's square law, at most 1.6); blows against a smaller giant scaled by size (exponent 2.0); phase 2 at 62 % (roar:
six bolts 26 m round him; the chain: seven bolts toward the giant), phase 3 at 28 % (a bolt on the giant every 8 s, the
ring of ten bolts 20 m round him); grounded 4.5 s when his own bolt strikes water within 32 m while he stands 3 m deep,
then not for 16 s.

| Stage | Seed 1 | Seed 2 | Seed 3 | Summary |
| --- | --- | --- | --- | --- |
| 7 | died 237.8 s, him at 15 % (27 blows, 10 shocks for 595; grounded 6 x; crown and greave broken) | died 228.0 s, him at 20 % (29 blows, 18 shocks for 1,107; grounded 6 x) | died 217.5 s, him at 33 % (20 blows, 6 shocks; phase 2) | 3 deaths of 3; the shock and his bolts half the damage taken |
| 8 | died 208.4 s, him at 17 % (39 blows, 17 shocks for 714; grounded 6 x) | won 206.1 s (25 blows, 11 shocks; 1,539 of 2,065 taken) | won 261.4 s (35 blows, 9 shocks; 1,630 taken) | 2 wins of 3 in 3.4-4.4 min; the loss with him under a fifth |
| 9 (profile) | won 223.4 s (50 blows, 23 shocks; 1,654 of 2,360 taken) | won 144.1 s (19 blows, 4 shocks; 834 taken) | won 233.5 s (41 blows, 17 shocks; 1,275 taken) | 3 wins of 3, never under 30 % health |

Every duel reached phase 3 but one (stage 7, seed 3). The bot broke his crown and left greave in every duel (the
greave's topple and the grounding put the crown in reach); the bell and the lodestone were struck but not broken. The
giant's wet share in his fights: 36-61 % of the time in water. His grounding: 3-6 times a duel.

**Iterations** (seeds 1-3):

| His numbers | Stage 7 | Stage 8 | Stage 9 profile |
| --- | --- | --- | --- |
| r3: health 12,500, blows not scaled by size | 3 deaths (him at 25-46 %) | 3 deaths (him at 7-28 %) | 2 wins of 3 |
| r4: health 11,000, blows scaled by size (exponent 2.0) | 3 deaths (him at 37-60 %) | 3 deaths (him at 4-39 %) | 3 wins |
| shipped (r5): health 10,000, the bot's storm rules (out of the water on the warning, the lure) | 3 deaths (him at 15-33 %) | 2 wins of 3 | 3 wins |

**In his real pools** (`tests/titans/test_d2_world.gd`, one duel, stage 8, seed 1, the world's Stormstair; printed as
`D2_WORLD`, the final check's run): **lost** - the giant died at 155.0 s with him at 5.5 % (45 blows taken; 42 bolts
called, 32 of them on water; 27 shocks for 790; he was grounded 4 times; crown and greave broken). Before his ring and
chain bolts were laid on the ground under them (they had lain at his feet's height, so those that fell on the pools
below his shore found no water) the same duel was won in 242.2 s (1,263 of 2,065 taken, 15 shocks): his real pools
lie below his shore, so more of his bolts reach water there than on the flat test arena. He stayed in his territory
(71.9 m from its middle at most) and neither he nor the giant sank into the ground.

**Determinism**: the same seed fights the same fight (`test_a_seeded_duel_repeats`).

**The other titans**: D2 touched shared code only behind his record's keys (`storm`, the `titan_bolts` hit shape, a
hazard's own action) and the duel bot's storm rules (they act only near a storm titan); the titans' tier runs their
duels again in the package's final check.

**Not measured**: a person's fight (the bot reads every circle and walks out of the water at once); the stage-8 loss's
margin (him at 17 %) says a slower player will lose more often.

## D3: stage 9 - the titans outgrown, the Stormcaller in his real pools, level 17 (tag-free, the package's branch)

**Stage 9's numbers** (`growth_09`, decision D3-1): 35.36 m, level 17, health +1,500, stamina +80, reach 25.4 m, walk
9.6 m/s, the size multiplier x2.78 (C1-4's curve), the rime taken x0.45 (D1's table), the storm's wet share in the
Bellmere 6 / 35.36 = 0.17 (the shock x0.46 of its reference: stage 8's 0.67). The duels' stage 9 is now the growth
track's own (D2's stand-in profile, stage 8's lengths x116/96, is gone) with the greatforged club (x1.61).

**The Stormcaller on his test arena at stage 9** (`tests/titans/test_stormcaller_balance.gd`, the real profile; stages
7-8 unchanged from D2's table):

| Stage | Seed 1 | Seed 2 | Seed 3 | Summary |
| --- | --- | --- | --- | --- |
| 9 (D2's stand-in, for the record) | won 223.4 s | won 144.1 s | won 233.5 s | 3 of 3 |
| 9 (growth.09) | won 164.7 s (36 blows, 17 shocks; 1,267 of 2,360 taken) | won 105.7 s (22 blows; 845 taken) | won 144.7 s (29 blows; 1,176 taken) | 3 wins of 3, faster than stage 8's, never under 46 % |

**The Stormcaller in his real pools** (`tests/titans/test_d3_titans.gd`, the world's Stormstair, the bot climbing in from
the lower terraces as D2's world duel; seed 1 at stage 8 is D2's own `D2_WORLD` duel, the rest `--d3-duel` probes; the
titans' tier runs stage 9 seed 1):

| Stage | Seed 1 | Seed 2 | Seed 3 | Summary |
| --- | --- | --- | --- | --- |
| 7 | died 177.0 s, him at 4.0 % | died 163.7 s, him at 10.9 % | died 171.6 s, him at 25.1 % | 3 deaths of 3 |
| 8 | died 155.0 s, him at 5.5 % (27 shocks; D2's) | won 203.5 s (giant at 17 % at worst) | won 218.0 s (21 % at worst) | 2 wins of 3 |
| 9 | won 108.3 s (59 % at worst) | won 103.0 s (74 %) | won 130.8 s (75 %) | 3 wins of 3 |

**No number changed** (decision D3-9): over three seeds a stage his real pools hold the intended curve - a stage-7 giant
mostly dies, a stage-8 giant wins more often than not, a stage-9 giant clearly wins. D2's one world duel (stage 8, seed 1)
was the losing seed, not the real arena's whole story. The margins are close at stages 7-8 (him at 4-11 % in two stage-7
deaths, at 5.5 % in the stage-8 loss): FOLLOWUPS "From D3".

**The Frostbound at stage 9** (`tests/titans/test_d3_titans.gd`, his tarn test arena, D1's duel):

| Stage | Seed 1 | Seed 2 | Seed 3 |
| --- | --- | --- | --- |
| 9 | won 140.8 s (11 blows, no freeze; 82 % at worst) | won 277.6 s (52 blows, 6 freezes; 34 % at worst) | won 167.7 s (34 blows, 2 freezes; 46 % at worst) |

**XP to level 17** (`tests/integration/test_d3_growth.gd`, from the shipped data; decision D3-6, C1-13's way: floors, not a
rebalance). The guaranteed path from the trials' floor (level 15, 5,950 XP): the Frostbound's quest +720 -> level 15;
his kill +3,600 -> **level 19**; Maera's words +200 -> 20 (the cap); everything after adds nothing. So level 17 comes at
the Frostbound's fall with no grind, and the Stormcaller's slay stage floors it besides (`xp_floor_level` 17). The
titans' XP takes the guaranteed path to the cap by the Stormcaller's fall: milestones E-F's levels have no XP room left
(FOLLOWUPS "From D3"; the curve is milestone F's). Not measured with the world bot (it does not fight the titans).

**The awe** (decision D3-4): a troll breaks at 6.2 x its height (stage 9 is 6.4 x, stage 8 5.3 x), an ogre or a whelp at
10 x (10.4 / 8.6), a rimkin at 2.1 x (2.14 / 1.77), a dire wolf at 19 x (19.6 / 16.3), a wolf at 38 x (39.3 / 32.5),
the iron guard at 18 x (18.6 / 15.4): before a stage-9 giant each flees on sight and routs (its flight ends in no
formation: `rout_after_s`, 20 s, without a leader); before a stage-8 giant nothing changes.

Three wins of three in 2.3-4.6 min (stage 8's D1 table: 2.5-6.4 min), never under a third of his health; the cold still
takes hold (up to six freezes in seed 2): the rime factor at stage 9 is 0.45, not none.

## Dgate: the colossus levels' XP; the titans re-run at the gate (tag-free, the package's branch)

**The XP curve** (decision DG-1; `tests/integration/test_d3_growth.gd`, from the shipped data). Levels 1-15 keep the
spec's 100 + 50 x (L - 1) (level 15 at 5,950 XP); from 15 the colossus levels cost 2,500, 4,000, 6,000, 7,500 and 9,000.
No XP reward changed. Cumulative XP to reach a level:

| Level | 15 | 16 | 17 | 18 | 19 | 20 |
| --- | --- | --- | --- | --- | --- | --- |
| Before | 5,950 | 6,750 | 7,600 | 8,500 | 9,450 | 10,450 |
| After | 5,950 | 8,450 | 12,450 | 18,450 | 25,950 | 34,950 |

The guaranteed path, level by content (D3's path: the trials' floor, then each step in order):

| Content | XP | Total | Level before | Level after |
| --- | --- | --- | --- | --- |
| the trials' floor (act two's thread) | - | 5,950 | 15 | 15 |
| the Rimeglass found | +80 | 6,030 | 15 | 15 |
| the Frostbound's quest, reached | +120 | 6,150 | 15 | 15 |
| the Frostbound slain (his quest's slay 600 + his kill 3,600) | +4,200 | 10,350 | 19 | **16** |
| Maera: frost_fallen | +200 | 10,550 | 20 | 16 |
| growth to stage 8 (act two's thread) | +300 | 10,850 | 20 | 16 |
| the Hoarwatch | +150 | 11,000 | 20 | 16 |
| the look south (the Stormcaller's lead) | +150 | 11,150 | 20 | 16 |
| the Stormcaller's quest, reached | +140 | 11,290 | 20 | **16** (his fight begins at 16) |
| the Stormcaller slain (700 + 4,600; D3's floor 17) | +5,300 | 16,590 | 20 | **17** |
| Maera: storm_fallen | +240 | 16,830 | 20 | 17 |
| stage 9's growth (the Elder Colossus) | +300 | 17,130 | 20 | 17 |
| the Harrok lead | +150 | 17,280 | 20 | **17** (1,170 to 18) |

Milestones E-F have 17,670 XP of guaranteed path to give for levels 18-20. The Hoarfell's placed fights (about 4,700
XP: two rimkin pairs 2,800, the trolls 840, the dire wolves 385, the warband 668) and the optional leads take a thorough
giant to 18 within milestone D, not 19; the wandering bands give XP without end, as every land's do. A 0.16 save keeps its
level; at 16 or more it keeps its share of the way through it on the new costs (`Progression.lifted_xp`; of the
fixtures only `v3_m16_d3_stage9`, level 17 at 7,700 XP, moves: to 13,116).

**The duels.** No combat number reads XP: a duel's giant is its stage's profile at the profile's level (13, 15, 17) with
three attribute points a level, as before (`TitanDuel.prepare` now reaches the level by the record's table instead of
the spec's formula: the same level, the same points). The titans' tier re-ran every duel in the gate's final check:

| Duel (the titans' tier, the gate's final check) | Stage | Seed 1 | Seed 2 | Seed 3 | Against D1-D3's tables |
| --- | --- | --- | --- | --- | --- |
| the Frostbound, his tarn arena | 6 | died 103.2 s, him at 75 % | died 242.2 s, him at 39 % | died 230.9 s, him at 36 % | the same: dies 3 of 3 |
| | 7 | died 258.9 s, him at 29 % | won 188.2 s | won 283.8 s | the same: wins 2 of 3 |
| | 8 | won 385.7 s | won 150.1 s | won 247.4 s | the same: wins 3 of 3 |
| | 9 | won 140.8 s (82 % at worst) | - | - | the same (D3) |
| the Stormcaller, his test arena | 7 | died 237.8 s, him at 15 % | died 228.0 s, him at 20 % | died 217.5 s, him at 33 % | the same: dies 3 of 3 |
| | 8 | died 208.4 s, him at 17 % | won 206.1 s | won 261.4 s | the same: wins 2 of 3 |
| | 9 | won 164.7 s | won 105.7 s | won 144.7 s | the same: wins 3 of 3 |
| the Stormcaller, his real pools | 8 | died 155.0 s, him at 5.5 % (D2_WORLD) | - | - | the same |
| | 9 | won 108.3 s (59 % at worst) | - | - | the same (D3) |

Every duel fought the same fight as D1-D3's, tick for tick (the same times and margins): no drift. The other titans'
duels (Stoneback, the Ogre King, the Rootwarden, the Broken Warden) ran with them and passed.

**Stage 9 beside the titans** (decision DG-9; `tests/slow/test_dgate_stage9_titans.gd`, each titan's arena, stage 9,
the greatforged club): a light / heavy on him from 0.6 of the reach takes 0.17 / 0.41 % of the Frostbound's health
(his shoulder) and 0.19 / 0.56 % of the Stormcaller's (his chest); with his AI on for 25 s the Frostbound lands 12 blows
for 646 of the giant's 2,360 health, the Stormcaller 5 for 451. No number changed.

## E1: Orrik the Fetterer - deadly at stage 7, fair at 8, won at 9, in both branches (tag-free, the package's branch)

**The claim** (the brief): deadly to a giant below stage 8, fair at 8-9. **The measure**: `tests/titans/test_e1_balance.gd`,
TitanDuelBot (the expert, with the fetter rules: a heave as soon as a chain bites, a pull when no heavy is ready, out of the
Throne-breaker's line, a harpoon side-stepped after its aim lock, a winch broken while Orrik is not swinging) in the Moot
test arena (the ring, the throne, five fetter-winches and their crews), one attempt each, his AI on, the stage's profile
at its level (13, 15, 17) with the campaign's weapon. The intended curve: stage 7 dies (at least two of three, at most one
lucky win), stage 8 wins more often than it loses, stage 9 wins every duel - in each branch.

**The levers, in order** (each measured on seeds 1 of both branches, then the eighteen): his blows x0.6 (stage 7 died in
22 s, stage 8 in 52 s - his chop's line pulse struck once a pulse: up to eight hits a swing), the chop made a shock line
(one hit a body, as Stoneback's smash), his blows x0.6 again, the Throne-breaker from the first chain (at two it never
came: the bot tears a chain in about a second), his health 15,000 -> 12,000, his axe drawn and swung at 13 m (it read
as a pole at 9.5 m; its reach took stage 8 to no win in three), his sweeps x0.8 and the chop 36 -> 32, his health
12,000 -> 10,500. Measured on the final code (s = seconds of fight; "him" = his health left when the giant fell):

| Branch | Stage | Seed 1 | Seed 2 | Seed 3 | Result |
| --- | --- | --- | --- | --- | --- |
| vengeance (alone) | 7 | died 107.0 s, him 38 % | died 95.3 s, him 40 % | died 115.2 s, him 42 % | dies 3 of 3 |
| | 8 | died 187.9 s, him 13 % | won 195.5 s | won 198.3 s | wins 2 of 3 |
| | 9 | won 99.6 s (38 % lost) | won 92.6 s (30 %) | won 103.2 s (41 %) | wins 3 of 3 |
| ally (Harrok beside) | 7 | died 109.6 s, him 9 % | died 112.2 s, him 27 % | died 118.5 s, him 22 % | dies 3 of 3 |
| | 8 | won 161.1 s | won 127.5 s | won 145.2 s | wins 3 of 3 |
| | 9 | won 101.2 s | won 75.7 s | won 102.1 s | wins 3 of 3 |

What the duels show: the chains bite 2-8 times a fight (pinned once in most stage-7 duels: the giant tears chains slower
than they come), his hook bites 1-5 times and every hook torn yanks him off his feet (the opening the bot takes), the
Throne-breaker is raised in about half the stage-7 duels and seldom above (the bot is free before he reaches it), the
bot breaks 2-5 winches a fight (most by tearing their chains). Harrok lands 17-62 blows on Orrik's legs and cuts 2-4
chains in the stage-7 duels (none above: a stage-8 giant tears its own first); his help makes stage 8 a sure win and
lets stage 7 bring Orrik to 9-27 % before it dies. The ally branch is easier by design (the giant was merciful in act one).

**In the real ring** (`tests/titans/test_e1_world.gd`, seed 1, the bot from the ring's gate): stage 8 alone **died** at
182.0 s with Orrik at 11.2 % (one duel: the test arena's curve wins two of three); with Harrok it won in 125.2 s (32 % of
its health left); the story's run at stage 9 won in 114.2 s alone (63 % left) and 97.7 s with Harrok (50 % left; he cut
two chains off the giant). (The final check's titans tier.) The
real ring - its stones, its 9 m wall and the throne in the way of a 6 m-wide giant - is harder than the test arena, as
the Stormstair's pools were for the Stormcaller (D2); a world-tuned pass is left to the owner's playtest (FOLLOWUPS).

**XP** (decision E1-7): his kill 3,000, `quest.harrok_return` 700; the guaranteed path 17,280 -> 20,980 XP, level 17 -> 18;
13,970 XP left for milestones E-F's three titans.

## E2: the Cinder Titan - deadly at stage 8, won with effort at stage 9 (tag-free, the package's branch)

**The claim** (the brief): he must kill an under-levelled giant - stage 8 loses reliably - and a stage-9 giant at the
guaranteed path's level must win with effort. **The measure**: `tests/titans/test_e2_balance.gd`, TitanDuelBot (the expert,
with the fire's rules: out of his burning ground, to the water when hot or ablaze - through the fire if it must - and
round a pool to its far shore so his way to the giant runs through it: the quench) in the burnt hollow test arena (the
Ashbeck's channel 3 m deep across it), one attempt each, his AI on, the stage's profile at its level (15, 17) with the
campaign's weapon (the titanforged club at 8, the greatforged club at 9).

**The levers, in order** (each measured on the six duels): his first numbers (health 12,500, the Stormcaller's blows
x1.0) - stage 9 died in 204 s with him at 34 %; the ember's power 20 -> 14, the stamp 48 -> 44, health 11,500 -> 10,000
(stage 9 won 2 of 3; the seeded repeat compared absolute ticks - fixed); the ember-rain's warning 2.0 -> 2.3 s, the fire-run's
1.0 -> 1.2 s; the bot taught to make for the water through the fire when ablaze (it had stepped aside out of each patch
and stayed ablaze 30 s); health 9,500 -> 8,500; a size exponent of 2.6 for his blows with their power x0.9 (stage 8 takes
x2.40, stage 9 x1.47: the gap between the stages wider) and health 7,800; the quench at 1.4 m (the world's pools shelve: at
2 m he was seldom quenched in his real hollow). Two passes were reverted: the heat by stage 1.15 / 0.62 (stage 9 won 0 of
3) and health 9,500 alone (1 of 3). The six duels are chaotic - a small change moves a seed's fight a long way - so the
curve was read from all six each time, never one seed. Measured on the final code ("him" = his health left when the
giant fell):

| Stage | Seed 1 | Seed 2 | Seed 3 | Result |
| --- | --- | --- | --- | --- |
| 8 (level 15) | died 158.2 s, him 37 % | died 170.9 s, him 57 % | died 163.1 s, him 51 % | dies 3 of 3 |
| 9 (level 17; the guaranteed path's giant is 18 - a level stronger than here) | won 143.9 s (1,706 of 2,360 lost) | won 141.6 s (1,755 lost) | died 311.2 s, him 14 % | wins 2 of 3 |

What the duels show: the ground burns 40-100 times a fight; he is quenched 3-6 times (the bot's lure and its cooling in
the channel both bring him into the water); a stage-8 giant is ablaze 2-17 s a fight and the fire on it (his scorch) is a
third of what kills it in the worst seeds; a stage-9 giant takes 0.7 of the heat and his blows at 1.47 against 2.40, and
wins with a quarter of its health or less left - "with effort". The ember-rain is his most damaging attack on a stage-9
giant (the bot steps out of most circles but not all four).

**In the real hollow** (`tests/titans/test_e2_world.gd`, the bot from the hollow's west edge, no preparation):
the real hollow is about as hard as the test arena, once the quench took 1.4 m (at 2 m the
first world runs lost 3 of 3 at stage 9: the pools shelve, and he seldom stood 2 m deep):

| Stage | Seed 1 | Seed 2 | Seed 3 | Result |
| --- | --- | --- | --- | --- |
| 8 | died 120.1 s, him 55 % | died 154.1 s, him 55 % | died 201.3 s, him 26 % | dies 3 of 3 |
| 9 | died 157.7 s, him 11 % | won 147.1 s (1,013 lost) | won 249.9 s (2,296 of 2,360 lost) | wins 2 of 3 |
| 9, prepared (the pit dammed) | won 143.6 s (1,239 lost) | won 147.1 s | died 277.2 s, him 2 % (on his knee in the pit 3 times) | wins 2 of 3 |

He stays in his territory (50 m from the hollow's middle at most), neither he nor the giant sinks into the ground, no
checkpoint and no fast travel while it lasts. The preparation helps the seed that lost unprepared (seed 1) and nearly
the third; the bot goes for the pit only when it is the deepest water (its lure weighs depth), and a person who lures him
into it every time will find it easier than the bot does. (The world suite's test runs seed 1 unprepared and asserts a
real fight, not its result.)

**XP** (decision E2-6): his kill 5,600, `poi.ember_hollow` 80, `quest.cinder` 1,300; the guaranteed path 20,980 -> 27,960 XP,
level 18 -> 19; 6,990 left for the Hollow Titan (level 20 at 34,950 before the Worldbreaker). The Grey Spur's 250 is
optional.

## E3: the Hollow Titan - deadly at stage 8, won with effort at stage 9 (tag-free, the package's branch)

**The claim** (the brief): "a titan that can kill you until you max out in the area" - stage 8 loses reliably, a stage-9
giant wins with effort. **The measure**: `tests/titans/test_e3_balance.gd`, TitanDuelBot (the expert, with the hollow's
rules: the lock on his breastplate while it is in a square swing, else his shins - the topple brings it down - and on the
bare oath-knot first; a torn plate lying within 70 m hurled back at him while he is not striking; an oath-stone brought down
while a torn plate of his would come back; out of his draw's cone sideways and out of his echo's ring; before him, not
round his back, once the knot is bare) in the Kingsward test arena (frost-bitten ground, three oath-stones at its edge),
one attempt each, his AI on, the stage's profile at its level (15, 17) with the campaign's weapon (the titanforged club at
8, the greatforged club at 9).

**The levers, in order** (each measured on the six duels): his first numbers (health 9,000, the knot x2.4, his blows like
the Cinder Titan's) - stage 9 died 3 of 3 with him at 9-46 %, most of its blows landing on the broken breastplate's box,
not the knot inside it; the breastplate's box out of the world while the knot is bare (a blow at his breast meets the
knot); the embrace's warning 0.95 -> 1.15 s and its power 42 -> 38 -> 32, the cleave 46 -> 42 -> 38, the thrust 40 -> 36,
the reap 34 -> 32, the echo 40 -> 34; health 9,000 -> 8,000 -> 7,600 -> 7,000; the bot kept before him once the knot is bare
(it had gone round his back in his openings and struck his hide); the knot x2.4 -> x2.8 -> x3.2. Stage 8 died 3 of 3 at every
step (him at 17-64 % when it fell). Measured on the final code ("him" = his health left when the giant fell):

| Stage | Seed 1 | Seed 2 | Seed 3 | Result |
| --- | --- | --- | --- | --- |
| 8 (level 15) | died 152.3 s, him 17 % | died 141.3 s, him 36 % | died 121.2 s, him 36 % | dies 3 of 3 |
| 9 (level 17; the guaranteed path's giant is 19 - two levels stronger) | won 113.8 s (1,986 of 2,360 lost) | won 166.4 s (2,233 lost) | won 120.9 s (1,885 lost) | wins 3 of 3 |

What the duels show: a stage-9 giant tears his breastplate off in its first 15-20 s and hurls it straight back at him (the
knot stays bare: 96-148 s of the fight), then the fight is a race at his feet - his draw hauls it in 4-6 times and the
embrace and the cleave are his heaviest blows (430-690 each a fight); its blows that miss the knot ring his echo full and
his echo lands 1-3 times. A stage-8 giant never reaches the knot standing (it is over its swing): it breaks his greaves and
his helm, brings him down 3-5 times and strikes his head and shins, and dies with him at 17-36 %. A stage-9 giant wins with
16-20 % of its health left in two of three - "with effort"; the third (seed 2) is a fight of nearly three minutes won with 5 %.

**In the real field** (`tests/titans/test_e3_world.gd`, the bot from the field's gate, no preparation):

| Stage | Seed 1 | Seed 2 | Seed 3 | Result |
| --- | --- | --- | --- | --- |
| 8 | died 155.8 s, him 33 % | died 100.0 s, him 69 % | died 132.8 s, him 57 % | dies 3 of 3 |
| 9 | won 96.3 s (1,300 of 2,360 lost) | won 118.9 s (2,150 lost) | died 142.1 s, him 16 % | wins 2 of 3 |
| 9, prepared (the Oath-stake pulled) | won 96.3 s | won 118.9 s | died 142.1 s, him 16 % | wins 2 of 3 (the same fights) |

He stays in his territory (53-68 m from the field's middle at most), neither he nor the giant sinks into the ground, no
checkpoint and no fast travel while it lasts. The preparation changes nothing in the bot's fights: the bot hurls or crushes
every torn plate at once, so none is ever drawn back (`reforms` 0 in every duel); it is for a player who lets plates lie.
Nor did the bot ever bring an oath-stone down (it never had a plate coming back). A person will meet both; the bot does
not (FOLLOWUPS).

**XP** (decision E3-5): `poi.kingsward` 90, `quest.hollow` 1,300, his kill 5,600; the guaranteed path 27,960 -> 34,950 XP,
level 19 -> 20 on Brann's word. The Oath-stake's 250 is optional.

## F1: the Worldbreaker - deadly at stage 9, won with effort at stage 10 (tag-free, the package's branch)

**The claim** (the brief): the finale - winnable and fair at stage 10, the giant's full size, with the fight's own tools
(his fetters, his chain, his boulders, his heart). **The measure**: `tests/titans/test_f1_balance.gd`, TitanDuelBot (the
expert, with his rules: the lock on his fetters while he stands, on his breaststone once he is down, on his bare heart first;
on his chain it waits up to 1.3 s for the haul and heaves while he hauls or reaches - he comes down; a boulder of his lying
within 75 m hurled back at him while he is not striking) in the Horns' foot test arena (frost-bitten ground in a ring of
rock under a cliff), one attempt each, his AI on, the stage's profile at its level (17, 20) with the campaign's weapon (the
greatforged club at 9, the highforged club at 10).

**The levers, in order** (each measured on stage 10's three duels, then stage 9's): his first numbers (health 16,000, the
heart x2.6, Hammerfall 62, the Backhand 48, the Stamp 46, the Heave 72, Rupture's bursts 40) - the giant died at 140-155 s
with him at 41-47 %, his haul never came (his brain waits for range: the bot tore the chain and he only rocked); the haul
forced the moment the chain bites (the cast and the haul are one move) - he came down 1-3 times a fight; the kneel's pose
upright with the head back (the heavies struck his head, not his breast, while he knelt: the head's box was in the way);
the hurled boulder into the breaststone (not his face); Hammerfall 62 -> 48 -> 36 (its line 16 -> 13 m wide, its windup
2.0 -> 2.2 s), the Heave 72 -> 56 -> 42, the Backhand 48 -> 36 -> 30, the Stamp 46 -> 34 -> 28, Rupture's bursts 40 -> 32
-> 22 -> 16 (seven of 7 m, not eight of 9 m: a line a giant can step off), the Grasp 125 -> 95, his health 16,000 -> 14,000
-> 11,500; the pull-down only for a 140 ft giant (`heave_stage` 10: a stage-9 giant pulled him down as often and nearly won
one at 4 %). Measured on the final code ("him" = his health left when the giant fell):

| Stage | Seed 1 | Seed 2 | Seed 3 | Result |
| --- | --- | --- | --- | --- |
| 9 (level 17) | died 202.0 s, him 23 % | died 177.8 s, him 21 % | died 179.5 s, him 19 % | dies 3 of 3 |
| 10 (level 20, the guaranteed path's) | died 186.1 s, him 3 % | won 182.2 s (2,207 of 2,670 lost) | won 194.2 s (2,611 lost) | wins 2 of 3 |

What the duels show: a stage-10 giant breaks a fetter in its first 20-30 s and brings him down 7-9 times a fight (the
fetter's topple and its again-damage, two to four pull-downs by his own chain), smashing his crest and his head while he
kneels; his boulders go back into his breast two to four times; the breaststone breaks or is torn off at 28 % and the
heart is struck 1-3 times (the heart's box is small and he does not stay down long). His heaviest blows on it are
Rupture's bursts (420-930 a fight: the bot steps off the line late), the Heave (300-600), Hammerfall (480-860) and the
Horns' fall in the last phase. It wins with 3-17 % of its health left - "with effort"; the third fight is lost with him at
3 %. A stage-9 giant tears his chain but never pulls him over, cannot lift a boulder, breaks the same fetter and dies with
him at 19-23 %.

**XP** (decision F1-6): his kill 4,650, `quest.worldbreaker` 0; the guaranteed path stays at 34,950 + 4,650 XP, level 20.


## F2: the Worldbreaker - stage 10 wins every duel, stage 9 still dies (tag-free, the package's branch)

**The claim** (the brief): a stage-10 giant wins reliably but not trivially - every duel, with meaningful damage taken -
and stage 9 still loses or is clearly outmatched; every warning readable (1.25 s or more). **The measure**: F1's
(`tests/titans/test_f1_balance.gd`, TitanDuelBot in the Horns' foot test arena, seeds 1-3, one attempt each); its
claim is now three wins of three at stage 10, each with at least 35 % of the giant's health lost.

**What moved first** (decision F2-2): the campaign's stage-10 club carries a perk, and a perk's sweep struck the first box
it touched instead of the region the lock aims at - down on his knee the heavies landed on his head. With his record's
`perk_sweep_aims` the heavies strike the breaststone and the bare heart; on F1's numbers this alone gave stage 10 three
wins (50-84 % lost) and stage 9 one win of three (165 s, 91 % lost).

**The levers, in order** (each measured on the six duels): a fetter's again-damage 900 -> 1,300 (stage 10 lost one, stage
9 won one: reverted); his blows' size exponent 2.6 -> 3.4 (2.0 -> 2.8) with their power x0.76, so stage 10 takes the same
and stage 9 13 % more (stage 9 won two of three; and the schema's limit is 3.0: reverted); **a broken fetter's topple 6
-> 4 s** (the chain's pull-down - a 140 ft giant's own - stays 6 s): kept. Measured on the final code ("him" = his health
left when the giant fell):

| Stage | Seed 1 | Seed 2 | Seed 3 | Result |
| --- | --- | --- | --- | --- |
| 9 (level 17) | died 176.9 s, him 20 % | died 207.3 s, him 10 % | died 185.6 s, him 20 % | dies 3 of 3 |
| 10 (level 20, the guaranteed path's) | won 161.5 s (2,006 of 2,670 lost) | won 142.1 s (2,310 lost) | won 173.5 s (1,462 lost) | wins 3 of 3 |

What the duels show: a stage-10 giant pulls him down by his own chain 3-4 times a fight and goes down on a fetter 4 more,
hurls 1-2 boulders back into his breast, and strikes his heart 5-9 times; his heaviest blows on it are Rupture's bursts
(140-690), Hammerfall (550) and the Heave (300-600). A stage-9 giant breaks a fetter, never pulls him over, strikes his
heart twice and dies with him at 10-20 %. Warnings: the Stamp's 1.25 s is the shortest (the slow suite checks every
blow's at 1.25 s or more). The towering camera (F2-1) does not move the duels (the same six results with it).

**Stage 10 against the earlier titans** (decision F2-6; probe duels, `--e2-duel=10:<seed>`, `--e3-duel=10:<seed>`, not
added to the tier): the Hollow Titan is outgrown - won in 40.2 s, 38.3 s and 41.2 s, losing 234, 306 and 234 of 2,670.
The Cinder Titan is not - seed 1 died at 346.3 s, seed 2 won at 359.2 s (1,993 lost), seed 3 won at 206.3 s (1,625
lost): no better than stage 9 (two wins of three, E2). Left to a balance package (FOLLOWUPS "From F2").

**XP** (decision F2-6): unchanged - the guaranteed path at 34,950 (level 20) before him, his 4,650 kept past the cap.

## G1: the Worldbreaker at 80 m - stage 10 wins every duel, stage 9 still dies (tag-free, the package's branch)

**The claim** (the brief): at 80 m (decision G1-1) the fight still works - standing only his legs are in reach, down
on his knee his breast and heart are - and a stage-10 giant wins every duel losing meaningful health while stage 9
loses; every warning 1.25 s or more. **The measure**: F1's (`tests/titans/test_f1_balance.gd`, TitanDuelBot in the
Horns' foot test arena carried up 4/3, the duel starting 133 m before him, seeds 1-3, one attempt each); its claim is
three wins of three at stage 10, each 100 s or more (F2: 120) with at least 35 % of the giant's health lost.

**At 80 m on F2's numbers** (his shapes x4/3): stage 10 died 3 of 3 (him at 10-21 %): his heart standing - bare after
the Sundering - is out of reach, and the bot, standing under his kneeling breast, struck his arm (it scanned its heavy's
reach to 16 m). **The bot** now strikes his kneeling breast from the far part of its reach (to 34 m): heart hits 4-10 a
duel; still 1 win of 3.

**The levers, in order** (each on the six duels): a fetter's topple 4 -> 5 s and the chain's pull-down 6 -> 7 s,
Rupture's bursts 16 -> 13 (worse: 0 of 3); Hammerfall, the Backhand and the Stamp x0.88 (1 of 3); the boulder's circle
17.3 -> 15.3 m and power 42 -> 38, his heart x2.6 -> x2.9 (2 of 3); the Stamp's ring 29.3 -> 25 m (2 of 3); the shins
counted toward the again-topple (no change: they already were; reverted); the topple 6 s (1 of 3, stage 9 to 3 %:
reverted to 5); the pull-down 9 s and a hurled boulder 95 (1 of 3: the pull-down back to 7); **every blow of his x0.85
of F2's power** (Hammerfall 31, the Backhand 26, the Stamp 24, the Heave 36, the cast 9, the Grasp 81, Rupture's bursts
14, the Horns' stones 15): 3 of 3; his health 11,500 -> 10,500 and a hurled boulder 100: kept (the pull-down 8 s was
tried between: 2 of 3). Measured on the final code ("him" = his health left when the giant fell):

| Stage | Seed 1 | Seed 2 | Seed 3 | Result |
| --- | --- | --- | --- | --- |
| 9 (level 17) | died 187.3 s, him 37 % | died 172.3 s, him 39 % | died 230.1 s, him 23 % | dies 3 of 3 |
| 10 (level 20, the guaranteed path's) | won 118.0 s (1,294 of 2,670 lost) | won 149.4 s (2,606 lost) | won 112.6 s (2,404 lost) | wins 3 of 3 |

What the duels show: a stage-10 giant breaks a fetter 5-6 times, pulls him down by his chain 1-3 times, hurls 1-2
boulders and strikes his heart 5-8 times, all of it while he kneels; his heaviest blows on it are the Stamp, Hammerfall
and Rupture's bursts. A stage-9 giant breaks his fetters as often but cannot pull him down or lift a boulder, never
reaches his heart (0 hits) and dies with him at 23-39 %. Warnings unchanged (the clips' timings are F2's; the slow
suite checks every blow's at 1.25 s or more). Seed 2's margin is thin (FOLLOWUPS "From G1").

**In the real world** (`tests/gate/test_g1_finale_play.gd`, decision G1-6: the F1 fixture, the walk up and the wake,
TitanDuelBot in his ground at the Horns' foot): seeds 1, 2 and 3 won on the first attempt in 82.8 s, 123.6 s and
96.1 s, the giant losing 47 %, 69 % and 67 %.

## G2: the Cinder Titan outgrown, the perk swing measured, the Worldbreaker's margin (tag-free, the package's branch)

**The Cinder Titan at stage 10** (`tests/titans/test_g2_outgrown.gd`: his burnt hollow test arena, E2's start and bot,
the highforged club at level 20; "lost" of 2,670). F2's probes reproduced on the merged code to the tick (died 346.3 s;
won 359.2 s and 206.3 s losing 75 % and 61 %): a 140 ft giant spent most of the fight out of his lasting fire (the bot
stepped out of it 1,300-2,800 times a duel) with his crust molten (0.45 of every blow) 60-75 % of the time.

| His rule for a giant of his height (`cinder.outgrown`) | Seed 1 | Seed 2 | Seed 3 |
| --- | --- | --- | --- |
| none (F2, G1) | died 346.3 s, him at 0.6 % | won 359.2 s (75 %) | won 206.3 s (61 %) |
| heat x0.5, crust 0.8 | won 111.7 s (25 %) | won 207.3 s (46 %) | won 148.8 s (34 %) |
| heat x0.4, crust whole | won 92.4 s (14 %) | won 161.4 s (23 %) | won 236.4 s (64 %) |
| and the bot walks on through his fire while cool, no water lure | won 69.8 s (21 %) | won 124.2 s (35 %) | won 77.6 s (20 %) |
| **and his fire trodden out where it stands (kept)** | **won 69.8 s (21 %)** | **won 104.4 s (25 %)** | **won 77.6 s (20 %)** |

In his real hollow (`tests/titans/test_e2_world.gd --e2-world=10:<seed>`): won 117.6 s, 64.0 s and 52.0 s losing 32 %,
14 % and 9 %. Stages 8-9 untouched: stage 9 seed 1 won at 143.9 s losing 1,706, as E2 logged.

**Every earlier titan at stage 10** (`--g2-table`, each in his own test arena with his own suite's start and bot; the
probes, not run by the tier): Stoneback won 57.3 / 52.8 / 57.4 s losing 4 % each; the Rootwarden 117.7 / 169.0 /
160.3 s (9 / 13 / 9 %); the Broken Warden 73.4 / 71.9 / 82.2 s (12 / 13 / 16 %); the Frostbound 89.7 / 130.5 / 154.8 s
(20 / 20 / 22 %); the Stormcaller 117.4 / 96.3 / 73.0 s (38 / 33 / 20 %); Orrik (Harrok slain) 62.3 / 102.6 / 74.5 s
(13 / 25 / 20 %); the Hollow Titan 40.2 / 38.3 / 41.2 s (9 / 12 / 9 %). All outgrown; none changed.

**The perk swing's aim made general** (decision G2-2; the whole titans' tier with `HitFactory.pick_titan_regions` and its
hold-back in every perk sweep: 2,140 s, 5 failures): the Broken Warden's stage 5 died 272.3 / 199.7 / 238.1 s (him at
30 / 88 / 43 %; shipped: won 298.2 s, died 294.4 s, won 260.1 s) and stage 6 won in 275.4 / 316.3 / 286.4 s (182-213);
with his health 8,200 the same three deaths at the same seconds (him at 24 / 86 / 37 %). His guard took 9-11 heavies a
duel (shipped: 0-1), and the giant dealt 6,253 in 272 s against 9,177 in 298 s. The Frostbound's stage 6 died with him at
75 / 27 / 24 % (shipped 75 / 39 / 36 %; the claim: over 30 %); stages 7-8 on the same ticks. The other suites passed.
Without the hold-back (the lock's region among the boxes touched that tick): the Warden's stage 5 seeds 1 and 3 won
(309.8 s, 297.3 s), the Frostbound's stage 6 seeds 2-3 still left him at 29 % and 24 %, and the kneeling Worldbreaker's
heavies struck his breast 2 of 6 times, one his head (`test_f2_kneel_hits`). Left his alone.

**The Worldbreaker** (`tests/titans/test_f1_balance.gd`, seeds 1-3; G2's controls already in: the stick under the framing
moved the duels). Each row adds to the one above unless it says it replaced something:

| Change | Stage 10 | Stage 9 |
| --- | --- | --- |
| the merged code with G2's controls | won 106.7 / 121.3 / 126.8 s, losing 33 / 77 / 91 % | died 233.2 / 190.8 / 150.8 s (him 18 / 32 / 63 %) |
| the Stamp 1.6 s, Rupture warns 2.0 s, health 11,500 | won 160.5 / 142.2 / 200.1 s (97 / 94 / 97 %) | died (35 / 35 / 10 %) |
| health back to 10,500 | won 140.0 / 127.8 s (83 / 52 %), died 148.1 s | died (18 / 29 / 22 %) |
| Rupture's line strikes a giant once | won 169.5 / 145.6 / 133.1 s (88 / 52 / 76 %) | died (16 / 14 / under 1 %) |
| a hurled boulder 130, the Stamp 1.4 s | won 101.0 / 120.2 / 108.5 s (59 / 89 / 61 %) | died (16 / 21 / 8 %) |
| the Heave 30 | died 136.4 s, won 121.5 / 108.5 s (55 / 58 %) | as above |
| the Horns' Fall warns 2.4 s | won 131.8 / 91.2 / 131.5 s (94 / 37 / 70 %) | won one (259.9 s) |
| (the Fall 2.0 s again) heart x3.4, health 11,500 | died 136.4 s, won 121.5 / 108.5 s | died (24 / 34 / 26 %) |
| the Fall 2.4 s again | won 131.8 / 91.2 / 131.5 s (94 / 37 / 70 %) | died (20 / 34 / 24 %) |
| heart x3.1, the Heave 26 | won 114.2 / 92.6 / 155.1 s (62 / 35 / 74 %) | as above |
| heart x2.9 | won 122.8 / 94.2 / 155.1 s (62 / 35 / 74 %) | as above |
| health 12,000 | won 110.7 / 116.3 / 152.1 s (50 / 45 / 89 %) | died (41 / 15 / 2 %) |
| the Heave's stoop 2.7 s | won 145.5 / 181.2 / 151.3 s (81 / 72 / 67 %) | won one (309.1 s) |
| **his blows' exponent 1.4, power x1.246** (stage 10 the same, stage 9 a quarter more) | won 145.5 / 113.5 / 151.3 s (81 / 48 / 67 %) | died 211.6 / 130.2 / 185.6 s (32 / 76 / 37 %) |
| heart x3.1 | won 133.6 / 141.7 / 125.1 s (73 / 83 / 57 %) | the same |
| **the chain's pull-down 8 s (kept)** | **won 111.8 / 115.4 / 102.8 s (53 / 68 / 63 %)** | **died 211.6 / 130.2 / 185.6 s (32 / 76 / 37 %)** |

What the final duels show: Rupture strikes a stage-10 giant once a cast (112-146 a duel; 450-1,025 before), the Stamp
0-2 times (up to 516); Hammerfall (516-928) and the Heave's boulders (275-550) are now its heaviest; it brings him down 5
times a duel and strikes his heart 6-7 times. A stage-9 giant takes his blows a quarter harder, never reaches his heart
and dies with him at 32-76 % in every duel. The duels are chaotic - a change of a tenth of a second moves
a seed's fight a long way - so each step was read on all six. The pull-down 8 s acts only for a 140 ft giant (stage 9
cannot pull him down), so stage 9's three are the row above's. `test_f1_balance` asks 42-80 % lost at stage 10.

## Swing 2 (2026-12-04): heavier heavies, a cancel point on every swing (tag-free, the package's branch)

**The change** (the owner's, approved as a timing change; nothing was tuned to answer it - no damage, reach, stamina
cost or enemy number moved): the lights keep their windup and active ticks exactly; every heavy winds up longer by about
0.10 s x the weapon family's weight (`WeaponFeel`), in whole ticks - sword and fists +5 (0.083 s), club, axe and the
low stomp +6 (0.100 s), hammer and the quarry smashes +7 (0.117 s), the oak and the pine +8 (0.133 s); a landed heavy's
hit-stop holds 2 ticks more (stage 1: 3 -> 5, stage 8: 8 -> 10; once a swing; the player's only - the bots' swings are
never held); and a new action field, `cancel_point` (lights 0.5, heavies 0.55 of the recovery), lets the next light or
heavy, a dodge, a block or the grab cut a swing's tail short from that tick. Before, a light already cancelled into the
next light of its chain (and a dodge or a block) at its recovery's start, a heavy only into a dodge after 0.20-0.40 s;
those rules stay. The bots press in a recovery past its cancel point as a player would (`BotCombat._chain_window`).

**Sustained damage a second from the data** (timing-bound: every blow lands, the stamina left aside - it pays per swing,
so damage per stamina is unchanged; power x ability multiplier, the weapon's own multiplier left out; "with hit-stop":
the stage-1 player's holds). The light chain repeats L1..Ln, its last light's tail now cut at its cancel point; heavy
after heavy, each tail cut at the cancel point (before: the whole recovery):

| Family (moveset) | Heavy windup s | Light chain DPS (with hit-stop) | Heavy-after-heavy DPS (with hit-stop) | Heavy cycle s |
| --- | --- | --- | --- | --- |
| club (stages 1-3) | 0.500 -> 0.600 | 99.3 -> 111.7, +13 % (92.4 -> 103.1) | 57.6 -> 64.5, +12 % (55.4 -> 60.0) | 1.25 -> 1.12 |
| club (stage 4+) | 0.500 -> 0.600 | 89.3 -> 100.5, +12 % (83.8 -> 93.5) | 57.6 -> 64.5, +12 % (55.4 -> 60.0) | 1.25 -> 1.12 |
| sword | 0.400 -> 0.483 | 120.0 -> 134.5, +12 % (109.9 -> 121.9) | 64.0 -> 72.5, +13 % (61.0 -> 66.2) | 1.00 -> 0.88 |
| sword (stage 4+) | 0.400 -> 0.483 | 106.8 -> 120.0, +12 % (98.7 -> 109.9) | 64.0 -> 72.5, +13 % (61.0 -> 66.2) | 1.00 -> 0.88 |
| axe | 0.550 -> 0.650 | 90.3 -> 101.8, +13 % (84.6 -> 94.6) | 56.3 -> 64.2, +14 % (54.3 -> 60.0) | 1.35 -> 1.18 |
| axe (stage 4+) | 0.550 -> 0.650 | 85.5 -> 95.7, +12 % (80.4 -> 89.3) | 56.3 -> 64.2, +14 % (54.3 -> 60.0) | 1.35 -> 1.18 |
| hammer (both movesets) | 0.650 -> 0.767 | 70.4 -> 82.5, +17 % (66.8 -> 77.6) | 51.6 -> 58.5, +13 % (50.0 -> 55.2) | 1.55 -> 1.37 |
| quarry maul (smash) | 0.750 -> 0.867 | 70.4 -> 82.5, +17 % (66.8 -> 77.6) | 58.7 -> 66.0, +12 % (56.9 -> 62.5) | 1.65 -> 1.47 |
| fists | 0.450 -> 0.533 | 67.6 -> 67.6 (the chain ends in the grab) | 60.9 -> 68.9, +13 % (58.3 -> 63.6) | 1.15 -> 1.02 |
| tree (oak, pine) | 0.700 -> 0.833 | 50.9 -> 58.6, +15 % (48.9 -> 56.0) | 41.1 -> 47.0, +14 % (40.0 -> 44.5) | 1.75 -> 1.53 |
| low stamp / stomp | 0.500 -> 0.600 | 97.8 -> 97.8 (one stamp: its light cancel unchanged) | 62.6 -> 70.8, +13 % (60.0 -> 65.5) | 1.15 -> 1.02 |

So a heavy lands 0.08-0.13 s later after its press, but a string of heavies (or a chain's finisher into the next chain)
deals about an eighth more a second for those who press into the cancel point; a single heavy into a dodge is as before.

**The bots' duels** (the titans' tier's own suites, each run alone headless at `--fixed-fps 60`, before on `bebe138` and
after on the package's code; "him" = his health left when the giant fell, "lost" = the giant's health lost):

| Duel | Before | After |
| --- | --- | --- |
| Ogre King, novice with his trophies, seeds 1-3 (`test_ogre_king_fairness`) | won 40.9 s (85 %), died 40.8 s (him 12 %), won 42.1 s (79 %) | won 40.2 s (98 %), died 40.8 s (him 12 %), died 40.1 s (him 7 %) |
| Ogre King, novice, P11a's King (no plates) | won 41.0 s, died 32.3 s (18 %), died 40.7 s (12 %) | won 41.8 s, died 32.3 s (18 %), died 42.8 s (2 %) |
| Ogre King, aimed expert | won 145.3 / 107.8 / 123.5 s, 0.24 of its health | won 145.3 / 131.1 / 123.5 s, 0.13 |
| Stoneback stage 3, seeds 1-3 (`test_stoneback_balance`) | died 60.0 / 60.2 / 60.3 s (him 98 %) | died 58.5 / 107.8 / 58.8 s (him 98 / 85 / 98 %) |
| Stoneback stage 4 | died 135.7 / 182.3 / 107.9 s (him 74 / 58 / 92 %) | died 114.0 / 219.7 / 152.2 s (him 73 / 42 / 48 %) |
| Stoneback stage 5 | died 98.6 s (46 %), won 128.3 s, won 154.2 s | won 167.6 s (84 % lost), died 210.5 s (him 2 %), won 194.2 s (66 %) |
| Stoneback stage 6 | won 147.6 / 132.5 / 137.6 s | won 157.6 / 131.7 / 139.9 s |
| Stoneback stage 6 in the Quarry set | won 117.8 / 173.2 / 312.2 s | won 147.4 / 142.3 / 152.7 s |
| Rootwarden stage 4, arena (`test_rootwarden_balance`) | died 289.7 / 273.6 / 325.7 s (him 47 / 48 / 44 %) | died 201.3 / 100.4 / 227.0 s (him 71 / 95 / 71 %) |
| Rootwarden stage 5 | died 374.1 s (31 %), won 474.2 s, won 472.3 s | died 442.3 s (18 %), won 564.8 s, died 521.9 s (18 %) |
| Rootwarden stage 6 | won 325.2 / 307.2 / 341.9 s | won 318.0 / 398.2 / 390.5 s |

The before column is the B5 tables' to the tenth of a second (the duels' start is fixed). Every suite still passes
its own claims. Nothing became trivial: the King's band holds (the novice wins one or two of three in about 40 s, the
aimed expert all three), Stoneback still kills stages 3-4, splits stage 5 two to one and loses to stage 6. The
Rootwarden got harder: at stage 4 the giant dies sooner and hurts him less (dealt 3,345 / 572 / 3,342 against
6,141 / 5,947 / 6,419; his downs struck with 9 / 2 / 9 heavies against 14 / 13 / 17), and stage 5 wins one of three
(the suite asks one). The bot without the cancel point (the same code, `_chain_window` as before) gives the
Rootwarden's nine duels identically, so his change is the slower heavies' (the TitanDuelBot's down-heavies land later
in his topples); in Stoneback's the cancel point moves the duels (without it stage 5 won all three and stage 3 seed 2
hurt him to 58 %, which his suite refuses). Not re-tuned (the brief): left to a balance package (the Rootwarden at
stages 4-5 against the slower heavies). Not measured: the Valley's or the world's whole-run bot batches, a human's
fight, any titan beyond these three.

**Swing 2, after the owner's read (2026-12-04): a heavy does not cut a heavy's tail.** Cutting heavy into heavy made
a run of heavies about 12-14 % faster (the table above), which undid the heavier windup. `ActionDef.allows_cancel`
now refuses the cancel point to a heavy asked during a heavy's recovery; a light, a dodge, a block or the grab still
cut it. The "Heavy-after-heavy" column therefore falls below its before figures (the longer windup, the whole
recovery); the light chain's column stands. The duels above were not re-measured by hand for this; the titans' suites
run in the full check.

## Green 2 (2026-12-04): the titans' tier after Swing 2 - the Frostbound outgrown again, the Worldbreaker a fight of minutes (tag-free, the package's branch)

**The failures** (the titans' tier, first run since `73bec5f`): the Frostbound at stage 9 seed 1 left the giant at 40 %
at worst (`test_d3_titans`: 40 % or more), and the Worldbreaker at stage 10 seed 2 fell in 88 s with 886 of 2,670 lost
(`test_f1_balance`: 100 s or more, 42-80 % lost).

**Which change moved them** (each duel alone, headless at `--fixed-fps 60`, on each merge since `73bec5f`):

| Code | Frostbound, stage 9, seed 1 | Worldbreaker, stage 10, seed 2 |
| --- | --- | --- |
| `73bec5f` (Look 1), look 2, play 1, `bebe138` | won 140.8 s, 82 % at worst (11 blows, no freeze) | won 115.4 s, 1,803 lost |
| `e18bf7b` (Swing 2) | won 90.1 s, 83 % | won 87.8 s, 886 lost |
| `6c9078c` (a heavy does not cut a heavy) | won 245.0 s, 40 % (51 blows, 6 freezes) | won 87.8 s, 886 lost |
| green 1 (the kneel places, the charge fade) | the same | the same |

Green 1's moved kneel places changed neither duel by a tick. Inside Swing 2 it is the club heavy's windup: with
`club_great_heavy` back at 0.5 s (the rest of the package kept) the Worldbreaker's seed 2 is 115.4 s and 1,803 lost again
and the Frostbound's seed 1 82 % - but the Worldbreaker's seed 1 then falls in 94.2 s losing 963. The bots' use of the
cancel point moves neither (BotCombat without it: the Worldbreaker's three duels the same; the Frostbound's seed 2 then
dies). A tenth of a second on the heavy re-times these fights a long way, so each lever below was read on six seeds.

**The Frostbound at stage 9** (`--d3-duel=frost:9:<seed>`; the giant's lowest health):

| Code | Seeds 1-6 | Fights |
| --- | --- | --- |
| `bebe138` (seeds 1-3, D3's table) | 82 / 34 / 46 % | 141-278 s |
| Swing 2 as merged | 40 / 58 / 44 / 26 / 53 / 57 % | 174-245 s, 32-51 blows, 2-6 freezes |
| the bot waits out a heavy's tail on his down (not kept) | 49 % / died / 58 % (seeds 1-3) | |
| rime at stage 9 x0.35 | 51 / 54 / 45 % (seeds 1-3) | |
| **rime at stage 9 x0.40 (kept)** | **57 / 69 / 62 / 57 / 87 / 85 %** | **139-202 s, 19-40 blows, 1-5 freezes** |

The slower heavies (his downs are won with heavies on his head) keep the fight going longer and his cold builds. A
stage-9 giant now takes 0.40 of the rime (0.45 before; stage 8 0.55, stage 10 0.35, `PlayerRime.RIME_TAKEN_BY_STAGE`):
he still freezes in most duels, but never drops under half his health over six seeds. Stages 6-8 untouched.

**The Worldbreaker at stage 10** (`--f1-duel=10:<seed>`; seconds, health lost of 2,670):

| Code | Seeds 1-6 |
| --- | --- |
| `bebe138` (seeds 1-3) | 111.8 / 115.4 / 102.8 s (53 / 68 / 63 %) |
| Swing 2 as merged | 129.5 / 87.8 / 103.3 / 132.9 / 100.0 / 118.8 s (53 / 33 / 48 / 60 / 37 / 64 %) |
| his health 12,500 or 13,000; his heart x2.9 or x2.8 | seed 2 still 87.8 s (886 lost) |
| a hurled boulder 110, or the breaststone 3,400 | seed 2 86.9 s (723 lost), seed 4 98 % lost |
| the chain's pull-down 7.0 s | 138.1 / 142.2 / 111.7 / 134.2 / 121.9 / 98.1 s (82 / 72 / 48 / 61 / 66 / 34 %) |
| **the chain's pull-down 7.5 s (kept)** | **147.9 / 126.7 / 152.4 / 122.2 / 122.1 / 119.0 s (76 / 47 / 69 / 45 / 64 / 50 %)** |

The fast duels are four downs in about 90 s, the last a pull-down by his chain long enough for two heavies on his bare
heart; more health or a softer heart does not stop that last down killing him. Half a second off the pull-down (8 ->
7.5 s, `heave_down_s`) does: every one of six seeds now takes two minutes or more and costs the giant 45-76 %. Only a
140 ft giant pulls him down, so stage 9's duels are unchanged.

**What a player notices**: the Frostbound revisited at stage 9 bites less with his cold (a frozen giant a little more
seldom); the Worldbreaker dragged down by his own chain gets up half a second sooner, so his heart is open for one
heavy fewer at the end of a pull. The tier's own runs are in the check's log (tests_titans.log).

## MOVE1: the run 10 % faster

The owner: "when running bump the run speed up by 10%". Every stage's `walk_speed_mps` (the giant's run) is 10 %
higher, rounded to 0.1 m/s; the sprint (x1.5, `data/actions/sprint.json`) follows:

| Stage | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Run before (m/s) | 5.0 | 5.8 | 6.5 | 7.1 | 7.6 | 8.1 | 8.6 | 9.1 | 9.6 | 10.1 |
| **Run now** | **5.5** | **6.4** | **7.2** | **7.8** | **8.4** | **8.9** | **9.5** | **10.0** | **10.6** | **11.1** |
| Sprint now | 8.25 | 9.6 | 10.8 | 11.7 | 12.6 | 13.35 | 14.25 | 15.0 | 15.9 | 16.65 |

Nothing else was retuned: the dodge, the leap, the stamina costs and the enemies' speeds are as they were, so the
giant closes on a fleeing soldier and leaves a chasing one behind a little sooner, and the routes between places
take about a tenth less time. The legs keep up (the clips' cadence follows the speed; `docs/systems/MOVE1.md`).

**What a player notices**: the giant gets where he is going sooner, at every stage, running and sprinting alike.

## BAL1: the titans after the faster run, and Hard (tag-free, the package's branch)

MOVE1's faster run moved four of the titans' seeded suites (passing on `a2e3da2`, failing from `9557802`). Retuned on
Normal without touching a threshold or a seed (`docs/systems/BAL1.md` has every table):

| Fight | Change | Before (`7e4dd50`) | After |
| --- | --- | --- | --- |
| Ogre King, keg duel (stage 3, seed 2) | his keg hides a giant behind him: turned on only after 2.0 s while it is whole (`back_blind`) | keg never broken, killed through his bell at 134.1 s | keg broken from behind at 68.1 s, he kneels (him at 50 %) |
| Cinder Titan, stage 9 | his blows' size exponent 2.6 -> 3.0, power x0.874 (stage 8 the same to the tick) | won 1 of 3 (248.0 s; died with him at 11 / 5 %) | won 261.5 / 198.2 / 219.6 s |
| Hollow Titan, stage 9 | health 7,000 -> 8,000 | won 88.8 s, died (him 3.5 %), won 125.3 s | won 103.3 / 138.6 / 150.8 s |
| Worldbreaker, stage 10 | turn 46 -> 50 degrees/s, health 12,000 -> 12,600 | won 98.7 / 129.2 / 120.8 s (40 / 59 / 78 % lost) | won 119.8 / 116.1 / 120.3 s (53 / 55 / 56 %) |

Stage 8 still dies to the Cinder and the Hollow Titans, stage 9 to the Worldbreaker, in every duel. The King's Valley
band (`test_ogre_king_fairness`) is unchanged but for the aimed expert's seed 1 (120.0 s, 120.6 s before).

**Hard** (new difficulty): blows on the giant x1.4, windups x0.85, strike pauses x0.8, noticing x0.6, titans and bosses
x0.9 taken. The King's aimed expert at stage 2, seed 1: Normal won 120.0 s losing 212 of 695; Hard won 157.7 s losing
303 (with titans x0.85 it died at 142.4 s, the King at 3.5 %: too much).

**What a player notices**: the Ogre King no longer whips round the moment the giant slips behind him while his keg is
on his back; the Cinder Titan's blows bite a stage-9 giant a little less; the Hollow Titan and the Worldbreaker last a
little longer, and the Worldbreaker turns to face a running giant a little sooner. Hard is there for those who want it.
