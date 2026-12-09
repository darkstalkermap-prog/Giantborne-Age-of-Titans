# GROW1 — Growing and gearing up like a giant, with no bookkeeping

Package `pkg/grow1`. The save format is unchanged: the gods' weapon lives in two world flags, the level-up choices are
worked out from the points the save already holds. The owner's words: *"I only want the forges in towns let's make it
to where the gods give you your weapon and you have a choice of 3 weapons and can upgrade in the towns with materials
at the forge"*, a level-up reward of *"pick 1 of 2 cards"*, growth as a ceremony, and simpler menus - all clear to a
five-year-old.

## 1. The gods' weapon

- **The gift** (`GodWeapons`, `GiftScreen`, SCREENS `"gift"`): when the opening's golden descent ends on a New Game
  (`Events.level_entered` reason `new_game`, also after *Make your own giant first*), three big cards - **Club** "Fast
  and simple", **Blade** "Long reach, quick cuts", **Hammer** "Slow, but knocks foes down" - each with its picture and
  number key. Mouse (click), keys (1-3, arrows + Enter) and pad (D-pad + A) choose. Esc does not skip it. The choice
  is held at once, the starter club leaves the bag, and the HUD says "The gods gave you the Sky-oak Club!". The first
  raider is still a few seconds' walk away. A save from before GROW1 gets the same choice on Continue.
- **Records**: `data/weapons/gods_club.json`, `gods_blade.json`, `gods_hammer.json` (`god_given`, `gift_name`,
  `gift_line`; schema anchor `GROW1` in `weapon_schema.gd`). `fit_max_stage` 10 and a stage-4 great moveset: the
  weapon **fits and scales at every stage** (no "too small for you now").
- **State**: world flags `gods.weapon` (the id chosen) and `gods.weapon_tier` (0..5), saved with every checkpoint.
  `PlayerEquipment._apply_weapon` folds the tier into the held record (`GodWeapons.tiered`: damage x1.15 / 1.30 /
  1.45 / 1.60 / 1.80, name "Sky-oak Club +2", `god_tier` for the mesh) and re-applies it when the flag changes.
- **Town forges only**: `Forge.RETIRED` (the Valley's ruined Giantforge, the Kingsgate anvil, the Drowned titan forge)
  are removed on load; the forges in towns and settlements stay. Saves keep working (the forge itself held no state;
  the Titan Forge fire quest uses its own node).
- **Upgrade at a town forge**: the forge screen opens on its **Weapon** tab when the gods' weapon is in hand. The card
  shows the weapon, "A gift of the gods. It fits you at every size.", its strength as five pips (+0 of +5), what the
  next step gives, the materials with have / need and where they are found, and **one button**: "Upgrade (needs 2 iron,
  2 wood)". Costs (`GodWeapons.TIERS`): +1 2 iron 2 wood, +2 3 iron 3 wood, +3 1 titan iron 3 iron, +4 2 titan iron 3
  iron, +5 3 titan iron 4 iron. The change shows on the weapon: iron bands from +1, titan bands and a rune from +3, a gold
  rune and cap at +5 (`WeaponVisuals`).
- **What stays**: the old reforge chain (Reinforced, Titanforged) for a non-god weapon a save already holds; the titan
  weapons made on the Make tab (C5); armour making and reforging at the town forges. Armour now reads in plain words
  ("Blows hurt 8% less, harder to knock over"), not "Armour 9, poise +10, weight 3".

## 2. Level-up cards

