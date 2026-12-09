# HUNT1 — A reason to keep playing as a giant: the titan hunt

A package on `pkg/hunt1` from `baeaca3`. It answers the audit's findings 8, 9, 13, 14, 15 and 16: the ten titans
become the game's spine (a main goal the tracker, compass and map follow), each kill is a moment with a reward you can
wear, a titan's weak point says when and where to hit, towns stop punishing accidents and hauling, and eating is a
meal of sheep by default. No model, texture or rig under `assets/creatures/` was touched; titan scripts were.

## 1. The hunt is the main goal (findings 8 and 13)

**What the player sees.** Whenever the story has no stage pressing, the tracker leads with **The Titan Hunt - N of
10**, one short line ("Hunt Stoneback in the quarry by Millford", "Hunt the Frostbound on the Rimeglass"), and the
compass and the map mark the titan's lair. The political story is still there, still tracked when the player picks it
in the journal, and leads whenever no titan can be hunted (nothing suited to his size, or the next titan waits on a
story step). In Giant's Hollow the tracker follows the Hollow's lessons (`quest.tutorial`) instead of the main quest.

**How.** `scripts/quests/titan_hunt.gd` (`TitanHunt`) is a synthetic quest, `quest.titan_hunt`, built from
`data/titans/titan_roster.json` the way P37's world events are: `Quests.active_quest_ids()` inserts it after the main
quest, `Quests.objective_for()` answers its objective (shape of any objective: text, position, level, "titan"),
`Quests.tracked_id()` prefers it unless the player chose a quest, the Hollow's lesson is open, or the story presses
(`TitanHunt.story_presses`: a beat that follows straight on, act two's council at the throne, or the story's
objective within 250 m of the giant - he is standing at it). A titan is huntable
when he is not slain, his hunt stage is reached, act two has begun if he needs it, his lair is on `level.world`, and
his encounter's flags hold. The nearest huntable titan wins (roster order on ties). Orrik's encounter waits on a flag
only a talk used to set (`lead.harrok.hearth`): walking within 220 m of his lair now sets it (`TitanHunt.arrive`), so
he can be started by going there. `CraftGuide.next_context` reads the hunt's titan, so the forge's advice follows it.

The bots read `objective_for(<their quest>)`, never the tracked quest, so the hunt changes nothing they do.

## 2. The trophy wall and the rewards (findings 8 and 15)

* **The Titans page** (`ui/screens/player/info_pages.gd`) heads its wall with "3 of 10 titans slain"; titans not yet
  slain are dark silhouettes, the slain are their picture with the trophy they gave.
* **After a kill** (`ui/hud/hunt_moment.gd`): a gold band, "STONEBACK SLAIN" / "1 of 10 titans slain - his trophy is
  yours", for about 3 s; then the trophy screen (`ui/screens/trophy_screen.gd`, screen "trophy") opens once no other
  screen is up: the ten cards, the new one filling in from its silhouette with a pulsing gold rim, the trophy's icon
  and name, its gift in plain words, what it would replace, and **Equip now** / **Later**. The screen opens only where
  cutscenes play (`GameSession.cutscenes_on`), so tool runs, tests and bots never meet it.
