# The world's nature: provenance

The maps in `assets/world/nature/` (`*.webp`, `*.jpg`, with their `.import` settings, `foliage_atlas.json` and
`sky.json`) are **derived** from CC0 scans published by Poly Haven (polyhaven.com): ground and rock materials, bark,
the twig, leaf, fern, grass and flower atlases of their plant models, and two sky HDRIs. Everything else of the
world's look - the trees' and plants' shapes, the cliffs' rock meshes, the boulders, the ground's blending, the grass
field, the shaders - is the project's own, built from code (`tools/builders/nature.gd`, `tools/world/nature_meshes.gd`,
`tools/world/valley_nature.gd`, `assets/shaders/nature_*`).

- **Licence:** CC0 1.0 Universal; Poly Haven publishes every asset under it (polyhaven.com/license). No
  attribution is required; the project credits the source anyway (`CREDITS.md`).
- **Downloaded:** from `dl.polyhaven.org` through the file lists of `api.polyhaven.com`: the 1k PNG maps of each
  material (colour, OpenGL normal, displacement), the 1k colour and alpha maps of each plant model's cards and the
  2k `.hdr` of each sky. Their URLs and sha256 are in `tools/world/NATURE_SOURCES.json` (with the sha256 of every
  output). The downloads are not in the repository: the build reads them as data (nothing in them is run).
- **Built by:** `tools/world/build_nature.py` (numpy and Pillow). `--fetch=DIR` downloads, checks and builds,
  `--from=DIR` builds, `--audit=DIR` rebuilds in memory and compares with the files here and the hashes in
  `NATURE_SOURCES.json`. Nothing here is edited by hand.
