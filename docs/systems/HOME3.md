# HOME3 — A bigger castle, and the titans' heads as trophies

A package on `pkg/home3` from `0ebc294`. The owner asked for two things: "Cloud Castle needs to be bigger, and the
trophies should be Titans Heads". A full-grown giant (stage 10, 42.7 m) barely fitted through the old gate, and his
camera was squeezed against the walls. The trophies were relics floating over posts. HOME3 builds the castle 1.8 times
as big and mounts each slain titan's own head in the hall, like a hunter's trophy at giant scale.
No file under `assets/creatures/` was touched (they are only read). No world chunk was rebuilt. Old saves load as
before.

## 1. What the player sees

**A castle built for a full-grown giant.** The hall is 270 m long and 130 m wide (it was 150 x 72 m). The columns
stand about 85 m tall (about 50 m before), the walls, gate, dais, table, harp, nest, horn, creepers, lights, light
shafts, cloud bank and mist all grew with it. The stone's blocks and flags grew too, so the courses still match the
stepped walls. The castle grows from the middle of its west rim, so the beanstalk still arrives at the gate. The ring
of cumulus banks round the home moved out to 380-1400 m to stay clear of it.

**Room for the camera.** At the arrival spot a stage-10 giant's camera arm now reaches its full 52.5 m (before: 31.6 m,
squeezed by the gate). The head stays in view on arrival and in the nave at every stage.

**The hall grew with it.** The plinths are 1.45 times HOME2's: their gilt tops are 28.6 m up, at a full-grown giant's
chest. The standards are 79 m tall and the banners 18 x 49 m. The hearth is 1.25 times its old size and stands by the
gate, south of the arrival. The ring of the way down lies outside the gate.

**Each slain titan's head, mounted.** On each plinth of a slain titan stands his own head, 15 to 18 m from the neck to
the crown, with no blood. The head is turned down the nave toward the gate, so it greets the giant as he comes in.
It is mounted like a hunter's trophy:
- at the back of the plinth's top, a heavy carved board shaped like an arch: a gilt edge, a face of dark stone, a field
  in the titan's own colour (ember orange for the Cinder, ice blue for the Frostbound, storm blue for the Stormcaller,
  moss green for the Rootwarden, royal purple for the Worldbreaker, and so on) and a small gilt sun above his crown;
- the neck sits in a gilt-bronze collar with gilt bands, which hides the cut;
- the collar sits on a bronze post and is held by a bronze bracket from the board; where the head reaches out past
  the plinth's edge, a dressed-stone shelf on a stepped corbel carries the post.

**The Worldbreaker at the head of the hall.** The last and greatest titan's plinth stands behind the kings' stone table
on the dais (it stood beside the table, where his great horns crowded the north row's last plinth). His head rises
over the table and looks down the whole nave toward the gate. The kings' carving behind him is his board, flanked by
his two royal purple banners; his relic block stands on the plinth's north side.

**Lit like a treasure.** Each head is drawn with `home_trophy.gdshader`: the titan's own painted picture, a warm key
light on the face from above and in front, and a rim of light on the edges so the outline stands out against the
board and the evening sky. The eyes and other parts in the titan's own element colour glow softly (the Cinder's
embers, the Stormcaller's pale storm-light, the Worldbreaker's blue eyes). The gods' shaft of light falls on each
shown head. All of this is static (shader and mesh); nothing turns.

**A titan still to hunt.** His plinth carries the board and an empty collar, and over it a dim, see-through blue
silhouette of his head. The plaque reads "?" and "Still out there".

**The relic stays wearable.** The relic each titan left (TitanTrophy, still "Keep loot after eating") stands small on a
gilt-topped block at the plinth's foot while the giant does not wear it. The plaque's second line reads "Slain" and the
relic's name, or "Slain / you wear his relic" while he wears it. Wearing it takes it off the block; the head stays.

**The arrival moment.** The first time he comes home after slaying a titan, that head flares: a burst of gold light,
a gilt ring running out over the plinth, the harp's chord, and the head drops onto its collar from a little above it
and settles with a small bounce. Several new heads flare one after another, 0.7 s apart, once each. A relic put back
on its block flares too (without the drop).

## 2. How it works