* **The trophies** (`data/armour/armour_trophy_*.json`, set `armour_set.trophy`, `scripts/progression/titan_trophy.gd`):
  one wearable piece per titan, made only from meshes the giant model already has (torcs, arm rings, a beast jaw,
  the heart-stones). Each has one small plain gift: Stoneback "80 more health", the Ogre King "25 more stamina", the
  Rootwarden "Your wounds slowly close", the Bastion "Blocking tires you less", the Frostbound "Cold slows you less",
  Orrik "Chains fall off you faster", the Stormcaller "Lightning hurts you less", the Cinder "Heat hurts you less", the
  Hollow "Heavy blows hit harder", the Worldbreaker "100 more health, every blow a bit harder". They are given at the
  kill (`GameSession._on_titan_defeated`), and a save from before this build is given the trophies of the titans it
  already slew when it loads (`SaveSlots`; no format change). "Equip now" puts it on even with the fight's last foes
  about (it is the fight's gift); the Character tab handles it as any other piece afterwards.
* **XP.** The titans' `xp_reward` (1600 for Stoneback up to 5600 for the Cinder and the Hollow) already carries a kill
  across most of a growth stage; the data was left as it is (GROW1 owns the growth ceremony).
* **"+1 Iron"** (`ui/hud/pickup_pop.gd`): every pick-up shows as a small icon and "+N Name" beside the crosshair,
  rising and fading over 1.8 s, at most four at once. It replaces the old big loot message.

## 3. Titan weak points (finding 9)

While a titan's opening lasts (down on a knee, or staggered), the plate the lock would choose (`TitanEnemy.
hunt1_opening`: the lock's own choice, else his first topple plate) glows - two additive billboards, a halo and a
core, pulsing at 2.2 Hz, sized to the titan (`scripts/presentation/weak_point_glow.gd`) - and one line shows at the top
of the screen (`ui/hud/weak_point_prompt.gd`): "Hit his knee!", "Hit the knot!", "Hit his back!", else "Hit him
now!". The setting **Titan hints** (on) turns both off. The five titan warnings (`data/tutorial/stoneback_warning_*,
bastion_, frostbound_, stormcaller_warning`) gained a `short` form saying the one thing to do ("Stoneback! Break his
shins, then hit high."); their keys are unchanged and the long text still goes to the journal.

## 4. Villages (finding 14)

* **Gentle with townsfolk** (on): a faction's townsfolk step aside from under his feet - a footfall, a landing, a
  stomp - in a quick sidestep away from his path (`CrushRules.spared_underfoot`, `step_aside`), so an accident never
  angers a town. A deliberate blow at them is still an offence, exactly as before. Off, H6's rule holds (their crush
  is an offence).
* **Hauling.** One lift by a colossus is worth three loads (`SettlementRules.LOAD_WORTH`): every haul need in the data
  (two timbers, three king-stones) is one dramatic lift, its whole stack shown at once. Last Hearth's road to tier 3
  is six lifts instead of nine loads, tier 3 itself two (about 2 minutes, from 7.7 minutes for the whole road).

## 5. What the giant eats (finding 16)

The setting **What your giant eats**: **Sheep and food** (default), **People**, **Nothing (off)**. It replaces the
"Eat people" box; a settings file that had that box off migrates to "Nothing".

* Sheep and food: flocks of sheep on Millford's pasture and a food store beside every settlement's board
  (`scripts/world/food_source.gd`, placed when a level is ready). Hurt, E ("Eat a sheep" / "Eat from the stores")
  plays the eat ability's hand-to-mouth move and gives back a quarter of his health; a sheep eaten comes back after
  90 s. Offered only when he is hurt, so a healthy giant (and every bot) never sees the prompt. The project has no
  sheep model, so they are built from plain shapes.
* People: N1's behaviour, unchanged (the mouthful, the loot kept).
* Off: no eating at all, and no growth notice about it.

## Settings added

| Setting | Key | Default |
|---|---|---|
| What your giant eats | `giant_diet` | `food` (Sheep and food) |
| Gentle with townsfolk | `gentle_townsfolk` | on |
| Titan hints | `titan_hints` | on |

## Tests

New: `tests/unit/test_titan_hunt.gd`, `tests/integration/test_hunt1_tracker.gd`, `tests/integration/
test_hunt1_rewards.gd`, and `test_gentle_townsfolk_step_aside_and_never_offend` in `tests/slow/test_h6_crush.gd`.
Changed on purpose: the N1 suites (the diet setting replaces the "Eat people" box), `test_h6_crush` (runs H6's rule
with Gentle off), `test_armour_rules` (a seventeenth set; a trophy is won, not forged), `test_hud_layout` (the loot
word is the pick-up pop), the C4 suites and the haul walks (one lift is a whole need), `test_save_schema3` (an older
save is given the trophies of the titans it slew as it continues).

## Known limits

* GUIDE1 adds `short` to the same five tutorial files and the same schema line; take HUNT1's text for those five.
* The sheep are simple shapes and graze in place; they do not flee.
* The weak point glow marks the plate the lock picks; for a titan with no topple plates it shows only while he is
  staggered.
