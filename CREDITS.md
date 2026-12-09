# Credits

Giantborn: Age of Titans is made by its owner and the project's own generators. This file lists every
outside source of data in the game and the tools its assets are built with.

## Data from outside the project

### MakeHuman / MPFB2 body data (CC0 1.0)

- **Used for:** the realistic giant's body, skeleton and skin weights (`assets/giant/`), through the
  vendored subset in `tools/giant/mpfb2/`: the hm08 base mesh, 126 morph targets, the regional
  modifier table, the "game_engine" rig and its weights, and six region mask images. From 0.13 also
  the realistic people's bodies, skeletons and weights (`assets/people/`, P59): the same data and 88
  more morph targets of the same release (`tools/giant/mpfb2/PEOPLE.sha256`: the women's macro targets
  for the owner's answer to plan M11 question 6, more ages, builds and the faces' detail targets).
- **Authors:** the MakeHuman project (makehumancommunity.org) and MPFB2, the MakeHuman plugin for
  Blender. The base mesh's header names the copyright holders at its release to CC0 in September 2020:
  Data Collection AB, Joel Palmius, Jonas Hauquier.
- **Licence:** CC0 1.0 Universal (`tools/giant/mpfb2/LICENSE.md`); the weights file carries
  `"license": "CC0"`.
- **Obtained from:** the data folder of the Python wheel `anny-0.6.2-py3-none-any.whl` (the PyPI package
  `anny` 0.6.2), copied as data only; `tools/giant/mpfb2/SOURCE.md` and `tools/giant/fetch_mpfb2.py` (the
  audit) record how. None of the wheel's code (Apache-2.0) is part of the game or its tools.
- **Details:** `assets/giant/PROVENANCE.md`, `assets/people/PROVENANCE.md`, `assets/creatures/PROVENANCE.md`.

### Poly Haven scanned materials (CC0 1.0)

- **Used for:** the scanned material library (`assets/scans/`, look step 2): the giant's armour plates (iron
  and steel, leather, stone, bark, ice), his woven, leather and fur garments, and the Rootwarden's and the
  Frostbound's bark, moss and ice.
- **Sources:** seven textures from polyhaven.com - `rusty_metal_04`, `brown_leather`, `rock_surface`,
  `bark_brown_02`, `marble_rock_01`, `hessian_230`, `curly_teddy_natural` - their 1k JPEG maps, packed by
  `tools/scans/build_scans.py`; URLs, hashes and uses in `tools/scans/SOURCES.json`.
- **Licence:** CC0 1.0 Universal (polyhaven.com/license).
- **Details:** `assets/scans/PROVENANCE.md`.

### Poly Haven nature scans (CC0 1.0)

- **Used for:** the world's nature (WORLD1, `assets/world/nature/`): the ground's grass, forest floor, dirt, gravel,
  rock and paving, the cliffs' rock, the stones, the trees' bark, the fir, pine, leaf, fern, grass and flower cards,
  and the day and dusk skies.
- **Sources:** seventeen assets from polyhaven.com - `forrest_ground_01`, `forest_leaves_04`, `forest_ground_04`,
  `rocky_trail`, `rock_face_03`, `rock_tile_floor`, `pine_bark`, `mossy_rock`, `fir_tree_01`, `pine_tree_01`,
  `island_tree_02`, `fern_02`, `grass_medium_01`, `grass_bermuda_01`, `dandelion_01`,
  `kloofendal_48d_partly_cloudy_puresky`, `kloppenheim_06_puresky` - built by `tools/world/build_nature.py`; URLs
  and hashes in `tools/world/NATURE_SOURCES.json`.
- **Licence:** CC0 1.0 Universal (polyhaven.com/license).
- **Details:** `assets/world/PROVENANCE.md`.

### Machine-generated: the Cinder Titan's body (look pilot, NOT CC0)

- `assets/creatures/cinder.glb`, `cinder_albedo.png` and `cinder_head_albedo.png` (the head's paint) were generated on the
  owner's machine with **Tencent Hunyuan3D-2** (shape and texture; Tencent Hunyuan 3D 2.0 Community License: commercial use
  allowed, not in the EU, the UK or South Korea; machine-generated content must be identified as such) from the owner's own
  concept sheet (third pass, 2026-12-04, and every pass since). The first pass's reference picture was made with
  **Stable Diffusion XL base 1.0** (CreativeML OpenRAIL++-M) posed with the **xinsir OpenPose ControlNet** (Apache-2.0).
  Not regenerable bit-exact. Sources and the method: `tools/titans/README.md`.

