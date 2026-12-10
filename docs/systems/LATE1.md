# LATE1 — The late game as a giant sent by the gods: new moves, titan iron, a home in the clouds

A package on `pkg/late1` from `6e8442b`. It carries out the owner's decisions A, C and E of the mid-game audit. The
guide was the owner's: *"Think of it as if you were the Giant sent down by the gods, and what is fun to do as a Giant,
use that as a guide."* Growing should feel like a gift: new power that is easy to use and plainly said. The titans
should pay for the gods' weapon. The giant should have a home of his own where his trophies stand. No model, texture
or rig under `assets/creatures/` was touched. No world chunk was rebuilt. The save format is unchanged.

## 1. A new move at stage 9 and at stage 10 (decision A)

**What the player sees.**

- At stage 9 (the Elder Colossus) he learns **Skyfall Leap**. He leaps high toward his target and crashes down
  beside it, never on it. The ground splits round him: cracks glow and close over a few seconds, with dust and a
  shock ring. Soldiers are thrown flat, engines break and a titan staggers. With nothing locked, he leaps toward
  where he looks.
- At stage 10 (the Titan) he learns **Wrath of the Heavens**. He raises his fist and roars, and the sky answers.
  Lightning strikes every foe within 70 m. A titan is struck three times in a row, men are knocked down and
  armies break. A few more bolts fall on the open ground round him, so the sky itself answers even with no foes
  near.
- Each move has its hotbar picture (in the same style as the others) and its icon.
- **A full hotbar is not a dead end.** By then every late save has all eight keys full. A move earned by growing
  takes the key of a move he has outgrown: Runic Bolt first, then Stone Skin, Thunder Roar, Sweeping Blow, Heavy
  Footfall, Crushing Grip, Boulder Hurl, Ancestral Mend. If none of those is on a key, it takes the key of the
  earliest-learned move that is neither a stage move nor the ultimate. The HUD says "New: Skyfall Leap on key 6!"
  and then "Runic Bolt moved off its key to make room. It is still yours in your Giant screen."
- **The growth card** now says in plain words and numbers what got better, then what the new size opens. For
  example:

  ```
  You grew! You are a Titan now.
  Taller: 116 ft -> 140 ft
  More health: +250
  Longer reach: 25 m -> 31 m
  New move: Wrath of the Heavens (key 3)
  You now stand as tall as the first kings
  ```

  A move whose level is not reached yet reads "New move at level 18: …". The stage words now read "You can now …",
  for example "You can now enter the lands beyond the broken rim".

**How.**

- **Data.**
  - The moves are `data/abilities/skyfall_leap.json` (unlock_stage 9, level 16) and
    `data/abilities/heavens_wrath.json` (unlock_stage 10, level 18). Both levels are below the level cap.
  - Both are appended to the progression's `ability_library` after the colossi's four moves.
  - Two new action fields (schema anchor `LATE1`): `stage_move` (true for both) and `giant_fx` (`fissure` or
    `sky_bolts`).
  - The vault block gains `to_target` and `lands_anyway`.
- **The leap.** It is C1's vault run by `PlayerMotor.run_vault`. `plan_leap` aims it:
  - The aim point is the lock target, else `strike_point`.
  - He turns to face it.
  - The leap distance is the distance to the target, less its radius, his own radius and 3 m. It is clamped
    between 0.4 and 2.0 times his height.
  - Shorter tries follow (75%, 50%, 30%) when the landing fails.
  - With `lands_anyway`, a leap with no landing slams where he stands, with no "cannot stride" message.
- **The pictures.**
  - `scripts/presentation/giant_move_fx.gd` (`GiantMoveFx`, a child of the giant) draws both moves from
    `Events.area_pulse` and `Events.hit_resolved` of his own actions. It is presentation only; the simulation reads
    nothing from it.
  - The hotbar pictures are two new `SHOTS` in `tools/u1_picture_driver.gd`, rendered and framed by
    `tools/u1_pictures.py`. They go into the atlas (`assets/ui/pictures/`, `ui/skill_picture_atlas.gd`).
- **The key.** `Progression.outgrown_slot` and `PlayerProgression._take` give stage moves a key, and the learning
  entry records `gave_way` (only when an old move gave its key).
- **The sound.** `data/audio/bank_world_abilities.json` gained cast and impact cues for both moves and a roar for
  the wrath, made from the colossi's own sounds at a lower pitch.
