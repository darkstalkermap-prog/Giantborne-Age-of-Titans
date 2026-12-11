# TOWN1 — Towns that look lived in

A package on `pkg/town1` from `41ac19f`. Goal (owner): "try and make the towns look a bit better". Every town the
giant visits was looked at from his third-person view and from wider angles, before and after; the houses, greens,
fields, walls and the everyday clutter of a town were redrawn from one shared kit, and the chimneys smoke. All designs
are original; no textures were added. Nothing under `assets/creatures/` was touched. No save format change. One new
setting (**Chimney smoke in towns**, `chimney_smoke`, on).

## 1. The towns and what read poorly

| town | where | built by |
|---|---|---|
| Thornwick | the Valley (prologue) | `tools/builders/valley.gd` from `tools/data/valley_layout.json` |
| Millford | world (-380, 640), the first town after the prologue, under the cloud castle | world builder, `crownmarch.json` |
| Brannock | world (60, 450), the walled market town | world builder, `crownmarch.json` |
| Hollowmere | world (-640, -40), huts round a black pond | world builder, `greywood.json` |
| Skarn | world (440, -660), three giants' longhouses | world builder, `stonehold.json` |
| Harrok's Hall | world (-560, -720), one great longhouse | world builder, `stonehold.json` |
| Last Hearth | world (-214, -1272), the late camp | left as it is (already dense, C4) |

Before (stills `*_before.png`):

* **Houses were boxes.** A cottage was a smooth-shaded box (every part shared one smoothing group, so a box's
  faces blended into a pillow), a flat triangular prism for a roof with no eaves, a grey box for a chimney, one dark
  rectangle for a door and one for a window. Thornwick's were a plaster box and a thatch prism (MultiMesh).
* **Towns were empty.** Millford was seven houses spread over 120 m of bare grass with nothing between them: no
  well, stall, cart, fence, garden or washing line - nothing that says people live there. Brannock the same inside
  its walls; Skarn three plank boxes on sand; Harrok's Hall one box.
* **The green** was a bright, plastic-looking flat disc sitting on the crossroads, standing up out of a slope.
* **Fields** were flat painted strips that sank into slopes.
* **Brannock's walls** were one long pillow-shaded slab.
* **Skarn's and Harrok's longhouses** read as crates with green lids.

## 2. What changed

### 2.1 The town kit (`tools/world/kinds/_town_kit.gd`)

One kit draws every town's buildings and clutter as parts for the existing merged vertex-coloured meshes:

* **Looks** per town (`LOOKS`): Millford's warm limewash, golden thatch and dark oak framing with green shutters;
  Brannock's pale plaster under red tile and slate with blue and red shutters; Thornwick's rough daub and darker
  straw; a stone look (quoins, slate) for stone houses anywhere. Each house picks its wall, roof tint, shutters and
  door from its look by a seed (its id), so a street varies without any two towns looking alike.
* **A cottage** (`cottage(size, opts)`): a stone plinth, walls, a gable roof of two pitched slopes with eaves and
  overhanging verges over gables in the wall colour and a ridge; timber framing (corner posts, rails, braces, gable
  studs) or stone quoins; a stone chimney with a cap on the back slope; a door with lintel and step; shuttered
  windows with sills (flower boxes on some) front, back and in the gables; upper windows on tall houses; and by seed
  a lean-to with a woodpile, a bench, a water butt. Flat-shaded (`"flat"` on its parts: `WorldLayout.add_parts` now
  gives a flat part its own smoothing group), round parts stay smooth. Small round things (no bigger than
  `GEM_MAX`, 1.3 m: flower heads, window-box blooms, cabbages, a stall's goods) become `"gem"`s, a new
  `WorldLayout` shape: an octahedron of 8 faces instead of a sphere's 64 - the same from a giant's height.
  Thin things laid on a wall (a window's frame, pane and shutters, a framed house's timbers) are `"plate"`s,
  another new shape: a box without the back and bottom faces nobody sees (8 triangles, not 12).
* **Halls**: a giants' longhouse (stone footing, dark plank walls with posts, a turf roof with eaves, crossed horn
  beams at the gables, three smoke louvres, a porch, shield racks), a timber great hall (Edda's, Hollowmere's), a
  mill (waterwheel with spokes, sack hoist).
