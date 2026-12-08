# LOOK6 — the world's light, shadows and ground: less flat, at a measured cost

A look package on `pkg/look1` from `60fd547`. The owner: "bump the world graphics up it looks flat to play in"; frame
cost matters as much as the look, and the Web (always `low`) comes first. Every frame was drawn by Mesa's llvmpipe under
Xvfb (the giant's third-person camera; the Valley's Giant's Hollow, the trail, the Old Wood, the fields, the village, the
river, a slope and a wide view; the world at the Kingsgate shelf and Millford, four headings each), `low` and `medium`,
before and after, and the Valley again at 1,920 x 1,080 and 2,560 x 1,440 (a Web canvas at devicePixelRatio 1.5 and 2).
Evidence (stills, logs): outside the repository.

## What made it flat

1. **No sun shadows on `low`** (off since P17b: two splits to 120 m doubled every view's draw calls). The giant, the
   people, the trees and the buildings floated on the ground; nothing said where the sun was.
2. **Flat light.** On `low` a strong sky ambient (0.85) against a modest sun (1.25) and a warm sky (`sky_warm` 0.45):
   the shade nearly as bright as the light and as warm (no cool shade against a warm sun), and the whole frame browner
   and darker than `medium`'s (a cliff's lit face 120 / 106 / 83 against 149 / 138 / 121).
3. **Uniform ground and rock.** Each ground was one colour with faint checker lines to the horizon; each cliff one flat
   colour on a box, so a cliff read as card.
4. **No near haze.** The Valley's depth fog began at 120 m (the world's at 400 m): nothing between the giant and the
   middle distance told near from far.
5. **The world's hills had no slope tone** on `low` (`medium` had the terrain's self-shadow).

There is no day and night cycle: the light only darkens under a storm or the ash (`StormWeather`, relative to the
level's own values, unchanged).

## What changed

### 1. The presets (`data/world/level_valley.json`, `level_world.json`)

| | Valley `low` (the Web) | Valley `medium` | World `low` (the Web) | World `medium` |
| --- | --- | --- | --- | --- |
| Sun shadows | off -> **one split to 50 m** | two splits to 120 m (unchanged) | off -> **one split to 60 m** | two splits to 120 m (unchanged) |
| `shadow_arms` | -> 3 | -> 3 | -> 3 | -> 3 |
| Ambient (sky) | 0.85 -> 0.8 | 0.8 | 0.85 -> 0.8 | 0.8 |
| Sun | 1.25 -> 1.3 | 1.25 -> 1.3 | 1.25 -> 1.3 | 1.25 -> 1.3 |
| Saturation | 1.2 -> 1.18 | 1.2 -> 1.18 | 1.2 -> 1.18 | 1.2 -> 1.18 |
| `sky_warm` | 0.45 -> 0.3 | 0 -> 0.3 | 0.45 -> 0.3 | 0 -> 0.3 |
| Haze (`fog_m`, curve, sun scatter) | 120-300 m, 1.0, 0 -> **40-450 m**, 1.0, 0.2 | the same | 400-1,800 m, 1.0, 0 -> **150-1,600 m**, 0.9, 0.2 | the same |
| Glow | none | 0.2 | none | 0.2 |
| The 3D view's megapixels on the Web (`max_3d_mp`) | no cap -> **1.5** | no cap -> **2.3** | no cap -> **1.5** | no cap -> **2.3** |

Filmic tone mapping (exposure 0.95, white 6), the shadows' blur (1.0) and the scenery and terrain distances, MSAA and the far plane are unchanged. The haze's
density stays the level's (the Valley 1.0, the world block's `fog_max` 0.85), as does its colour, so the storm and the
ash still darken it.

- **`shadow_splits`** (1, 2 or 4; `LevelRoot.SHADOW_SPLIT_MODES`): the sun's shadow mode; without it the scene's own.
  One split is the cheap one: in Godot 4.6's Compatibility renderer each split draws its casters again.
- **`shadow_arms`**: the shadows reach at least this many of the giant's camera distances (his growth stage's
  `camera_distance_m`: 6.5 m at stage 1, 23.5 m at 6, 49.5 m at 10) from the camera
  (`LevelRoot.shadow_reach_m`), so a grown giant, whose camera stands far behind him, still stands on his shadow and
  sees the ground's shadows round him. The level follows the giant's stage (a growth, a restored save) once a frame
  while a preset uses it (a float compare). With 3 the reach is the preset's own to stage 4 in the Valley (50 m) and
  stage 5 in the world (60 m); at stage 6 it is 70.5 m, at stage 10 148.5 m.
