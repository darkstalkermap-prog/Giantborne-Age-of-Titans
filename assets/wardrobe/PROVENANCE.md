# assets/wardrobe: the giant's generated gear (gear pilot, 2026-12-06)

Four sets of gear for the player giant, each cut into pieces that can be worn alone or mixed:

| Set | Pieces (garment keys in `data/appearance/set_garment.json`) |
| --- | --- |
| Cloth | `cloth_hood`, `cloth_tunic`, `cloth_trousers`, `cloth_wraps` |
| Leather | `leather_jerkin`, `leather_shirt`, `leather_trousers`, `leather_boots`, `leather_bracers` |
| Bone | `bone_cuirass`, `bone_tunic`, `bone_trousers`, `bone_boots`, `bone_greaves`, `bone_bracers` |
| Forged armour | `forged_cuirass`, `forged_trousers`, `forged_boots`, `forged_greaves`, `forged_bracers` |

And Orrik the Fetterer's own gear (E1; flagged `npc`, worn only by `appearance_preset.npc_orrik`, added 2026-12-07):
`orrik_helm`, `orrik_spaulders`, `orrik_harness`, `orrik_vambraces` (the chain coil on his left forearm and the cuff on his
right wrist), `orrik_kilt` (belt, chain and kilt), `orrik_greaves`, `orrik_boots`. His breakable plates take them off as
before (`heir.plate_slots`: helm, both spaulders, the coil, the greaves).

## Where the files come from

**Machine-generated, NOT CC0, not regenerable bit-exact.** Each set was generated whole on the owner's machine by
**Tencent Hunyuan3D-2** (multi-view shape, then texture) from the owner's own four-view concept sheet of the set, painted
again from the sheet's four panels, cut into pieces and fitted to the giant's skin and bones (`assets/giant/giant.glb`) by
the owner's asset pipeline, which is outside this repository and keeps the sources, the seeds and the commands.
Licence of the generator's output: Tencent Hunyuan 3D 2.0 Community License (commercial use allowed; not in the EU, the UK
or South Korea; machine-generated content must be identified as such). See `CREDITS.md`.

`cloth_hood` (made again 2026-12-07): generated alone from the cloth set's hood sheet, whose four panels were first cut
down to the cloth (the man wearing it painted out as backdrop: his skin and chest had been baked into the first hood's
mantle as tears), and laid on the giant with a push off his skin evened in space so the mantle's two layers do not cross. The lining
under the cloth (faces whose own normal runs straight onto his skin with cloth just behind them) was then left out:
never seen, the piece is drawn two-sided.

Orrik's pieces: generated the same way from the owner's four-view sheet of Orrik (`orrik_the_fetterer_sheet.png`), the helm
from a separate bust generated from close crops of the sheet's head. EXCEPT `orrik_harness`: the sheet's straps are only
paint on the generated hull, so the harness was BUILT, not generated: leather straps laid over the giant's skin as ribbons
along a path read off the sheet, an iron ring, a back buckle, a chain and a torc, with a procedural leather / iron
picture (the owner's pipeline, `strap_harness.py`). No generator touched it.

## What a file holds

- `<piece>.glb`: one mesh skinned to the giant's 71 bones by name, its material naming `<piece>_albedo.png` (the piece's
  own painted picture: 1024 px for a top or the hood, 512 px for the rest). No normal map, no dye.
- `<piece>_limbs.glb` (six tops): the faces over the arms, a file of their own so the game can draw them with the limbs
  (first person draws the limbs and not the torso).
- On every vertex, taken from the giant's skin under it: colour r = the body region (`kit/split.py`'s numbers, as the
  kit's garments), colour g and b = the skin's build weights (brawn, girth; 0.5 + 0.5 w), and in the TANGENT array the
  skin's rest-pose normal: the line the build sliders move the vertex along. It is not a tangent (a piece has no normal
  map). `GiantLook.built_piece` reads it.

Import settings (in the `.import` files): pictures VRAM-compressed with mipmaps; meshes without shadow meshes or
animations. Imported size of the whole folder: 15.5 MB (meshes 6.5, pictures 9.0); the four sets alone 11.1 MB, Orrik's
seven pieces 4.3 MB.

## In the game

A garment option with a `part` (and `part_limbs`) is a piece: `Appearance.to_look` hands its path on, and
`GiantLook.wear_parts` draws it on the giant's skeleton with `giant_piece.gdshader`. Every piece is flagged `armour` (or `npc`:
Orrik's), so the creator does not offer it. Tests: `tests/integration/test_wardrobe_parts.gd`.

Known limits: no dye; no layering against the kit's own garments (a piece worn with a kit garment of the same body part
can cut through it); the body under a piece is not hidden. The four sets reach the player as forge armour (`data/armour/set_wayfarer.json`,
`set_tanner.json`, `set_bonewright.json`, `set_plate.json` and their pieces and recipes; `docs/systems/B1.md`); the
creator still does not offer them.
