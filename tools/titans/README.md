# Titans' look pilot (branch `pilot/cinder-generated-body`, 2026-12-04)

A trial of giving a titan a machine-generated body instead of a body from the project's own generator. One titan: the
Cinder Titan, who until now wore the Stormcaller's body under a burning shader.

## What is here
- `cinder/reference.png` - the reference picture (SDXL base 1.0 + OpenPose ControlNet, seed 5002), posed from
  `cinder/stormcaller_rest_pose.json` (the Stormcaller's rest joints as 18 OpenPose points) so the body comes out in the rig's pose.
- `fit_body.py` - scales the generated body to the old one, weights it with bone heat against a copy of the rig moved onto the
  body, carries every bone's vertices into the rig's true rest pose and binds it to the untouched skeleton.
  `blender -b -P tools/titans/fit_body.py -- --body <generated.glb> --rig assets/creatures/stormcaller.glb --rig-body stormcaller --name cinder --out-dir <dir>`
- `compare_cinder.tscn` - old and new side by side in the game's renderer:
  `godot --path . --resolution 1600x900 res://tools/titans/compare_cinder.tscn -- --out=<folder>`

## In the game
`CinderModel._wear_body()` swaps in `assets/creatures/cinder.glb` with `assets/shaders/cinder_body.gdshader`; if a file is
missing he keeps the Stormcaller's body. Skeleton, 17 clips, slag and gear are unchanged. 24,000 triangles, 1024 px albedo.

## What this breaks on purpose
- The body is NOT CC0 and NOT regenerable bit-exact (Hunyuan3D-2 output; licence in CREDITS.md). The generated source mesh
  is kept outside the repository by the owner's asset pipeline.
- Caps raised with the owner's approval: pack budget 66 -> 90 MB, people/creatures share 23.0 -> 44.0 MiB (m19 on).

## Second pass (owner's notes: bent wrist, flat fire, lost kilt, buried pauldrons)
- `fit_body.py` closes the weapon hand round the haft's line (the rig's `rod` mesh; no finger bones, so the fingers are bent in the mesh) and turns the free hand to point as the old one did.
- It cuts the kilt out of the old body (everything not palette band 1) as mesh `kilt` and moves it and the slabs out onto the broader body; `cinder.glb` carries them and `CinderModel._wear_body` puts them on.
- `cinder_body.gdshader` draws the painted fire as a net of cracks, not flat patches.

## Not done
No normal map, no far (LOD) mesh of its own, no web-build size or frame-time measurement. The grip is fitted for the rest pose and checked in idle and walk only.

## Third pass: the owner's concept sheet (2026-12-04)
The owner supplied a four-view sheet of the Cinder Titan (kept in the asset pipeline, `assets/inbox/cinder_titan_sheet.png`; not copied into this repository). The body now in the game is
generated from its front view, not from the SDXL reference above (which is kept as the first pass's record).
- Body: Hunyuan3D-2 from its front panel (`cinder_titan_sheet_front.png`), seed 7001, 24,000 triangles, 2048 px paint.
- Head: Hunyuan3D-2 from `cinder_titan_sheet_head.png` (a close crop of the sheet's face: a whole-body generation
  leaves the face blank), seed 7002, 10,000 triangles. Fitted with `--head`.
- Hands: the rig's own (`--hands rig`, the default), so the fist closes on the haft with a straight wrist.
- Paint brought to the sheet's colours with `--paint-like`; the game shader's `paint_gain` sets its brightness.
- Command:
  `blender -b -P tools/titans/fit_body.py -- --body <body.glb> --head <head.glb> --kilt none --paint-like <sheet front panel.png> --rig assets/creatures/stormcaller.glb --rig-body stormcaller --name cinder --out-dir <dir> --check-dir <dir> --texture 2048`

What the fit does that the first pass did not (each was needed for this body; expect the same on the other titans):
- Bone heat fails on a generated mesh (it is not one closed skin): it is run on a voxel-remeshed copy and the weights
  are carried over by nearest point.
- A generated mesh is split into small patches along every paint seam. Anything that walks the mesh by its edges
  must first treat vertices at one place as one.
- Bone heat lets a collar bone take a share of the neck and head; that share is taken off above the neck's foot.
- The new head takes the mean spine weights of the body's own head as one stiff piece; the body's own head and horns
  are cut away, its neck stays.
- A MeshInstance3D made in code must be given `skeleton = NodePath("..")` (CinderModel does), or it stands still in
  the rest pose while the body moves.
- The game's own slag horns, spines and plates are not drawn on this body (it wears them in itself). Their rules
  and break states are untouched.

Fourth pass (same day): the chest slits were weights that differed across a paint seam (vertices at one place now share
their weights, and the stray-patch cleanup sees them as neighbours); the flaps beside the neck were what was left of the
body's own jaw and horn roots (now drawn in under the new neck); the thin lava cracks are a net laid in the rest pose by
`cinder_body.gdshader` (`rest_cracks`), since the generated paint blurs them away; the gem burns in its own painted colour.
`compare_cinder` also writes back and side views, and `CINDER_HIDE=head|body` in the environment hides one mesh.

Known flaws: the back is the generator's guess from a front view (the sheet's back view, with its spine ridge and
straps, is not used). Web-build size and frame time are still unmeasured.

