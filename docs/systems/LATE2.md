# LATE2 — Feats beyond the rim, and life on the late roads

A package on `pkg/late2` from `6e8442b`. It follows the mid-game audit's decisions B ("feats in the act-two regions,
tuned for a big giant") and D ("the late regions have little small life to show his size"). The guide was the
owner's: *think of it as if you were the Giant sent down by the gods; what is fun to do as a Giant?* North of the rim
the giant is 24 to 43 m tall. So the new things are of a man's size: wagons he lifts in his arms, raiders who scatter
when he roars, traders who stop and cheer when he walks by. No file under `assets/creatures/` was touched.

## 1. Feats beyond the rim (decision B)

**Where.** Thirteen new sites in `GiantFeat.SITES["level.world"]`. Each has `"late": true`, `"stage": 7` and a
region name (`where`) for the Feats page.

| Region | Site | Kind | Notes |
|---|---|---|---|
| The Breach | `world.breach_wagons` | Wagon Carry (new) | wagons at the Breach's foot; the ring 80 m up the corridor |
| The Breach | `world.breach_patrols` | Roar Rout | patrols spread 2.2× along the corridor |
| The Breach | `world.breach_towers` | Boulder Toss | towers 2.4× tall, spread 1.5× |
| The Hoarfell | `world.hearth_camp` | Camp Stomp | west of Last Hearth |
| The Hoarfell | `world.grazing_towers` | Boulder Toss | on the high grazing south of the King's Track |
| The Hoarfell | `world.track_patrols` | Roar Rout | by the King's Track, spread 3× |
| The Hoarfell | `world.watch_camp` | Camp Stomp | on the Watch Path |
| The Ashfell | `world.ashbeck_wagons`, `world.ash_camp`, `world.ash_towers` | Wagon Carry, Camp Stomp, Boulder Toss | open once the Cinder titan falls (`boss.cinder.defeated`) |
| The Kingsward | `world.kingsward_wagons`, `world.kingsward_patrols`, `world.kingsward_towers` | Wagon Carry, Roar Rout, Boulder Toss | open once the Hollow titan falls (`boss.hollow.defeated`) |

The Ashfell and the Kingsward are titan arenas until their titan falls, so their feats wait for that flag. The sites
were picked from a height and slope map of the north chunks: each is flat enough for its layout, clear of every
encounter's activate radius and a short walk from a road. There is no Tree Toppler north of the rim: no trees grow
there (only heather, rocks and talus).

**Tuning for a big giant.**

- A late site's layout is spread out (`spread`) so that a 30 m giant has room to move between the pieces. Boulder Toss
  towers are 2.4× taller (`scale`), so Crag Hurl and Mountain Hurl have something worth hitting.
- Camp Stomp has a fourth size, the **warlord's hold** (`CAMP_TIERS[3]`, `LATE_CAMP_TIER`): from stage 8, 24 pieces
  (8 of them stone posts), 3.4× wider, par 34 s, 70 s. Only late sites use it. Older camps keep their three sizes, so
  their bests stay comparable. Bests are kept per size (`best_key`).
- A site that needs a larger giant says "Grow bigger first" on the Feats page, and its stone answers "Too small for this yet.
  Grow bigger first!" as FEATS1's stones do. A site that waits for a titan says "Opens later" and is not shown at all: no stone,
  no compass or map mark, no prompt.

**Wagon Carry (new kind, `wagons`).** Three merchants' wagons are stuck below a slope. A gold ring is drawn about 80
to 110 m away, where they need to go. Press E at a wagon: **Lift the wagon**. The giant takes it in both arms. This is
PlayerHaul's carry with a new load maker (`PlayerHaul.load_makers`), which draws the real wagon at its own size, and
he walks at the haul's 70% speed. In the ring, press E again: **Set the wagon down here**. The wagon is set down
there, the merchants cheer and the counter goes up ("Carried 1 of 3"). If he puts a wagon down anywhere else, it goes
back with the others. Score: the seconds for all three (fewer is better), par 60 s, 100 s in all, stage 7. Reward:
60 XP plus the stage bonus, and on a new best 2 iron ingots and 2 wood scraps. It reuses the haul (no new physics),
RoadKit's wagon and FolkBatch's merchants.

