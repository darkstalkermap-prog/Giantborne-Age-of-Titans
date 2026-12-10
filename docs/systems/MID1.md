# MID1 — The middle and late game, made plain

A package on `pkg/mid1` from `f6c98f8`. The mid and late game (stages 3 to 10) was played from the shipped late saves
(`tests/fixtures/saves`, stages 5 to 10) in the world level: the titan hunt, trophies, growth at shrines, the gods'
weapon at the forge, villages, feats, act two and the map, journal and tracker. This package fixes what had a clear
answer. Bigger design questions (new late-stage moves, feats in the north, titan iron from titans, late-game set
dressing, the Jack quests) are left to the owner.

## 1. What changed

| Finding | Before | After |
| --- | --- | --- |
| **Tab hints** | Map and Character pages said "Q / E or 1-8: tabs" | "1-4", the Giant screen's four tabs |
| **The hunt in the journal** | The Titan Hunt sat under SIDE with one line | Under MAIN. Its card lists each titan slain as a ticked step by name, the hunted one as the step now, "N more titans to come", and the reward "A trophy to wear from every titan" (`JournalScreen._hunt_card`) |
| **Waiting quests** | Greyed rows with "(waiting)"; the goal replaced by the waiting text in orange, so the quest read as locked | The row reads as usual, the goal stays, the waiting text is a **Hint** line under Where |
| **Titans page** | Cards said only Slain / Sighted / Not yet seen | Each living titan's card says **Hunt him now!** (the tracked one), **You can hunt him**, **Grow bigger first** (his hunt stage or his lair's size is above the giant's) or **Later in the story**. The page opens on the hunted titan. Picking a titan he can hunt opens the Map tab centred on the lair (and tracks the hunt). Valley cards keep the old words. (`InfoPages.hunt_word`, `hunt_detail`, `TitansPage.show_lair`) |
| **Size names** | Stage 6 and stage 10 were both called "Titan" | Stage 6 is "High Giant (62 ft)"; only stage 10 is the Titan |
| **Old words** | "Essence" and "Fury" on the Skills stats, attribute panel, shrine rest, talents, level cards and ability costs | "Magic" and "Rage" everywhere the player reads them (ids unchanged) |
| **Ability text** | Descriptions showed build notes and stage numbers: "(7.7 m at stage 4)", "(P32, plan ...)", "a stage-8 giant" | `TextUtil.player_words` drops such brackets and old words; every ability in the library is checked |
| **Forge place label** | At the big forges the label listed all nine titan works and ran off the screen | More than three kinds read "every titan's remains" (`PlaceMarker.MAX_WORKS`) |
| **Hunt target** | The nearest lair; two at the same distance could swap as he walked | The hunted titan is kept unless another lair is 250 m nearer (`TitanHunt.sticky_id`, `STICKY_M`) |
| **What to do next** | The pause card gave the goal with no way to it | The goal line ends with how far and which way ("- 380 m north"), nothing once he is there (`NextGoal.goal_where`) |
| **Map** | Late in the game the fitted map was a thin strip of the giant's area | When the giant and his goal are close enough the map opens one zoom step in, centred between them (`MapScreen.near_view`). The GOAL word is drawn over place names on a dark plate |
| **Gods' weapon** | Nothing said when the bag held the next upgrade's cost; a stage-10 save still had a +0 weapon with the iron in the bag | Once per tier, on a pick-up or on loading: "You can make your Sky-oak Club stronger! Take it to a town forge." (`GodWeapons.ready_notice`, flag `gods.weapon_ready_told`) |
| **Older saves** | A save made before later moves were added lacked moves its size and level earn (stage 8 without Colossus Stride, so the rim quest's "Use Colossus Stride" could not be done) | Every restore learns the moves the giant has earned (`PlayerProgression.catch_up_abilities`), with the usual "New:" notice |

## 2. Settings added

None. Each change is plain guidance or a fix; nothing here is a play-style choice.

## 3. Saves

No format change. Loading may set two things: abilities the giant had earned are learned, and the flag
`gods.weapon_ready_told` (the tier last announced) is set when the notice shows.

## 4. Tests

* New: `tests/integration/test_mid1.gd` — the hunt's journal group and card, the Titans page words for each case, the
  sticky hunt, the player words on every ability, the Magic / Rage words in talents, unique size names, the forge
  label, the pause distance, the map's near view, the weapon notice once per tier, and the catch-up of earned moves.
* Changed on purpose:
  * `test_journal` — a waiting quest keeps its goal; the waiting text is its hint.
  * `test_growth_456` — stage 6's name is "High Giant (62 ft)".
  * `test_inventory_forge_loot` — the reinforced and titanforged clubs fit "a giant up to a High Giant" (stage 6's new name).
  * `test_talents` — "Rage per kill", not "Fury per kill".

## 5. Known limits and left to the owner

* Only the Brannock smithy is an always-open forge; in the north the forges open by story or village.
* Stages 9 and 10 unlock no new moves; there are no giant feats north of the rim; act-two titans pay trophies, not
  titan iron; the late regions have few small people or houses to show the giant's size; the Jack quests follow a
  well-known folktale. Each needs a design choice.
* Continue on an old save can still show several level-up cards in a row.