**The scale.** `JackPlaces` keeps J1's castle plan (all its castle points are plan points) and adds
`CASTLE_SCALE = 1.8` and `CASTLE_ANCHOR` (the west rim's middle). `castle_point()` maps a plan point to the world,
`castle_at()` also scales a height, and `castle_plan()` maps back. `CloudCastle` still builds from its plan and passes
every vertex, collision shape, prop, light, shaft and cloud through `S()`. `castle_stone.gdshader` has a `stone_k`
uniform that scales its pattern. `HomeSite.at_home()` tests the plan bounds, and the carving and gift spots and
`in_castle` in `BeanstalkSite` scale their radii. `CASTLE_ARRIVE` stays at plan (32, 0, -4) (FIX2), which is now 54 m
inside the gate.

**The heads.** `tools/home3_heads.tscn` (a tool scene, never exported) builds each titan's model in its rest pose,
skins the head's meshes on the CPU (bind pose times bone pose, blend shapes included), and writes one plain
`ArrayMesh` per titan to `assets/home/heads/<titan>.res`, with LODs, one surface per picture. The head is stood
upright with the face toward +Z, the middle of the neck cut at the origin, and scaled so the crown stands
`HomeHeads.height_m()` over the cut (13.5 m plus 0.08 m per metre of the titan's height, up to 60 m). The metadata keeps
the titan, the kind ("head" or "statue"), the source file and its MD5, the collar's radius and the lowest point.

Run it again after a titan's model changes:

    tools/gd.sh --headless --path . res://tools/home3_heads.tscn [-- --only=titan.cinder --verbose]

`HomeHeads.SOURCES` says where each head comes from. If a head could not be cut out cleanly (too few triangles, or no
head and neck bones), the tool would save a statue of the whole titan in his rest pose instead, 1.25 times a head's
height, drawn in gilt bronze by the same shader (its `statue` switch), with the same silhouette when unslain. No
titan needed it.

**The hall.** `HomeHall` builds the plinths, boards, collars, posts, brackets, shelves, relic blocks, standards and
hearth into its one stone mesh (the castle's material with the hall fade, FIX2), so the mounts add no draw calls.
`_build_mount()` reads each head once to fit the board to it and to raise the head until nothing of it over the
plinth's top goes into the stone (a beard or braid hanging out in front may hang lower). `refresh()` adds a head
(`HomeHeads.make`) for each slain titan, a silhouette for each unslain one and a relic at the foot of each one not
worn. `flare(i)` adds the drop for a newly mounted head. `_process` runs only at home and only moves the fire.

## 3. Where each head came from

| Titan | Source | Result | Triangles |
| --- | --- | --- | --- |
| Stoneback | `StonebackRig`, its own head mesh (`stoneback_own.glb`) | head | 3967 |
| Ogre King | `OgreKingModel`, own head with his crown (`ogre_king_own.glb`) | head | 6647 |
| Rootwarden | `RootwardenModel`, own head with antlers (`rootwarden_own.glb`) | head | 4240 |
| Bastion | `BastionModel`, own head with his castle helm (`bastion_own.glb`) | head | 4709 |
| Frostbound | `FrostboundModel`, own head with his ice crown (`frostbound_own.glb`) | head | 6980 |
| Orrik the Fetterer | the giant model with `appearance_preset.npc_orrik`, cut at the neck by bone weights (head, eyes, hair, beard, beads, horned helm); his braid's end left off | head | about 20000 (6 surfaces, the giant's own materials) |
| Stormcaller | `StormcallerModel`, own head with his crown (`stormcaller_own.glb`) | head | 6129 |
| Cinder | `CinderModel`, head with horns (`cinder.glb`) | head | 9922 |
| Hollow | `HollowModel`, head with the crowned helm (`hollow_own.glb`) | head | 1732 |
| Worldbreaker | `WorldbreakerModel`, own head with horns (`worldbreaker_own.glb`) | head | 6140 |

The monster titans' own head meshes are already busts (their own pictures, `*_own_head_albedo.png`), so they are
taken whole. Orrik is a giant built from the player's body, so his head is cut where the head bone stops carrying
the neck.

## 4. Cost

At the arrival spot at stage 10 (all titans but one slain): 679 draw calls (HOME2's hall: 655), 0.61 M primitives
(0.50 M). Heads use LODs. The mounts are part of the hall's one stone mesh. Heads do no per-frame work. The hall
builds in about 30 ms (natively), once per level load. The ten head files are 2.1 MB.

## 5. Tests

`tests/integration/test_home3.gd`: the castle and its hall are bigger; every titan has a head file from his own model
at its display height; a slain titan's head is mounted, facing the nave and turned toward the gate, and an unslain
one's silhouette is dim and see-through; the relic leaves its block when worn and the head stays; new heads flare
one after another and settle on their mounts; the camera is clear on arriving and in the nave at stages 1, 4, 7 and
10; a save made at home wakes him at home with the head on its plinth. `test_home2` and `test_late1` now count the
relics at the plinths' feet for wearing and putting back.

## 6. Known limits

- The heads are static (no slow turn): a turn would need per-frame work.
- The relic at the foot is small (about 4 m); the head is the trophy.
- The statue fallback is written but no titan uses it, so it has not been seen in the game.