- **The haze** (`LevelLight`, the light block's `fog_m` [from, to], `fog_curve`, `fog_sun_scatter`): the depth fog's
  distances, curve and sun scatter in place of the level's own; each key left out keeps the level's. The near haze
  starts the aerial perspective at the middle distance (the Valley's trees at 120-160 m are 10-20 % hazed;
  before, nothing nearer than 120 m was); the far end is nearer in the world than before (1,600 m) and farther in the Valley (450 m). `LevelSchema` checks `fog_m` rises and ends within the far plane, and that
  `shadow_splits` is 1, 2 or 4.

The sun's direction is unchanged (50 degrees up, from the south-south-west): the Valley's route runs north and then east,
so a lower or turned sun put the main views against the light or in shade.

### 2. The ground (`ground_checker.gdshader`, `frost_ground.gdshader`, `skyline.gdshader`)

- **The Valley's grounds** (and the sandbox's and the test arenas', which use the same shader): two octaves of world-space
  value noise (about 48 m and 6 m) vary the tone, cooler and darker against warmer and lighter (`variation`, 1 by
  default); the checker lines fade out between 40 and 110 m, so the far ground is no longer a grid.
- **The world's terrain**: the same two octaves (about 77 m and 9 m), and a slope tone: ground steeper than about 16
  degrees takes a drier, browner tone, full past about 44 degrees. The skyline (the land beyond 700 m) takes the same
  slope tone, so the near and far terrain meet without a seam.

### 3. The Valley's cliffs (`valley_rock.gdshader`; `tools/builders/valley.gd`, the six district scenes)

The cliffs' boxes are drawn as rock: strata along the height, weathered streaks down the faces, a darker foot where they
meet the ground and the flat tops grown over in the grass's colour; world space, value noise, no texture, the detail
fading out between 60 and 220 m. The two cliff materials (`valley_cliff`, `valley_cliff_dark`) keep their colours as
the shader's `albedo`. The builder writes them (`_rock_mat`); the district scenes were edited to match (one material
each, the same draw calls). The shader has no `vertex()`, so its shadow pass is the plain depth one.

### 4. Fewer casters in the world (`jack_props.gd`, `jack_pond.gd`)

The bean patch's 21 small meshes and the millpond's bank and lilies lie on the ground and no longer cast: their
shadows were invisible and cost Millford's view 11 draw calls (59 -> 48).

### 5. The Web's 3D resolution (`max_3d_mp`; `LevelRoot.scale_3d_for`)

On the Web the canvas is drawn at the screen's devicePixelRatio (the export's `allow_hidpi` and its canvas resize
policy): a 1,280 x 720 page on a screen scaled to 200 % is a 2,560 x 1,440 canvas, four times the pixels at the same
preset, and a laptop scaled to 125-200 % is the likely player's. The UI scales with the canvas (stretch mode
`canvas_items`), so its text is sharp at any ratio; the 3D view need not be drawn at that resolution. A preset's
`max_3d_mp` caps the megapixels the 3D view renders on the Web, with `Viewport.scaling_3d_scale` (bilinear: the
Compatibility renderer's only mode in 4.6, FSR being Forward+ only); the UI is drawn over it at the canvas's full
resolution. The scale is the largest, in hundredths, that keeps the 3D view within the cap (at least 0.5); it is worked
out again on every change of the canvas's size (a resize, or a devicePixelRatio change, which resizes the canvas) and
put back when the level leaves. A native window keeps 1.0 up to 3,840 x 2,160 (`NATIVE_MAX_3D_MP`, 8.3 megapixels).

| The canvas (a 1,280 x 720 page at devicePixelRatio) | Its pixels | `low`: 1.5 megapixels | `medium`: 2.3 megapixels |
| --- | --- | --- | --- |
| 1,280 x 720 (1) | 0.92 M | 1.0 | 1.0 |
| 1,600 x 900 (1.25) | 1.44 M | 1.0 | 1.0 |
| 1,920 x 1,080 (1.5) | 2.07 M | 0.85: 1,632 x 918, 1.50 M (72 %) | 1.0 |
| 2,560 x 1,440 (2) | 3.69 M | 0.63: 1,612 x 907, 1.46 M (40 %) | 0.78: 1,996 x 1,123, 2.24 M (61 %) |

The still at devicePixelRatio 2 (2,560 x 1,440, capped against uncapped, crops at 1:1): the HUD's text is the same,
pixel for pixel; the 3D view's edges are a little softer and their steps larger. One 3D pixel is then 1.6 canvas
pixels, 0.8 of the page's pixel: still finer than the same page on a screen at 100 %.

**What it saves, and how it balances the shadows.** The Valley at `low` with the Web forced on, back to back with
`60fd547`, the giant's still views, two runs each and each setting measured twice a run (the mean of the views;
llvmpipe, so a frame's time is the CPU drawing every pixel and the shadow map; the draw calls do not change with the
scale):

