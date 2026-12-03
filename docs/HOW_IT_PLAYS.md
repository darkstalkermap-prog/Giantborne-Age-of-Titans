# How it plays

What the campaign plays like - the Valley of Broken Kings as its prologue and the open world after it - measured
by the game's own bots on the merged M9 code (plan M6-M9 §6.5): runs per preset, oath order and skill, the time of each
segment against the plan's pacing, deaths by region, boss and cause, how growth changes the fights at stages 4-6,
discoveries and fast travel, the music, streaming, performance and stability, what changed in tuning, what is
still wrong, and what a person should try first. **No human has played these builds for this report**: the human
playtests, a timed human run, the listening pass and the reference-PC and real-browser numbers are listed as NOT
RUN at the end.

Every number below comes from a named run (its batch tag is given), and two sets of runs carry the report:

- **The M9 gate's final measurement**, on the code the gate releases (`7502770`; tags `final_after_*`;
  `docs/BALANCE_LOG.md`, "M9 gate: the final measurement"): the novice and the expert on the three presets, the three
  first-oath orders unassisted and assisted, the three stability runs and ten Valley runs, made again on the final
  code - on seed 1 only for the world, and beside other work on the machine. Its numbers lead each section, marked
  **Final code**, and where they differ from a lane's own runs they are the ones that stand.
- **The W23 confirmation**, on the merged W23 code (`confirm_*`: lane P39's balance pass with lane P39f's fixes and
  rebuilt world, the Iron Regiment's phase thresholds fixed first; "What changed in tuning"): the last matrix on three
  seeds (21 world runs, 30 Valley runs). The tables built from its runs say so; the M9 gate's lanes (below) changed
  much of what they show. Lane P39's own runs on its branch before the merge, and how the two compare, are in
  `docs/BALANCE_LOG.md` ("M9 (P39)" and "M9 confirmation").

**The M9 gate (lane aldmere)** then fixed three things on the crown's way and measured the crown order again (not the
matrix): Fort Aldmere's gate garrison stood in the gateway's mouth on every titan path into the bailey (it now stands
beside the road's approach), the war camp's shield wall stood across the King's Road (it now stands beside it), and
the Iron Regiment's gate-bastion ballistae shot from the Wall's first blow where plan §5.13 has two ballistae in the
Wall and all four from the Charge (they now hold their fire until the Charge, and the battle tells the giant which
ballistae shoot). The lines these change say so;
`docs/BALANCE_LOG.md`, "M9 gate (lane aldmere)", has the runs.

**The M9 gate (lane ironreg)** then made the battle's phases follow its units whatever becomes of its ballistae (a
ballista broken early had brought the Charge, or the Charge and the Last Stand together, before their time), kept the
breach of Fort Aldmere's gate through a death (the gate garrison falls back to its posts and stands down once the gate
has fallen, until the giant enters the bailey, so the breach is checkpointed there and then and the fort gate's
waystone is no fight), and moved the war camp's shield wall a few metres further west, off the giant's way to the
Aldmere road's waystone. Unassisted, the stage-5 novice now wins the battle and the stage-4 novice reaches the Charge
but still loses. The lines these change say so; `docs/BALANCE_LOG.md`, "M9 gate (lane ironreg)", has the runs.

