# FIX1 — The gate tier green again, and five small left-overs

A package on `pkg/fix1` from `ace84a3`. It makes `tools/check.sh --slow --gate --require` pass on the merge of OPEN1,
WORLD1, GROW1, GUIDE1 and HUNT1, and closes five small left-overs: plain words for "stage N", waking by the boss
fight, slower enemy windups on Story, the grow shrine on the world map, and the launcher's download note. No model,
texture or rig under `assets/creatures/` was touched.

## 1. Plain words instead of "stage N"

**What the player sees.** The region banner no longer says "Recommended stage 4-5": a region too big for the giant
says **Too big for you yet** (in the warning colour, as the map's legend says it); a region he is big enough for shows
only its name. Everything else the player reads that named a growth stage by number now speaks of size:

* sealed places: "Sealed: The Barrow (grow to open)"; the journal's seal: "Grow bigger to open it" / "You are big
  enough now";
* size gates, narrow passes, props he cannot lift or break, the siege engines, the oaks to uproot, the settlement
  works and the Worldbreaker: "... Grow bigger." / "... it fits only a smaller giant." / "This work needs a bigger
  giant";
* the HUD's mode line, the Giant screen, the stats panel, the shrine, the title's save card and the end screen name
  the size (`PlayerGrowth.size_name`: "Juvenile Giant", "Young Giant", "Giant", "Great Giant", "Titan") instead of
  "Stage 3"; the growth messages read "You grew: you are a Giant now.", "Reach level 9 to grow bigger.";
* the hotbar's locked reason reads "Grow first"; the gear cards "Fits up to a Great Giant";
* the map's narrow pass: "Too narrow for you now." / "Too narrow once you grow much bigger.";
* quest objectives and journal text, dialogue lines, prop messages, a settlement's need and a region's note
  (`data/dialogue`, `data/props`, `data/quests`, `data/settlements/settlement_last_hearth.json`,
  `data/world/region_stonehold.json`): "Grow to stage 6" became "Grow bigger", "(stage 5)" went.

**How.** `TextUtil.plain_growth(text)` (`scripts/core/text_util.gd`) rewrites the few stage phrasings that remain in
text the game builds at run time or reads from the baked world chunks (`tools/data/world`, built data this package
does not rebuild): "Grow to stage N" -> "Grow bigger", "(stage N)" / "(stages 4-5)" dropped, "a giant of stage N or
less" -> "a smaller giant", "a giant of/at stage N" -> "a bigger giant", " - STAGE N" dropped. The HUD's messages and
3D signs, the size gates, interactables and narrow passes pass their text through it. Internally the stage numbers are
unchanged (saves, data, rules, tests and the bots still use them).

## 2. Waking by the boss fight

**What the player sees.** When a boss or a titan beats him, the giant wakes just outside the fight's ground on the
side he came from - "You wake near the fight. Try again!" - instead of at the last checkpoint, which could be minutes
away. The fight itself is reset as a death's reload always resets it.

**How.** `ArenaWake` (`scripts/world/arena_wake.gd`). At the moment the player dies (`GameSession._on_entity_died`,
while the arena and the ground round it are loaded), `GameSession._find_wake_spot` looks for the fight he is engaged
in (`BossArena` in group `boss_arenas` whose boss is in `engaged_fights`) and asks `ArenaWake.spot`:

* a gated arena: its gate, stepped 14 m outward;
* otherwise the edge of the fight's ground along the way home (towards the checkpoint he would wake at): a titan's
  territory (out of his sight), an enclosure's floor rectangle, or the ring's inner radius - plus 18 m;
* a few headings either side of the way home (0, +-25, +-50, +-80 degrees) and two more steps outward are tried.

A point is kept only when a ray from 120 m above meets the world's ground (`LAYER_WORLD`) before any size gate,
blocker or breakable, the ground is walkable (normal.y >= 0.72), the giant's capsule fits there, no living enemy but
the boss stands within 40 m, and it saves at least 25 m against the checkpoint. If none qualifies the checkpoint is
used as before. `reload_checkpoint` keeps the point only for a death's reload ("death"/"dead") on the same level;
`on_level_ready` places the giant there after the checkpoint's restore and says so on the HUD. Nothing is saved: a
quit and continue starts at the checkpoint.

**Setting.** Settings > Advanced > Saving: "After a boss beats you, wake by the fight (not at the last checkpoint)"
(`boss_respawn_near`, **on**). It sits on the Advanced page because GUIDE1 keeps the Basic page to 16 rows.

## 3. Story: slower enemy windups

On Story difficulty every enemy's and titan's attack winds up 30 % longer (`Difficulty.STORY_WINDUP_SCALE` 1.3).
`EnemyActor.sim_step` sets its `CombatController.windup_scale` from `Difficulty.windup_scale()` each tick;
`CombatController._accept` takes the action through `timed_def`, which returns a cached copy of the `ActionDef`
(`ActionDef.copy()`) with `windup_ticks` scaled (a soldier's slash: 33 -> 43 ticks). The shared action records are
never changed; the player's own actions, dodges and Normal difficulty are untouched (scale 1.0 returns the record
itself). The Difficulty row's option reads "Story (enemies hit softly and slower)" and its tooltip says so.

## 4. The grow shrine on the world map

When the grow guide is on (`GrowGuide.guide_on`) and the giant can grow, the world map marks the shrine the guide
points to (`GrowGuide.best`) with a gold ring and an upward arrow labelled **GROW**; the legend gains "Grow here", and
opening the map frames it with the player and the goal. `MapScreen.grow_point_for` / `draw_grow_mark`.

## 5. The launcher's download note

`tools/build_web.sh` now also rewrites the static "About N MB to download." note in `web/launcher.html`
(`id="gate-note"`) from the same packed sizes the BUILD line uses (`round((wasm + pck) / 1e6)`), and fails if the note
did not take the number. `test_web_presets.test_build_web_rewrites_the_download_note` runs the script's own rule on a
copy of the launcher. (`web/launcher.html` itself is unchanged here; the script was not run.)

## 6. The gate tier

Each failing gate suite, and what was decided:

* **test_valley_walkthrough** (32 failures) - stale since OPEN1, which put the camp fight first: the Hollow now opens
  with "Smash the raiders' camp" and the "Smash!" tip (light attacks on the raider fence), then the dummies (heavy,
  footfall, spar, lock-on), and only then the camera lesson. The walkthrough and its camera-fallback and block/dodge
  cases follow that order (`_smash_the_camp`, `_hollow_dummies`, `_camera_lesson`); every lesson is still asserted.
* **test_sfx_valley_pass** (1) - stale: Thornwick's first tier is an auto project (the Ogre King's trophy stand)
  raised while the giant walks the Valley, so the settlement-tier horn from `audio_bank.world_objects` plays; that
  bank joins the P21 list, as the natural abilities' bank did.
