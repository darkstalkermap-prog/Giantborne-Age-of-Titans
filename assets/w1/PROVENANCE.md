# W1's textures: provenance

Every image in this folder (besides this note and the `.import` settings) is **generated** by
`tools/textures/build_w1_textures.py` (Python 3.13.18, numpy 2.5.3, Pillow 12.3.0; seeded, the same bytes every run):
drawn from code - signed distance fields, value noise, Worley cells and line segments - with **no photograph, scan,
download or third-party image** behind it. Original work of the project; the project's licence. Nothing here is
edited by hand: change the builder and run it again.

    python3 tools/textures/build_w1_textures.py

| File | What it is | Used by |
| --- | --- | --- |
| `print_bare.png`, `print_shod.png` | a giant's left footprint, bare (toes) or shod (a sole's tread): R depth, G the rim of pushed-up ground, B the crumbled wall, A cover | `assets/shaders/giant_footprint.gdshader` |
| `ground_grain.png` | the grain of the ground in a print: R soil and mud clods, G crushed grass, B sand ripples and grains, A packed snow | `giant_footprint.gdshader` |
| `foam.png` | a lace of foam bubbles (tiles) | `assets/shaders/wade_ripple.gdshader` |
| `spray.png` | a cluster of water drops | the wading spray (`scripts/presentation/giant_trail.gd`) |
| `leaf.png`, `needles.png`, `splinter.png`, `dust.png` | a broad leaf, a sprig of pine needles, a splinter of torn wood, a puff of dust | a falling tree's bursts (`scripts/presentation/falling_trees.gd`) |
| `dust_cloud.png`, `clod.png` | a billowing puff of dust lit from above, clods of torn earth with root threads (the follow-up) | the cloud over a fallen tree, a shouldered tree's roots (`falling_trees.gd`) |
| `drop.png` | one flying water drop with its highlight (the follow-up) | a shallow footfall's splash crown (`scripts/presentation/giant_trail.gd`) |

Sizes and hashes as built:

| File | Bytes | sha256 (first 16) |
| --- | --- | --- |
| `clod.png` | 3628 | `065ee2d00f8d5d58` |
| `drop.png` | 983 | `15e74e06ff29c127` |
| `dust.png` | 3409 | `94bd77cf315658ac` |
| `dust_cloud.png` | 14039 | `263f2d18e8e0e302` |
| `foam.png` | 38090 | `b7ce4de08dcb3cc1` |
| `ground_grain.png` | 175892 | `0d985402bf68f26c` |
| `leaf.png` | 6044 | `c6b7566f9ebdbb17` |
| `needles.png` | 10204 | `6c834cf989a37fdb` |
| `print_bare.png` | 98973 | `b9d9fe8bec521403` |
| `print_shod.png` | 80944 | `79e14dd14a86a86a` |
| `splinter.png` | 8352 | `736bc508df33e6d4` |
| `spray.png` | 1853 | `5351c9b573e704c1` |