**The M9 gate (lane "balance")** changed what follows in a few places, measured on a reduced matrix (the novice and
the expert on the three presets at seed 1, the conqueror's and the peaceful experts' seeds 2-3, three Valley runs;
`docs/BALANCE_LOG.md`, "M9 gate"): the Troll Matriarch's phase 2 (the conqueror novices now slay her, with 3, 2 and 1
deaths), awe tiers for the world's soldiers (a lone soldier flees a stage-4 giant for about 20 s before the rout P30
already gave it), the music's combat radius
capped for a stage-4 giant, the world bot's measurement fixes (the Moot battery, the Raiders' Hollow, the abilities'
first use, the expert at the toll fort, the Moot's watching clans) and, in its fix-up, Harrok's slay (the Strike lands
before he rises: on the lane's own code the three conqueror novices completed; on the final code the conqueror novice
of seed 1 still loses the slay). The lines below that it changed say so ("M9 gate:", the lane's runs); the rest are the
confirmation's 21-run matrix as before.

**The M9 gate's final round** then fixed what its audits found - the Iron Regiment's routed Wall men held the Charge
back, a blow before the breach kept the gate garrison roused after it, the Moot's watching clans turned Skarn hostile,
an engine's landed shot never reached the music, Brannock's gate archers stepped past their leash to shoot, and riders
sent home pinned a giant - and tried one tuning for the stage-4 battle (the ballistae's cadence), which missed and was
reverted (`docs/BALANCE_LOG.md`, "M9 gate (final)"; "What changed in tuning" below). **The final measurement** ran on
the result: the lines marked **Final code** are its runs.


## Milestone D's gate (0.17.0-m17): the levels, the titans at stage 9, the water

`docs/systems/Dgate.md` has the runs. **Bot and test measures, no person.**

- **The levels past 15 cost about a titan each now**: on the guaranteed path a giant is level 15 on the Rimeglass, 16
  after the Frostbound (10,350 XP), still 16 when the Stormcaller's fight begins, 17 at his fall and 17 after the Elder
  Colossus and the Harrok lead (17,280; level 18 at 18,450). Before, the Frostbound's kill alone made him 19 and the
  Stormcaller's fall 20, so the levels the next titans should give were already spent.
- **At stage 9 neither titan's fight breaks**: the lock, the aim indicator and the swing work on them as at stages 7-8; a
  blow takes under 1 % of their health; their blows still hurt a 116-foot giant (the Frostbound's 12 blows took 646 of
  his 2,360 health in 25 s). The titans' tier re-ran every duel (BALANCE_LOG "Dgate").
- **The Stormstair's pools read as water** from the gameplay camera - shallows, a wet bank, the rain's rings - and the
  Rimeglass as a tarn with a soft, lobed shore, frozen or thawed; a Stormstair reached after his fall is clear at once.

## Milestone C's gate (0.16.0-m16): the raid and the hauling, measured

`docs/systems/Cgate.md` has the runs. **Bot measures, no person.**

- **The Rimward's raid on Last Hearth** is now a fight the giant decides. Before the gate it never came (its raiders
  had no way to the folk, who hid) and, once it did, the ring's archers won it alone. Now the raiders walk in for the
  folk, who huddle at the hall in the open, and a rimkin warleader comes for the giant. A stage-6 novice bot holds it in
  all three seeds at every tier (53-64 s; its lowest health 5-49 %), making most of the kills; standing idle, the Hearth
  falls at tier 1 (3 folk dead in 103 s) and at tiers 2-3 the archers drop the men but cannot finish the warleader.
- **Hauling** Last Hearth from tier 0 to 3 at stage 6: nine loads, 214 s of carrying sprinting (266 s walking), no
  loaded leg over 34 s (42 s walking); the whole loop's walking and raising about 7.7 minutes plus its fights.

## In short

- **The campaign is completable - assisted in every preset and order, and unassisted in most of them.** Final code
  (`final_after_world_a`, seed 1): five of the six preset runs reach the Stone Throne - the peaceful and mixed novices
  and all three experts (0, 1 and 2 deaths) - and so do the march-first and wood-first orders unassisted
  (`final_after_extra_orders`); assisted, all six of P38's acceptance runs complete with no death
  (`final_after_assisted`, `final_after_orders`). The three stability runs pass (below). Seeds 2-3 were not run on the
  final code; on three seeds the W23 confirmation's 21 unassisted runs reached the throne 12 times ("Every run").
- **Where it stops** (final code): the conqueror novice at **Harrok's slay** - six deaths in his duel; he yielded once,
  the Strike landed and left him 10 % of his health, and he rose and killed the giant 3.9 s later
  (`final_after_world_a/w_conqueror_novice_1`; lane balance's fix-up runs on its own code slew him on all three
  seeds) - and **the crown-first order unassisted at stage 4**: it is through Fort Aldmere's gateway now, but loses the
  Iron Regiment battle (five attempts, the Charge in two; five of its six deaths in the battle;
  `final_after_extra_orders/w_order_crown_novice_1`). W23's matrix stopped at the Matriarch's slay (five of its six
  conqueror runs), in Fort Aldmere's gateway (the crown-first order; a targeted stage-5 run too), in Harrok's duel twice
  (a mixed novice, a conqueror expert) and at the toll fort's tower archers once (a peaceful expert); the M9 gate fixed
  the gateway, the toll fort and the Matriarch's slay ("Known issues").
- **The bosses** (final code, seed 1): the Matriarch slain by the conqueror novice at its fourth attempt with three
  deaths and by the conqueror expert at its first with none, driven out at the first attempt with no death by the
  peaceful novice and expert, and at stage 4 in two attempts with one death by the wood-first order. Harrok spared by
  the novice presets with 5 and 3 deaths (a median of 4, over the plan's 1-3; with the two orders' 3 and 1, a median of
  3) and by the experts with 0 and 1, slain by the conqueror expert in two attempts with one death, and not by the
  conqueror novice (above). The Iron Regiment won assisted at the first attempt with no death (Corvane spared), lost
  unassisted at stage 4 (above).
- **It is short when played straight**: 35.3 minutes of human estimate for the novice's main path after the Valley on
  the final code (peaceful 40.1, mixed 30.5; the march-first and wood-first orders 31.2 and 29.6), against the plan's
  75-140: the bot walks from objective to objective, opens no sealed place, reads no cairn and takes no side quest.
  Only the roaming segment is inside its range.
- **Growth shows** (final code): formations hold or brace 66 % of their engaged time while their banner lives, 66 % of
  the giant's locks with a formation engaged are group or banner locks, and every run that reaches stage 6 throws the
  Moot battery's four engines. Lone humans flee or rout 31 % of their engaged time against the target's 70 %: the lone
  soldiers 65 % (about 20 s of flight before the rout P30 already gave them), the archers and mages, who keep their
  range by design, 17 % and 33 %. Among only lesser enemies the music is in combat 9 % of the time (target under 25 %:
  met; W23's 43 %).
- **Stable**: on the final code the 60-minute world run (two campaigns back to back, a third at the Moot when the time
  ran out), the 30-minute Valley run and the campaign's hand-over from the Valley all passed (`final_after_stability_a`,
  `final_after_extra_valley_stability`, `final_after_extra_campaign`): no crash, no blocked world, no duplicated
  reward, no invariant failure, no error or warning in the runs' own counts (Godot's exit report of leaked resources
  follows a campaign's result: a separate open item, below), node counts within 0.6 %.
- **CPU per tick** (the container, indicative; budget p95 8 ms): the quiet-machine captures are W23's - the world walk
  through every region at stage 6 at 5.89 ms, the 40-member formation stress with two siege engines at 4.39 ms, the
  unreachable chase at 3.32 ms - and in the final code's full check, its slow tier at a load of about 2, the formation
  stress read 4.04 ms. The final measurement's campaign runs shared the 4 CPUs with other work (a load of 1.5-20.5):
  the median run's p95 8.84 ms, at most 14.89 ms - not a capture. The worst streaming work frame is a props part's text
  parse (12.2 ms on the walk headless; exports ship binary scenes).
- **Readability**: about one hit in seven that the giant takes in the world comes from an attacker off camera at its
  windup (final code: median 14 %, `final_after_world_a`; W23's matrix 16 %), in the Valley one in five (20 %,
  `final_after_valley_a`); the threat cues are proven present and directional by the audio suites - their effect on
  people is NOT RUN.
- **The Valley** (final code, `final_after_valley_a`): the novice's six runs on seeds 1-2 all complete with 0-1 deaths,
  none at the Ogre King, in a median 13.6 minutes of human estimate, and the four outcomes complete assisted with no
  death. Five of the six part from W23's runs where the road patrol's and the ruins' archers and mages now shoot from
  inside their leash (the final round's firing-point rule); no item crossed its target. The last 30-run Valley matrix
  is W23's (below): the stage-3 flee share under its target there (38 % on seeds 1-3) and 45 % in the final code's six.

## How these numbers were made

Every number comes from a headless run of the game itself in the development container (Godot 4.6.3,
`--fixed-fps 60`, a debug build, 4 shared CPU cores, no GPU), unless a section names another source.

- **The final code.** The M9 gate's final measurement ran on `7502770` (tag `m9-gate-fixed`: the four gate lanes, the
  integration, the catch-up and the final round; `docs/systems/P39.md`, "M9 gate (the final round)") from the main
  checkout, read-only, three Godot processes at a time beside other work (a load of 1.5-20.5 on the 4 CPUs), the world
  matrix on seed 1 only; its numbers are marked **Final code**.
- **The W23 code.** The merged W23 code (`wave-23`: lane P39's balance pass - three tuning iterations, its bot's
  measurement fixes and rules of play - with lane P39f's fixes and its rebuilt world), with the one defect the
  confirmation phase fixed before measuring (the Iron Regiment's phase thresholds, commit `a7da72d`: "What changed in
  tuning" below). The report of lane P39's own runs on its branch, before the merge, is in `docs/BALANCE_LOG.md`
  ("M9 (P39)"); where a result moved between the two, `docs/BALANCE_LOG.md`, "M9 confirmation", says why.
- **The bots.** The Valley bot (P17a, `scripts/debug/valley_bot.gd`) plays the prologue under a village policy
  (`help_cache`, `help_ogre`, `intimidate`, `force`); the world bot (P38, `scripts/debug/world_bot.gd`, with P39's
  measurement fixes and rules of play: `docs/systems/P38.md`, "P39 (W23)") plays the world from `--mode=world
  --new-game` (the `world_start` character: level 6, 1,050 XP, the base club, 1 iron - the Valley's worst outcome)
  to the Stone Throne, through the input router and the camera as a player's inputs would, under a preset:
  - `peaceful`: the march helped, the wood's Matriarch driven out, Harrok spared (two oaths);
  - `conqueror`: the march forced, the Matriarch slain, Harrok fought to the death;
  - `mixed`: the march intimidated, the crown's engines sabotaged, Harrok spared;
  - the three first-oath orders (`world_orders`): the march first (help, then the crown's parley), the wood first
    (drive, then the march by force), the crown first (the breach - the Iron Regiment - then the wood slain).
  Two skills (plan §5.1, decision 30): the **novice** (the balance target: 250 ms reactions, parries half the
  blockable blows, dodges 70 % of the dodgeable ones) and the **expert** (the skill ceiling). Assisted runs take a
  quarter of the damage; the balance matrix is unassisted. Both bots explore nothing by default (`--bot-explore`
  0): they walk the road graph from objective to objective, and fight any enemy aware of them within their engage
  radius on the way (28 m at stage 4).
- **The bot's rules from stage 4 shape the ability and boss numbers.** P39 did not only correct how the world bot
  measures; where P38's bot never tried something, it gave the bot rules of play (`docs/systems/P38.md`, "P39
  (W23)"): from stage 4 every slotted ability takes its turn once it has gone 20 s unused, and a lone big foe
  draws the roar and the area blows; the expert answers only the blows that can land on it and lets no arrow hold
  its own blows off; and the expert draws the Troll Matriarch to a brazier in her slay, while the novice breaks a
  brazier only when she stands beside one. The ability shares below are those rules' as much as the abilities', and
  the boss results are the bot's way of fighting the den and the duel as much as the bosses' numbers; how people
  fight them is the playtest's.
- **The human estimate**: the bot's simulated seconds plus 4 s per dialogue node, the text at 15 characters a
  second, 8 s per screen, 10 s per district or region first entered, and in the world 6 s per map screen, 4 s per
  fast travel, 5 s per place discovered and 8 s per sealed place opened. It counts no learning, searching or
  exploring, so it is a floor for a first-time player.
- **Watchdogs.** A world run stops after 6 deaths in one main-quest stage or on a stage's time limit (300 s, a
  boss stage 600 s, the oaths 900 s); a Valley run after more than 5 deaths in a stage or 240 s on one (480 s on
  the boss). A stopped run counts as not completed.
- **The batches** (`tools/run_bots.sh`, results `user://bot_runs/<tag>/<run>.json`, tables by
  `python3 tools/bot_report.py <batch> <section>`; W23's batches are kept in the confirmation phase's evidence folder,
  `m9_w23/confirm/runs/<tag>/`, the final code's in `user://bot_runs/final_after_*/` with the gate's evidence
  `m9_gate/final/measure-after/`; the commands are in `docs/BALANCE_LOG.md`, "M9 confirmation" and "M9 gate: the final
  measurement"). Three runs at a time on the 4-CPU container - W23's with nothing else running, the final code's beside
  other work - so their wall times, CPU per tick and streaming work frames are indicative; the simulated results are
  not:

| Tag | What |
| --- | --- |
| `confirm_world` | the world matrix, 21 runs: the novice and the expert on seeds 1-3 of the three presets, and each first-oath order once (the novice) |
| `confirm_ir4`, `confirm_ir5` | the crown order's battle at stage 4 (`w.order_crown:novice:2`) and at stage 5 (`w.peaceful:novice:1 --bot-oaths=march:help,crown:breach`), until the crown's oath is done |
| `confirm_world_stability`, `confirm_valley_stability`, `confirm_campaign` | plan §6.2's stability runs |
| `confirm_valley` | the Valley matrix, 30 runs: the novice on seeds 1-5 of `help_cache`, `help_ogre` and `intimidate` and on seeds 1-3 of `force`, the expert on seeds 1-3 of the four (`--timeout=1500 --autoplay=2400`) |
| `confirm_world_orders` | P38's acceptance runs: each first-oath order, the novice assisted |
| `final_after_world_a` | final code: the novice and the expert on the three presets, seed 1, unassisted |
| `final_after_assisted`, `final_after_orders` | final code: P38's acceptance runs, the novice assisted (the three presets, and each oath first) |
| `final_after_extra_orders` | final code: each first-oath order once, the novice unassisted, seed 1 |
| `final_after_stability_a`, `final_after_extra_valley_stability`, `final_after_extra_campaign` | final code: plan §6.2's three stability runs |
| `final_after_valley_a` | final code: the Valley's novice on seeds 1-2 of `help_cache`, `help_ogre` and `intimidate`, and the four outcomes assisted |

The runs replay exactly: a seeded run on the same game code gives the same ticks, so where a run here differs from lane
P39's run of the same seed, the merged code is the cause. In the world every run parts from lane P39's at its first
main-quest stage, the beacon below the shelf (the rebuilt world's navmeshes move the bot's legs from the start;
`docs/BALANCE_LOG.md`, "M9 confirmation", traces the moves that matter). In the Valley 17 of the 24 runs that lane P39's
matrix also made replay it to the tick; the other seven part from it where lane P39f's leash return acts, which a copy
of the merged code without that one commit confirms ("The Valley" below). On the final code 2 of the final
measurement's 23 re-runs replay their runs on the catch-up's code to the tick and 21 part from them, at the final
round's firing-point rule (twelve attribution runs: `docs/BALANCE_LOG.md`, "M9 gate: the final measurement").

## The campaign

### On the final code (the M9 gate's final measurement, seed 1)

`python3 tools/bot_report.py <final_after_world_a> world_runs` and `world_bosses`, with the three orders run
unassisted (`final_after_extra_orders`); "stopped" names the main-quest stage and the watchdog:

| Run | Done | Human est. (min) | Raw (min) | Deaths | Stopped at | Bosses (attempts: each attempt's lowest health share) |
| --- | --- | --- | --- | --- | --- | --- |
| w_peaceful_novice_1 | yes | 40.1 | 30.0 | 7 | | the Matriarch driven out (1: 58 %); Harrok spared (6: 50, 37, 38, 30, 40, 25 %) |
| w_conqueror_novice_1 | no | 38.5 | 29.4 | 11 | the champion (Harrok's slay: 6 deaths) | the Matriarch slain (4: 48, 22, 6, 0 %); Harrok (6: 32, 38, 40, 27, 6, 36 %; one yield, struck) |
| w_mixed_novice_1 | yes | 30.5 | 22.9 | 4 | | Harrok spared (4: 41, 62, 36, 25 %) |
| w_order_march_novice_1 | yes | 31.2 | 21.4 | 5 | | Harrok spared (4: 43, 44, 41, 25 %) |
| w_order_wood_novice_1 | yes | 29.6 | 20.1 | 3 | | the Matriarch driven out at stage 4 (2: 64, 59 %); Harrok spared (2: 60, 25 %) |
| w_order_crown_novice_1 | no | 17.6 | 12.8 | 6 | the oaths (the Iron Regiment at stage 4: 6 deaths) | the battle (5: 92, 66, 100, 100, 66 % of its bar) |
| w_peaceful_expert_1 | yes | 40.8 | 31.1 | 0 | | the Matriarch driven out (1: 58 %); Harrok spared (1: 25 %) |
| w_conqueror_expert_1 | yes | 38.2 | 28.7 | 1 | | the Matriarch slain (1: 0 %); Harrok slain (2; two yields, struck) |
| w_mixed_expert_1 | yes | 30.3 | 22.6 | 2 | | Harrok spared (2: 29, 25 %) |

P38's acceptance runs, the novice assisted (`final_after_assisted`, `final_after_orders`): all six complete with no
death - the peaceful in 33.4 minutes of human estimate, the conqueror in 29.8 (the Matriarch and Harrok slain), the
mixed in 26.6, the march first in 26.8, the wood first in 27.8 and the crown first in 42.4 (the breach, the Iron
Regiment won at the first attempt, Corvane spared; its measured run to the tick). No run of the final measurement
crashed, failed an invariant, counted an error or a warning or granted a reward twice, and no stop was `world_blocked`.
The targets of plan §6.4 on these runs, beside W23's, are in `docs/BALANCE_LOG.md`, "M9 gate: the final measurement".
The subsections below report the W23 confirmation's 21-run matrix (`confirm_world`) unless a line says **Final code**.

### Runs per preset, order and skill

`python3 tools/bot_report.py <confirm_world> world_summary`:

| Skill | Preset | Oaths (in order) | Completed | Human est. median (min) | Raw median (min) | Deaths median |
| --- | --- | --- | --- | --- | --- | --- |
| novice | peaceful | march:help, wood:drive | 3 / 3 | 42.8 | 31.9 | 4 |
| novice | conqueror | march:force, wood:slay | 0 / 3 | - | - | 6 |
| novice | mixed | march:intimidate, crown:sabotage | 2 / 3 | 32.3 | 23.3 | 6 |
| novice | march first | march:help, crown:parley | 1 / 1 | 31.4 | 21.1 | 2 |
| novice | wood first | wood:drive, march:force | 1 / 1 | 29.8 | 20.3 | 1 |
| novice | crown first | crown:breach, wood:slay | 0 / 1 | - | - | 1 |
| expert | peaceful | march:help, wood:drive | 2 / 3 | 52.1 | 41.2 | 7 |
| expert | conqueror | march:force, wood:slay | 0 / 3 | - | - | 4 |
| expert | mixed | march:intimidate, crown:sabotage | 3 / 3 | 40.1 | 31.1 | 6 |

P38's acceptance orders, the novice assisted (`confirm_world_orders`): the march first completed in 28.0 minutes of human
estimate and the wood first in 30.2, with no death; the crown first stopped on the oath stage's time limit with the
battle in its Last Stand ("The bosses", below). P38's same runs on W22 all completed. Since the M9 gate the crown first
completes again (`aldmere_e5_crown_assist`: 42.7 minutes, no death, Corvane spared at the first attempt), and on the
final code all six acceptance runs complete with no death (above).

### Every run

`world_runs` and `world_bosses`; "stopped" names the main-quest stage and the watchdog:

| Run | Done | Human est. (min) | Raw (min) | Deaths | Stopped at | Bosses (attempts: each attempt's lowest health share) |
| --- | --- | --- | --- | --- | --- | --- |
| w_peaceful_novice_1 | yes | 42.8 | 31.9 | 6 | | the Matriarch driven out (1: 59 %); Harrok spared (4: 40, 30, 40, 25 %) |
| w_peaceful_novice_2 | yes | 41.3 | 30.3 | 4 | | the Matriarch driven out (1: 58 %); Harrok spared (3: 40, 37, 34 %) |
| w_peaceful_novice_3 | yes | 43.3 | 32.4 | 4 | | the Matriarch driven out (1: 60 %); Harrok spared (3: 35, 35, 25 %) |
| w_conqueror_novice_1 | no | 20.9 | 14.2 | 6 | the oaths (the den: 6 deaths) | the Matriarch (6: 36, 9, 23, 21, 33, 14 %) |
| w_conqueror_novice_2 | no | 24.0 | 16.0 | 7 | the oaths (the den: 6 deaths) | the Matriarch (6: 36, 14, 28, 24, 26, 26 %) |
| w_conqueror_novice_3 | no | 20.5 | 14.1 | 6 | the oaths (the den: 6 deaths) | the Matriarch (6: 32, 12, 20, 32, 17, 17 %) |
| w_mixed_novice_1 | yes | 30.4 | 21.6 | 6 | | Harrok spared (5: 33, 43, 37, 38, 25 %) |
| w_mixed_novice_2 | no | 30.2 | 22.8 | 7 | the champion (6 deaths) | Harrok (6: 38, 60, 35, 33, 40, 46 %) |
| w_mixed_novice_3 | yes | 34.2 | 25.0 | 6 | | Harrok spared (5: 52, 42, 33, 40, 25 %) |
| w_order_march_novice_1 | yes | 31.4 | 21.1 | 2 | | Harrok spared (1: 25 %) |
| w_order_wood_novice_1 | yes | 29.8 | 20.3 | 1 | | the Matriarch driven out at stage 4 (1: 58 %); Harrok spared (1: 25 %) |
| w_order_crown_novice_1 | no | 15.1 | 10.5 | 1 | the oaths (stuck in Fort Aldmere's gateway) | the battle (1: 94 % of its bar) |
| w_peaceful_expert_1 | yes | 57.8 | 46.6 | 7 | | the Matriarch driven out (1: 57 %); Harrok spared (3: 43, 37, 25 %) |
| w_peaceful_expert_2 | yes | 46.3 | 35.8 | 5 | | the Matriarch driven out (1: 59 %); Harrok spared (1: 25 %) |
| w_peaceful_expert_3 | no | 39.4 | 30.7 | 10 | the oaths (the march's help: 6 deaths, the toll fort's tower archers 4) | - |
| w_conqueror_expert_1 | no | 29.1 | 22.8 | 3 | the oaths (the den's time) | the Matriarch (4: 46, 47, 37, 48 %) |
| w_conqueror_expert_2 | no | 48.4 | 38.9 | 8 | the champion (the duel's time) | the Matriarch driven out (3: 50, 43, 48 %); Harrok (6: 47, 11, 22, 30, 18, 95 %) |
| w_conqueror_expert_3 | no | 30.8 | 23.4 | 4 | the oaths (the den's time) | the Matriarch (4: 48, 50, 46, 69 %) |
| w_mixed_expert_1-3 | yes | 44.0, 31.7, 40.1 | 35.4, 24.2, 31.1 | 7, 1, 6 | | Harrok spared (3, 2, 4 attempts) |

Harrok yields at 25 % of his health or his third poise break: the peaceful and mixed runs then spare him, the
conqueror runs strike and fight on to the death. The conqueror expert who drove the Matriarch out had burned all three
braziers before her slay (she flees then). No run crashed, met an invariant failure, an error or a warning, or granted
a reward twice; no stop was diagnosed `world_blocked` (each was `bot_failed`: a road route existed and the stage could
still be completed).

### The segments against the plan's pacing (§5.15)

Plan §6.4 judges each segment by the novice's median over the seeds: the policy presets' completed novice runs
(`world_targets`: the peaceful and mixed novices, five runs, as no conqueror novice completed). Beside it, the median
over every completed run of the matrix (`world_segments`: those five, the two orders that completed and the five
experts). The deaths count the novice's twelve runs, then all 21:

| # | Segment | Target (range), min | Novice median: human est. / raw, min | Every completed run: human est. / raw, min | Deaths: novice runs / all runs |
| --- | --- | --- | --- | --- | --- |
| 1 | The opening (the shelf's view, the beacon, stage 4, the ancestry) | 10 (7-14) | 5.3 / 2.5 | 5.3 / 2.5 | 1 / 1 |
| 2 | The first oath | 20 (10-30) | 12.3 / 9.3 | 10.4 / 7.8 | 7 / 29 |
| 3 | The second oath | 25 (18-35) | 8.7 / 5.9 | 9.0 / 6.8 | 18 / 31 |
| 4 | Growth to 5 and 6, roaming | 15 (0-40) | 5.9 / 4.9 | 3.0 / 2.5 | 0 / 0 |
| 5 | The Stonehold (the Ironway or the Stair, the Moot, Harrok, the throne) | 24 (15-32) | 10.3 / 8.7 | 10.5 / 9.0 | 30 / 46 |
| | **The main path after the Valley** | **94 (60-140)** | **41.3 / 30.3** | **40.7 / 30.7** | 56 / 107 |

The novice's main path is 41.3 minutes of human estimate (30.3 raw), per preset peaceful 42.8 and mixed 32.3 (no
conqueror novice completed); the two orders that completed took 31.4 (the march first) and 29.8 (the wood first). In W23
the first oath's segment was inside its range for the first time: on the King's Road to Brannock the bot then passed the
Raiders' Hollow's shield wall at about 23 m and turned to fight it (`docs/BALANCE_LOG.md`, "M9 confirmation"), so the
march's meeting took a median 226 s where it took 54; since the M9 gate it walks past the wall (the march's meeting
54-144 s) and the segment is under its range again. The roaming segment (whose range starts at 0) is inside its range
too; the rest are under. **Final code** (`final_after_world_a`, the peaceful and mixed novices of seed 1): the main path
35.3 minutes (raw 26.5); the opening 4.3, the first oath 6.1, the second oath 10.9, the roaming 3.5 and the Stonehold
10.6 - only the roaming segment in its range; the mixed novice's crown sabotage took 783 s, three stuck moments of it at
the war camp's south edge ("Where the giant got stuck"). The bot walks straight from objective to objective: a person
reads the map, follows the compass, explores, opens sealed places and takes side quests, none of which the main path
asks for. Exploring 30 % of each oath region's places added 3.5 minutes to one run in lane P39's measure
(`p39_explore30`). Only a timed human run can say how long the campaign is.

### The bosses

| Boss | Measured (`confirm_world`, novice unless named) | Plan §6.4 |
| --- | --- | --- |
| **Harrok the Unbowed** (the Moot's ring, stage 6) | deaths per duel: 3, 2, 2 (peaceful), 4, 6, 4 (mixed; the second stopped on its sixth) and the orders' 0 and 0 - median 2.5, won in 7 of 8; the first tries end at 33-52 % of his health; the mixed experts spare him in 2-4 attempts with one to three deaths, the peaceful experts in 1 and 3; the one conqueror expert who reached him brought him to 11 % and died five times in the duel. **M9 gate** (fix-up 1, on the lane's own code: the Strike lands before he rises, leaving him 10 % of his health): slain by the conqueror novices with 3, 2 and 3 deaths (before the fix-up six each, no slay). **Final code** (`final_after_world_a`, seed 1): spared by the peaceful and mixed novices with 5 and 3 deaths and by the experts with 0 and 1, by the march-first and wood-first orders with 3 and 1 (`final_after_extra_orders`); slain by the conqueror expert in two attempts with one death; **not slain by the conqueror novice** - six attempts down to 6-40 % of his health, one yield struck (the blow landed: 510), and the risen Harrok killed it 3.9 s later | 1-3 per boss sequence: **missed** on the final code (spared: median 4 for the novice presets, 3 with the orders; slain: 6, not won) |
| **The Troll Matriarch** (the den, stages 4-5) | driven out: at the first attempt in all six runs that drive her out (stage 4 in the wood-first order, stage 5 for the peaceful novices and experts), no death in the den; slain: by no novice at stage 5 - six attempts on each of three seeds, every one into her phase 2, the lowest 9, 14 and 12 %, six deaths each (her frenzy 7, the whelps 7 - six swipes and one she threw - her stomp 3 and her sweep 1 of the 18) - and by no expert: four, three and four attempts at 37-50 %, two runs on the den's time limit, the third drove her out after burning the braziers. **M9 gate** (her phase 2 13 hp/s, one whelp, the frenzy 35 + 40 with a 3.0 s punish window): slain by the conqueror novices with 3, 2 and 1 deaths (`gate3_world`) and by the conqueror experts in two runs of three (at the second attempt and the first; the third drove her out at its first attempt, at 49 %). **Final code** (seed 1): slain by the conqueror novice at its fourth attempt with three deaths (48, 22, 6, 0 %) and by the conqueror expert at its first with none; driven out at the first attempt with no death by the peaceful novice and expert (58 %), and at stage 4 in two attempts with one death by the wood-first order (`final_after_extra_orders`) | 1-3: the slay **met** on the final code (3); the drive-out under the range (0; 0.5 with the wood-first order) |
| **The Iron Regiment** (Fort Aldmere's bailey, the crown's breach) | the phase thresholds are fixed (the Charge at 70 % of the bar, the Last Stand at 50 %: "What changed in tuning"); at stage 4 (`confirm_ir4`) six attempts at 78-91 % of the bar, the fort's ballistae five of six deaths (74 % of the damage taken in the battle), the Charge never begins; the matrix's crown-first run and the stage-5 run (`confirm_ir5`) stopped on stucks in the fort's gateway, against the gate garrison's pike formation; assisted (`confirm_world_orders`), the Charge began at 621 s and the Last Stand at 760 s (the bar at 0.50) and again at 1,081 s, but the giant died in the Last Stand both times (a rider's charge, a ballista) and the oath's 1,320 s ran out. Since the M9 gate (the gateway clear, the gate bastions' two ballistae holding their fire until the Charge as plan §5.13 has it): assisted, won at the first attempt with no death (`aldmere_e5_crown_assist`); unassisted at stage 4 (`aldmere_e5_ir4`) six deaths, the bar at 0.79 at best - each attempt breaks the gate again under the garrison's arrows and bolts and enters the bailey with 205-401 of 1,160 health; at stage 5 (`aldmere_e5_ir5`) the Charge in two attempts of four (the bar at 0.64, 0.63; the riders ended both), six deaths, two of them outside the broken gate to the garrison the breach roused, beside the waystone the reload gives back. The battle tells the giant which ballistae shoot ("Smash the ballistae: two shoot now, two more at the Charge."). Since lane ironreg (the breach kept through a death, the garrison at its posts after it, the phases by the units whatever becomes of the ballistae): at stage 5 (`ironreg_after_ir5`) **won** at the third attempt - the Charge in all three, the Last Stand in the third, Corvane spared - with two deaths in the battle (a rider's charge, the west bastion's ballista); at stage 4 (`ironreg_after_ir4`) every attempt after the first enters the bailey with 641-696 of 1,160 health and two reach the Charge (0.69, 0.65), but six deaths, four of them to the inner pair's ballistae. **Final code**: assisted, won at the first attempt with no death, Corvane spared (`final_after_orders`); unassisted at stage 4 (`final_after_extra_orders/w_order_crown_novice_1`, seed 1) lost - one death at the gate (a wall archer), then five attempts at 92, 66, 100, 100 and 66 % of the bar, the Charge in two, in two others the Wall's pikes killing the giant in the gateway's inner mouth before the bar moved; the ballistae 65 % of the damage taken in the battle, the pikes three of its five deaths there | **miss** at stage 4 on the final code (5 deaths in the battle, not won); stage 5 unassisted (lane ironreg's runs): 2 deaths, **met**, not measured on the final code |

**The den without its trunks.** Lane P39's expert drew the Matriarch to a standing brazier before breaking it (the
lure) and slew her in two runs of three. Lane P39f's rebuild cleared the places' clearings of scenery, and the den lost
15 trunks within its 45 m arena, three of them 3-6 m from the braziers; on the cleared den the lure no longer pays.
The novice fights her where she stands and breaks a brazier only when she stands beside one (lane P39's fix-up 1),
and is where lane P39 left it: a narrow miss at stage 5 that the bot's way of fighting the den decides as much as her
numbers (her phase-2 regeneration, frenzy and whelps are the levers). M9 gate: her phase 2 was eased (above) and the
novice slays her; the expert's lure, unchanged, draws her to the braziers again and the conqueror experts slay her in two runs of three (the third drives her out).

### Deaths by region, boss and cause

`world_deaths` and the killers' world ids, the novice's twelve runs (56 deaths):

| Where | Deaths | What killed |
| --- | --- | --- |
| The Stonehold | 30 | Harrok 21 (his overhead chop 14, the Moot's falling stones in his phase 2 3, his frenzy 3, his charge 1); the clan scouts 8 (a rival scout giant's axe 6 - the placed scout and a wandering one - and a scout's dire wolf 2); the Moot battery's catapult 1 |
| The Greywood | 18 | the den, all in the three conqueror slays (the Matriarch's frenzy 7, stomp 3 and sweep 1, the whelps 7 - six swipes and one she threw) |
| The Crownmarch | 7 | the Raiders' Hollow 6 (its archers 3, its shield wall's brace and bash 3) and a scout's brace 1 |
| The Aldmere March | 1 | the north-east bastion's ballista (the crown-first run) |

By segment: the opening 1, the first oath 7, the second 18, the Stonehold 30; outside the bosses' fights no novice
segment had more than two deaths (plan §6.4: at most 2, **met**). The experts' 51 deaths: the Crownmarch's 23 (the
toll fort's tower archers 10 and pikes 4 in the peaceful runs' help, the Raiders' Hollow 9), the Stonehold's 16
(Harrok 12, the clan scouts 3, the battery 1), the Greywood's 8 (the den) and the Aldmere March's 4 (the war camp's
riders 2 and ballista 1 and a wandering pike column in the mixed runs' sabotage).

**Final code** (the three novice runs of `final_after_world_a` and the three unassisted orders of
`final_after_extra_orders`, 36 deaths): the Stonehold 23 (Harrok 18 - his chop, his frenzy and the Moot's stones - and
a rival scout giant 5, one in every run that reached stage 6), the Aldmere March 6 (the crown-first order: the Iron
Regiment's pikes 3, the north-west fort ballista 1 and a rider 1 in the battle, a gate wall archer 1), the Greywood 5
(the den 4 - the Matriarch 3, her whelp 1 - and a wander troll 1) and the Crownmarch 2 (a Crownmarch raider mage, in
the peaceful novice's and the march-first order's march). Outside the bosses' fights no novice segment had more than
one death (met). The experts' 3: Harrok twice and a Stonehold wander troll.

### Growth: does the giant's size change the fights at stages 4-6?

| Measure (plan §6.4, §5.14) | Target | Measured (`world_targets`, the 18 preset runs pooled) |
| --- | --- | --- |
| Formations hold or brace while their banner lives (share of their engaged time) | at least 50 % | 79 %. **Final code** (`final_after_world_a`, the six runs pooled): 66 % |
| The giant's locks with a formation engaged that are group or banner locks | at least half | 89 %. **Final code**: 66 % |
| Engines thrown per run that reaches stage 6 | at least 2 | 4 in 11 of 12 runs; none in `w_peaceful_expert_2` (below). M9 gate: 4 in every run reaching stage 6 (ten of ten), on the walk to the Moot. **Final code**: 4 in each of the six runs |
| Lone humans flee or rout (share of their engaged time) | at least 70 % | 4 %; the lone soldiers 0 % of 371 s (P30 already routed an aware lone soldier facing a stage-4 giant at once; a rout is unseen by the measure). M9 gate: 27 % on lane balance's fix-up code (25 % on its earlier runs); the lone soldiers 65 % of 751 s (66 % of 803 s) - about 20 s of flight before the same rout, their non-flee time unchanged (286 -> 276 s on the lane's runs); archers keep their range by design. **Final code**: 31 % - the lone soldiers 65 % of 367 s, the archers 17 % of 974 s, the mages 33 % of 248 s |

**Formations and engines** (`world_formations`, `world_siege`; the novice's twelve runs): every completed run broke 3-5
formations and seized and threw the Moot battery's four engines (two ballistae, two catapults); the mixed runs also
wrecked the war camp's four engines in the sabotage and the Ballista Ridge's three on the way (11 engines each); the
crown-first run felled three banners at the fort before its stop. Of the 14 runs that reached stage 6, 13 threw four
engines - in four during the walk from the Standing Stones to the Moot, in the rest during the duel's stage, after a
death in it. `w_peaceful_expert_2` spared Harrok at its first attempt and never came back: on the merged world the walk
to the Moot passes the battery 50 m off, just beyond the bot's siege reach of 45 m, while the battery fires on it (15
shots in that run).

| Run | Formations seen | Group-lock share | Banners felled | Broken | Routed | Sweeps | Engines destroyed / thrown | Engine shots at the giant | Damage from engines | Wander spawns |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| w_peaceful_novice_1 | 2 | 0.78 | 3 | 3 | 2 | 3 | 4 / 4 | 28 | 773 | 17 |
| w_peaceful_novice_2 | 4 | 0.77 | 2 | 5 | 1 | 2 | 4 / 4 | 21 | 243 | 17 |
| w_peaceful_novice_3 | 2 | 0.75 | 2 | 5 | 2 | 2 | 4 / 4 | 22 | 509 | 20 |
| w_conqueror_novice_1 | 0 | 1.00 | 1 | 1 | 1 | 10 | 0 / 0 | 0 | 0 | 5 |
| w_conqueror_novice_2 | 0 | 0.64 | 1 | 2 | 0 | 10 | 0 / 0 | 0 | 0 | 7 |
| w_conqueror_novice_3 | 0 | 0.86 | 1 | 1 | 1 | 10 | 0 / 0 | 0 | 0 | 5 |
| w_mixed_novice_1 | 4 | 0.84 | 1 | 3 | 2 | 5 | 11 / 4 | 43 | 1,233 | 9 |
| w_mixed_novice_2 | 5 | 0.63 | 1 | 2 | 0 | 6 | 11 / 4 | 47 | 1,271 | 10 |
| w_mixed_novice_3 | 3 | 0.81 | 0 | 3 | 2 | 8 | 11 / 4 | 23 | 728 | 12 |
| w_order_march_novice_1 | 2 | 0.79 | 2 | 3 | 2 | 0 | 4 / 4 | 7 | 266 | 10 |
| w_order_wood_novice_1 | 2 | 0.60 | 1 | 3 | 0 | 1 | 4 / 4 | 7 | 110 | 13 |
| w_order_crown_novice_1 | 0 | 0.74 | 3 | 3 | 1 | 0 | 0 / 0 | 8 | 255 | 6 |

The AI states at stages 4-6 (`world_states`, the novice's twelve runs pooled; "as formation" is the share of the
archetype's engaged time spent in a formation, "as crew" serving an engine, "harass" a rider's or a wolf's circling,
"spread" and "kite" the shooters keeping their range):

| Stage | Archetype | Engaged (s) | Approach | Attack | Recover | Staggered | Hold | Reposition | Flee | as formation | as crew | other behaviour |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 4 | soldier | 10,205 | 1 % | 1 % | 1 % | 6 % | 78 % | 0 % | 13 % | 95 % | 2 % | - |
| 4 | archer | 2,457 | 43 % | 30 % | 16 % | 2 % | - | - | 5 % | - | - | spread 98 % |
| 4 | mage | 580 | 31 % | 38 % | 24 % | 4 % | - | - | - | - | - | kite 100 % |
| 4 | ogre | 513 | 21 % | 48 % | 17 % | 10 % | - | - | - | - | - | - |
| 5 | troll | 2,823 | 24 % | 40 % | 14 % | 8 % | - | 13 % | - | - | - | - |
| 5 | soldier | 1,819 | 0 % | 0 % | 0 % | 5 % | 83 % | - | 11 % | 54 % | 46 % | - |
| 5 | cavalry | 353 | 28 % | 58 % | - | 1 % | - | 11 % | 1 % | - | - | harass 100 % |
| 5 | wolf | 290 | 38 % | 21 % | 0 % | 2 % | - | 13 % | 24 % | - | - | harass 100 % |
| 5 | archer | 239 | 47 % | 17 % | 8 % | 5 % | - | - | 22 % | - | - | spread 100 % |
| 5 | rival giant | 218 | 24 % | 57 % | 13 % | 3 % | - | - | - | - | - | - |
| 6 | soldier | 3,512 | 0 % | - | - | 7 % | 78 % | - | 16 % | 85 % | 15 % | - |
| 6 | rival giant | 1,175 | 17 % | 66 % | 11 % | 5 % | - | - | - | - | - | - |

What the numbers say, stage by stage:

- **Stage 4**: humans fight in formations (95 % of the soldiers' engaged time is in one) and hold or brace (78 %):
  the pike and shield walls meet the giant at its shins, and the giant locks them as one target. Archers and mages
  keep their range and their spread. Lone soldiers did not flee before the M9 gate: a lone soldier's awe costs 35 of
  its 70 morale, which leaves it above its flee threshold - but P30's outmatched rule already routed an aware lone
  soldier facing a stage-4 giant at once and for good, and a rout is unseen by the measure; the lone soldiers' 30-40 s
  a run with no fleeing were the Millford raiders busy with folk and houses near the giant (most of the lone humans'
  engaged time is the toll fort's tower archers', who hold their tower by design, and the Raiders' Hollow's archers
  and mage). M9 gate: an awe tier sends the soldier into about 20 s of visible flight before the same rout.
- **Stage 5**: the trolls are the den's and the Greywood's (they flank: 13 % repositioning); nearly half the soldiers'
  time is crews' (the war camp's and the Moot battery's engines), riders charge and wheel, archers flee a fifth of
  their time, and the clan scouts - rival giants - meet the giant on the Ironway.
- **Stage 6**: a sixth of the soldiers' time is flight (16 %) and the giant throws the Moot battery's engines at their
  own lines; the only equals are the clan giants (66 % of their time attacking).

### Abilities

The world bot's ability rotation (P39: a slotted ability unused for 20 s is used on the fight's target) uses most
abilities, but Rampart Grip was never used when ready in 12 of the 18 preset runs, Formation Sweep in 11, Titan Stomp
in 9, Earthquake in 8, Heavy Footfall and Crushing Grip in 7 (their windows come while the bot is mid-blow). Among the
novice's completed runs the largest single ability's share of the ability damage is 40-79 % (Crag Hurl, Runic Bolt);
the experts lean on Runic Bolt (up to 98 %). Plan §6.4 asks every slotted ability to be used once a run and none above
40 %: **miss**, a question about the bot's policy more than the abilities. M9 gate: Rampart Grip reads as ready only
with something to seize and each slotted ability is tried at its first free tick. Never used when ready in the gate's
ten runs on lane balance's fix-up code: Earthquake in 9 of them, Formation Sweep in 5, Titan Stomp in 4, Sweeping
Blow in 3, Crushing Grip in 1 (ten runs reach stage 6 now, five before, and Earthquake is a stage-6 ability); the
largest share 63 % (Runic Bolt, `w_peaceful_expert_1`; on the lane's earlier runs 51 %, Crag Hurl). **Final code**
(`final_after_world_a`, seed 1): never used when ready - Earthquake in all six runs, Formation Sweep and Titan Stomp
in 3, Rampart Grip in 2, Crushing Grip, Crag Hurl and Sweeping Blow in 1; the largest share 59 % (Runic Bolt,
`w_peaceful_expert_1`), the novices' 28-52 % - **miss**.

### Discoveries, sealed places, cairns and fast travel

| Measure | Measured |
| --- | --- |
| Places discovered (of the world's 48) | 21-22 in the completed novice runs that take the wood's oath (the shelf's vista, the three shrines on the way, the settlements, the camps, the den, the Raiders' Hollow, waystones, the gate and the boss's ring), 18 in the mixed and march-first runs, 10-17 in the runs that stop early; the experts 10-25. **Final code**: 17-22 in the runs that reach the Moot, 10 in the crown-first order's stop (`final_after_world_a`, `final_after_extra_orders`) |
| Sealed places opened, cairns read | none: the bot does not seek them (P38's known gap); the journal and the map list them |
| Fast travel | none in the matrix's 21 runs, nor in the final measurement's 28: every far goal of the main path is a first visit, and a death's reload puts the giant beside its fight; the waystones and shrines within 50 m of the way are walked into |
| Map screens | none (the bot reads the world index; a person opens the map: 6 s each in the estimate) |

### The music's intensity

The share of each stage's time in each intensity (`world_music`, the novice's twelve runs pooled):

| Stage | Seconds | Explore | Danger | Combat |
| --- | --- | --- | --- | --- |
| 3 (the opening) | 1,762 | 37 % | 63 % | - |
| 4 | 5,783 | 40 % | 17 % | 43 % |
| 5 | 5,868 | 40 % | 15 % | 45 % |
| 6 | 2,520 | 4 % | 2 % | 94 % |

Stage 6 is the Stonehold's fights - the Moot battery, the Moot's clan giants and Harrok - so its music is combat almost
throughout; stage 5 holds the conqueror novices' long fights in the den. **Among only lesser enemies** (stages 4-6, none
of them taller than the music's lesser height ratio of the giant), the music was in combat 43 % of the time over the 18
preset runs (the novice's twelve runs: 42 % of 483 s; target under 25 %: **miss**); the rest danger. §5.14 asks that
lone humans no longer raise combat music from stage 4; the intensity rules are P28's mix data. M9 gate: the combat
radius is capped at 40 m from a 10 m giant (the bot's own engaged radius), and the gate's ten runs spend 15 % of the
lesser-only time in combat on lane balance's fix-up code (11 % on its earlier runs, 32 % on the same seeds
before) - **met**. The cap is a part of that drop, not all of it: the music changes nothing in play, so a run replays to
the tick with the cap taken out, and `w.mixed:novice:1` is then in combat 100 % of its 21 s among only lesser enemies
(68 % with the cap), `w.peaceful:expert:1` 17 % both ways. Most of the drop is the runs themselves: fewer and shorter
fights among lesser enemies (the Raiders' Hollow no longer fought on the road, lone soldiers that flee). The mixed runs
stay mostly in combat among lesser enemies (68 % and 95 %): hits (a blow keeps the music in combat 5 s) and the music's
hold after a fight (6 s), P28's rules (`docs/BALANCE_LOG.md`, "M9 gate", "The music among lesser enemies"). **Final
code** (`final_after_world_a`, seed 1, with the final round's rule that a hostile crewed engine's landed shot raises
combat as its crew's hit): 9 % of the lesser-only time in combat - **met** (W23's seed 1: 43 %). Most of the move is the
runs' own play (`w_mixed_expert_1` spent 169 s among only lesser enemies, 4 s of it in combat, against 42 s with 19 s on
the catch-up's code; `w_mixed_novice_1` 67 s with 20 s); the engine-hit rule alone moved the identically played
crown-first order's combat by 0.1 s.

### Readability

- **Off camera**: the share of the hits the giant takes from attackers outside the camera's view at their windup:
  median 16 % over the 18 preset runs (pooled 16 % of 5,599 hits; the novice's twelve runs 15 %, at most 24 % in one
  run; the experts' nine 18 %); 4 hits landed within 0.45 s of their telegraph. Target under 20 %: **met**. In the
  Valley (`confirm_valley`): 19 % (the median of the 30 runs; at most 29 % in a run), as in lane P39's matrix.
  **Final code**: the world median 14 % (pooled 11 % of 1,028 hits; `final_after_world_a`), met; the Valley's six
  novice runs 20 % (`final_after_valley_a`), on the target's line.
- **The audio caveat.** The threat cues (the far threat stings, the incoming whistles of the engines' shots, the
  siege and formation calls) are proven present for every threat and placed in the direction of their source by the
  audio suites (`test_threat_cues`, the world audio coverage suites, P21 and P28); **whether people notice and use
  them is NOT RUN** (the listening pass and the usability sessions are the owner's: `docs/USABILITY_SCRIPT.md`).
  The bots do not hear: they read telegraphs and windups.

### Streaming and performance

The plan §6.3 captures, with their commands, are in `docs/PERFORMANCE.md`, "The M9 confirmation":

| Capture | What it shows | Budget |
| --- | --- | --- |
| **The world walk** through every region at stage 6, carried at 16 m/s (a 5,531 m tour: the Kingsgate shelf, Brannock's green, a border walk, the Drowned Steps, the Greywood and Hollowmere, Aldmere's fort gate and the Ironway, Skarn and Harrok's Hall) | headless: streaming work p50 0.51 / p99 6.97 / max 12.19 ms (the max a props part's text parse), 62 loads, 56 unloads, 0 thrash, the least margin 250.3 m, at most 16 chunks loaded; CPU per tick p50 2.89 / p95 5.89 / max 30.5 ms; path queries per tick p95 1, at most 4. Rendered (Xvfb, `low`, the loads on the loader thread): work p99 4.12 / max 4.77 ms; draw calls p50 39, max 91 | streaming 4 ms a frame, margin 200 m, thrash 0, CPU 8 ms: the margin, thrash and CPU met; the work frame not (12.2 ms headless against §6.4's 12, 4.8 ms rendered against §5.2's 4) |
| **The unreachable chase** (P24b's slow test: 20 soldiers chasing a giant in deep water) | CPU per tick p95 3.32-3.33 ms over three runs; at most 8 re-paths a tick | 8 ms: met |
| **The formation stress** (40 members at tier 0 and two crewed siege engines shooting) | CPU per tick p95 4.39 ms headless, 5.47 rendered; draw calls p50 63, max 100; both engines crewed and shooting (7 bolts and 5 stones in 60 s) | 8 ms, 250 draw calls: met |
| **The bot batches** by region (the matrix's 21 runs, three at a time) | CPU per tick p95 by region, the median run: the Crownmarch 7.5, the Greywood 6.0, the Aldmere March 9.8, the Stonehold 7.7 ms; the largest 12.5 ms (the war camp's sabotage, the mixed runs) and 10.0 ms (the peaceful experts' long Crownmarch fights); whole runs 6.4-10.6 ms | p95 8 ms: met in the Greywood and the median run of the Crownmarch and the Stonehold, **not met** in the Aldmere March's fights and the slower runs |

In every campaign run the loaded margin stayed at 252.7-255.3 m with no thrash (`world_streaming`); the worst work
frame was 17.9-33.9 ms in the runs (three at a time on four CPUs; plan §6.4: at most 12 ms headless, **not met**),
its heaviest steps a props part's load. The web (headless Chromium with software WebGL) is in `docs/PERFORMANCE.md`,
"The M9 confirmation": the release pck 16.67 MB of the 23 MB budget in two parts; the world, stream and audio checks;
real browsers and GPUs are NOT RUN.

**Final code** (the final measurement's runs beside other work, a load of 1.5-20.5 on the 4 CPUs - not a capture):
CPU per tick p95 the median run 8.84 ms, at most 14.89 ms (`w_conqueror_expert_1`, at a load of 9.4-19.0); by region
the median run's 7.43 ms in the Crownmarch, 5.67 in the Greywood, 8.46 in the Aldmere March and 6.20 in the Stonehold;
the worst work frame 18.5-26.7 ms a run; the margin at least 253 m, no thrash (`final_after_world_a`). The final
code's full check ran its wall-clock budget suites at a load of about 2 (under the CPU count, where over budget fails):
the formation stress 4.04 ms with two crewed engines and 3.23 ms for 40 members, the unreachable chase within its 8 ms
(`docs/systems/P39.md`, "M9 gate (the final round)"). The quiet-machine captures are the release's.

### Stability (plan §6.2)

| Run | Result |
| --- | --- |
| **The world, 60 minutes** (`--preset=world_stability`: the assisted novice, `--bot-loop` through the presets from `--mode=world --new-game`, 3,600 s; `confirm_world_stability`) | **passed**: two campaigns completed back to back (peaceful in about 1,480 s, conqueror in 1,430 s) and the third (mixed) at its grow6 stage at the end; no death; exit 0; no breach, no `world_blocked`, no duplicated reward, no invariant failure (the lock and targeting invariant included); 3 loads at the Kingsgate shelf, 1,107 / 1,114 / 1,107 nodes (0.6 %), 0 orphans; 0 errors, 0 warnings on the run's own counter (the exit report after each completed campaign is a separate open item: below); the last campaign's 5 stuck moments all recovered, no teleport; CPU per tick p95 6.93 ms; 2,305 s of wall |
| **The Valley, 30 minutes** (`--preset=stability`; `confirm_valley_stability`) | **passed**: three slices completed (help_cache 507 s, help_ogre 473 s, intimidate 490 s) and the fourth under way; 4 loads, 1,554 / 1,561 / 1,561 / 1,561 nodes (0.5 %); 0 errors, 0 warnings on the run's own counter, no death; CPU per tick p95 6.52 ms |
| **The campaign's hand-over** (`w.campaign:novice:1:assist`: the Valley's New Game, the Kings' Door, the world; `confirm_campaign`) | **passed**: the Valley in 504 s, Edda met at 765 s, the Stone Throne at 1,972 s (1,129 s of wall), 0 errors, 0 warnings on the run's own counter (the exit report after the completed campaign: below), no death; its two loads are two levels (the Valley 1,554 nodes, the world 1,109) |

Godot prints its exit report of leaked resources after each full campaign's result (static caches holding their
scenes at quit): it comes after the run's own error count and is lane P39f's recorded item. The 0 errors and 0 warnings
above are the run's own counter; the process's exit report is a separate open item (FOLLOWUPS, "From the M9 gate review (lane review)", owner P40; M9 gate, lane review).

**Final code**: all three passed again. The world's 60 minutes (`final_after_stability_a`): the peaceful campaign in
1,420.4 s, the conqueror's in 1,163.3 s, the mixed one at the Moot when the 3,600 s ran out; no death and no teleport;
nodes 1,107 / 1,114 / 1,107 after its three loads; 0 errors and 0 warnings; stuck moments 9, 8 and 7, all recovered.
The Valley's 30 (`final_after_extra_valley_stability`): help_cache in 509.8 s, help_ogre in 481.5 s, intimidate in
416.1 s and a fourth under way; nodes within 0.5 %; no death. The hand-over (`final_after_extra_campaign`): the Valley
in 508.8 s, Edda's offer of help at 652.6 s, the Stone Throne at 2,045.3 s (48.2 minutes of human estimate); no death.
Their CPU per tick (17.32, 13.21 and 6.43 ms p95) is a shared machine's.

**Where the giant got stuck** (`world_stuck`, the matrix's 21 runs; a stuck moment is no progress toward the objective
for 6 s): 227 moments: recovered by a sidestep and jump 192, a replan 31 and a teleport 3 (the war camp's entrance and the
fort's gateway in the crown-first run, the Stone Throne's ring in `w_peaceful_novice_2`), and the one in Fort
Aldmere's gateway that stopped the crown-first run. The busiest places are the Raiders' Hollow beside the King's Road
((-125, 575) and (-75, 575): 47, the bot fighting the Hollow on its way), the war camp's south entrance ((525, 175):
30, the giant pressing on the camp's neutral shield wall on the road), the Moot battery's plateau ((-225, -575):
15, the walk to the Moot) and Fort Aldmere's gate ((675, -75) and (625, -75): 8). Since the M9 gate the camp's wall
stands off the road and the gate garrison beside the gateway's approach: in the crown runs measured since, none at the
gate needed a teleport, and the camp's wall held the giant only where the bot cuts from the road toward the Aldmere
road's waystone (5-6 s, in two sabotage runs of three; the old post held one about 60 s on the road)
(`docs/BALANCE_LOG.md`, "M9 gate (lane aldmere)"). Since lane ironreg the wall stands off that line too, and the
same three sabotage runs met it nowhere (`docs/BALANCE_LOG.md`, "M9 gate (lane ironreg)").

**Final code** (`final_after_world_a`): 52 moments in six runs, all recovered - 47 by a sidestep and jump, 3 by a
replan, 2 by a far replan, no teleport - and 13 more in the three unassisted orders (all by a sidestep and jump). The
busiest cells: the Moot's ring in Harrok's duel ((-175, -625): 5), (-475, 225), (425, 275) and (75, 475) (4 each), the
Raiders' Hollow beside the King's Road ((-75, 575) and (-125, 575): 5) and **the war camp's south edge** ((525, 75): 4 -
three in `w_mixed_novice_1`'s sabotage, at x 513-541, z 57-74, one in `w_mixed_expert_1`'s). The south edge is new on
the final code: the mixed novice's sabotage took 783 s against 546 s on the catch-up's code (FOLLOWUPS, "From the M9
gate's final measurement"). The crown-first order's three in the gateway's inner mouth were where the Wall's pikes
killed it ("The bosses"). Of the final measurement's 28 runs one needed a teleport: the assisted crown-first order,
once, at the Stone Throne's ring.

## The Valley (the prologue)

The Valley's report of P17b and the M6 gate, run again on the merged code: the 30-run matrix `confirm_valley` (the
novice on seeds 1-5 of `help_cache`, `help_ogre` and `intimidate` and on seeds 1-3 of `force` - P17b's
`--preset=balance` - and the expert on seeds 1-3 of the four; unassisted, three at a time). Lane P39's tuning does not
act in the Valley (its data is the world's bosses, engines and the Matriarch; its bot changes act from stage 4 or in the
world). Of lane P39f's changes one does: the leash return (a member sent home rides round a body in its way, and after
six path failures ends its return and fights on). So 17 of the 24 runs that lane P39's matrix also made
(`p39_iter0_valley`: the novice and the expert on seeds 1-3) replay it to the tick - the same simulated seconds, kills,
hits and world flags - and the other seven (six of the expert's and one of the novice's) part from it in the ruins'
courtyard or on the way back, where the ruins' patrol and gate guards walk home past the giant. Played again on the
merged code with only that commit (`0445b85`) reverted, in a copy of the tree (`m9_w23/confirm/leash/`), three of the
seven - the expert's `help_cache` seed 2 and `intimidate` seed 1 and the novice's `intimidate` seed 3 - replay lane
P39's runs to the tick: the leash return is the cause, and it moved no item. The tables below are the 30 runs unless
they say otherwise; on seeds 1-3 alone every novice number is lane P39's.

### On the final code (`final_after_valley_a`)

The novice's six runs on seeds 1-2 of `help_cache`, `help_ogre` and `intimidate`, and the four outcomes assisted on
seed 1, made again on the final code:

| Measure (the six novice runs) | Final code | The same six runs on W23 (and to the tick on the catch-up's code) |
| --- | --- | --- |
| Completed | 6 / 6 (2 / 2 a policy) | the same |
| Human estimate median (raw), min | 13.6 (8.9) | 14.2 (9.1) |
| Deaths | 0-1 a run (`intimidate_novice_1`: a ruins soldier), none at the Ogre King (one try each) | 0-2 (`intimidate_novice_1` 2, `help_cache_novice_1` 1), none at the boss |
| Damage / max health, median: the forest, the village, the ruins | 1.12, 0.36, 0.81 | 1.12, 0.36, 0.93 |
| The boss's damage per attempt | 0.90 | 0.97 |
| Soldiers in FLEE or ROUTED at stage 3 / in HOLD at stage 2 | 0.45 / 0.59 | 0.41 / 0.58 |
| Hits from attackers off camera (median share) | 0.20 | 0.20 |

The four outcomes assisted complete with no death (help_cache 13.3, help_ogre 12.5, intimidate 11.5 and force 13.1
minutes of human estimate). Five of the six novice runs part from W23's where the road patrol's and the ruins' archers
and mages now pick firing points inside their leash (the final round's firing-point rule: with it taken out,
`intimidate:novice:1` plays its measured run again past the parting); `help_ogre_novice_2` replays its run to the tick.
No item crossed its target. The Valley's 30-minute run passes on the final code ("Stability", above).

### Per policy and skill

| Skill | Policy | Completed | Human est. median (min) | Raw median (min) | Deaths median (boss) |
| --- | --- | --- | --- | --- | --- |
| novice | force | 3 / 3 | 14.9 | 11.0 | 0 (0) |
| novice | help_cache | 5 / 5 | 15.2 | 10.0 | 0 (0) |
| novice | help_ogre | 5 / 5 | 14.0 | 9.0 | 0 (0) |
| novice | intimidate | 5 / 5 | 13.2 | 8.9 | 0 (0) |
| expert | force | 2 / 3 | 18.0 | 14.5 | 0 (0) |
| expert | help_cache | 3 / 3 | 18.8 | 13.9 | 0 (0) |
| expert | help_ogre | 3 / 3 | 17.2 | 12.3 | 0 (0) |
| expert | intimidate | 3 / 3 | 16.4 | 12.3 | 0 (0) |

The expert's force run on seed 2 ran out the Deadfall stage's 240 s on the way back from Kingsfall, as in lane P39's
matrix (there traced: about 206 s of the stage went to the ruins' patrol and gate guards, `p39_valley_trace`); on the
merged code it also died once on that road, to the village road's ambush archer: a slow expert fight, not a blocked
path. Every help and intimidate run ends with Thornwick at peace (24 runs); every force run ends with it hostile, as
that branch means.

### The segments against the plan's pacing (M2-M5 §4.9)

The novice's 18 runs:

| Segment | Target (range), min | Novice human est. median, min | Raw median, min | Damage / max health, median (estimate) | Deaths (all novice runs) |
| --- | --- | --- | --- | --- | --- |
| Hollow | 3.0 (2-4) | 1.6 | 0.6 | 0.05 | 0 |
| Forest | 5.5 (4-7) | 2.7 | 2.1 | 1.39 | 3 |
| Grove | 2.0 (1.5-2.5) | 0.7 | 0.2 | 0.00 | 0 |
| Village | 4.0 (1.5-7) | 2.5 | 1.3 | 0.34 | 0 |
| Ruins | 4.0 (3-5) | 2.7 | 2.3 | 1.00 | 8 |
| Boss | 4.0 (2.5-6) | 1.3 | 0.9 | 0.97 | 0 |
| Return | 3.5 (2.5-4.5) | 2.7 | 1.9 | 0.29 | 0 |

On seeds 1-3 alone (lane P39's twelve novice runs, to the tick): 14.2 minutes of human estimate and 9.1 raw, the forest's
damage 1.23 and the ruins' 1.00 of maximum health, the five deaths all in the ruins. The bot plays the slice in about 9.5
minutes of simulated time and 14.5 of human estimate (the novice's median), against the plan's 20-30; the shortfall is
where a first-time player spends time the estimate does not count: the Hollow's tutorial, the forest (learning to
guard, parry and grab), the Grove (the growth, the first boulder, the view).

### Novice versus expert

| Measure (median per run) | Novice (18 runs) | Expert (12 runs) |
| --- | --- | --- |
| Completed | 18 / 18 | 11 / 12 |
| Deaths | 0 | 0 |
| Human estimate (min, completed runs) | 14.5 | 17.2 |
| Raw simulated time (min, completed runs) | 9.5 | 12.7 |
| Damage taken | 2,854 | 1,860 |
| Parries / blocks / dodges | 4 / 30 / 3.5 | 85 / 127 / 41 |
| Light attacks / heavies / throws | 140 / 9 / 11 | 117.5 / 4 / 23 |
| Ogre King time-to-kill (s) | 38 | 61 |
| Soldier time-to-kill, stage 1 / stage 2 (s) | 25 / 12 | 36 / 33 |
| Hits from attackers off camera (share of the hits taken) | 0.19 | 0.19 |

Skill shows in defence, not speed: the expert parries about twenty times as often and takes a third less damage, but
it spends its stamina guarding, so its fights and runs are longer.

### Deaths, readability and getting stuck

- **Deaths**: the novice's eleven in 18 runs - the ruins' courtyard 8 (the sergeant's brace 4, the terrace archer's
  shot 3, the mage's slowing bolt 1) and the forest 3 (seed 5, all three policies: the forest ogre's wolf's lunge at
  the same moment); on seeds 1-3 the five of lane P39's matrix, all in the ruins. The expert's one: the force run on
  seed 2, on the way back. The courtyard (a formation that braces, a terrace archer out of reach, a mage) is where a
  person should be watched first.
- **The Ogre King**: no novice died there (none of 18 runs; the plan expects one retry from a first-time player, and a
  person plays less evenly than the bot).
- **Off camera**: 19 % of the hits taken (median of the 30 runs; at most 29 % in a run), the plan's target under 20 %:
  met, as in lane P39's matrix; none landed within 0.45 s of its telegraph.
- **Stuck moments** (no progress for 6 s): 33 in the 30 runs, all recovered by a side-step and jump (30) or a replan
  (3), no teleport (lane P39's matrix: 26 in 24 runs, one teleport); the busiest cells are the Hollow's way out (-110,
  170: 13, nine of them on seeds 4-5), the ruins' armory (170, -90: 6), the junction on the way into Thornwick (10 to
  30, -90: 7) and the Deadfall's road west of the village (110, -10 and -30: 4).

### Growth in the Valley

| Measure | Target | Median (novice, 18 runs) | Range |
| --- | --- | --- | --- |
| Soldiers in HOLD, stage 1 (share of engaged time) | 0 | 0.00 | 0.00-0.00 |
| Soldiers in HOLD, stage 2 | at least 0.5 | 0.57 | 0.50-0.68 |
| Soldiers in FLEE or ROUTED, stage 3 | at least 0.5 | **0.46** (seeds 1-3: 0.38) | 0.11-0.64 |
| Soldier time-to-kill, stage 2 / stage 1 | at most 0.6 | 0.59 (seeds 1-3: 0.51) | 0.34-1.67 |

The same soldiers advance and trade blows at stage 1, hold formation and brace at stage 2, and break at stage 3 - but
at stage 3 they fled 46 % of their engaged time in the median of the 18 runs and 38 % on seeds 1-3, which are lane P39's
runs to the tick (the M6 gate's 52 %, P22's 40 %): a run's share spreads 11-64 %, so a median moves by more than the
target's margin between batches. Lane P39f's raider change (no rout from a giant the raider does not see) acts only on
units that have targets of their own (the world's raid), so the Valley's soldiers are as they were; the shared
`enemy.soldier`'s awe loss is the lever for this share and the world's lone humans alike.

### Abilities in the Valley

Every ability is used in every novice run but Sweeping Blow (2 of 18: the bot tries Heavy Footfall first for a crowd)
and Titan Surge (16 of 18); the largest single share of ability damage per run is Heavy Footfall's, Boulder Hurl's,
Runic Bolt's or Crushing Grip's, 28-46 % (target at most 40 %: five runs over, four of them on seeds 1-3 as in lane
P39's matrix).

### Performance in the Valley

CPU per tick p95 median 5.65 ms, at most 6.31 ms in the 30 runs (three at a time; lane P39's matrix, two at a time,
5.47 and 5.93 ms; budget 8 ms); at most 12 active enemies; 0 errors, 0 warnings, 0 invariant failures. The Valley's
draw calls: the rendered Valley walk at `low` is at p50 93, p95 143, max 154 (P27; `docs/PERFORMANCE.md`).

## Act two: beyond the rim (C1)

Measured by bots and tests on the C1 branch (`docs/systems/C1.md`); no human has played it.

- **The throne's end**: every ending branch (Harrok slain, spared or yielded; each oath order) still completes the
  campaign; the finale plays (28 s, skippable), act two begins and the end screen opens once, then play goes on
  (`tests/slow/test_act_one_finale.gd`, `tests/gate/test_main_thread_combinations.gd`).
- **Older saves**: the 0.15 build's own completed save and the 0.14 fixture Continue into the finale, then act two;
  their giant, inventory, flags and settlements are kept. The world bot from the 0.15 save heard the council and
  climbed the Breach in 113 s of play (`tests/gate/test_c1_act_two.gd`).
- **The Breach**: a stage-5 giant is held at its mouth (the gate names stage 6); a stage-6 giant walks up it in
  44.8 s (`tests/gate/test_c1_world.gd`). The Colossus Steps hold a stage-6 giant off and take a colossus up.
- **XP**: no grinding - act two's own XP before stage 8 is 2,130 against the 1,450 levels 13-15 need, and the
  thread's floors lift a slow giant to 13 and 15 (`docs/BALANCE_LOG.md` "C1").
- **The colossi**: the Hoarfell's fights (rimkin giants, the Rimward warband with engines, trolls, dire wolves) are
  act one's people and creatures; before a stage-7 giant the warband's soldiers break on sight (the awe tier: 13 times
  their height), and at stage 8 Worldshaking Roar routs what is left.
  The fights' bands were not measured by duel bots.

## Playability (C3)

What the owner reported after playing the Web build, and what a player meets now (`docs/systems/C3.md`):

- **Swings and hits are heard in the browser.** Every effect - swings, hits by what they strike (flesh, armour, wood,
  stone, iron, a guard), footfalls, the interface's clicks - was silent on the Web (the buses were made the one way the
  Web's bus graph breaks on); they now play, a swing about 11 dB and a hit about 14 dB over the music in the measured
  sandbox. A bigger giant's swing is lower and longer, and from stage 4 carries the rush of air his arm pushes aside.
- **The cursor tells what a swing will strike.** With no lock, the screen centre picks the target (a man, a house's
  wall, a titan's plate); warm brackets and its name show what the next swing will strike, a dotted arc its reach, grey
  brackets with "Out of reach" what it will not. The swing turns to it and goes high or low to meet it; the brackets
  were checked against the blow at every stage (`tests/gate/test_c3_aim.gd`).
- **I opens the inventory**: the giant between his eight slots (seven armour and the weapon), his numbers, and a bag of
  cells with drawn icons and counts - loot lands there, marked NEW. Put on and take off from the bag or the slots.
- **Who has a quest** (H5): a gold "!" over someone whose conversation would start a quest now, a "?" over someone
  you can hand a quest's stage in to now - the same size on the screen at any stage, gone while you talk. What you pick
  up is told by the "+N ..." line in the middle and the inventory (no loot panel in the corner since H5). Since H6 a
  "?" also stands over a thing whose use (E) hands a stage in - a beacon to relight, a cache to take, a rockfall to
  heave - and the people's marks show on the compass (the three nearest within 600 m) and on the map.
- **Big feet crush** (H4, H6; the switch is G or Settings → Gameplay): what a footfall, a landing or a stomp's planted
  foot covers is crushed - Earthquake and Shattering Tread too, under the foot that stamps as the crack starts (the
  crack itself never crushes). A body walked into dies as the next foot comes down. A town's own people are crushable,
  and the town takes it as a blow: warned at the first, hostile at a second within half a minute; the quest people and
  allies are never crushed.
- **Rings of stones let a great giant through**: the Standing Stones and the Ancestral Circle stand as trilithons with
  openings wider than a stage-10 giant, and the Hoar Crags' trolls are reached up a scree of fallen stone.
- **Forges and waystones are unmistakable**: a lit smithy with a tall smoking chimney (cold when shut), and a rune-stone
  monument whose beam stands into the sky once reached; their names and states over them as the giant comes near, and
  their own marks on the map and the compass.
- **The giant moves with weight**: turns build and settle; an unlocked swing turns into its blow; a press during a
  swing carries into the next one (0.25 s), so a three-swing combo flows.

The follow-up (C3b, `docs/systems/C3b.md`), what a player meets now:

- **A big giant kills what is at his feet.** Aim a light at a man, a wolf or a fence below your swing - at stages 6-8
  everything that stands at your toes - and you **stamp** on it; a heavy **stomps** (higher, harder, wider). The aim
  indicator says "Stamp" or "Stomp" under the target and rings where the foot lands; the blow lands with the ground's
  thud, its ring and a kick of the camera. The camera looks down far enough to aim at your own feet.
- **He moves with weight.** His planted feet no longer slide, at any stage or speed; he leans into setting off,
  stopping and curving; his blows carry through past the strike and the next blow of a combo flows from where the last
  one ended; a blow that lands holds a moment on the impact - longer the bigger he is - and the view kicks with it.
- **Landmarks at every size.** A waystone you have not reached stands as a faint grey column from a few hundred metres;
  a reached one's blue beam is seen from kilometres. A lit forge's chimney sends up a soft pale smoke column. Beyond
  them the HUD marks every waystone and lit forge far off with its icon, name and distance, at the same size at every
  stage, and their words never cover the region banner or each other. You no longer walk through the monument's plinth,
  the chimney, the smithy's wall, trough or posts.
- **Sounds come from where they happen**: a blow to the giant's left is heard on the left, in the browser too.

## Settlements (C4)

What a player meets now (`docs/systems/C4.md`); measured by tests, a scripted walk and stills - no human has played it.

- **Last Hearth asks for a giant's work.** Maera's tally-board by the fire (E) lists what the hold-outs need for their
  next tier, what each work still wants and what the tier will give. Its loads lie in the world: great timbers in the
  Windfall west of the camp, king-stones where the toppled causeway pier's drums lie north-east of it. E takes one up in
  both arms (you walk at 0.7 of your pace and cannot strike while you carry it); E at the work's site sets it down - it
  lies there until the work is raised - and E anywhere else puts it back where it lay. Some needs are deeds - the
  rockfall on the Hearth path, the trolls on the crags, a raid, the dire pack on the pilgrims' track - and some are
  materials the board takes from your pack. When all of a work is done, raise it yourself at its site.
- **What each tier gives**: the roofed hall - a fire to rest by (health, stamina and essence, and the Hearth keeps your
  place), more folk, a trade; the stone ring - archers on its walls, a forge that works every titan's parts, a waystone
  at the foot of the Colossus Steps, a trade in titan iron; the Hearth-hold - a beacon, the pilgrims home, a stall, and the Colossus Anvil,
  which rimforges a titanforged weapon for a 78- or 96-foot giant. Then Maera tells what the beacon's watchers saw on the
  Hoarcrown's road (a lead for milestone D).
- **The Rimward raid the Hearth** once its hall is roofed: three dead folk lose it. From the ring's tier its archers loose
  beside you, from the hold's more of them and the beacon's great bow; in the gate walk the garrison loosed 28 arrows (23
  landed) while the giant fought.
- **It changes behind your back.** What you raise stands at once; the people, fires, smoke and banners of a new tier are
  there the next time you come back from a walk away.
- **The older settlements** each have one more work after their titan's aftermath: carry two quarry blocks down to
  Millford's masons, hang the Ogre King's bell over Thornwick's square, carry the grove's dead trunks to Hollowmere, carry
  the Warden's ashlar into his breach. Each shows, trades, and the toll-keep raises a waystone.
- **Where to see it**: the Character menu's Settlements tab (C), the map (a roof over a developed settlement and a pip a
  tier), and the HUD's lines when a work is ready, a tier stands and its folk have settled in.

## The Frostbound Titan (D1)

What a player meets now (`docs/systems/D1.md`); measured by tests, bot duels, a scripted tour and stills - no human has
played it.

- **Where**: above the Colossus Steps (a stage-7 giant), east across the Hoarwatch's shelf onto the **Rimeglass**, a
  glacier shelf with a frozen tarn. Rimkin, trolls and dire wolves on the way; seracs and the old kings' split cairn
  round the tarn. Maera's lead (Last Hearth's third tier) sends her watchers up with fire: two balefires burn on the
  shore when you arrive.
- **He sleeps** kneeling in the ice. Walk out onto it (or hit him) and he tears free, rises and roars.
- **The cold**: the Rime meter over your status row fills from his breath (the cone he telegraphs), his blows, his cold
  in the later phases and open water. It slows you; full, you are **frozen fast** - throw a heavy blow to shatter it.
  Stand by a balefire to thaw fast. The bigger you are, the slower it takes you (a stage-8 giant shrugs off half of
  what freezes a stage 6).
- **The ice**: his fist, his hurled serac and his nova crack it, and so do your stamps. Cracked ice gives under his
  weight; **lure him into open water and he goes through to the knee** - his crown and heart in reach for a few
  seconds. Do not stand in the water yourself.
- **What it takes**: a stage-6 giant cannot do it (and cannot walk there); a stage-7 giant can, about two times in
  three for the bot; a stage-8 giant wins.
- **After**: the Heart-ice, shards and capstones make the **Frostbound set** (the cold holds you less) and the
  **Rime-maul** (heavies chill) at Last Hearth's titan forges. Tell Maera: the Heart-ice stands below the beacon, the
  watchers stay on the thawed tarn, and she points you at a storm that has not moved over the Drowned Steps.

## The Stormcaller (D2)

What a player meets now (`docs/systems/D2.md`); measured by tests, bot duels, a scripted tour and stills - no human has
played it.

- **Where**: from act two a storm stands over the top of the Drowned Steps (dark sky, rain driven by the wind, lightning
  walking in it). Climb from the Mere of Kings past the warning post (a broken bell's lip, a blackened skull) to the
  **Stormstair**: three flooded pools on terraces under the Stonehold's wall, the drowned kings' Bellframe on the
  shore. He stands on the Bellmere's north shore leaning on his rod, the great bell on his back.
- **He wakes** when you climb into his pools (or hit him): he raises the rod and the storm answers.
- **The storm**: his lightning comes down where the red circles are; a bolt on the water runs through it to everyone
  standing in it - the deeper you stand, the harder it takes you. The HUD's Water bar shows how much of you is under;
  "LIGHTNING ON THE WATER - get out!" means step onto dry ground now. The bigger you are, the higher you stand out of the
  same pool (a stage-7 giant stands in the Bellmere to the hip and takes about half again what a stage 8 does).
- **The opening**: he is the tallest thing in his own storm. Lure him into the deep Bellmere and his own bolt grounds
  him - down on a knee, his crown in reach. Break a greave and he kneels too; break the bell on his back and he is
  easier to stagger.
- **What it takes**: a stage-7 giant dies (three of three for the bot, him at 15-33 %); a stage-8 giant wins about two
  times in three.
- **After**: the storm clears from the Steps and the pools are only water. The Lodestone, drowned bronze and tines make
  the **Stormcaller set** (the shock takes less of you; with all seven, the water barely slows you) and the
  **Bell-hammer** (heavies on a foe standing in water land half again as hard) at Last Hearth's titan forges. Tell
  Maera: the Lodestone stands below the beacon beside the Heart-ice, and she passes on the pilgrims' rumour that
  Harrok's banner is on the road again - look in at the Moot.

## Stage 9, the Elder Colossus (D3)

What a player meets now (`docs/systems/D3.md`); measured by tests, bot duels, a scripted tour and stills - no human has
played it.

- **Growing**: the Rimstone grows you to stage 8 once the **Frostbound** has fallen (level 15) and to **stage 9 (116 ft)**
  once the **Stormcaller** has fallen (level 17); until then it says what it still waits for. The Character menu's track
  shows stage 9 as next (with "(done)" once its titan is down) and stage 10 locked. A save already at stage 8 stays so.
- **The growth**: you swell over about three seconds instead of popping, the ground quakes and dust rises round your
  feet, and the camera rises with you.
- **What it does**: Colossus Stride clears 17.7 m (Fort Aldmere's towers); trolls, ogres, rimkin and wolf packs break
  and run at the sight of you; the Fallen King's crown-iron, on top of his standing shin, is finally in reach (four titan
  iron). The Colossus Anvil re-forges a rimforged weapon or the Rime-maul to fit you; the Bell-hammer fits as made.
- **The titans**: the Stormcaller and the Frostbound are outgrown - the bot's stage-9 giant wins every duel in two to
  five minutes, never under a third of its health.

## Harrok's return: Orrik the Fetterer (E1)

What a player meets now (`docs/systems/E1.md`); measured by tests, bot duels, a scripted tour and stills - no human has
played it.

- **Where**: after the Stormcaller's fall Maera tells of Harrok's banner on the road; look in at the **Moot** (the
  Stonehold, north of the Giant's Stair). Orrik the Fetterer, Harrok's sister-son grown to 103 ft, stands before the
  Stone Throne, and the Skarn have staked five **fetter-winches** inside the ring, a 10 m clansman at each.
- **Act one decides who stands with you**: if you spared Harrok (or he knelt to your words) he comes in by the gate and
  fights beside you; if you killed him, Orrik has come to avenge him and you fight alone.
- **The chains**: a winch's aim line follows your legs, then freezes - step aside. If the harpoon bites, its chain holds
  you to a circle round its winch: one chain slows you, two bind your legs (no dodge or sprint), three pin you. **Tear
  them as a giant would**: walk hard away from the winch (the Chains bar fills - a stage-9 giant tears it in about a
  second, stage 8 in under two) or **heave** - a heavy attack while chained tears the tautest chain at once from stage 8.
  A torn chain rips its winch out of the ground. At stage 8 you can also **walk straight through a winch**.
- **Orrik**: his axe sweeps (cone warnings), the cleaving chop (a long line on the ground), the shoulder charge, a stamp
  at your feet. With a chain on you he comes with the **Throne-breaker** - the axe raised 2.6 s over his head, its line
  on the ground: tear free and step out of it. From his second phase his **war-horn** brings three more winches and he
  throws his **chain-hook**; if it bites he hauls you in - tear it and he is yanked off his feet (your opening). In his
  last phase the warband throws fire-pots into the ring. Break his **chain-coil** (left forearm) and he has no hook; his
  helm, spaulders and greaves come off as they break.
- **Before the fight**: the Skarn's **winch camp** below the Moot (the old battery lines) keeps two winches in reserve -
  break them and two fewer winches come to the Moot. If Skarn stood with you in act one, its folk keep the ring's west
  winch away.
- **What it takes** (the bot): a stage-7 giant dies (every duel); a stage-8 giant wins two in three alone, three in three
  with Harrok; stage 9 wins every time.
- **After**: his banners are struck, the warband breaks and the clan stands down. Harrok slain: speak at the oath-stone
  by the throne - the clan kneels, and its giants stand at the Moot's stones. Harrok spared: he holds the Moot (his banner
  over the throne, him beside it) and gives you his **oath-ring**. Both tell of a road burned black in the east (a lead).
  Orrik's iron and trophies make the **Fetterer's set** (chains strain off you faster) and the **Heir's Axe** at Skarn's
  hearth-forge or Last Hearth's forges. Level 18 on the main path.

## The Cinder Titan and the burning road (E2)

What a player meets now (`docs/systems/E2.md`); measured by tests, bot duels, a scripted tour and stills - no human has
played it.

- **Where**: after the Moot is settled the herders' rumour of a road burned black leads east. Take the **Ash Road** from
  the Hoarfell's Chain Road into the **Ashfell**, beyond the rim: smoke stands over it, the light goes brown, and a black
  road of ash and fire runs from the eastern mountains through two burned villages to the **Ember Hollow**, where the
  Cinder Titan - 134 ft, charred black with fire in his cracks, a burning brand the length of a tower - stands at its head.
  At the Ashfell's edge the refugees' camp and **Ysolde** of Thornstead; stragglers on the road run for it when the fight
  comes.
- **His fire**: where his brand strikes and his embers fall the **ground burns** (and keeps burning; in his last phase
  it never goes out). Standing in it fills your **Heat** bar; so do his blows and, later, just standing near him. Full,
  you are **ABLAZE** and burn until you cool - **get into the water** (the Ashbeck's pools in the hollow cool you fast).
  A bigger giant stands above more of the flames: a stage-9 giant heats about a third slower than a stage-8 one.
- **His crust**: while he is hot your blows do less than half and burn your hands. **Make him wade**: in the beck's pools
  the water quenches him - steam roars off him, he reels, his crust goes grey and brittle for 20 s and your blows land
  whole. Stand across a pool from him and let him come to you through it.
- **His blows** (each with a warning on the ground): the brand-slam (raised over his head; a long line), the sweep (a
  wide cone; the circling answer), the furnace-blast (a cone of heat from his hand), the ember-rain (red circles round
  you, then burning slag), the stamp (at his feet). At 62 % he roars - his crust melts again - and sends fire running
  along the ground at you; at 28 % he rings himself with fire and embers fall on you by themselves.
- **Before the fight** (optional): Ysolde tells of the Ash-pit drained through the Cut. Only a stage-9 giant can heave
  the **Grey Spur** down into the Cut: the pit fills 6.5 m deep, and lured into it he goes **down on a knee** in the steam.
- **What it takes** (the bot): a stage-8 giant dies every time; a stage-9 giant wins two in three, in about two and a half
  minutes, with effort.
- **After**: his fires go out and his smoke clears; the folk go home to Thornstead and Ysolde tells of an empty king on
  the ridge north of the Breach (a lead). His slag and horns make the **Cinder set** (heat takes less hold of you) and the
  **Cinder-maul** (its heavies set foes burning) at Last Hearth's forges. Level 19 on the main path.

## The Hollow Titan and the Kingsward (E3)

What a player meets now (`docs/systems/E3.md`); measured by tests, bot duels, a scripted tour and stills - no human has
played it.

- **Where**: Ysolde's tale of an empty king leads to the high grazing north of the Breach - up the Watch path, then west
  along the **King's Track**. At the **Empty Stand** Brann the herder waits by his shieling; huge tracks run west in the
  frost, along the Hoarfell's north edge under the Sundered Horns, up into the **Kingsward**, the old kings' high field.
  There the **Hollow Titan** - 130 ft, a king's harness of black iron and worn gilt, a crown on his great helm, a ragged
  mantle, a sword as long as a tower - kneels on his vigil, sword planted, and iron chains run from three tall
  **oath-stones** round the field into his back.
- **There is nothing inside him**: blows on his armour barely hurt (they find no body). **Tear his breastplate off** (a
  stage-9 giant reaches it standing; a smaller one must break his greaves and bring him down on a knee first) and the
  **oath-knot** is bare - a ball of glowing chain, the one thing in him you can hurt.
- **What falls off him comes back**: a torn plate lies where it falls, and after about 15 s the chains draw it back onto
  him - while any oath-stone stands. **Stamp it** (a heavy over it) or press **E** beside it to **hurl it back at him**
  (it strikes his breast hard): either way it is gone for good. Keep his breastplate off and the knot stays bare.
- **The oath-stones**: each is a chain into him. Bring one down and its chain snaps and he reels; bring all three down and
  nothing you tear off him comes back.
- **His blows** (each with a warning on the ground): the cleave (overhead; a long line), the reap (a wide cone; the
  circling answer), the thrust (a narrow line), the **draw** (a cone: chains lash out of his breast and haul you to his
  feet - step out of the cone) and the embrace (a circle at his feet; it follows the draw). At 60 % his helm tilts back
  and the shell sounds: from now every blow you land on his armour rings in him, and his **echo** gives it all back as a
  ring of force round him (the armour shimmers as it fills - strike the knot, not the shell). His **lash** whips the
  oath-chains down along the line from each standing stone. At 25 % his breastplate bursts off by itself, nothing comes
  back any more, and stones fall from the crags.
- **Before the fight** (optional): Brann tells of the **Oath-stake** at the field's edge where the chains are rooted. Only
  a stage-9 giant can heave it out: the chains go slack and his torn plates come back half as fast.
- **What it takes** (the bot): a stage-8 giant dies every time; a stage-9 giant wins two in three in the real field (three
  in three in the test arena), in about two minutes, with effort.
- **After**: his harness falls apart; the herders raise a barrow over it with his helm and sword. Brann shows you a cut
  link of the first titan's own chain from the knot - the last lock is broken (a lead). His gilt-iron and crown-iron make
  the **Oathbound set** (blows rock you less) and the **Oathblade** (its heavy rings) at Last Hearth's forges. **Level 20**
  on the main path.

## Stage 10, the Hornstone and the last chain (E4)

What a player meets now (`docs/systems/E4.md`); measured by tests, a scripted tour, stills and a film - no human has
played it.

- **Where**: after the Hollow Titan, Brann (at the empty king's barrow) tells of the groaning under the Sundered Horns
  and the first giants' stone at their foot. The **Hornstone** stands on the Hoarfell's north edge where the King's Track
  passes under the Horns (the **Horn Way** climbs to it): a rough monolith split at its head like the Horns, and beside it
  an iron staple as tall as a house with **the last chain** rising from it, taut, into the cleft.
- **The growth**: with the Hollow Titan fallen and at **level 20**, the Hornstone grows you to **140 ft** (42.7 m), the
  height of the first giants - the longest swell, the ground shaking. Until then it says what it waits for (the empty
  king, or the level), and the Character menu's growth track says so too.
- **At 140 ft**: your reach is about 31 m, your blows land about x3 harder than a 12 ft giant's on anything that size
  counts against, the camera sits a little farther back (zoom to 70 m), Colossus Stride clears 21 m. Harrok's clan giants
  (10 m) now break and run at the sight of you; everything smaller already did.
- **The last chain**: press **E** at the staple - "Tear out the last chain". A smaller giant cannot move it. At 140 ft
  you tear the staple out of the rock: the chain whips up and away into the cleft, the ground shakes and dust pours off
  the cleft's sides. Whatever was under the Horns is awake (Brann knows). No XP: you are already at level 20.
- **Weapons**: the Colossus Anvil at Last Hearth **highforges** each greatforged weapon to fit 140 ft; the Oathblade and
  the Cinder-maul fit as made. Every armour set is drawn at every stage.

## The Worldbreaker: the finale (F1)

What a player meets now (`docs/systems/F1.md`); measured by tests, bot duels, a scripted tour, stills and a film - no
human has played it.

- **Where**: the last chain torn out, "The First Titan" sends you back to the foot of the Sundered Horns. East of the
  Hornstone, against the cliff, something crouches that looks like an outcrop of the rim. Walk up to it and it stands
  up: the Worldbreaker, **262 ft** (80 m; G1) - at 140 ft your head comes to his hip.
- **His blows** all mark the ground first: **Hammerfall** (both hands over his head, a long line), **the Backhand** (a wide
  cone round him if you circle), **the Stamp** (a ring if you stand at his feet), **the Heave** (a boulder torn out of the
  ground and thrown at where you stood). From 60 % **Rupture** (bursts of rock running along a line toward you); from 28 %
  stones fall from the Horns.
- **His chain**: the last chain is still on his wrist. He throws it at your legs (a line on the ground; step aside) and
  hauls you in. **Heave** (a heavy blow) while he hauls - or while he leans in for **the Grasp** (a circle at your feet) - and
  you pull the first titan off his feet onto his knee. Heave too early and you only tear free.
- **His boulders** lie where they land: walk to one and press **E** to hurl it back into his breast.
- **His heart** is under the slab of rock on his breast - x2.9 (G1), but far over your head while he stands. Break the fetters on
  his ankles or pull him down by his chain, crack the slab (his own boulders do it best), and strike. At 28 % he tears it
  off himself.
- **The end**: when he falls the screen "The Worldbreaker" sums up your road; **Continue** and the world is yours to roam.
  No XP to earn: you are level 20 already.

## What changed in tuning, and why

### The M9 gate's final round (`docs/BALANCE_LOG.md`, "M9 gate (final)"; `docs/systems/P39.md`, "M9 gate (final)")

No number was tuned: the round's one tuning attempt was reverted. What changed in play:

| What | Before -> after | Why |
| --- | --- | --- |
| The Iron Regiment's routed Wall men (`BattleBoss`) | a routed man counted as fighting -> counts as fallen for the phases and the bar; the bar's notches follow the phases | the Charge waited until a dozen running men were cut down across the bailey |
| Fort Aldmere's gate garrison provoked before the breach (`EncounterDirector`) | stayed roused after the breach -> the gate's fall lifts the provocation | one blow before the breach kept the garrison on the giant after it, and held the breach's checkpoint back |
| The Moot's watching clans (`encounter_stonehold_moot_clans.json`, `MootArena`) | placed clan giants -> spectators whose blows offend no faction, gone when Harrok is slain | the giant's own blows at Harrok struck a watcher and turned Skarn hostile |
| A hostile crewed engine's landed shot (`CueRouter`) | raised no music -> combat for 5 s, as its crew's hit | a barrage from beyond the 40 m cap stayed at danger |
| A ranged member's firing point (`EnemyActor`) | could lie outside its leash -> always inside it | Brannock's gate archer stepped out to shoot and was leashed home, again and again |
| A rider's "way" wait on its way home (`EnemyActor`) | held pressed into the body in its way -> backs off it, from the second path failure | riders pinned a giant walking off their picket line |
| The ballistae's reload (`prop.siege_ballista`, tried) | 6.0 -> 10.0 s, **reverted** | the stage-4 novice still died four times by 755 s (target 1-3) |

### The M9 gate (lane ironreg): the Iron Regiment's phases, the breach after a death, the camp's wall (`docs/BALANCE_LOG.md`, "M9 gate (lane ironreg)")

| What | Before -> after | Why |
| --- | --- | --- |
| The Iron Regiment's phases (`BattleBoss.phase_fraction`) | began by the bar's fraction, which counts the four ballistae's health -> by the units' health with the engines counted whole (the bar shown is unchanged) | a giant who broke ballistae moved the phases: with the gate bastions' pair broken first the Wall's fall began the Charge and the Last Stand together; on the web with all four broken the Charge began as the battle engaged; a ballista broken mid-Wall began the Charge with seven of the Wall's units standing (the M9 gate review) |
| Fort Aldmere's gate garrison after the breach (`stand_down_when`, `data/world/encounter_aldmere_fort_gate.json`) | roused for good -> falls back to its posts and stands down until the giant enters the bailey (this visit) or the battle is settled, unless he strikes it | the gate falls with its garrison aware about the giant, so the breach's checkpoint waited on them, then on the battle, and a death dropped it: every death reloaded the gate whole and the giant broke it again under the garrison's arrows and bolts; now no one is aware of him once it falls and the breach's checkpoint is taken then. And the reload gives back the fort gate's waystone, 25-35 m from the garrison: at stage 5 the giant fought it there after each death and twice never reached the gate (the lane's first answer to the breach's checkpoint, the start of an oath's road as a completion request, was taken back at its fix-up: it committed the war camp's first wreck mid-fight, and a death came back to the camp's fire) |
| The war camp's shield wall (`data/world/encounter_aldmere_war_camp.json`) | pivot (500, 163) -> (490, 167), just outside the tents' ring | its east end stood on the giant's way from the road's south side to the Aldmere road's waystone and the shrine, diagonally through the camp: held 5-6 s in the runs, 29-41 s in the gate test's walks |

No unit's or ability's number changed; the battle's bar, its thresholds (0.7 / 0.5) and the layout are as they were.

### The M9 gate (lane aldmere): Fort Aldmere and the war camp (`docs/BALANCE_LOG.md`, "M9 gate (lane aldmere)")

| What | Before -> after | Why |
| --- | --- | --- |
| Fort Aldmere's gate garrison: its pike formation's post (`data/world/encounter_aldmere_fort_gate.json`) | pivot (650, -79.1), on the gate's line -> (626, -75), in front of the west bastion beside the road's approach | every titan path into the bailey crosses the gate's nav link and the formation stood on it: a stage-4 to stage-6 giant stopped against it, breached or opened (two crown runs of three stopped there) |
| The war camp's shield wall (`data/world/encounter_aldmere_war_camp.json`) | pivot (520, 163), on the King's Road's line -> (500, 163), beside it | a giant at peace walking the road through the camp stood against the neutral front rank (30 stuck moments in the matrix) |
| The Iron Regiment's gate-bastion ballistae (the Charge's `engines` list; `BattleBoss`) | shoot from the Wall's first blow -> hold their fire until the Charge | plan §5.13: two ballistae fire in the Wall (the inner pair, the Wall's own crews), all four from the Charge; the bastion pair stands 16 m up behind a giant at the bailey's gate end, out of a stage-4 giant's reach and sight |
| The Iron Regiment's HUD lines (`BattleBoss.engines_line`, `phase_engines_line`) | the portcullis's line only -> also "Smash the ballistae: two shoot now, two more at the Charge." as it engages and "Two more ballistae open fire." at the Charge | the ballistae take most of the giant's health in the battle (52-60 % unassisted); the quest's word for them was only in the journal |

No unit's numbers changed; the battle's bar and its thresholds are as they were.

### The M9 gate (lane "balance": `docs/BALANCE_LOG.md`, "M9 gate")

| What | Before -> after | Why |
| --- | --- | --- |
| The Troll Matriarch's phase 2 (regeneration, the roar's call, the frenzy and its punish window) | 15 hp/s, 2 whelps, 55 + 65, 1.3 s -> 13 hp/s, 1 whelp, 35 + 40, 3.0 s (her phase 1 unchanged) | no conqueror novice slew her (six deaths on each of three seeds); now all three do, with 3, 2 and 1 deaths |
| A soldier's awe before a giant at least 6x its height (an awe tier) | 35 of its 70 morale -> 50 (35 below the tier: the Valley's stage-3 giant is 4.4x) | §5.14: single humans flee a stage-4 giant on sight; a lone soldier awed off by a tier no longer comes back (it joins a formation or routs) - its about 20 s of flight come before the rout P30's outmatched rule already gave it (M9 gate (final): lone-soldier non-flee time 286 -> 276 s) |
| The music's combat radius for a giant of 10 m or more | 35 m x height/3.66 m (105 m at stage 4) -> at most 40 m | formations and crews 40-120 m off held the music in combat among lesser enemies (a part of the drop from 32 % to 15 %: "The music's intensity") |
| Harrok's yield when the giant strikes (`yield_at.strike_health_frac`, `data/enemies/harrok.json`; the gate's fix-up) | the Strike did not land: he rose with all he knelt with (25-36 % of his health) and fought his whole phase 2 again -> the Strike's blow lands first and leaves him 10 % of his health; he rises from it with all his kit | the conqueror novices died six times each in the fight to the death after the duel and never slew him; now they slay him with 3, 2 and 3 deaths and complete (Spare and the talk ending never meet it) |
| The bot (measurement fixes, no game change) | `docs/BALANCE_LOG.md`, "M9 gate" | engines sought once they shoot (the Moot battery), formations off the way passed (the Raiders' Hollow), Rampart Grip's readiness and every slotted ability's first use, the expert's dodge reserve before pikes and archers (the toll fort), the lock invariant's rout tick, the Moot's watching clans (placed with their AI off) walked past |
| An enemy fallen through the world (below y -30 m) | lost below the ground, alive and out of reach (its encounter never cleared) -> set back at its home | found by this lane's runs: a thrown shieldman of the Raiders' Hollow came down through the ground (how is open: FOLLOWUPS) |

### The M9 confirmation (W23): the Iron Regiment's phase thresholds (`docs/BALANCE_LOG.md`, "M9 confirmation")

| What | Before -> after | Why |
| --- | --- | --- |
| The Iron Regiment's Charge and Last Stand (the battle arena's phases in `tools/data/world/aldmere.json`) | at 60 % and 25 % of the battle's bar -> at 70 % and 50 % | the bar counts the fort's four ballistae (3,600) and the Wall's two inner-ballista crews, which plan §5.13 keeps shooting into the Charge: with them standing, the Wall's fall left the bar at 62 % (the web's smaller battle 67 %) and the riders' fall at 45 % (47 %), so neither phase could begin by its fraction - a layout defect, fixed for every composition; no unit's numbers changed |

### M9 (P39): the world's bosses and engines (`docs/BALANCE_LOG.md`, iterations 1-3)

| What | Before -> after | Why (the runs before) |
| --- | --- | --- |
| Harrok's overhead chop (power) | 120 -> 95 -> 75 | the killing blow in 28 of the novice's 39 deaths to Harrok; 63-77 % of the damage he dealt the novice |
| Harrok's health | 5,000 -> 4,300 -> 3,400 | the novice's tries ended at about 40 % of his health, where he yields at 25 % |
| The Troll Matriarch's regeneration (phase 1 / phase 2) | 25 / 40 -> 15 / 25 -> 12 / 15 hp/s | it matched what the giant deals (the M8 gate's F37); the slay held at 33-49 % in her phase 2 |
| The Matriarch's phase-2 call | 3 -> 2 whelps | 11 of 12 conqueror-novice tries died in her phase 2 |
| The ballista bolt (power; its poise stays) | 90 -> 60 | five deaths in a row on the Ballista Ridge; the ballistae 68-77 % of the Iron Regiment's damage |
| The catapult stone (power) | 110 -> 85 | the siege of Skarn at stage 5 |
| The bot (measurement fixes and rules of play: no game change) | `docs/systems/P38.md`, "P39 (W23)" | the measures of §6.4, siege disruption, shots only along a clear line, the ability rotation, the expert's answers from stage 4, the Matriarch's brazier lure (the expert's alone since the report's review) |

Kept: every windup and telegraph, every player number, the XP and the wander weights (every run grew on time for
its path), the Iron Regiment's web aggregate and everything in the Valley.

### M5-M6 (P17b, P22): the Valley

| What | Before -> after | Why |
| --- | --- | --- |
| The Ogre King's slam | 126 damage, 1.3 s windup, 1.4 s recovery -> 101, 1.5 s, 1.8 s | 42 novice deaths in P17b's baseline |
| The King's combo | 76 / 92 -> 67 / 77 | 47 deaths in the baseline |
| The King's pause between attacks | 0.3-0.6 -> 0.6-1.0 s | back-to-back attacks left no time to recover |
| The brace counter | 35 -> 28 | the courtyard's formation |
| The archer's shot | 25 -> 21 | the courtyard's terrace archer |
| The ogre's smash (stage 1) | 58 -> 46 | the forest ogre |
| Soldiers' pause between strikes | 0.8-1.4 -> 1.2-1.8 s | two stage-1 soldiers at the giant's legs |
| The swing's aim, the director's budget (game code) | fixed tilt -> aims at the lock; a hostile faction's members count | blows landed short; the force branch's 16 hostiles |

## Known issues

- **The conqueror's slay of the Troll Matriarch**: no novice slays her (six attempts on each of three seeds, every one
  into her phase 2, down to 9, 14 and 12 % of her health; her frenzy and her whelps kill it as she nears the end) and,
  on the merged code, no expert either: the den is a clearing since lane P39f's rebuild (15 trunks gone from its arena)
  and the expert's brazier lure, made on the old den, no longer pays (attempts at 37-50 %). Her phase-2 regeneration,
  frenzy and whelps are the levers; the owner's playtest decides how hard the slay should be. **M9 gate**: her phase 2
  eased (13 hp/s, one whelp, the frenzy 35 + 40 with a 3.0 s punish window): the novices slay her with 3, 2 and 1
  deaths and the experts in two runs of three (at the second attempt and the first; the third drove her out at its
  first attempt, at 49 %); on the final code the conqueror novice of seed 1 slays her at its fourth attempt with three
  deaths and the conqueror expert at its first with none (`final_after_world_a`). The conqueror novice then meets
  Harrok's slay (the next item). Apart from its whelp, the Matriarch's phase 2 now hits lighter and less often than her
  phase 1 (her own sequence 0.74x her phase 1's power per second): the owner's playtest decides whether that is wanted
  (M9 gate (final), FOLLOWUPS).
- **Harrok's slay for the conqueror novice** (open on the final code): with the Matriarch slain the conqueror novices
  reach the Moot, and struck on after his yield Harrok killed each of lane balance's three six times (down to 6-11 %).
  Lane balance's fix-up made the Strike land before he rises, leaving him 10 % of his health, and on its own code the
  three conqueror novices then completed (Harrok slain with 3, 2 and 3 deaths; `docs/BALANCE_LOG.md`, "M9 gate",
  "Harrok's slay"). **Final code**: the conqueror novice of seed 1 loses the slay again - six deaths in six attempts;
  its one Strike landed (510 damage), and the risen Harrok killed it with his frenzy 3.9 s later
  (`final_after_world_a/w_conqueror_novice_1`; the same on the catch-up's code with two Strikes). Its run reaches him a
  level lower than the lane's did. Seeds 2-3 were not run on the final code; the levers are the Strike's share and his
  kit after a struck yield (FOLLOWUPS, owner M10). His spare costs the novice presets 5 and 3 deaths on the final code
  (a median of 4, over the plan's 1-3; 3 with the orders).
- **The Iron Regiment at stage 4** (the crown's oath first): the phases now follow the Wall and the Charge (fixed in the
  confirmation phase), but the novice brings the battle's bar to 78 % at best before the fort's four ballistae kill it
  (five deaths of six, 74 % of the damage taken in the battle); assisted, it reaches the Last Stand (the bar at 50 %)
  twice and dies in it, to a rider's charge and a ballista. At stage 5 the battle was not reached. Since the M9 gate
  (the gateway clear; in the Wall only the two inner ballistae shoot, as plan §5.13 has it) the assisted order wins the
  battle at the first attempt with no death, but the unassisted novice still loses at stage 4 (0.79 at best, six
  deaths): every death reloads the fort gate's waystone, a checkpoint from before the breach, so each attempt breaks the
  gate again for over a minute under the garrison's four wall archers and the bastions' two ballistae and enters the
  bailey with at most about a third of its health (205-401 of 1,145-1,160 in aldmere_e5_ir4). At stage 5 (the march's
  help, then the breach) it reaches the Charge in two attempts of four, where the riders end them, and twice dies
  outside the broken gate: the death reload comes back at the gate's waystone beside the garrison the breach roused. The
  battle now tells the giant which ballistae shoot - "Smash the ballistae: two shoot now, two more at the Charge." as it
  engages, "Two more ballistae open fire." as the Charge frees the bastions' pair. Since lane ironreg a death no longer
  undoes the breach: the garrison falls back to its posts and stands down once the gate has fallen, until the giant
  enters the bailey, and the breach is checkpointed then: at stage 5 the novice wins the battle at its third attempt,
  with two deaths; at stage 4 it comes back to the bailey with 60 % of its health each time and reaches the Charge twice
  in six attempts, but still dies six times, four of them to the inner pair's ballistae (64 % of the damage taken in the
  battle) - in two attempts it stood in the gateway's inner mouth against the Wall's advancing pikes and killed nothing.
  Left then: the inner ballistae's numbers and the bot's play in the battle (owner M10 since the final round). **M9 gate
  (final)**: one attempt on the ballistae's cadence (reload 6 -> 10 s) made the novice's lives 18-56 s longer but the
  novice still died 4 times by 755 s (target 1-3), so it was reverted; the levers are left for M10 (FOLLOWUPS: the inner
  pair's reach, the bot's siege play, a battle-only cadence, the reload's health). **Final code**: the crown-first order
  unassisted (`final_after_extra_orders/w_order_crown_novice_1`, seed 1) gets through the gateway and loses the battle
  at stage 4 - five attempts, the Charge in two (the bar at 0.66), and in two the Wall's pikes killed the giant in the
  gateway's inner mouth before the bar moved; the ballistae 65 % of the damage taken in the battle, and the bot broke no
  engine - while assisted it wins at the first attempt with no death (`final_after_orders`). "Every first-oath order
  completes" stays missed on the crown (owner M10).
- **The Iron Regiment's routed Wall** (fixed at the M9 gate's final round): the Wall's men who routed to the bailey's
  flee points when their banners fell counted as fighting, so the Charge waited until a dozen running men were cut
  down across the bailey (each running again when hit), and smashing the ballistae no longer brought it. A routed unit
  now counts as fallen for the phases and the bar, and the bar's notches follow the phases
  (`tests/gate/test_iron_regiment_world.gd`).
- **The Moot's watching clans and Skarn** (fixed at the M9 gate's final round): the six Skarn giants watching the Moot
  stand 6 m outside the ring's wall, within a stage-6 giant's 13.6 m reach; its blows at Harrok near the ring's stones
  struck a watcher, and two within 30 s turned Skarn hostile for good (Ulfra's price, Skarn's forge shut, hostile
  giants at the Moot and the steading) - not Harrok's death, as the M9 gate's notes said. The watchers are spectators
  now, whose blows offend no one, and they leave when Harrok is slain (`tests/slow/test_m9_gate_final.gd`,
  `tests/gate/test_stonehold_walkthrough.gd`). On the final code no run turned Skarn hostile (`final_after_world_a`'s
  "Hostile factions").
- **Engine fire and the music** (fixed at the M9 gate's final round): since the M9 gate's 40 m combat cap a siege
  barrage from beyond 40 m (the Moot battery, the war camp, the toll fort's ballista) stayed at danger even as its
  stones and bolts landed - an engine's shot never reached the music. A landed shot from a hostile crewed engine now
  raises combat for 5 s, its crew's hit; on the final code the lesser-only share is 9 % (met).
- **The Iron Regiment's phases with its ballistae broken early** (fixed at the M9 gate, lane ironreg): the phases went
  by the battle's bar, which counts the fort's four ballistae, so a giant who broke the gate bastions' pair on his way
  in met the Charge and the Last Stand together as the Wall fell, and a ballista broken mid-Wall brought the Charge
  on with the Wall standing. They now go by the units' health with the engines counted whole; the bar shown is as it
  was (`tests/gate/test_iron_regiment_world.gd`).
- **Fort Aldmere's gateway** (fixed at the M9 gate): the gate garrison's pike formation stood in the gateway's mouth,
  on every titan path into the bailey, with about 5 m beside each flank - less than a stage-4 or stage-5 giant needs;
  two crown runs of three stopped there. It now stands in front of the west bastion beside the road's approach, and a
  stage-4 to stage-6 giant walks through the breached or opened gate past it (`tests/gate/test_fort_gateway.gd`). On
  the final code the unassisted crown-first order goes through it to the battle (`final_after_extra_orders`).
- **The war camp's shield wall across the King's Road** (fixed at the M9 gate): moved 4 m into the camp by lane P39f,
  it stood on the road's line, and a giant at peace pressed against the neutral front rank (30 stuck moments in the
  matrix). It now stands on open ground west of the road between the camp's tents (`tests/gate/test_war_camp_road.gd`);
  lane ironreg moved it a few metres further west, just outside the tents' ring, off the giant's way from the road's
  south side to the Aldmere road's waystone and the shrine, where lane aldmere's post had held a giant 5-6 s.
- **A death in the war camp's sabotage after a checkpoint there**: the sabotage's start (the first engine wrecked) is
  checkpointed as soon as no camp member within 40 m is aware of the giant, with Aldmere at war; a death after that
  comes back to the Aldmere road's waystone, 18 m from the camp's west catapult, under the camp's engines and riders (a
  probe: 12 hits in 30 s on a giant standing still). A death before that checkpoint comes back to the camp at peace
  (lane ironreg's fix-up kept it so: its first rule took the wreck's checkpoint at once). No bot run died at the camp,
  on the final code either; the levers are in FOLLOWUPS (owner M10).
- **The war camp's south edge in the crown's sabotage** (new on the final code): the mixed novice's sabotage took 783 s
  against 546 s on the catch-up's code, three stuck moments of it at the camp's south edge (x 513-541, z 57-74; the
  camp's centre (520, 120)), and the mixed expert met the same edge once (`final_after_world_a`). The runs part from
  their measured runs earlier (the final round's firing-point rule), and what holds the giant there is not traced
  (FOLLOWUPS, owner M10).
- ~~**The Raiders' Hollow beside the King's Road**: the road to Brannock passes its shield wall at about 23 m on the
  rebuilt world and the bot turns to fight it in most runs (a person may walk on); it adds a few minutes and a death
  in some runs to the first oath.~~ Fixed at the M9 gate: the bot walks past a formation holding its ground off its
  way (the march's meeting 54-144 s, no death to the Hollow off the help's way).
- ~~**The peaceful experts** die to the toll fort's tower archers on the march's help (ten of their 22 deaths; one run
  stopped there) - the expert's world rules, a bot question.~~ Fixed at the M9 gate: the expert's dodge reserve kept it
  from every blow before the pikes and the tower's archers; kept now only for blows it dodges, the peaceful experts
  pass the toll fort with no death there and complete (0, 1 and 1 deaths on lane balance's fix-up code; on the final
  code the peaceful expert of seed 1 completes with no death).
- ~~**The Moot battery and the walk to the Moot**: the giant passes the battery 50 m off on the rebuilt world; the bot
  fights it only when it comes back after a death in Harrok's duel (one run of 14 never did and threw no engine).~~
  Fixed at the M9 gate: an engine that shot at the giant is sought from 90 m; every run reaching stage 6 throws four
  (on the final code all six).
- **The siege of Skarn at stage 5** (Ulfra's plea taken before stage 6; lane P39's targeted run `p39_i3_skarn5`, not
  repeated here) killed the novice six times and did not end: the line's riders and engines shoot the giant rather than
  the longhouses; at stage 6 it is a minute's work.
- **Lone humans do not flee a stage-4 giant** (4 % of their engaged time; §5.14: "single humans flee on sight"): a
  lone soldier's awe (35 of 70 morale) leaves it above its flee threshold. The lever is the awe's morale loss for the
  world's soldiers (46 or more); lane P39f's raider change did not move it. **M9 gate**: an awe tier (50 before a
  giant 6x a soldier's height) and no coming back: lone soldiers flee 65 % of 751 s of their engaged time on lane
  balance's fix-up code (66 % of 803 s on its earlier runs); pooled with the archers, who keep their range and posts by
  design, 27 % - the pooled 70 % needs archers to flee too (a design decision). **M9 gate (final)**: the 66 % is
  flight the tier adds (about 20 s before the rout P30's outmatched rule already gave an aware lone soldier at once);
  the lone soldiers' non-flee time is unchanged (286 -> 276 s over the ten runs), and the measure cannot see a rout
  (routed units are unaware). **Final code** (`final_after_world_a`, seed 1): 31 % pooled - the lone soldiers 65 % of
  367 s, the archers 17 % of 974 s, the mages 33 % of 248 s (owner M10: the design decision).
- **Pace**: the main path played straight is 35.3 minutes on the final code (`final_after_world_a`; W23's matrix
  41.3) against 75-140 (above): a person's time is the measure.
- ~~**The music among lesser enemies** is in combat 43 % of the time (target under 25 %): P28's mix data.~~ Fixed at the
  M9 gate: 15 % on lane balance's ten runs (32 % on the same seeds before), 9 % on the final code
  (`final_after_world_a`). The combat radius capped at 40 m from stage 4 is a part of the drop (`w.mixed:novice:1` 100 %
  -> 68 % with the cap alone), the runs' own changes the rest; hits and the music's hold after a fight keep the mixed
  runs mostly in combat.
- **Abilities**: Rampart Grip, Formation Sweep and Titan Stomp sit unused in half the runs or more; one ability takes
  over 40 % of the ability damage in most runs (Runic Bolt for the experts: the bot's policy). **M9 gate**: never used
  when ready - Earthquake in 9 of the gate's ten runs on lane balance's fix-up code, Formation Sweep in 5, Titan Stomp
  in 4, Sweeping Blow in 3, Crushing Grip in 1 (ten runs reach stage 6 now, five before, and Earthquake is a stage-6
  ability); the largest share 63 % (Runic Bolt, `w_peaceful_expert_1`). **Final code**: Earthquake in all six runs,
  Formation Sweep and Titan Stomp in 3, Rampart Grip in 2, three others in 1; the largest share 59 % (Runic Bolt,
  `w_peaceful_expert_1`).
- **The worst streaming work frame** is a large props part's text parse (12.2 ms on the world walk headless,
  17.9-33.9 ms in the campaign runs three at a time, 18.5-26.7 ms in the final code's beside other work; exports ship
  binary scenes, about a tenth of the time: `docs/systems/P39f.md`).
- **CPU per tick in the Aldmere March's big fights** (the war camp's sabotage 11.2-12.5 ms p95, three runs at a time on
  the container; on the final code, beside other work, the region's median run 8.46 ms and at most 16.89 ms): over the
  8 ms budget there; the release's quiet-machine captures and a reference PC are the measure.
- **The Valley's stage-3 flee share** is 38 % on the seeds lane P39's matrix measured (46 % over the 18 novice runs;
  target 50 %; 45 % in the final code's six novice runs on seeds 1-2, `final_after_valley_a`): the shared soldier's awe
  loss is the lever. The expert's force run on seed 2 still runs out the Deadfall's watchdog on the way back (W23; not
  run on the final code).
- **No fast travel in the matrix** (nor in the final measurement's runs): the main path never returns to a visited place
  far away; a person's return trips (a forge, a shrine, an old oath's town) are where fast travel matters, and the
  usability sheet checks it.

## What to try first

Run the game from the editor (F5) or `godot --path .`. Debug builds have F3 (the debug panel), F6 / F7 (grow / shrink
one stage on the spot, outside progression), F8 (XP) and F9 (reload the last checkpoint).

**The 10-minute world tour** (`godot --path . -- --mode=world --new-game`, or the launcher's "Start in the open
world": the giant wakes on the Kingsgate shelf at stage 3, level 6, as after the Valley):

1. **The view** (1 min): from the shelf the kingdom lies below - the Crownmarch's roads and towns, the Greywood in
   the west, the Drowned Steps' meres, Aldmere's fort far east, the Stonehold's highlands on the skyline. The compass
   (top centre) shows the quest's gold diamonds; M opens the map, J the journal.
2. **The beacon and stage 4** (2-3 min): down the ramp, relight the Kingsgate beacon, grow at the Kingsgate Shrine
   and choose an ancestry. The camera pulls back; humans now meet the giant's knees.
3. **A formation** (2-3 min): the King's Road south-east toward Brannock: the Raiders' Hollow's shield wall holds its
   post beside the road, and the toll fort beyond has a pike wall that braces at the giant's legs; locking either takes
   the whole formation as one target; break its banner and it routs. The fort's tower archers shoot from above - a Crag
   Hurl or a boulder reaches them.
4. **Stage 6 and an engine** (2 min): F6 twice, then on along the King's Road to the Ballista Ridge over it (about
   550 m past the toll fort: half a minute at a sprint); strike a ballista until it staggers, seize it and throw it
   at its own line.
5. **Fast travel** (1 min): the map, a waystone you touched (the Kingsgate shelf's), Travel.

**The full campaign** (New Game from the title; about 14 minutes for the Valley and 30-41 for the world's main path by
the bot's estimate on the final code - `final_after_valley_a`, `final_after_world_a`; the hand-over run took 48.2
minutes in all, `final_after_extra_campaign` - much more for a person who explores): the Valley's crown, the Kings'
Door, the Kingsgate shelf, two of the three oaths (the march's toll and raiders, the Greywood's Matriarch, Aldmere's
Iron Regiment or its war camp), stage 5 and the Drowned Steps, stage 6 at the Standing Stones, the Giant's Stair or the
Ironway to the Moot, Harrok's duel, the Stone Throne.

Things to watch, from where the bots struggled: Harrok's overhead chop (unblockable, a long line: dodge sideways,
not back) and the Moot's falling stones in his second phase, and in the slay Harrok risen after the Strike (his frenzy
killed the novice bot 3.9 s after its Strike on the final code); the Matriarch's regeneration and her whelps in her
second phase (fight her beside a brazier: its fire stops it); the Iron Regiment's ballistae - the inner pair in the
Wall, all four from the Charge - and the Wall's pikes in the gateway's inner mouth, when the crown comes first; the
toll fort's tower archers; the Crownmarch raiders' mage and the Raiders' Hollow's archers and mage.

**The 5-minute combat tour** (New Game, the Valley's Hollow): the dummies and the sparring post teach the light
chain, the heavy, Heavy Footfall, the block, the parry and the dodge; the forest's first wolves and hunters follow;
F6 shows stage 2's formations and stage 3's awe on what is left of them.

**The Ogre King's trophies** (B2; New Game, the Valley to Kingsfall, or `-- --level=res://scenes/test/boss_arena_test.tscn`
for his arena alone): the causeway's prompt names what he wears; his intro plays once as the arena's gate closes
(Enter or Esc skips it). A stage-2 giant's lock frames his bell: break it (it splinters, tolls and falls) and his belly
is a weak point. The lock-switch (the wheel, a flick of the right stick) picks a wheel on his shoulder; going round to
his back for the keg drops him to a knee and his crown comes into reach - break it and every later blow staggers him
sooner. A new player who ignores all of it wins as before (`docs/BALANCE_LOG.md`, "B2": the bots' band unchanged).
After his fall Thornwick's square shows his trophies on a stand, and Thornwick's smithy and the Giantforge make the
Kingsfall set from his crown-iron, the bell's bronze and his hide.

**The Rootwarden** (B3; the world, the Greywood: the warden ride off the old root ride, or
`-- --level=res://scenes/test/grove_test.tscn` for a ring of trees and four braziers alone): from the ride's lookout he
stands asleep in his grove, rooted, among his dead trees; walking in does not wake him, a blow does (and he kills a
stage-4 giant). Wren the woodwright at Hollowmere tells how he fights; once the Matriarch is slain or driven out she
calls the giant to lay him to rest, the resin pots are laid in the grove and walking into his hollow wakes him (his
intro plays once). Break a plate of his bark and strike the glowing sapwood - but it grows back inside about twenty
seconds unless a brazier or a resin pot is smashed beside him while it is open (he burns: the wound is seared for
good). The knot on his root-arm withers him: nothing of his regrows for 45 s and he tears himself out of the ground
(his second phase: he walks, his lash quickens, the grove's dead trees fall). Break a shin and he kneels: his
shoulders and the knot come into reach. Step off the eruption's line and out of the snare's circle; do not hug his
legs. After his rest the grove greens, the woodfolk gather his heartwood and Wren makes the Warden set from it.

**The Bastion Titan, the Broken Warden** (C2; the world, the Aldmere March: the warden way off the King's Road
north-east of the toll fort, or `-- --level=res://scenes/test/bastion_test.tscn` for his yard alone): from the road's
bend a warning post and the keep's broken curtain; he stands asleep in its breach, 73 ft of giant wearing the toll-gate
- a wall-section for a shield on his left arm, battlements on his shoulders, the portcullis on his back, the gate's bar
for a club, his right side broken and stapled with iron. Walking into his yard or striking him wakes him. Hode the
toll-keeper, by his fire on the King's Road, tells how he is beaten. Blows from before his shield side land on the
shield and do little (stone chips fly); heavies fill his guard until it breaks open (he reels, the shield knocked
wide, for a few seconds); his bar's blow comes over the shield slowly and leaves his guard down while he hauls it up.
Get round him to his back and his broken right side; bait his wall charge into his own walls; bring one of the two
crumbling towers down while he stands by it; break a greave and he kneels with his helm in reach. Break the shield and
it falls from his arm (at 35 % he throws it down himself): he fights two-handed, faster. A stage-4 giant dies to him.
After his fall the masons open the keep and its mason-forge makes the Bastion set and the Gate-bar from his stone and
the gate's iron.

## What a human playtest should look for

- **The world's first minutes**: does the shelf's view say where to go; do players find the beacon, the shrine, the
  map and the compass without the bot's index?
- **Formations at stage 4**: do players lock the group, see the brace, find the banner? Do they walk past the Raiders'
  Hollow on the King's Road or fight it?
- **Harrok**: does the chop read (a long line, unblockable); is the duel fair at the bot's median of four deaths to
  spare him on the final code (three with the first-oath orders), and is the slay after the Strike fair (the novice
  bot lost it, six deaths)?
- **The Matriarch**: do players find the braziers' fire without being told; is the slay fair? Does her phase 2 still
  feel like the escalation once its whelp is killed or thrown, given her own blows are 0.74x her phase 1's (M9 gate
  (final))?
- **The Iron Regiment**: is the bailey a fair fight at stage 4 under the fort's ballistae, and do players read the gate
  garrison standing down at its posts once the gate is breached (and leave it be on the way back in after a death)?
- **The Broken Warden**: do players read the shield's guard (the chips, the meter's break) and go round him, or
  hammer the shield; is his bar's slow blow readable as the opening; do they find the towers?
- **Fast travel and sealed places**: the bot never used them on the main path; where do players use them?
- **Readability and audio**: do players hear the threat stings and the engines' whistles and turn to them?
- **Pacing**: time each §5.15 segment; the bot's estimate is a floor.
- `docs/USABILITY_SCRIPT.md` has the sheets (the Valley's first 10 minutes, the world's 20 minutes from the Kings'
  Door, the audio sheet).

## NOT RUN (human or reference-hardware gates)

| Gate | How to run it |
| --- | --- |
| Usability sessions with 3 new players (the Valley's first 10 minutes; 20 minutes of the world from the Kings' Door) | `docs/USABILITY_SCRIPT.md` |
| A timed human run of the Valley and of the world's main path | any playtest above: time each segment against plan §4.9 and §5.15 |
| The listening pass on speakers and headphones (balance, harshness, threat readability, music fatigue) | `docs/USABILITY_SCRIPT.md`, the audio sheet |
| Real-controller checklist (the map, journal, track and pin bindings) | `docs/USABILITY_SCRIPT.md` |
| Frame time and GPU time at 1080p `low` on the reference PC | `docs/PERFORMANCE.md`, "Commands" and "Reference PC results" |
| Draw calls and frames on a real GPU (the world walk, the formation stress) | the same runs print `draw_calls` and `frame_ms` in `PERF_RESULT` |
| Real browsers (load time with the multi-part pack, streaming hitches, audio in a hidden tab, the strict audio criterion) | `docs/PERFORMANCE.md`, "Web build checklist"; `tools/web/stream_check.mjs --strict`, `world_check.mjs` |