- **The moment**: each level up shows "LEVEL 7!" in large gold letters with a glow at the top of the screen (the
  level-up sound is the cue router's) and the HUD line "Level 7! You grow stronger." (no point counts).
- **The choice** (`LevelCards`, `LevelUpScreen`, SCREENS `"level_up"`): out of combat, about a second after the banner,
  two big cards - e.g. **Hit harder** / **Tougher skin**, or **New move: Shoulder Charge**. A card is three attribute
  points into one attribute (the attribute cards: Hit harder = Strength, Tougher skin = Endurance, Faster swings =
  Dexterity, Steady feet = Constitution, Stronger magic = Intellect, Shrug off fire and ice = Willpower), and a talent card
  also learns that talent (a talent that teaches a move is named after the move). Keys 1 / 2, click, pad. "Later" (Esc)
  puts it off: a small gold **Choose your reward** stays on the right and in the Giant screen's tab row. In a fight the
  choice waits with that small prompt and opens once the fight is over.
- **No new state**: the waiting choices are the unspent attribute points / 3 (and a learnable talent when no points
  wait), so every save keeps its meaning. A save from before GROW1 with more than three choices waiting takes the
  extra ones automatically on load (no "15 unspent points").
- **Abilities** unlock as before and are announced plainly: "New: Stone Skin on key 3!" (or "Put it on a key in your
  Giant screen" when no key is free).
- **Settings**: Gameplay, "Level-up choices": **Cards** (default) / **Automatic** (`level_up_choices`; automatic takes
  the talent card when there is one, else the first card, at once).

## 3. Growth as a ceremony

- **You can GROW!** (`GrowOverlay`, `GrowGuide`): every second the overlay asks which shrine could grow the giant now
  (`GrowGuide.best`: the nearest shrine checkpoint whose record allows the next stage and whose conditions are met).
  When one turns up: the banner "You can GROW!" / "Go to the Hornstone Shrine", an upward arrow on the compass, and a
  column of golden light over that shrine (`Shrine.set_grow_light`, the opening's HeavenLight).
- **Hold to grow**: at that shrine the prompt reads "Hold to GROW (tap: rest)". Holding the interact key 0.7 s grows
  the giant at once (no menu); a tap opens the shrine. Something in the way is one plain line in orange: "Finish the
  fight first", "Stand still first", "Put down what you hold first", "Step into the open first".
- **What's new**: after a growth, one card "You grew! You are a Juvenile Giant now." with what the size opens
  (`GrowGuide.STAGE_NEWS`: "Now you can wade the deep Wend", "Now you can break fortified gates", ...).
- **Stage 5 is not missable**: the guide points at any qualifying shrine, so a giant who can reach stage 5 is always
  shown where.
- **The shrine** is **Rest / Grow / Look** (and Ancestry while it is still to be chosen). The Grow tab is one plain
  line and a big GROW button; the requirement checklist is gone (still worked out for tests).
- **Settings**: Gameplay, "Show the way to a shrine when you can grow" (`grow_guide`, on).

## 4. The Giant screen

- The player screen is four tabs: **Bag** (gear and items), **Skills** (Moves - the hotbar; "Advanced:" *Attributes*,
  *Talents*), **Titans** (the existing page; HUNT1 adds its trophy wall), **Map** (Map, Quests, Towns). Keys
  1-4, Q / E, LB / RB; a tab with more than one page shows them as smaller buttons in the same row, after its tabs. The old page names and
  keys (I, C, J, M, `stack.open("journal")`) still open their page.
- Moves go on keys and talents are learned **anywhere out of a fight** (they were shrine-only).
- Plain words: the stats beside the bag show health, attributes, armour and damage; poise, weight and stamina
  recovery show only on the advanced pages. The points line is "1 reward to choose (top right)".

## 5. Where it lives

| What | File |
| --- | --- |
| Gods' weapons rules | `scripts/progression/god_weapons.gd` |
| Level-up cards rules | `scripts/progression/level_cards.gd` |
| Growth guide rules | `scripts/progression/grow_guide.gd` |
| Banner, prompts, hold-to-grow, opening the screens | `ui/hud/grow_overlay.gd` (added by `main.gd`; active only in a played campaign, not headless or under the autopilot) |
| Gift / level-up screens and their cards | `ui/screens/gift_screen.gd`, `level_up_screen.gd`, `choice_cards.gd` |
| Forge upgrade | `scripts/world/forge.gd` (`_god_offer`, `upgrade`), `ui/screens/forge_screen.gd` (`_detail_god_weapon`) |
| Giant screen | `ui/screens/player_screen.gd` (`TABS`, `GROUPS`, `PAGES`, `reward_button`) |
| Shrine | `scripts/world/shrine.gd` (hold, light), `ui/screens/shrine_screen.gd` (`SHOWN`), `ui/screens/shrine/grow_tab.gd` |

Tests: `tests/integration/test_grow1.gd` (the gift, +1..+5 at a town forge, retired forges, the forge's Upgrade button,
the cards and automatic mode, the Giant screen's reward button, growth words, Rest / Grow / Look).

## 6. Known limits

- The overlay (banner, hold-to-grow, the gift's timing) is off headless, so tests drive the screens and rules directly;
  the hold and the golden light were checked in stills only.
- The compass arrow is drawn; the world map has no growth mark yet.
- A crafted titan weapon still has its own size limit; only the gods' weapons fit at every stage.
