# HOME2 — A giant's hall worth coming home to

A package on `pkg/home2` from `95e9e80`. LATE1 made the Castle in the Cloud the giant's home, with a plinth for
each great foe's trophy. It worked, but it felt like a pale stone yard in a white sky: the light was blown out,
the stone was flat, the trophies were small on bare posts, and a save made at home woke the giant down by the
beanstalk. HOME2 makes the hall a warm, proud place at giant scale, and makes a save made at home wake at home.
No file under `assets/creatures/` was touched. No world chunk was rebuilt. Old saves load as before.

## 1. What the player sees

**Warm evening light at home.** While he is in the castle, the sun hangs low in the west (21 degrees up), golden
(`1.0, 0.76, 0.5`), behind the dusk panorama. Ambient light is halved and exposure lowered a little, so the stone
is no longer white glare: pillars show a lit face and a shaded face, and shadows fall across the floor. Colour is
a touch richer. When he goes down the beanstalk the level's own light comes back exactly as it was.

**Stone with warmth.** The castle's stone shader gained a `tint` uniform. At home it is a warm sandstone
(`0.84, 0.77, 0.67`) instead of grey-white. Its blocks, joints, moss and carving are the same as before.

**A sea of clouds and far views.** Below the castle lies a soft cloud sea that runs out to the horizon, and a ring
of twelve great cumulus banks (the same cloud builder the beanstalk climb uses) stands round it at 300 to 1250 m.
They catch the low sun on one side. Through the gate and over the walls he sees the banks and, far off, the real
world's cliffs.

**Banners in the gods' colours.** Tall bronze standards with gilt bars and finials stand behind the plinths. Each
carries a great swallowtail banner (10 x 27 m) in heaven blue, with a gilt border, a gilt sun with rays and a band
of white cloud-scroll. The Worldbreaker's plinth has a royal purple banner. Four more banners hang on the gate
piers and beside the carving on the dais. The cloth sways gently (in the shader; no script).

**A great hearth.** Near the east end, on the south side, a ring of sixteen dressed blocks with a gilt rim holds a
log fire. A bronze tripod carries an iron cauldron on chains, with broth in it. The flames are bright cones, a warm
glow lies on the floor round it and a hearth light (range 46 m) throws gold on the nearby pillars and plinths.

**Trophies large and proud.** Each plinth is now a real pedestal: a foot, a base, a tall shaft (5.8 m square, 15 m
high), a cap and a gilt top plate, almost 20 m up. That is about waist height for a Titan, so the trophy is at
eye level when he stands close. Each trophy is about 12 m across (relics 1.75 times their old size), floats above
the plate and turns slowly. A soft shaft of light falls on each shown trophy. A hall glow lights the nave.

**Readable plaques.** Each plinth carries a bronze plaque in a gilt frame. The top line is the foe's name in large
letters ("OGRE KING"). The line below is what stands there ("The Ogre King's Belt"), or "You wear it" when the
trophy is on him, or "Still out there" for a foe not yet beaten.

**An empty plinth is a promise.** Over an empty plinth floats a dim, see-through blue silhouette of the trophy that
will stand there, and the plaque reads "?" and "Still out there".

**A moment when a trophy arrives.** The first time he comes home after winning a new trophy, its plinth flares: a
burst of golden light, a gilt ring that grows and fades, the trophy pops up in size and settles, and a harp chord
plays (`sfx.j1.harp`, an existing bank). Several new trophies flare one after another, 0.7 s apart. A trophy is
marked as seen once it has flared, so it does not flare again. A trophy that he wore and then put back flares too.

**A save made at home wakes at home.** Resting at home (or any checkpoint taken while he is in the castle) writes
two small fields into the checkpoint. When that save is loaded with Continue, from the menu or by the debug load,
he wakes in the hall at the arrival spot, with the home view on, and the beanstalk path down still knows where to
put him back. After a death he wakes at the last checkpoint below as before, so death never strands him in the
sky. A save made down below wakes down below, as before.

## 2. How it works

