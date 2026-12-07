# C5's crafting pictures: provenance

Every picture in this folder (besides this note and the `.import` settings) is **rendered** by `tools/c5_icons.py`
with its shapes in `tools/c5_icon_shapes.py` (Blender 5.3 as the `bpy` module, Cycles, numpy, Pillow): each material,
piece of armour, charm and forged weapon the forge can make or asks for is modelled from code (boxes, cylinders,
lathed profiles, tubes and displaced rocks), lit by three area lights and laid on a dark warm ground with a contact
shadow. Original work of the project; the project's licence. No outside mesh, picture or design is behind any of
them.

The only outside data are the project's own CC0 Poly Haven scans in `assets/scans/` (metal, stone, leather, bark,
ice, woven cloth and fur: see `assets/scans/PROVENANCE.md` and `CREDITS.md`), used as the surface detail of the
materials. Nothing was downloaded for these pictures.

The sixteen pieces of the giant's four generated gear sets (`wayfarer_*`, `tanner_*`, `bonewright_*`, `plate_*`) are
the exception: their pictures are renders of the wardrobe's own pieces (`assets/wardrobe/<garment>.glb` and their
`_limbs` sleeves, in his rest pose, without him), which are machine-generated (Hunyuan3D-2, from the user's own
reference sheets: see `assets/wardrobe/PROVENANCE.md`). `homespun.png` is modelled from code like the rest.

    nice -n 10 $HOME/.cache/giantborn/giant-venv/bin/python tools/c5_icons.py [--only=item.hide,armour.charm_frost]

The renderer refuses a picture whose thing is too small (under 8% of the frame) or touches the edge. A picture is
named after its record id's tail: `item.hide` is `hide.png`, `armour.charm_frost` is `charm_frost.png`,
`weapon.quarry_maul` is `quarry_maul.png` (`ui/craft_pictures.gd`). They are 192 px; the game imports them as lossy
WebP (quality 0.85) to keep the Web pack small, and shows them at 40 to 160 px.

Cycles' sampling noise makes a re-render differ by a few bytes; the shapes and the look are fixed by the code.
Sizes and hashes as built:

| File | Bytes | sha256 (first 16) |
| --- | --- | --- |
| `amber_sap.png` | 39809 | `4d423736584e7f7b` |
| `barrow_arm_ring.png` | 40582 | `c42ea13618cd9c85` |
| `bastion_bracers.png` | 44557 | `976f402a8bb9305b` |
| `bastion_cuirass.png` | 45858 | `db514062433a6c92` |
| `bastion_girdle.png` | 45392 | `ca83dbd59573a0b7` |
| `bastion_greaves.png` | 42457 | `42fb25ae97b13ba0` |
| `bastion_helm.png` | 45598 | `3fe11d4585125d54` |
| `bastion_keystone.png` | 45135 | `1934c7d9873f85fc` |
| `bastion_pauldrons.png` | 42700 | `d44a5d98b8d33bc9` |
| `bell_hammer.png` | 42458 | `8556264734aa3398` |
| `bonewright_bracers.png` | 50618 | `4063d78f231d7775` |
| `bonewright_cuirass.png` | 56653 | `6f2f5c69b2cbc329` |
| `bonewright_greaves.png` | 52972 | `55b3c2dea29e8dfd` |
| `bonewright_trousers.png` | 43526 | `9660a74e71956712` |
| `brannock_banner.png` | 41310 | `d65b0c6b102de984` |
| `cairn_capstone.png` | 39371 | `dd3843cffd58aea7` |
| `chain_links.png` | 43162 | `149f1fea4242ef2c` |
| `charm_chain.png` | 43972 | `01a78a04b5f4862a` |
| `charm_fire.png` | 42224 | `5c4e838c1dd5814f` |
| `charm_frost.png` | 44495 | `c9bd1f2a58b1e465` |
| `charm_greenwood.png` | 50800 | `0ed4696e3f68d752` |
| `charm_iron_will.png` | 43906 | `5db911a376bd770d` |
| `charm_last_chain.png` | 42817 | `4283f8b8e34bc451` |
| `charm_lightning.png` | 42513 | `eda78f122217f01b` |
| `charm_shield.png` | 44537 | `37be25828bae8a01` |
| `charm_steady.png` | 44016 | `c8fde37a24e3aaf2` |
| `charm_thick_hide.png` | 40969 | `1b5600c05d2ca053` |
| `cinder_coat.png` | 46284 | `dcc2c703d2970cb7` |
| `cinder_greaves.png` | 40420 | `24b4c149495e9a17` |
| `cinder_heart.png` | 47470 | `0de3f0ac347d5d94` |
| `cinder_heartcoal.png` | 42064 | `3f2ffb2f00a3e703` |
| `cinder_helm.png` | 46499 | `ad68c23335ca3af5` |
| `cinder_horn.png` | 39921 | `c71a91d12064f663` |
| `cinder_maul.png` | 41664 | `30e64d02cfb53b03` |
| `cinder_pauldrons.png` | 47301 | `1ff73d3e0ec2450e` |
| `cinder_slag.png` | 41646 | `8cf285d3174145c6` |
| `cinder_vambraces.png` | 46279 | `897f8722b4d3b82b` |
| `crown_first_king.png` | 43598 | `18d6b49e4ae4de0f` |
| `drowned_bronze.png` | 45722 | `4166432f739cd7c7` |
| `drowned_copper.png` | 47420 | `34f99c5a4177ea23` |
| `fetter_greaves.png` | 38794 | `3cbc71e31958d2ff` |
| `fetter_harness.png` | 41164 | `ff4b006c68129697` |
| `fetter_helm.png` | 44104 | `c492ea87b1909566` |
| `fetter_iron.png` | 40498 | `848955b0cecd20c9` |
| `fetter_spaulders.png` | 41984 | `d2ea4d788483ff4f` |
| `fetter_vambraces.png` | 45952 | `9a96e398ae91be83` |
| `first_king_epitaph.png` | 44058 | `1a88afea4d5a5d4c` |
| `frostbound_bracers.png` | 43112 | `1a0eb56a292d9e68` |
| `frostbound_crown.png` | 46452 | `091b1968a447ef8b` |
| `frostbound_cuirass.png` | 42052 | `52fdca7b5af3951c` |
| `frostbound_girdle.png` | 45029 | `554d1b4cf0c9bd2e` |
| `frostbound_greaves.png` | 39876 | `e16c9dd04216d18c` |
| `frostbound_heart.png` | 40456 | `53a4282cd45101d0` |
| `frostbound_pauldrons.png` | 43401 | `52688da0455895b3` |
| `gate_bar.png` | 39966 | `59a0f57d9a0fd233` |
| `gate_iron.png` | 39766 | `9d69aaac92f6b406` |
| `harrok_oath.png` | 46197 | `8e040aa953469db3` |
| `harrok_oath_ring.png` | 46197 | `8e040aa953469db3` |
| `heir_axe.png` | 40681 | `3ab70b747b6be12f` |
| `heir_torc.png` | 41671 | `a9ae680dd88f1583` |
| `hide.png` | 43531 | `e0dc8a3112260496` |
| `hide_bracers.png` | 41378 | `bcfab459be4e9b45` |
| `hide_hooded_mantle.png` | 38980 | `2cdfcf737e2b0c0e` |
| `hide_kilt.png` | 41478 | `b4af912771997c47` |
| `hoarfrost_shard.png` | 42599 | `4b5400f4daf5441e` |
| `hollow_crown.png` | 39421 | `56770fddd5799235` |
| `hollow_cuirass.png` | 43336 | `0aca09fdebb13a10` |
| `hollow_gilt.png` | 41625 | `aa97f97e7355599a` |
| `hollow_greaves.png` | 39835 | `e33008d762456f0b` |
| `hollow_helm.png` | 45714 | `e1d6ab00c16311b6` |
| `hollow_pauldrons.png` | 45348 | `e656bbe688395091` |
| `hollow_signet.png` | 48360 | `e39734387baf061c` |
| `hollow_vambraces.png` | 44390 | `51f889ef70e39806` |
| `homespun.png` | 42210 | `fc06f5ad30ce01b1` |
| `iron_greaves.png` | 40910 | `5e32f3adfa707d7b` |
| `iron_hauberk.png` | 45119 | `0343227f9fa86456` |
| `iron_ingot.png` | 42876 | `a5180fffbd9adac3` |
| `iron_nasal_helm.png` | 44638 | `fe32a50fbd5bdc50` |
| `iron_war_belt.png` | 38406 | `72068153bd9fe80e` |
| `kings_annals.png` | 41319 | `d9733881b7c40af2` |
| `kings_bell_bronze.png` | 43946 | `f47110028e994b6c` |
| `kingsfall_bracers.png` | 41336 | `fe8bf9298dd49e9d` |
| `kingsfall_cuirass.png` | 39716 | `9268cb3d1ab6fa60` |
| `kingsfall_helm.png` | 46481 | `0d78adf349bdc351` |
| `kingsfall_tassets.png` | 39985 | `aa91be337d198845` |
| `oath_knot.png` | 42701 | `3960408066d88000` |
| `oathblade.png` | 41816 | `fed1b4bd0f2f6128` |
| `ogre_crown_iron.png` | 42895 | `34cc617aed1f3751` |
| `ogre_hide.png` | 43363 | `f22dc7ab90dfbaad` |
| `ogre_tusk.png` | 39775 | `cfb7237da4edb48e` |
| `plate_bracers.png` | 47344 | `22450b27145ff99f` |
| `plate_cuirass.png` | 54120 | `ab0711ea8f88313f` |
| `plate_greaves.png` | 49368 | `4c1a36be7709e76d` |
| `plate_trousers.png` | 42981 | `c0e272eaa49d1fb5` |
| `quarry_bracers.png` | 43823 | `1fd360ff5b0b53d4` |
| `quarry_greaves.png` | 42204 | `5277c5c4b438e989` |
| `quarry_heart_stone.png` | 44148 | `00f063f609607f34` |
| `quarry_iron.png` | 45387 | `28b00102b2583aab` |
| `quarry_maul.png` | 42747 | `397ef04d463ccb6f` |
| `quarry_pauldrons.png` | 42331 | `999dbd922eb1c991` |
| `rime_maul.png` | 41808 | `75f5fa482281c0b7` |
| `rimestone.png` | 45979 | `72f093b6d22c9560` |
| `stoneback_heart_stone.png` | 45515 | `133b631a637653b2` |
| `stoneback_slab.png` | 43294 | `ea80e74608765878` |
| `storm_bracers.png` | 46215 | `e13ff3737e8f99a7` |
| `storm_crown.png` | 48596 | `79638a2076e27508` |
| `storm_cuirass.png` | 46122 | `d1ac385b8cc6db6a` |
| `storm_girdle.png` | 44220 | `fd65283e367c6724` |
| `storm_greaves.png` | 42687 | `2495b0e66994b3d8` |
| `storm_lodestone.png` | 45253 | `13a7c39547bff459` |
| `storm_pauldrons.png` | 46707 | `f7db9922a0c40c81` |
| `storm_tine.png` | 40534 | `9c1fe1f160b240f6` |
| `stormcaller_lodestone.png` | 46110 | `5aa182014299f38b` |
| `supply_cache.png` | 38022 | `739eee270571f983` |
| `tanner_boots.png` | 48857 | `fa99a95bf1ef715c` |
| `tanner_bracers.png` | 44882 | `c412cf2e9815a164` |
| `tanner_jerkin.png` | 52150 | `ebf17dab2e4b78e6` |
| `tanner_trousers.png` | 43485 | `905f9144baefd749` |
| `titan_iron.png` | 42071 | `c3f80bb1bde0f157` |
| `troll_tallow.png` | 40088 | `3b08f4e3a07c8378` |
| `trophy_bone.png` | 42280 | `ec37266738dded0a` |
| `warden_ashlar.png` | 41696 | `9b5fecb756d01c4e` |
| `warden_bark.png` | 50716 | `59ea3087b80efff0` |
| `warden_bracers.png` | 50812 | `c850f0144a4e68d8` |
| `warden_greaves.png` | 43412 | `3f0a01aa630b6f9e` |
| `warden_heart.png` | 41625 | `e8b540a084d2c740` |
| `warden_heartwood.png` | 53401 | `416d71ac1747d296` |
| `warden_keystone.png` | 45587 | `cee70229a293d6ec` |
| `warden_mantle.png` | 52530 | `ad516d0a27d0a9e0` |
| `wayfarer_hood.png` | 45595 | `9a0caf9fed744f46` |
| `wayfarer_trousers.png` | 45757 | `d0dab17d6d76aa03` |
| `wayfarer_tunic.png` | 52983 | `8b5279573cfc37b5` |
| `wayfarer_wraps.png` | 49515 | `0acab007f71a7b61` |
| `wood_scrap.png` | 42084 | `7732529c9e8f2388` |