| The canvas | Before: frame / render ms | After, uncapped | After, capped | The 3D view |
| --- | --- | --- | --- | --- |
| 2,560 x 1,440 (devicePixelRatio 2), 8 views | 268 / 209 | 323 / 263 (+21 / +26 %) | **229 / 169 (-15 / -19 %)** | 0.63: 40 % of the pixels |
| 1,920 x 1,080 (1.5), 4 views | 152 / 113 | 200 / 155 (+31 / +37 %) | **179 / 136 (+17 / +21 %)** | 0.85: 72 % |
| 1,280 x 720 (1), 4 views | 135 / 96 | 166 / 126 (+24 / +31 %) | the same (no cap) | 1.0 |
| `medium`, 2,560 x 1,440, 8 views | 877 / 828 | 879 / 822 | **658 / 602 (-25 / -27 %)** | 0.78: 61 % |

So at devicePixelRatio 2 the cap pays for the shadows, the haze and the new shaders and leaves the frame about a sixth
cheaper than before; at 1.5 it pays back about 40 % of their cost; at 1 and 1.25 nothing is capped and their cost is
the one measured below (about a third more draw calls). On llvmpipe the pixels cost about 40 ms a megapixel and the
look 30-55 ms a frame, growing a little with the size (most of it drawing the shadow map on the CPU); on a GPU the
look's cost is mostly its draw calls (CPU) and a depth-only shadow map of a few dozen casters, while the pixels the cap
removes are shaded fragments, so a GPU-bound laptop gains more than these figures show. A lower cap (1.2 megapixels at
`low`, about 1,460 x 820) would pay back more at 1.5 and soften the view more; it is one number in each level record.

### 6. The giant's back and the shade's tint (`weapon_visuals.gd`, `level_light.gd`, the Valley's stone)

A review of the stills found two faults that the sun's shadows brought out.

**A dark smudge on the giant's upper back.** It showed in third person at `low` (one split to 50 m) as a blotch, and at
`medium` (two splits to 120 m) as a long streak. It was the shadow of his club: at idle he carries it on his right
shoulder, and its head (0.48 x 1.85 x 0.48 m at stage 1) stands between the sun and his back. At the shadow map's
resolution its edge read as dirt. It was not the body's shadow proxy: the smudge stayed with the proxy hidden (the proxy
is the body inset 1.2 cm, without the hair). It was not the hair either: the hair cards cast nothing while a proxy
exists. With the club not casting, the smudge was gone from every view: stages 1 and 6, from behind, the front and his
right, in first person, at `low` and `medium`.

`WeaponVisuals.build` now turns casting off on every part of a weapon in a hand (`_no_shadows`). This covers the
giant's, the enemies' and the allies' weapons. A weapon rack's weapon keeps its shadow (`build(rec, true)`). The giant
still casts his whole shadow on the ground through the proxy; only the club's outline is gone from it. A held weapon's
parts were drawn again in every split, so a view with the giant in it costs 1 draw call less at `low` and 2-3 less at
`medium` (the eight stills: Giant's Hollow 142 -> 141 and 194 -> 192; the world at Millford, `low`, 72 / 109 / 86 / 62
-> 71 / 108 / 85 / 61).

**The shade read purple-blue on grey stone.** Two things caused it:

- The Valley kit's stone was itself a little blue (`stone` 0.52, 0.52, 0.55 and `stone_dark` 0.38, 0.38, 0.42; the
  hollow's plaza is `stone_dark`).
- The shade is lit by the ambient light: 80 % the procedural sky of `LevelLight`, whose top was a saturated blue
  (0.30, 0.45, 0.68), and 20 % the level's ambient colour. The filmic toe and the saturation (1.18) pushed the dark
  values further toward violet.

The fixes:

- The kit's stone is now the open world's (`WorldLayout.PALETTE`: 0.56, 0.55, 0.53 and 0.40, 0.39, 0.38). The 21
  scenes saved from the kit, and its two saved materials, were changed to match: the same materials, the same draw
  calls.
- The sky's top is a greyer blue (`SKY_TOP` 0.346, 0.446, 0.634; at `sky_warm` 0.3, 0.44, 0.48, 0.57).

Two greyer tops were also tried and dropped: each left the tan path's shade warmer than its light, because the lower
half of the sky is brown.

In the stills at `low` (8-bit sRGB, medium the same):

| | Before | After |
| --- | --- | --- |
| The plaza in his shadow | 38, 47, 68 (blue / red 1.79) | 45, 48, 57 (1.27): a cool grey |
| The plaza in the sun | 148, 148, 160 | 158, 151, 145 |
| The grass in shade | 37, 63, 38 | 40, 63, 36 |

The tan path's shade stays a little cooler than its light.