| Part | File | Notes |
| --- | --- | --- |
| Evening light | `scripts/presentation/home_look.gd` (`HomeLook`) | Child of `HomeSite`. On `set_home(true)` it stores the level's sky, background, sky rotation, ambient, exposure, fog colour, adjustments, sun basis, energy and colour, then turns the sun and sets the dusk panorama. `set_home(false)` restores the stored values exactly. If a graphics setting changes while at home it restores, lets `LevelRoot.apply_graphics()` run, then applies again. |
| Cloud sea and banks | `scripts/world/home/home_sky.gd` (`HomeSky`), `assets/shaders/home_cloud_sea.gdshader` | One flat ring mesh (700 to 2300 m out, 105 m below the floor) with an unshaded value-noise cloud shader, plus one merged `JackClouds.bank` mesh of 12 cumulus clusters. Hidden while he is away. |
| Hall | `scripts/world/home/home_hall.gd` (`HomeHall`) | Rewritten. Plinths, plaques, ghosts, standards and banners, hearth, trophy shafts, hall glow, flare. All banners are one mesh; all shafts are one mesh, rebuilt only when the set of shown trophies changes. `set_awake(false)` stops processing while he is away. |
| Banner cloth | `assets/shaders/home_banner.gdshader` | Gilt border, sun, cloud-scroll band, weave and the swallowtail cut, all in the shader. The sway is in the vertex shader, phased per banner by UV2. |
| Stone tint | `assets/shaders/castle_stone.gdshader` | New `tint` uniform, default white, so the castle looks the same everywhere else. |
| Home view | `scripts/world/home/home_site.gd` | `set_home_view(on)` switches the look, the sky, the hall's processing and the castle clouds' light, and plays the flare for trophies not yet seen (`home.trophy_seen.<id>` flags). `save_note()` and `wake_at_home()` carry the save at home. |
| Save at home | `scripts/core/game_session.gd` | `snapshot_document` merges `HomeSite.save_note()` into the checkpoint: `{"home": true, "home_return": [x, y, z, yaw]}` only while at home. `on_level_ready` calls `HomeSite.wake_at_home` for the load reasons `continue`, `menu` and `debug`, and not for `death`, travel or a floor reload. |

**Old saves.** The two new checkpoint fields are optional. A save without them loads exactly as before. A save with
them loaded by an older build simply ignores them. The seen flags are ordinary game flags; a save without them
treats every trophy already won as unseen once, so a returning player gets one flare per trophy the first time he
comes home after updating.

## 3. Settings

| Key | Page | Default | What it does |
| --- | --- | --- | --- |
| `home_evening_light` | Advanced, under Giant feats | on | "Golden evening light in your home above the clouds". Off keeps the level's ordinary day light at home (the sky, banners, hearth and plinths are unchanged). It takes effect at once. |

## 4. Cost

The work is cheap and only runs at home:

- **Lights:** two omni lights in the hall (hearth and hall glow) plus a short-lived one during a flare.
- **Renderer:** Compatibility.
- **Idle cost:** no per-frame script work while he is away. The hall does not process then (before HOME2 it
  processed every frame, even away), and the sky is hidden.

Headless CPU, `--fixed-fps 60`, wall ms per frame on a shared 4-CPU machine (noisy):

| | Away | At home |
| --- | --- | --- |
| Before (95e9e80) | ~5.1 | ~6.2 |
| HOME2 | ~4.9 to 5.0 | ~6.1 to 6.2 |

Draw calls from the same camera spots (xvfb, medium quality), before to after:

| Spot | Draw calls |
| --- | --- |
| Arrival | 615 to 636 |
| Hall wide | 505 to 572 |
| Nave | 551 to 581 |
| Dais | 451 to 480 |
| South plinths | 158 to 152 |
| North plinths | 98 to 122 |
| Hearth | 72 to 107 |
| View out | 121 to 181 |
| At a plinth | 132 to 180 |

Primitives at the arrival spot rose from about 340k to 422k, mostly from the cloud banks, which are drawn only at
home.

## 5. Tests

- **New: `tests/integration/test_home2.gd`** (66 checks).
  - Trophies are large (at least 10 m) and there are eight ghosts.
  - Plaques show the foe's name and the right line under it.
  - The shafts are one mesh, and so are the banners.
  - A worn trophy reads "You wear it".
  - The hall does not process and the sky is hidden while he is away.
  - The evening light turns on and restores exactly, with the sun at the right height.
  - A new trophy flares once and sets its seen flag, and a trophy put back flares.
  - With the setting off, the day light stays.
  - **Save at home** goes through `GameSession` on a small test level with a beanstalk and a home:
    - the checkpoint holds `home` and `home_return` and passes validation;
    - a debug reload wakes him at home, and the way down returns him;
    - a save made below wakes below;
    - a death reload does not wake him at home;
    - an older document without the note does not wake him at home.
- **Changed: `tests/integration/test_late1.gd`**, one assertion. LATE1 replaced the plaque's text with "You wear it"
  when the trophy was worn. Now the plaque keeps the foe's name and the line under it says "You wear it", so the
  check reads the sub-line.

## 6. Known limits

- The gods' gift altar was not built. There was no natural place or reward for it without new systems.
- The cloud banks are still touched by the world fog, so they turn a little hazy far out.
- With the evening light off, the sun keeps the level's direction, so the shafts do not line up with it.
- A graphics change while at home applies the level's light, then the home light on top. This is correct but does
  the work twice.
- The far peaks are the real world's cliffs seen from the sky. No separate mountain range was added.
