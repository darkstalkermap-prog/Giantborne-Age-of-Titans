# BAL1: the titans retuned after the faster run, and a Hard difficulty

The owner: "If it's that easy just make sure it's balanced and you can add a hard difficulty as well."

MOVE1 made the giant's run (and so his sprint) 10 % faster. Four of the titans' seeded balance suites failed from its
merge on (`9557802`; they pass on `a2e3da2`): the duels had moved, some easier, one harder. BAL1 retunes those four
fights on Normal **without touching any suite's thresholds or seeds** (the suites encode the intended difficulty), and
adds a third difficulty, Hard.

## 1. Normal: the four fights

Every number below is a bot duel run headless at `--fixed-fps 60` (each suite's own probes, one attempt, no respawn).
"Lost" is the giant's health lost; "him" is the titan's health left when the giant fell.

### 1.1 The Ogre King: his keg hides what stands behind him

**What went wrong.** `test_ogre_king_keg` (the stage-3 expert going round to his back in his openings, his keg its
plate, seed 2) broke his keg at 119.0 s with him at 9 % before MOVE1 (B4) - always close. After MOVE1 the bot never
broke it: it killed him from the front through his broken bell at 134.1 s (all 1,537 of its damage on his belly). A
trace shows why: the bot got behind him six times, but arrived with its stamina spent by the sprint round him
(0-2 of it), and he turned on it 0.5-1 s later, before it could swing.

**The change** (`data/enemies/ogre_king.json` `back_blind`, `TitanEnemy._turn_rate_deg_s`): the keg strapped on his
back hides a giant standing behind him. While the keg is whole, a giant more than 110 degrees off his facing is turned
on only after **2.0 s** (he lost it over his shoulder); then he turns at his own 80 degrees/s as before. A giant before
him or on his flank is turned on at once, as before - his front, and his bell, stay turned on a giant that stands
before him. Once the keg bursts the blind spot is gone and he turns at once. The King without trophies (the fairness
suite's "P11a's King") has no keg and no blind spot.

| Duel | Before (`7e4dd50`) | After |
| --- | --- | --- |
| Keg duel, stage 3, seed 2 (the suite) | keg never broken; killed from the front at 134.1 s | **keg broken from behind at 68.1 s, he kneels**, him at 50 % |
| The same bot, seeds 1 / 3 / 4 (scratch runs) | (B4: one keg in three seeds before MOVE1) | seed 3: keg from behind at 103.4 s, he kneels; seeds 1, 4: no keg, killed from the front |
| A 1.0 s blind spot (tried) | | no keg: the bot arrives with no stamina and waits out the second |
| A slower turn, 60 degrees/s (tried) | | no keg: the bot never stood behind him longer |

`test_ogre_king_fairness` (the Valley's band, stage 2): the novice's six duels and the expert's seeds 2-3 are the
same to the tick; the expert's seed 1 won at 120.0 s (120.6 s before), 212 lost as before.

### 1.2 The Cinder Titan: a stage-9 giant stands up to his blows a little better

**What went wrong.** `test_e2_balance` wants stage 9 won in at least two duels of three. After MOVE1 it won one:

| Stage 9 | Seed 1 | Seed 2 | Seed 3 |
| --- | --- | --- | --- |
| Before MOVE1 (the run back at 9.6 m/s, scratch) | | won 193.4 s | won 212.9 s |
| `7e4dd50` | won 248.0 s (1,629 lost) | died 210.9 s, him at 11 % | died 229.8 s, him at 5 % |
| exponent 3.2 (tried; past the schema's 3.0) | won 261.5 s | won 201.8 s | won 219.6 s |
| **exponent 3.0 (kept)** | **won 261.5 s (1,941 lost)** | **won 198.2 s (1,324)** | **won 219.6 s (2,022)** |

The faster giant is harder for him here (the stage-9 fights ran into his last phase, his falling embers and his stamp,
and ended a few percent short); it was the one fight that got harder, not easier.

**The change** (`data/abilities/cinder_{slam,sweep,blast,stamp,ember}.json`): his blows' size exponent (how much more a
smaller giant takes from them) 2.6 -> 3.0, with each blow's power scaled by (41 / 29.26)^-0.4 = 0.874 so a stage-8
giant (29.26 m) takes exactly what it took: slam 45 -> 39.32, sweep 34 -> 29.71, blast 13 -> 11.36, stamp 32 ->
27.96, ember 11 -> 9.61. A stage-9 giant (35.36 m) takes 7 % less from each, a stage-10 one 15 % less. Stage 8's three
duels are the same to the tick (died 156.3 / 225.1 / 130.5 s, him at 81 / 11 / 57 %). His heat, his fire on the
ground and his crust are untouched.

### 1.3 The Hollow Titan: a little more health

**What went wrong.** `test_e3_balance` wants two stage-9 wins of three, each a fight of 100 s or more. Seed 1 won in
88.8 s.

| Hollow health | Stage 8 (him left) | Stage 9 |
| --- | --- | --- |
| 7,000 (`7e4dd50`) | died 136.7 / 180.7 / 137.2 s (41 / 14 / 41 %) | won 88.8 s (1,243 lost), died 140.3 s (him 3.5 %), won 125.3 s (1,917) |
| **8,000 (kept)** | **died 152.1 / 161.3 / 147.0 s (41 / 41 / 43 %)** | **won 103.3 s (1,458), won 138.6 s (2,282), won 150.8 s (2,085)** |

**The change** (`data/enemies/hollow.json`): health 7,000 -> 8,000 (+14 %). Stage 8 stays deadly; every stage-9 duel
is now a fight of nearly two minutes or more and all three are won.

### 1.4 The Worldbreaker: he turns to face a faster giant, and a little more health

**What went wrong.** `test_f1_balance` wants stage 10 won in 100 s or more, losing 42-80 % of the giant's health. Seed
1 won in 98.7 s losing 40 %; seed 3 lost 78 % (near the cap).

| Change | Stage 10 | Stage 9 (him left) |
| --- | --- | --- |
| `7e4dd50` | won 98.7 / 129.2 / 120.8 s (40 / 59 / 78 %) | died (55 / 37 / 18 %) |
| turn 46 -> 50 degrees/s | won 98.7 / 116.1 / 116.9 s (40 / 55 / 56 %) | died (13 / 39 / 23 %) |
| **and health 12,000 -> 12,600 (kept)** | **won 119.8 / 116.1 / 120.3 s (53 / 55 / 56 %)** | **died 197.7 / 197.5 / 269.0 s (48 / 38 / 13 %)** |

**The change** (`data/enemies/worldbreaker.json`): turn rate 46 -> 50 degrees/s (a tenth faster, as the giant is) and
health 12,000 -> 12,600 (+5 %). The faster turn brought the long, costly seed 3 back to the middle of the band; the
health gave seed 1 its two minutes.

### 1.5 The rest of the tier

The whole titans' tier (`--titans --filter=res://tests/titans/`, as `tools/check.sh` runs it, `test_bal1_hard` among
them) passes: `RESULT: 21 suites, 593 checks, 0 failures` (2,340 s). Run in the tier's order the four suites give the
numbers above to the tick (the keg broken from behind at 68.1 s). The Cinder Titan at stage 10 (`test_g2_outgrown`) takes 15 % less from his blows than
before and still wins inside its 45-130 s band.

## 2. Hard

`Settings > Basic > Difficulty` now offers **Story (enemies hit softly and slower)**, **Normal** (still the default)
and **Hard (enemies hit harder and faster)**. The row's tooltip says what each does. The row is the same one on the
title screen's Settings and the pause menu's, so wherever Story or Normal could be chosen, Hard can. The setting is
kept in the player's settings like every other (not in a save), so saves made before BAL1 load unchanged, and a save
keeps whatever difficulty the player has chosen.

What Hard does (`scripts/core/difficulty.gd`):

| | Story | Normal | Hard |
| --- | --- | --- | --- |
| Blows on the giant (enemies' and titans') | x0.3 (`status.story_mode`) | x1.0 | **x1.4** (`status.hard_mode`) |
| Enemies' and titans' windups | x1.3 | x1.0 | **x0.85**, never under 80 % of the record's (`CombatController.MIN_TIMED_SHARE`) |
| Pause between an enemy's strikes | x1.0 | x1.0 | **x0.8** (`EnemyBrain.pause_scale`) |
| An enemy's moment of noticing the giant | x1.0 | x1.0 | **x0.6** (`EnemyBrain.notice_scale`) |
| Titans and bosses take | x1.0 | x1.0 | **x0.9** (`status.hard_titan`: about 11 % more health) |
| "Make this fight easier?" on the death screen | never (Story already) | from the 2nd death in a fight | **from the 3rd** |

* **Telegraphs stay readable.** A shorter windup is a copy of the action with fewer windup ticks (FIX1's mechanism),
  so the glow, the ground marks and the clip all follow it: the warning shows for the whole (shorter) windup.
* **A fight made Story is Story.** "Make this fight easier?" still works on Hard: that fight is Story (not Hard) until
  it ends.
* **Waking by the fight** (FIX1) is its own setting and stays the player's choice on Hard; Hard does not take it away.
* Statuses are hidden (no HUD row), renewed every half second while Hard is in effect and removed when it is not, so
  changing the setting mid-fight takes effect at once.
* Normal's numbers are exactly the records' (every scale is 1.0, the brains draw the same random numbers), so every
  seeded Normal duel repeats tick for tick.

**A seeded titan fight on Hard** (`tests/titans/test_bal1_hard.gd`, the Ogre King's aimed expert at stage 2, seed 1):

| | Normal | Hard (titans x0.85, tried) | **Hard (titans x0.9, kept)** |
| --- | --- | --- | --- |
| The duel | won 120.0 s, 212 of 695 lost | died 142.4 s, the King at 3.5 % | **won 157.7 s, 303 of 695 lost** |

Hard is hard, not a wall: the bot (whose dodges are timed for Normal's windups) still wins, a third slower and losing
half again as much.

## 3. Settings

| Setting | Values | Default |
| --- | --- | --- |
| `difficulty` | `story`, `normal`, `hard` (new) | `normal` (unchanged) |

## 4. Tests

* `tests/integration/test_bal1.gd` (new): Hard is a choice and Normal the default, the Settings row's three items and
  tooltip; the windup, pause and notice scales on Story, Normal and Hard; a fight made Story on Hard is Story; Hard's
  status on the giant (x1.4) and none of Story's, Story's x0.3 and Normal's x1.0 unchanged; an enemy's windup shortened
  (the shared record untouched, the 80 % floor) and its brain's scales; the titan status on the King (x0.9) and not on
  a soldier; the death screen's offer a death later; the King's blind back (2 s while the keg is whole, at once when it
  is broken).
* `tests/titans/test_bal1_hard.gd` (new): the seeded Hard duel above (won on both; Hard costs more or takes longer).
* No existing test's expectations changed.

## 5. Known limits

* The keg is the stage-3 aimed expert's way to win in two of four seeds (2 and 3), not all: in seeds 1 and 4 the bot
  still never stands behind him with stamina to swing and kills him through his bell. A human who saves a little
  stamina for the run round him gets the 2 s.
* The titans' fights are chaotic (a tenth of a second moves a duel a long way); each change was read on all six of its
  suite's duels, not on more seeds.
* Hard was measured on one titan duel. The other titans on Hard, the Valley's bot batches and a human's play on Hard
  were not measured.
