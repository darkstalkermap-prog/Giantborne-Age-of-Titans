# ARM1 — no skin through the armour

The owner's report: "I can see the calves of the leg through the armor." Built on `pkg/arm1` from `311359e`. No
change under `assets/creatures/`, no change to the giant's body (`assets/giant/giant.glb`) and no armour mesh changed:
the fix is in the dressing rule, the giant's skin shader and a new presentation class.

## Root causes

1. **Greaves that wore no greave (the calves in the report).** `Armour.dress` applies a look's `clears` (the
   cosmetic slots a piece empties of the creator's clothes) before its garments, and it marked every cleared slot as
   *taken*. The Bonewright Greaves (`garment.bone_greaves` in `shins` plus `garment.bone_boots`, clearing `shins`) and
   the Plate Greaves (`forged_greaves` in `shins` plus `forged_boots`) therefore dropped their own shin garment and
   drew only the boots: bare calves above the boots in every pose and build. Now a slot a piece clears is cleared of
   everyone else's garments only; the piece's own garments in it are still worn.
2. **Skin through the shells in motion.** The skin under a piece was hidden by a fixed region mask (`hidden_regions`,
   shrinking whole regions 3 cm) for the plates' declared `sinks` and the garments' `covers` only. The wardrobe's
   glTF parts (the set pieces, the HUNT1 trophies) declared nothing, so nothing sank under them, and a region mask is
   all or nothing: a region a piece only half covers could not sink without opening a gap at the piece's edge. Where
   the body's skinning swells past a tight shell (a calf in the run's stride, the belly in the crouch, the chest under
   a tunic leaning in the run) the skin came through.

## What changed

- `scripts/progression/armour.gd`: `dress` keeps a cleared slot's own garments (above).
- `scripts/presentation/skin_cover.gd` (new, `SkinCover`): for the look on the giant, which body vertices each worn
  piece really covers and how deep to sink each. Per piece (index meshes of the garment, armour and accessory
  categories, and every worn wardrobe part) and per body vertex sharing a bone with it, a ray along the vertex normal
  (5 cm in, 9 cm out) against the piece's triangles decides covered at rest; the hit is then followed through a set of
  poses from the giant's own clip library (the stand, both steps of the walk and the run, the sprint, the landing
  crouch, three moments of the stomp, the jump in the air, the brace, the roar), the vertex and the hit point both
  skinned on the CPU, so a vertex the piece slides off in some pose is not covered. The sink is what the worst pose
  needs to stay 3 cm under the piece, capped (12 cm and 40 % of the body's local thickness), and it fades in over
  the 3 cm inside the covered patch's rim (the rim vertices sink at most 3 cm and only at the edge's own depth), so
  no gap opens at a piece's edge. Vertices welded across the three body meshes share one value (no seam opens). The
  result is a 256-wide R8 texture per body mesh, cached per look (by the worn pieces' meshes), rebuilt when the
  equipment, the creator look or the materials change; a first-seen look costs about 0.1-0.3 s once.
- `assets/shaders/giant_skin.gdshader`: the vertex shader sinks each vertex by the larger of the old region sink and
  its own `cover_tex` texel (`texelFetch` by `VERTEX_ID`), times `cover_max_m`. Works in Compatibility (GLSL ES 3.0
  `gl_VertexID`) and Forward+ (`gl_VertexIndex`); with nothing worn a 1x1 black texture is bound and `cover_width` is
  0.
- `scripts/presentation/giant_look.gd`: `apply` hands the shown pieces to `SkinCover.apply`; `build_materials` drops
  the cached cover so fresh materials take it again; `skin_hiding` (static, on) lets the probe draw the before.

No Settings toggle: this is a correctness fix with no cost after the first wear of a look, and off would only show
skin through armour.

## Measured (`tests/support/armour_skin_probe.tscn`)

Native, Xvfb, Compatibility (opengl3 on llvmpipe), 256 x 256 per frame. For each piece, pose, build and camera: the
piece alone (its silhouette), the whole look with the slot's skin regions pure green, and the same with the skin
pushed 4 cm away from the camera; green in the second frame but not the third, inside the silhouette, is skin less
than 4 cm in front of the piece's surface: skin through it. Pairs (greaves, bracers, pauldrons) are measured one half
of the giant at a time.

All 71 non-trinket pieces, poses idle, walk, run, crouch, stomp, jump, the fullest build (brawn and girth 1), cameras
front-left and behind-right; before = this branch's dressing with the skin hiding off, after = this branch. Skin
pixels through the pieces, summed per slot (silhouette pixels in brackets), and the worst single frame:

| slot      | pieces | before | after | worst frame before -> after |
|-----------|-------:|-------:|------:|-----------------------------|
| legs      | 13 (2.75 M) | 1,036 | 629 | 52 -> 35 |
| chest     | 12 (2.27 M) | 3,680 | 112 | 613 -> 48 |
| waist     | 12 (1.13 M) | 1,011 | 509 | 87 -> 104 |
| arms      | 16 (0.50 M) | 249 | 141 | 28 -> 20 |
| shoulders | 9 (0.77 M)  | 893 | 861 | 63 -> 62 |
| head      | 9 (0.72 M)  | 2,509 | 2,253 | 163 -> 151 |

Before the dressing fix the Bonewright and Plate Greaves drew no shin piece at all, so the probe (which measures
inside the piece's silhouette) could not count their bare calves; `tests/unit/test_armour_rules.gd` holds that and
the stills below show it.

What remains is not skin through a shell: the gap between the iron greaves and their sabatons at the ankle (the
greave's own shape), the face seen through a helm's opening in front of the helm's far inside, the shoulder and neck
seen past a pauldron's rim, and, for the belts and girdles in the crouch, the belly above the belt now sitting a
little deeper behind the belt's top edge (counted because it is within 4 cm of the belt's inside; the renders before
and after look the same).

Stills (the calves from behind-right at 512 px; before = `311359e` dressing with the hiding off): the Bonewright and
Plate Greaves show bare calves over their boots in the run, the crouch and the stomp before, covered after; the iron
greaves and the tanner's boots look the same before and after.

## Tests

- `tests/unit/test_armour_rules.gd`: `test_a_piece_worn_alone_wears_all_its_garments` (every piece worn alone wears
  every garment of its look in its slot; fails on the old dressing).
- `tests/slow/test_skin_cover.gd` (new): every piece sinks the skin of the regions it covers and none far from it
  (a greave the shins, never the arms or the head), the rim stays shallow and welded vertices agree, the sinks follow
  what is worn (boots on and off, the same look keeps its texture, rebuilt materials take the sinks again).
- `tests/gate/test_armour_skin.gd` (new, gate tier, about 5 minutes): the probe on every non-trinket piece (stand,
  run, crouch, stomp; front-left and behind-right; the fullest build); per piece at most 1.1 % of the silhouette and
  180 px in a frame (legs: 0.045 % and 45 px; measured after 0.032 % and 35 px, before 0.052 % and 52 px).

## Known limits

- Forward+ cannot be drawn under Xvfb here (no Vulkan device); the shader path is the same built-ins, measured in
  Compatibility only.
- The sink is the worst case over the sampled poses, so skin under a piece also sinks in poses that would not need
  it (invisible: it is under the piece). A pose far from the sampled ones (a ragdoll) may still push skin through.
- The body's natural folds and the pieces' own openings (ankles, faces, armholes) are left as they are.