- **The card.** `GrowGuide.card_lines` builds it, using `moves_of`, `feet` and the growth profiles' `height_m`,
  `melee_reach_m` and `resource_bonus.health`. `GrowOverlay.show_news` shows it for 9 s.

**Setting.** Settings › Advanced has **New moves from growing go on a key (an old move gives way)**, which is on by
default. With it off, a new move waits in the Giant screen as before.

## 2. Titan iron and the forge at Last Hearth (decision C)

**Titan iron from the titans.**

- Each act-two titan before the last now pays titan iron and iron on top of his trophies:

  | Titan | Titan iron | Iron |
  | --- | --- | --- |
  | Frostbound | 1 | 2 |
  | Orrik | 2 | 2 |
  | Stormcaller | 1 | 2 |
  | Cinder | 1 | 2 |
  | Hollow | 2 | 2 |

  The sources are the `guaranteed` lists of `data/loot/{frostbound,orrik,stormcaller,cinder,hollow}.json`.
- That is 7 titan iron and 10 iron before the Worldbreaker. The gods' weapon's +3, +4 and +5 tiers need 6 titan
  iron and 10 iron. So the top tier is reached by the last titan from the hunt alone, without grinding. Caches and
  oaths still give more.

**The forge at Last Hearth.**

- Last Hearth's own forge, `world.hoarfell.hearth_forge`, opens only when the hold raises it (its tier-2 project).
- Until then, **the Hearth's smith** (`scripts/world/hold_forge.gd`, `HoldForge`) works "on a flat stone by the fire".
  This is a titan-tier `ConditionForge` that wears the smithy look.
- It stands 14 m from the hold's board. It is placed when the world level is ready (`GameSession.on_level_ready`
  calls `HoldForge.place_all`), so no chunk is rebuilt.
- It opens once Last Hearth is found (`discovered.last_hearth`). Like every Hearth forge, it shuts only while the
  hold is hostile. It works every act-two titan's parts, so the gods' weapon (+1 to +5) and the titan steps can be
  done where the act-two hunt is.
- Once the Hearth's own forge is raised, the smith moves there and this forge is hidden, with no prompt.

## 3. The Castle in the Cloud is the giant's home (decision E)

The owner's words: *"make the Castle in the Cloud the Giant's home and a place to store and display the trophies of
fallen titans."*

**What the player sees.**

- **The home is given** when he brings down his first titan, or when he climbs the beanstalk to the castle, whichever
  comes first. The HUD then says: "The gods have given you a home: the Castle in the Cloud, high over Millford.
  Your trophies stand there. Go home from the pause menu."
- **Getting there.** The pause menu gains **Go home**, which reads **Go back down** while he is home.
  - Going home is a short fade to the clouds' white. He stands in his west gate, looking down the hall.
  - Going back down puts him where he left. The ring of gold light by the gate (E) does the same.
  - It is held back as fast travel is: not with enemies close, not while held, not mid-blow, and not dead. The menu
    says why.
  - The beanstalk climb still works as before while the stalk stands.