- **Changes made:**
  - the six ground materials are resampled to 1024 px and stacked into one strip (`ground_albedo.webp`: colour, its
    alpha the displacement stretched to 0..1 for height blending; `ground_normal.webp`: the OpenGL normal), imported
    as one 2D texture array (S3TC);
  - bark and stone: colour and normal resampled to 1024 px;
  - `foliage.webp` (2048 px): cards cut from the plant atlases (colour times alpha) and re-composed - fir branches
    from the fir twig, needle tufts from the pine twig, leaf clusters from the island tree's leaves, fern fronds,
    grass clumps and tufts, flower tufts from the dandelion over grass; near-white stray texels of the source
    atlases removed (alpha 0); regions listed in `foliage_atlas.json`;
  - the skies: read from Radiance HDR, scaled by one energy each (`sky.json`, with the direction of the scan's sun
    and its horizon colour) into an 8-bit JPEG, the lower half (the scan's empty ground) replaced by a warm earth
    tone;
  - lossy WebP / JPEG for the repository's size (the game imports every map VRAM-compressed).

| Source (Poly Haven) | Output | Used for | Downloads |
| --- | --- | --- | --- |
| [`dandelion_01`](https://polyhaven.com/a/dandelion_01) | `foliage.webp` regions flowers_yellow, flowers_white | the grass field's flowers | `alpha` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/dandelion_01/dandelion_01_alpha_1k.png (sha256 `8fa462009b79d587...`)<br>`diff` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/dandelion_01/dandelion_01_diff_1k.png (sha256 `027a05c39dc1cd39...`) |
| [`fern_02`](https://polyhaven.com/a/fern_02) | `foliage.webp` regions fern_a, fern_b | ferns | `alpha` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/fern_02/fern_02_alpha_1k.png (sha256 `ea3c64284c7ebdee...`)<br>`diff` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/fern_02/fern_02_diff_1k.png (sha256 `f8f504bce117647f...`) |
| [`fir_tree_01`](https://polyhaven.com/a/fir_tree_01) | `foliage.webp` regions fir_a, fir_b (its twig card) | the firs' branch cards | `twig_alpha` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/fir_tree_01/fir_tree_01_twig_alpha_1k.png (sha256 `3f399629337e7ac3...`)<br>`twig_diff` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/fir_tree_01/fir_tree_01_twig_diff_1k.png (sha256 `76f6d0c0044d76ba...`) |
| [`forest_ground_04`](https://polyhaven.com/a/forest_ground_04) | ground layer 2, dirt | dirt, the riverbed, round houses, wet ground, bare patches | `diff` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/forest_ground_04/forest_ground_04_diff_1k.png (sha256 `59fd7ca8dbfb83cd...`)<br>`disp` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/forest_ground_04/forest_ground_04_disp_1k.png (sha256 `d96e043c2b971208...`)<br>`nor` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/forest_ground_04/forest_ground_04_nor_gl_1k.png (sha256 `dc30ffdf75d28b2f...`) |
| [`forest_leaves_04`](https://polyhaven.com/a/forest_leaves_04) | ground layer 1, forest floor | the Old Wood's floor | `diff` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/forest_leaves_04/forest_leaves_04_diff_1k.png (sha256 `1d294f9262e17130...`)<br>`disp` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/forest_leaves_04/forest_leaves_04_disp_1k.png (sha256 `8551283a9efe1f2d...`)<br>`nor` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/forest_leaves_04/forest_leaves_04_nor_gl_1k.png (sha256 `7db97bc793af85f0...`) |
| [`forrest_ground_01`](https://polyhaven.com/a/forrest_ground_01) | ground layer 0, grass (`ground_albedo/normal.webp`) | the meadow ground of the Valley and the world | `diff` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/forrest_ground_01/forrest_ground_01_diff_1k.png (sha256 `c4bae8c86c8f9f50...`)<br>`disp` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/forrest_ground_01/forrest_ground_01_disp_1k.png (sha256 `ac071c00c493dd4c...`)<br>`nor` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/forrest_ground_01/forrest_ground_01_nor_gl_1k.png (sha256 `879a84565d016743...`) |
| [`grass_bermuda_01`](https://polyhaven.com/a/grass_bermuda_01) | `foliage.webp` regions tuft_a..d, flower tufts' grass | the grass field's tufts | `alpha` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/grass_bermuda_01/grass_bermuda_01_alpha_1k.png (sha256 `e58b3052aad2f107...`)<br>`diff` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/grass_bermuda_01/grass_bermuda_01_diff_1k.png (sha256 `7ea0fb20949e3f5e...`) |
| [`grass_medium_01`](https://polyhaven.com/a/grass_medium_01) | `foliage.webp` regions grass_a..d | the grass field's clumps | `alpha` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/grass_medium_01/grass_medium_01_alpha_1k.png (sha256 `711a8e49af758d6a...`)<br>`diff` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/grass_medium_01/grass_medium_01_diff_1k.png (sha256 `420dfd0fe7392244...`) |
| [`island_tree_02`](https://polyhaven.com/a/island_tree_02) | `foliage.webp` regions leaves_a..c | the broadleaves' leaf clusters, bushes | `leaves_alpha` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/island_tree_02/island_tree_02_leaves_alpha_1k.png (sha256 `f4341f147988dbe6...`)<br>`leaves_diff` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/island_tree_02/island_tree_02_leaves_diff_1k.png (sha256 `63d3563a22a62151...`) |
| [`kloofendal_48d_partly_cloudy_puresky`](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) | `sky_day.jpg` (2k HDR, scaled to its energy; `sky.json`) | the day sky of the Valley and the world | `hdr` https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/kloofendal_48d_partly_cloudy_puresky_2k.hdr (sha256 `5244534e9cf5b606...`) |
| [`kloppenheim_06_puresky`](https://polyhaven.com/a/kloppenheim_06_puresky) | `sky_dusk.jpg` (2k HDR; `sky.json`) | the title's dusk | `hdr` https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/kloppenheim_06_puresky_2k.hdr (sha256 `99451201586489ef...`) |
| [`mossy_rock`](https://polyhaven.com/a/mossy_rock) | `stone_albedo/normal.webp` | boulders, the Valley's walls and ramparts, the title's Cradle | `diff` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/mossy_rock/mossy_rock_diff_1k.png (sha256 `f829810c87e0cc54...`)<br>`nor` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/mossy_rock/mossy_rock_nor_gl_1k.png (sha256 `08b01ee4387e4bb3...`) |
| [`pine_bark`](https://polyhaven.com/a/pine_bark) | `bark_albedo/normal.webp` | the trees' trunks and limbs | `diff` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/pine_bark/pine_bark_diff_1k.png (sha256 `8496fcea72b809f9...`)<br>`nor` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/pine_bark/pine_bark_nor_gl_1k.png (sha256 `b20acff197ac8c49...`) |
| [`pine_tree_01`](https://polyhaven.com/a/pine_tree_01) | `foliage.webp` regions pine_tuft, pine_tuft_b | needle tufts | `twig_alpha` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/pine_tree_01/pine_tree_01_twig_alpha_1k.png (sha256 `6f91aa99f2c27108...`)<br>`twig_diff` https://dl.polyhaven.org/file/ph-assets/Models/png/1k/pine_tree_01/pine_tree_01_twig_diff_1k.png (sha256 `d02c031de64b8ad6...`) |
| [`rock_face_03`](https://polyhaven.com/a/rock_face_03) | ground layer 4, rock | the cliffs (`nature_cliff`), steep ground, the title's rock walls | `diff` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/rock_face_03/rock_face_03_diff_1k.png (sha256 `6f3be181a09c1489...`)<br>`disp` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/rock_face_03/rock_face_03_disp_1k.png (sha256 `db8c173dd33a21d6...`)<br>`nor` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/rock_face_03/rock_face_03_nor_gl_1k.png (sha256 `69cb133b4c6e7d04...`) |
| [`rock_tile_floor`](https://polyhaven.com/a/rock_tile_floor) | ground layer 5, paving | the ruins' and arena's paving | `diff` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/rock_tile_floor/rock_tile_floor_diff_1k.png (sha256 `41f3547362c05bad...`)<br>`disp` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/rock_tile_floor/rock_tile_floor_disp_1k.png (sha256 `f7905e8868c68c2c...`)<br>`nor` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/rock_tile_floor/rock_tile_floor_nor_gl_1k.png (sha256 `c71205f922e9037b...`) |
| [`rocky_trail`](https://polyhaven.com/a/rocky_trail) | ground layer 3, gravel path | the roads and the world's hard ground | `diff` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/rocky_trail/rocky_trail_diff_1k.png (sha256 `18461325c283f6ef...`)<br>`disp` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/rocky_trail/rocky_trail_disp_1k.png (sha256 `37f45d57ca0a6ead...`)<br>`nor` https://dl.polyhaven.org/file/ph-assets/Textures/png/1k/rocky_trail/rocky_trail_nor_gl_1k.png (sha256 `281e48ce787adcfb...`) |

**Licence of the derived maps:** the project's own; the owner chooses it (the CC0 inputs fit any).
