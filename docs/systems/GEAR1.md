# GEAR1 — The gear's first wear

The version stays **0.19.0-m19**; no texture, font or sound was added. After the smoothness work ("Smoothness after
the titans' bodies" and "A titan's first sight" in `docs/PERFORMANCE.md`), one hitch was still known: **the first
time a gear set was put on**, the game froze for a moment, in the world and again in the inventory's picture of the
giant. This package makes those shaders ahead of time, behind the loading screen and the title, where nobody waits on
them.

## 1. What froze

The giant's own shaders (skin, eyes, hair, beard, cloth, the shell styles) were already made before play: the giant
himself is drawn behind the loading screen, and the title's warm-up (`GiantPreview.WarmUp`) draws him in the
preview's lights. His gear draws with three more shaders, and none of them was ever drawn before a piece was worn:

| Shader | What draws with it |
| --- | --- |
| `giant_piece.gdshader` (two sides) | the worn parts of the Wayfarer, Tanner's, Bonewright and Fetterer sets |
| `giant_piece_one_sided.gdshader` | the Plate set's forged parts |
| `giant_plate.gdshader` | the forged plates of the Iron, Quarry, Bastion, Kingsfall and the other armour sets |

The charms, rings and heart stones draw with the cloth shader, which was already made.

## 2. What it does

- **In the world:** `GearWarmUp` (`scripts/presentation/gear_warm_up.gd`) stands inside the giant's body behind the
  loading screen (`Main.hold_until_drawn`, beside `PeopleWarmUp` and `TitanWarmUp`), the first time in a process. It
  holds a copy of the giant's model shrunk to under 2 cm (`SHRINK`), dressed in `GearWarmUp.look()`: the default look
  plus one piece of each of the three (`PIECES`: Wayfarer's trousers, plate bracers, iron greaves; one slot each, no
  helm, so the hair is still drawn). It is drawn in the loading screen's frames under the level's own lights, fog and
  shadows, then freed.
- **In the previews:** the title's warm-up (`GiantPreview.WarmUp`) now draws that same look, so the inventory's and
  the look-changing screen's previews have the gear's shaders made too.
- **The previews' antialiasing:** the warm-up now draws its first studio frame with the preview's antialiasing
  (`GiantPreview.viewport_msaa()`: 2x MSAA, none on the Web) and its second without it, as the look-changing screen's
  thumbnail tiles draw. Natively the warm-up used to draw without MSAA while the preview draws with 2x, and the
  renderer made every shader of the preview again for it: the first preview after the title took a 2.6 s frame on a
  software GPU. The Web build already matched (no MSAA either way).

## 3. Measured

Natively under Xvfb, llvmpipe at 640 x 360, Mesa's shader cache off, a Valley New Game, then each set put on through
the inventory's path (`Armour.equip`, `refresh_player`) and in a `GiantPreview` as the inventory makes it. The extra
time of the first frame, over the frames before it:

| | Before | After |
| --- | --- | --- |
| In the world: Wayfarer / Plate / Iron | +990 / +615 / +1,140 ms | +74 / +31 / +59 ms |
| In the world: Tanner's / Bonewright | +49 / +76 ms | +86 / +65 ms |
| In the preview: Wayfarer / Plate / Iron | +532 / +424 / +616 ms | +73 / -30 / +2 ms |
| A preview's first two frames after the title's warm-up (the warm-up alone, then a preview) | 134 + 2,628 ms | 113 + 127 ms |
| From the start of the process to control in a New Game | 35.4 s | 33.7 s (the machine's noise: no cost measured) |

A real GPU makes shaders far faster than this software one, so the freezes there were shorter, and the warm-up's cost
is smaller too. The first time a set's files are read is still a short pause where they are not already in memory
(up to 0.66 s on this machine's cold disk; 13-25 ms once read). On the Web the whole game is in memory.

## 4. Tests

- `tests/integration/test_gear_warm_up.gd`: the warm look wears one piece of each of the three shaders and keeps the
  default look; **every armour piece's look draws its gear with a shader the warm-up draws** (a new set with a new
  shader fails here); the node stands in the giant once a process and none without a camera, a level or a model; the
  title's warm-up wears the gear and draws with the preview's MSAA, then the thumbnails', then the preview's again.
- `tests/slow/test_loading_warm_up.gd`: `GearWarmUp.place` before the loading screen's frames, `GearWarmUp.remove`
  after them.

## 5. Not done

- A cutscene that shows the giant in a set he has never worn draws its shaders in the cutscene's own light the first
  time (the cutscene screen's stage).