- **The trophy hall.** Ten plinths of the castle's dressed stone with gilt rims stand in the colonnades, one for
  each titan in hunt order:
  - the first five between the south columns;
  - the next four between the north columns;
  - the Worldbreaker's on the old kings' dais beside their table.

  Each plinth has a name plaque facing the nave: "FROSTBOUND", or "?" for a titan still to hunt. A slain titan's
  trophy floats over his plinth in a soft gold glow, turning slowly. Each trophy is shown as:
  - his relic as a great faceted stone in its own colour (the ice heart pale blue, the storm lodestone deep blue,
    the warden's heart green, the keystone, the quarry stone);
  - the trophy's own torc, ring, horn or jaw, stood up beside or round the relic.

  A trophy he wears leaves its plinth, and the plaque says "you wear it".
- **Wear it or put it back.** At a slain titan's plinth, E ("See the Frostbound trophy") opens the trophy screen in
  hall mode. It shows "The Frostbound Titan's trophy", the portrait wall, the gift in plain words, and **Wear it**
  or **Put it back**, then **Close**.
- **Rest.** At his hearth by the gate (a ring of stones and a fire), E rests him: health, stamina and magic come
  back and the game is saved. As with every save, a save made at home wakes him at his last waystone.
- **The story says so.**
  - Jack's lines now call the castle the giant's home, given by the gods. Examples: "Maybe it's for you!", "The gods
    kept their hall for me. It's my home now.", and "Your castle is still up there on its cloud, and only you can
    go home now."
  - The carving ends "…and the hall for the giant the gods would send."
  - The quest objectives read "your castle's hall" and "Go up to your castle".
  - Chapter 9's felled ending note keeps "cut the beanstalk down" and adds that his home still stands.
- **Cutting the stalk down** still fells it. The castle now stays on its cloud as his home: nothing else can climb
  to it, but the gods' road still takes him there.

**How.**

- `scripts/world/home/giant_home.gd` (`GiantHome`) holds the pure rules:
  - `earned`, `give_if_earned`, `given` (flag `home.castle.given`, saved with the world's flags);
  - `hall` (for each titan: slain, trophy, worn, shown), `plaque_name`, `is_worn`, `put_back`.
- `scripts/world/home/home_site.gd` (`HomeSite`) is the runtime node "GiantHome" in `LevelRoot.RUNTIME_NODES`, on
  the world level only. Every second, and on a flag or armour change, it:
  - gives the home when earned;
  - keeps the castle up (`BeanstalkSite.home_castle`);
  - builds and refreshes the hall;
  - offers the E spots: the hearth, the way down, and the plinths.

  `go_home` and `go_down` are a step within the level (`GameSession.place_player`). There is no level load, so they
  are quick, and saves keep nothing of them.
- `scripts/world/home/home_hall.gd` (`HomeHall`) builds the plinths in one mesh with the castle's own stone
  material, plus their collision, the plaques (`Label3D`), the trophies (the giant's part meshes and primitives),
  the hearth, the ring and one warm light. The part meshes come through
  `scripts/presentation/trophy_meshes.gd` (`TrophyMeshes.part`), so the world code never names the giant's body.
- `BeanstalkSite._refresh_castle` keeps the castle while the home is given, and "Climb down the beanstalk" shows only
  while the stalk stands. `TrophyScreen` gained `hall` mode. `PauseMenu` gained the "Go home" item, visible once the
  home is given and on the world level.
- **Older saves.** A save whose titans fell before this build is given the home on its first load. Its hall fills
  from the trophies the save already holds: HUNT1's `give_owed` grants them, and the hall shows every slain titan's.
  Nothing new is saved beyond the one flag, so no migration was needed.

## 4. Settings

| Setting | Page | Default | Why |
| --- | --- | --- | --- |
| New moves from growing go on a key (an old move gives way) | Advanced | on | A new player's new move is at hand at once, and the line says where the old one went. |

## 5. Tests

- **New:** `tests/integration/test_late1.gd` (14 tests). It covers:
  - the moves in the library, with pictures, icons and stages;
  - a stage move taking Runic Bolt's key, and with the setting off taking none;
  - the leap landing short of a locked soldier and turning to him;
  - the fissure and the bolts drawn, with the wrath striking three soldiers in reach;
  - the growth card's lines;
  - act-two titan iron covering +3 to +5;
  - the smith's forge opening with the hold and stepping aside when the forge is raised;
  - the home given at the first titan or the climb;
  - the castle standing after the stalk is cut;
  - an older save's hall filling, and worn / put back;
  - the hall-mode trophy screen;
  - going home, resting and going back down to the same place;
  - the pause menu's "Go home".
- **Changed on purpose:** `tests/unit/test_progression_rules.gd`. The library's tail now ends with the two new moves
  (`LATE1_LIBRARY_TAIL`). `tests/integration/test_new_abilities.gd` counts 30 actives in the library, up from 28,
  for the two new moves.
- **Unchanged and passing:** J1's castle tests, which expect the castle gone after the stalk is cut. They make no
  home (no `HomeSite` and no flag), and the castle goes when there is no home.

## 6. Known limits

- **The gods' gift altar.** The optional altar was not built. The hall, the hearth and the way down cover the brief.
- **Trophy models.** The trophies are the giant's own part meshes and simple primitives (relic stones). They are
  not new sculpted models.
- **Saving at home.** A save made at home wakes him at his last waystone, not in the castle.
- **Late learners.** A giant who reaches stage 9 or 10 below the move's level learns it at that level. The growth
  card says which level.