**Cheap.** A late site builds only its stone (a few meshes) at level load. Its props and people are built when the
giant first comes within `BUILD_M` (420 m). Beyond `HIDE_M` (520 m) they are hidden and the site stops its
`_physics_process` work, apart from the distance check every 30 frames. A late Roar Rout's raiders and Wagon Carry's
merchants are crowd instances (`FolkBatch`): about 15 people in 1 to 3 draw calls, where the old way used 8 meshes per
person. Each late piece (a tower, a camp piece, a wagon, the ring's posts) is merged into one mesh of vertex colours
when it is built (`RoadKit.flatten`), so it costs one draw call instead of 4 to 15. A pivot that falls or is
flattened moves as a whole, so the feats play exactly as before. FEATS1's old sites keep their look as it was.

## 2. Life on the late roads (decision D)

`RoadLife` (`scripts/world/road_life.gd`) is one node per level. `GameSession.on_level_ready` places it after the
feats. Its `SITES` are data:

| Site | Kind | What is there |
|---|---|---|
| `breach_foot_watch`, `breach_top_watch`, `horn_watch` | watch | a Hearth watch post (an 8 m platform, a blue banner), two watchmen on it and one at the foot, a fire |
| `hearth_shepherd`, `grazing_shepherd` | shepherd | a shepherd with a staff walking round his flock (HUNT1's `FoodSource` flock: the sheep scatter, bleat and can be eaten), hurdles |
| `kingsward_shepherd`, `ashfell_shepherd` | shepherd | the same, once that region's titan has fallen |
| `grazing_huts` | huts | three herders' huts, a fire, a fence, crates and five herders (one a child) walking between the doors and the well |
| `hearth_raiders`, `crossroads_raiders`, `ash_road_raiders` | raiders | tents, a fire, a rack, palisades and a banner around a **real encounter** (`data/world/encounter_hoarfell_*_raiders.json`: 7 or 8 Rimward raiders, archers, pikemen, shieldmen, a rimkin giant or an iron guard, who fight) |
| `hearth_caravan`, `track_caravan`, `ash_caravan` | caravan | covered wagons, each drawn by a pair of oxen, with two Brannock merchants and two spear guards, rolling along the Hearth path, the King's Track or the Ash Road and back |

**What happens.**

- A caravan comes onto its road only once that road's raiders are cleared (`requires`). The Ash Road also waits for
  the Rimward warband. Clearing a raiders' camp shows a change in the world: the camp lies burnt, its fire is out,
  its banner is gone, and traders appear on the road.
- The herders by the crossroads keep to their doors, braced, while the raiders there stand. Once the raiders are gone
  they come out, and the next time the giant walks by the HUD says "The herders cheer: the raiders are gone!"
- Clearing a camp (EncounterDirector's `encounter.<id>.cleared` flag) gives a small reward **once** (flag
  `road.<site>.rewarded`): 80 XP + 20 per stage, 2 iron ingots, 2 hides and 1 wood scrap, with the line "Raider camp
  cleared! +N XP ...". A camp cleared while the level was not listening is rewarded silently when the level next
  loads.

**How the folk meet the giant.** They notice him within 30 m + 3.5 × his height (113 m at stage 7, 179 m at stage
10). They stop, turn to him and lean back to look up, and some point. The caravan halts. What happens next follows the
existing settings:

- **Gentle with townsfolk** on (the default): within 70% of that distance they cheer (a hop, arms up). A person who
  would be under his feet steps aside (`CrushRules.aside_point`, as the townsfolk do) and is never squashed.
- Off (trample): they run from him, up to 45 m, and walk back 3 s after he has gone. A person under his foot is
  squashed (a flat body, then gone until the site is built again), but only when footfalls crush
  (`CrushRules.footfalls_on`, "Crush underfoot").
- The HUD says it once per visit per site: "The merchants cheer for you, Giant!", "The watchmen hail you, Giant!",
  "The shepherd waves to you!", or "... run from you!".
- The shepherds' sheep are HUNT1's flock, so "What your giant eats" governs them as everywhere else.
- **Show feats** governs only the feats. The new setting **Life on the northern roads** (`road_life`, on by default)
  hides the friendly life: caravans, shepherds, herders, watchmen. The raiders' camps are always drawn, because their
  raiders are there either way.

**Cheap.** Nothing of it is a physics body, an actor or saved state (only the reward flags). A site is built only
while the giant is within `BUILD_M` (330 m) of it, one site per check, and only once all its ground is loaded. It is
freed beyond `FREE_M` (450 m). The check runs every 15 physics frames. A caravan that is freed keeps its place on the
road, so it carries on from there. The folk move and react only within `ACTIVE_M` (270 m). Their minds update at
6 Hz. While they go about their day they step at 15 Hz, because he is far then. The caravans roll only while he is
far, also at 15 Hz. Folk reacting to him (looking, cheering, running, stepping aside) step every frame. A watcher who
has turned to him stops costing a redraw. The flags (a camp cleared, the huts' raiders gone) are read at the checks.

Everything built is drawn in a handful of draw calls, however many sites are built:

- the static things (huts, tents, posts, fences, fires, crates) are instances of five unit shapes (`RoadKit`), one
  MultiMesh per shape across all sites, rebuilt only when a site comes, goes or changes;
- each caravan wagon and each pair of oxen is one merged mesh (`RoadKit.merged`, made once per process), moved by
  its transform;
- the people are crowd instances (`FolkBatch`, using the people's crowd meshes and materials and faction bands): one
  MultiMesh per role and pose, filled only on frames when someone moved.

## 3. Frame cost

These were measured on the shared 4-CPU machine, with every run `nice`d and other packages building at the same
time, so they are upper bounds with noise. They come from a scratch probe: a new game in the world, the giant at
stage 8 placed at three spots, the settings toggled.

**CPU per frame** (headless). Each system's own `_physics_process` was timed directly: 120 calls, best of three
rounds. Physics frame time comes from the `TIME_PHYSICS_PROCESS` monitor (180 frames).

| Spot (giant at) | RoadLife on / off | late feats (20 stones) | physics frame, all on / all off |
|---|---|---|---|
| Hearth path, beside the caravan (-45, -1262): 4 sites built, 8 folk | 45–54 µs / 5 µs | 18–20 µs | 4.6 / 5.1 ms |
| High grazing (150, -1470): 6 sites built, 13 folk reacting to him | 107–111 µs / 6 µs | 15–18 µs | 5.3 / 4.6 ms |
| The Breach (150, -1000): 4 sites built, 10 folk | 34–58 µs / 4 µs | 15–19 µs | 4.7 / 4.7 ms |

Before the 15 Hz stepping and the merged caravans, RoadLife cost 400–500 µs at the grazing. Far from every site it
costs one distance test per frame and one cheap check every 15 frames (under 10 µs). Differences in the whole
physics frame are within the noise of the shared machine.

**Draw calls** (xvfb, medium graphics; `RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME`, all passes including shadows,
mean of 240 frames). "Life" is the `road_life` setting and "feats" is `show_feats`:

| Spot | all on | life only | feats only | none | RoadLife adds | late feats add |
|---|---|---|---|---|---|---|
| Hearth path | 140 | 92 | 118 | 69 | about 22 | about 26–48 |
| High grazing | 113 | 99 | 68 | 54 | about 45 (with two flocks of HUNT1 sheep) | about 14 |
| The Breach | 124 | 70 | 109 | 55 | about 15 | about 39–54 |

RoadLife's own sets (`draw_calls()`) were 8 to 17 at these spots; the rest are shadow passes and the sheep, which
are HUNT1's nodes. Before the late pieces were merged, the late feats added about 140 draw calls at the Breach.

## 4. Settings

| Key | Default | Row (Settings → Giant feats) |
|---|---|---|
| `road_life` | on | Life on the northern roads (traders, shepherds, herders, watchmen) |

Existing settings that these features follow: `show_feats`, `gentle_townsfolk`, `crush_underfoot`, `giant_diet`.

## 5. Files

- `scripts/world/road_life.gd` (new): RoadLife.
- `scripts/world/road_kit.gd` (new): the unit shapes, their materials and the builders (wagon, ox pair, tent, fire,
  rack, palisade, hut, watch post, fence, crates, banner).
- `scripts/presentation/folk_batch.gd` (new): people as crowd instances (MultiMesh per role and pose), outside a crowd.
- `scripts/world/giant_feat.gd`: the late sites, lazy build and far hide, the warlord's hold, Wagon Carry, late
  raiders and merchants as FolkBatch.
- `scripts/actors/player/player_haul.gd`: `load_makers` (a load drawn by its own maker at its real size).
- `ui/screens/player/feats_page.gd`: region names, "Opens later", "Grow bigger first", the warlord's hold line.
- `data/world/encounter_hoarfell_{hearth_path,crossroads,ash_road}_raiders.json` (new): the three raiders' camps.
- `scripts/core/game_session.gd`, `scripts/core/settings.gd`, `ui/screens/settings_pages.gd`: one line each.
- `tests/integration/test_late2.gd` (new).

Saves: no format change. The new state is only world flags (`road.<site>.rewarded`, feat bests), which older saves
lack and newer ones carry. No migration is needed.

## 6. Known limits

- There is no Tree Toppler north of the rim, because no trees grow there.
- The Ashfell's and the Kingsward's feats and shepherds appear only once those regions' titans have fallen. Until
  then the regions are the titans' arenas.
- The road folk are presentation, not combatants. A blow or a thrown boulder does not touch them; only his feet do,
  with trample on and footfalls crushing. Squashing them does not change a faction's standing. A squashed person
  comes back when the site is next built (after the giant has gone 450 m away).
- A caravan turns about at a road's end by letting its last wagon lead: each unit turns where it stands, during an
  8 s rest.
- The shepherds' flocks are HUNT1's sheep nodes, so at the high grazing they cost more draw calls than the rest of
  the road life together.
- The raiders' camp at the crossroads stands about 85 m from the Watch Path's Camp Stomp camp. One holds real
  raiders and the other is a feat's camp.
- In the Breach, Wagon Carry's ring lies tilted on the 15° ramp.
