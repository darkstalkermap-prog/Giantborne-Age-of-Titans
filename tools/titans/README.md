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

Ninth pass (2026-12-07): his plates are cut out of his own skin (`--plates`, as the Stormcaller's; the pipeline's `titan_try.ps1 -Titan cinder`
holds the whole command, the eighth pass's plus this spec). Until now a slab that cracked or broke changed nothing seen: the slabs were
undrawn rule-keepers under a body that wore its armour in itself. Cut: `pauldron_l/r` (box, shoulder bones, `under:radial`), `lodestone`
(the heart-coal, `under:membrane`), `bracer` and `greave_l/r` (`limb:`; NOT `line:bones` - his bones run near the front of his thick shins
and the under-skin drawn round them came out holed), `horns` from the head (a box over the crown and two lower boxes beside the temples
for the horns' roots and the band under them: with the band left on, the dome under it stood out as a brim). In the game `CinderModel`
draws them with `cinder_body_plate.gdshader` (his crust on both faces; `crack` splits open onto molten orange in the rest coordinate) and
the bare crust under each with `bare` 1 (the net of thin cracks everywhere, wider and hotter); the slag horns made in code are not made
when his own are cut. The whole look is unchanged (compared against the shots of 2026-12-06).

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
- **`compare_cinder.tscn -- --titan=<name>`** (cinder, stormcaller, hollow, bastion, frostbound, rootwarden, ogre_king, stoneback,
  worldbreaker): the same before and after for any of them;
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
### The Hollow Titan (`hollow_own.glb`): a harness, not a skin

He is an empty suit of armour: `HollowModel` hangs 27 rigid pieces on his bones and on the followers between them, and
`HollowRig` breaks plates off him, flies them back and throws them all down at his death. A generated body worn as one
skin (the Cinder Titan, the Stormcaller) cannot do any of that, so his generated suit is **cut into those same 27
pieces**, each exported rigid on one bone, and the game swaps each piece's mesh and nothing else
(`HollowModel._wear_harness`; `own_harness`; `wear_own_body = false`, or a piece missing from the file, and he is the
harness made in code). Cracks, breaking, the echo, the knot's light, the collapse: unchanged.

Body `hollow_titan_v02` (Hunyuan3D-2mv from the sheet's four panels, seed 7701, 24,000 triangles; v02 = v01 with its
cloak cut to the sheet's tatters, painted again from the panels), helm from the bust `hollow_head_v01` (seed 7702, four
close crops of the sheet).

- **`--pieces "<spec>"` and `--pieces-arms` (`pieces.py`).** A generated suit is ONE hull: there is no arm inside the
  shoulder plate and no thigh inside the skirt. So a piece is a part of that hull, and the hull is CUT where two pieces
  meet: level planes (`z:a,b`, shares of his height), planes square to a bone (`<bone>:t0,t1`, t = 0 at its joint, 1 at
  the next), `side:l|r`, `front|back`, `arm:l|r` / `body` (below the armpit an arm is what hangs free of the trunk, found
  by itself; above it, what lies outside the line `--pieces-arms <armpit>,<x0>,<z0>,...` drawn in the front view), and
  `cloak`. The first piece in the list that takes a face has it. Every border is an exact cut through the triangles
  (edges split where the border's field changes sign), not a saw of triangle sides. `|bone:<carrier>` names the bone,
  `|joint:<parent>><child>,<share>` a piece that rides a follower (pauldron, couter): it is carried to the rest pose
  by a turn `share` of the way from the parent's to the child's.
  The first try dealt the faces by their bone-heat weights and walked the borders into creases: weights know nothing of
  plates (the waist's short bones got no faces, the skirt was halved between the thighs).
- **One rigid move per piece.** With his arms hanging as the sheet drew them, each piece is carried to the rig's rest
  pose by its own bone's turn alone, so every plate sits where the generator made it and none is bent. In pieces mode
  the elbows and wrists are found again from the pieces' own arm (bone heat gives the arm a strip of flank and puts the
  elbow too far in), and the toe joint moves in depth with the ankle (else the sabaton is turned toe-up off the greave).
- **`--cloak <cut>[,<behind>[,<band>]]`.** The hanging sheet behind him (below `cut`, behind the trunk, not standing on
  the ground) is found before the weighting and given whole to one bone (`--cloak-bone`, spine_03): bone heat gives a
  hanging sheet to the arms and legs beside it and it is dragged into webs. It is the `mantle` piece; the game swings
  it with `hollow_harness_cloth.gdshader` (the made mantle's uniforms, so `MantleSway` drives it unchanged).
- **`--helm <bust.glb> --helm-fit k=v,... --helm-albedo <png>`.** A whole suit's helm is a few hundred faces: soft. The
  bust's helm is cut off level above its collar (`cut`, a share of the bust from its top; what hangs together with the
  top), sized so its crown is as broad as the body's own (`grow`), stretched below the visor (`from`, `stretch`: a
  bust's helm is short between visor and collar, and the open face hid behind the body's collar), and set with its
  foot `dip` under where the body's helm was cut from its collar. It takes the place of the body's `helm` piece, in a
  picture of its own (`hollow_own_head_albedo.png`: the bust's faces laid out afresh and the paint baked across).
  `inside`, `inside_gain`: the crown's inside, which no view of the sheet shows, is darkened; `void`: the walls of the
  empty face darker still; `clear` (with `--helm-clear <pieces>`, default the gorget): what is left of the body's own
  helm inside the collar is cut away within the new helm's foot (an oval `clear` times as broad; at 1.0 the collar's
  front wall went with it, 0.8 keeps it), or the open face looks onto a painted lump instead of into the empty suit.
  To read a bust's levels, plot level sections of it (where the helm's shell parts from the collar).
- **In the game.** `hollow_harness.gdshader`: the picture's grey is iron, what it colours (rust, cloth) is rough and
  no metal; `paint_gain 0.55` (a sheet's paint is lit for a studio: at 1.0 dark iron bleaches to pink under the sun);
  both faces drawn, the inner one near black and lit by the oath-knot; a crack is a dark split with a pale torn lip
  (a black split alone is not seen on dark iron), laid in `VERTEX` - a piece is rigid and unskinned, so that is the
  rest pose. Its knee plate lies below the knee, so it rides the shin's bone and not the knee's follower
  (`HARNESS_ON_BONE`); the mail under the shoulders starts at the joint (inward of it, it stood up out of this
  harness beside the neck). `TITAN_MAIL=mark` with the compare scene draws the mail pink: where it shows.
- To read the heights off a body: `PIECES_DEBUG=<file.npz>` in the environment makes the fit write the hull, and the
  asset pipeline's `tools/pieces_view.py` draws it from four sides with a grid in shares of his height (and, with
  `--spec`, a spec's pieces in colours, without Blender).

Command: `blender -b -P tools/titans/fit_body.py -- --body <hollow_titan_v02.glb> --albedo <albedo_from_reference.png> --kilt none --texture 2048 --hands bend --slabs none --cloak 0.59,0.05,0.06 --helm <hollow_head_v01.glb> --helm-albedo <the bust's albedo_from_reference.png> --helm-fit cut=0.42,dip=0.018,grow=1.0,tall=1.0,from=0.34,stretch=2.0,inside=0.24,inside_gain=0.3,void=0.12,clear=0.8 --pieces "<his spec>" --pieces-arms 0.62,0.115,0.62,0.105,0.70,0.045,0.84,0.08,0.85,0.08,0.875,0.5,0.88 --rig assets/creatures/stormcaller.glb --rig-body stormcaller --name hollow_own --out-dir <dir> --check-dir <dir>`

His spec (heights read off the hull: helm / collar 0.874, collar / chest 0.838, chest / belt 0.57, belt / skirt 0.515,
skirt / thighs 0.43 where the hull parts into two legs, shin plate 0.25, ankle 0.068):
`helm=body&z:0.874,2|bone:head;gorget=body&z:0.838,0.874|bone:neck_01;mantle=cloak&z:-1,0.59|bone:spine_03;`
`pauldron_l=arm:l&upperarm_l:-9,0.70|joint:clavicle_l>upperarm_l,0.62;rerebrace_l=arm:l&upperarm_l:0.70,0.90|bone:upperarm_l;`
`couter_l=arm:l&upperarm_l:0.90,9&lowerarm_l:-9,0.2|joint:upperarm_l>lowerarm_l,0.5;vambrace_l=arm:l&lowerarm_l:0.2,0.9|bone:lowerarm_l;`
`gauntlet_l=arm:l&lowerarm_l:0.9,9|bone:hand_l;` (the right arm the same; its vambrace is named `vambrace`)
`cuirass=body&z:0.57,0.838&front|bone:spine_03;backplate=body&z:0.57,0.838&back|bone:spine_03;faulds=body&z:0.515,0.57|bone:spine_01;`
`tassets=body&z:0.43,0.515|bone:pelvis;cuisse_l=body&side:l&z:-1,0.43&thigh_l:-9,0.945|bone:thigh_l;`
`poleyn_l=body&side:l&thigh_l:0.945,9&z:0.25,1|bone:calf_l;greave_l=body&side:l&z:0.068,0.25|bone:calf_l;`
`toe_l=body&side:l&z:-1,0.068&foot_l:1,9|bone:ball_l;sabaton_l=body&side:l&z:-1,0.068|bone:foot_l` (the right leg the same).

Left on him: the mail made in code shows at the knees and, with an arm raised, between shoulder plate and chest (it is
what the made harness has there too, but it is not this suit's mail); the couter's band is a little jagged at the
elbow; in the slam the raised shoulder plates pass in front of the helm; where the helm stands in the collar one looks
down past it into the dark; the helm's picture is 1024 px from a 1024 px source (soft close up); with the breastplate
off one sees the backplate's dark inside and the knot, but no rim of torn iron.

Fixed after `h13`: the helm's paint had been laid on front-to-back (the asset pipeline's `tools/ref_project.py` told which
way a model faces by its toes, and a bust has none: see the Frostbound below). The open face's black slot was on the
back of his helm. Painted again and refitted as `h14` (same command).

### The Bastion Titan (`bastion_own.glb`)

The Stormcaller's kind: flesh that wears stone, so one skin with his plates cut out of it. Body `bastion_titan_v01`
(seed 7801, the sheet's four panels) on his own skeleton (`--rig assets/creatures/bastion.glb --rig-body bastion`), head
`bastion_head_v01` (seed 7802, four close crops). `BastionModel._wear_own_body` wears it through `TitanBody.read / put`
under `storm_body.gdshader` (dry, nothing of him the storm's: `wet 0`, `storm_light 0`, `scar_gain 0`; `crack_scale` and
`crack_width` set the splits to his size). Cut from the skin: the battlement on his left shoulder (`pauldron_l`), the
portcullis on his back (`back`), the harness over the old wound (`mend`), both greaves, and the tower-cap (`helm`, from
the head's mesh). The wall-shield and the bar stay the modelled ones; the split slab on his right shoulder is not a
plate in the rules and stays skin.

What he needed in `fit_body.py`:
- **Hands that hold.** `--grip bar` (his right hand closes round the bar), `--hand-scale-max 1.25` (his wrists are in
  bracers, 1.6 times a wrist: the rig's hands were grown to match and looked like mitts), `--hand-pivot centre` (a
  grown hand is grown about its palm's middle, so the bar stays in the grip), `--hand-tone warm` (the hands take the
  arms' warm skin, not the bracers' grey), `--hold-out shield:0.05` (his body is deeper than the modelled one: the
  shield stands 0.05 of his height further off his hand, or knee and kilt come through it in the walk).
- **The head.** His body's own head already wears the bust's design, so the Stormcaller's way (`--body-neck keep`). But
  his body's own head is BIGGER than the sheet's (3.15 m cap to chin; the bust, set by the cap's breadth, has 2.8 m,
  and the sheet agrees with the bust). So the bust is not laid before the body's face: it is grown a little
  (`--head-grow 1.06`), set where the cap stands (`--head-forward 0`: `auto` took the bust's throat for its front and
  moved it 1.3 m), and ALL of the body's own head is cut away under it - `--neck-keep 0.3` puts the bust's rim, and
  with it the cut, below the chin, and `--cover-back 0.1` (new: the share of the bust column's depth, from its back,
  that the body keeps; 0.25 before) takes the nape too.
  Measuring the bust: he carries his head low and forward, so the hump of his back stands HIGHER than his chin. Level
  slabs showed "shoulders from 0.40" and the chin was first put there: the fit cut the new face off under the nose
  and left the body's own mouth and chin (a double head). Upright cuts through the head's OWN middle (the asset
  pipeline's `tools/bust_cuts.py <bust> <out.png> <levels,> "<x cuts>" "<y cuts>"`) give: cap to 0.23 of the bust's
  height from its top, nose 0.34, chin 0.49 (`--neck-at 0.49 --shoulder-at 0.34 --bust-column 0.215,-0.13,0.27`).
- **The head's paint.** The generated bust keeps the head but not the sheet's shoulders, so lining the panels up by
  the whole outline smeared the face a third of a head off. `tools/ref_project.py --head-top 0.40,0.53` (asset
  pipeline) lines the panels up by the HEAD's outline alone and paints nothing below it (the rest keeps the
  generator's paint, toned to match).
- **The tower-cap** (`helm=box:...,0.958,1.03|level:0.958|margin:0|under:radial,head,0.03|tone:near|on:head`). Cut from
  the top of the iron brow-band up: band and nasal bar stay on him, and under the stones is an iron skull-cap. New in
  `plates.py`: `level:z` cuts the mesh along a level line first (a bust's faces are 0.3 m on a titan: the rim was a
  saw-tooth); `under:radial,<one bone>[,d]` is a true dome - every point goes out along its own ray to a radius that
  depends on its direction alone, so the crown's walls, merlons and hollow floor land in ONE surface (settled over the
  mesh they lay in layers with dark slits between), `d` sets the ball's middle lower (at the head joint itself the
  skull stood as tall as the cap). First cut from the band's FOOT with bare skin under it: the cap overhangs his brow,
  so the skull began as wide as the cap - a beret with a ragged peak over his eyes.
- **Folded skin.** What is under a plate is the plate's own faces drawn in, and the far side of a grille's bars or of
  a boulder's overhang comes to lie facing IN: not drawn, and between the faces that faced out all along pale flecks
  of daylight showed on the bare back. Such faces are now turned to face out (`folded_faces` in the stats). "Out" is
  what the skin round the plate faces at its rim, carried in over the sheet - not "away from the limb's joints" (by a
  shoulder's neck end the skin rightly faces the neck: turned round, it left a hole there).

Command: `blender -b -P tools/titans/fit_body.py -- --body <bastion_titan_v01.glb> --albedo <albedo_from_reference.png> --head <bastion_head_v01.glb> --head-albedo <the bust's albedo_from_reference.png> --head-paint keep --kilt none --texture 2048 --grip bar --hand-scale-max 1.25 --hand-pivot centre --hand-tone warm --hold-out shield:0.05 --head-texture 1024 --neck-at 0.49 --shoulder-at 0.34 --bust-column 0.215,-0.13,0.27 --neck-keep 0.3 --head-reach 0.75 --body-chin-up 0.2 --body-neck keep --head-grow 1.06 --head-lift 0 --cover-back 0.1 --rim-tuck 0.02 --head-forward 0 --plates "<his spec>" --rig assets/creatures/bastion.glb --rig-body bastion --name bastion_own --out-dir <dir> --check-dir <dir>`
(the asset pipeline's `tools/titan_try.ps1 -Titan bastion -Tag <t>` holds it; `tools/titan_states.ps1 -Titan bastion -Tag <t>` shoots the head, cracked and broken states)

His spec: `back=box:-0.145,0.145,0.035,0.2,0.575,0.885|except:upperarm_l+upperarm_r+lowerarm_l+lowerarm_r,0.5|under:membrane;`
`pauldron_l=box:0.055,0.28,-0.14,0.1,0.775,0.935|bones:clavicle_l+upperarm_l,0.3|under:radial,clavicle_l>upperarm_l>lowerarm_l;`
`mend=box:-0.18,-0.03,-0.16,0.03,0.60,0.745|except:upperarm_r+lowerarm_r,0.5|under:membrane;`
`greave_l=limb:calf_l>foot_l,0.08,0.95,0.09|under:radial,calf_l>foot_l` (`greave_r` the same)`;`
`helm=box:-0.08,0.08,-0.16,0.04,0.958,1.03|level:0.958|margin:0|under:radial,head,0.03|tone:near|on:head`.

Left on him: with the shoulder stone gone his left shoulder is a smooth mound as big as the stone was, with a lumpy
peak by the neck (the skin is as thick as the plate's rim is wide); the bare back and shins are plain sheets; a badly
cracked portcullis is very black; the other plates' cuts still run along triangle edges (`level` only cuts level
lines); his face is a little softer than the sheet's.
Refit `b20` (same command): `plates.py`'s fix for limbs whose bones run outside the generated limb (below) closed two
holes in his shins.

### The Frostbound Titan (`frostbound_own.glb`)

The Stormcaller's kind again: one skin with his ice cut out of it. Body `frostbound_titan_v01` (seed 7901) on his own
skeleton (`--rig assets/creatures/frostbound.glb --rig-body frostbound`), head `frostbound_head_v01` (seed 7902, four close
crops). `FrostboundModel._wear_own_body` wears it under `storm_body.gdshader` (`paint_gain 0.8`, a cold sheen, no
storm) with white cracks (`OWN_CRACK_COLOR`, a pale lip beside each split: ice splits white, not black). All eight of
his plates are cut from the skin: the cairn-crown (from the head's mesh), both shoulders' ice, the serac down his spine,
the heart-ice (lit through by its blue paint, pulsing with `set_heart_pulse`), the ice fist and both shins.

What he needed:
- **The ice fist** (`gauntlet`). The sheet's fist is a block of ice round forearm and hand. `fit_body.py --hand-plate
  _r:gauntlet` puts the rig's own right hand where the generated fist is (hidden while the fist is on); in `plates.py`
  `gone:hand_r,0.5` leaves no skin under the hand's part of the plate (the rig's hand is shown instead), `carry:lowerarm_r`
  makes the fist one block on the forearm (ice does not bend at the wrist; and a big fist beside the thigh took stray
  leg weights that tore it when he raised his arm), `taper:0.022` draws the forearm under it in to a cone (as thick as the
  casing's lip, it was a sleeve). `FrostboundModel.OWN_PLATE_BONE` rides the fist on `lowerarm_r` in the game too.
- **Limbs whose bones run outside them.** His shin bones run beside his generated shins, so skin drawn in round the
  bones' line was no shin. `plates.py` now finds each limb's own middle line where a plate goes all the way round it
  (`_own_line`, `own_line_sections` in the stats).
- **The head's paint** (asset pipeline `tools/ref_project.py`): the tool decided which way a model faces by its toes,
  and a bust has none - his face was painted from the BACK panel. `--front-is auto|+z|-z` (auto: a body by its toes,
  a head +z as generated). The Hollow Titan's helm had the same fault. `--head-top` (the Bastion's) fails on him: a cairn
  on a band on shoulders is the same pyramid at every scale, and the line-up by the head's outline alone squashed the
  panels; his bust's shoulders ARE the sheet's, so the whole outline is right.
- **The head's size.** `--head-tall 0.205` (crown tip to chin as a share of his height): a crown that ends in a point has
  no breadth to size the bust by - "as broad as the body's top slab" made it a quarter of the size.
- **What stands behind his head.** The serac's first spike stands as high as his band, right behind his head, and the
  old head's cut (no depth limit) took it: a hollow, black shape behind the crown. `--keep-behind 0` keeps all behind the
  bust's column, and the cut's edge there is closed with a WALL (a fan in one darkish tone of the rim's paint; `walls_made`).
- **The whole beard, not the bust's chest.** `--neck-keep 0.47` keeps the bust down to its beard's tip, and
  `--bust-column-low 0.445,0.15,-0.35,0.18` (level, half width, middle in depth, half depth: shares of the bust) is a
  second, narrower column from under the band down - head and beard, not the bare chest beside it (a pale bib).
  `--scrap-below 0.08` takes away the tip of the body's own, longer beard (left hanging under the new one).
  `--rim-reach 1.0`: a rim vertex may go at most one rim width to the body's skin (at 2.5 one went 1.4 m to the shoulder
  ice: a dark wedge behind his ear).
- **The crown** (`crown=...|level:0.866|margin:0|under:dome,0.008|tone:near|on:head`). His head hangs a metre and a half
  in front of its bone's joint, and the joint stands above his brows: `under:radial,head` made the bare skull an egg
  twice his face. New `under:dome[,d]`: a dome over the rim's own middle, the ball's centre d of his height under the rim
  (0.02 was a flat cap, 0.008 a round bald skull). The cut is at his brows: the band's ice hangs beside his face to the
  cheeks, so a lower cut takes his brows and a higher one leaves the fringe.

Command: `blender -b -P tools/titans/fit_body.py -- --body <frostbound_titan_v01.glb> --albedo <albedo_from_reference.png> --head <frostbound_head_v01.glb> --head-albedo <the bust's albedo_from_reference.png> --head-paint keep --kilt none --texture 2048 --slabs none --hand-scale-max 1.25 --hand-plate _r:gauntlet --head-texture 1024 --neck-at 0.65 --shoulder-at 0.22 --bust-column 0.25,-0.31,0.235 --head-tall 0.205 --keep-behind 0 --neck-keep 0.47 --bust-column-low 0.445,0.15,-0.35,0.18 --scrap-below 0.08 --rim-reach 1.0 --head-reach 0.75 --body-chin-up 0.2 --body-neck keep --rim-tuck 0.02 --head-forward auto --plates "<his spec>" --rig assets/creatures/frostbound.glb --rig-body frostbound --name frostbound_own --out-dir <dir> --check-dir <dir>`
(the asset pipeline's `tools/titan_try.ps1 -Titan frostbound -Tag <t>` holds it; final try `f30`)

His spec: `serac=box:-0.055,0.055,0.02,0.2,0.565,0.945/-0.105,0.105,0.03,0.2,0.735,0.945|except:upperarm_l+upperarm_r,0.5|under:membrane;`
`pauldron_l=box:0.085,0.235,-0.11,0.09,0.745,0.875|bones:clavicle_l+upperarm_l,0.3|under:radial,clavicle_l>upperarm_l>lowerarm_l;` (`pauldron_r` mirrored)
`heart=box:-0.05,0.065,-0.105,-0.02,0.648,0.716|under:membrane;`
`gauntlet=limb:lowerarm_r>hand_r,-0.06,2.6,0.14|bones:lowerarm_r+hand_r,0.3|gone:hand_r,0.5|carry:lowerarm_r,upperarm_r|under:radial,lowerarm_r>hand_r|taper:0.022;`
`greave_l=limb:calf_l>foot_l,0.08,0.95,0.09|under:radial,calf_l>foot_l;` (`greave_r` the same)
`crown=box:-0.08,0.10,-0.21,-0.04,0.866,1.03|level:0.866|margin:0|under:dome,0.008|tone:near|on:head`.

Left on him: seen from the side, the bare skull still has a slight lip where the ice beside his face meets it; the
wall behind his head is a flat fan (seen only once the crown is gone); a darker wedge of shadowed neck behind the jaw in
the three-quarter view; his eyes are pale but dim in idle; bare shoulders and back are plain sheets.

### The Rootwarden (`rootwarden_own.glb`)

One skin, the Stormcaller's kind, dry. Body `rootwarden_titan_v01` (seed 8001) on his own skeleton (`--rig
assets/creatures/rootwarden.glb --rig-body rootwarden`), head `rootwarden_head_v01` (seed 8002, four close crops).
`RootwardenModel._wear_own_body` wears it under `storm_body.gdshader` (`paint_gain 0.8`, a faint sheen, no storm). His
seven bark plates are cut from the skin, and the bare skin under each goes into the plate's own `sap_<plate>` node,
drawn as sapwood: the shader's new `sap` (amber wood along a grain in the rest coordinate, glowing), `charred` (seared
black with embers: `set_sap_char`) and, on a plate, `grow` (regrowing: eaten away in patches with fresh green bark at
the edge: `set_plate_grow`). So breaking, searing and regrowing work as they did on the modelled bark.

What he needed:
- **His height measured without the antlers** (`--scale-top 0.92`): the generated body is scaled so its top meets the
  modelled body's, but his antler tips stand above the modelled head's top: he came out 8 % short. `--scale-top k`
  scales as if the figure's top were k of its height. All shares below are of the modelled height after that scaling.
  (Any titan with a crown or horns taller than the modelled one's has the same trouble: compare head heights.)
- **An arm that is a trail** (`--trail <side>,<below>,<gap>[,<band>[,<fuse>[,<lean>]]]`, `_l,0.543,0.067,0.043,0.337`). On
  his sheet the left arm is a bundle of roots from the shoulder to the ground, standing beside his left leg. Below the
  wrist (`below`, a share of his height) that bundle is the left hand's, rigid, as the modelled `roots` were; above it
  the forearm blends into it over `band`. Between `fuse` and `below` the column and the leg stand apart across
  x = `gap`; below `fuse` the generator made them one hull, so the mesh is parted along it: every low vertex goes to the
  nearer of the two sides by distance along the mesh (seeds above `fuse`), the edges between them are split, and each
  side's opening is closed with a cap - filled, subdivided, rounded out to the rim and painted from the skin next to
  it. Planes do not work: the column's own inside crosses any upright plane. No rig hand is grafted on that side;
  his hip and kilt lose any weight of that arm below the wrist (bone heat gave them some: they stretched up after it).
- **The roots' foot** (`--trail-tip 0.054,0.6`): the figure stood its roots on the ground in a broad flat foot (twice
  the column's girth). Swung, it was a plate; below 0.054 of his height it is drawn in to a taper.
- **A bark hand** (`--hand-paint uv`): the rig's right hand was one skin tone, a grey glove on a body of bark. It now
  takes its forearm's paint through its own UVs (alpha 1 in the vertex colour), as the skin does.
- Plates: shoulders, back and knot are boxes; the right forearm and the shins are limbs. The knot is on his
  left forearm, above the wrist, so it stays with the root-arm. Boxes on the trunk scale with `--scale-top`; a box
  round an arm does not (in the rest pose an arm is where the skeleton puts it), so the knot's box was kept.
- **His head**: the bust (antlers, moss crown, a stern bark face, root-hair down the neck) is set by its antlers'
  breadth and sized by `--head-tall 0.177` (antler tips to chin, as on the sheet). The bust's bark shoulders rise
  beside its jaw, so below 0.52 of the bust (from its top) only a column is kept: `--shoulder-at 0.52 --bust-column
  0.16,-0.15,0.28`. MEASURE THE FACE'S DEPTH FIRST (`bust_cuts.py`): his nose and chin reach 0.40 in front of the
  bust's middle, and a first column 0.37 deep from the nose down cut nose, mouth and chin off - the rim tuck then
  crumpled what was left into a beak. `--rim-tuck 0.012` (0.02 of a 21 m body is a quarter of his face's width).
  The body's own neck is kept (`--body-neck keep`), as on the Stormcaller.

Command: `blender -b -P tools/titans/fit_body.py -- --body <rootwarden_titan_v01.glb> --albedo <albedo_from_reference.png> --head <rootwarden_head_v01.glb> --head-albedo <the bust's albedo_from_reference.png> --head-paint keep --kilt none --texture 2048 --slabs none --scale-top 0.92 --trail _l,0.543,0.067,0.043,0.337 --hand-paint uv --trail-tip 0.054,0.6 --head-texture 1024 --head-tall 0.177 --neck-at 0.59 --shoulder-at 0.52 --bust-column 0.16,-0.15,0.28 --neck-keep 0.2 --head-reach 0.75 --body-neck keep --rim-tuck 0.012 --head-forward auto --plates "<his spec>" --rig assets/creatures/rootwarden.glb --rig-body rootwarden --name rootwarden_own --out-dir <dir> --check-dir <dir>`
(the asset pipeline's `tools/titan_try.ps1 -Titan rootwarden -Tag <t>` holds it; final try `r20`)

His spec: `bark_shoulder_l=box:0.071,0.293,-0.141,0.163,0.777,0.951|bones:clavicle_l+upperarm_l,0.3|under:radial,clavicle_l>upperarm_l>lowerarm_l;` (`_r` mirrored)
`bark_back=box:-0.13,0.13,0.027,0.217,0.674,0.946|except:upperarm_l+upperarm_r,0.5|under:membrane;`
`bark_forearm_r=limb:lowerarm_r>hand_r,0.05,0.9,0.082|bones:lowerarm_r,0.3|under:radial,lowerarm_r>hand_r;`
`bark_knot=box:0.20,0.37,-0.163,0.0,0.60,0.76|bones:lowerarm_l+hand_l,0.3|under:radial,lowerarm_l>hand_l;`
`bark_shin_l=limb:calf_l>foot_l,0.08,0.95,0.098|under:radial,calf_l>foot_l;` (`bark_shin_r` the same).
The sapwood under a plate is grain and veins in the rest coordinate (UV2), glowing faintly along the veins: a flat
amber fill read as paint.

Left on him: the uproot lifts both arms overhead and back, and his great bark shoulders go with them: his chest
stretches into one smooth V between them (linear skinning; the modelled body's narrow shoulders hid it; moving the
shoulder mass onto the collarbones or capping the chest's arm weights changed nothing seen). The roots' end is a cut
log's face, not a fray. A few flat facets on the outside of the left shin above the foot, where the column was parted
from it (seen when the roots swing away). His face is softer than the sheet's (a 15,000-triangle bust; about 4,200
kept). Broad smooth bark faces high on his back catch the sun as pale patches (they are painted so from the back
panel; capping the unpainted texels' brightness changed nothing there).

### The Ogre King (`ogre_king_own.glb`)

One skin, the Stormcaller's kind, dry. Body `ogre_king_titan_v02` (seed 8101, as v01) on his own skeleton (`--rig
assets/creatures/ogre_king.glb --rig-body ogre_king`), head `ogre_king_head_v01` (seed 8102, four close crops).
`OgreKingModel._wear_own_body` wears it under `storm_body.gdshader` (`paint_gain 0.8`, a faint sheen, no storm). His five
trophies are cut from the skin under the game's own names, so `TrophyDisplay`, cracking and breaking work as before:
the cart wheel on each shoulder, the keg across his back, the cracked bronze bell he wears over chest and belly (all
from the body), and the plank crown (from the head). The chain belt is drawn by the skin (`WORN_IN_OWN_BODY`); the ram
in his right hand stays the game's (the sheet draws him empty-handed).

What he needed:
- **His height without the crown** (`--scale-top 0.90`): the generated crown is filled to near its top and stands
  taller than the modelled one; scaled to its tip, his brow band sat low.
- **Arms clear of his flanks** (body v02): v01 was generated from the sheet, where his arms hang against his belly,
  so his upper arms were one hull with his flanks and a raised arm dragged a curtain of hide off his side (below). v02
  is generated from front and back panels redrawn with his arms held away from his body
  (`assets/inbox/ogre_king_spread_{front,back}.png`, the sheet's own sides), and the curtain is gone in every clip.
  `--arm-tube` is off for it (`--arm-tube none` turns it off from the command line): it kept the generated fingers out
  of the arm, and they hung under the rig's hands as prongs.
- *(v01 only)* **Arms held to their own line** (`--arm-tube 1.15,0.3`): a fat figure whose arms hang against his belly is one hull
  there (true sections with `bust_cuts.py`), and bone heat gave the bell and his belly to his arms; an arm's weights are
  kept within 1.15 - 1.45 of its girth (read on its free outer side) round the shoulder - elbow - wrist - fingertip line,
  and what lies further out gives its arm share to the trunk's weights of the nearest skin that has none.
- **Hands of his own skin** (`--hand-paint uv --hand-tone warm`): one tone gave dark gloves ("cool": the crevices of his
  paint) or smooth pink plastic ("warm"); the forearm's paint through the hands' UVs reads as his wrinkled hide. The tone
  is still used for the bare skin under a broken trophy: "cool" made those patches dark brown sheets.
- **His head**: the bust is sized by its height (`--head-tall 0.27`: crown tip to chin is a quarter of the figure on the
  sheet, 0.27 of the modelled height after `--scale-top`); set by its crown's breadth it came out two thirds as big and
  sat on the body's own face. The straps and wheels beside its face are on the body already, so below 0.50 of the bust
  only a column is kept (`--shoulder-at 0.50 --bust-column 0.24,-0.07,0.44`, chin `--neck-at 0.82`); that column reaches
  far back (0.37 behind the middle), as the back of his skull does - a shallower one left the back of his head open.
  The body's own neck is kept (`--body-neck keep`).
- **`--spare-plates trophy_wheel_l,trophy_wheel_r`** (new): the old head is cut away with all that is joined to it
  above the chin, and the generator had joined the wheels' inner arcs to his crown: they went with it and the wheels
  were open rings. What lies in the named plates' boxes is now never cut as the old head.
- **The crown**: all of the head's mesh above a level cut at 0.968 (the band's lower edge is at 0.975 in front, 0.96
  behind; lower would take his brow), the bare skull under it a dome (`under:dome,0.008`).

Command: `blender -b -P tools/titans/fit_body.py -- --body <ogre_king_titan_v02.glb> --albedo <albedo_from_reference.png> --head <ogre_king_head_v01.glb> --head-albedo <the bust's albedo_from_reference.png> --head-paint keep --kilt none --texture 2048 --grip ram --scale-top 0.90 --hand-paint uv --hand-tone warm --head-texture 1024 --head-tall 0.27 --neck-at 0.82 --shoulder-at 0.50 --bust-column 0.24,-0.07,0.44 --neck-keep 0.2 --head-reach 0.75 --body-neck keep --rim-tuck 0.015 --head-forward auto --spare-plates trophy_wheel_l,trophy_wheel_r --plates "<his spec>" --rig assets/creatures/ogre_king.glb --rig-body ogre_king --name ogre_king_own --out-dir <dir> --check-dir <dir>`
(the asset pipeline's `tools/titan_try.ps1 -Titan ogre_king -Tag <t>` holds it; final try `o29`)

His spec: `trophy_wheel_l=box:0.07,0.42,-0.24,0.14,0.755,0.98|except:neck_01+head,0.5|under:dome,0.02;` (`_r` mirrored)
`trophy_keg=box:-0.17,0.155,0.0,0.15,0.52,0.70|except:upperarm_l+upperarm_r+lowerarm_l+lowerarm_r,0.5|under:membrane;`
`trophy_bell=box:-0.24,0.24,-0.34,-0.04,0.46,0.74|except:upperarm_l+upperarm_r+lowerarm_l+lowerarm_r,0.5|under:membrane;`
`trophy_crown=box:-0.17,0.18,-0.27,0.03,0.968,1.15|level:0.968|margin:0|under:dome,0.008|tone:near|on:head`.
v02's wheels hang lower and further out (to 0.76 and 0.40); under them a dome: a membrane climbed to a thin fin beside
his head where the wheels met his neck, seen as a hole from behind (one-sided), laid on the modelled shoulders
(`under:old`) it was lumpy, radial kept the spokes' outline. Broken, his shoulders are big round mounds.

Tried and dropped: **parting the arms from the flanks** (`--arm-part k,cut[,t0,t1]`, kept in `fit_body.py`, off by
default; `part_and_close()` now serves it and the Rootwarden's trail). It finds each forearm by the gap in the outline
level by level, gives the arm the faces within k of its own girth, splits the mesh along the line where arm and trunk
meet above `cut` and closes both openings with a zipper fill to a middle line. No curtain under a raised arm, but his
hands rest on his hips: the parting bit into them, and the caps showed as shards and flat patches on his chest.

Left on him (v01 had a curtain of hide under a raised arm: fixed by body v02, above): the bare skin under a broken
bell or keg is a smooth patch in his skin's tone, and under the wheels a round mound; the hands' paint is streaked along the
thumb close up; a row of the crown's studs stays on his nape when the crown is gone.

### Stoneback (`stoneback_own.glb`)

One skin, the Stormcaller's kind, dry. Body `stoneback_titan_v01` (seed 8201) on his own skeleton (`--rig
assets/creatures/stoneback.glb --rig-body stoneback`), head `stoneback_head_v01` (seed 8202, four close crops).
Stoneback has no model script: `StonebackRig` is his model, and `StonebackRig._wear_own_body` wears the skin under
`storm_body.gdshader` (`paint_gain 0.7`, no storm). His eight stone plates are cut from the skin under the game's own
names (`plate_back`, `plate_shoulder_l/r`, `plate_forearm_l/r`, `plate_shin_l/r` from the body, `plate_brow` from the
head), so cracking and breaking work as before. The shackles at wrists and ankles are drawn by the skin
(`WORN_IN_OWN_BODY`); the club and the boulder stay the game's.

What he needed:
- **`--own-hands _l`** (new): the free left hand is the generated one, big and open with its shackle's chain as the
  sheet draws it; the club hand is the rig's own, made for the haft (the generated fist, bent to the club, closed 1.5 m
  above it). The rig hand is held to 1.3 times its size (`--hand-scale-max 1.3`; at 1.6 the thumb was a horn) and wears
  one warm skin tone: `--hand-paint uv` paints it from the forearm above, and his forearm there is stone bracer and
  iron shackle (a pale stone fist with a dark iron thumb).
- **`under:old[,d]`** (new in `plates.py`): the bare skin under the heap on his back and shoulders is laid onto the
  MODELLED body's own back and shoulders (`fit_body.py` passes the old body; its head and neck are left out), drawn in
  over `d` of the height (0.08) from where the plate meets bare skin. Skin drawn from the rim (`membrane`) under stone
  this big was a hump like a cape.
- **The back first**: the slab's box takes all of the heap behind his head's line; each shoulder's box reaches behind it
  for the caps over his deltoids, which the arms carry (left on him, they hung from the slab's ends once it broke).
- **The shins end in straight rims** (`level:0.172,0.325 margin:0`) on the ankle's shackle and under the knee.
- **His head** (tries s10 - s23). The bust is mostly the heap and the shoulder stones the body already wears, so only
  a column round head, hair and beard is kept (`--shoulder-at 0.05 --bust-column 0.19,-0.29,0.28`, read off true
  level and upright sections of the bust). Sized by the top of its domed brow stone (the "horned" sizing) the bust was
  half his size: `--head-tall 0.094` says the sheet's top-to-chin outright. The column's front must reach his nose and
  beard (at -0.515 they were cut away). The bust stands 0.9 m before the old skull, so nothing behind its column is cut
  as old head (`--keep-behind 0`; the opening is closed by a fan). The body's own round chin stood just under the cut,
  in front of the bust's throat, and showed as a second chin under the new beard: **`--cover-from 0`** (new) cuts what
  the column covers from the bust's lowest point up, and the bust's tucked throat shows there.
  `--body-neck funnel` was tried: it pulled his shoulder stones into a fan and kept the chin.
  The head's paint: his stones are the crops' backdrop grey, so a colour matte set the panels a head off; the pipeline's
  `ref_project.py --matte rembg --head-top 0.12,0.45` (the generator's own cut-out, u2net on the CPU) lines them up.
- **The brow stone is cut from the head** along its lower rim (`level:0.962 margin:0`), a round skull under it
  (`under:dome,0.008`).
- **The slab takes the old skull behind the new head too** (no `neck_01+head` in its `except`): kept out as head,
  that piece stayed when the slab broke and held the bare back up to his crown like a hood.
- **The back of his head** (tries s24 - s27). The generated head is a face shell OPEN behind: the heap closed it. So once
  the stones broke, the bare skin under the slab and the shoulders hung from the shell's edges up to his crown, a hood.
  Two things together close it: the slab's second box (`-0.095,0.095,-0.125,0.26,0.875,1.03`) takes the old body's
  skull shell inside the head, so nothing is left to pin the bare skin up, and **`skull:cx,cy,cz,rx,ry,rz`** (new in
  `plates.py`; shares of height, the egg's middle and radii) lays the bare skin that comes in nearer the back of his
  skull than the old body onto that egg. Either alone failed: the shell taken without `skull:` left the head hollow from
  behind; `skull:` alone kept the hood's top. The box's foot at 0.853 took throat skin (a ragged collar under the beard).
  His egg is `0.004,-0.085,0.91,0.068,0.075,0.07`, read off the fitted head (face shell x -0.056 .. 0.064, front -0.175,
  chin 0.849, brow dome to 0.99).

Command: `blender -b -P tools/titans/fit_body.py -- --body <stoneback_titan_v01.glb> --albedo <albedo_from_reference.png> --head <stoneback_head_v01.glb> --head-albedo <the bust's albedo_from_reference.png> --head-paint keep --kilt none --texture 2048 --slabs none --grip club --own-hands _l --hand-scale-max 1.3 --hand-tone warm --head-texture 1024 --neck-at 0.32 --shoulder-at 0.05 --bust-column 0.19,-0.29,0.28 --neck-keep 0.45 --head-reach 0.75 --body-neck keep --rim-tuck 0.015 --head-forward auto --spare-plates plate_back,plate_shoulder_l,plate_shoulder_r --keep-behind 0 --head-tall 0.094 --cover-from 0 --plates "<his spec>" --rig assets/creatures/stoneback.glb --rig-body stoneback --name stoneback_own --out-dir <dir> --check-dir <dir>`
(the asset pipeline's `tools/titan_try.ps1 -Titan stoneback -Tag <t>` holds it; final try `s27`)

His spec (`<skull>` = `0.004,-0.085,0.91,0.068,0.075,0.07`):
`plate_back=box:-0.33,0.33,-0.02,0.26,0.785,1.03/-0.095,0.095,-0.125,0.26,0.875,1.03|except:upperarm_l+upperarm_r,0.5|under:old|skull:<skull>;`
`plate_shoulder_l=box:0.06,0.37,-0.22,0.26,0.795,0.99|except:neck_01+head,0.5|under:old|skull:<skull>;` (`_r` mirrored)
`plate_forearm_l=limb:lowerarm_l>hand_l,0.02,1.02,0.12|bones:lowerarm_l+hand_l,0.3|under:radial,lowerarm_l>hand_l;` (`_r` mirrored)
`plate_shin_l=box:0.0,0.26,-0.20,0.12,0.172,0.325|level:0.172,0.325|margin:0|bones:calf_l+foot_l,0.4|under:radial,calf_l>foot_l;` (`_r` mirrored)
`plate_brow=box:-0.07,0.08,-0.20,-0.03,0.962,1.05|level:0.962|margin:0|under:dome,0.008|tone:near|on:head`.

Tried and dropped: `--hands bend` for both hands (the generated right fist closed 1.5 m off the haft); `under:old,0.03`
for the heap (the bare back barely lower, with dark shards).

Left on him: once the back slab and shoulder stones are broken, the bare back and nape are one plain sheet in his skin's
tone (no muscle or stone detail); the sheet's lit ledge between the two
back slabs is painted as a white streak; a dark wisp of hair at the right side of his neck; when he bows deeply (reel)
the flat fan behind his head and a dark shadow painted on the slab show; the face is soft up close (3,600 of the bust's
triangles are kept).

### The Worldbreaker (`worldbreaker_own.glb`)

One skin, the Stormcaller's kind, dry. Body `worldbreaker_titan_v01` (seed 8301) on his own skeleton (`--rig
assets/creatures/worldbreaker.glb --rig-body worldbreaker`: the Stormcaller's 23 bones and the people's 30 finger bones,
modelled in the Stormcaller's 34 m frame and scaled to 80 m in the world). `WorldbreakerModel._wear_own_body` wears it
under `storm_body.gdshader` (`paint_gain 0.7`, no storm; his wrath burns in the skin's darkest seams: the new `wrath`,
`life`, `wrath_glow`, `wrath_color` uniforms of `storm_body.gdshaderinc`, driven by `set_wrath` / `set_life` as the
modelled hide was). His plates are cut from the skin under the record's own names: `breaststone`, `mantle_l/r`,
`shackle_l/r` from the body, `crown` from the head (the bust's spiked crest and both horns; bare skull under it,
`under_crown_of_head`). His heart, the rift round it and its light are the game's own, made in code
where they always were.

What he needed:
- **`--bands none`**: `fit_body.py` reads `<rig>_orm.png` as the Stormcaller's palette bands to tell the old body's skin
  from its gear; his `worldbreaker_orm.png` is a real roughness / metal map, and read as bands nine tenths of his old hands
  were "not skin" - the new hands came out as stumps with flakes of the old wrist round them.
- **His hands are the rig's own** (the fingers close round boulders and the chain by code, so their weights must stay),
  held to 1.3 times their size (`--hand-scale-max 1.3`: the new wrists are his manacles, twice the old wrist; 1.6 made
  mitts) and in one slate tone (`--hand-paint tone --hand-tone cool`; the shader mottles it). `--hand-paint uv` gave each
  face its own patch of stone: a mosaic of facets up close. The warm tone read as pale flesh.
- **`--scale-top 0.93`**: the fit makes the figure's top as tall as the old body's top, and the old body's crown stands far
  above the tips of the new horns: at 1.0 his shoulders and chest came out 7 % low. (`k` is the share of the figure that
  is as tall as the old body: below 1 makes him taller.)
- **The breaststone's socket.** His heart is made in code at the manifest's `heart_at` (0.25, 24.85, 3.37), inside the
  fight's heart hurtbox, which ends at z 3.5 - a metre behind the new chest's surface. `under:old` alone left a shallow dish
  at 4.4 m (the old body's hollow there is two faces of the coarse under across), so the heart sat behind solid skin when
  the stone broke. **`pit:x,z,r,y[,flat]`** (new in `plates.py`, with `under:old` or `under:membrane`) sinks the under-skin
  into a socket round (x, z) of radius r (shares of the height) down to y, with a flat floor over the inner `flat` share:
  the floor is at 3.15 m, 2.6 m across, and the heart's crystals break out of it. On `under:old` the slab's own side walls
  folded into dark facets (w14); on a membrane they do not (w15). `test_titan_bodies` measures it
  (`WorldbreakerModel._skin_before`). Moving the heart forward to the skin instead broke the fight's own test: the heart
  must stay inside its hurtbox.
- **`under:old,d,ray`** (new; not used on him): each point of the under-skin goes to where a ray back along its own normal
  meets the old body, not to the old body's nearest point (which slid onto the walls of a hollow). Tried on the mantles: 163
  folded faces, no better than the nearest point.
- **`--hand-scraps <share>`** (new in `fit_body.py`; not needed once `--bands none` was found): loose pieces of the rig's
  hands, as cut from the old body, smaller than this share of their faces are removed.
- The compare scene bares his heart (`set_heart_bare`) when his breaststone is broken, as the fight does.
- **His head is a bust**, `worldbreaker_head_v01` (seed 8302, from four close crops of the sheet), in place of the body's own
  small, soft one with a blank face: `WorldbreakerModel` wears it as `worldbreaker_own_head` with its own picture
  (`worldbreaker_own_head_albedo.png`; eyes lit by `paint_glow` where the vertex red allows). Read off `bust_cuts.py`: chin at
  0.62 of the bust from its top, the iron collar ring from 0.65 down, so `--neck-at 0.62 --shoulder-at 0.62`, and below the
  chin only a narrow column round the beard is kept (`--bust-column-low 0.66,0.15,-0.36,0.14`): the body keeps its own collar
  and the chain down his back (`--body-neck keep`). Sized by the sheet's horn tips to chin (`--head-tall 0.165`).
- **`--body-drop x0,x1,y0,y1,z0,z1[/...]`** (new in `fit_body.py`): the body's vertices in a box (shares of the height, the
  plates' frame) are cut. A flap of the old head's horn root, joined to his collar (so neither the head cut nor the scrap
  removal took it), stood out beside his left temple. `--head-reach` and `--scrap-below` did not touch it.
- **`--head-ratio r`** (new in `fit_body.py`): the bust is thinned to r of its faces as it is read (collapse decimation)
  with the face's front held. His budget (45,000 triangles, `docs/systems/F3.md`) counts every mesh drawn, the bare skin
  waiting under each plate too, so a plate cut from the head counts twice. The whole bust put him at 47,567; at 0.6 he is
  43,072 and the face looks the same. Thinned evenly, the beard's paint ran into a pale wedge; the decimation's vertex group
  must be INVERTED (an edge's cost grows with 2 minus its two weights, so weight 1 is what gives faces: not inverted, the
  face went and the horns stayed).
- **His head's paint**: `ref_project.py --matte rembg` (grey stone on the sheet's grey backdrop: the colour matte lost the
  horns' edges), then the asset pipeline's `tools/paint_clean_hue.py` (strongly red texels above the chin take the median of
  the texels round them: the panels laid a fleck of the collar's rust under one eye; most of it went). The rest went with
  `tools/paint_clean_near.py --radius 0.035 --margin 12 --zmin 0.3 --keep 0.2` (try `w38`): it finds the eyes by their
  blue on the bust's front and cleans only faintly red texels round them, AND the red texels in the padding round those
  UV islands (texels on no face): the game's mipmaps blended that padding back in as an orange line under each eye.
- **The crown** (`plates.py`): the crest is a box only +-0.042 of his height wide (the skull is that narrow at the temples),
  each horn its own box, the horns' lower boxes short in depth so they do not take the brow. **`under:dome,d[,low]`**: `d`
  lowers the dome's middle by d x h (0.04 = a flat cap; 0.008 gave a tall egg, and wide horn boxes, whose rims reach far
  out, a mushroom); `low` (new) sizes each direction by its farthest rim point, not the mean (no change seen on him).
  **`tone:near,k`** (new `k`): the bare skull takes the near skin's tone times k (0.7; at 1.0 it read pale as plaster).
Command: `blender -b -P tools/titans/fit_body.py -- --body <worldbreaker_titan_v01.glb> --albedo <albedo_from_reference.png> --head <worldbreaker_head_v01.glb> --head-albedo <its albedo_from_reference.png> --head-paint keep --head-texture 1024 --neck-at 0.62 --shoulder-at 0.62 --bust-column 0.25,-0.12,0.40 --bust-column-low 0.66,0.15,-0.36,0.14 --neck-keep 0.45 --head-reach 0.75 --body-neck keep --rim-tuck 0.015 --head-forward auto --head-tall 0.165 --body-drop 0.052,0.13,-0.11,0.07,0.928,0.975 --head-ratio 0.6 --kilt none --texture 2048 --slabs none --hand-paint tone --hand-tone cool --bands none --hand-scale-max 1.3 --scale-top 0.93 --plates "<his spec>" --rig assets/creatures/worldbreaker.glb --rig-body worldbreaker --name worldbreaker_own --out-dir <dir> --check-dir <dir>`
(the asset pipeline's `tools/titan_try.ps1 -Titan worldbreaker -Tag <t>` holds it; final try `w38`)

His spec: `breaststone=box:-0.11,0.11,-0.22,-0.115,0.745,0.79/-0.095,0.095,-0.22,-0.115,0.705,0.745/-0.07,0.07,-0.22,-0.115,0.68,0.705/-0.04,0.04,-0.22,-0.115,0.655,0.68|under:membrane|pit:0.0073,0.7181,0.075,-0.091,0.35;`
(a diamond narrowing downward: stacked boxes)
`mantle_l=box:0.12,0.36,-0.24,0.18,0.755,0.93|under:old;` (`_r` mirrored)
`shackle_l=box:0.035,0.17,-0.11,0.10,0.083,0.13/0.15,0.205,-0.11,0.10,0.045,0.13|under:radial,calf_l>foot_l;` (`_r` mirrored; the
second box is the chain hanging at the fetter's side)
`crown=box:-0.042,0.042,-0.30,0.30,0.978,1.12/0.042,0.16,-0.30,0.30,0.975,1.12/-0.16,-0.042,-0.30,0.30,0.975,1.12/0.058,0.16,-0.16,-0.02,0.935,0.975/-0.16,-0.058,-0.16,-0.02,0.935,0.975|level:0.978|margin:0|under:dome,0.04,low|tone:near,0.7|on:head`
(the crest, each horn, each horn's root)

Left on him: the bare skin under the broken mantles is a smooth cape over his shoulders; a few small folds at the lower
point of the breaststone's socket; bare skin is plain stone (no veins of its own); a dark square with a
seam on the beard's left (paint); a flat brow shelf on the bare skull when the crown is gone; the face is softer than
the sheet's.