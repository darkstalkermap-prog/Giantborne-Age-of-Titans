# The scanned material library's provenance

The seven maps in this folder (`*.png`, with their `.import` settings) are **derived** from CC0 photo scans
published by Poly Haven (polyhaven.com). They are the only outside images in the game. They give the giant's
armour plates, his garments' cloth, leather and fur, and the two titans of bark and ice (Rootwarden, Frostbound)
a measured surface - hammered and corroded iron, grained leather, split stone, bark and moss, veined ice, woven
hessian, curled fleece - in place of the project's drawn detail maps, which stay for everything else.

- **Licence:** CC0 1.0 Universal; Poly Haven publishes every asset under it (polyhaven.com/license). No
  attribution is required; the project credits the source anyway (`CREDITS.md`).
- **Downloaded:** the 1k JPEG maps (colour, OpenGL normal, roughness, displacement) of each asset, from
  `dl.polyhaven.org` through the file list of `api.polyhaven.com`; their URLs and sha256 are in
  `tools/scans/SOURCES.json`. The downloads are not in the repository: the build reads them as data (nothing in
  them is run) and the game ships only the packed maps here.
- **Built by:** `tools/scans/build_scans.py` (numpy and Pillow), which tiles, resamples and packs each scan into one
  RGBA map: R and G the scan's tangent normal (OpenGL), B the family's second channel (roughness, the displacement
  stretched to 0..1, or a moss mask from the colour's green over its brown), A the colour's luminance over its mean
  times 0.75 (the detail the shaders tint with each set's, dye's or titan's own colour). `--fetch=DIR` downloads
  and builds, `--from=DIR` builds, `--audit=DIR` rebuilds in memory and compares with the maps here and the hashes in
  `SOURCES.json`. Nothing here is edited by hand.

| Map | Source (Poly Haven) | Size | B channel | Used for |
| --- | --- | --- | --- | --- |
| `bark.png` | https://polyhaven.com/a/bark_brown_02 (`bark_brown_02`) | 1024 px | moss | bark plates (Warden set), the Rootwarden Titan's bark and moss, and the beanstalk's vine (J1, `beanstalk.gdshader`) |
| `fur.png` | https://polyhaven.com/a/curly_teddy_natural (`curly_teddy_natural`) | 512 px | disp | fur garments (furs, mantles, cloaks) |
| `ice.png` | https://polyhaven.com/a/marble_rock_01 (`marble_rock_01`) | 512 px | disp | ice plates (Frostbound set) and the Frostbound Titan's ice: its veins read as cracks in the ice |
| `leather.png` | https://polyhaven.com/a/brown_leather (`brown_leather`) | 512 px | rough | boiled leather plates, the leather garments, belts and boots |
| `metal.png` | https://polyhaven.com/a/rusty_metal_04 (`rusty_metal_04`) | 1024 px | rough | forged plate (iron, steel, blackened, bronze, gilt, verdigris): hammered wear, corrosion in the hollows |
| `stone.png` | https://polyhaven.com/a/rock_surface (`rock_surface`) | 512 px | rough | cut-stone plates (Quarry, Bastion), and the cloud castle's weathered ashlar, drums and flags and the millpond's stones (J1, `castle_stone.gdshader`) |
| `weave.png` | https://polyhaven.com/a/hessian_230 (`hessian_230`) | 512 px | disp | woven cloth: the tunic, trousers, wraps, cloaks |

**Licence of the derived maps:** the project's own; the owner chooses it (the CC0 inputs fit any).