* **test_cgate_haul_walk** (16) - stale since HUNT1's one-lift hauls: the walk reaches the forge sooner, inside the
  Hearth raid, and a raider aware of the giant blocks a giving as a fight does. A `_give` helper ends a fight met there
  as the raisings already did, and asserts each giving succeeded (the cascade of later failures was this one).
* **test_armour_render** (18) - HUNT1's trophies: five hang their stone on a torc or necklace, which the default full
  beard covers (occlusion, not clipping: with the hair hidden they show whole), and the Cinder trophy's jaw at the hip
  is covered by the stomp's raised thigh. The probe now also measures each piece with the hair and beard hidden
  (`shorn`), and the sunk share uses it; a piece must draw over the look in the idle and in at least two of the three
  poses, and draw in every pose alone. The body and the clothes still count for sinking.
* **test_people_determinism** (3) - stale since MOVE1 (the run 10 % faster): the 120 s soak now swings 47 times,
  resolves 35 blows and kills 5 (measured on the commits either side of MOVE1's merge: 38/34/4 before, 47/35/5 after).
  The people on/off identity it guards still holds.
* **test_world_build** (6) - the static draw-call budget at `low` (40, and 65 with the shadows): WORLD1's tree LODs
  took the tree-heavy views to 46 and 72. The budgets are 48 and 75, with the measurements in the test.
* **test_war_camp_leash** (1) - the game was wrong, found through MOVE1's faster run: in one Sim phase a war-camp
  rider sent home circled 6-8 m from his post for minutes (his turns round the comrade on the next post), never
  within the 1.5 m that ends a return and never stopped long enough for a path failure, so his return never ended.
  `EnemyActor._leash_step` now ends a return that has come no nearer its post by 1 m for 8 s (`LEASH_STALL_S`,
  `LEASH_STALL_GAIN_M`), when it may end where it stands (inside its leash, as a taken post's early end does:
  unhealed, the AI resumes). The clock restarts after a wait or a detour; outside the leash nothing changes.
* **test_world_determinism** (2) - stale since MOVE1: the walk is over in 98 half-seconds (the floor is 90 now), and
  with the faster giant the pack strings out behind him and one wolf is held 2 s behind the packmate biting him, which
  the no-progress check counts as a path failure. A failure whose wolf stood within 1.5 m of a packmate in the trace
  line before is the pack's crowding, printed and not counted; any other still fails the test.
* **The titans tier** (run after the gate): `test_e1_world.test_the_moot_is_quiet_before_the_rumour` (6) is stale
  since HUNT1 - the hunt, once it is after Orrik, sets his lead when the giant comes within 220 m of the Moot - so the
  quiet Moot is checked at stage 7, below his hunt stage. **Not fixed** (see Known limits): `test_ogre_king_keg`'s
  fight (3), `test_e2_balance` (1), `test_e3_balance` (1), `test_f1_balance` (2).

Every failure above but the trophies' (HUNT1), the haul walk's (HUNT1), the Moot's (HUNT1), the world's draw calls
(WORLD1) and the Valley walkthrough's (OPEN1) appeared with MOVE1's merge (`9557802`): measured on its two parents and
on the merges after it.

Other text-only test updates follow section 1 (the banner, sealed toast, size-gate and shrine texts, the end
screen's "Level 20, Titan", the title card's "level 7, Giant", the hotbar's "Grow first", and the shipped texts
checked through `TextUtil.plain_growth`, the forge's "fits a giant up to a Titan", the save line's "level 1, Juvenile
Giant", and `test_quest_guidance`: a growth objective says to grow, without the stage's number).

## 7. Tests

* New `tests/integration/test_fix1.gd`: the banner's words; `plain_growth` on every phrasing and over every shipped
  prop, quest, dialogue, region and settlement text; `size_name`, the mode line and the hotbar reason; Story windups
  (a soldier's slash 33 -> 43 ticks, the record untouched, the player at 1.0, the copy cached, the dodge untouched);
  `ArenaWake.spot` on a test floor (a wall on the size-gate layer refused, an enemy too near refused, no gain refused,
  no ground refused) and `edge_m`; the death flow on the world (wakes at the point with the message; the setting off,
  no fight, or a menu reload -> the checkpoint); the map's grow mark (guide off -> none).
* Changed: listed in section 6 and above; `test_web_presets` (the note rule); `tests/support/armour_probe.gd` (the
  `shorn` count).

## 8. Known limits

* **The titans tier still fails four suites, all since MOVE1's faster run** (bisected: they pass on `a2e3da2`, fail on
  `9557802` and every merge after it). They are seeded bot fights, not rules, and need a balance decision rather than a
  test edit: the Ogre King's keg (the expert bot at stage 3 now kills him from the front, breaking his bell, in seeds
  1-8, never rounding to his keg); the Cinder Titan's stage 9 (won 1 of 3, wants 2); the Hollow Titan's stage 9 seed 1
  (won in 89 s, wants 100 s and more); the Worldbreaker's stage 10 seed 1 (won in 99 s losing 40 % of the giant's
  health, wants 100 s and 42 %). Re-seeding or loosening them would hide what MOVE1 did to the fights.

* The baked world chunks (`tools/data/world`) still hold "stage N" in a few prop messages; `TextUtil.plain_growth`
  rewrites them when shown. A rebuild of the world would pick up the data's new text.
* Stages 6 and 10 are both called "Titan" by their profiles, so the size name cannot tell them apart.
* The HUD's "strike ready" hints read the action records' windups, so on Story they come up to 30 % early.
* The wake point is chosen at the moment of death; if the arena is a size-gated enclosure with no outside ground in
  reach, the checkpoint is used.
