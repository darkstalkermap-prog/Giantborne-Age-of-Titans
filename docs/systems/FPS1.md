# FPS1 — Show frame rate

A small package on `pkg/fps1` from the dev head (`540b71e`, the launcher's BUILD line). The version stays
**0.19.0-m19**; no texture, font or sound was added. The owner felt the web build play "a little choppy". A comparison
of the current build with the one before found no slowdown in the code, so this package lets the owner see, on their own
computer, whether the game drops frames and where: a switch in Settings and a small number in the corner.

## 1. What it is

**Settings → Show frame rate** (off by default). While it is on, the bottom-right corner of every screen says

    60 FPS  slowest 22 ms

- **60 FPS**: the frames drawn in the last half second, divided by that half second's length, rounded.
- **slowest 22 ms** (smaller, beside it): the slowest single frame of the last two seconds, rounded to a millisecond.
  A hitch shows here for two seconds even when the frames per second hardly move.
- **The colour** follows the number shown: white (the HUD's text colour) at 55 FPS or more, yellow below 55, red
  below 30.
- It changes twice a second. It counts the **real frame times** (`_process`'s delta: each drawn frame), not the
  simulation's fixed 60 Hz tick, and it keeps counting while the game is paused (the menus).

## 2. Where it is

- **The setting**: `"show_frame_rate": false` in `Settings.DEFAULTS` (`scripts/core/settings.gd`), declared, merged,
  saved and read as every other switch (a bool; a saved value of another kind is ignored).
- **The row**: on the Settings page (the pause menu's and the title's), right under **Graphics preset** in "Camera,
  controls and display", before the Gameplay section (so the Gameplay rows keep their places; "Crush underfoot" is
  still the last row). Its label says what it is in plain words, "Show frame rate (a small number in the corner: how
  smoothly the game is running)"; the check box's tooltip gives the numbers. It is a check row like the others: it
  switches the readout on or off at once (no restart) and saves the choice. The keyboard and the pad reach it from
  "Graphics preset" with one step down.
- **The readout**: `FrameRateReadout` (`ui/frame_rate_readout.gd`), a CanvasLayer that Main makes in every mode
  (the title, a level, the data errors: `scripts/main.gd`). It is on **layer 100**, above the game's UI (Main's layer
  10: the HUD, every screen, the loading label) and the beanstalk's fade (layer 90), so the pause menu, the map, the
  player screen, the creator and the title never cover it. Main already makes the HUD and the screens in every mode,
  so no new autoload was needed.
- **The corner: bottom right**, 10 px from the right edge and 4 px from the bottom. It is the one corner nothing
  uses at every supported size: the top left has the level tabs of the map and the player screen's tab row, the top
  right the mini-map, the bottom left the resources panel. In play the hotbar's GRAB slot ends at x 1062 of 1280 and
  the readout starts at 1098 even at its widest text; in the menus the footer line is centred (x 280..1000 at 1280)
  and the full-screen frames end 34 px above the bottom edge (`PlayerScreen.BOTTOM`), the map's panel 44 px above it,
  while the readout is 25 px tall in the bottom 29 px.
- **Readable on sky and ground**: the text has the HUD's drop shadow and sits on a faint dark box (black at 45 %), as
  the HUD's panels do.

## 3. The numbers

| What | Value |
| --- | --- |
| The rate's window, and how often the text changes | 0.5 s (`REFRESH_S`) |
| The slowest frame's window | the last 4 half seconds, 2 s (`HALVES`) |
| White / yellow / red | 55 FPS or more / below 55 (`FINE_FPS`) / below 30 (`BAD_FPS`) |
| Colours | `UiKit.TEXT`; yellow `Color(1.0, 0.86, 0.30)`; `UiKit.BAD` |
| Text sizes (px on a 720 px screen) | 16 (the rate), 12 (the slowest frame) |
| The box | 25 px tall; 150 px wide for "60 FPS slowest 17 ms", 172 px at "999 FPS slowest 9999 ms" (it grows left) |
| Canvas layer | 100 (`LAYER`) |

## 4. Its cost

- **Off**: hidden, and its `_process` is switched off - nothing runs and nothing is drawn.
- **On**, each frame: one count, one sum and one maximum of two numbers (`_process`). Only twice a second are the two
  texts made (`describe`: the only string formatting) and set, and a label's colour is set only when it changes
  (`HudKit.set_font_color`). Measured in the container (the Valley in daylight, the Compatibility renderer under Xvfb):
  `_process` 0.19 µs a frame, 0.32 µs a frame on average with the refresh every 30th frame, a refresh 4 µs; the frame's
  draw calls 189 with it off and 192 with it on (one box, one per text size; the medians of 30 frames, twice each).

## 5. Tests

- `tests/unit/test_fps1_readout_text.gd` (30 checks): `FrameRateReadout.describe` and `tier`, pure - the words
  ("60 FPS", "slowest 17 ms", 62.5 ms rounding to 63, a 1.5 s frame), the rate as frames over time rounded (no
  division by zero), the tiers at 55 / 54 / 30 / 29 and by the number shown (54.5 shows 55 and is white), the colours.
- `tests/integration/test_fps1_frame_rate.gd` (85 checks): the setting off by default, saved and read back with the
  others (a value of the wrong kind ignored); the row right under "Graphics preset", the Gameplay section after it,
  the crush row still last, one focus row per setting, the pause menu's focus reaching it from the graphics preset;
  the check box switching the readout on and off at once (visible and processing, or neither); off, nothing counted in
  10 frames; on, the drawn frames at `--fixed-fps 60` read "60 FPS slowest 17 ms" in white; fed by hand, a 125 ms
  hitch reads "50 FPS slowest 125 ms" in yellow, stays in "slowest" for four half seconds and leaves on the fifth, a
  slow half second reads "16 FPS" in red; the layer above every `layer = N` in the game's scripts; the box in the
  bottom-right corner, clear of every HUD region (`Hud.layout_regions`), the footer line and the full-screen frames at
  the HUD layout test's five sizes; Main making one over the title.
- `tests/slow/test_h6_settings_page.gd`, `test_ui_focus.gd`, `test_hud_layout.gd` and the other settings, screen and
  HUD suites pass unchanged (the new row is not last, and no test counted the rows).
- Stills (kept outside the repository): the Valley in daylight at 1280 x 720 with the readout on, the pause menu's
  Settings page with the row focused, the map; and the three colours over a bright slope. The container renders in
  software at about 8 frames a second, so its own stills read "8 FPS slowest 143 ms" in red.

## 6. Files

- `ui/frame_rate_readout.gd` (new): the readout, `describe` and `tier`.
- `scripts/core/settings.gd`: the setting.
- `scripts/main.gd`: makes the readout in every mode.
- `ui/screens/settings_pages.gd`: the row (`frame_rate_row`, `FRAME_RATE_TEXT`).
- `tests/unit/test_fps1_readout_text.gd`, `tests/integration/test_fps1_frame_rate.gd` (new).
- `README.md` (§3 and the browser build's paragraph).

## 7. Notes

- The F3 debug panel (debug builds only) keeps its own frame-time numbers; this readout is for every build, the web
  release included.
- A threat arrow or an off-screen objective marker slid into the very bottom-right corner would draw under the
  readout: those overlays keep clear of the HUD's panels only, and the readout is not one of them.
- The tooltip with the numbers shows for the mouse only; the label's own words are what a pad player reads.
