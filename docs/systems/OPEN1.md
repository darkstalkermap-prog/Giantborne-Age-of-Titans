# OPEN1 — the first two minutes

A new player's first two minutes, made easy to read and fun at once: a short opening in which the gods send the
giant down on a road of golden light, something to smash within half a minute, a giant ready to play without the
character creator, a quiet HUD, a title screen with the giant behind the menu, and a short launcher page.
"Easy enough for a five-year-old": every first prompt is one verb ("Smash!"), one thing to do is in front of him,
and nothing on the screen asks to be read before playing.

## The backstory (the opening's narration)

1. "Long ago, giant kings kept this land safe."
2. "Now the kings are gone, and the old titans are waking."
3. "So the gods sent one more giant down, on a road of golden light."
4. "You are small, for a giant. But you will grow."

It is original. It sets up what the game already tells (the Valley of Broken Kings, the titans beyond it, growth)
in four short lines, and gives the golden light its meaning.

## 1. The opening (`cutscene.descent`)

`data/cutscenes/cutscene_descent.json`: **1,700 ticks (28.3 s)**, played by the existing cutscene system
(`CutsceneScreen`, `CutsceneRules`) over Giant's Hollow, any key or click skips it at once.

| ticks | shot | what happens |
|---|---|---|
| 0-360 | sky | on the Cradle, looking straight up: the day darkens (`dim` 0.85), the clouds part, a ring of gold opens and the light starts down; line 1 |
| 360-700 | valley | high over the south rocks: the column stands on the Cradle among the cliffs and pines; line 2 |
| 700-1000 | descent | on the path north of the Cradle at a man's height: the giant comes down the light (`airborne` clip, 46 m to 7 m); line 3 |
| 1000-1090 | touchdown | he lands (`land` clip): a shake, dust, a ring of light runs out over the ground (16 m), the footfall and body-land sounds |
| 1090-1300 | landed | low before him, looking up; the column draws back up into the sky (`lift`) |
| 1300-1530 | roar | he roars; the day comes back (dim to 0 by 1460); line 4 |
| 1530-1700 | behind | behind him, and over the last 170 ticks (`handover`) the camera moves onto the play camera's own place and the black bars slide away, so play goes on from the same picture |

New in the cutscene system (all data-driven, usable by any cutscene):

- `beams` (`CutsceneScreen` + `HeavenLight`, `scripts/presentation/heaven_light.gd`): a column of golden light with
  a brighter core, a soft sky disc and a cloud layer whose hole opens with it, a pool and an outrunning ring on the
  ground, an omni light and drifting motes. It reaches down from the sky (`grow`), rings on `impact`, and draws back
  up (`lift_start`, `lift`). Unshaded additive shaders: it costs a few draw calls in the Compatibility renderer.
- `dim`: the level's sun, ambient, sky and fog dimmed under the opened sky (put back when the cutscene ends).
- `handover`: the camera's last ticks ease onto the play camera (`CutsceneRules.handover_at`); the letterbox slides
  away with it.
- `giant` actors play the giant's own clips by name (`airborne`, `land`, `roar`, `idle`).
- Skip: any key, mouse button or pad button (`CutsceneScreen.is_skip_press`), not only Enter / Esc; the hint reads
  "Any key or click: skip".

When it plays: `GameSession._check_intro` sets `descent_due` on a **New Game in the Valley** only (never on a
Continue, never twice in a game - `ExpansionState` notes it seen - never headless, in tool runs or with
`--no-cutscenes`); `_on_level_entered_cutscene` plays it once main's loading gate lets go. main.gd holds a black
cover over the first frames of a level until the opening's screen is up, so the Valley never flashes before it.
The existing quest flow is untouched: the opening is presentation, the quest starts as before.

## 2. Something to do within 30 seconds

- `data/world/encounter_hollow_raiders.json`: a raiders' camp 22 m north of the Cradle, in front of him when he
  lands (the player now starts facing it, yaw 10): a sentry and two raiders (camp raiders - `enemy.camp_raider`, soldiers with less health and armour, one swing at a time with long pauses and low morale, so the first fight is fun and they soon run - no faction: hostile,
  one commander so morale and fleeing work) and two camp folk (villagers who run for the gap in the Hollow when he
  comes). Not counted against the encounter budget (like the sparring post), so the Valley's later encounters are
  unchanged.
- Props to smash, from the layout (`tools/data/valley_layout.json`, rebuilt into `valley.tscn`): a trampled
  palisade, a fence, four crates (one stacked) and a red banner.
- `quest.tutorial`'s first stage is now **"Smash the raiders' camp"** (any fence, palisade or crate broken, or the
  raiders driven off), marked with `valley.marker.raider_camp`; the bot breaks the fence.
- The tips, reordered so the fun verbs come first: "Smash! Press Mouse Left." (on waking), then "Smash harder!",
  "Stomp! Press 1.", lock-on, and the camera toggle last.