### Machine-generated: the Stormcaller's body (the titans' look, NOT CC0)

- `assets/creatures/stormcaller_own.glb`, `stormcaller_own_albedo.png` and `stormcaller_own_head_albedo.png` were generated on
  the owner's machine with **Tencent Hunyuan3D-2** (the licence and conditions above) from the owner's own four-view concept
  sheet of the Stormcaller, painted from that sheet's views and fitted to his existing skeleton. Not regenerable bit-exact.
  Details: `assets/creatures/PROVENANCE.md`, `tools/titans/README.md`.

### Machine-generated: the Hollow Titan's harness (the titans' look, NOT CC0)

- `assets/creatures/hollow_own.glb`, `hollow_own_albedo.png` and `hollow_own_head_albedo.png` (the helm's paint) were
  generated on the owner's machine with **Tencent Hunyuan3D-2** (the licence and conditions above) from the owner's own
  four-view concept sheet of the Hollow Titan, painted from that sheet's views, cut into the rigid pieces of his harness
  and fitted to his existing skeleton. Not regenerable bit-exact.
  Details: `assets/creatures/PROVENANCE.md`, `tools/titans/README.md`.

### Machine-generated: the Bastion Titan's body (the titans' look, NOT CC0)

- `assets/creatures/bastion_own.glb`, `bastion_own_albedo.png` and `bastion_own_head_albedo.png` were generated on the
  owner's machine with **Tencent Hunyuan3D-2** (the licence and conditions above) from the owner's own four-view concept
  sheet of the Bastion Titan, painted from that sheet's views and fitted to his existing skeleton; his wall-shield and
  the gate's bar are the project's own. Not regenerable bit-exact.
  Details: `assets/creatures/PROVENANCE.md`, `tools/titans/README.md`.

### Machine-generated: the Frostbound Titan's body (the titans' look, NOT CC0)

- `assets/creatures/frostbound_own.glb`, `frostbound_own_albedo.png` and `frostbound_own_head_albedo.png` were generated
  on the owner's machine with **Tencent Hunyuan3D-2** (the licence and conditions above) from the owner's own four-view
  concept sheet of the Frostbound Titan, painted from that sheet's views and fitted to his existing skeleton; all his
  ice, the ice fist too, is that body's own. Not regenerable bit-exact.
  Details: `assets/creatures/PROVENANCE.md`, `tools/titans/README.md`.

### Machine-generated: the Rootwarden's body (the titans' look, NOT CC0)

- `assets/creatures/rootwarden_own.glb`, `rootwarden_own_albedo.png` and `rootwarden_own_head_albedo.png` were generated
  on the owner's machine with **Tencent Hunyuan3D-2** (the licence and conditions above) from the owner's own four-view
  concept sheet of the Rootwarden, painted from that sheet's views and fitted to his existing skeleton; his root-arm,
  antlers and bark are that body's own. Not regenerable bit-exact.
  Details: `assets/creatures/PROVENANCE.md`, `tools/titans/README.md`.

### Machine-generated: the Ogre King's body (the titans' look, NOT CC0)

- `assets/creatures/ogre_king_own.glb`, `ogre_king_own_albedo.png` and `ogre_king_own_head_albedo.png` were generated
  on the owner's machine with **Tencent Hunyuan3D-2** (the licence and conditions above) from the owner's own four-view
  concept sheet of the Ogre King (its front and back panels with the arms turned out from his flanks), painted from
  that sheet's views and fitted to his existing skeleton; his crown, wheels,
  keg and bell are that body's own. The ram he holds is the project's modelled one. Not regenerable bit-exact.
  Details: `assets/creatures/PROVENANCE.md`, `tools/titans/README.md`.

### Machine-generated: Stoneback's body (the titans' look, NOT CC0)

- `assets/creatures/stoneback_own.glb`, `stoneback_own_albedo.png` and `stoneback_own_head_albedo.png` were generated
  on the owner's machine with **Tencent Hunyuan3D-2** (the licence and conditions above) from the owner's own four-view
  concept sheet of Stoneback, painted from that sheet's views and fitted to his existing skeleton; his stone plates and
  shackles are that body's own. The club and the boulder are the project's modelled ones. Not regenerable bit-exact.
  Details: `assets/creatures/PROVENANCE.md`, `tools/titans/README.md`.

### Machine-generated: the Worldbreaker's body (the titans' look, NOT CC0)

- `assets/creatures/worldbreaker_own.glb`, `worldbreaker_own_albedo.png` and `worldbreaker_own_head_albedo.png` were
  generated on the owner's machine with **Tencent Hunyuan3D-2** (the licence and conditions above) from the owner's own
  four-view concept sheet of the Worldbreaker: the body from the whole figure, the head (a separate bust, with his crest
  and horns, the crown plate) from close crops of the same sheet, both painted from that sheet's views and fitted to his
  existing skeleton; his shoulder crags, breaststone and fetters are the body's own. His hands, his heart and the rift it
  sits in are the project's modelled ones. Not regenerable bit-exact. Details: `assets/creatures/PROVENANCE.md`, `tools/titans/README.md`.

### Machine-generated: the giant's four gear sets (gear pilot, NOT CC0)

- `assets/wardrobe/*.glb` and their `*_albedo.png` (cloth, leather, bone and forged armour: 20 pieces, six of them with a
  `_limbs` file for their sleeves) were generated on the owner's machine with **Tencent Hunyuan3D-2** (the licence and
  conditions above) from the owner's own four-view concept sheets, painted from those sheets, cut into pieces and fitted to
  the giant's bones. Not regenerable bit-exact. Details: `assets/wardrobe/PROVENANCE.md`.
