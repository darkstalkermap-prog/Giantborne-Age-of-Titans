# WORLD1 — The world's nature: textured ground, real trees, rock, grass and sky

Package `pkg/world1`. The version stays **0.19.0-m19**; no save or gameplay change. The brief: make the world look
real, natural and cool - textured ground first, then real trees with LODs, rock cliffs, boulders and stone, grass and
ground cover, the sky, light and haze (OPEN1's golden descent kept), and graphics presets that keep a real low preset
for the web. Every downloaded asset is CC0 from Poly Haven; everything else is built from code. The titans
(`assets/creatures/`) are untouched.

## 1. What changed, by item

### 1.1 Textured ground
* **One ground shader for every ground** (`assets/shaders/nature_ground.gdshader`, its layers in
  `nature_ground.gdshaderinc`): six CC0 scans in one 2D texture array - grass, forest floor, dirt, gravel path, rock,
  paving - mapped in world space and **blended by their heights** (pebbles and roots poke through where two meet, not a
  cross-fade); bare earth breaks through the grass in noise patches, rock comes in on steep ground (triplanar, the
  projections that hardly count skipped), a broad tone keeps two fields from reading alike. Near the eye each layer is
  drawn at its own scale, farther off at a quarter of it (rotated so the repeat does not show), past 160 m without
  normal maps.
* **The Valley's ground mask** (`tools/world/valley_nature.gd`, `ValleyNature.mask_image`): an RGBA image of the
  whole Valley at 1 m a texel, drawn from `tools/data/valley_layout.json` - R the roads (from their polylines), G dirt
  (the barrow, the riverbanks, round every house), B the forest floor, A paving; grass where none. The shader samples
  it through a little noise so an edge wanders as worn ground does. The old road planes and the seven flat
  `valley_*.tres` materials and `valley_rock.gdshader` are gone: one material draws every district's ground.
* **The streamed world** (`scripts/world/chunk_streamer.gd`): the chunks' terrain uses the same layers, weighted by
  the chunks' existing surface vertex colours (soft grass, hard gravel, wet mud; the region's tint kept). South of the
  frost band `frost_ground.gdshader` draws the textured layers too (`textured`), the frost over them as before.
* The ground maps are built by `tools/world/build_nature.py`. A bug found on the way: the 16-bit displacement maps
  were clipped flat by Pillow's I;16 conversion (height alpha 0, lossy WebP then smeared the colour); the build now
  reads them exactly and writes the ground strip lossless-alpha (`exact=True`).

### 1.2 Real trees with LODs
* **Trees built from code with scanned bark and foliage cards** (`tools/world/nature_meshes.gd`, built by
  `tools/builders/nature.gd`): firs (a tapering trunk with whorls of drooping branch cards, needle tufts, a leader),
  broadleaves (a forked trunk, limbs and leaf-cluster cards), saplings, bushes, ferns, grass clumps, tufts and flowers.
  Seeded: the same seed gives the same mesh, vertex for vertex.
