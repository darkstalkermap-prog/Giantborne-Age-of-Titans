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

## After the pilot: the other titans (2026-12-06 on)

The owner approved the Cinder Titan's head and asked for the rest of the titans the same way. What changed for all of them:

- **The rest coordinate.** In this renderer (Godot 4.6, `gl_compatibility`) a shader on a skinned mesh gets `VERTEX` already
  posed, so `cinder_body.gdshader`'s net of thin cracks, laid in `VERTEX`, slid over his limbs as he walked (seen with
  `TITAN_SKIN_CLOSE=1`: the camera rides a bone, the limb stands still, the net moved). `fit_body.py` now writes a rest
  coordinate on every vertex of the body and the head as a second UV set (the rest pose seen a little from the side:
  x + 0.71 z, y + 0.43 z, the model's units) and the shaders lay such patterns in `UV2`. Refit a body made before this.
- **`--albedo <png>`**: another picture for the body's paint on the same UVs. The asset pipeline's `ref_project.py` lays the
  sheet's four panels back onto the generated model's texture; that picture is far sharper than the generator's own paint
  (buckles, braids, engraving) and is what the Stormcaller wears. With it `--paint-like` is not needed.
- **`--glow-blue t`**: marks the skin where the generator's own paint is blue (the Stormcaller's lodestone) with red 0 in the
  vertex colour; `storm_body.gdshader` lights it with his charge.
- **`TitanBody`** (`scripts/presentation/titan_body.gd`) reads a fitted file for a skeleton; `CinderModel` and
  `StormcallerModel` wear theirs through it.
- **`compare_cinder.tscn -- --titan=<name>`** (cinder, stormcaller): the same before and after for any of them;
  `TITAN_HEAD_ONLY`, `TITAN_SKIN_CLOSE`, `TITAN_HIDE`, `TITAN_BREAK`, `TITAN_CRACK` in the environment (the `CINDER_*`
  names still work).

### The Stormcaller (`stormcaller_own.glb`)
Body `stormcaller_titan_v01` (Hunyuan3D-2mv from the sheet's four panels, seed 7601, 24,000 triangles, painted from the front
panel, then the four panels laid back on by `ref_project.py`: 58 % of the texels). `StormcallerModel._wear_own_body` puts it
on when the instance is the Stormcaller himself (the titans built on his model keep their own bodies) and hides what the
body wears in itself and the file does not carry as a cut plate (the beard; `layers = 0`, the rules are untouched) - see
"His plates" below for the crown, pauldrons, bell, lodestone, bracer and greaves. The storm-rod stays. Command (add
`--plates "<his spec>"`):
`blender -b -P tools/titans/fit_body.py -- --body <body.glb> --albedo <albedo_from_reference.png> --kilt none --texture 2048 --glow-blue 0.10 --head <head.glb> --head-albedo <the head's albedo_from_reference.png> --head-paint keep --head-texture 1024 --neck-at 0.48 --shoulder-at 0.34 --bust-column 0.19,-0.10,0.32 --neck-keep 0.2 --head-reach 0.75 --body-chin-up 0.2 --body-neck keep --rim-tuck 0.02 --head-forward auto --rig assets/creatures/stormcaller.glb --rig-body stormcaller --name stormcaller_own --out-dir <dir> --check-dir <dir>`

#### His head (`stormcaller_head_v01`, seed 7602, from four close crops of the sheet)
A whole-body generation leaves the face a blur, so the head is generated on its own and set on the body, as the Cinder
Titan's is. What was different here, and what `fit_body.py` gained for it:

- **`--body-neck keep`.** The Cinder Titan's body had a bare neck, so its leftovers are drawn into a funnel under the new
  head. The Stormcaller's body already wears the bust's design below the chin - the beard on the chest, the bell's handle
  behind the neck - and the funnel crumpled those into shards. With `keep` nothing is drawn in: only the body's skull and
  the part of its lower face the bust covers (a box in front of the neck column) are cut, the body keeps its own bone-heat
  weights there, and the bust below its chin takes the weights of the body under it (nearest surface point), so beard and
  chest move as one. Without that the bust was rigid on `head` while the chest under it bent with the spine, and the beard
  tore off the chest in the slam.