* **Items** (`item(style, at, yaw, rec)`): well, cart, hay, haystack, woodpile, washing line, garden, market stall,
  lantern post, bench, barrels, market cross, beehives, trough, signpost, hide rack, boat, net rack, shield rack,
  pen (dry stone or post-and-rail), flower bed, banner, sacks, and the line styles fence, dry-stone wall and bunting.

The kinds that draw houses use it: `breakable_site` (style house: the breakable houses keep their one Intact mesh,
their blocks, hurtboxes and broken state - the broken state gained a few fallen beams and stones), `house`
(cottage, stone), `hall` (longhouse, hall, mill; keep unchanged), `longhouse` (Skarn's breakable longhouses, burned
and rebuilt states unchanged), `stilt_hut` (Hollowmere: a turf gable roof with eaves, a smoke hood, a lit window, a
porch rail).

### 2.2 A town's life (`tools/world/kinds/town_life.gd`)

A new static element kind: one element per town, at its middle, lists its items (`at` offsets in metres, `yaw`,
`size`, `color`, `float` for boats on the water). It merges into its chunk's structures mesh like every static kind,
so a town's life costs no draw call of its own. Solid items (well, market cross, cart, stall, outbuilding cottages)
are navigation obstacles and stop the feet; the rest is dressing he walks over. Items sit on the ground under them.

* **Millford** (39 items): a well and stalls by the green, bunting over the street, lantern posts, gardens, beehives
  and a washing line behind the cottages, carts, hay, haystacks, a woodpile, fences, a post-and-rail sheep pen with a
  trough, three more cottages filling the gaps.
* **Brannock** (34): a market cross and more stalls on the market street, bunting across it, lanterns, barrels,
  carts, gardens, washing, banners at the gate, a well, more houses.
* **Hollowmere** (34): boats on the pond and drawn up on its bank, net racks, fish racks, woodpiles, hay, and a yard
  behind each hut (a garden, a washing line or a woodpile, flowers, lanterns).
* **Skarn** (21): a dry-stone wall (blocks of uneven height and shade under cap stones) round the steading, a stone sheep pen and trough, hide racks, woodpiles,
  haystacks, a well, banners, a cart.
* **Harrok's Hall** (11): a dry-stone yard wall, a stone pen, haystacks, a woodpile, a hide rack, banners.
* **Thornwick** (`valley_layout.json` "town_life", 37 items): a well, stalls, bunting, lanterns, a signpost,
  woodpiles, flower beds, gardens, fences, washing, beehives, hay, carts, a trough and a pen.

### 2.3 Greens, fields, walls

* **Green** (`green.gd`): no disc. A square of flagstones laid tile by tile, each tilted with the ground under it
  (Hollowmere's, `"floor": "grass"`, keeps the meadow's grass); weathered ring stones set unevenly; a maypole with ribbons, benches facing in,
  flower beds by the meeting stone (its solid unchanged).
* **Field** (`field.gd`): each strip is drills - low ridges that catch the light - in pieces of about 12 m, each tilted
  with the ground and a shade lighter or darker than its neighbours; furrow strips are ploughed soil.
* **Stone wall** (`wall.gd`, Brannock's and Aldmere's keep wall): a darker footing course and a string course under
  the crenels, flat-shaded. Brannock's gatehouse and the town stalls (`dressing`) flat-shaded.
* **Thornwick's palisade**: its walls keep their solids; the boxes are replaced by split stakes of uneven height with
  sharpened tops and two binding rails a face, in the village's town mesh.

### 2.4 Thornwick (`tools/builders/valley.gd`)

Its houses keep their solids (now not drawn) and are drawn by the kit's cottage (ridge along the longer side, as the
old roof), merged with the palisade and the town life into **one mesh** (`Visual/Town`, one surface, the world's
vertex-colour material) instead of the old per-house box and prism MultiMesh instances.

### 2.5 Chimney smoke (`ChimneySmoke`, setting `chimney_smoke`, on)

`tools/world/kinds/chimney_smoke.gd` (a scripted kind, one element per town with a radius and a share) gathers the
chimney tops of the houses round it (every house kind answers `chimneys(el, ctx)`: cottages' chimneys, a longhouse's
or a hall's middle louvre, a stilt hut's smoke hood) and builds **one** `CPUParticles3D` for the town
(`scripts/presentation/chimney_smoke.gd`): seven soft puffs a chimney, rising and drifting downwind, unshaded, no
shadows. One draw call a town. Thornwick has one too (`ChimneySmoke` in `village.tscn`). The setting (Advanced,
"Chimney smoke in towns") hides it; headless it never emits. A broken or burned house's chimney keeps its wisp (it
reads as the ruin smouldering).