* **Two LODs per tree:** the near mesh (cards, alpha-scissor, wind in the vertex shader) and a far mesh - an opaque
  hull of the crown (`nature_crown.gdshader`, the cards' average colour with a world-noise mottle) and the trunk.
  In the Valley the near MultiMesh ends at 85 m (`ValleyNature.NEAR_END_M`) and its far twin begins there, casts no
  shadow and is stretched by the presets' scenery distance (group `valley_scenery`). Alpha-tested foliage is the
  dearest thing on a slow GPU, so the far trees never test alpha.
* **The world's shared trees** (`assets/world/shared/tree_pine|tree_broadleaf|sapling|bush.res`) are the same
  builder's meshes at the old heights (18, 11.6, 3.2, 2.2 m) - PlayerTrees reads a tree's height from its mesh, so
  felling is unchanged. `tree_small` (the breakable prop) stands as a fir.
* **The fade** (SceneryFade's cone that clears trees out of the giant's way) runs in the nature shaders
  (`nature_common.gdshaderinc`, its constants equal to SceneryFade's); bushes and ferns switch it off
  (`scenery_fade_on`), as the old vertex-coloured plants never faded. FallingTrees draws a felled tree unfaded.
* A felled Valley tree hides all of its MultiMeshes (near, far, shadow twin) but only the near one falls
  (`PlayerTrees`: a far LOD or a shadow-only twin is not part of the fall's look).

### 1.3 Rock cliffs, boulders and stone
* **Cliffs** are meshes now (`ValleyNature.cliff_mesh`, saved as `assets/world/nature/valley/<district>_cliff*.res`):
  the layout's cliff boxes with their faces broken into buttresses, ledges and bulges (3D noise stretched vertically so
  it reads as strata; buried faces skipped; the top rim only rises). `nature_cliff.gdshader`: the rock scan triplanar
  with its normals, strata bands and fall-line streaks, a cooler grey than the scan's sandstone, a damp foot, and the
  ground's own grass on what faces the sky. The cliff meshes cast **no** shadow; the old boxes, invisible, cast it
  (`cliff_shadow`, shadows only) - the same shadow at a fraction of the cost.
* **Boulders** (three seeded rocks), **standing stones, walls, ramparts and the shrines' stone** use the CC0 stone
  scan (`mat_stone`, `mat_stone_dark`, triplanar).

### 1.4 Grass and ground cover
* **GrassField** (`scripts/world/nature/grass_field.gd`, added by LevelRoot to the Valley and the world): grass
  clumps, tufts and two kinds of flowers in 8 m cells within 40 m of the camera, 0.3 a square metre at density 1,
  each cell seeded by its coordinates (the same cell always grows the same grass); it reads the Valley's ground mask
  (no grass on roads, paving or dirt; less on the forest floor) and the world's terrain. Wind in the shader, darker
  roots. Ferns on the Valley's forest floor, bushes where the layout puts them.

### 1.5 Sky, light and haze
* **Photographed skies** (`assets/world/nature/sky_day.jpg`, `sky_dusk.jpg`, from CC0 HDRIs): a light block may
  name `"panorama": "day"` (LevelLight). The sky is turned so the scan's sun stands where the level's sun is
  (`LevelLight.panorama_yaw`), the haze takes the sky's horizon colour and veils the sky only a little
  (`fog_sky_affect` 0.25 - the depth fog's default 1 hid it entirely). A block without a panorama restores the
  level's own background.
* The Valley's and the world's low and medium presets use the day sky; the title backdrop the dusk sky, dimmed and
  turned, with the nature ground, grass, the Cradle in stone, rock walls and fir pines.
* OPEN1's golden descent: its own light block (no panorama) is unchanged; its test (`test_open1`) passes.

### 1.6 Graphics presets
The look is on in **every** preset, low included; the presets choose its cost (`"nature"` in the level's render
presets, `level_schema.gd`; LevelRoot `_apply_nature`):

| | low (the web's default) | medium |
| --- | --- | --- |
| `detail` (global shader parameter `nature_detail`) | 0: one texture scale, no normal maps, fewer noise lookups (ground wander, cliff strata) | 1 |
| `grass` (GrassField density) | 0 (none) | 1 |
| `tree_shadow` (Valley) | `hulls`: the near trees' shadow cast by their far hulls (shadow-only twins) | `cards` |

`NatureWarmUp` (`scripts/presentation/nature_warm_up.gd`) draws one piece of every new shader program behind the
loading screen (`main.gd`'s `hold_until_drawn`), as the people's and the giant's warm-ups do.

## 2. Assets

All from Poly Haven under CC0 1.0, through `api.polyhaven.com` file lists and `dl.polyhaven.org` files; every URL and
sha256 (inputs and outputs) in `tools/world/NATURE_SOURCES.json`, the table in `assets/world/PROVENANCE.md`, the
credit in `CREDITS.md`. Ground: forrest_ground_01, forest_leaves_04, forest_ground_04, rocky_trail, rock_face_03,
rock_tile_floor. Stone: mossy_rock. Bark: pine_bark. Foliage cards: fir_tree_01, pine_tree_01, island_tree_02,
fern_02, grass_medium_01, grass_bermuda_01, dandelion_01. Skies: kloofendal_48d_partly_cloudy_puresky (day),
kloppenheim_06_puresky (dusk).

Files in the repository (`assets/world/nature/`): ground albedo 5.9 MB and normal 4.1 MB (WebP strips, imported as
S3TC texture arrays), foliage atlas 1.5 MB, bark 0.9 MB, stone 1.0 MB, skies 0.33 MB, meshes 0.2 MB, the Valley's
cliff meshes and mask 0.6 MB.

## 3. Measurements

llvmpipe (software GL, 1280x720, `--resolution 1280x720`), the same views before (d68b5a0) and after; frame_ms is the
mean of the measured frames. This machine renders everything on the CPU, so the numbers are relative costs, not a
laptop's frame times; two runs of the same view differ by up to about 15 %.

**Medium** (desktop default):

| View | before | after |
| --- | ---: | ---: |
| Giant's Hollow, first view | 512 | 579 |
| raider camp | 334 | 477 |
| trail | 290 | 511 |
| Old Wood | 384 | 547 |
| Thornwick | 331 | 574 |
| wide valley | 236 | 493 |
| Hollow from high | 220 | 501 |
| Old Kingdom, start | 334 | 486 |
| Old Kingdom, side | 290 | 452 |
| Old Kingdom, back | 229 | 315 |
| Old Kingdom, far | 230 | 318 |
| title | 405 | 561 |

**Low** (the web's default):

| View | before | after |
| --- | ---: | ---: |
| Giant's Hollow, first view | 121 | 196 |
| raider camp | 121 | 151 |
| trail | 130 | 150 |
| Old Wood | 101 | 192 |
| Thornwick | 117 | 163 |
| wide valley | 86 | 152 |
| Hollow from high | 75 | 166 |
| Old Kingdom, start | 142 | 178 |
| Old Kingdom, side | 118 | 179 |
| Old Kingdom, back | 100 | 138 |
| Old Kingdom, far | 106 | 153 |

Where the time goes (the wide valley on low, by hiding parts): the trees' shadow pass was the largest single cost
(about 30 ms of 188) until the low preset cast it from the hulls; the cliffs about 40 ms (half geometry, half shader);
the ground shader about 25 ms. On medium the far trees' hulls (instead of far cards) took the wide view from 824 to
about 490 ms and the cliffs' shadow proxies and the triplanar skip most of the rest.

## 4. Sizes

| | before (d68b5a0) | after |
| --- | ---: | ---: |
| `index.pck` shipped (gzip + base64 parts) | 136.03 MB (10 parts) | 159.74 MB (12 parts of 13.96 MB) |
| `index.pck` raw | 135.21 MB | 158.69 MB |
| the web build as shipped (the gzip + base64 parts of the pck and the engine, the page and its scripts) | 155.68 MB | 180.54 MB |

`tools/build_web.sh`'s budget for -m19 is raised from 140 to **166 MB**; each part stays under 15 MB. The giant's and
the people's shares are unchanged (20.70 of 21.0 MiB, 73.36 of 76.0 MiB).

## 5. Tests

* `tests/unit/test_nature_look.gd` (new): the nature shaders fade by SceneryFade's rule; the sky records and their
  yaw; every output is in the provenance with its sha256; the grass reads the builder's mask; the grass field is
  seeded by its cells; the meshes are seeded and each tree's far LOD is lighter and as tall; the world's trees keep
  their heights; the Valley draws its trees near and far (and the shadow twins), its cliffs as rock meshes; the
  warm-up draws a piece of each program; the presets name the sky, the detail and the low tree shadow, and a
  panorama applies and restores.
* `tests/integration/test_w1_trees.gd`: a felled tree takes its far LOD and shadow twin, only the near one falls.
* Changed: `test_scenery_fade` and `test_tree_fade_world` and `tests/support/tree_sight.gd` (the trees fade through the
  nature shaders, not the old fade material; a material with `scenery_fade_on` off does not fade); `test_c1b_look`
  (the plain terrain material is the nature ground, the frost one textured); `test_build_web_budget`,
  `test_giant_web_presets`, `test_predeclared_m11`, `test_giant_tooling` and `tools/giant/test_giant_tools.py` (the
  -m19 budget 166); `test_world_data` (the world's data budget 5.5 to 5.6 MB: the shared trees are textured meshes
  now, 5.53 MB with them).

## 6. Known limits

* The far broadleaf hulls read as round lollipops close to 85 m; the firs' hulls hold up better.
* The grass on a cliff's top rim can streak where the rim's faces turn; the cliffs' grass is the shader's, not cards.
* llvmpipe numbers only: no GPU here. The low preset is still about 1.3-2x its old cost on this software renderer, most
  of it fill (the textured ground and rock); on a laptop GPU texture sampling is cheap, and the frame-time checks and
  warm-ups are kept.