- **`--head-forward auto`** (or a share of the body's height): the bust is moved forward until its front clears the body's
  own beard (measured in six slabs between the bust's rim and its chin; `front_gap` in the stats). Set flush, the body's
  face showed through the bust's as a zig-zag layer.
- **`--rim-tuck r`** (share of the body's height; 0.02): the bust's open rims (found by welding positions and counting
  the faces on each edge) are laid onto the body's surface within `r`, fading out by 2.5 `r`. Keep the bust's column wide
  enough that no rim runs across the cheeks, or the face is pinched.
- The bust is now cut with a bisect at its two cut heights before anything is deleted (a level rim, not a saw edge).
- **Where the head's paint may burn.** The head's vertex colour (red 0) marks the front of the face between chin and crown
  band, and the crown's points. `storm_body.gdshader` lights blue-white paint only there (`paint_glow`, his eyes and the
  crown's tips, with his charge); before that the pale paint on the nape and the bald skull lit up too.
  `--burn-half h` is half the width of the face's strip (share of the bust's height, 0.20).
- **Scraps.** With the neck kept, the head's cut can leave a flake of the old head hanging in the air beside the new one
  (a lock of hair, an ear: two here, 22 and 7 faces). A piece that hangs together by itself (seams welded by position),
  is under 1 % of the body and lies wholly at the head's height within its column is removed (`scraps_removed` in the stats).
- An option given twice: the later one wins (so a try script's `-Extra` can override its defaults).

The head's paint is the sheet's four close crops laid back on the bust (`ref_project.py`; it knows a head by its file
name and lines the panel up with the model row by row first: a generated bust keeps the sheet's outline but not the
heights of eyes, nose and mouth inside it, and without that the eyes were painted onto the forehead). Texels no panel
reaches take the tone of the painted ones nearest in space, and on a head are held to 1.15 times their brightness, so
the crown of the skull is not left the generator's white, nor a white highlight on it.

To measure a new bust for `--neck-at`, `--shoulder-at` and `--bust-column`: print its width and depth in level slabs
(shares of its height) and read off where the chin ends, where the shoulders begin and how far forward the beard reaches.
When a flaw shows, `TITAN_HIDE=head` or `=body` with the compare scene says which mesh it is on.

Left on him: a crumpled patch with a pale notch in front of one ear (the bust's own shape there: seen with the body
hidden); the crown band's paint is a little stretched; the face is softer than the sheet's; the modelled hand shows a
dark hole in its palm when raised (the rig's own hand, as before).

#### His plates (`--plates`, `plates.py`)
A generated body is one skin: the bronze on his shoulders, the bell, the greaves and the crown are modelled and painted
into it, so at first a plate that cracked or broke in the fight did not show on him (the modelled plates carried the
rules, undrawn). `fit_body.py --plates "<spec>"` now cuts each plate's part out of the skin as a mesh of its own, named
as the plate. The game needs nothing new for it to break: `TitanBody.put` lays it in the modelled plate's place, so
`set_plate_visible` hides it and `StormcallerRig._drop` drops a copy. With each comes `under_<plate>`: the same faces
drawn in under the plate's rim, tinted as bare skin, shown once the plate is gone (`StormcallerModel.unders`). A cut plate
draws with `storm_body_plate.gdshader` - the body's shader (both now include `storm_body.gdshaderinc`) on both faces, the
hollow side dark - and `set_plate_crack` splits it: a net of cells in the rest coordinate, a finer one when badly cracked.

The spec is `name=key:value|key:value;name=...` (the keys are listed at the top of `plates.py`):
- **Where.** `box:x0,x1,y0,y1,z0,z1` in shares of his height (x: his left is +, y: his front is -, z from the ground;
  several boxes with `/` between them are one place), or `limb:a>b,t0,t1,r` round the line between two bones' joints.
  `bones:` keeps only skin those bones carry, `except:` leaves out skin other bones carry (the arms beside the bell).
  A crown rings the skull, so no box parts them, and neither does the paint (a dull band, hair that mirrors the bronze):
  `above:ya,za,yb,zb` (above a slanted level, seen from his side) and `ring:cx,cy,ax,ay,rho` (outside an upright oval).
- **The cut is not the box.** Deep inside its place a face is the plate's, well outside it is not, and in the `margin`
  between (0.012 of his height) a walk over the skin from both sides decides - slowed by creases and by edges in the
  paint, so the cut settles on the plate's own edge. What does not hang together with the plate's bulk is dropped, what
  it closes in is taken. An earlier plate keeps what a later one's place overlaps (so the bell is first: its handle
  stands between the shoulder plates).
- **What is under it.** `under:membrane`: the rim's surface drawn across (solved, each point at the mean of its
  neighbours - a walk toward that leaves a crown's tine standing as a spike); `under:radial,a>b>c`: a limb round those
  bones' joints, as thick as it is at the rim. `tone:near` tints it with the lit paint round the plate (hair under the
  crown) and not with his skin's tone. `on:head` cuts from the head's mesh: the game knows such a plate by its
  under-mesh's name (`under_<plate>_of_head`) and gives it the head's picture and light.

To read the numbers off him: `tools/titan_plate_grid.py` (the asset pipeline) lays a grid in shares of his height over
the fit's check renders (`new`, or `bare`: the plates off); `PLATES_DEBUG=<folder>` in the environment makes the fit
write `<plate>.npz`, and `tools/plate_debug_plot.py` draws every face of the skin there from the front, the side and above,
by paint, by what the rule made of it, and by warmth. Traps met: his head does not stand on x = 0 (the crown's oval was
off by 0.012 and took half the crown); the bell's handle reaches further forward than the bell (a second box); the
bell's hollow underside is the small of his back, painted as the bell's shadow (the box goes down to the belt).
In the game: `TITAN_BREAK=all` (or plate names) and `TITAN_CRACK=0..1` with the compare scene.

His spec: `bell=box:-0.21,0.21,0.03,0.24,0.458,0.935/-0.105,0.105,-0.025,0.14,0.835,0.935|except:upperarm_l+upperarm_r+lowerarm_l+lowerarm_r,0.5|under:membrane;`
`pauldron_l=box:0.07,0.24,-0.13,0.06,0.745,0.875|bones:clavicle_l+upperarm_l,0.3|under:radial,clavicle_l>upperarm_l>lowerarm_l;`
(`pauldron_r` the same mirrored)`;crown=box:-0.14,0.14,-0.17,-0.012,0.88,1.04|above:-0.125,0.915,-0.01,0.897|ring:0.012,-0.064,0.052,0.064,0.84|margin:0.005|under:membrane|tone:near|on:head;`
`lodestone=box:-0.055,0.055,-0.20,-0.08,0.62,0.73|under:membrane;bracer=limb:lowerarm_r>hand_r,0.12,0.92,0.07|under:radial,lowerarm_r>hand_r;`
`greave_l=limb:calf_l>foot_l,0.08,0.95,0.09|under:radial,calf_l>foot_l` (`greave_r` the same).

Left: the cut runs along triangle edges (a saw edge up close, and the skin under a plate has a ragged hem); the bare
back is one plain sheet; with the crown gone a darker band is left round his brow; a cut plate still bends with the
skin it was cut from (the bell's sides stretch with his raised arms, as before the cut) - it could be made rigid on its
own bone, with the skin under it always drawn. The Cinder Titan's plates are still part of his one skin: the same cut
would do it, with a refit.