## 3. No creator before playing

- New Game starts at once with a ready-made giant, `appearance_preset.northern_chieftain` (red braids, a forked
  beard, furs and a jerkin: `TitleScreen.STARTER_PRESET`, `starter_appearance()`), in the click (the pointer lock).
- "Make your own giant first" - a small link under New Game - runs the same New Game through the creator.
- In play: the pause menu has **Change your look** (the creator as a shrine opens it: free changes, Cancel puts the
  old look back); every shrine still has it. The creator's subtitles say so.

## 4. The clean HUD (Settings > HUD: Clean / Full; Clean by default)

- The debug world sign "PROTOTYPE PACING..." is gone from the Valley.
- Bars: no numbers; they fade out (0.6 s) once nothing has changed for 3 s, and come back on any change, in combat
  (`pools.in_combat()`) or under 35 % health (`Hud.bars_shown`). The XP bar shows "Lv 1" and fades with them. The
  mode line under the bars is hidden.
- Hotbar: only the filled slots, centred; the STOMP switch hides, GRAB shows while it can pick up or holds
  (`Hud.slot_shown`).
- The world signs (the level's `Signs` Label3Ds) and the far place marks (`HudPlaceMarker`) hide; the region banner
  still names an area as he enters it.
- Quest tracker: one short line (the current objective), no titles, need lines, side quest or pacing note.
- Tips: one large line in the top centre (under the region banner), no "TIP" title, fading after 7 s; a new tip
  shows at once.
- The mini-map is off by default (Settings > Mini-map brings it back; its region is empty while it is off).
- **HUD: Full** brings back every number and label as before.

## 5. The title screen

`ui/screens/title_backdrop.gd` (`TitleBackdrop`, added by main.gd when there is a display): the giant in the
starter look, at stage 3's size, standing in his column of golden light at dusk on the Cradle, cliffs and pines
round him, four people of the Valley at his feet looking up; its own sky and sun; a camera low and to the side,
swaying slowly (46 s). The menu is a column on the left over a soft shade with the title in gold; Settings and
Controls open on a wider dark panel. Keyboard, mouse and pad work as before (the same focus rows, plus the
"Make your own giant first" link under New Game). Headless (the tests), the old layout.

## 6. The launcher (`web/launcher.html`)

Short now: the masthead (build line), the title, one line - "The gods sent you down on a road of golden light. You
are a young giant: smash, stomp and grow into a titan." - the poster with the big Play button and the download
note. Everything else (the long pitch, controls, what to try, about this build) is folded under **About the game**
(a `<details>`), still on the page for the in-game controls sheet and the page's tests. The poster is the title's
backdrop (`docs/screenshots/00_golden_light.jpg`, copied by `tools/build_web.sh`). The BUILD line and the download
note are unchanged.

## Measurements

- Opening: 28.3 s (1,700 ticks); skippable from its first frame; the handover 2.8 s.
- From the end of the opening to the camp: 22 m, in front of him. The sentry sees him from the Cradle (the
  encounter wakes at 45 m) and the raiders reach him about 2 s after control comes back (the filmed New Game:
  120 frames after the handover they were at his feet); the first tip ("Smash! Press Mouse Left.") shows at once.
- The camp raiders (90 health, 5 armour, one swing every 2.6-3.6 s) leave a giant who only swings blindly at about
  half health after 12 s of three of them, where three soldiers had killed him in about 10 s in the first film.
- Clean HUD at 1280 x 720 on the first view: the resource panel faded out, two hotbar slots, one quest line, one
  tip line; no mini-map, no world signs, no far marks.

## Tests

- New: `tests/integration/test_open1.gd` - the record (2-4 lines, 20-40 s, the gods and the golden light), the
  light's grow / impact / lift and the handover, when the opening is due, that it plays over the level, any key
  skips it and control comes back (the play camera, the world running, gameplay input), New Game skipping the
  creator with the starter giant, the pause menu's Change your look, the debug sign gone, the HUD rules (the bars
  fading and coming back, filled slots only, Full bringing everything back), the world signs hiding, the tip's
  place, the title backdrop.
- Changed, with their intent kept: the creator tests (`test_creator_screen`, `test_session_flow`,
  `test_title_checkpoint_names`) reach the creator through "Make your own giant first" and check New Game's direct
  start; `test_ui_focus` walks the new link; `test_session_flow`'s pause items include Change your look in play;
  `test_cutscene_screen`'s keyboard hint is "Any key"; `test_minimap` turns the map on (it is off by default);
  `test_hud_layout` checks the regions for Clean and Full with the map off and on, and runs the full HUD's own
  layout checks with HUD: Full, as `test_quest_runner`'s pacing-note check does; `test_valley_content` puts the
  Hollow's raiders first on the critical path (now the first soldiers met).