There is no day and night cycle to check. The storm and the ash darken the light relative to the level's own values,
as before.

## Cost (llvmpipe under Xvfb; no GPU: judged by draw calls and CPU render time)

The Web default (`low`), back to back with `60fd547`, two runs each (the draw calls were identical in both runs):

| Measure | Before | After | Change |
| --- | --- | --- | --- |
| The Valley walk (`valley_walk --walk-teleport`, rendered, 640 x 360): draw calls p50 / p95 / max | 92 / 127 / 149 | 125 / 165 / 192 | +36 % / +30 % / +29 % |
| The Valley walk: `cpu_render_ms` p50 (two runs) | 33.3, 33.8 | 47.8, 46.6 | +42 % (llvmpipe draws the shadow map on the CPU) |
| The Valley walk: `idle_ms` p50 (two runs) | 6.7, 6.9 | 7.3, 7.0 | about +0.4 ms |
| The static Valley (`tools/draw_call_probe.tscn --q=low`, 16 views): the largest view | 91 | 123 | +35 % |
| The static Valley: every view | 67-91 | 99-123 | +23 % to +51 % (+32 a view on average) |

The giant's stills (1280 x 720, the HUD and the giant in view; median of 20-30 frames):

| Valley view | Before | After |
| --- | --- | --- |
| Giant's Hollow | 111 | 142 (+28 %) |
| The trail | 82 | 112 |
| The Old Wood | 107 | 141 |
| The fields | 104 | 127 |
| The village | 95 | 136 |
| The river | 94 | 126 |
| A slope | 52 | 75 |
| Wide | 103 | 128 |

The world walk and the world's stills: see `docs/PERFORMANCE.md`, "LOOK6".

**Fewer casters did not pay.** Turning the casters off group by group (one split at 50 m): the sun's shadows with
nothing casting cost 0-4 draw calls; the cost is the caster pass, per caster: the districts' merged boxes 7-13 a view,
the props 5-15, the trees 3-9, the actors 1-8 (their rigs cast one skinned mesh each, the giant a proxy). The props
under 5 m cast nothing that costs a draw call; leaving out every prop (the gates, the fences, the fallen trees, the
oaks) saves 4-15 a view and loses most of what the shadows are for. Distance matters little (30 m saves 2-11; 80 m
costs 5-33 more), two splits 9-19 more. One split to 50 m with every caster is the choice: every view stays far
under the 250 budget.

The new shaders cost no draw calls: the ground and terrain shaders add a few noise lookups a pixel, the rock shader is
one new shader (the level warm-up draws the level with the real sun, so it compiles there when a cliff is in its
view, else on the first frame one is drawn). The files: the rock
shader 2.3 KB; the others grow by about 1.5 KB in all.

## Checks

- `test_graphics_quality`: the presets as recorded (the Valley's `low` shadows, splits, arms and 3D cap), the splits and
  the reach that follows the giant's stage (`test_shadow_splits_and_the_reach_that_follows_the_giant`), the haze and
  its way back (`test_the_light_blocks_haze_and_its_way_back`), the 3D cap
  (`test_the_web_caps_the_3d_resolution_and_follows_the_canvas`: the scale for each canvas, within the cap; on the web
  it follows the view's size and the preset, a native window keeps 1.0, and the viewport's own scale comes back when
  the level leaves), the held weapon and the shade (`test_held_weapons_cast_no_shadow_and_the_shade_is_grey`: every
  part of a held club, titan's club, reinforced hammer, sword, axe, uprooted tree and fists casts nothing, a racked one
  casts; the sky's top is a blue at `sky_warm` 0 and 0.3, greyer at 0.3; the kit's stone is the world palette's and
  no bluer than it is red).
- `test_schemas_v2`: `test_look6_preset_keys` (the new keys valid in both records; 3 splits, negative arms, a falling or
  too-far `fog_m`, a zero curve and a 3D cap under a quarter megapixel or given as text are errors).
- `test_valley_smoke`: the Valley's depth fog is its preset's haze (was: from 120 m).
- `test_world_build`: the static world's budget is now two numbers: at most 40 draw calls a view without the sun's
  shadows (unchanged, the old pin) and at most 65 with them (measured 63 at most, the woodcutters' camp);
  `world_draw_probe.gd` measures each view both ways.

## Left out

- A `high` preset: nothing measured needed one; `medium` already has two splits, MSAA and glow.
- MSAA and glow on `low`: an extra pass each on the Web.
- Contact darkening beyond the cliffs' foot: the shadows ground the actors and props; an ambient-occlusion pass is not
  available in the Compatibility renderer.
- A lower or turned sun, a sky background (an extra pass, and the storm's flat colour), height fog (milky).
- A 3D scale that follows the frame time on the Web: the cap is fixed per preset and follows only the canvas's size.