## Fifth pass: a body shaped from all four views of the sheet

The body is now `cinder_titan_v04`: shaped by Hunyuan3D-2mv from the sheet's front, back, left and right panels, so the back
is real (spine ridge, straps, spiked pauldrons) and not a guess. It is painted from the front panel alone: giving the paint
model all four panels made a grainy paint and took four times as long. In the fit, what is left of the body's own neck inside
the head column is drawn in under the new head's neck and laid low on the shoulders (a collar at chin height hides the jaw
when he is seen from below, as the game's camera does).

Sixth pass: the body is `cinder_titan_v05` - v04's mesh and front paint, with the back-facing skin taken from a second paint
of the same shape made from the sheet's back panel (pipeline tools `hy3d_repaint.py --yaw 180` and `blend_back_paint.py`).
The body under the new head no longer follows the head or neck bone, and his own body shows no back-spine flames.

Seventh pass (2026-12-05): the head was the size of the generated body's own head, which is small for its bulk (the owner:
"looks real bad"). `--head-grow 1.55 --head-lift 0.4` makes the new head 55 % larger than the body's own and seats it lower
between the shoulders (the plate that stood under the chin like a pedestal is covered). Add both to the command above.

Second look at the head and neck (2026-12-05, same day): the user said the first fix was "better but still looks messed up a little".
Seen in close views (`CINDER_HEAD_ONLY=1` with the compare scene: head alone, six views at idle plus walk / roar2 / slam / reel):
pale smooth head on a dark rough body, a thin neck stalk from the side, an open rim under the jaw from below. New options:
`--neck-flare 1.5` (widen the bust's neck about its axis), `--neck-keep 0.6` (how far below the jaw the bust is kept; was a fixed 0.2),
`--neck-widest 0.35` / `--neck-foot 0.4` (widest point, then drawn in so the bust ends inside the chest: without this a long neck makes a flat bib),
`--head-dim 0.6` (pull the head's bright texels and hue toward the body), `--head-grain 0.25` (stone grain on the head).
Final: `--head-grow 1.55 --head-lift 0.4 --neck-flare 1.5 --neck-keep 0.6 --head-dim 0.6 --head-grain 0.25`.
Left: the back of the skull and neck are smooth and plain (the bust was generated from a face crop), horns are glossy.
Eighth pass (2026-12-05): a new head, `cinder_head_v03`, generated from FOUR close crops of the sheet (`assets/inbox/cinder_head_v03_{front,back,left,right}.png`,
232 px squares of the sheet scaled to 1024; multi-view shape and paint, seed 7003, 2640 s) so the skull, ears, crown and neck are modelled all round.
Its shoulders rise beside the face, so the bust has no narrowing to measure and the fit took the eye line for the neck (lower face cut off, head
pitched like a snout). New options: `--neck-at 0.76` (chin height, fraction of the bust from its top), `--shoulder-at 0.55` + `--bust-column hw,mid,hd`
(from there down keep only a rounded-box column: drops the bust's pauldrons and back spikes), `--head-reach 0.8` and `--body-chin-up 0.22`
(a grown head with a low chin made the body-side cut swallow the pauldron tops: they stretched into flat fins).
Final: `--head cinder_head_v03.glb --head-grow 1.75 --head-lift 0.12 --head-reach 0.8 --body-chin-up 0.22 --neck-at 0.76 --shoulder-at 0.55
--bust-column 0.24,-0.07,0.38 --neck-keep 0.25 --head-dim 0.8 --head-grain 0.25` (no neck flare needed).
Left: pale flecks on the collar where the body's old head was cut, eyes are glowing slits, back of the neck is plain dark stone.