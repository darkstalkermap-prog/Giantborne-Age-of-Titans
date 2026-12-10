# FEATS1 — Giant feats: short challenges near the paths, and sheep that notice a giant

A package on `pkg/feats1` from `ace84a3`. It gives the player "a reason to be a Giant" between the story's steps:
short, repeatable challenges that use what a giant does (throw boulders, stomp, push trees over), each scored, with a
best to beat. It also makes the sheep of HUNT1's meals react to the giant. No file under `assets/creatures/` was
touched.

## 1. Giant feats

**What the player sees.** Near some paths stands a small stone with a gold ring and a pennant. Walking up to it shows
the prompt **Start <feat>**. Pressing the key shows one gold line ("Throw boulders at the old towers!") and a small
panel at the top of the screen with the feat's name, its counter and the time left. The time turns red in the last
five seconds. When the feat ends, a card shows the score, **NEW BEST!** or the old best, and the reward. The stone
then rests for 20 s ("Ready again in N s."). Walking more than 130 m away ends the feat ("You walked away from the
feat."). Feats only start from the prompt. Nothing starts them on their own.

| Kind | Title | What counts | Time | Size needed | Best is |
|---|---|---|---|---|---|
| `boulders` | Boulder Toss | old stone towers knocked over by thrown boulders (5 towers; a fallen tower rises again after about 5 s) | 45 s | stage 2 and Boulder Hurl known | more towers |
| `camp` | Camp Stomp | the 8 pieces of an old raider camp (tents, rack, crates, palisades, banner), smashed by stomps, landings, swings or walking through | 60 s | stage 1 | fewer seconds |
| `trees` | Tree Toppler | trees within 90 m felled or pushed over by the giant | 30 s | stage 4 | more trees |

While Boulder Toss runs, the Boulder Hurl cooldown is cut to 1.2 s so the feat is about aiming, not waiting.

**Rewards.** Each finish with a score gives XP: the kind's base (40) plus 15 per growth stage. A new best doubles the
XP and adds small items (Boulder Toss: 1 iron ingot and 1 wood scrap; Camp Stomp: 2 wood scrap; Tree Toppler: 2 wood
scrap and 1 iron ingot). A new best also asks for a checkpoint save (`GameSession.save_now("feat")`), which only
happens when saving is allowed.

**Where.** `GiantFeat.SITES` lists the sites per level. `GameSession.on_level_ready` calls `GiantFeat.place_all`.

- Valley: the old camp by Thornwick's south gate; the old towers in Thornwick's fields.
- Old Kingdom world: the Kingsgate cairns (towers); the old camp on the King's Road; the wood by the Millford road
  (trees); the towers on the Watch Lane; the old camp by the Mere.

Each site was checked in a still so that it is reachable, open and away from enemy camps.

**Compass and map.** A site shows as a gold star on the compass and on the map only when the giant is within 160 m
of it (`GiantFeat.near`). The map also writes its title.

**The Feats page.** The Giant screen has a new **Feats** tab next to Titans. It lists each kind with its line, what it
still needs (size or ability), and each site with "Best: ..." or "Not tried yet". When feats are hidden, it says so.

**Saving.** Bests are flags, `feat.best.<site id>`, in the existing `WorldState` flags. Old saves load unchanged and
simply have no bests. There is no save format change.

**Bots and autopilot.** The stone is not offered on a bot run (`--autoplay=` or `--scenario=` in the user arguments)
or while the giant carries `status.bot_assist`. Feats never start without the prompt, so the bot and autopilot tests
see no difference. A feat's towers and camp have collision only while that feat runs, so they block nothing else.

**How.** `scripts/world/giant_feat.gd` (`GiantFeat`, an `Interactable`) holds the kinds, sites, scoring, rewards, the
built shapes and the running state. It listens to existing `Events` signals (`projectile_impact`, `area_pulse`,
`giant_landed`, `ability_started`, `tree_felled`) and adds none. `ui/hud/feat_hud.gd` is an overlay HUD widget that
reads `GiantFeat`'s static state (the start line, the run panel and the result card, drawn above world labels).
`ui/screens/player/feats_page.gd` is the Feats tab.

## 2. Sheep that notice a giant

`scripts/world/food_source.gd` (HUNT1's sheep flock):

- **They scatter.** A sheep within 6 m plus 0.7 m for each metre of the giant's height runs away from him at 4.5 m/s,
  turning to face where it runs. It stays grounded and within 12 m of the flock's home. After 4 s calm it walks back
  slowly.
- **They bleat.** A running sheep plays the `amb.sheep` cue, at most once every 1.4 s per flock. These are the
  recordings SOUND2 already added (`assets/audio/recorded/sheep_*.ogg`: public domain and CC0, see
  `assets/audio/PROVENANCE.md`). No new sound files.
- **The meal is ringed.** When the flock is the interact candidate ("Eat a sheep"), a flat gold ring lies under the
  sheep that will be eaten (`target_index`). Eating takes that sheep.
- **Size.** The sheep keep their real size. Nothing about their scale changed.

## 3. Settings

| Toggle | Key | Default | Where |
|---|---|---|---|
| Show feats (short giant challenges near the paths) | `show_feats` | on | Settings > Advanced > Giant feats |

When off, the stones are hidden and not offered, the compass and map show no stars, a running feat is not shown, and
the Feats page says feats are hidden. The toggle is on Advanced because the Basic page is held to 16 rows (GUIDE1).

## 4. Tests

`tests/integration/test_feats1.gd`:

- the kinds and sites;
- a feat never starts on its own;
- Camp Stomp from start to result card, with best and reward;
- Boulder Toss counts towers hit by boulders;
- Show feats off hides them;
- the Feats page lists the bests;
- sheep run from the giant and the meal is ringed;
- Tree Toppler counts trees felled nearby.

One existing test changed on purpose: `test_u1_cards` (the Titans tab now has a sub-row, Titans and Feats, between
the tabs and the titan cards, so the pad's card row is the third focus row, not the second).

## 5. Known limits

- Felled trees stay down until their chunk reloads, so a Tree Toppler repeat in the same visit finds fewer trees.
- Camp pieces are built at human size, so Camp Stomp is quick for a large giant. It scores time, so a best is still a
  best.
- There are three kinds; a roar or carry feat would fit later.
- The stone, towers and camp are plain built shapes, not modelled props.
- The Valley towers sit in fields with pines nearby. Some throws hit a pine first.