## 3. Performance

Measured natively under Xvfb on llvmpipe (no GPU) at 640x360, `low` preset (the Web build's), standing in each town
(the giant on the edge looking in, and in the middle), 120 frames each, base `41ac19f` and this branch run back to
back on the same machine.

Base -> this branch (gems and plates); draw calls p50 / frame ms mean / primitives drawn:

| Town | View | Draw calls | Frame ms | Primitives |
|---|---|---|---|---|
| Millford | edge | 93 -> 94 | 166.4 -> 173.5 (+4 %) | 140k -> 180k |
| Millford | mid | 159 -> 161 | 187.3 -> 195.4 (+4 %) | 209k -> 245k |
| Brannock | edge | 208 -> 201 | 185.8 -> 198.6 (+7 %) | 227k -> 296k |
| Brannock | mid | 120 -> 129 | 194.8 -> 230.6 (+18 %) | 159k -> 216k |
| Hollowmere | edge | 115 -> 106 | 552.5 -> 420.4 (-24 %) | 673k -> 651k |
| Hollowmere | mid | 385 -> 378 | 414.5 -> 368.6 (-11 %) | 650k -> 627k |
| Skarn | edge | 144 -> 147 | 169.1 -> 181.6 (+7 %) | 167k -> 190k |
| Skarn | mid | 699 -> 702 | 212.0 -> 217.6 (+3 %) | 294k -> 317k |
| Harrok's Hall | edge | 88 -> 93 | 187.0 -> 199.9 (+7 %) | 156k -> 173k |
| Harrok's Hall | mid | 105 -> 112 | 178.3 -> 174.8 (-2 %) | 173k -> 193k |
| Thornwick | edge | 235 -> 236 | 188.6 -> 197.8 (+5 %) | 482k -> 543k |
| Thornwick | mid | 189 -> 190 | 173.5 -> 173.3 (0 %) | 508k -> 569k |

(Draw calls that move by more than one between runs - Brannock, Hollowmere - are townsfolk and creatures in view,
not the towns.) Run to run the frame times wander by about 10 %. On llvmpipe (a software rasteriser) the extra triangles cost
Millford about 4 % and Brannock 7-18 %; the smoke costs nothing measurable (on and off side by side gave the
same times). Static draw calls in the gate probe (low, with / without shadows): Millford 52->53 / 39->40, Brannock
59->60 / 37->38, Hollowmere 54->53 / 38->39, Skarn 44->47 / 32->34, Harrok's Hall 32->35 / 19->22, all within the
75 / 48 budgets. Static triangles at Millford went from about 5.7k to 27.5k after gems and plates (the structures
mesh 14.6k, the breakable houses 12.8k); Brannock's chunk holds 23.3k + 9.8k.

* Houses and life are static parts in the chunk's single structures mesh (or a breakable house's own one mesh), so
  they add triangles, not draw calls; the smoke adds one draw call a town.

## 4. Tests

* New `tests/integration/test_town1.gd`: a cottage is its seed, flat-shaded, its chimney above its ridge and the
  smoke at the chimney's cap; every item style has parts, the solid ones are solid; the five world towns have their
  life and nothing solid of it stands on a road or inside a house; the built town chunks and Thornwick carry one
  `ChimneySmoke` each with emission points and no shadow; Thornwick's town is one mesh of one surface; the setting
  defaults on and hides the smoke.
* No existing test's expectations changed.

## 5. Known limits

* The towns' chunks (`assets/world/chunks`, `structures`, `nav`, `scenes/world/chunks/*_0.tscn`, index, map,
  skyline) and `scenes/world/valley/village.tscn` are rebuilt outputs: after merging with another package that also
  rebuilt them, rebuild (`tools/build_scenes.tscn -- --only=world --chunks=c2_6,c4_5,c1_3,c5_1,c1_1,c6_4` and
  `--only=valley`).
* Last Hearth is unchanged (already the densest camp), as are the toll fort and Fort Aldmere (save its wall's courses).
* Streets are still the terrain's road mask (16 m surface cells) - no cobbles or paths between houses.
* Townsfolk are unchanged.
