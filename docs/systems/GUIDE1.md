# GUIDE1 — Guidance a new player can read, and progress that is hard to lose

A package on `pkg/guide1` from `baeaca3`. It answers the new-player audit's findings 1, 6, 7, 11, 12, 17, 18 (part),
19, 20, 21 and 22: the game's guidance is short and plain enough for a five-year-old, nothing on the screen is cut
off, dying explains itself and offers help, and a player does not lose progress by quitting or misclicking. Weapon
choice, growth, the forge, the player screen's layout (GROW1) and the titan hunt, trophies, villages and eating
(HUNT1) are other packages; the map changes here stay inside the map page's own file.

## 1. What changed

| Finding | Before | After |
| --- | --- | --- |
| **1 — tips** | 27 of 44 tips were cut after two lines in the clean HUD; long sentences with game words | Every tip record has a `short` form (8 words or fewer, schema-checked; the key or button of the device in use filled in). The clean HUD shows the short form, the full HUD the whole text. The label has no line limit and the panel grows to its lines (`TutorialPrompt._fit`); every tip fits its box on both devices (`test_guide1.test_no_tip_is_ever_cut`). The whole text of every tip seen is in the journal's new **Tips** row. Basic setting **Show tips** (on). |
| **1 — tracker** | The clean tracker cut objectives to one line with "..." | Two lines in the clean HUD; the three longest objectives shortened in data (the tutorial's "light x3, heavy, Heavy Footfall" is "Hit the dummy 3 times, then hit hard and stomp"). Every objective fits two lines (`test_guide1`). The forge-pinned recipe's needs and XP gains ("+60 XP") show small in the clean HUD too; the "prototype pacing" words only with the developer tools. |
| **11 — hotbar** | Costs, both devices' keys, red reason words under every slot | Clean HUD: the key of the device in use, the picture and the cooldown sweep. A slot that cannot be used is grey; its short reason flashes for 1.2 s only when the player presses it. Costs and the other device's key show in the full HUD. |
| **6, 7 — difficulty, death** | No difficulty; "Enter / A: load last checkpoint" on a red screen | Settings > Basic > **Difficulty**: Story (enemies hit the giant at 0.3x, the bots' assist path: `status.story_mode`, hidden) or Normal (default). The death screen says what beat him ("The Stormcaller got you"), a one-line hint (`death_hint`, filled for every titan, boss and common enemy), and a big **Try again** button (click, Enter, pad A). After two deaths in one fight it asks **Make this fight easier?** - "Yes, this fight" (Story until that fight ends) or "Yes, always (Story)" (the setting). Arrows / D-pad move between the buttons. |
| **12 — saving** | Quit to title dropped unsaved progress silently; Load last checkpoint and New Game over a save asked nothing | Quit to title saves first when out of a fight, and asks ("You are in a fight, so the game cannot save now. Quit anyway?") when it cannot. Load last checkpoint and New Game over a save ask first (`ConfirmBox`, focus on the safe answer). The pause menu shows "Saved 2 min ago". An autosave every 4 minutes when safe (never in a fight, the checkpoint rules' blockers) - Advanced setting **Save by itself every few minutes** (on). |
| **17 — developer bits** | "Prototype pacing", the version, Sandbox and "Send a report" on the menus | Behind Advanced > About > **Developer tools** (off; `--dev` also turns it on). The version is always in Advanced > About, and "Send a report" sits there too. |
| **18 (part) — words** | "Essence", "Fury", "ESS", "FUR" | "Magic" and "Rage" in the HUD's labels and messages (ids unchanged). |
| **19 — arrival** | The start waystone's stone stood beside the camera, a dark slab over the right of the first view | The stone moved ahead and to the right of the start (`tools/data/world/crownmarch.json` and its chunk). Place labels are kept on screen. The clean compass shows the goal, pins, ready remains and the two nearest unfound places only. |
| **20 — map** | The whole world at once, "recommended stage 4-5 (you are stage 3)" | The map opens fitted to what was seen, the giant and the goal; a short legend; a lock and "Too big for you yet" instead of stage numbers; the goal ringed and labelled. |
| **21 — settings** | About thirty rows on one page | **Basic** (difficulty, screen style, tips, volume, camera speeds, graphics quality, the gameplay switches) and **Advanced** (the rest, the desktop display rows, saving, About) behind a tab row; plain-word labels. |
| **22 — what next** | Nothing pointed the way from the pause menu | The pause menu's **What to do next** card: the goal in one line, one or two nearby things with how far and which way (someone with a task, a place not found yet, remains ready), and **Show on map** (the map centred on the goal). |

## 2. Settings added

| Key | Page | Default |
| --- | --- | --- |
| `difficulty` | Basic | `normal` (`story` / `normal`) |
| `show_tips` | Basic | on |
| `autosave` | Advanced > Saving | on |
| `dev_tools` | Advanced > About | off |

## 3. Where it lives

- `scripts/core/difficulty.gd` (`Difficulty`): the setting, the one-fight Story, the death counts per fight, the cause
  line and the hint. `GameSession` notes the giant's deaths, keeps the status on him and ends a fight's Story when its
  boss falls, leaves or the next calm checkpoint saves.
- `scripts/core/dev_flags.gd` (`DevFlags`), `ui/confirm_box.gd` (`ConfirmBox`), `scripts/quests/next_goal.gd`
  (`NextGoal`).
- `GameSession`: `saved_ago_text`, `saved_line`, `save_now`, `quit_save_blockers`, the autosave (`AUTOSAVE_S`).
- Data: `short` in `data/tutorial/*.json`, `death_hint` in `data/enemies/*.json` (both schema fields).

## 4. Tests

New: `tests/integration/test_guide1.gd`. Updated on purpose: `test_journal` (the Tips row is a new focus stop),
`test_map_screen` (plain words, no stage numbers), `test_session_flow` (the death keys line; "Send a report" off the
pause menu; Load last checkpoint asks; Quit to title saves; Sandbox needs the developer tools), `test_report1_panel`
and `test_ui_focus` (developer tools on where they walk Sandbox or the report item; the tab row is the Settings page's
first row), `test_fps1_frame_rate` and `test_graphics_quality` (the frame rate and Display rows are on Advanced),
`test_abilities_m2` ("Magic", "Rage"), `test_hud_layout` (the longest objective now takes two lines),
`test_valley_exits` (the end screen's subtitle), `test_quest_runner` (the pacing words with the developer tools),
`test_creator_screen` (the Sandbox button with the developer tools), `test_h6_settings_page` (the sub-pages).

## 5. Left for later

- Story does not lengthen enemy windups; it only softens their hits.
- A boss fight's respawn is still the last checkpoint, not the arena's gate.
- The region banner still says "Recommended stage 4-5" (the map says "Too big for you yet").
- Dialogue was left as written.