- `assets/wardrobe/orrik_*` (Orrik the Fetterer's own gear, worn only by his look): helm, spaulders, vambraces, kilt,
  greaves and boots generated the same way from the owner's sheet of Orrik (the helm from a bust of his head). His
  `orrik_harness` is NOT generated: built by the owner's pipeline over the giant's skin (straps, ring, chain, buckle,
  torc; procedural picture).

## Made by the project

- **The giant's textures, designs, hair cards, garments, accessories and eyes**: generated by `tools/giant/`
  (`assets/giant/PROVENANCE.md`); the look pass's styles, braids, garments and designs are drawn by the same
  code from the same CC0 body, with no new source.
- **The people's meshes, atlases, crowd poses, clips and gear** (P59): generated by `tools/giant/build_people.py`
  from the same CC0 body data and the giant's garment and clip code (`assets/people/PROVENANCE.md`); the gear's
  shapes and every texture are the project's own code.
- **The creatures** (P61, P63 and the look passes P65a-P65d): the horse and the wolf (with its fur) are wholly
  the project's own geometry, built by `tools/giant/`; the ogre and the troll (the whelp and the bosses' gear
  with them) are shaped from the same CC0 body data, with no file added to the audited subset
  (`assets/creatures/PROVENANCE.md`); so are the titans' bodies, the Worldbreaker's modelled body (F3) among them -
  the heaviest MakeHuman man retargeted onto the Stormcaller's skeleton and sculpted into stone by the project's code,
  his atlas baked by it (no outside mesh, scan or texture).
- **The rival giants and Harrok**: the giant's own model and garments in looks of their own (P61, P62).
- **The forge's pictures** (C5): every material, charm, piece of armour and forged weapon in `assets/ui/craft/` is
  modelled and rendered by `tools/c5_icons.py` (Blender's `bpy`, Cycles) from the project's own shapes, with the CC0
  scans above as surface detail (`assets/ui/craft/PROVENANCE.md`).
- **Every sound and piece of music**: synthesized by `tools/audio/` (`assets/audio/PROVENANCE.md`).
- **The world, the actors' low-poly rigs (the fallback under `--no-skin`), the weapons and the props**: generated by the scene builders
  in `tools/builders/` and the world tools in `tools/world/`.

## The engine

- **Godot Engine** 4.6.3 (MIT licence, godotengine.org) - the engine the game runs on; every export
  carries it.

## Tools (used to build the assets, not shipped with the game)

- **Blender** 5.3 as the `bpy` Python module (GPL-3.0-or-later) - builds and bakes the giant and builds the
  people; nothing of
  Blender is redistributed.
- **numpy**, **scipy** (BSD-3-Clause), **Pillow** (MIT-CMU), **OpenEXR** (BSD-3-Clause) - the giant and
  audio pipelines.
- **FFmpeg** with **libvorbis** - encodes the music and ambience (`tools/audio/`).
