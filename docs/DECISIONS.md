# Implementation decisions and spec interpretations

The specification ([GIANTBORN_SPEC_V2.md](GIANTBORN_SPEC_V2.md)) asks that every interpretation
and conflict resolution be recorded. This file collects them for the whole build, milestones M0 to
M11 (M11's first part, `0.11.0-m11`, and its second, `0.12.0-m12`):

1. [The plans' decisions](#1-the-plans-decisions): the 30 interpretations the M2-M5 plan fixed
   before any code was written (`docs/plans/M2_M5_PLAN.md` §0.3, numbered 1-30 here) and the 34 of
   the M6-M9 plan (`docs/plans/M6_M9_PLAN.md` §0.3, numbered 31-64 here), each with what was built;
   then §1.3: the one deviation from the spec itself (the lossless music and ambience masters that
   are not committed), the licence left to the owner, and the spec's scope as the owner later
   directed it and as the plan read it; §1.4: the 21 decisions of the M10 plan
   (`docs/plans/M10_PLAN.md` §0.4, numbered 65-85 here), and §1.5: the owner's answers to that plan's
   questions; §1.6: the 21 decisions of the M11 plan (`docs/plans/M11_PLAN.md` §0.4, numbered 86-106
   here; Part A, the giant refined, used thirteen of them, and the other eight are recorded when the
   part that uses them ships), §1.7: the owner's answers to the M11 plan's questions and their
   decisions at checkpoints A and B, and §1.8: what Part B (more customization) built of the plan's
   decisions.
2. [Deviations recorded by the packages](#2-deviations-recorded-by-the-packages): where the packages
   (P01-P18 for M2-M5, P19-P40 for M6-M9, P41-P46 for M10, P48-P51 for M11's Part A, P53-P57 and the W33
   lanes for its Part B) departed from their
   plan, and why. Each package's own
   record, with every detail and the test that covers it, is `docs/systems/<package>.md`.
3. [Fixes from the milestone gate reviews](#3-fixes-from-the-milestone-gate-reviews).
4. [The plans' review logs](#4-the-plans-review-logs), in short.
5. [The M0/M1 decisions](#5-the-m0m1-decisions): the combat sandbox's rules, still in force unless
   a row says what replaced them (M10 changed two: the visible swing and first person's render
   layers).

Everything below is a proposed default: data, or a small code path, that can be changed. A number
quoted from a measurement names its source. Measurements of the M6-M9 code are the W23 confirmation's
(`wave-23` with commit `a7da72d`; `docs/BALANCE_LOG.md`, "M9 confirmation") unless named otherwise:
the M9 gate's fixes followed that confirmation, and what they changed is in §3.2; the M9 gate's final
measurements and the ship's final check are in `docs/M6_M9_HANDOFF.md` §5.4, §6 and §7. Measurements
of the M10 code are the M10 gate's on its merged code (`m10-gate`, commit `348a7bf`) unless named
otherwise; `docs/M10_HANDOFF.md` §5 and §6 hold them. Measurements of M11's Part A are the Gate A merge's
(`m11-gate-a`, commit `9f96bb7`) and its second fix round's (`m11-gate-a2`, commit `d0db605`) unless named
otherwise; `docs/M11_HANDOFF.md` §5 and §6 hold them. Measurements of M11's Part B are the system documents'
(P53-P57, the W33 lanes, Gate B) and the release's (`docs/M12_HANDOFF.md` §5 and §6).

## 1. The plans' decisions

### 1.1 The M2-M5 decisions (M2-M5 plan §0.3)

| # | Decision | What was built (and where it moved) |
| --- | --- | --- |
| 1 | **One Valley scene, district sub-scenes.** Geometry from one layout table (`tools/data/valley_layout.json`, not shipped); navigation pre-baked offline into four layers (human, large, giant, small giant); a breakable that blocks a path carries a `NavigationLink3D` enabled when it breaks; no runtime bake in the Valley; no streaming. | As planned (P10b): eight district scenes, four compressed navmeshes of 15-19 KB, one nav link per layer at that layer's height. A path query to an unreachable point can exhaust Godot 4.6.3's 4,096-polygon search limit, so the navmeshes were made leaner (fewer forest trees, hexagonal trunks, a coarser contour) and a slow test keeps whole-map queries under 3,500 polygons. |
| 2 | **Enemies spawn from data.** An `EncounterDirector` spawns `encounter` records with stable ids, persists kills, despawns far unengaged members (they return at full health), never respawns a cleared encounter, and enforces a budget of 12 active combatants, three AI LOD tiers (tier 2 a one-box proxy) and a leash. | As planned (P10a). Later: a level's encounter scenes load with the level and an activation spawns at most 2 members a tick (P17a, the spawn hitch); a hostile faction's armed members count toward the budget even in an unbudgeted encounter (P17b, the force branch's 16 hostiles). |
| 3 | **Weapons fit up to a stage; the Giantforge refits them.** `weapon_scale` 1.0 / 1.5 / 2.1667; a weapon follows growth up to `fit_max_stage`, then keeps that size with a "too small" warning; club, sword and hammer fit stage 2, their reforged variants stage 3; the tree is stage-3 only. | As planned (P08, P12). A forge reforges the equipped weapon for 2 iron; the village forge opens only on a help outcome, the ruins' Giantforge always. |
| 4 | **Growth adds body.** Stage 2 +150 health / +10 stamina, stage 3 +300 / +20; percentages kept; nothing heals by changing profile. | As planned (P05). |
| 5 | **Big giants still hit humans and wolves.** Arc pitch offsets 0 / −6 / −12 by stage. | P05 kept −6 / −12 and added per-action exceptions (`arc_pitch_offsets_deg`: stage 3's light 1 at −16) so the chain lands on a wolf at the giant's feet. P17b added the **vertical aim**: a light or heavy swung at the lock (or the soft target) lifts the stage's tilt just enough to reach it, so blows land at the stage's reach (3.5 / 5 / 6.5 m) while the default tilt still reaches the feet. |
| 6 | **Levels gate abilities** (`unlock_level`; `controller.level` 99 = no gating; `level_exempt` for rewards; auto-slot; loadout at shrines). | As planned (P01, P12). The auto-slot uses the ability's own slot from plan §4.7 when it is free (P12), so Boulder Hurl is always slot 5 and Runic Bolt slot 6. |
| 7 | **XP is accelerated and labelled** "Prototype pacing: accelerated quest XP". | As planned: the progression record's label, a sign in the Hollow, the tracker's pacing line, the inventory screen (P12, P13, P15). `test_xp_budget` keeps level 3 before the Grove, level 4 by the practice gate and level 5 before the stage-3 growth for every village outcome. |
| 8 | **In-flight projectiles still land after the shooter dies** (dropped only if the owner died this tick). | As planned (P01, P03). |
| 9 | **Statuses are ticked centrally**; status immunity is a separate list; Stone Skin changes `armor_total()`, never `armor`. | As planned (P01). A refresh never shortens a status (the later expiry wins). |
| 10 | **Thunder Roar** is unblockable, deals 0 damage, slows 30 % and costs 20 morale on HIT; a dodge evades it. | As planned (P03): a cylinder pulse with morale damage. |
| 11 | **Village outcomes last and differ.** Help (cache or ogre): 120 XP, 2 iron, Ancestral Mend, the village forge. Intimidate (stage ≥ 2): 40 XP and Thunder Roar, no iron, forge shut. Force: only by smashing the barricade (stage ≥ 2), kill XP only, an ambush on the return leg. Striking villagers sets hostility, never the outcome. Every outcome opens the bridge. Rewards only through once-flags. | As planned (P11b, P13, P15). The elder's conversation has the extra nodes a real talk needs (thanks, waiting, done; P15). |
| 12 | **Kingsfall growth requires the boss's defeat.** | As planned (`growth_requires_flags`, P05). |
| 13 | **Checkpoints are frequent and never lose a boss kill**: a shrine's first activation (a free Rest), Rest, the shrine screen, waystones, growth, the boss's defeat, every main-quest stage; deferred while dead, grabbed, executing, holding, in another screen or near an aware enemy; death reloads the last checkpoint with at least 60 % health and full stamina; only the Valley writes. | As planned (P06). Later: the slice's completion checkpoint ignores aware enemies and Quit to title commits it (P17a); New Game asks before replacing a saved game (P06). |
| 14 | **One save slot** `user://saves/valley_1.json` (IndexedDB on the web), versioned, with backup recovery. | As planned (P06). A main file that does not fully load is never copied over the backup (P16). The web persistence was checked in Chromium by P18 (`docs/M2_M5_HANDOFF.md`). |
| 15 | **Modes**: a title screen (New Valley, Continue, Sandbox, Settings, Quit); `--autoplay` / `--scenario` without `--mode` still boot the sandbox. | As planned (P06). The game opens at the title; Quit is hidden on the web. |
| 16 | **Grab design.** E grabs a staggered target in reach (melee reach + 0.5 m) with a lunge; the six spec §8 rules including an attachment profile; a poise break by a twice-taller attacker staggers 1.5 s; light or heavy throws, E drops; Crushing Grip crushes small targets; Boulder Hurl rips its own rock; a staggered ogre is grabbable from stage 3; the boss is immune. | As planned (P07). The lunge drives the motor's knockback channel; holds use the off hand; grab and throw have a 0.6 s input queue; every grab needs a fresh poise break (M3 gate). |
| 17 | **Factions and hostile-only targeting.** Lock, soft target and the player's area effects consider team ENEMY and faction-less NEUTRAL only; a direct hit on a village member warns, a second within 30 s turns the village hostile; intimidation stands the guards down. | As planned (P03, P11b). A broken guard is an offence too; one blow is one offence however many villagers it clips. |
| 18 | **The fortified Citadel Gate** is structural, `min_growth_stage` 4, permanently locked. | Two damage stages (intact, breached), because a structural prop's last stage must remove collision (P08); the breach is unreachable in the slice. |
| 19 | **The Deadfall** accepts only `TreeWeapon` hits. | As planned (P08). |
| 20 | **Talents and ancestry**: points accrue and show; one neutral ancestry, saved and shown. | As planned (P12). |
| 21 | **Physics layer 6 "blockers"** for invisible movement walls; every actor uses `SceneKit.ACTOR_MASK` (51); camera, attack occluders, LOS and hurtboxes ignore it; the navmesh treats it as an obstacle. | As planned (P01, P04, P10b). |
| 22 | **Debug keys** (debug builds only): F6 / F7 grow / shrink, F8 +100 XP, F9 reload the checkpoint; F5 sandbox reset; release exports have none. | As planned (P01, P05, P06, P12). |
| 23 | **Selective destruction in all three spec categories**: cosmetic (never saved), breakable, structural (the practice gate intact → cracked → broken); every persistent prop saves its stage and health. | As planned (P08); this ended the M1 limitation that partial damage was not saved. Each prop's meshes are merged per material (P17b, draw calls). |
| 24 | **Enemies commit their aim** at `tracking_fraction` of the windup (0.6 for archers and mages); a sidestep after the lock dodges the shot. | As planned (P09). Launch slots are padded by the difference in windups, so launches at one target are always at least 1.0 s apart. |
| 25 | **Readable threats without audio or animation**: a filling telegraph decal for every enemy attack with a windup of 0.8 s or more, aim lines, screen-edge threat arrows, at most two ranged attackers at once, 1.0 s between launches. | As planned (P09). An untelegraphed long windup is a data error. The arrows and the objective marker draw over every HUD panel and slide along the edge to stay clear of them (M4 gate). |
| 26 | **Size changes enemy tactics and morale**: outmatched soldiers hold formation and brace; awe (−35 morale) at 4x height; regroup only with a leader, else rout; bosses ignore morale. | As planned (P04, P11b). The brace reaches 4 m (the giant's leg hurtbox lies inside its capsule) and deals 28 to a stage-2 giant after tuning. Measured: soldiers hold formation 58 % of their engaged time at stage 2 and flee or rout 55 % at stage 3 (median of the novice runs). |
| 27 | **The Ogre King is a real boss**: 8.5 m; phase 1 alternates combo and slam; a 1.5 s roar marks phase 2, which adds a charge into the wall or a pillar and a 2.5 s punishable recovery; slam and charge unblockable. | As planned (P11a); super armour now ends at the recovery (the punish window). Tuned in P17b: the slam deals 101 to a stage-2 giant with a 1.5 s windup and a 1.8 s recovery, the combo 67 / 77, 0.6-1.0 s between attacks; health 1,500 and poise 150 kept. |
| 28 | **The tutorial encounter is in the Valley** (Giant's Hollow's dummies and sparring post, then the first wolf pack); the sandbox gets a sparring post. | As planned (P11b, P15). A lesson whose prompt timed out still counts when the player does it later (M4 gate). |
| 29 | **The navigation profile changes with growth**: stage 1 on the small-giant layer (8, with the 4 m alleys), stages 2-3 on the giant layer (4). | As planned (P05, P10b). |
| 30 | **Balance is judged on a novice bot**; the expert is the ceiling; stability uses an assisted bot (damage taken x0.25). | As planned (P17a, P17b). P17b's final batch (tag `final`): the novice completes 17 of 18 runs and the expert 4 of 4; some M2-M5 plan §5.6 targets are still missed (`docs/BALANCE_LOG.md`, "Confirmation (tag `final`)"; `docs/systems/P17b.md`, "Known gaps"; `docs/M2_M5_HANDOFF.md` §6.4). |

### 1.2 The M6-M9 decisions (M6-M9 plan §0.3)

The M6-M9 plan's decisions 1-34 are numbered 31-64 here ("Plan" gives the plan's own number, which
the system documents use). The plan holds each decision's full text.

| # | Plan | Decision | What was built (and where it moved) |
| --- | --- | --- | --- |
| 31 | 1 | **Audio is presentation only.** One autoload, `Audio`, last in the order; it listens and reads state, never emits a gameplay signal, spends or changes nothing, never reads `finished` into game logic and never touches `Sim.rng` or the global RNG. The seeded soak with audio on and off must give byte-identical results; the default suite runs silent. | As planned (P19): private generators, a policy test that scans `scripts/audio/`, the gate suite `test_audio_determinism`. The M6 gate found seeded Valley bot runs diverging with and without audio (the navigation map's sync, not the audio): the loading gate now also waits for the navigation map, the autopilot waits with it, and headless runs sync navigation on the main thread (`test_valley_audio_determinism`). The test runner is silent by default (`--with-audio`). |
| 32 | 2 | **One playback policy for both platforms.** Effects are WAV masters imported as QOA and played with `PLAYBACK_TYPE_DEFAULT` (a stream on the desktop, a Web Audio sample on the web), registered behind the loading screen before the first tick; everything on the Music and Ambience buses, spots included, is Ogg Vorbis played as a stream; no `PLAYBACK_TYPE_SAMPLE`, randomizer, polyphonic or playlist streams; every effect at most 2.0 s; `output_latency.web` 200. | As planned (P19; `test_audio_policies` greps for the forbidden calls). P23 found and closed a race in Godot 4.6.3 that crashed the mixing thread under load (a playing player's replaced bus details freed while the mixer copied them): a mixing barrier once a frame and volumes written only when they change (`test_audio_thread_safety`); 30 audio-on bot runs under load with no crash (`docs/systems/P23.md`, "The audio-thread crash (fixed first)"). |
| 33 | 3 | **Buses are made at run time** (Master, Music, Ambience, SFX, UI; no effects), so both platforms mix alike. | As planned (P19). |
| 34 | 4 | **Every sound is original and generated by committed code, and the generators are the masters.** `tools/audio/` (Python 3 and numpy, seeded, float64, single-threaded) writes every sound; effect WAV masters are committed; music and ambience are rendered to lossless masters and only the bit-exact Ogg is committed, beside a manifest of every hash and the tool versions; `build_audio.py --verify` regenerates every master and Ogg and compares them (part of `check.sh --audio`); `--masters-out` writes the music and ambience masters as FLAC; `PROVENANCE.md` states originality and leaves the licence to the owner. **A recorded deviation from spec §13** (§1.3). | As planned (P19, P21, P23, P28): 441 files, every check with `--audio` since P28 regenerating all of them bit-exact on the recorded toolchain (Python 3.13.18, numpy 2.5.3, ffmpeg 6.1.1, libvorbis 1.3.7; `assets/audio/manifest.json`), W23's last in P39f's web part's final check (`docs/systems/P39f.md`, "Part web"); the release's final check (`tools/check.sh --build --slow --gate --audio` on the merged head `43d92b8`, the final game code; handoff §6.1): all 441 files regenerated bit-exact. `assets/audio/PROVENANCE.md`: "Licence: the project's licence; the owner chooses it." |
| 35 | 5 | **The score is layered stems** on plain stream players started in one frame; layer volumes eased live; set changes cross-faded at bar boundaries; three melody variants per exploration set picked per four-bar segment (no variant more than two segments in a row, no phrase repeated within 60 s), rests of one to three loops, a silence window after three minutes of calm; danger and combat stems shared per tempo, the region's melody kept under combat at −10 dB, a combat-intro stinger per region; boss sets in their own tempo and mode with a one-bar intro; stingers duck the stems. | As planned (P19's MusicDirector and MelodyScheduler; P23's Valley score; P28's world score: five regions, three bosses). P23: a district change keeps the frame's position (no clash of chords while the sets cross-fade); melodies rendered segment by segment so a variant's tail never crosses into a rest; loudness (LUFS) balances the score rather than peaks. |
| 36 | 6 | **The listener stands at the giant's chest**, turned with the camera; other sources' distances scale with the giant's height ÷ 3.66; distance muffling uses baked "far" variants. **The music weighs threats against the giant**: `combat` only for an enemy of at least 0.3 x the giant's height or a formation member, engine crew, boss or rival giant; lesser enemies raise at most `danger` within 40 m; fleeing and routed enemies never count; the danger radius at most 150 m. | As planned (P19, P28). Measured: the music was in `combat` for 43 % of the stage 4-6 time spent among only lesser enemies in the W23 confirmation (plan §6.4's target: under 25 %; `docs/HOW_IT_PLAYS.md`, "The music's intensity"); the rule is as planned and unchanged since P19 (the mix data's `intensity` block is plan §4.4's): only an enemy that counts raises `combat`, and a lesser enemy's blow raises only `danger` (`AudioMath.intensity_target`, `MusicDirector.note_player_hit`). So the cause `docs/plans/FOLLOWUPS.md` records ("From the M9 confirmation": P28's rules "count any engaged enemy") is not what the code does. The music and the measure differ in reach. The music counts an engaged enemy that counts out to 35 m x the giant's height / 3.66 (105 m at stage 4, 140 m at stage 5, 181 m at stage 6, though it looks no farther than 150 m). The measure looks only at the enemies engaged within 40 m (`RunMetrics.HOSTILE_NEAR_M`) and judges them by the music's own rule (`WorldMetrics.counts_for_music`, so formation members and crews count). A formation or crew engaged beyond 40 m therefore holds the music in `combat` during time the measure counts as among only lesser enemies; a counting enemy's blow (5 s) and the combat hold (6 s) add to it. **The M9 gate changed the rule** (lane balance, `4be451d`, data): from a 10 m giant (stage 4) the combat radius is capped at 40 m (`audio_mix.intensity.combat_cap_m` 40, `combat_cap_min_height_m` 10), the measure's own engaged radius, so a formation or crew engaged beyond 40 m raises only `danger`; its traced cause was formations and siege crews 40-120 m off holding the music in `combat` (`docs/BALANCE_LOG.md`, "M9 gate (lane "balance": ...)", "The music among lesser enemies"). The cap is a part of the drop, the runs' changed play the rest (a replay with the cap taken out: `w.mixed:novice:1` 100 % -> 68 %). At the gate's final round a landed shot from a hostile crewed engine counts as its crew's hit and raises `combat` for 5 s (`3729d2e`). Measured on the code the gate shipped (`7502770`, `final_after_world_a`, seed 1): **9 %** of the stage 4-6 time among only lesser enemies in `combat` - met (`docs/BALANCE_LOG.md`, "M9 gate: the final measurement"; `docs/HOW_IT_PLAYS.md`, "The music's intensity") |
| 37 | 7 | **Threats are audible and directional.** A positional windup cue at the attacker for every telegraphed attack aimed at the giant; a broadband "threat sting" there when the attacker is off camera or beyond 20 m (scaled), unless the expected damage is under 3 % of the giant's health or the poise ratio sits at the 0.25 floor; one wall cue per formation brace; an engine's launch at the engine and a rising whistle at the landing circle; a cue when a ranged enemy commits its aim. | As planned (P19's router, P21's threat family - kept apart from the hits by a spectral test - P28's world rules). M6 gate: the sting and the aim lock moved to the mix's `alert` class, so a far sting is not lost under the combat layer (`test_threat_audibility`). P28: the whistle starts at the launch, not the telegraph. Open: the sting of a siege engine or a cavalry charge against a big giant is muted, because the router weighs the attacker's own height rather than the action's size override (`docs/plans/FOLLOWUPS.md`, "From P32"). |
| 38 | 8 | **Size and memory budgets**: M6 audio ≤ 4.0 MB imported, all audio ≤ 9.5 MB; world data ≤ 5.0 MB; the web `index.pck` shipped gzipped and base64-encoded in parts of at most 15 MB that the launcher joins, ≤ 7.5 MB after M6, ≤ 21 MB after M7, ≤ 23 MB at the end; test content never in the web release; registered web samples under 110 s (the Valley) and 170 s (the world). | Met at every release through `0.8.0-m8` and on the W23 code: M6 audio 3.93 MB (P23); all audio 9.229 MB of 9.5, the Valley's registered samples 108.57 s of 110 and the world's 167.81 s of 170 (P39f's web part's final check, W23); world data 2,390,369 bytes at P25 and 2,984,279 at W23 (`docs/M6_M9_HANDOFF.md` §2); the shipped pck 6.52 MB at the M6 gate's release (commit `aaf3844`), 15.92 MB in two parts at `0.7.0-m7`, 16.53 MB in two parts at `0.8.0-m8` and 16.67 MB in two parts in the W23 confirmation's release build (`docs/PERFORMANCE.md`). At `0.9.0-m9`, every one met: the shipped `index.pck` 17,500,048 bytes = 16.69 MB of 23, in 2 parts of 8,750,024 bytes (the largest far under 15 MB), no test content (`tools/build_web.sh` on `dfdfdfc`, the final game code; handoff §7); the final check's audio budget line, all audio 9.229 MB imported of 9.5, the Valley's registered samples 108.57 s of 110 and the world's 167.81 s of 170 (handoff §6.1); the world data 2,984,279 bytes on the final commit, unchanged since W23 and under 5.0 MB (handoff §2). `tools/build_web.sh` fails over the milestone's budget since the M7 polish (P22). P23 measured Godot 4.6.3's Ogg import factor at 1.11, not the plan's 1.03. |
| 39 | 9 | **Enemy rigs get cheaper, not fewer**: one vertex-coloured mesh per animated part with one material per actor; the renderer's visibility ranges swap distant rigs for the one-box proxy by archetype (bosses exempt). Target: about 7 draw calls per near rig, 1 per far one. | P22 as planned (the stress arena's twelve combatants 221 -> 77 draw calls). The M6 gate measured a miss (the Valley walk at `low` up to 268 draw calls against 250); P30's merged rest-pose mesh at mid distance and P27's batched HUD (about 10 draw calls instead of about 120) brought the walk to max 154 (`docs/PERFORMANCE.md`, "Draw calls after P27"). |
| 40 | 10 | **The Valley stays the prologue, almost unchanged**: the crown opens the Kings' Door; the end screen becomes "Prologue complete" with Continue; the Citadel gets an interior breachable at stage 4 and a second exit; Thornwick's guard posts move; checkpoints get display names and a `max_stage`; a sealed vault opens to a stage-5 heave; a finished save may skip the prologue. | As planned (P20, P22, P26). Every Valley checkpoint measured `max_stage` 6 (P26's corridor test). A second new waystone, `valley.cp.citadel_stair`, receives the giant from the world's Broken Stair. |
| 41 | 11 | **Two campaign levels and reload transitions**: `level.valley` and `level.world`; `GameSession.Mode.VALLEY` means the campaign; travel and fast travel are a checkpoint at the destination plus a reload; the save's `level` picks the level; level-wide nodes of later packages are made at run time from `LevelRoot.RUNTIME_NODES`. | As planned (P20). M7 gate: fast travel is refused for a stone its respawn blockers refuse, and a load that moves the respawn says why. M8 release: no checkpoint is committed while a boss fight or battle is engaged. |
| 42 | 12 | **A 2,048 x 2,048 m world in 8 x 8 chunks of 256 m**, bounded by a rim; chunks load within Chebyshev distance 1 and unload at 3 or more (at most 25 loaded), nearest first, with a 4 ms per-frame budget (a fixed quota headless); 16-bit heights at 4 m; no plugins, no floating origin; chunk-border slopes at most 35°. **The world can be seen to its edge**: an always-loaded skyline, fog from 400 to 1,800 m, a 2,400 m far plane, beacon columns. | As planned (P24a, P25). P25 needed a slope-limiting projection before P24a's border relaxation. M8 gate (F26): a preload list loads the chunks' scripts and shared scenes behind the loading screen. Measured: the loaded margin at least 250 m with no thrash on the stage-6 tour and in every bot run; the worst streaming work frame headless is a large props part's text parse: 12.19 ms on the tour and 17.9-33.9 ms in the W23 matrix's bot runs (three at a time on four shared CPUs), against plan §6.4's 12 ms, a miss (`docs/PERFORMANCE.md`, "The M9 confirmation"); exports ship binary scenes, whose parse takes about a tenth of the time (P39f). |
| 43 | 13 | **Navigation in the world is baked offline** on three layers with one map each (human 1, large 2, titan 16), size-gated ground as titan gate regions (32 / 64 / 128); lean bakes, the grown box, the aligned y grid; every query through `NavQuery` (unlimited polygons, 120 m chase and 300 m far caps, goals snapped, a per-tick budget, throttled re-paths); the Valley's paths unchanged; async iterations off when streaming is deterministic, readiness by iteration id; a road graph for long routes; nothing bakes at run time. | As planned (P24b, P25): `test_world_determinism` (gate) requires two world walks with AI to give byte-identical results. M7 gate: the actors' firing, flee and rout searches keep the budget and resume where they stopped; M7 polish: civilians' safe points too, and every layer map keys its edges at its own cell (16 edge errors on the human map gone). A gate region takes every titan polygon that touches gated ground; size gates are drawn in 6 m for the split (P25). |
| 44 | 14 | **A world index per level**: positions and display names of checkpoints, markers, areas, POIs, exits, encounters, safe markers and quest props, the region grid and the road graph; everything falls back to it when a node is not loaded. | As planned (P20 for the Valley, P25 for the world). M8 gate (F18): road edges carry their kind, so wanderers stand on open roads. |
| 45 | 15 | **The director in a streamed world** updates only encounters whose chunk is loaded and ready, despawns living members before their chunk unloads (they come back home at full health), filters spawns by stage, scales formations for the web, requires a leash on every world encounter but arena bosses, which get a disengage rule. | As planned (P24b, P30, P34). Through W23 the director keeps its older rule (P17b): a faction's armed members already in the world count toward the budget of 12 when it turns hostile, and new spawns wait; the W23 confirmation saw 13-17 counted for at most 0.35 s and 16 for 43.6 s when a faction turned (`docs/PERFORMANCE.md`, "The M9 confirmation"; FOLLOWUPS). **P40 keeps the rule** (no code change in `0.9.0-m9`). On the final code the count passed 12 in 4 of the 19 world runs read with `tools/bot_report.py`'s `world_streaming` (the M9 gate's 17 `final_after_*` runs and the release's two quiet-machine runs): 16 for 43.9 s (`w_mixed_expert_1`), 16 for 0.3 s and 0.2 s (`w_conqueror_expert_1`, `w_conqueror_novice_1_assist`) and 13 for 0.05 s (the 60-minute run); no counted member spawned at the cap. The reason is the numbers: the excess is bounded by the turning faction's members already in the world, and the cost it was suspected of is not its own - the war camp's sabotage alone on a quiet machine reads 9.98 ms p95 in the Aldmere March with never more than 12 counted (`w24perf_mixed`), so holding the newly hostile members back would not bring the region under 8 ms, while it would leave armed hostile members idle in sight of the giant, a new behaviour to tune (`docs/systems/P40.md`, "Decisions and deviations"; FOLLOWUPS' row, closed by P40, which M10 may reopen if the reference PC finds a cost) |
| 46 | 16 | **Save schema 2**: `SaveSlots.migrate()` before `validate()`, one step per version; 1 -> 2 adds `character.talents`, `character.ancestry_chosen`, the `progress` block and the checkpoint's position; a damaged v2 main file with a v1 backup recovers through the migrated backup; the slot and the project name stay; a finished Valley save continues with the Kings' Door open. | As planned (P20; `test_save_migration` on five v1 fixtures). M7 polish: a migrated save also gets the `visited.<id>` flags its progress proves (fast travel to the stones it used). M8 gate: talents, the ancestry and attributes chosen at a shrine are saved at once (F15); a boss's end and the world's main-thread stages are completion checkpoints (F38, N4.2). M8 release: the title's save line names where Continue wakes the giant (R2). |
| 47 | 17 | **Growth stages 4-6** at 10.97 / 14.63 / 18.90 m, levels 7 / 9 / 11, lock 55 / 65 / 80 m, arc tilts −16 / −20 / −24°; stage 4 needs the Kingsgate beacon lit, stage 5 one oath, stage 6 two. | As planned (P26 profiles with their size-gate and navigation masks; the shrines' conditions, P29). |
| 48 | 18 | **Size gates** of four kinds: props with `min_growth_stage` (heave at 5), invisible walls on physics layers 7-9 mirrored by the titan gate bits, narrow passes by geometry (the Needle fits stages 3-4), and trampling; each names its stage and answers with a diegetic cue. | As planned (P26, P25, P35's NarrowPass). M8 gate (F29): every size gate names its stage. |
| 49 | 19 | **Formations are lock groups at stages 4-6**: one candidate per formation plus the bannerman; one brace band attack per formation with one melee token and one hit per target per pulse; ranks, a banner that halves awe and ally-death losses, a crowd renderer, routs that fan out; caps of 40 members on the desktop and 20 on the web. | As planned (P30). M7 gate: a formation's reach stays inside its encounter's leash and the director leaves an intact formation to it; the advance ends inside the brace distance; the brace strikes the band its telegraph drew. M7 polish: a formation whose members all flee stays broken while its banner lives. Measured (W23 confirmation): formations hold or brace 79 % of their engaged time while their banner lives, and 89 % of the locks with a formation engaged are group or banner locks (both targets met). |
| 50 | 20 | **Enemies can target NPCs and props** through a target provider, opt-in per record (`targets`). | As planned (P30; per spawn for templates, P37). W23 (P39f): with nothing of its targets in sight a unit keeps no target rather than measuring itself against a giant it does not see; a sheltered civilian or a protected NPC is never a target; a target struck for 12 s without a damaging blow is given up for 60 s. |
| 51 | 21 | **Siege attacks carry a size override** (`attacker_height_override_m`), so a ballista bolt staggers a big giant like an 8 m attacker; destroying an engine raises the −20 siege morale event (2 s debounce per unit). | As planned (P32). The bolt's poise is 140, not plan §5.11's 60, so that it can stagger a stage-4 giant at all; P39 lowered its power (90 -> 60), not its poise. |
| 52 | 22 | **Talents and ancestries are passives on the `Combatant`**, never statuses; three trees of nine talents; three ancestries chosen once at a shrine after the world opens (a migrated save gets the same choice). | As planned (P33): 27 talents, the crowns costing 2 points; the level cap stays 20, talent tiers open at levels 6, 8, 9, 10 and 12. Costs and cooldowns scale through per-character copies of the actions. Bulwark takes x0.4 from every side (the frontal rule needs the hit's direction in `DamageResolver`, which no package owned). |
| 53 | 23 | **The library is 24 actives and one ultimate**: the Valley's 8, 6 stage evolutions, 7 talent abilities and 3 ancestry signatures, plus Titan Surge; evolutions replace their base in the same slot; ranks not built. | As planned (P31, with Rampart Grip, the 24th, from P32). `progression_default.json`'s library holds the 25. |
| 54 | 24 | **Weapons grow with the giant once reinforced**: base weapons fit stage 2; reinforcing (2 iron at an iron-tier forge) makes a weapon fit stage 6 with its family's stage 4-6 moveset, whose third light lands at the feet; titanforging (2 titan iron + 2 iron at a titan-tier forge) adds damage and one perk; the axe and the fists fit stage 6; the great pine is the stage 4-6 tree. | As planned (P26's `stage_movesets`, P31's movesets, axe, great pine and perks, P32's fists). The reinforced sword and maul grew longer so their stage 4-6 blows land at 0.9 x the melee reach (P31). |
| 55 | 25 | **XP keeps the prototype-pacing label in the world**: a budget test guarantees level 7 at the beacon, 9 after any one oath, 11 after any two and 12 at the throne from the Valley's worst outcome (level 6, 1,050 XP), at least 50 XP of margin; milestones carry an `xp_floor_level`. | As planned (P20's `world_start`, P29's budget tests, extended by P35 and P36). The W23 confirmation's five budget suites pass with the smallest margin 70 XP (`docs/BALANCE_LOG.md`, "Every target of plan §6.4"). |
| 56 | 26 | **The main thread is non-linear, and every oath can come first**: the three oaths start together at stage 4 and any two complete the stage; each has a peaceful and a violent resolution open as the first oath at stage 4; a choice that still needs something shows greyed with its reason; the finale needs stage 6. | As planned (P29's `OathRules` proves a first-oath resolution for every oath; P35, P36). The gate suite `test_main_thread_combinations` runs every order of every pair (M8 gate F3: through every resolution's own writer). In the W23 confirmation the bot completed the march-first and wood-first orders but not the crown-first (the Iron Regiment at stage 4; `docs/HOW_IT_PLAYS.md`). On the final code (`7502770`, the M9 gate's final measurement): assisted, all three first-oath orders completed with no death (`final_after_orders`, P38's acceptance), the crown first winning the Iron Regiment at its first attempt; unassisted (`final_after_extra_orders`, the novice on seed 1), the march first and the wood first completed and the crown first did not - it now gets through Fort Aldmere's gateway and loses the battle at stage 4: six deaths, five of them in the battle (handoff §5.4) |
| 57 | 27 | **Wandering encounters and world events** come from region tables filtered by stage and faction standings, spawn out of sight on loaded ground, persist their outcomes and cannot be farmed (a template's kill XP falls to zero after its third spawn); events start only when their centre chunk is loaded and the giant is within 200 m, suspend while unloaded and reset on death; moving columns are a path parameter while unloaded. | As planned (P37's framework and the Crownmarch, P35's and P36's tables and events). Not shipped: the siege trains of the wander tables (an engine is a placed prop keyed by its world id; FOLLOWUPS). An event left unloaded for 600 s is abandoned with no outcome (not in the plan). |
| 58 | 28 | **The world bot extends the Valley bot** (road-graph routing, tracked objectives, exploration, oath policies in any order); balance is judged on the novice, stability on the assisted bot. | As planned (P38). P39 added measurement fixes and rules of play the bot never had (siege disruption, the ability rotation, the expert's answers, the expert's brazier lure), which shape the ability and boss numbers it reports (`docs/systems/P38.md`, "P39 (W23)"). |
| 59 | 29 | **Stages 7-10 come later by data**: profiles to stage 10 already validate; layers, gate bits, region records, chunk grid, skyline and world record are data; the builder accepts a larger grid. | Not built, as planned (§0.4). |
| 60 | 30 | **Every milestone has a gate review, and the ship its own.** | M6 (W14), M7 (W18, then the M7 polish), M8 (W21: a review, an audit with two fix-up rounds, a screenshot pass and the release check of `0.8.0-m8`), the W23 confirmation and the M9 gate, and the Ship gate (W24): §3.2. |
| 61 | 31 | **Peoples by site, and manners toward a giant**: factions are records with texts, thresholds and per-site dispositions; the toll-riders hostile from the start, Aldmere at peace until offended; friendly civilians give way; talkers meet a big giant on their green; damaging houses is an offence; a hostile settlement can be reconciled; outcomes show on site; quest-critical props are indestructible. | As planned (P22's factions by record, P29's Crownmarch, P36's Aldmere, Skarn and Harrok's clan; P25's GameData check that every quest-critical prop is indestructible). |
| 62 | 32 | **An equipment budget sits beside the XP budget**: reinforcing affordable by the beacon, one titanforging (and a titan forge) by the first oath, two by stage 6; titan iron on the mandatory path from the beacon's cache, every oath and the Standing Stones; optional sources extra; nothing missable. | As planned (P29's `test_world_equipment_budget`, extended by P35 and P36); it passes in the W23 confirmation. |
| 63 | 33 | **Exploration pays**: every POI gives discovery XP; vistas reveal the POIs within 400 m on the map; fourteen Old Kings' cairns (thirteen in the world, one in the Valley's vault) give an attribute point each, nine of them behind size gates; sealed places are logged in the journal with the stage they need; caches give iron. | As planned (P25, P26, P27, P35, P36), with two exceptions. The Kingsgate, Greywood and Aldmere shrines' POIs give no discovery XP (plan §5.4's "30 / 0": the shrine is the reward; P25). The Standing Stones' shrine POI gives 40, and the Sunken Steps' shrine stands inside that ruin's POI (30). Twelve cairns stand, not fourteen: eleven in the world and the Valley vault's (P26). The two missing ones are sealed Crownmarch places (stage 5): the Toppled King (`poi.kingsgate_statue`) and the Barrow Vault (`poi.barrow_vault`) hold only their 2-iron caches (`tools/data/world/crownmarch.json`). P25 left the sealed cairns to P35 and P36 (`docs/systems/P25.md`), whose regions held four of them, and `test_world_data` accepts 7 to 13 world cairns. The bots seek no sealed place or cairn. |
| 64 | 34 | **Three test tiers**: the default suite (≤ 75 s, audio off, per-package caps), the slow tier (`tests/slow/`, ≤ 8 minutes) and the gate tier (`tests/gate/`, ≤ 50 minutes); every wave merge records the default and slow times. | As planned (P19 added the gate tier and the `TIMES` line). The W23 confirmation's full check: 282 suites, 49,265 checks, 0 failures; default 71.0 s, slow 313.3 s, gate 660.1 s (`docs/systems/P39.md`, "Tests and the full check"). The release's final check (`tools/check.sh --build --slow --gate --audio` on the merged head `43d92b8`, the final game code; handoff §6.1): 291 suites, 50,114 checks, 0 failures; default 73.4 s of 75, slow 314.9 s of 8 minutes, gate 687.0 s of 50 minutes; the default tier alone 73.0 s. |

### 1.3 Deviations from the spec, the licence and the spec's scope

One deviation from the owner's spec is recorded by decision (plan M6-M9 decision 4, here 34, and the
review log's "Music and ambience masters not kept", plan §8). The licence is not a deviation: it is a
decision the plan leaves to the owner (plan §0.4, §6.7 and the review log's "CC0 chosen without the
owner", §8). Both are the owner's to settle (`docs/M6_M9_HANDOFF.md` §10):

- **The lossless music and ambience masters are not committed** (spec §13: "Keep editable ...
  audio masters"). The effects' WAV masters are committed (they are also Godot's import source). For
  music and ambience the generators are the masters: `build_audio.py --verify` regenerates every
  master and every shipped Ogg and compares their hashes with the manifest, so regeneration is proven
  bit-exact on the recorded toolchain, and `build_audio.py --masters-out=<dir>` writes the lossless
  masters as FLAC on request. The plan's review chose this ("Music and ambience masters not kept":
  a changed fix) because the FLAC masters would add about 60 MB to a repository of about 19 MB at
  planning time and be rewritten on every tuning pass (plan §0.3 decision 4, §6.7). The owner may ask
  for them to be committed instead: `python3 tools/audio/build_audio.py --masters-out=assets/source/audio`.
- **No licence is chosen**, which the spec does not ask for: spec §13 asks to keep "license records",
  and `assets/audio/PROVENANCE.md` is that record. It records that every sound is original and
  synthesized by the committed generators, with no recordings and no third-party samples, and lists
  each family's generator, seeds and tool versions; it leaves the licence as "the project's licence;
  the owner chooses it". The plan's review rejected choosing one ("CC0 chosen without the owner":
  accepted), so the repository has no licence file.

Interpretations of the spec's scope (plan §0.1). The owner's later direction ("I like the beginning
as a tutorial but it needs to open up to an open world to explore in the world"; the plan's Inputs
row) is read as follows: the Valley stays the 400 x 400 m slice of spec §14 and becomes the prologue
(decision 40), and the open world the owner asked for is a second, streamed level of 2 x 2 km, not an
enlarged Valley or a seamless continent (decisions 41-42). Stopping growth at stage 6 of the spec's
ten is the plan's own scope; the owner's direction ("continue to build the game") set no limit.
Stages 7-10 stay deferred, as spec §14 deferred "all ten playable sizes", and boss grapples, dragons
and the rest of plan §0.4 stay deferred with them (decision 59).

A further reading of spec §14 comes from the plan, not from the owner's direction: the spec asks for
accelerated quest XP "only in this slice" (the Valley), and the M6-M9 plan keeps it in the world,
still labelled "Prototype pacing" (plan decision 25, here 55; plan §5.7: "All quests keep
`prototype_pacing: true`"). The growth brief had offered either dropping the acceleration or keeping
the label (`docs/plans/briefs/growth_extension.md` §5.1). Every quest's XP shows the label, and the
campaign's end screen reads "The Old Kingdom - prototype pacing".

### 1.4 The M10 decisions (M10 plan §0.4)

The M10 plan's decisions 1-21 are numbered 65-85 here ("Plan" gives the plan's own number, which the
system documents `P41.md` to `P46.md` use). The plan holds each decision's full text. Decisions 67 and
72 change two M0/M1 contracts; each is also recorded beside the row it changes, in §5 ("Hit
detection", "Camera and targeting").

| # | Plan | Decision | What was built (and where it moved) |
| --- | --- | --- | --- |
| 65 | 1 | **The player's giant only.** M10 replaces the stylized rig of the player; soldiers, villagers, named NPCs, the rival and clan giants, Harrok, the creatures and the world keep their low-poly look, and so do the player's weapons. | As planned (P43: `scenes/player/giant.tscn` lost its stylized meshes; no other actor's scene changed). The owner confirmed the low-poly weapons (§1.5, answer 4). |
| 66 | 2 | **The pose brain stays; a skinned body follows it.** `ActorRig` keeps computing every pose; `SkinnedRig extends ActorRig` adds an `AnimationTree` of computed-keyframe clips and one `PoseBrainModifier`; where the brain does not walk the legs never step. | As planned (P43). The legs' source is chosen in a fixed order: dead, airborne, an action's own motion (the run clip on a clock of its own), walking (the clips' time from the brain's walk phase), else the stance. Added by the package: a wrist limit of 45°, one grip axis of 41° for every weapon family, a protracted clavicle and a straight arm during a hold (§2.3). Not built: the stomp's leg lift (the plan's cut list). |
| 67 | 3 | **Tip matching replaces the 1° rule**: the hand holds a grip the real arm can reach and the visible weapon aims at the tested segment's tip; its outer half stays inside the tested capsule, at most 15° off the tested direction (7° median). The gameplay geometry is not changed. | `TipMatching` (P42), driven by `PoseBrainModifier` (P43). On the exported landmarks, 1,004 samples over every player weapon arc at stages 1, 3, 4 and 6: median 7.10°, worst 12.94° (`test_tip_matching`); the M10 gate's own every-tick check over stages 1-6: 2,626 samples, median 7.06°, worst 13.03°, the outer half at most 0.80 radii from the capsule's axis, none breaking the contract. **The contract holds for weapons that fit their stage**: an unreforged club, sword or hammer carried past its fit stage points at the tested tip and falls short of it (the gate measured up to 3.88 radii, the stage-6 sword); the HUD already tells the player that weapon is too small (§2.3, P42 and P43). The W25 merge moved the grip's reach limit from 0.97 to 0.95 of the palm's reach for the exported skeleton's longer hand. |
| 68 | 4 | **The gameplay body is unchanged**: the capsule, hurtboxes, lock anchor, attack origin, grab sockets, launch points and camera geometry stay the stylized giant's; a held body's *visual* is moved by the remaining gap to the visible palm (at most 0.33·k m). | As planned. The M10 gate compared the player's scene with `0.9.0-m9`'s: its 23 gameplay nodes are identical, no existing data record and no simulation script changed. During a hold the visible palm comes within 0.23·k of the socket and the held body's visual closes the rest; its collision never moves. |
| 69 | 5 | **Presentation only, write-only**: the skinned layers write only under `Visual/Body` (and the held body's `Visual` offset); no simulation, AI, combat, world or quest code reads the skeleton, the clips, the model or the look. | As planned: `test_skin_rules` and `test_appearance_rules` (the code rules), gate `test_giant_determinism` (three seeded soaks and a seeded Valley run byte-identical with the skin off, on, and with another look, with positive controls). The M10 gate found the 120 s soak's result byte-identical on `0.9.0-m9` and on the candidate, and the world bot's smoke run identical once wall-time, node-count and memory fields are removed. |
| 70 | 6 | **The skinned layers run where something is drawn**: with a display they run; headless they stay off unless a test enables them or the command line says `--skin`; `--skin-stats` proves what ran. | As planned (`SkinnedRig.layers_enabled()`, `--skin`, `--no-skin`, `enable_for_tests()`, the `SKIN_STATS` line). The model is instanced headless, so node paths exist; the weapon then hangs at the brain's hand. |
| 71 | 7 | **Growth is a uniform scale** of the stage-1 model by height / 3.6576; no per-stage proportions; growth stays instant. | As planned. |
| 72 | 8 | **First person by render layers, with closed cuts**: the head on layer 3 with hair, beard and eyes, the torso on layer 2 with the garments' core parts, the limbs on layer 1; every cut loop capped; first person culls layers 2 and 3; pressed close culls layer 3, and layer 2 only if a render shows the torso over the crosshair; the tree's canopy and the pine's needles move to layer 3. The camera's geometry does not change. | As planned (P41: five cut loops, each capped on both sides; P43: the camera's masks). The render of the growth course's low passage showed the torso below the crosshair, so pressed close culls the head's layer only (`CameraRig.PRESSED_CULLS_TORSO` false). The gate added a shader fade of the limbs round the shoulders in first person, because the capped shoulder cuts showed as slabs when looking down (§3.3, LC-3); P46 lifted the braies' cap over the thigh cuts. |
| 73 | 9 | **Assets are generated, audited and verified**: `tools/giant/` regenerates every giant asset from a vendored, audited CC0 subset of the MakeHuman/MPFB2 data; `--verify` compares with the manifest, bit-exact on the reference toolchain; no GPL or Apache code is copied. After W25 the body mesh, the skeleton, the region ids and the landmarks are frozen. | As planned (P41; the clips P43; the target content P46), with one recorded deviation: the tangent-normal bake jitters by a texel from run to run, so "bit-exact" tolerates at most 64 texels of a Cycles map off by 1/255 (§2.3, P41). 133 vendored files, 13 generated files. The gate's provenance lens regenerated all 13 bit-exact with every bake pass, found no line of the kit shared with the wheel's code, and the audit clean. The body stayed frozen through the gate (its hash is the W25 one). |
| 74 | 10 | **No shape keys in M10**: no face or build sliders; one face and one build; height is the growth stage. | As planned. |
| 75 | 11 | **One design array**: tattoos, war paint, ancestry marks and scars are layers of one VRAM-compressed texture array; the body's per-vertex region id picks each region's design; within a layer a region's area carries at most one design in R, G or B plus one in A. | As planned: 29 designs in six 512 px layers (16 tattoos, 4 war paints, 6 scars, 3 marks). The scars are designs too, on two layers of their own, where the research had baked them into the skin (§2.3, P41 and P46). The values are quantized to the compressor's levels, which keeps every design within the slow suite's error bound with no ghost. |
| 76 | 12 | **Hair is cards** with depth-pre-pass blending and tinted skin under them; no alpha to coverage. **Skin** uses wrap lighting with a back-light transmission term; no subsurface scattering. | As planned. The cards took two more passes to read as hair: P46's second pass (feathered sides, strand tips, narrower and more cards, softened card shadows, rounded normals) and the gate's (a hairline fringe, feathered roots, the long beards as pointed locks, a beard that fades seen from behind; §3.3, LC-6). The gate also eased the wrap's red and tied the bake tone to the default tone (§3.3, OR-1). |
| 77 | 13 | **Palettes, not free colour pickers**: every colour is a named swatch from data, saved as an id. | As planned: skin, eyes, hair colour, ink, paint colour and dye are `appearance_set` records of named swatches. |
| 78 | 14 | **The look lives in the character, schema 2 kept**: `character.appearance` is optional with its own `"v"`; absent means the default look; sanitize repairs and reports, and its notes reach the load message; a record from a later build is kept untouched; the creator writes the full record. | As planned (P42). The gate found the creator editing a later build's record in place and fixed it: the creator starts from the default look and only a kept change replaces such a record (§3.4, LB-1). A `0.9.0-m9` build keeps a `0.10` save's look through Continue, checkpoints and a death (the gate's cross-version run). |
| 79 | 15 | **One creator, three doors**: `CreatorScreen` opens at New Game, at the launcher's "Start in the open world" (`--creator`) and from the shrine's Appearance tab (Keep applies and re-takes the shrine's checkpoint; Cancel restores). Leaving with changes asks first; Undo covers every change; changes are free at any shrine and stage. Two one-time messages tell players of older saves and new ancestry marks where the tab is. | As planned (P44; the launcher's argument P45). |
| 80 | 16 | **Ancestry marks are automatic and removable**: `mark: "auto"` shows the chosen ancestry's mark, "none" hides it; marks, two ancestry-only eye colours and one skin tone are locked until the ancestry is chosen. | As planned; the owner kept the default (§1.5, answer 2). |
| 81 | 17 | **Two texture tiers**: the desktop draws the 1024 px normal and ORM maps; the Web preset excludes them and keeps the 23 MB budget - unless the owner raises it. | The owner raised it (§1.5, answer 1). W25 and W26 shipped as the decision's first half says; since P45 (W27) the Web presets keep `tex_hi/`, the tier "auto" picks the 1024 px maps on the Web too, the budget for a `-m10` version is 26 MB and the giant's share is capped at 7.6. `--giant-tier=web` still forces the 512 px maps. |
| 82 | 18 | **Options must read in play**: every design category offers bold pieces that show from behind at stage 1 or in first person; the rendered option check measures those views; the creator has a "Game view" and says when clothing hides a design. | As planned (P44's check, P46's content). At W26 the scars did not reach the views' floors and were a listed known miss; P46's back lashes read from behind (63 pixels of the tile against a floor of 18) and the list is empty. The check draws 176 tiles. |
| 83 | 19 | **The owner sees it early and approves it before the release**: a note before W25; a private playable link, a video and character sheet A after W26; sheet B and the release candidate after the gate. The release waits for the approval; no other work waits. | The note and the questions went out before W25 and were answered on 12 November 2026 (§1.5). The preview link, the video and sheet A followed the W26 merge. No notes on them had arrived when P46 finished, during the W27 merge or at the gate, so none was applied. Sheet B was rendered from the gate's code and the release candidate built from it; **the owner approved them on 18 November 2026, with no notes**, and the release followed (`docs/M10_HANDOFF.md` §7). |
| 84 | 20 | **Test tiers as in M6-M9, with M10's caps**: each package's cost is counted from the runner's per-suite times; merges run with `--require` (no check may skip) and `--strict-times`. | As planned (`tools/check.sh --require`, `--strict-times`, P41; `tools/giant_suites.py` for the suites that load the giant). Every wave merge and the gate merge record the tiers: the gate's merged code ran 330 suites in 65.4 s (default), 348.2 s (slow) and 815.5 s (gate), under 75 s, 8 minutes and 50 minutes. P42 moved six long default tests to the slow tier for headroom. |
| 85 | 21 | **The gate has an independent review** with fix lanes and an audit, plus the owner's look approval. | Four reviewers over the plan's eight lenses, every finding verified adversarially: 21 findings, 19 confirmed and 2 refuted, and one note of the orchestrator's (the skin's tone). Three fix lanes (ui, web, look), one at a time on the generated assets; the audit of the fixes came back dry on its first round. §3.3, §3.4; `docs/M10_HANDOFF.md` §5. |

### 1.5 The owner's answers to the M10 plan's questions (M10 plan §0.6)

Sent with the note before W25 and answered on 12 November 2026. They replace the plan's defaults where
they differ, and every package read them as decisions.

| # | Question | The plan's default | The owner's answer | What it changed |
| --- | --- | --- | --- | --- |
| 1 | Raise the Web pack budget from 23 to 26 MiB (still two parts)? | Keep 23: the Web draws 512 px textures | **Raise it to 26 MiB**, still in parts of at most 15 MiB; the Web keeps the 1024 px normal and ORM maps like the desktop builds | Applied by P45 in W27 (the orchestrator's reading: W25 and W26 keep 23 MiB and the exclusion, so that P41's export measures the floor's share): `tex_hi/` off the Web presets' exclusions, the `-m10` budget 26, `GIANT_SHARE`'s cap 7.6. The two maps add 1.73 MiB shipped. The gate's release candidate ships 22.49 MiB |
| 2 | Ancestry marks automatic on the choice (removable at shrines), or only offered? | Automatic, removable | **Automatic**, hidden at shrines if the player wishes (the default stands) | Nothing: `mark: "auto"` is the default record's |
| 3 | A "World style" switch that lights the giant flatter, closer to the world's look? | Not built in M10 | **No** (the default stands) | Nothing built; no Settings row |
| 4 | Keep the low-poly weapons in M10? | Yes | **Yes** (the default stands) | No material pass on the weapons |
| 5 | Approve the look: notes on the preview link and sheet A after W26; on sheet B before the release approve, approve with notes, or not yet | - | No notes on the preview had arrived by the gate. **Sheet B: "Approve"** (18 November 2026), with no notes | Nothing to apply. The tag `0.10.0-m10`, the play link and the merge to `main` waited for it and followed it (`docs/M10_HANDOFF.md` §7) |

One more decision was the owner's and open at the M10 release: M11's direction. Their request of 18
November 2026 set it (the giant refined, more customization, realistic NPCs; M11 plan §0.2, and §1.6
below).

### 1.6 The M11 decisions (M11 plan §0.4)

The M11 plan's decisions 1-21 are numbered 86-106 here ("Plan" gives the plan's own number, which the
system documents `P48.md` to `P51.md` use). The plan holds each decision's full text. Part A (the giant
refined, `0.11.0-m11`) used decisions 86-94 and 103-106; decisions 95-102 are Part B's and Part C's (the
clothing slots, the record's `v` 2, the people and the beasts) and are recorded with what was built when
those parts ship (P58, P66).

| # | Plan | Decision | What was built in Part A (and where it moved) |
| --- | --- | --- | --- |
| 86 | 1 | **Three parts in the owner's order, each a release**: the giant refined (`0.11.0-m11`), more customization (`0.12.0-m12`), realistic NPCs (`0.13.0-m13`). | As planned; the owner confirmed three releases (§1.7). Part A passed its gate (Gate A and its second fix round, Gate A2) and the owner approved it at checkpoint A; this release is the first of the three. |
| 87 | 2 | **The pack budget grows in steps to 44 MiB** (26, 32, 44) inside the owner's "about 60 MB" for the page. | `tools/build_web.sh` applies 26 MiB and the giant's 7.6 MiB share to `-m10` and `-m11`, 32 and 13.6 to `-m12`, 44, 13.6 and the people's 12.0 from `-m13` (P49). The `0.11.0-m11` release ships 23.44 MiB of 26 (6.41 MiB of the giant's 7.6); the page is about 37.5 MB. |
| 88 | 3 | **Gameplay geometry stays the stylized bodies'**; the realistic bodies are presentation. | As planned: no capsule, hurtbox, anchor, socket, reach band or data record changed in Part A. The reach past a weapon's fit stage (P50) moves only the drawn shoulder, spine and pelvis. |
| 89 | 4 | **The pose brain stays the driver of every actor**; skinned bodies follow it; no gameplay script reads a skeleton, a clip, a model or a look. | As planned. The seeded soak's `AUTOPILOT_RESULT` is the same in all 28 keys from the W29 merge to this release, and `test_giant_determinism` (gate) passes with the skin off and on (57 checks). |
| 90 | 5 | **Clips stay computed keyframes**; no outside motion data. | As planned: 19 more clips from `tools/giant/kit/clips.py` (28 in all; P48), keyed only on the bones they move; two were changed at Gate A2 (the side flinches' lean, `fp_rest`'s forearm). |
| 91 | 6 | **The body is unfrozen once, in W29, and frozen again**: leaf bones for hair, beard, braids and the cape; build weights in the vertex colour; grip and side landmarks; the styles and garments as separate parts; the body's positions, UVs, region ids and bone weights bit-identical to M10's. | As planned (P48): 18 leaf bones (71 in all), `COLOR.g` and `.b` the brawn and girth weights, `grip_*`, `knuckle_*` and `toe_*` landmarks, designs with a side, 21 parts in `assets/giant/parts/`. `tools/giant/freeze.py` and `fixtures/m10_freeze.json` prove the body, the 53 body bones and M10's clips unchanged at every regeneration. Four more CC0 targets were vendored (137 files) so the two build directions exist. |
| 92 | 7 | **Shape changes: the build by shader, the face by shape keys only if the probe passes**; height is never a choice. | Part A built only the channels: the build weights are in the vertex colour and probe 2 showed the vertex push and its shadow working; the sliders themselves are Part B's (P53, P56). Probe 3 found the dark patch's cause (morph normals without morph tangents) and passed, so the face keys are P56's to build. No player-facing slider ships in `0.11.0-m11`. |
| 93 | 8 | **Hair stays polygons and becomes more than flat cards**: volume normals, a two-lobe strand highlight, shells for the crop, stubble and the short beard, braids as twisted tubes with beads, loose strands at the hairline, hair bones for sway. | As planned (P51): shells at 12 layers on the desktop and 6 on the Web, stacked at load time (no shipped bytes for the layers, never a shadow); braids as seven-sided tubes with two bead rings; loose strands on the four long styles; a row of cards under the jaw so a beard exists from behind. Gate A2 gave the shells the cards' light and grey (§3.5). A black shell beard face-on with the sun behind him is still dark (`docs/M11_HANDOFF.md` §9). |
| 94 | 9 | **Skin gets a pre-integrated subsurface term**: a 64 px lookup in `light()`, curvature in the mask map's spare capacity. | Built with one deviation (§2.4): the curvature is a 256 px map of its own (`tex/curvature.png`), because in the mask map's alpha the VRAM compression spoiled the masks. Gate A made the lookup a per-channel wrap (`SKIN_WRAP`) and eased the albedo's grade, so the skin is warm in the world's sun (§3.5, and the owner's decision 3 in §1.7). |
| 95-102 | 10-17 | Clothing by slot (10), the record's `v` 2 (11), NPCs as one mesh and one material (12), people skinned only near the giant (13), the 23-bone people skeleton (14), the rival giants on the giant's model (15), ogres and trolls as morphs (16), scripted quadrupeds (17). | Not used by Part A. P49 pre-declared Part A's registries only; Parts B and C record these with what they build (P58, P66). |
| 103 | 18 | **One asset writer per wave**, and one writing lane during a gate. | As planned: P48 in W29, P51 in W30; at Gate A the look lane and then the motion lane, one at a time; Gate A2 one lane. |
| 104 | 19 | **Headless stays cheap**: skinned layers only where something is drawn. | As planned: the springs, the flinches and the eyes' look run inside the skinned layers (decision 70); headless the bots and the default tier pay nothing new. |
| 105 | 20 | **The owner sees each part in their hands before it ships**, and the look is theirs to approve. | Checkpoint A: a private page with the Gate A2 candidate, a video of the tour and the giant sheet. **The owner approved it** and decided three things (§1.7). |
| 106 | 21 | **Test tiers as in M10**, `--require` and `--strict-times` at every merge, the default tier at most 72 s and the slow tier at most 400 s at Part A's end. | P49 moved 3.05 s of the default tier to `tests/slow/` and one slow suite to `tests/gate/` for headroom. The Gate A merge's quiet default tier read 62.8 s; the slow tier 375-395 s, near its 400 (P53 moves headroom in W31). This release's final check is in `docs/M11_HANDOFF.md` §5.5. |

### 1.7 The owner's answers to the M11 plan's questions, and checkpoint A

**The questions** (M11 plan §0.6) went out with the note before W29; on 18 November 2026 the owner
confirmed every default ("GO"): three releases, one per part; 59.1 MB for the last download as "about
60"; build sliders and, if the engine allows them cleanly, six face sliders; the two added clothing slots
("armour" and "shins"); the box animals kept rather than a poor wolf; women among the people from more
CC0 body data. Question 7, the look, is asked at each part's checkpoint.

**Checkpoint A** (M11 plan §4.2): the owner saw the Gate A2 candidate on a private page with its video
and the giant sheet, and **approved part one**. With the approval they decided:

| # | Decision | What it changed |
| --- | --- | --- |
| 1 | **Ship part one as `0.11.0-m11`.** | This release (P52): the version, the launcher's notes, the exports and the checks. The tag, the play link and the merge to `main` are the lead's, after the release's checks. |
| 2 | **The giant's native CPU budget with secondary motion is 0.15 ms a frame**, not 0.12 (plan §2.12). Measured with every modifier on: 0.136-0.143 ms at Gate A, 0.143-0.144 at Gate A2; the Web's 0.230-0.248 ms stays within its 0.45. | Plan §2.12's row and `UiProbe`'s comment on `skin_springs_ms` read 0.15; no test or tool encoded the native figure. The row is met. The brain's modifier (0.046-0.051 ms of it) stays P57's to trim if the wardrobe needs the room. |
| 3 | **The warmer skin in the world's light is accepted**, although the default look's lit chest in the creator's light now reads (220, 160, 131), up to 26/255 a channel off the studio render approved for `0.10.0-m10` (198, 170, 157); Part A's gate row asked for 12. | Nothing to change: `test_skin_tone_render` keeps its tolerance of 30/255 and `GiantLook.DRAWN_DEFAULT` the drawn tone; `test_skin_world_render` guards the world's light. The Gate A look lane's FOLLOWUPS row is closed by this decision. |

Known and accepted with the approval, and stated in the handoff and the launcher's notes: the draw calls
at `medium` (379 against 330 in the Valley walk, 642 against 620 in the stress arena; the people's part
brings the room); the creator's first frame in the browser at 3.3 times the median frame (the rule: 3);
no legs or feet in first person; a black shell beard face-on against the sun reads dark; stage 6's
unreforged sword is a sliver at first person's rest; the slow test tier near its 400 s (P53 moves
headroom).

**Checkpoint B, the body's proportions (2026-11-20).** On the owner's explicit request ("the proportionality needs
to be fixed especially with the body legs and shoulders ... whether they are 6 foot or 60 ft"), the orchestrator
lifted the M10 body freeze (decision 9, and decision 91's re-freeze) for one lane, W33body:

| # | Decision | What it changed |
| --- | --- | --- |
| 4 | **The giant's body is reproportioned and frozen again**: legs about 47 % of his height (40 %), about 8 heads (8.35), a visible neck, shoulders about 1.5 times the hips (1.6, and 4.2 head widths wide with the A-pose arms), the hands about three quarters of a head. Every stage keeps its height; gameplay data (capsules, reach bands, grips' ranges, abilities, the stride) is unchanged; the landmarks follow the mesh. | `tools/giant/kit/giant_body.py` `PROPORTIONS`, `proportioned()`; `giant_parts.BUILD_SHOULDER_EASE`; a full regeneration (`--giant-full`), new clips; `tools/giant/fixtures/m10_freeze.json` re-taken (`freeze.py` hashes of the new body, its 53 bones and the nine clips) and the body hash in `test_giant_tools.py`; the animation brief's shoulder and reach (`tests/integration/test_giant_assets.gd`) moved to the new body's. `docs/systems/W33body.md`. |

**Checkpoint B, the approval (2026-11-20).** The owner reviewed Part B's candidate at checkpoint B - the five look
passes and the body's proportions above were made at their request there, and the creator's framings follow the new
body (W33frame) - and **approved part two**:

| # | Decision | What it changed |
| --- | --- | --- |
| 5 | **Ship part two as `0.12.0-m12`.** | This release (P58): the version, the description, the launcher's notes (with the leash's contact rule and the note that a look made in 0.12 shows only in 0.12 or later), the Web build and its checks, the cross-version save run, the screenshots and these documents. The tag, the play link and the merge to `main` are the lead's, after the release's checks. |
| 6 | **The shoulders stay at about 3.1 head widths** ("Keep as is"), not the 2.6-2.9 of the proportions' brief: drawing the shoulder joints in breaks the tested swings' tip matching. | Nothing more to change; `FOLLOWUPS.md` ("From the body's proportions") closes the row. |

Known and accepted with the approval, and stated in the launcher's notes and `docs/M12_HANDOFF.md` §9: capes and
cloaks show two lumps over the upper back from behind; card beards break into blocks from the side and the short
beard reads greyish; the crop shows a thin strip of scalp at the front; the tunic and the shirt, the jerkin and the
cuirass look too alike; the fur cloak is boxy; the browser's creator grids show names instead of pictures; only the
giant changed (the people come in `0.13.0-m13`).

**Gate C and the approval of part three (2026-11-22).** After Gate C (M11 plan §4.1; its code lane `P64c.md`, its
asset lane `P65d.md`, what it leaves in `FOLLOWUPS.md` "From the M13 gate review") the owner reviewed Part C's
candidate and **approved part three**:

| # | Decision | What it changed |
| --- | --- | --- |
| 7 | **Ship part three as `0.13.0-m13`.** | This release (P66): the version, the description, the launcher's notes, the Web build within 44 MiB and its six Chromium checks, the exports, the screenshots and these documents. The tag, the play link and the merge to `main` are the lead's, after the release's checks. |

Known and accepted with the approval, and stated in the launcher's notes and `docs/M13_HANDOFF.md` §9: the women
share the men's face texture; the wolf's ears are bare cones; the horse has no saddle; the rough spots Gate C left
to later passes (the brutes' heads' facets, the off hand open on a haft, the thrown soldier's get-up, one corpse
pose and one crowd hold pose, the procedural gallop, the dead horse's legs, the whelp through the Matriarch's arm,
the chop and the brace without a knee bend, a kilt at a heavy build); the props and machines keep their low-poly
meshes (§3.7).

### 1.8 The M11 decisions in Part B (M11 plan §0.4)

Part B (`0.12.0-m12`) used decisions 87, 92, 95 and 96 and kept 88-90 and 103-106; 97-102 are Part C's (§1.9).

| # | Plan | Decision | What was built in Part B |
| --- | --- | --- | --- |
| 87 | 2 | **The pack budget grows in steps** (26, 32, 44 MiB). | `-m12` is judged against 32 MiB and the giant's 13.6 MiB share. `0.12.0-m12` ships 31,749,016 bytes, 30.28 MiB of 32, in three parts; the giant 13.13 MiB of 13.6 (184 files); the page about 44.7 MB. |
| 88 | 3 | **Gameplay geometry stays the stylized bodies'.** | Kept, through the body's reproportioning (W33body: every stage's height, the capsules, reach bands, grips' ranges and the stride unchanged; the landmarks follow the mesh). |
| 89 | 4 | **The pose brain drives every actor; no gameplay script reads a look.** | Kept; the code rules pass. One gameplay change inside Part B, the leash's contact rule (W32; §3.6), kept as a deliberate change; the seeded soak is unchanged (41 attacks, 33 hits resolved, 4 enemy kills, 2 fence breaks, 7,201 frames). |
| 92 | 7 | **Shape changes: the build by shader, the face by shape keys if the probe passes.** | Built: two build sliders (brawn, girth) pushing skin, garments and the shadow proxy along the normal (P53; the creator stops them at 0.6, the record keeps -1 to 1); six face keys (jaw, chin, nose, brow, cheeks, age) on the head, the beards and the bead sets (P56), the tangent's sign rebuilt in the shaders. Height is still never a choice. |
| 95 | 10 | **Clothing by slot, with an over-layer for armour.** | Ten garment slots and three accessory slots (P53), 35 garments and 8 accessories as parts on demand, 12 outfits as starting points, 14 dyes and 5 metals, each garment a shell at its slot's standoff (P54); since the first W33 look lane pushed out only by what is worn under it. The layering and z-fighting checks (`test_wardrobe_render`, the gate's `test_wardrobe_stack_render` with its positive control) pass. |
| 96 | 11 | **The record goes to `v` 2; schema 2 is kept; a 0.10 or 0.11 build keeps a `v` 2 record untouched and draws the default look.** | Built (P53): `Appearance.migrate` (M10's oracle proves every preset, option and 360 random records draw as before), `NOTE_MIGRATED` once, a v1 record rewritten only at a kept look or the next checkpoint. The release's cross-version run (`docs/M12_HANDOFF.md` §5.4): real saves of `0.10.0-m10` and `0.11.0-m11` continue on this build with the same garments, dyes and designs; a `0.12.0-m12` save opened by both older builds keeps its look record byte for byte through their own checkpoint and draws the default look; the release notes say so. |
| 103-106 | 18-21 | One asset writer per wave; headless stays cheap; the owner sees each part first; test tiers as in M10. | As planned: P54 in W32 and P56 in W33, then the W33 look lanes and W33body one at a time; checkpoint B before the release (§1.7); `--require` at every merge. The default tier read 75-83 s in the W33 lanes' checks with other lanes beside them (a warning; `--strict-times` was not used) and 66.3 s on the release's final check on a quiet machine; the slow tier 408-470 s against its 8 minutes. |

### 1.9 The M11 decisions in Part C (M11 plan §0.4)

Part C (`0.13.0-m13`) used decisions 97-102 and kept 87-89 and 103-106.

| # | Plan | Decision | What was built in Part C |
| --- | --- | --- | --- |
| 87 | 2 | **The pack budget grows in steps** (26, 32, 44 MiB). | `-m13` is judged against 44 MiB, the giant's 13.6 MiB and the people's 12.0 MiB shares. `0.13.0-m13` ships 43,903,980 bytes, 41.87 MiB of 44, in three parts; the giant 13.27 MiB of 13.6 (190 files), the people and creatures 11.25 MiB of 12.0 (117 files); the page about 56.8 MB, inside the owner's "about 60". `build_web.sh`'s last default is now -m13's 44 (P66). |
| 88 | 3 | **Gameplay geometry stays the stylized bodies'.** | Kept: every scene keeps its capsule, hurtboxes, anchors, sockets, NavAgent and the brain's pivots (hidden); no data key but `scene`, `render_lod_m`, `body` and `appearance` changed in an enemy or NPC record. |
| 89 | 4 | **The pose brain drives every actor; no gameplay script reads a look.** | Kept: `PersonRig`, `BruteRig`, `SkinnedWolfRig` and `SkinnedQuadrupedRig` are `ActorRig`s or `QuadrupedRig`s fed by the brain; Gate C's poses are keyed on each action's own clock (P64c). The seeded soak is unchanged (41 attacks, 33 hits resolved, 4 enemy kills, 2 fence breaks, 7,201 frames); `test_people_determinism` with the people on and off, and `test_bosses_seeded_people`, read every gameplay event the same. |
| 97 | 12 | **A person is one mesh and one material**, variants and palettes from the id's hash. | Built (P59, P60): eight roles and 29 variants on one atlas a role, the faction band and the palette rows read in the shader; a skinned person draws the body and its gear (2-3 calls) and one shadow; a crowd one call per role, pose and level. |
| 98 | 13 | **People are skinned only near the giant**; crowds and far levels beyond. | Built (P60): at most 16 people skinned (the held, the striking, the falling, then the nearest within 40 m), the rest crowd instances of baked poses and far meshes; brutes and wolves at most 8 (`CreatureSlots`, P64); horses at most 8 every frame (P62). |
| 99 | 14 | **The people's skeleton is 23 bones**, the giant's names less the fingers. | Built (P59): one set of computed clips poses every variant; the brutes ride the same 23 bones (P63). |
| 100 | 15 | **The rival giants are the giant's model** in looks of their own. | Built (P61, P62): `SkinnedRig` takes an enemy's look from its record's `appearance` (`preset_npc_rival_giant`, `preset_npc_harrok`) and the same meshes as the player's; two garments and a bead set marked `npc`, never offered by the creator. |
| 101 | 16 | **Ogres and trolls are morphs** of the CC0 body. | Built (P63, the P65 passes): `tools/giant/kit/brute.py` reshapes the CC0 MakeHuman data into the ogre and the troll (the whelp the troll's variant), the bosses' gear on the same skeleton (`assets/creatures/PROVENANCE.md`). |
| 102 | 17 | **The quadrupeds are scripted**, the project's own geometry, with the box animals kept as the fallback. | Built (P61, P63, P64, P62): the horse and the wolf from a signed distance field of the project's own parts, their gaits planned in the world with no clip (no planted hoof or paw slides); the wolf's fur shell; `body.rig: "box"` keeps the low-poly rig. The beasts' look passed: every record ships `skinned`. |
| 103-106 | 18-21 | One asset writer per wave; headless stays cheap; the owner sees each part first; test tiers as in M10. | As planned: P59, P61, P63 and the P65 passes wrote assets one lane at a time; headless no person or creature model is made; the owner reviewed Part C's candidate and approved it after Gate C (§1.7); `--require` at every merge. The release's final check: see `docs/M13_HANDOFF.md` §6.1. |

## 2. Deviations recorded by the packages

### 2.1 M2-M5 (P01-P18)

The ones that change behaviour or a contract, in short; the system docs give the reasons in full.

**P01 Core seams.** Schema anchors sit inside each module's `fields()` and `semantic()` (code at
the top of a file cannot reach them). Hooks take `hook(tick)`. `override_record` refreshes cached
`ActionDef`s in place and can create and remove test records. `preview_reason` reports "busy" for
every RETRY. EXECUTING honours cancel rules like CASTING. A status refresh keeps the later expiry.
`healed` reports the health actually gained. `const V := DataValidator` does not parse on 4.6.3, so
schema modules spell the class out.

**P02 Actor seams.** `weapon_hit_radius()` is a fifth duck-typed actor method for AttackRunner.
`ResetHooks` entries may carry a failure message ("screen left open"). Anchor rows of other
packages are checked once their creator has landed. A compile check of every script backs
`tools/check.sh`, because `--import` does not parse scripts. The M1 "Nothing to grab here yet"
message is gone (E with no candidate does nothing). The M1 soak's result stayed byte-identical.

**P03 Abilities and screens.** The target line reads `» Soldier` (the default font has no `→`).
Projectile meshes live in ProjectileSystem. Timings the plan left open (Sweeping Blow 0.30 / 0.10 /
0.40 s, the self buffs, the roar; Titan Surge has no cooldown). A non-piercing projectile hits every
target touched at its first hit sub-step. ScreenStack sets the MENU input context for every modal
screen, pausing or not. Any player component may add request parameters for the hotbar
(`preview_params`), so the HUD and the controller share one code path.

**P04 Scene kit, wolf, morale.** The wolf lunge's active phase is 0.45 s, not 0.25 s (9 m/s for
0.25 s cannot reach the giant from the planned band). `SceneKit.save` also renumbers resource ids,
so `--only` and full builds write identical files. Flee points fall back to a path's end. Token
holders take turns, so a third attacker gets one. A dormant (tier 2) actor releases its tokens.
Weapon arcs gained `pitch_mid_deg` (M2 gate, below).

**P05 Growth and shrines.** The camera also hides the head when the arm is pressed close behind it
(the plan's 1.2 x radius rule missed a stage-3 giant under the growth course's roof). Per-action arc
pitch exceptions. Growth refusals gain `already`, and airborne counts as `busy`. Rest heals and
removes debuffs but keeps fury, buffs and cooldowns, and is not gated by combat. A save restore
applies the stage silently (no `growth_changed`).

**P06 Session and saves.** Only the Valley writes the slot (a test level in sandbox mode keeps its
checkpoints in memory). The death floor applies after the character state. New Game asks before
replacing a save. Continue needs the save's level, not the Valley. The loading frame pauses the
tree, so the seeded soak keeps its exact timeline. The death confirm (Enter / pad A) runs in
`main._input`.

**P07 Grab and throw.** A held body leaves the simulation through `process_mode` DISABLED (P04's
dormant tier). The lunge uses the motor's knockback channel. One-hand holds use the off hand; in
first person every hold is low and to the left. While holding, every ability but a crush is
refused. Throw numbers: P40 x 1.2, poise 30, 20 m/s, range 20 m, a 1.5 m splash. Crushing Grip is
0.25 / 0.10 / 0.35 s and never crits.

**P08 Props and weapons.** `protected` props report IMMUNE `not_permitted` (the notes are
CombatEntity's). The fortified gate has two stages. The practice gate drops 2 wood scraps. Moveset
timings are whole ticks (the sword 10 / 7 / 14, the maul 17 / 9 / 23). The tree is a mid-range
weapon carried raised; its sweeps miss the giant's feet. The nav-link test uses an authored navmesh
(a runtime bake raced Godot's asynchronous map iterations).

**P09 Archer, mage, readability.** Launch slots are padded by the windup difference. Shots wait
until the unit is settled at its firing point. Line of sight is checked from the launch height
(1.45 m), so cover lower than that works. The barrier is a `targets_ally` cast whose
`on_hit_statuses` land on the ally. The kick is a short sector pulse. The ranged playground's climb
is a slow suite.

**P10a Level framework.** RETURN (the leash) is driven by the actor with the AI paused; full health
6 s after the leash or on arrival. Members that do not fit the budget spawn in id order as room
frees up. `despawn` frees at the end of the frame. Area events are deferred to the end of the
physics frame. Offline navmeshes carve solid boxes with projected obstructions (no islands inside
pillars). Test records ship in `data/world/`, one record per JSON file.

**P10b Valley world.** One record per JSON file (`encounter_<name>.json`). Per-layer nav links. The
search-limit fix (decision 1). MultiMesh transforms are written as a buffer (the headless renderer
drops `set_instance_transform`). Navmeshes are external files. A ridge separates the forest from
the fields, the bridge has blocker rails, and nothing reaches the ruins but through the practice
gate. The Hollow cottage arch (an optional stage-1 shortcut) was not built.

**P11a Ogre and boss.** Super armour covers the windup and active phases only. Strikes are pulses
that match their telegraphs exactly. The combo chains through the controller's input buffer. The
charge passes through actors and shoves the giant aside. A sequence entry is skipped only after 2 s
of patience near its range band. The king faces the entrance (yaw 0). The ogre's stagger is 2.0 s
against a giant twice its height (the stage-3 grab window).

**P11b Civilians and factions.** Five one-line hooks outside the P11b anchors (the faction behaviour
acts inside existing functions). FactionState is a shared hub, not a node. The sparring post is not
in the `enemies` group (it would hold the M1 soak forever) and stands west of the sandbox's test
wall. The brace reaches 4 m. Neutral guards keep their guard up while they watch. Hostility wins
over standing down. The elder never flees. Village guards do not count toward the budget while
neutral (they held half the director's slots across the map).

**P12 Progression.** The auto-slot prefers an ability's own §4.7 slot. Level 99 in a save means
"never gated". `xp` in the save is the total. Kill XP needs team ENEMY and the `enemies` group (a
prop pays through its own XP). Raider loot is wood scrap, never iron (the five ingots of §4.7 stay
exact). The progression post-pass checks the forge's upgrade rule.

**P13 Quests and dialogue.** For quests, `entered` holds once the area was entered since the load
(tutorial triggers: presence only). Kill and destroy conditions read the saved deltas and the
deaths seen since the load. Dialogue outcomes persist as flags. Id prefixes are enforced. A node
with no choice gets an implicit `[Leave]`. The main quest's completion is a checkpoint. A quest's
start emits only `quest_started`.

**P14 Performance.** CPU per tick is timed from inside the physics step (the engine's `TIME_*`
monitors are per-second maxima on 4.6). The stress arena has its own level record and spawner (no
director, so every combatant runs AI tier 0, the worst case), puts fresh breakables in place after
each lap, and grows the giant to stage 2. A preset's `shadow_distance_m` 0 switches sun shadows off.

**P15 Content.** Stages that complete on `entered` also accept the states that can only come after
them (a reload resets level memory). `quest.tutorial` is abandoned at stage 2. Every prompt that
waits for an action has a fallback timeout. The village captain stands beside the barricade's road,
not in it. The dressing is batched in `CosmeticField` MultiMeshes. The Hollow cottage arch stays
unbuilt.

**P16 UX and controller.** Pad A and B join `ui_accept` / `ui_cancel` at run time (Godot 4.6's
defaults hold no pad button). A "Button prompts" setting pins the glyphs. A rebinding capture gives
up after 6 s (a pad has no Esc). LB / RB switch pages and tabs. A menu footer names the keys. The
ability notice moved to the top centre; the boss bar is 540 px wide. An out-of-range Runic Bolt is
refused, not only shown. Growth clearance counts actors.

**P17a Valley bot.** Result files go to `user://bot_runs/<tag>/`. The bot plays the optional
tutorial (bounded by 120 s). The assisted mode is a hidden status, so the damage path is unchanged.
Additions to the plan's bot rules, each found needed in a run: `--bot-trace`, the errand give-up,
the rest before a kill objective, the reach band, the tree only for the Deadfall, the walk back out
of a navmesh pocket.

**P17b Balance.** A game-code change in a tuning package: the vertical aim (decision 5), because the
short reach was geometry, not a number. Bot fixes that correct measurement mistakes, never the
difficulty. `test_obstacle_route` moved to the slow suites (the default suite's 75 s budget). The
village yard's navmesh pocket is not fixed. The human time estimate stays below 20 minutes and no
content was added to pad it. The Ogre King keeps 1,500 health.

**P18 Ship.** A Valley screenshot tour that runs beside the bot (`tools/valley_tour.gd`; P17b's
optional capture scenario was not built); the actors' draw calls documented as a known limitation
instead of a late renderer change; one HUD message fixed that the tour's shots showed (a destroyed
prop was named by its district); the version `0.5.0-m5`. See [docs/systems/P18.md](systems/P18.md).

### 2.2 M6-M9 (P19-P40)

The ones that change behaviour or a contract, in short. Each package's system document has a
"Decisions and deviations" (or "Deviations") section with the reasons in full (P39f's has none: each
fix's own section gives its reasons, and each part's "Left, and why" what it left), and its gate
sections the later changes.

**P19 Audio engine.** A threat sting's expected damage is computed with `DamageResolver.mitigate` on
a crit-free `HitEvent` (the plan's `DamageResolver.preview` does not exist); it reads no random
number. The threat sting has a cue of its own (falling back to the windup's, it was dropped by the
retrigger guard). Extra mix blocks: `steps`, `threat` (the router's thresholds as data) and
`footfall.stop_gap_s`. A music stem shared by two sets must share their frame, checked through the
manifest. Cross-record catalogue problems are `Audio.catalog_problems()`, not load errors. The test
runner is silent by default (`--with-audio`). Desktop sample registration is a no-op but still
loads the level's streams behind the loading screen. About 4,570 lines of GDScript against the
plan's 3,500 in all.

**P20 Campaign foundations.** The per-visit set of activated shrines and waystones clears when a
level loads, not on `level_entered`. Every load with a giant emits `level_entered` (the sandbox's
with reason `debug`). The index fallback for a checkpoint lives in `respawn_transform`. Fast travel
waits for aware enemies like a checkpoint (only the open map is ignored); a refused travel is a HUD
warning. Continue on a save whose level this build lacks goes to the Valley's return checkpoint.
`world_start` leaves out the crown and the Valley's world deltas but keeps the force run's tutorial
flags. Beyond the owned files: the dialogue screen's greyed choices and the new condition shapes in
`schema_util.gd`. M7 polish: a migrated save also gets the `visited.<id>` flags its progress proves
(beyond §2.6's "nothing else changes").

**P21 Sound effects.** The giant's own body (casts, buffs, grabs, guard, voice, growth) is
non-positional, because as a 3D voice at the listener's chest every cue played at the +3 dB cap;
its footfalls stay positional. Masters are normalised to −6 dBFS peak and balanced in the banks by
measured A-weighted loudness, not by ear. The threat family's separation test uses the RMS frequency
for the spectral centroid (no FFT in GDScript). Four routing rules: hurt calls for every voiced body,
voiceless bodies by material, roar actions voicing a roar, wet ground by the level's water. 215 cues
over 209 files (the plan: 188); caps and retrigger guards per cue (the engine has no per-family cap);
cruise steps only at stage 3.

**P22 Rigs and M5 polish.** The ogre's rig has 6 meshes and the giant's 8 (the plan: 7 and 9). The
far proxy lives under `Visual/Body`, so it falls and hides with the body and `set_lod_tier` needed no
change. The rendered draw-call check measures the stress arena's twelve combatants (−65 %); the whole
view fell 23 % at the median, a miss of the plan's 40 %. Thornwick's guard posts stand at x 73.5 (the
plan's x 72 is inside a cottage wall). Reconciled faction members need no actor change. The give-way
civilian is brain logic.

**P23 Music and ambience.** Loudness (LUFS), not peaks, balances the score; the beds sit at −17 to
−18 LUFS rather than the plan's −12 dBFS RMS, which would have put them about 6 dB over the explore
mix. Melodies are rendered segment by segment. Beds are stereo, everything else mono at 22.05 kHz.
The audio-thread crash is fixed in the audio director (a mixing barrier), not in the voice pool. The
silent list is an `audio_region` record. Godot 4.6.3 imports Ogg at about 1.11 x its size, not 1.03
(the budget arithmetic uses 1.11). 18 ambience spots, not 14. The web check's hole criterion has two
forms: by default a hole the main thread's long frames explain passes, and `--strict` is the plan's
criterion as written, which software WebGL cannot pass. The default tier's audio suites run over
their 0.5 s cap (0.58-0.81 s).

**P24a Terrain and streaming.** `ChunkData.far_scenery` (not in the plan) keeps a settlement's merged
buildings on the horizon while its trees fade. Deterministic streaming loads synchronously; heavy
steps run alone in a frame, and a props part's dependencies load one a step. The border rule's
tolerance is 35.05° (a quantised 35° ramp passes). The skyline's shader globals are registered at
run time. A web export does not compile a bare `free()` on self (`queue_free()`). The stream check
judges the page's own frame intervals, because the engine's frame delta is capped at 133 ms. The slow
walk test takes the better of two walks when the first's work p99 is over 6 ms (wall time on a shared
machine).

**P24b Navigation and the director.** A gate region takes every titan polygon that touches gated
ground (Recast's long border polygons let a stage-3 mask cross otherwise). `NavQuery.path` lets the
query snap its goal instead of a closest-point scan first (about 1 ms saved). A chase whose path ends
short of a giant in deep water stops at the bank. Waypoints are levelled in a streamed world (an
agent never reached a waypoint 0.75 m over its feet). Asynchronous iterations stay on in interactive
desktop play. An encounter updates only while its centre chunk is loaded and ready. The leash rule is
GameData's. The determinism gate compares results without their wall-time fields and adds an AI trace.

**P25 World builder.** Border relaxation cannot bend a planar 35-45° slope, so the builder first runs
a slope-limiting projection. Coordinates moved from plan §5.4 where a point fell on water, a gate
region or outside its landmark's reach (listed in P25.md). Titan-sized places: vault doors of 15 m,
the Moot's gate 28 m wide. A size gate's rectangle is drawn in by 6 m for the gate split, so open
ground beside the Giant's Stair is not closed to stages 4-5. The reachability check (119 places) is
a gate suite, not a builder check. The rim is walled (bounds walls 400 m tall). The Kingsgate,
Greywood and Aldmere shrine POIs give no discovery XP (the Standing Stones' shrine POI gives 40). The
Hidden Grove's second key is a stage-5 rockfall on its north ridge.

**P26 Growth 4-6 and the Valley's exits.** The Valley's revisit test is a corridor test and every
checkpoint measures `max_stage` 6. The Citadel's gateway is 20 m tall so a stage-6 giant can enter.
A second new waystone, `valley.cp.citadel_stair`. The reach matrix of the default tier is geometric;
the real swings are slow-tier tests. Props built but not placed in the Valley (the trample palisade,
the great pine, the titan-tree, the toppled statue, the size-gate walls) serve the world's packages.

**P27 Open-world UX.** The compass spans ±270 px and the region banner sits at 206-252 px (the plan's
places met other panels). A vista's POIs are `"revealed"`: on the map and compass, but their XP waits
for the visit. A sealed place is found only once its seal opens. The pin is `[x, z, level]`. Two flags
beyond the plan (`sealed.seen_count`, `map.opened`). The world's tutorials wait for
`progress.world_entered`. The HUD's batching (`hud_kit.gd`) touched every widget: the wave gave P27
the whole HUD's draw calls.

**P28 World audio.** The region and boss sets use the Valley's zone frame and phrase writer (one
kingdom's score; Aldmere adds a snare). Aliases instead of new samples wherever a file would add
nothing. The incoming whistle starts at the launch, not at the telegraph. A formation is heard as one
body. The settlement arrival plays once per level visit. The new creatures' voices are found by
archetype (the mix's voices must name records that did not exist yet). 98 effect files rather than
112; one extra loop.

**P29 The Crownmarch.** The toll fort's garrison and its captain are two encounters (the fort can be
cleared without killing the talker), the garrison standing down by `stand_down_when`. Edda's "free
reinforcement" is paid as 2 iron. The cluster cap of 12 individuals is checked over cliques of
encounters within 150 m of each other. Brannock's archers stand inside the wall (on it they began
outside their leash). The XP budget's unavoidable discoveries count the arrival's and the objectives'
places.

**P30 Formations.** `FormationRules` is a file of its own (the schema needs it without the actors).
The brace's size override lives in the band pulse; the general override is P32's. The target
provider flips an NPC's or prop's team to the player's for the unit's own hit query only. From stage
4 an outmatched soldier with no formation to join flees and routs. The banner's lock threat is 0.55,
so the formation wins the first lock and the banner is one switch away. Audio data for the new
soldiers in P28's files (additive).

**P31 Abilities and weapons.** The reinforced and titanforged sword and maul are longer (1.9 m and
1.8 m) so their stage 4-6 blows land at 0.9 x the melee reach. Bulwark takes x0.4 from every side.
Shoulder Charge runs at 26 m/s. Perk distances grow with the weapon. Storm Call sets Burning on
everything it strikes. The status ids follow the cues P28 had named (`status.stonewall_stance`,
`status.primal_regrowth`).

**P32 Siege, cavalry and fists.** The bolt's poise is 140, not 60 (decision 51). An engine's throw is
its own action (`ability.throw_engine`), the engine riding the projectile to smash where it lands.
`SiegeRules` is a file of its own. Engines run their own controller and runner. An engine turns
neutral as it breaks (otherwise its death also counted as an ally's). Ready engines take turns for
the launch slot. The cavalry record has no awe. Thunderhead staggers riders.

**P33 Talents and ancestries.** The level cap stays 20; level 12 is where the last tier opens. Each
talent of tiers 2-4 needs the one above it in its column, a crown both talents of tier 4. Costs and
cooldowns scale through per-character action copies; heals and poise damage through the combatant's
own pool and meter; grab reach through a raised copy of the growth profile. The sprint costs less
under Relentless and Tireless too. `ancestry_chosen` is derived from the ancestry itself. The
ancestry is offered once the world has opened (`progress.world_entered`).

**P34 Trolls, rival giants, bosses.** Trolls and rival giants do not join Thunderhead's stagger. Iron
guards use the shieldman's scene. Burning deals no damage (a marker status); a burning whelp's 300 on
the Matriarch is an explicit fire hit. The phase-spent rule: a battle phase whose units have all
fallen gives way to the next even above its fraction. Every director spawn moves out of the giant's
footprint. Actions are cancelled through `CombatController._finish_action` (no public cancel).

**P35 The Greywood and the Drowned Steps.** Encounters moved off the plan's points where they fell
on a waystone, a 36° ridge or water; the fourth bell hangs in the Wend's deep reach (the terrain has
no stage-4 pool where the plan put it); Sedge's oath has three stages (meet, den, swear); the
Stoneknuckles' rack waits for the bells, not the quest; the troll pack after the drive is a wander
entry; the bell's material is iron.

**P36 Aldmere, the Stonehold and the finale.** The siege line is the toll-riders' hired company, not
Aldmere's own (a reconciled Aldmere would otherwise never besiege Skarn); its engines appear with the
siege (`ConditionSpawn`). The siege's "fail timer" is its bombardment (only while the giant is within
200 m), with a 600 s backstop since the M8 gate. The crown oath's XP sits on its resolve stage (the
plan's totals). Two helper quests write the breach and sabotage outcomes. The wander tables' siege
trains are not shipped. The tower ballista stands on a new open gun tower. The Iron Regiment's web
composition keeps three of Corvane's six guards (aggregate 11,740 on the web, 14,080 on the desktop).

**P37 The living world.** The living world runs in the campaign only. Spawn `targets` and `prefer` are
encounter fields beyond plan §2.13. Columns walk the index's road graph between two places (the world
has no patrol routes). The army column starts on the road east of the toll fort. Raiders take
house-tagged props too and raid each for himself. An event unloaded for 600 s is abandoned with no
outcome. The toll-riders' siege train and the reeve's changed dialogue were deferred (the dialogue
was added in W23).

**P38 The world bot.** In the world the bot checks the director's own budget rule (no counted member
spawns at the cap) instead of the Valley's strict 12, since a faction turning hostile with its
members in the world may pass the cap. The den, the battle and the duel fight on their own terms
before other threats. An arena leash and a boss fight's respawn waystone are the bot's own rules. The
engage radius is 2.5 x the melee reach from stage 4. The watchdog adds a travel allowance. The
drive-out waits for the woodfolk. A fixed passive talent build per skill. `--bot-until=<flag>`.

**P39 Stability, balance and how it plays.** The bolt's poise stays 140 (only its power fell). The
Iron Regiment's Charge threshold was left to the merged code (it became the W23 confirmation's fix,
§3.2). The lone soldier's awe was left for the merged code. The Iron Regiment's web aggregate is kept
by decision. The world walk's tour passes its own route. The formation stress's two engines are
placed at run time. The report's set is the novice's runs made again on the final numbers. No fourth
tuning iteration; fix-up 1 made the Matriarch's brazier lure the expert's alone, because it cost the
novice a slay.

**P39f Fixes and polish.** Every defect of the FOLLOWUPS rows it took was reproduced on `wave-22` (a
failing test or a probe of the shipped world) before it was fixed; the one its verifier found in the
lane's own new give-up rule (fix-up round 1: the count ran on while a raider fought the giant) was
reproduced on the lane's code (`6fe8d7d`). Left, with reasons: far people as plain posts, faint seams
in the distant haze, the siege trains of the wander tables (a framework change), the worst streaming
frame headless (a text scene's parse; exports ship binary scenes), and Godot's exit-time report of
resources held by process-lifetime caches after a completed campaign (recorded, not hidden). The web
checks' default verdicts pass a hole cut short by the recording's end with no driver read inside it
(`holes_cut_at_disarm`, reported apart); the strict forms are unchanged.

**P40 Ship.** As planned, with these deviations. The world tour is a new tool, `tools/world_tour.gd` with `tools/world_tour.sh`, which renders only each shot's frames, because a fully drawn campaign under software OpenGL would take days; its route is the crown-first order assisted (the one route through Fort Aldmere's breach and battle), with three placed shots for what it does not pass. Two bugs in the tool that the run found were fixed before its commit, and the three cosmetic problems its shots showed (the throne's prompt, the map's view at the world's edge, the cut checkpoint toast) went to FOLLOWUPS, not fixed. No game code changed; the version commit also changes the description's milestone count, which `test_launcher_notes` requires. The two Chromium checks the build run ran under load (`stream_check.mjs --world --audio`, `world_check.mjs`) were run again on the quiet machine, where all three pass their default form. The final check ran on the merged head `43d92b8`, beside these documents' last commit, which changes no code. The director's budget rule was kept (decision 45). Left: the strict web audio criteria, the reference PC, real browsers and people (handoff §9), the world matrix's seeds 2-3, two cairns. See [docs/systems/P40.md](systems/P40.md).

### 2.3 M10 (P41-P46)

The ones that change behaviour or a contract, in short. Each package's system document has a
"Decisions and deviations" (or "Decisions as built" and "Deviations") section with the reasons in
full, and its gate section the later changes.

**P41 The giant asset pipeline and the model.** "Bit-exact on the reference toolchain" allows the
bake's own jitter: the tangent-space normal bake came out one texel different (one channel by 1/255)
in 3 of 14 bakes on the same inputs and machine, so `--verify` accepts a Cycles map that differs in at
most 64 texels by at most 1/255 and reports it as `TOLERATED`; anything more is a content difference.
The cause inside Blender was not traced. The scars are designs in the array, not baked into the skin,
so a look can show or hide each. The design values are quantized to the S3TC block's levels. A garment
`covers` a body region when at least 97 % of the region's vertices meet it along their normals. Garment
hems stay open; only cuts at the body's part boundaries are capped. The vendored subset is 133 files,
not the plan's 136 (the default rig, its weights and the SSS image are not needed). The detail maps
are 128 px and there are three (a fur map beside weave and leather). `--verify` never reads the bake
cache. The braies' cut is one loop round both thighs. The Web presets excluded `tex_hi/` in W25
although the owner's answer was already 26 MiB: the plan gave that change to P45. `GIANT_SHARE`'s cap
is the budget less 18.4 MB, so it moves with the budget. The behavioural test of the Web share runs in
the slow tier.

**P42 The look.** The tip-matching contract holds for the weapons that fit their stage; for a weapon
carried past its fit stage the test checks the direction, the reach and the solve, and prints the
capsule's miss (decision 67). The contract runs at stages 1, 3, 4 and 6. The mark's one-time prompt is
the player's own: its flag is set only for a look with a record or a save from before M10, never for a
command-line or bot look, so the bots' runs set no new flag. An empty record sanitizes to the default
with no preset name. Randomize over 1,000 seeds in every scope runs in the slow tier, the session's
tests are a suite of their own, and the shrine case is a slow suite: the default tier's cap could not
carry them. `--creator` without a matching mode warns and starts nothing different. Six long default
tests moved whole to `tests/slow/` for headroom, each still covered by a named suite. Two files outside
the package's list changed because the new signal and prompts required it (`cue_router.gd`'s silent
list, `test_valley_content`). The W25 review then fixed four things the lanes could not see apart:
`GiantLook` loaded texture names as paths, so the real model drew its hair without the atlas and its
garments without their detail maps; "Hidden by your clothing" counted a region as covered only at
97 %, where the creator needs 75 % of one garment's coverage; the shrine tab's summary ignored the
giant's line; a copy of a model shared its original's materials.

**P43 The skinned giant.** The hold reaches further than the plan's "farthest point toward the
socket": the gameplay socket is the stylized arm's, beyond the real palm's reach, so the modifier
protracts the clavicle (up to 18°) and straightens the arm, which brings the palm within 0.23 m of the
socket at stage 1, under the 0.33·k the held body's visual may move. One grip axis (41°) serves every
weapon family, and a wrist limit replaces a per-family axis: the arm is solved again until the wrist
bends at most 45°. A weapon carried past its fit stage points at the tested tip and falls short of it;
that is the look. The airborne pose blends in over the third frame off the ground. A knockback faster
than 0.5 m/s shows the stance, so a slide never walks. The pressed-close camera culls the head's layer
only (decision 72). `tests/support/crosshair_probe.gd` measures a skinned mesh by the triangles its
posed bones move, not by its rest box, which spans the whole body; two first-person suites turn the
skinned layers on. The motion checks are a slow suite. The player's builder instances the model with
its edit state, so the saved scene holds no stale copy of the index. Not built: the stomp's leg lift
(the cut list). The W26 merge added `GiantModel.play_idle()`, which the package had left out, so the
creator's preview idles.

**P44 The character creator.** The sheet tool is a main scene (`tools/character_sheet.tscn`), not the
plan's `-s` script: a script run that way has no autoloads, and the look's rules read the game data.
Sheet A has seven pages (the designs page is two). War paint frames its design's region, as tattoos
and scars do, not always the face. Hand designs frame the left hand, where the one hand design is.
The preview builds no materials headless unless a test asks. The option check's view floors are in
pixels (18 from behind, 90 in first person) and its tiles stand still, so an option is measured
against its base in the same pose. The creator's pad and keyboard walks and the shrine's saves run in
the slow tier. At W26 the scars were a listed known miss of the option check; P46 took them off.

**P45 The Web build, performance and the Chromium checks.** No warm-up was added to the loading
screen: the plan asks for one only if Continue or the shrine path stalls above three times the median
frame, and on the package's branch neither did (the gate later read it over the rule and built it:
§3.4, LD-2). `scripts/main.gd` instead gained the hook of `UiProbe`, which prints the marks the checks
need and exists only with `--ui-probe`. The title's worst frame is reported as a miss by design: it is
the warm-up itself, behind "Preparing...". A stall or a slow skin is a MISS line and fails a check
only with `--strict`, because software WebGL is all this machine has. `build_web.sh --version=V` is
new, so that the `-m10` budget rule could be tested before the version changed. P41's budget test was
updated to the owner's 26 and 7.6. The fullest look shows 12 meshes, not the plan's 13: no preset
pairs the warrior's outfit with long hair and a full beard. `world_start_check.mjs` has no test of its
own; its arguments are tied to the launcher's by a default suite.

**P46 The look pass.** Braids are cards (a herringbone of short lobes over a core card), not the
plan's braided-strand atlas: the same read at the creator's framings and about 0.2 MiB less in the
pack. A hair or beard option may carry a `length`, a cut of its mesh drawn by the shader; two cuts
ship (`hair.shoulder`, `beard.trimmed`), not the plan's two or three a mesh. The option needed the
set's schema and two lines of `Appearance.to_look`, files outside the package's list; the hair's sway
needed one line in `SkinnedRig`. The scars fill two layers of the array and are drawn paler and pinker
than the skin, where they were the skin a little redder and read as nothing in play. The option
check's beard floor was set again by its rule (about half the set's smallest share) on the target
catalogue, where a trimmed beard is compared with the full one. No bake input changed, so the quick
verify was the package's check. Not built: the end-screen portrait (the cut list), the World style and
the weapons' material pass (the owner's answers). No owner's notes had arrived, so none was applied.
The W27 merge fixed the sway forward: it read world transforms while the sandbox's reset had the
giant out of the tree, three engine errors a skinned soak, which broke the determinism gate.

### 2.4 M11 Part A (P48-P51)

The ones that change behaviour or a contract, in short; each package's system document has the reasons in
full, and its "Gate A" and "Gate A2" sections the later changes (§3.5).

**P48 The body pipeline II.** A part's file is `part_path` in the index, not `part` (M10's `part`, a
garment's body part, is read by a test outside the package). `GiantLook.apply` did not call `ensure_part`
and `release_unused` in W29 (not P48's file); the model loads a part when its node is shown and lets it go
when hidden, and P51 added the two calls. Four more CC0 targets were vendored (137 files) so the brawn and
girth directions both exist; that changed the bake's input keys and the bake ran again in full, every map
coming out M10's. The shadow proxy went on render layer 3 (Gate A moved it to 1: §3.5). The free cape still
covers the lower back, so the outfits' data and the designs' rule hold. One texel of the normal bake flips
by 1/255 between runs (M10's jitter, now with an address).

**P49 Web, tools and performance debts.** The launcher unpacks the pack as one stream, a network chunk at a
time (probe 9: 110-120 MB less than joining the text at the last budget), not a part at a time. Exports are
reproducible because the builders write stable node ids (`SceneKit.stable_node_id`) and the imported glTF
scenes are given stable ones before the export (`tools/normalize_imports.gd`); the engine's own random ids
cannot be seeded. The memory growth of a starved browser (the M10 gate's LD-1) is the browser's and the
engine's audio side while no line of the game runs: recorded, not fixed, the checks' memory guard kept. The
loading screen runs the creator preview's warm-up for a `--continue` start; natively on llvmpipe without a
driver cache it does not cover the creator's first frame, on the Web it does. 3.05 s of the default tier and
one slow suite moved down a tier for headroom.

**P50 The giant's motion.** Tip matching places the fist's centre, not the knuckle line (`for_fist`), with
its contract unchanged; in a tested swing the hand keeps M10's orientation and only the generic poses turn
the fist onto the handle. A roar source was added. The springs' joints are rate-limited (720 degrees a
second) after the solver. The pelvis makes up the clavicle's and the spine's shortfall within its own 0.10
x k, so the reach past a weapon's fit stage holds in play. Not done: the skirt's waist fade (Gate A2 instead
stops drawing the legs in first person, §3.5), `carry_two_hand` (the tree is carried one-handed), the
creator's preview without secondary motion or the eyes' look (P55).

**P51 The look pass II.** The curvature is a map of its own (decision 94). Shells are 12 layers on the
desktop and 6 on the Web, stacked at load time. The skin's grade first matched the studio render within
5/255; Gate A traded that match for the world's light (§1.7, decision 3). Not done: a coarser last LOD for
the hair cards, lashes and fuller brows as geometry. The scars that cannot be in the stage-1 rear view or
first person (the face's, the chest's, the left hand's) are listed as such in the rendered check.

### 2.5 M11 Part B (P53-P57, the W33 lanes)

The ones that change behaviour or a contract, in short; each system document has the reasons in full.

**P53 The look record v2.** The index v2's fields for M10's garments went into the data (`set_garment.json`)
because W31 had no asset writer; P54 wrote the index v2. M10's own "future" fixture (`v2_appearance_future.json`,
a `v: 2` with a skin block) now reads as a broken version 2 (the default look and its note, never a failed load);
the later-build cases read `v2_appearance_v3_future.json`. The migration's matrix is split between the default and
the slow tier. Other packages' tests put an outfit on with `Appearance.with_outfit` where they set `outfit.set` by
hand (the record's contract changed; no check loosened).

**P54 The wardrobe.** M10's garments moved by more than a few millimetres where an inner slot has a looser garment;
the cape lies on the back to 0.29 m under the shoulders, so the shoulders' garments lie over it; a helm cuts the
long styles by length, not by a plane (the tail and the wild mane are hidden under a helm). The draw-call budget is
asserted on meshes, as the plan counts them.

**P55 The creator II.** "At most 4 pad moves" is counted in steps (the row, A, the page, the cell); P57 added the
row jumps so the literal presses are at most 6. Moving over a grid's cells puts each piece on; one grid opening is
one undo step. The build sliders stop at 0.6. Per-slot dyes were built here (the split point to P57 not taken).

**P56 The catalogue II.** The scars share the two scar layers' channels by region (no third layer); the body's
colour alpha carries the tangent's sign; the face keys are not on the hair (they fade off the scalp: all six on
every style would have shipped 37.66 MB against 32); hair under a helm is still cut by length.

**P57 Web and performance.** On the Web the grids show names, not pictures (a picture's read-back on SwiftShader
is 0.7-3.9 s, over the stall rule; `--creator-pictures=on` overrides). The zoom moved to the right stick; LT / RT
jump five rows. `test_catalogue_render` moved to the gate tier and two walks to the slow tier for headroom.

**The W33 look lanes and W33body.** Five look passes at the owner's request after the part-two preview (garments
pushed only by what is worn under them, mail and scale, far levels, trophies and rings, skirts and braies, paint
and scars, cloaks, beards, the crop, dyes), each with `--giant-full`; then the body reproportioned under checkpoint
B's decision 4, with the freeze fixture taken again and three hair measures and the face's step ceilings re-derived
on the new body with their reasons (`W33body.md`, "W33frame"). One rendered check keeps a known miss on the new
head: the crop's front edge one pixel above the scalp tint's hairline (`test_hair_render` `KNOWN_MISSES`).

### 2.6 M11 Part C (P59-P65d, Gate C)

The ones that change behaviour or a contract, in short; each system document has the reasons in full.

**P59 The people pipeline.** The `notable` and `rider` roles moved to P61 and then P62 (the brief's split point); no
variant was cut. The people are built at the giant's stage-1 height and exported at 1.8 m so the giant's garment and
clip code applies in its own units.

**P60 PersonRig.** `enemy_actor.gd` needed no hook; the loners share one crowd renderer; the run and the flee play at
2.6 m a cycle, not the brain's phase.

**P61 and P63 The creatures.** The horse's and the wolf's bodies are distance fields polygonized, not rings lofted
along a spine; the bare and the tacked horse are two meshes; the dire wolf is the wolf at twice its size; the Ogre
King's mantle is the giant's `hide_mantle` in the faction's band.

**P62 Townsfolk, riders and the rival giants.** Elder Maren wears a villager woman's variant (the elder role's two
variants are bearded men); the giants' looks draw 23 and 26 calls (no budget names them).

**P64 and P64b Brutes and wolves in play.** The wolf has its own copy of the horse's gait plan; the sweeps and the
throw are the box rig's poses solved onto real arms (P64c keyed the rest on the action's clock); the fur shell is off
at `low` (the Web). The tour's part C was built in P64b.

**The P65 look passes and Gate C.** The owner's notes were applied as asset changes (faces, the women, the wolf's
head, the bosses' cloaks, the mail, the faction colours at 60 m, the rival giants' blob and flap); the props and
machines keep their meshes (§3.7). What is left is in `FOLLOWUPS.md`, "From the M13 gate review".

### 2.7 The open-world expansion (0.14; the A packages)

**The expansion's story and milestones (approved by the owner before A2):**

- **Act one ends at the Stone Throne.** The stage-6 crown and Harrok's duel stay as built; taking the throne sets
  `campaign.completed` and becomes the middle of the game. The throne and the three oaths were the locks the old giant
  kings set on the Worldbreaker, the first titan, chained under the mountains beyond the rim. Taking the throne breaks
  them. The Worldbreaker is the finale.
- **Stages 7-10 (78, 96, 116, 140 ft; levels 13, 15, 17, 20).** Each stage is earned by beating that stage's titan and
  then growing at a new standing stone. Stage 7: the rim cracks, new land opens, the Frostbound Titan comes down from
  the heights above Stonehold; act one's settlements send or refuse aid. Stage 8: the Stormcaller over the Drowned
  Steps floods the lowlands; Harrok returns - an ally if spared, his clan come for the throne if slain. Stage 9: the
  Cinder Titan burns a road toward the kingdom; behind him the Hollow Titan, the shell of the last giant king who
  fought the Worldbreaker and failed. Stage 10: the player breaks the last chain, since the Worldbreaker can only be
  killed awake; the finale is fought at full size in the broken rim.
- **Act one's titans.** Stoneback (55 ft) in a quarry beside Millford, deadly in the Crownmarch until outgrown; the
  Ogre King raised to a signature titan; the Rootwarden in the Greywood; the Bastion Titan (the Broken Warden) at Fort
  Aldmere's toll fort. Every titan has a preparation and an aftermath that changes the settlement beside it.
- **Milestones.** A: Stoneback, the intro cinematic (about 30 s, skippable, with a video export), the Character menu,
  save schema 3 with its migration. B: armour and equipment slots that change the numbers (apart from cosmetics),
  crafting and reforging from titan parts, the Ogre King, the Rootwarden. C: the throne as act one's end, the Bastion
  Titan, settlement development, the land beyond the rim, stages 7-8. D: Frostbound, Stormcaller, stage 9. E: Cinder,
  Hollow, Harrok's return, stage 10. F: the Worldbreaker, balance to level 20, polish, ship.
- **Standing rules.** No level beyond 20; no engine migration; the download cap rises as needed and each build's size
  is reported.

**A2 Stoneback's fight: breakable plates and the titans' rules** (`docs/systems/A2.md`):

- **A titan is struck in one region a pulse, picked from plain values (A2-1).** Hits stay de-duplicated per entity
  (`HitRegistry`), so a swing through three of a titan's hurtboxes lands once; `HitFactory.pick_titan_regions` keeps
  one of his candidates of each call where his first stood (every other target's order and every non-titan hit are
  untouched): the hurtbox nearest the attacker's lock point when the attacker holds him locked (the plate the lock
  frames - the player aims at a plate by the lock), else the earliest sub-step, the deepest contact, the distance and
  the region's name. A weapon swing aimed at a plate that first touches him elsewhere is held back three ticks so it
  can reach the plate; then its first contact lands. Every key is a position, a tick or a name - never the physics
  query's order - so a seeded fight breaks the same plates on the same ticks (`tests/gate/test_stoneback_seeded.gd`).
  Rejected: a hit per hurtbox (it would break the per-entity rule every resolver and test holds), the physics order
  (not stable), the region the attacker's lock names whatever the swing touched (a blow that never reached the
  shoulder would crack it).
- **The plates are state beside the combatant, the resolver stays pure (A2-2).** `PlateSet` (on `CombatEntity.plates`,
  null for everyone else) sets the hit's region multipliers before `DamageResolver` and takes the stone's share after;
  the resolver applies `region_damage_mult` / `region_poise_mult` after armour - exactly 1.0 for every other hit, so no
  pinned number moves (the soak's line is identical). A plate's stone takes the blow's raw damage (before the body's
  armour; a Heavy x1.5); a broken plate's region is a weak point with its own multiplier, which replaces the generic
  1.25 weak point for a titan.
- **A titan's blow scales with his size against the target's (A2-3).** `versus_size_exponent` on his actions:
  raw damage x (his height / the target's) ^ 1.5, clamped 0.5-3 (`CombatRules.versus_size_multiplier`). One number set
  then kills a stage-3 giant in two or three blows and leaves a stage-6 giant room to fight; without it the stage-3
  and stage-6 health gap (890 to 1,525) could not hold both claims. Only actions that name it are touched.
- **His hide is armour-only plates.** The torso and legs carry non-breakable `hide_torso` (55 %) and `hide_legs`
  (50 %) entries: frontal blows at his body do little, as the brief asks; the forearms and shins' stone is armour only
  (60 / 70 %), not a small reward - one rule a region reads more plainly than a dozen small breaks.
- **Phase 2 by plates** (`enter_on_plates_broken`), as P34's `enter_on_poise_breaks`: begun at the first step he is not
  staggered, so the break's stagger plays out before his roar.
- **The animation is authored offline**: seven clips in `tools/giant/kit/stoneback_moves.py` (key poses solved as A1's,
  slerped between), not procedural arms at runtime; `stoneback_clips.glb` regenerates bit-exact with the rest.

**A3 Stoneback felt and placed: his presence, his quarry, his territory** (`docs/systems/A3.md`):

- **Stoneback is 17.7 m (58 ft), not 55 ft (A3-1; a deviation from the approved story's "55 ft").** At 16.8 m and
  hunched he read no taller than the 14.6 m stage-5 giant: the brutes' walk dropped his crown to 14.3-15.6 m. A3
  carries him straighter (the mesh's hunch 14 -> 6 degrees, his own gait: a shorter stride and a 4-degree lean),
  which brought the walk's crown to 16.1-16.3 m at 16.8 m - still within 1.5-1.7 m of a stage-5 giant's crown, less
  than its head. Raised 5 % to 17.7 m his walk carries the crown at 16.9-17.1 m and the idle at 17.5-17.6 m: a head
  and more over stage 5, as the owner asks, with natural proportions; a stage-6 giant (18.9 m) still overtops him
  by 1.3 m. Rejected: a larger raise (the brief's ceiling is about 18 m, and stage 6 must outgrow him) or a
  low camera (the stills must show heights honestly).
- **A world titan's territory is a gateless boss arena (A3-2).** `TitanTerritory` (a `BossArena`, the layout's
  arena style "titan"): he engages a giant he sees (within `territory_m`, in the region), is told where it is every
  second while engaged, and the arena's disengage rule (from his territory's centre: the pursuit line) ends the hunt
  with the boss framework's new attempt (whole, his plates whole, walking home). One mechanism for the boss bar, the
  music, the checkpoint blocker and the checkpoint after the kill. Rejected: a leash on his encounter (it would end a
  hunt at the encounter's centre, never where the giant escaped, and would not make him whole) and new brain states.
- **The director's rules bend by record, not by archetype (A3-3).** His encounter is an arena encounter (no leash),
  `lod_near_m` keeps his AI at the near tier within 400 m, and `reserve_seat` holds his seat in the 12-combatant
  budget while the giant is near (the battles' reservation, `p34_reserve`, and `p34_make_room`); a chunk unload still
  despawns him, safe because his pursuit line lies within the streamer's keep distance. Rejected: exempting titans
  from the budget (a thirteenth combatant), a global LOD change.
- **The settlement changes behind the giant's back (A3-4).** His death sets his outcome at once (the quest, the
  reeve's thanks), but the reopened quarry (`world.quarry.reopened`: the works, the cranes, the carts, Millford's
  forge and stall) shows once the giant has gone beyond his line, or on any later load of his ground - not around his
  corpse. The flag is the territory's (`reopened_flag`), saved with the world's flags (no save schema change).
- **His fight in the world's balance (A3-5)**: the versus-size exponent stays 1.5 (against 17.7 m: x3.34 / 2.04 /
  1.33 / 0.91 at stages 3-6); his rage chains less tightly (phase 2's pause x0.75, the raging smash's windup 1.6 s)
  so a giant who has broken two plates has room to finish him; the shoulders' hurtboxes cover the slabs and the
  deltoid. The expert bot baits his charge into stone. `docs/BALANCE_LOG.md` "A3" has the numbers and what the bot
  still cannot do.

**A4 Milestone A finished: the topple, the Character menu, save schema 3, the intro** (`docs/systems/A4.md`):

- **A stage-5 giant beats Stoneback by breaking his legs, not by a number (A4-1).** His shin plates are breakable
  low targets whose `on_break` effect is `topple`: broken (or after 180 more damage to a broken shin, no sooner than
  6 s after he rose) he goes down on a knee for 6 s, his shoulders, back and brow lowered into a smaller giant's
  reach, every blow x1.15 and a Heavy x1.6 besides; he rises dazed (3 s before he strikes). The effect is data on
  the plate (`on_break`) and the record (`topple`), so the nine titans to come can topple, or not, by data. The
  lock frames his shins first at every stage (`lock_bias_m` -10) and never a knee on the ground; a swing may tilt
  down at them. Rejected: raising a stage-5 giant's reach or lowering his plates (a number tweak the owner ruled
  out), a grab of a kneeling titan (a 17.7 m body in the grab's machinery: FOLLOWUPS).
- **His body follows the kneel, coarsely (A4-2).** Each hurtbox and lock anchor carries its kneeling position,
  carried by its bone's rigid motion from the idle's first key to the kneel's last frame (the kit writes the bones
  into the creatures' manifest; the scene builder computes the positions); TitanEnemy lerps them by the down's
  weight every tick. Positions only: the boxes keep their size and orientation. Rejected: following every clip
  (every strike's frames would move the hurtboxes mid-swing, against A2-1's plain-value pick; FOLLOWUPS keeps it).
- **The balance is measured with the bot playing the titan's fight (A4-3).** TitanDuelBot strikes his shins in
  his recoveries, walks in for heavies while he is down and backs away as he rises; its abilities keep two heavies'
  stamina for his downs (`BotCombat.ability_stamina_floor`, 0 for every other bot: the world and Valley bots are
  unchanged). His health went 6,200 -> 16,000 because stage 6 topples him too; his rage comes after three plates
  (the shins and forearms break now) and his pause is 2.4-3.2 s. The numbers: `docs/BALANCE_LOG.md`, "A4".
- **Save schema 3 holds the expansion's fields; the flags stay (A4-4).** `act`, `titans`, `equipment` (the armour
  slots, empty), `settlements` and `cinematics_seen` are real fields (`ExpansionState`); `_migrate_2_to_3` fills them
  from the flags A3 wrote (`boss.stoneback.outcome` / `.defeated`, `discovered.stoneback_quarry`,
  `world.quarry.reopened`, `world.millford.*`), and every snapshot keeps them in line with the flags (never
  lowering), because the game's own logic (encounters, quests, the territory) still reads the flags. As 1 -> 2: in
  memory, the schema 2 file the backup, a newer file refused and kept. Rejected: moving the flags into the fields
  (every A3 reader would change, and a schema 2 build could not read its own flags back).
- **The intro plays where the giant first meets the world (A4-5).** On the world's first entry of a New Game - the
  "Skip to the Old Kingdom" start and the Valley's hand-over through the Kings' Door - not before the Valley's
  prologue: the prologue is the giant's youth, the intro the kingdom's story and the titans it leads to, and it
  ends on Millford and Stoneback, the first thing the world asks of the giant. Never on a Continue, never twice
  (`cinematics_seen`); again from the title's Watch the intro. A cutscene is a pausing screen over the live world
  (the HUD, the pause and the footer come from the screen stack), its timeline in ticks for a deterministic movie.
- **The Character menu is read-only and always open (A4-6).** It opens in a fight too (it pauses the game, as the
  map and the journal do); the inventory keeps its combat rule. What it shows is changed where it was (shrines,
  forges); the armour slots are shown empty until milestone B and the look's cosmetic `armour` slot is untouched.
- **No new sound (A4-7).** The intro's and the topple's cues are registered ones (the stone hum, rockfall, a huge
  body fall, the titan roar, Harrok's boss stinger, the stomp): the world's registered SFX seconds stay 169.86 of
  170, so decision 8's cap was not raised.

**B1 Functional armour, crafting and reforging from titan parts (milestone B opens)** (`docs/systems/B1.md`):

- **Armour is passives, not statuses, and turns shares (B1-1).** A worn piece's defence, poise, modifiers, perk and
  its set's bonuses go through `Combatant.set_passives` beside the talents' and the ancestry's (`Armour.modifiers`,
  merged by `PlayerProgression.rebuild_passives`); physical defence is armour points (a blow keeps 100 / (100 + A));
  weight is the one new key, `stamina_regen_mult` (2 % slower recovery a point beyond 3, at most 25 %). Unarmoured the
  armour adds no key: every pinned number, the soak and Stoneback's duels are as before. A full Iron set turns 13.8 %,
  a full Quarry set 23.1 % (the owner's 10-15 and 20-25 %), tier 3 x1.3. Rejected: a damage_taken_mult per piece (it
  would stack multiplicatively with the barrier's and ignore armour penetration) and stamina cost for weight (the
  heavies' cost is what a fight is paced by; recovery is gentler).
- **A piece fits every stage (B1-2).** Its numbers are shares (the same share of a blow at any size, the poise
  threshold the same at every stage while the blows' poise scales) and its mesh is skinned to the giant's skeleton,
  which play scales whole: made once, kept as the giant grows. Rejected: a fits-stage range per piece (re-crafting at
  each stage would be busywork without a design reason).
- **The Quarry set's stone is modelled (B1-3).** Flat-topped slabs whose feet hug the skin, iron straps and rings,
  rigid on their skin vertex's weights, built over the bare skin and over what may be worn under them (pushed by the
  layering table as the rings are), in a new index category `armour`; the cloth shader's kind 5 is cut stone with its
  iron in the mesh's band mask (UV2.y; 0 after the glTF's V flip). The Iron and Hide sets show the wardrobe's proven
  garments in their own dyes (only the nasal helm is new). Rejected: the skin pushed out to a plane (shells: its own
  normals and plane fits spiked at the shoulder's round; it read as a rounded rock, Stoneback's plates' own fault).
- **Titan stone is a forge's trait, unlocked by its settlement (B1-4).** `Forge.works` (from the world layout) and a
  recipe's `works` and `requires_flag`: Millford's quarry forge - lit when the quarry reopens - works titan stone; every
  other forge makes the Iron and Hide sets and says where the Quarry set is made. Later titans' settlements unlock
  their recipes the same way. Rejected: a parallel crafting station, and recipes by forge id (a list to edit per
  forge).
- **Titan parts only from titans, and a reason to break his plates (B1-5).** Stoneback stays dead (A3): his loot
  (heart-stone, four slabs, four quarry iron) plus a slab for each stone plate broken in the fight that kills him (the
  brow a quarry iron: `plates[].loot`), and once the quarry reopens two piles in its pit (four slabs, two quarry iron).
  Rejected: re-fighting him for parts (he stays dead) and parts per hit (farmable within one fight).
- **Armour goes on and off anywhere out of combat; forges make and reforge it (B1-6).** The Character menu's
  Equipment tab, under the checkpoint's own blockers (no fight, no enemy hunting the giant). Rejected: equipping at
  forges only (a trip to change a look) and in a fight (a menu as a combat tool).
- **Schema 3 holds it (B1-7).** `equipment.pieces` and `equipment.hidden` are optional keys of schema 3's reserved
  block: an A file loads with nothing owned, an A build reading a B1 file keeps its slots. No schema 4.
- **His sight is by line of sight (B1-8).** `TitanTerritory.sees` adds a sampled line from his eye over his home to
  the giant's chest over the world's ground: the hill round his pit hides a giant on its far side. Rejected: a shaped
  sight region (a polygon per titan to hand-author and keep in step with the terrain).
- **A perk is chosen, never rolled (B1-9).** Each piece names two or three of nine authored perks; the Reforge tab sets
  one (the set's perk cost a change). Rejected: re-rolls.

**B2 The Ogre King as a signature titan; the armour look pass** (`docs/systems/B2.md`):

- **His trophies are plates on P11a's fight (B2-1).** The King is a `TitanEnemy` on `OgreBoss` - his phases, chained
  combo, slam, charge, arena, checkpoint, flags and quest hooks untouched - and his five trophies (crown, bell, two
  wheels, keg) are `PlateRules` plates with the A-milestone's effects (stagger, topple, a weak point) and one new
  generic effect, `unbalance` (every later blow's poise x`poise_mult` for the attempt). His height stays P11a's 8.5 m
  (9.03 m to the crown's points; a stage-3 giant is 7.92 m): his reach, hurtboxes and lock were tuned to it.
  Rejected: a new boss record and scene (old mid-Valley saves name `valley.arena.ogre_king`), and a taller King
  (P11a's reach tuning would have to be redone for a fight a stage-2 giant must win).
- **The trophies are a depth, not a wall (B2-2).** An intact trophy keeps 25-40 % of a blow and none of its poise, so
  a new player's swings still stagger him in his recoveries; a small giant's lock frames only what it reaches
  comfortably (`lock_comfortable_only`: his knee at stage 1, as P11a's; the bell at stage 2) unless the player
  switches. The bot band is kept, not re-tuned: P17b's Valley batch (15 runs,
  seeds 1-3, every outcome, novice, assisted, an expert) before and after B2 - novice deaths at the King 0 of 14
  both, his damage a boss attempt median 0.86 -> 0.85 of the giant's health, the boss segment median 53.2 -> 52.4 s,
  assisted 0.21-0.26 -> 0.21-0.29, every run done; `tests/gate/test_ogre_king_fairness.gd` (stage 2, the novice with
  and without his trophies: 2 wins of 3 against 1, 39 s against 41 s, 0.92 of its health against 0.99).
  Rejected: plates that keep poise (a novice's stagger windows would close) and a lock that frames his crown or
  shoulders for a small giant (swings over its head miss).
- **His parts make a set at forges that work his trophies, after his fall (B2-3).** `works: "ogre_trophy"` on
  Thornwick's smithy and the Giantforge, the recipes' `requires_flag` his defeated flag - B1-4's pattern. The
  Kingsfall set is lighter than the Iron set (11.5 % against 13.8 %) and buys poise instead (+6, then 10 % more poise
  dealt): a stage-2-3 giant's set for staggering titans. Rejected: a third heavy set (Quarry already is one).
- **The armour look pass models what B1 dyed (B2-4).** Pieces conform to the skin by rays cast from inside the body
  outward, their iron is straps and rings on them (never a hoop round a limb), each part rides the skin under its own
  points, stiffened (`follow`), and a piece made for its own set's garments is built over them (`base_cover`) rather
  than pushed. Metal and leather pieces are smooth-shaded with box UVs and their iron in the cloth shader's band mask.
  Rejected: the B1 per-vertex rigid weights (they cut at the deltoid in a raised arm) and the layering push for
  plates over mail (it inflated them away from the chest).
- **His intro plays when his fight engages, once (B2-5).** On `boss_engaged` (the arena's gate closing), recorded in
  `cinematics_seen`, never twice in a session, skippable at once, never in a tool run; 13 s. Rejected: on entering
  Kingsfall (the causeway's prompt is there; a cutscene before the giant sees the arena hides the gate's lesson).
- **No new sound (B2-6).** The trophies' break cues are registered files re-pitched (`sfx.break.trophy.*`); the
  world's registered SFX seconds stay 169.86 of 170, the Valley's 108.57 of 110; the cap was not raised.
- **The Web budgets hold without a raise (B2-8).** A real `tools/build_web.sh`: the pack 45.35 of 50 MB, the giant's
  share 13.72 of 14.0 MiB (ten more modelled pieces), the people's and creatures' 13.84 of 14.0 MiB (his model 1.38 MB
  and clips, no LODs or shadow meshes). The people's cap was not raised to 15.0.
- **A titan's body stays five minutes (B2-7).** `ai.corpse_keep_s` (300 s for him and Stoneback) over the encounter
  director's own free time. A static corpse prop at the reopened quarry was not made (the world's chunk scenes would
  be rebuilt for it; FOLLOWUPS).

**B3 The Rootwarden, the Greywood's signature titan** (`docs/systems/B3.md`):

- **Regrowth is a plate's property, not his (B3-1).** Any plate may name `regrow` (after_s, over_s, health_frac,
  burn_sears); `PlateSet.regrow_step` runs every wound's clock each tick, fire (the titan burning) sears an open or
  regrowing wound for good, and a new generic break effect, `wither` (`on_break.block_s`), stops every clock; a phase
  may enter on a plate's break (`enter_on_plate`). The loot counts a plate broken once even if it grew back
  (`ever_broken`). Rejected: Rootwarden-only code in `TitanEnemy` (the later titans' plates would each need theirs) and
  plates that regrow at full health (a break would be undone; half is enough to make the fire matter).
- **He sleeps until struck or called (B3-2).** `dormant` (his AI off) until a blow wakes him or his territory engages;
  his territory's `wake_on_sight` off - a giant he sees only discovers the grove - and its engage trigger gated by
  `wake_flag` (`world.rootwarden.called`); `rooted_until_phase` 2. Rejected: waking on sight (a giant at the lookout,
  96 m off, would start a fight it cannot win below stage 5; the grove is meant to be looked at first) and a quest
  gate that keeps him unkillable (a strong giant may go straight to him: every stage completes by his rest).
- **His grove is a new layout kind of world parts (B3-3).** `grove` (trunk, root_arch, dead, fallen, pool, stumps,
  saplings) in the structures mesh, a flatten feature for the hollow, a new ride, and flagged scripted elements (the
  resin pots) through `FlagVisibility` wrappers - the chunks and nav layers rebuilt, a second build bit-identical.
  Rejected: modelled tree assets in the kit (more Web megabytes for scenery the low-poly world draws as well) and a
  separate level (the grove is meant to be found from the ride).
- **Wren's words follow the Matriarch's fate (B3-4).** Dialogue entries (no node conditions): unresolved, the blight
  first; slain or driven out, two calls in two texts, the same outcome (`called`: the hollow wakes him, the resin laid).
  Rejected: a third ending for him (he cannot flee or be spared: rooted, his rest is the only end the story allows).
- **Three new sounds and a raised world cap (B3-5).** The lash, the eruption and the regrowth are synthesised
  (`gen_world_sfx.py`); the world's registered seconds cap rises 170 -> 175 s for 0.15.0-m15 (172.86 used); the rip,
  the hurl and his music reuse Stoneback's and the Matriarch's. Rejected: re-pitching B2's trophy splinters for living
  wood (they read as planks).
- **The people's share rises to 16.0 MiB, the giant's to 15.0; the pack holds (B3-6).** A real
  `tools/build_web.sh`: the pack 47.24 of 50 MB; the people's and creatures' 15.26 MiB - over B2's 14.0, so its cap is
  16.0 from -m15; the giant's share 13.86 MiB (the Warden set's pieces), within 14.0 as built but 14.13 by the giant
  pipeline's conservative estimate, so its cap is 15.0 from -m15 (`build_web.sh`, `build_people.PEOPLE_SHARE_MIB`,
  `test_build_web_budget`, the tools' tests; the owner's allowance for the third titan). The page's download about
  62 MB. Rejected: dropping his clips' frames or his textures' size to fit
  14.0 (his bark is what the fight reads by).
- **Balance is set by the duels, not by tuning his plates (B3-7).** His powers and health were set so a stage-4 giant
  dies in every duel far from bringing him down, stage 5 wins the hard fight in 7-9 minutes and stage 6 wins most
  (BALANCE_LOG, "B3"); the plates' numbers (health, regrowth) were left where they read best in the fight (a shoulder
  open about 14 s, regrowing over 6 s). Rejected: an armour-free weak point that ends the fight early (the knot
  withers him; it does not end him).

B5 (the milestone B gate's fix-up; `docs/systems/B5.md`):

- **A titan duel starts the same whatever ran before it (B5-1).** Every titan duel starts with `TestWait.duel_start`
  (a whole second of Sim's clock, Sim reseeded) before its level is made; the duels used to wait for the whole second
  after the load, while the titan's AI already ran - Stoneback hunted the giant for 0-59 ticks set by the earlier
  suites - and the grove's duel fixed neither its tick phase nor Sim's streams. And each duel has its own physics space
  (`TestWait.duel_host`: the bodies of earlier fights freed from a shared space left its broadphase in another order,
  and a slide's contacts came out a rounding apart). Found with a bisection harness kept in the tree
  (`tools/duel_leak`, run by the test runner's `--suite=`). The aim deferral drops held swings older than
  10 s instead of clearing all at 64. Rejected: A2's warm-up duel (it hid the cause), resetting Sim's tick per duel (the
  game never does; the phase is a whole second either way).
- **His grove is made fair before his numbers are touched (B5-2).** The grove's dead trees have no solids (as on his
  test arena) and the four ring trunks south of his spot stand 46-48 m from him (34-43 m: within a step of his
  lash's reach there was no room to stand out of it). Rejected: moving him to the hollow's centre (his intro, his
  props and his lookout's view are placed round his spot), making the dead trees breakable (debris and a prop record
  for scenery the fight does not need).
- **A titan's strike reaches no farther than its telegraph shows (B5-3).** The Rootwarden's eruption's first burst
  3.25 m (5), Stoneback's smash's root ball 2.75 m (4.5): both had struck a giant that had stepped off the line drawn
  for it. Rejected: widening the telegraphs (tried for the smash: the bot still stood in the root ball's reach, and a
  9 m band down the whole line over-warns).
- **The duel bot plays the lock as a player does (B5-4).** Its lock-switch pick is kept until it breaks, grows back or
  goes out of reach (A5-1's rule for a player), a broken knot is not picked again, and in the Rootwarden's duels its
  evasions go the open way (a sphere of its size cast at its shins and middle). Rejected: the open-way evasions for
  every titan (the King's keg duel was measured with the old ones; FOLLOWUPS).
- **The numbers after the fixes (B5-5).** The Rootwarden's health 12,500 -> 11,500 and his phase-1 lash 58 -> 66 (stage
  4's phase); Stoneback's health 16,000 -> 13,000 (from the fixed start his stage 5 lost three of three). The grove is
  the Rootwarden's truth, the arena his cheap regression; both agree (BALANCE_LOG "B5"). Rejected: tuning the
  Rootwarden for the grove before it was fair (B4-4's reason), Stoneback's sweep or charge (A4's fight, unmeasured
  against a change of shape).
- **A titan's intro is written into the save as it ends; the creator shows the armour on a toggle (B5-6).** The intro's
  "seen" mark goes into the last checkpoint's document and the slot (no checkpoint is taken in a fight; the world stays
  as it was). The shrine creator's Armour toggle draws the worn armour over the preview; the record edited stays the
  giant's own. Rejected: a checkpoint at the intro's end (it would save a fight's start), the armour always shown (the
  clothes under it are what is edited).

**C1 Act one ends at the throne; the colossi (stages 7-8); the land beyond the rim (milestone C opens)**
(`docs/systems/C1.md`):

- **The growth track's tables run to stage 10 from one place (C1-1).** The size-gate physics layers of stages 7-10 are
  layers 10-13 and their titan gate bits 256-2048 (`PlayerGrowth.SIZE_GATE_LAYERS` / `TITAN_GATE_BITS`), read by the size
  gates, the schema's limits, the nav bake, the level record and the formation caps (`STAGES` 10); the masks of stages 1-6
  now hold the gates above them (8128 .. 7680), which changes nothing they meet (no collider stands on those layers in
  the Old Kingdom). Rejected: a second table for stages 7-10 (two sources to keep in step), reusing layer 9 for every
  gate above 6 (a stage-7 gate would stop a stage-9 giant).
- **Stages 7 and 8 continue the curve by the body scale (C1-2).** Colossus (78 ft, 23.77 m, level 13) and Great Colossus
  (96 ft, 29.26 m, level 15): every length x k (6.5, 8.0) from stage 6's, the capsule at stage 6's 0.196 of the height,
  speeds and turn rates easing on, the camera's arm to 50 m. No stage 9 or 10 record (the chain needs none; the menu shows
  their heights locked).
- **A stage's own requirement is data on its profile (C1-3).** `growth_requirement` (conditions, their refusals, the
  growth track's words, a placeholder note), asked by every shrine after its own conditions. Stage 7: act two begun and
  the Rimstone reached; stage 8: the Colossus's Trials (a PLACEHOLDER). Milestone D replaces both with the Frostbound
  and the Stormcaller slain (and stage 8's own standing stone): FOLLOWUPS. Rejected: per-stage conditions on the shrine
  (the story's titan requirement belongs to the stage, whichever stone grows it), a stage-8 profile gated off until D
  (the brief asks for content for 7 and 8 now).
- **The size multiplier keeps its curve over the track (C1-4; a deviation from the spec's cap of 2.5).** The spec's
  clamp bit from 28 m, so stages 8-10 would strike alike; the cap is 3.1, above stage 10's 3.02 (x2.32 / 2.55 / 2.78 /
  3.02 at stages 7-10). Nothing at or below 27 m changes (every enemy and stages 1-7). Against humans it changes nothing
  (they die to any blow); against the titans of milestones D-F their health is set for the stage that must win.
  Rejected: keeping 2.5 (growth past stage 8 would add reach and health but no weight), a steeper curve past 6.
- **No colossus navigation layer; the Hoarfell is built for the titan layer (C1-5).** The player never paths; the bots
  and titans use the titan layer (radius 4 m, height 19 m) and its gate bits; the new land has no passage under 40 m and
  nothing over a road lower than 45 m, so a stage-7 or 8 bot's paths fit its body; in the Old Kingdom a colossus steers
  itself and strides over what stops it. Colossus Stride is the stage-7 answer to walls: a vault over anything up to
  half the height, refused (before it leaves the ground) by a greater gate, a blocker, a cliff or no ground. Rejected: a
  colossus layer baked for the whole world (a fourth bake of 88 chunks, and the Old Kingdom's streets would have none
  for it anyway), a stride that ignores size gates.
- **The world grows north by three rows; the Old Kingdom keeps its chunks (C1-6).** `grid_min [0, -3]`: chunk (0, 0)'s
  corner stays, so ids, files, cells, saves' positions and `map.seen` flags are as they were. A land is a walkable rect
  with its own rim; the rims hand over where they meet, so the Old Kingdom's samples are unchanged but for row 0's
  unwalkable north edge (requantised by at most 8 mm into the lands' 16 mm step, which holds the 720 m Hoarcrown).
  Rejected: moving the origin (every chunk renamed and every map flag remapped), a second streamed level beyond a door
  (the rim would be a loading screen, not a gateway), a larger chunk or a coarser terrain cell for the land (the
  streamer, the nav bake and the seams assume one grid; three rows of 256 m chunks are 24 small files).
- **Trees are grass to a colossus (C1-7).** The scenery's trunks (cylinders no wider than 1.5 m) have their own body
  in each chunk (`scenery_trunks`); a giant with the `stride` permission has collision exceptions with them. Sight, the
  camera and every other actor meet them as before. Rejected: trunks on a new physics layer (every mask that names the
  world layer would change), non-solid trees for everyone.
- **A colossus does not trample stone (C1-8).** It steps over walls and houses with Colossus Stride and walks through
  trees; houses keep their stage-5 trample, palisades their stage-4. Rejected: trampling stone walls and longhouses (act
  one's factions' houses are offences, its quest props would break under a colossus walking through a town).
- **Re-kitted, not new: the rimkin (C1-9).** The Hoarfell's giant-kin are the rival giants' body at 16.5 m with Harrok's
  first-phase moves and a frost-pale look; its warband is the soldiers', archers' and crews' records under a faction of
  its own (`rimward`). No titan here.
- **The throne ends act one with a finale, then the end screen once (C1-10).** The throne's completion (every ending
  branch) plays `cutscene.act_one_finale` (28 s), begins act two and then opens the campaign's end screen as act one's
  ("Act One: The Giant King"; Continue points at the council and the Breach). The credits-like summary stays reachable
  exactly where it was. Rejected: no end screen (a 0.14 player's summary of their act one would be lost), the end
  screen first (it would read as the game's end before the rim breaks).
- **Older completed saves get the finale on their first Continue (C1-11).** `campaign.completed` without
  `act.two.begun`: the finale plays as the world is entered and act two begins after it, without the end screen (they
  saw it). Schema 3's reserved `act` holds 2; no schema 4.
- **Act one's settlements answer as data (C1-12).** `pledge_table.act_two`: each of six settlements sends or refuses aid
  by how act one left it (its oath and how it was won, its standing, Skarn's fate, Millford's, Harrok's), one flag and
  one line each, given once as act two begins; the rim council speaks the lines; milestone D consumes the flags.
  Rejected: a quest per settlement now (the brief: small but real), pledges recomputed later (an answer must not change).
- **XP: floors, not a rebalance (C1-13).** Act one's guaranteed XP gives level 12 at the throne and the bots measured 14-16;
  act two's thread floors the Breach at level 13 and the trials at 15, and act two's own XP before stage 8 (2,130: the thread to the trials 800, the trials 550, Maera 150, the discoveries 630)
  covers levels 13-15 (1,450). Act one's numbers are untouched.
- **The Web: 56 MB from -m16, the shares as at -m15 (C1-14).** The owner's standing permission (frugal: the Hoarfell's
  24 chunks, the rimkin's scene, the abilities' data).
- **The Hoarfell sounds and looks with act one's means (C1-15).** No new sample or texture: its music region uses
  the Drowned Steps' set and the Stonehold's wind (the world's registered 172.86 s unchanged), its ground a region
  `ground_tint` (the terrain blends it instead of the map's tint). The measured pack grew 0.6 MB; it would have
  fitted -m15's 50 MB.

**C1b The land beyond the rim, a look pass** (`docs/systems/C1b.md`):

- **The frost is the terrain's material, banded by world z (C1b-1).** The level's world block names a frost band
  (`frost`: from z -905 to -1000); north of it the terrain's shader builds scree, tussock, snow and streaked rock from
  the height, the slope and value noise; south of it the shader draws the vertex colours exactly as the plain material.
  Rejected: more surface classes in the chunks' cell colours (16 m cells, every chunk file rewritten, blocky), a
  texture set (new files, and a tiled texture repeats over a 1 km upland), a region-wide tint only (C1's: flat).
- **Scatter beyond the rim is merged, each piece its own shape (C1b-2).** A scenery rule with `merge` puts seeded
  pieces into the chunk's structures mesh: no draw call more, every boulder different, at the cost of bytes (the
  structures meshes 1.06 MB, were 0.30; each stone smooth within itself to keep its vertices few). Rejected: MultiMesh variants (a draw a variant a chunk on the Web's
  draw-call budget), one MultiMesh lump (C1's identical boulders).
- **Weathering is per part, in the vertex alpha (C1b-3).** A part's `weather` (or its element's) makes the chunk's
  structures draw with the frost stone material, which draws an alpha of 1 as the plain material; the Old Kingdom's
  chunks keep theirs. Rejected: one weathering material for every chunk (the whole world's look would move).
- **The Fallen King's solids follow his body (C1b-4).** The statue lies whole now (about 120 m), so its solids moved
  with it (legs, body, head, arm and hand; the plinth and shins as before); the titan navmesh and the reachability
  tests pass on it. The other works keep C1's solids (the toppled pier keeps a stump's).
- **A CPU particle's puff is its quad's size (C1b-5).** The compatibility renderer leaves the particle scale out, so
  DustBurst's quads are the puffs' size (cached per half metre) and the scale only grows them where it applies.

**C2 The Bastion Titan, the Broken Warden, at the toll fort's old keep** (`docs/systems/C2.md`):

- **A guard is a plate's property (C2-1).** A plate may name `guard` (arc_deg, yaw_deg, top_m, meter, heavy_mult,
  light_mult, ability_mult, open_s, stagger_s, regen_per_s, regen_delay_s): while the titan's guard is up a blow from an
  attacker inside the arc (turned yaw_deg toward his shield side), struck no higher than top_m, lands on that plate
  whatever region it touched (`PlateSet.catches` in `prepare`, `HitEvent.guarded`); the plate's reduction keeps the
  damage from him and its stone takes it; its poise, by the blow's kind, fills the meter; full, the guard breaks (a
  stagger of reason `guard_broken`, the guard open for open_s, `Events.titan_guard_broken`). An action's
  `guard_open` phases lower it (his bar's blow's recovery, the reel). One guard plate at most, and it must be breakable.
  Rejected: a Bastion-only block in `TitanEnemy` (the later titans with shields would each need their own), a guard
  that blocks every hit outright (the giant's blows would feel like nothing; stone chips and the meter are the feedback),
  a guard on the giant's own block rules (a titan's poise and the giant's are not the same scale).
- **Disarm is a break effect; a phase may drop a plate (C2-2).** `on_break.effect: "disarm"` throws the guard plate
  down (`Events.titan_disarmed`, the guard gone for good), and a boss phase's `drops_plate` breaks it as the phase begins
  (no stagger; its enter action plays). His shield's break enters phase 2 (`enter_on_plate`); at 35 % he throws it down
  himself, so every fight reaches the two-handed phase and his shield's loot. Rejected: a shield that cannot break (the
  brief's disarm), a phase that stays one-handed after the shield's loss.
- **The fort fights for the giant: rubble (C2-3).** A record's `rubble` (radius_m, stagger_s, poise_mult, for_s): a prop
  tagged `rubble` destroyed within radius_m of him falls on him - a stagger, his guard open as long, every blow's poise x
  poise_mult for for_s (`Events.titan_rubble`). The keep's two crumbling towers (`rubble_tower`, a scripted breakable
  kind) stand either side of his breach. His wall charge reels on his own walls (the charge's `on_wall`, as Stoneback's
  rocks). Rejected: a physical collapse of the chunk's walls (static structures, every chunk's nav), rubble that kills
  him (a cheese a stage-4 giant could use).
- **His height is 22.4 m (73.5 ft), the tallest titan yet (C2-4).** 1.19 x a stage-6 giant (18.9 m), above the
  Rootwarden (21.3) and Stoneback (17.7): the fourth titan is the first fought at stage 5-6 as the norm, so he stands over
  both; his shield's top (17 m) is under a stage-6 giant's swing at his helm, over a stage-5's. Rejected: 25 m+ (the
  stage-5 camera would frame his knees; the breach he stands in is 20 m wide).
- **He keeps his own old keep, beside the toll fort, not in it (C2-5).** The toll fort, its garrison, toll gate, tower
  archers and the crown's quests are untouched; the old toll-keep stands on the shelf 240 m north-east of it above the
  King's Road (a flatten feature, a road, a wall with a breach, ruins, two towers, an arch gate), its territory 80 m and
  his hunt 115 m short of the fort and the war camp. He sleeps standing in the breach (dormant; sight discovers the keep,
  the yard or a blow wakes him). Old saves that finished the fort's content meet him unchanged (his encounter forbids
  only his own outcome). Rejected: placing him in the toll fort's yard (its garrison, its quests and the bots' routes
  cross it), a gate that keeps him from under-grown giants (the warning post and Hode say he is deadly; he is).
- **The Bastion set and the Gate-bar: no new slot, one new passive key (C2-6).** Seven pieces, one a slot (works
  `warden_stone`: the keep's mason-forge, open once he has fallen); its identity is guard and poise: 2 pieces poise
  +12, 4 the new `block_stamina_mult` 0.6 (a block's stamina cost; `GiantPlayer.get_defense_state`) and armour +4, 7 his
  stone's 0.75 poise damage taken. The Gate-bar is a club in the weapon's slot (formation poise). His keystone is a
  trophy (one), his parts ashlar and gate-iron only (the loot panel takes 7 lines: `Hud.LOOT_MAX_LINES` 6 -> 7).
  Rejected: an off-hand shield (a new slot), a gate-oak material (an eighth line in the loot panel for one recipe).
- **The people's share rises to 18.0 MiB from -m16; nothing else (C2-7).** His model, clips and textures take the
  people's and creatures' files past 16.0 (the titans count there); the pack's 56 MB and the giant's 15.0 hold (the
  Bastion set's six modelled pieces: the giant's estimate 14.34 MiB). No new sound: his bash, sweeps and guard break
  re-pitch Stoneback's sweep and the existing clanks (the world's registered 172.86 s unchanged). Rejected: halving his
  clips' frames or textures (his stone and bar are what the fight reads by).
- **Balance is set by the duels, with a bot that fights a guard (C2-8).** `TitanDuelBot` learned the guard (heavies into
  it when it is nearly broken, else off his shield side and round), a crumbling tower beside him, and keeps the
  expert's rules; his numbers were set until stage 4 dies, stage 5 wins about two of three in three to six minutes and
  stage 6 wins (BALANCE_LOG "C2"). Rejected: tuning him for the bot's guard breaks (the bot flanks more than a human
  will; the guard is tuned for a player who stands and hits it).

C3, playability (the owner's five reports: the forges and waystones, the aim cursor, the inventory on I, a stiff giant,
no swing or hit sounds; `docs/systems/C3.md`):

- **The audio buses are made by count, never by add_bus (C3-1).** The root cause of the silent effects on the Web:
  `AudioServer.add_bus()` (at_position -1) reaches the engine's JavaScript copy of the bus graph as `Bus.addAt(-1)`,
  which moves the new bus to the front (`splice(-2, 0, bus)`): Master stops being bus 0 and the next `set_bus_send`
  unplugs it from the speakers into a send loop. Every Web Audio sample - every SFX and UI cue - was silent in the
  browser since P19; the music and ambience streams (mixed by the engine's worklet straight to the speakers) played,
  which is why no check noticed (the Web audio check measures the Valley's music). `AudioDirector._ensure_buses` raises
  `AudioServer.bus_count` (the page's `Bus.setCount` appends in order). The Web proof is `tools/web/sfx_check.mjs`.
  Rejected: patching the engine's JavaScript in the build (the template is the stock 4.6.3), a bus layout resource
  (the same buses, made earlier, and a second place to keep them).
- **A cue at the giant plays on a near voice (C3-2).** A 3D player starts its sample at gain zero and pans it on its
  next physics frame (on the Web the gains are set a frame after the source starts): the first 16-40 ms - a hit's or a
  footfall's whole transient - were lost from every sound at the giant. A 3D cue heard within its class's unit distance
  now plays on one of eight 2D `near_voices` on the SFX bus at the level the 3D model gives it there (no panning: it is
  at the giant); the threat and alert classes are `directional` and stay 3D. Rejected: delaying every 3D play a frame
  (a lag on every hit).
- **Swings carry the giant's size; one new sound (C3-3).** The whoosh is pitched by his height (the cue's `size_pitch`
  was never given it for the player) and from stage 4 a mass layer (`sfx.swing.mass.light` / `.heavy`, procedural in
  `gen_world_sfx.py`, 1.35 s registered) plays under it, +5 dB a doubling of his height over 10 m, at most +6. The
  world's registered seconds 174.21 of 175: the budget is not raised. The per-material impacts (flesh, armour, wood,
  stone, iron, a guard's block) and the stage 1-8 footfalls existed and were silent only by C3-1.
- **The swing plan is the one answer of the swing and the aim indicator (C3-4).** `PlayerAttack.swing_plan`: the lock,
  else what the screen centre's ray meets (a hurtbox, a breakable, or the body where it meets the ground, pulled in
  within 0.6 m + 6 % of the giant's height - only what the giant may target, never a villager beside the cursor), else
  the soft target. The swing turns to it (at most 40 degrees off the camera; a bare point never turns it: the shoulder
  camera's parallax), tilts toward it - a low body by tilts below the stage's default (to -30 degrees, as A4 did for
  shins), a titan's plate by the plate under the cursor (which `HitFactory._aim_point` now aims at as it aims at a
  locked plate) - and the plan sweeps the arc as the runner will, so the HUD's brackets show what will be struck.
  Rejected: moving the crosshair to the predicted strike point (the camera's aim must stay the screen's centre for the
  projectiles), magnetism toward anything (a villager would be pulled in).
- **I is the inventory, C the Character menu, one state (C3-5).** I opens the inventory (the worn slots round the giant,
  his numbers, the bag grid with drawn icons and counts, "NEW" on what came since it was last looked at); C the
  Character menu (Giant, Attributes, Equipment, Titans, Materials). Both put armour on and off through the same rules and
  the same `GameSession.expansion.equipment`; the inventory opens the Character menu at its Equipment tab. The "new"
  marks are the session's (no save change: schema 3 stays). Rejected: I as a sixth tab of the Character menu (a pad's
  Back and C's Y would open one screen at two places), a weight or slot limit on the bag (nothing in the game spends
  room).
- **The forges and the waystones wear built looks put on at run time (C3-6).** `scenes/world/smithy.tscn` and
  `scenes/world/waystone_monument.tscn` (tools/builders/forge.gd with tools/landmark_mesh.gd; one landmark material)
  are put on by the `Forge` and `Waystone` scripts over the old boxes (kept as the only solids), so every one - the Valley's,
  the world's chunks', the Bastion keep's mason-forge, the forges that work titan stone - shows them without a world
  rebuild. A waystone's runes are dark while shut, pulse faintly until reached and burn with a turning ring and a 90 m
  beam once known; a forge is lit (coals, flames, light, smoke, embers) or cold. The HUD's place marker names them on
  approach; the map and compass draw a standing stone and an anvil. Rejected: rebuilding the chunks with new kinds (64
  chunks, their navigation and the index for a look), one scale per stage (a forge does not grow).
- **Turns ease, an unlocked swing turns into its blow, an attack press waits 0.25 s (C3-7).** The stiffness had three
  causes in the motor and the controller: turns ran at a constant rate and stopped dead, an unlocked swing snapped the
  body round in one frame, and a light pressed early in a swing was dropped after 0.15 s. A turn now builds at 6 x the
  stage's rate a second and eases out (7 / s of what is left); an unlocked weapon swing turns through its windup and
  faces its blow by the windup's last tick (so the arc and the aim indicator agree); a light or a heavy is buffered
  0.25 s (`CombatController.ATTACK_BUFFER_TICKS`), every other request 0.15 s. A locked swing still faces its target at
  once (the titans' duels), and the bots (BotCombat, TitanDuelBot: `PlayerAttack.bot_controls`) keep the aim, the turns
  and the 0.15 s buffer they were tuned with - a first full check had the duels' tables move with them (the Ogre King's
  keg, a stage-6 Bastion seed, Stoneback's armour comparison). The soak (the autopilot, a player's controls) changes
  (40 attacks, 34 hits resolved, 4 kills, 2 fence breaks, 7,201 frames, 0 errors; C2: 41 and 33). Rejected: a longer chain window (it would
  change the combos' damage per second), slower big-giant swings (the duels' timing).

C3b, the playability follow-up (C3's gaps against the owner's request: what stands at a big giant's feet, the motion,
the landmarks at every size, the Web's music holes, the near sounds' placement; `docs/systems/C3b.md`):

- **A press at what stands below the swing stamps or stomps on it (C3b-1).** The weapon is a segment from a shoulder
  15-23 m up at stages 6-8 (and every weapon is carried past its fit at 7-8), so no arc comes down to the toes. When the
  swing plan aims at a body whose top stands at most half the giant's height and the swing would not strike it - or,
  from stage 5, a body at most 0.14 of his height within 0.45 of it, which the swing would strike as a chop at the
  ground beside his toes - the plan is a stamp (a light: `ability.low_stamp`) or a stomp (a heavy:
  `ability.low_stomp`), hit shape `foot_stamp`: the near foot comes down where the target stands (within 0.42 of his
  height of his middle), a pulse there on the first active tick (radius 0.10 / 0.15 x his height). The plan predicts it
  as the runner strikes it (the indicator says "Stamp" / "Stomp" and rings the foot's place);
  `CombatController.variant_resolver` starts it in the press's place, the light chain going on. Only a player's: the
  bots keep their swings. Rejected: arcs tilted down to the ground at stages 6-8 (every swing would chop the ground at
  his feet and the duels' arcs would change), a kick (a horizontal sweep at shin height reaches the same men less
  surely and reads as a smaller giant's move), letting the swing strike through the ground (the tested segment and the
  visible weapon would disagree).
- **The camera looks down to -84 degrees, coming in over the head (C3b-2).** Past -66 the shoulder offset narrows to
  35 % and the pivot moves 0.7 capsule radii ahead, the head hidden past 60 % of the way, so the screen's centre falls
  before the toes, past the chest. TitanDuel gives stages 7-8 the titanforged club (it gave them the oak club, a
  stage-2 twig). Rejected: a separate "look at the feet" camera mode (one more control), widening the shoulder offset
  (the cursor's bearing then swung 50 degrees off the giant's facing).
- **The feet are planted; the body leans; blows follow through (C3b-3).** The slide was the gait's bookkeeping: the
  walk weighed in by the normalized speed (half a stride at half a colossus's speed, the body at full) and its phase
  covered 1.6 m a half stride against the clips' 1.45 m. Now the walk's weight comes in by 0.9 m/s per k, the phase
  covers the clips' step times that weight, and a foot the clips set down is held at its world point by a two-bone solve
  until they lift it; the body leans from the ankles into its acceleration (at most 6 degrees); a blow carries past its
  arc's end; a combo's next blow winds up from where the last left the arm. All presentation (the tested arc is the
  ACTIVE phase's). Rejected: new start / stop / turn clips (the clips were not what slid: the measured slide was the gait's bookkeeping,
  and the pose brain draws the weight from the motion itself), inertia in the motor (the duels' and the bots' timing).
- **A landed blow holds; the camera kicks by size (C3b-4).** The player's light, heavy, stamp or stomp that lands
  pauses its timeline for 2 ticks at stage 1 to 5 at stage 8 (a heavy 1.5 x, at most 8), the camera dips and drops by
  his size, the shake grows to 2.2 x at stage 8. The bots never hold (their duels were tuned without it). Rejected:
  `Engine.time_scale` (it slows the whole world and the streaming), a presentation-only freeze (the visible weapon would
  lag the tested one and then jump).
- **The landmarks reach as far as the draw calls allow; the HUD carries them beyond (C3b-5).** An open stone not yet
  reached shows its beam unlit (grey, faint) from 150 to 300 m - farther put three views of a new game over the static
  world's 40 calls at low; a known one's beam 2.4 km as before; a lit forge's smoke a soft pale column to 900 m. The
  HUD's place marks reach 600 m + 40 x his height with an icon, a name and a distance (grey for an unreached stone), one
  size on the screen at every stage, their words laid out clear of the HUD's top messages and of each other. The plinth,
  the chimney, the back wall, the trough and the lean-to's posts are solid (the Valley's corridor and revisit tests
  pass). Rejected: landmarks scaled to the giant's stage (a forge does not grow), a fire's glow that keeps its size on
  the screen (one more draw call a lit forge: over the budget), raising the draw-call budget.
- **Near voices are 3D, started inside a physics frame (C3b-6).** A 3D player pans in its physics processing; a start in
  a frame's processing was panned a frame late, which on the Web cut the transient (C3-2's reason for 2D near voices).
  The near voices are 3D again (their unit distance where the source stands, +3 dB for the pan law), their physics after
  the simulation's, and a start asked for outside a physics frame waits for the next (at most a frame). The giant's own
  swing and its mass layer are heard by the `player` class (his size's distances): from stage 6 the human class put his
  shoulder beyond its unit distance from his own camera and the whoosh fell under his footfalls. A blow's stack of near
  voices (thud, hit, cry, fall) is lowered 2 dB a voice within 40 ms (at most 6) and the stamp's thud sits 4 dB under
  the blow: at stages 4-6 such stacks peaked over 0 dBFS. Rejected: the stream
  path for near voices (the Web's main-thread mixer starves with the frames, as the music does), panned stereo copies
  of every near file (the Web's live sample bytes), turning the footfalls down (they are what a big giant should hear).
- **A music hole inside a long page frame is the main thread's (C3b-7).** The world check's unexplained holes (C2, C3)
  are the software renderer's: frames of 350-800 ms, 79 % of the recording silent, one hole per stall; the frame's
  mixing lands in parts, so a hole can end with no read handled at its end. `placeHoles` places a hole no read ended
  inside a page frame longer than the stream's buffer on the main thread; one among frames within the buffer stays
  listed; `--strict` fails every hole. Rejected: a looser time tolerance or a shift search (a 760 ms shift matched a
  hole to a stall only by uniqueness - no principle), dropping the music criterion.

C4, settlement development (milestone C's last content item: Last Hearth's three tiers, the older settlements'
second; `docs/systems/C4.md`):

- **A settlement grows by tiers, a tier by projects, a project by giant-shaped needs - and the giant raises it himself
  (C4-1).** A record per settlement (`data/settlements/`, schema `settlement`); a project's needs are loads carried to its
  site (`haul`), materials given from the pack (`give`) and deeds done in the world (`deed`: any quest condition); once
  every need is met the giant raises it at its site (E), and the tier comes with its tier's last project. `SettlementRules`
  is pure; `SettlementWork` is the live side. Rejected: buying a tier in a menu (no reason to be a giant), a timer (the
  owner asked for work), deeds alone (the world's existing fights would have been relabelled, nothing new done).
- **A load is carried in both arms by a component of its own (C4-2).** `PlayerHaul`: taken up at a `HaulSource`, set down
  at the site that wants it (else put back where it was taken), slower (0.7 of his pace), his blows refused, put back on a
  stagger, a grab, death, travel or an unload, never saved (the deliveries are); the grab's two-handed hold pose and a
  load mesh scaled by his height (a drum of the old kings' stone, a great pine). A source refuses when no work being
  earned wants its load. Rejected: the grab's machinery (it holds combat entities, with a 5 s timeout), physical loads in
  the world (streaming, determinism and saves for a box the giant drops).
- **The state is schema 3's settlements; the world's flags are what the world reads (C4-3).** Each settlement's projects
  (`hauled`, `given`, `raised`) are an optional key of `ExpansionState.settlements[<POI>]` - an older file has none, an
  older build drops it - and every change is written to the world's flags too (`<prefix>.tier`, `.tier_<n>`,
  `.<project>.raised`, `.<project>.<load>_<n>`, `.tier_<n>.settled`), which the FlagVisibility elements, forges,
  waystones, encounters, dialogue and quests read; a level's load mends a flag the state holds and the world lacks, the
  tier the flags say raises the state's (never lowered either way). No schema 4: nothing of schema 3 changes meaning.
  Rejected: the flags alone (the brief asks for the save's settlements), the state alone (every reader of the world would
  have needed the session).
- **A tier's work shows when raised; its life comes behind the giant's back (C4-4; A3-4 generalised).** The work stands at
  once (he raised it); its folk, fires, smoke, banners and garrison come when `SettlementWatch` finds him beyond the
  settlement's `settle_m` (or on a later load). The older settlements' titan aftermaths are their first tier as `auto`
  projects, raised by their folk the same way. Rejected: everything at once (a camp full of people popping in around his
  feet), only on a reload (a player who walks away and back would see nothing until a death).
- **The garrison fights beside the giant through Sim's hits, not by its own brains (C4-5).** `SettlementGarrison`: a post
  per firing step, manned from its tier once that tier's life has come and while its archer (a friendly encounter's) lives,
  looses at the nearest hostile (never a titan) on a fixed interval; the arrow's hit lands through Sim's resolution as the
  garrison's (no XP, no loot). The Rimward's raid (`event.hearth_raid`, from tier 1) is where its tier matters: none at
  tier 1, four archers at 2, six and the beacon's great bow at 3. Rejected: friendly soldiers fighting with their brains
  (the team rule lets an enemy's blows reach only the player's team; a team of allies would touch every pinned combat
  rule and the duels), a raid only at the last tier (the tier would not matter in it).
- **The look is a man's camp at a giant's feet, of the place's own stuff, grouped by tier (C4-6).** Dry-stone in courses,
  turf, timber, hides, the king-stones he carried, weathered by the frost material beyond the rim; each tier's work and
  life a few flagged elements (one mesh each), none solid (the folk's navmesh is as baked at every tier); the flagged meshes
  compressed beside the structures meshes (inside the props scenes' text they took the world's data to 5.50 of 5.0 MB; it is
  4.94). C1's canvas tents are hide tents (their roofs drew half-culled under the frost material); C1b's smoke is unshaded
  (a puff with the sun behind it drew black). Firelit stills use a capture-only dusk (the game has no night). Rejected: a
  modelled settlement in the giant's kit (Web megabytes for scenery the world draws), solid walls (a navmesh per tier).
- **Three new sounds; the world's registered SFX cap 175 -> 180 s (C4-7).** A load set down (two variants), the work raised
  and the hold's horn at a new tier, synthesised in `gen_world_sfx.py`: 179.21 of 180 s. The garrison's arrows and the
  carried load's lift reuse registered cues. Rejected: the war horn for a tier (it means a raid), the gates' answers for
  the raising (too short to carry a roof-tree's weight).
- **The older settlements develop by one project each (C4-8).** Millford's masons' hall, Thornwick's bell hung, Hollowmere's
  heartwood hall and the toll-keep's mended breach (with its waystone): each after its titan's aftermath, each a load or a
  gift of its own titan's parts, each a visible change and a trade. Rejected: three tiers everywhere (the brief: smaller).
- **A colossus forge tier (C4-9).** The Colossus Anvil at Last Hearth's tier 3 rimforges a titanforged weapon into one that
  fits stages 7-8 (`colossus`, ranked above `titan`; five `*_rimforged` weapons, x1.15 damage, 0.15 m longer), C1's
  FOLLOWUPS row. Rejected: raising the titanforged weapons' fit (no reason to go to the anvil).
- **The settlement panel is a builder's board, a Character menu tab and the map (C4-10).** The board beside the steward
  opens it; the Character menu's Settlements tab summarises every settlement found and opens its panel; giving and trading
  are refused in a fight; the map shows a roof and a pip per tier. Rejected: the steward's dialogue as the panel (dialogue
  cannot hold a project's state or a Give button).
- **The default tier back under 75 s by moving suites (C4-11).** Nineteen default suites to the slow tier, three slow route
  walks to the gate (default 63.7 s, slow under 480 s); none dropped. Rejected: shortening suites (coverage).
- **The tier-2 waystone stands at the foot of the Colossus Steps (C4-12).** Not on the Hoarwatch above them: tier 2 can
  be earned at stage 6, and a waystone above the steps' stage-7 gate would carry a smaller giant past it (the
  reachability suite caught it). Rejected: a stage-7 condition on the stone (a waystone that shows but will not take you).

D1, the Frostbound Titan (milestone D's first package: the fifth signature titan on the Rimeglass over the Hoarwatch;
`docs/systems/D1.md`):

- **He is 28.0 m (92 ft): over a stage-7 giant, under a stage-8 (D1-1).** The brief asks for a titan taller than the
  stage-7 giant (23.8 m) that a stage-8 giant (29.3 m) beats; at 28 m his crown is out of a stage-7 giant's reach but
  when he kneels (the ice, a greave). His silhouette is a stoop and a serac crest, not the Bastion's wall or the
  Rootwarden's tree; his face and voice are his own. Rejected: 32 m or more (a stage-8 giant could not reach his
  crown standing), a reskin of the Bastion (the brief).
- **The cold is a pool on the giant, rime, that freezes him at full; a heavy blow shatters it (D1-2).** `PlayerRime`
  (0-100): slows him as it builds, freezes him fast for 2.2 s at full (no dodge, jump or sprint), drops to 55 after;
  each heavy sheds 12 and breaks a freeze; it decays by itself and fast by a fire. The giant's stage scales what he
  takes (stage 6 x1.5, 7 x0.85, 8 x0.55): the lethality curve's main lever, and the brief's "a bigger body keeps its
  heat". Rejected: damage over time (the other titans' damage already does that; the cold should change what you can
  do), a freeze broken by button-mashing (no input of its own; the heavy is the game's existing verb).
- **The arena is a frozen tarn whose ice breaks (D1-3).** `IceSheet`: cells whole, cracked, open; his fist, serac and
  nova crack it, so do the giant's stamps; a cracked cell under his next step opens; stepping into open water takes him
  to the knee (a 4.5 s down; 20 s before it can again); open water rimes a wading giant and refreezes thin after 45 s.
  Deterministic (state changes only on simulation events; refreezing read lazily by tick). Rejected: physics ice (no
  determinism, no seeded duel), a scripted "ice break" phase (the brief asks for a mechanic, not a cut).
- **Fire is the preparation, and the lead brings it (D1-4).** Two balefires on the tarn's shore (`WarmthSource`, 22 m)
  thaw rime fast; they are lit only once Maera has sent her watchers (`lead.frostbound.hearth`). A giant who finds the
  tarn without the lead fights without them. Rejected: a consumable (no item economy for one fight), a fire the giant
  carries (the haul's hold forbids blows).
- **A new land joined to one other, not a bigger Hoarfell (D1-5).** `rimeglass` is a `zone` of the Hoarfell (its
  region, weather and music) with `joins`: the bounds walls open only where it meets the Hoarwatch. The world builder
  learned both (`features.gd`, `world.gd`). Rejected: stretching the Hoarfell's rect (its rim and the C1 decisions'
  samples would move), a separate region (a loading boundary and new music for one shelf).
- **The lethality is tuned on the cold, not on his damage alone (D1-6).** The duel's levers, in order: the stage
  factors on rime, his breath's rime (power 5, rime 13), his fist (85) and rake (60), his health (14,000; first
  16,000), the phases' auras (not while he is down: an aura on a giant beating on his kneeling body turned
  stage 7 into three losses). Measured: stage 6 dies 3 of 3, stage 7 wins 2 of 3, stage 8 wins 3 of 3 (BALANCE_LOG
  "D1"). Rejected: a stage gate in data (the Steps already gate the walk; the duel shows the body cannot do it).
- **His parts pay for one set and the maul from one kill, at Last Hearth's titan forges (D1-7).** Seven shards, two
  capstones, the Heart-ice, plus each broken plate's own; the set's seven recipes and the Rime-maul's need the forge
  tier `titan` and the works `frost_ice` (the Hearth's forge from tier 2, the Colossus Anvil). A forge's row for a titan
  forge's recipe says "elsewhere" (as a recipe of other works). The set's passives are cold ones (rime taken x0.75,
  then x0.6 more, at 2 and 7 pieces) and the maul's perk is `chill` (heavies slow what they hit). Rejected: the trinket
  as the cold passive's only home (the set's two-piece is earlier and helps sooner).
- **Sound by reuse, re-pitched (D1-8).** His voice is the Hoarfell matriarch's calls an octave down; his steps, ice
  cracks and breath are registered cues re-pitched in the cue banks; the boss music is Harrok's (the region's). The
  world's registered SFX stay 179.21 of 180 s. Rejected: new synthesised cues (0.79 s of room).
- **The world's data cap 5.0 -> 5.4 MB (D1-9).** The Rimeglass (its chunk's terrain, the seracs, the cairn, the camp's
  flagged pieces, the trophy) took the world's data from 4.99 to 5.19 MB, measured by `test_world_data`; a heavy
  rimstone aftermath piece was cut to stay there. 5.4 leaves 0.21 MB for milestone D's next land. Rejected: cutting
  older lands' meshes (outside this package), leaving the cap (no room for the land the brief asks for).
- **No stage 9; the Stormcaller is a lead only (D1-10).** The growth track is untouched (stage 8's condition stays C1's
  placeholder). After his fall Maera tells of the storm over the Drowned Steps (`quest.stormcaller_lead`: look from the
  Breach's top, `lead.stormcaller.seen`). Rejected: growth from his fall (the brief).
- **Last Hearth's stone ring is left walk-through (D1-11).** Solid flagged walls need the folk's navmesh baked per
  tier (Cgate's row): not cheap. Left in FOLLOWUPS. Rejected: solids without a navmesh per tier (the folk would walk
  into them; the raid's men would stand outside).
- **His tests sit where their cost puts them (D1-12).** The cold's rules in the default tier (87 checks, about a second),
  his fight's scripted blows in the slow tier, the world and the duels in the titans' tier. The titans' tier gains
  about three minutes (906 s -> 1,095 s, measured; corrected in D2 from "about four": nine 600 s-capped duels that end
  in 2-6.5 minutes each, the world suite), inside check.sh's 25 minute warning; no suite moved or dropped. Rejected: duels in the gate tier (they are the titans' measure).

D2, the Stormcaller (milestone D's second package: the sixth signature titan on the Stormstair at the top of the
Drowned Steps; `docs/systems/D2.md`):

- **He is 34.0 m (111.5 ft): over a stage-8 giant (D2-1).** The brief asks for a titan bigger than the stage-8 giant
  (29.3 m) that a stage-8 giant beats more often than not; at 34 m his crown is out of reach standing and in reach when
  he kneels (grounded, a greave). His silhouette is the rod standing over his head and the great bell on his back - an
  upright bell-warden, not the Frostbound's stoop, the Bastion's wall or the Rootwarden's tree; his face (a long jaw,
  braided beard, lightning scars) and his voice are his own. Rejected: a lightning elemental without a body (the
  titans are giants), a reskin of the Frostbound (the brief).
- **The storm's rule is water and height: a shock through water by the square of the share under it (D2-2).** A bolt
  that strikes water at least 0.8 m deep shocks every body standing in water within 32 m by (wet share / 0.25)^2 (at
  most 1.6 x); the share is depth over the body's height, so the same pool is to a small giant's hip and a big one's
  shin. Wading slows by 1.25 x the share. The square makes size the lethality curve's lever (stage 7 takes about 1.5 x
  stage 8's shock in the same pool). Rejected: lightning that only hits where it strikes (no use of the water or the
  height), a "wet" status that lingers (no reading of the ground: the brief asks for the place).
- **The water is a world element over the builder's basins, not a new terrain kind (D2-3).** `StormWater` (kind
  `storm_water`): ellipses with a surface height over whatever ground the builder made; depth = surface - feet. The
  same node drives the test arena. Calm once he has fallen. Rejected: reading the world's water planes (they carry no
  depth and other lakes would shock), a grid of cells (the pools need no state).
- **His arena is three pools on terraces at the Drowned Steps' top (D2-4).** The Bellmere (6 m: deep enough to ground
  him), the Stepmere (3.2 m) and the Lowmere (2 m), cut into the slope with natural shores (basins shelving from a 10-12 m
  shore, flatten circles blending 20-26 m, rock humps): dry ground between them is the counterplay's place. He stands on
  the dry north shore: a giant must come to the water. Rejected: one big lake (no dry ground near, no choice), a walled
  arena (the brief: natural terrain).
- **The storm's look is light, fog, streaks and far bolts within the Web budget (D2-5).** `StormWeather` darkens the
  WorldEnvironment's colours and the sun by the camera's distance, adds fog, one CPU particle system of additive
  unshaded streaks (no dark quads: no black squares), far bolts with a flash and their thunder delayed by distance; the
  world's far `storms` clouds; it clears over 14 s after his fall. Rejected: GPU particles and screen-space rain (the
  compatibility renderer), a skybox swap (a seam at the storm's edge).
- **His lethality is tuned on the shock and his health (D2-6).** In order: the shock's square law and reference share,
  his health (12,500 -> 11,000 -> 10,000), his blows scaled by size (exponent 2.0), the bolts' telegraph (2.0 s) and
  lead (0.3 s), the gust's knockback by size, the grounding (4.5 s, 16 s cooldown). Measured: stage 7 dies 3 of 3 (him
  at 15-33 %), stage 8 wins 2 of 3, the stage-9 profile wins 3 of 3 untouched by death (BALANCE_LOG "D2"). Rejected: a
  stage gate in data (the brief asks the body to decide).
- **His parts pay for one set and the Bell-hammer at Last Hearth's titan forges (D2-7).** The Lodestone, seven drowned
  bronze, two tines and each broken plate's own; recipes at forge tier `titan`, works `storm_bronze`. The set's passives
  are the storm's (shock taken x0.7, then x0.6 more; wading slowed half as much at seven pieces), the hammer's perk is
  `ring_through` (heavies on a foe in water x1.5). One kill with two plates broken pays for all (a test). Rejected: a
  lightning weapon that shocks (a second storm on the giant's side muddles his).
- **Sound: new storm cues and his own voice; the world's SFX cap 180 -> 195 s (D2-8).** Thunder near and far, the shock,
  the gale and the Stormcaller's voice (attack, hurt, death, roar), synthesised in `gen_world_sfx.py` (2.0 s each at
  most), and the Steps' rain loop: registered world SFX 179.21 -> 190.79 s; all imported audio 9.33 -> 9.48 MB (cap 9.5
  -> 9.8 MB); the world's audio share cap 5.5 -> 5.7 MB (5.55 MB). The boss music reuses Harrok's set
  (`music.boss_harrok`, the region's), no new music. Rejected: re-pitched reuse (D1's way: thunder and a bell-warden's
  voice have nothing to reuse), new boss music (the budget).
- **The people's share cap 18.0 -> 19.5 MiB (D2-9).** His model, clips and textures add about 1.4 MiB (the estimate
  17.39 -> 18.78 MiB; the build's real share 17.78 -> 19.10 MiB). The pack stays inside its 56 MB (54.78 MB). The giant's share stays under its 15.0 (14.73 with the
  set's six pieces). Rejected: a cheaper body (his silhouette is the brief), cutting other creatures (outside D2).
- **No stage 9; Harrok is a lead only (D2-10).** The growth track is untouched. The duels' stage 9 is a test profile
  (`TitanDuel.stage9_profile`: stage 8's lengths x116/96, Rimforged club, level 17) to show the numbers are outgrown.
  After his fall Maera tells the rumour of Harrok's banner on the road (`quest.harrok_lead`: look in at the Moot,
  `lead.harrok.seen`). Rejected: growth from his fall, building Harrok's return (the brief).
- **The world's answer is the storm clearing and a trophy (D2-11).** `boss.stormcaller.defeated` calms the water and
  clears the storm (light, fog, rain, far bolts, the rain loop); Maera's `storm_fallen` sets `world.last_hearth.storm_told`,
  which raises the Lodestone on its plinth at Last Hearth. Rejected: changing the pools' level (a chunk rebuild per
  flag).
- **The tarn thaws in place (D2-12).** D1's tarn waited for its chunk's next load; `IceSheet` now melts each cell over
  about 8 s (jittered) from the flag while it is loaded, its open water the storm water's shader with ripples. Rejected:
  a single fade (the cells' ice would vanish at once).
- **His tests sit where their cost puts them (D2-13).** The storm's rules in the default tier, his fight in the slow
  tier, the world suite and nine duels in the titans' tier; no suite moved or dropped.

D3, stage 9 (milestone D's third package: the Elder Colossus, 116 ft, and the growth track's requirements made real;
`docs/systems/D3.md`):

- **Stage 9 continues the curve by the body scale (D3-1).** `growth_09` (Elder Colossus, 35.36 m, level 17): every length
  is stage 8's x116/96 (capsule 6.92 m, the same 0.196 of the height; reach 25.4 m; step 3.75 m; dodge 11.5 m), speeds and
  turn rates ease on (walk 9.6 m/s, turn 140 deg/s, acceleration 10), health +1,500 and stamina +80, the size multiplier
  x2.78 (C1-4's curve). The camera's arm is 42 m (1.19 heights, a little closer than stage 8's 1.23, so the ground stays
  big under him; zoom 32-60 m, `CameraRig.MAX_ARM_M` 50 -> 60), the pivot at 0.915 of the height as before; arcs tilt
  -33 degrees (the schema's floor -30 -> -40). Steps are stage 8's files re-pitched (x0.68, +1.5 dB). No new permission:
  what stage 9 adds is its size (D3-4). Rejected: a camera at stage 8's ratio (43.5 m: the farther the arm, the smaller the
  ground under him reads), a new body or textures (the body scales uniformly: no stretched texture, hair or beard).
- **The requirements are the story's (D3-2).** Stage 7 keeps act two and the Rimstone (the Frostbound is fought at stage
  7, so he cannot gate it); stage 8 asks the Frostbound Titan slain (`boss.frostbound.defeated`), stage 9 the Stormcaller
  slain (`boss.stormcaller.defeated`), each refusal saying what is still needed. C1's placeholder (the Colossus's
  Trials) is gone from the gate; the trials still teach stage 7 and floor level 15. A save keeps its stage whatever it
  asked when it grew (a restore never asks a requirement): 0.16 saves grown to 8 on the trials stay 8; schema 3, no
  migration. `quest.elder_colossus` (from his fall) leads to the growth; act two's thread says what stage 8 waits for.
  Rejected: re-asking the requirement of a save's stage (it would shrink giants), keeping the trials beside the titan.
- **The Rimstone grows every colossus (D3-3).** Max stage 9; no stone of stage 8's or 9's own (the story's "a new
  standing stone" for each is left to milestone E with stage 10's); its shrine moved 8 m west so a stage-9 giant has room
  at the pad clear of the ring's lesser stone. Rejected: a stone at the Bellframe (a world edit and a chunk's data for a
  growth the Rimstone can hold).
- **What only stage 9 does is what his size does (D3-4).** Colossus Stride clears half the height: 17.7 m, over Fort
  Aldmere's 16 m towers and gate bastions that a stage-8 stride refuses; the small break at the sight of him (an awe tier
  may `breaks`: trolls at 6.2 x, ogres and whelps at 10 x, rimkin at 2.1 x, dire wolves at 19 x, wolves at 38 x, the
  iron guard at 18 x - none of them before a stage-8 giant; they flee whatever their `flee_morale` and rout when the
  flight ends); the Fallen King's crown-iron on his standing shin, 35 m up (a ledge pickup `requires_stage` 9: four
  titan iron). Rejected: a great rim-fall heaved by a new stage-9 permission (a new prop scene and a world edit for one
  act), a stage-9 size gate (it only keeps the smaller out), trampling stone (C1-8 stands).
- **The growth is an event (D3-5).** `GrowthMoment` (presentation only, a growth at a stone): the rig swells from the old
  size to the new over 1.6-3.4 s (3.4 at stage 9; the simulation's growth is still one tick), the camera's pivot rides the
  body (`CameraRig.view_scale`), a tremor while he swells and a shake as he settles, a ring of dust; a colossus's growth
  sounds lower (`sfx.world.growth.colossus`) over the ground's quake (`sfx.world.growth.quake`), both re-pitched files.
  The debug keys and restores have no moment. Rejected: a cutscene (it would take the player's hands off for every growth).
- **XP: floors, not a rebalance (D3-6, as C1-13).** The guaranteed path reaches level 17 at the Frostbound's fall (his
  kill alone is 3,600 XP); the Stormcaller's fall floors level 17 (`xp_floor_level`), so stage 9 never waits on a grind.
  The titans' XP takes that path to level 20 by the Stormcaller's fall: milestones E-F's levels 18-20 have no XP room
  left unless F rebalances (FOLLOWUPS). Rejected: cutting the titans' XP in D3 (the quests' own XP alone reach 18; the
  curve is milestone F's).
- **Stage 9's weapons are the Colossus Anvil's second working (D3-7).** Each rimforged weapon greatforges (x+0.06, its
  perk kept) and the Rime-maul is great-hafted (x1.66, chill kept) at the Anvil to fit stage 9; the Bell-hammer fits 9 as
  made. Armour has no stage cap (every set is drawn at every stage). Rejected: raising the rimforged weapons' fit
  silently (the existing pattern is a refit at a forge).
- **A stage-9 giant wakes and grows clear of a shrine's stone (D3-8).** A shrine's spawn point and pad stand 6.5 m before
  its stone, less than his 6.92 m capsule: `PlayerGrowth.shrine_spot` steps him straight out (GameSession's respawn, the
  pad's growth); smaller giants are where they were. Rejected: moving every shrine's markers (the Valley's pads).
- **The Stormcaller's real pools hold the curve unchanged (D3-9).** Measured on the world's Stormstair, seeds 1-3: stage 7
  dies 3 of 3, stage 8 wins 2 of 3 (D2's one world duel was the losing seed), stage 9 wins 3 of 3; no number changed.
  Rejected: retuning on the one seed (his health or bolts: stage 7 came within 4-11 % of winning in his real pools).
- **The gate tier's time by running its children side by side (D3-10).** The determinism suites' compared runs and the
  Barrow's two seeds are independent child processes: `ChildRuns` runs them at once (same arguments, same checks): the tier
  2,984 -> 2,365 s (`test_d3_world` added). No suite moved, skipped or weakened; the budget unchanged.
- **The Stormstair's pools in the storm's water; the tarn's ice varied (D3-11).** `StormWater` draws its pools in the
  world too, 4 cm over the chunk's water and 1.3 x the basin (its rain's rings fading after his fall); the tarn's ice has
  more bare blue ice, wind-laid drifts shaded as mounds and sastrugi (the shader only, no texture).
- **Its tests sit where their cost puts them (D3-12).** The chain, the saves, the fits, the awe, the XP path in the default
  tier; the growth, the stride, the crown-iron and the small things breaking in the slow tier; the real world's stones
  and checkpoints in the gate tier; the stage-9 duels (his real pools, the tarn) in the titans' tier.

E1, Harrok's return (milestone E's first package: the sixth signature titan, the challenge for the Stone Throne at the
Moot; `docs/systems/E1.md`):

- **The challenger is Orrik the Fetterer, Harrok's sister-son, 31.5 m (103 ft) (E1-1).** A little over a stage-8 giant
  (29.3 m), under a stage-9 (35.4 m), as the brief asks. He is a giant like the player, grown at the Stones: the player's
  own giant body (SkinnedRig on `giant_model.tscn` at k = 31.5 / 3.6576, the rival giants' way since P62), so his
  proportions are the giant's at any size and his clips are the giant's own; his look is his own appearance preset - a
  horned iron helm, the bones of his kills at his shoulders, a tooth collar, a beast's jaw at his belt, his face painted
  white as bone, the clan's runes in iron ink, a war harness, iron vambraces and greaves, a fur cloak - and a 13 m
  bearded axe (its head drawn at five times the weapon kit's, so the blade is a colossus's). Rejected: a new modelled body (megabytes of the Web pack for a body the kit already makes), Harrok himself
  grown (the story's "Harrok returns" is kept by Harrok beside the giant or by his heir avenging him), a scaled-up act-one
  Harrok (his look is Harrok's).
- **The mechanic is the fetters: chains on a colossus's legs, torn as a giant would (E1-2).** What could hold something a
  hundred feet tall is a chain staked into the ground: the Skarn's fetter-winches (a giant's harpoon engine - P32's
  crewed ballista at a giant's scale, its aim line the warning, a step aside after the aim lock dodges it) and Orrik's
  own chain-hook bind a chain to the giant's leg (`PlayerFetter`): one slows him, two bind his legs (no dodge, jump or
  sprint), three pin him. He answers with his size: his pull against a taut chain strains it by his stage (stage 9 in
  about a second, stage 8 under two, stage 7 over three, smaller hardly at all), a heavy begun while bound heaves the
  tautest chain (torn at once from stage 8, half at 7) - the rime's answer (a heavy) for the same reason, the game's
  existing verb - and a torn winch's chain wrenches the winch out of the ground. A stage-8 giant also strides through a
  winch (its trample stage). Rejected: a rope that pulls the giant to the winch (no ten-metre crew winds a colossus in),
  damage over time from chains (the chain should change what he can do, as the rime does), a button to mash.
- **Orrik's fight reads the chains (E1-3).** His hook and the haul that drags the giant in; his Throne-breaker - a 2.6 s
  overhead with its line on the ground - comes for a giant with a chain on him (from the first: the bot tears chains in
  about a second, so a later threshold never showed it), and is not swung at a giant who tore free before it began; the
  chop is a shock line (one hit a body, as Stoneback's smash, not one a pulse); his phases bring the winches (two from
  the engagement, three at his war-horn) and the warband's fire-pots (his last phase's hazard). His plates are his
  armour: the helm, the spaulders (both broken, the trophies fall), the chain-coil on his forearm (broken: no more hook),
  the greaves (broken: unbalanced) - each break takes its garment off his look. He has no topple: the giant's clip
  library has no kneel; a hook torn from his fist yanks him off his feet instead (a 3 s stagger). Rejected: a kneel clip
  in the giant's kit (the giant pack's bit-exact regeneration and its share for one titan's down), the Stoneback-style
  topple on the greaves (it would play no clip).
- **Both branches fight the same Orrik in the same ring (E1-4).** The difference is who stands with whom: with Harrok
  spared he comes in by the gate (`HarrokAlly`, not a combat entity: the team rule lets an enemy's blows reach only the
  giant's team, C4-5's reason) and fights - he cuts a fetter-winch's chain off the giant at its drum, goes for the winches
  and their crews, strikes Orrik's legs (damage and poise), all through Sim's hits as the garrison's (no XP, no loot);
  with Harrok slain the giant is alone and Orrik comes to avenge him and take the throne. Harrok cannot be struck: he
  is an old giant at half Orrik's height among colossi, and his part is the chains and the winches. Rejected: a second
  challenger for the ally branch (two encounters to build and balance for one fight), Harrok as a talk only (the brief).
- **The branch follows act one's outcome; the nearest for the rest (E1-5).** Spared and the talk ending ("yielded_talk":
  Harrok knelt and reconciled) are the ally branch; slain is the vengeance. A save that never settled Harrok cannot reach
  act two (the throne asks for a settled champion), but a hand-edited or odd save takes the vengeance: a clan whose
  champion never knelt comes for the throne. Harrok has no "driven out" ending (his yield is spare or strike).
- **The reward is a set, an axe and, for the ally branch, a ring (E1-6).** The Fetterer's set (six pieces of his armour
  and the Skarn's chain-iron, drawn with the wardrobe's garments in blackened iron: chains strain off you 40 % faster at
  two, armour and poise at four, half as fast again at six), the Heir's Axe (x1.64, +16 penetration, fits 7-9) and
  Harrok's Oath-ring (the set's other trinket, from Harrok's oath at the throne). Made at Skarn's hearth-forge, the
  Hearth's forge and the Colossus Anvil (`works: skarn_iron`) once Orrik has fallen; one kill with two plates broken pays
  for all (a test). Rejected: new modelled pieces (the giant share for armour the wardrobe already draws).
- **His fight's XP: 3,700 of milestones E-F's 17,670 (E1-7).** His kill 3,000, the quest 700 (the fight 400, the settling
  300): the guaranteed path reaches 20,980 XP, level 18 (5,000 short of 19), and 13,970 XP are left for the Cinder Titan,
  the Hollow Titan and the Worldbreaker (about 4,650 each: a little more than his, as their stories are bigger). The
  winch camp's 200 is optional. No floor, no stage, no level beyond the curve.
- **The preparation thins the warband; the aftermath changes the Moot (E1-8).** The Skarn's winch camp on the old
  battery lines below the Moot: break its two winches and the two reserve winches (and their crews) never come
  (`quest.winch_camp`, `world.moot.camp_broken`); Skarn saved or rebuilt in act one stands with the giant and the west
  winch is not staked. After Orrik's fall his banners are struck, the warband breaks and the clan stands down; with
  Harrok slain the clan's eldest takes its oath at the oath-stone beside the throne and the sworn clans stand at the
  Moot's stones; with Harrok spared he holds the Moot - his banner over the throne, him beside it - and gives his
  oath-ring. The last word carries the rumour of the burning road (`quest.cinder_lead`, a lead only). Rejected:
  settlement aid from Last Hearth (its works are about the rim; Skarn is the Moot's neighbour and act one's choice).
- **The arena is the Moot's own ring, the winches staked inside it (E1-9).** The ring is 120 m across with a 9 m wall: a
  harpoon from outside it would never see a giant's legs over the wall, and inside it a colossus reaches every winch in
  a few strides. The fight engages on entering the ring (a box over it); Orrik holds his post before the throne until
  then (his encounter's stand_down_when). Rejected: a larger new arena (the Moot is where the story says the clan comes).
- **Sound by reuse; no new file (E1-10).** The chains are an iron gate's rattle re-pitched, Orrik's voice the giants'
  calls x0.8 (a voice class of his own), his war-horn the alarm horn re-pitched, the harpoon and hook the ballista's
  cues re-pitched. The boss music is the region's (Harrok's set).
- **The HUD's chain meter takes the water meter's place (E1-11).** The two never show together (the storm's water is the
  Stormstair's, the chains the Moot's): a designed overlap in the layout test. The loot panel holds eleven lines.
- **His tests sit where their cost puts them (E1-12).** The fetters' rules and the story's data in the default tier, his
  fight's scripted blows in the slow tier, the world (both branches from the lead to the aftermath, a stage-8 duel in the
  real ring each branch) and eighteen duels in the titans' tier - the duels as child processes three at a time
  (`ChildRuns`), so the tier gains about three minutes, not an hour.

E2, the Cinder Titan (milestone E's second package: the seventh signature titan, the burning road in the Ashfell;
`docs/systems/E2.md`):

- **His body is the Stormcaller's, burned into his own (E2-1).** 41.0 m (134.5 ft): over a stage-9 giant (35.4 m), under
  stage 10 (42.7 m). The Stormcaller's body, skeleton and 17 clips (`CinderModel`, scaled 41/34) with his own skin and slag
  shaders (`cinder_skin`, `cinder_plate`: the lightning scars are the furnace showing through), gear made at load from a
  seed (`CinderGear`: slag horns, back and shoulder spines, the Cinder-brand on the rod's line), a hunched carriage over the
  clips (`CinderHunch`), the bell, tined crown and beard not drawn. The rod's clips are a long weapon's: the slam is raised
  two-handed over his head (the overhead windup E1 lacked), and his death clip falls (a real fall). Rejected: a new modelled
  titan in the people kit (about 1.2 MB of the pack with 1.1 MB left, and the people share over its 19.5 MiB cap: the
  Stormcaller took it from 17.8 to 19.1), the player's giant body as Orrik's (posed arms, no kneel, no fall: E1's
  weaknesses), the Frostbound's body (stooped, a fist-fighter: the brand would not fit its clips).
- **The mechanic is his fire (E2-2).** Burning ground (`CinderEnemy` patches: where his brand strikes and his embers fall,
  30-40 s; from his last phase until he falls - the arena shrinks; none on water), the giant's heat (`PlayerHeat`: his
  ground, his blows' `heat`, his furnace near him, his crust struck; ablaze at full - his scorch every second until it is
  down to 45; water cools fast), his molten crust (every blow x0.45, `PlateSet.heat_mult`) until water quenches him (1.4 m
  at his feet: brittle 20 s and a reel; 5 m, the dammed pit: down on a knee). Size matters by the flames' height: a stage-8
  giant takes the heat whole, stage 9 0.7 x. Rejected: heat as a slow or a stamina tax (a second meter to read; the
  ablaze threshold is one rule), a fire floor that fills the arena by time (no counterplay), a vent he must be struck in
  (the stagger windows the other titans already have), a size gate on the fight.
- **He is in a new land, the Ashfell, beyond the rim east of the Hoarfell (E2-3).** 360 x 320 m opening onto the Hoarfell
  (the Ash Road from the Chain Road), the Hoarfell's ground; "east of the Stonehold" as E1's herders said, over the rim.
  The world data 5.24 -> 5.32 MB of 5.4: the Hoarfell's boulder, scree and ice scatter skip the Ashfell (`skip_lands`:
  burnt heath, and the merged scatter was most of the new land's bytes), the burned houses are charred shells made at
  load (the house kind's boxes under the frost shader read as white blocks) and the camp keeps two tents. Rejected: the
  Stonehold's east (Skarn, act one's settlement, and its siege battery), the Hoarfell's west (240 m between the rim and
  Last Hearth, the Hoar crags in it).
- **The preparation is a giant's act (E2-4).** The Grey Spur (`prop.ash_spur`, a seal: heave at stage 9 only,
  `min_growth_stage`) falls across the Cut and dams it: the Ash-pit fills 6.5 m (`world.ashfell.dammed`;
  `StormWater.show_flag`, the water rising over 6 s). Optional (`quest.cinder_dam`, 250 XP; not on the guaranteed path).
  Rejected: a dam made of several hauled stones (C4's haul is a settlement's chore, not a fight's), a dam broken in the
  fight (a one-shot flood is a cutscene, not a place to lure him to).
- **The aftermath changes the land (E2-5).** His fall: the road's fires and Thornstead's go out, his haze clears (the
  char stays); once the giant has gone (`world.ashfell.cooled`, the territory's reopened flag) the camp is struck and the
  folk are home at Thornstead. Ysolde's word closes `quest.cinder` and gives the Hollow Titan's rumour only
  (`lead.hollow.heard`, `quest.hollow_lead`, 0 XP).
- **XP: 6,980 of the 13,970 left, 6,990 for the Hollow Titan (E2-6).** His kill 5,600, the hollow 80, `quest.cinder` 1,300
  (the road 100, the fight 600, Ysolde 600): the guaranteed path 20,980 -> 27,960 XP, level 18 -> 19. The Hollow Titan's
  package must give exactly 6,990 on the path, so a stage-10 giant stands at level 20 (34,950) before the Worldbreaker;
  the Worldbreaker's XP then lands past the cap (no level beyond 20). Rejected: a third each (4,657: level 20 would come
  only from the Worldbreaker's kill, after his fight).
- **The reward is a set and a maul (E2-7).** The Cinder set (heavy, six pieces in the wardrobe's garments, blackened;
  `heat_taken_mult` 0.75, then 0.6 more at six; armour and elemental resistance at four) and the Cinder-maul (x1.66, fits
  to stage 10; the new weapon perk `sear`: heavies put `status.burning` on what they strike, x1.35 on a foe already
  burning); `works: cinder_slag` at the Hearth's forge and the Colossus Anvil once he has fallen; one kill with two plates
  broken pays for all. Rejected: new modelled pieces (the giant share: 0.57 MiB left).
- **Fire that looks like fire, cheaply (E2-8).** Flames are upright billboards in one MultiMesh (`cinder_flame.gdshader`:
  noise tongues, added light), burnt ground discs in another, the road one draped ribbon (`cinder_ground.gdshader`), his
  ruins one mesh: about six draw calls for all his fire; no texture, no screen read. Rejected: GPU particles (the Web's
  compatibility renderer), a decal per patch (a draw call each).
- **Sound by re-pitching (E2-9).** His voice the Stormcaller's x0.8 (voice class `cinder`), the blast the gale x0.62, the
  fire catching the burning status x0.72, the quench the gale x1.45, the slam and stamp the earthquake impact; no new file.
- **The heat meter takes the frost meter's place (E2-10)**: the rime is the Frostbound's, the heat the Cinder Titan's.
- **His fight in the duels (E2-11).** Health 7,800, his blows x0.9 at a size exponent 2.6 (x2.40 on stage 8, x1.47 on
  stage 9), the quench at 1.4 m (the world's pools shelve; at 2 m he was seldom quenched in his real hollow). Stage 8 dies
  3 of 3 in the test arena; stage 9 wins 2 of 3 there (BALANCE_LOG "E2", with the real hollow's runs).
- **His tests sit where their cost puts them (E2-12).** The fire's rules and the story's data in the default tier, his
  scripted blows in the slow tier, six duels (children, three at a time) and the world (the land, the Spur, one stage-9
  duel in the real hollow, the aftermath) in the titans' tier.

E3, the Hollow Titan (milestone E's third package: the eighth signature titan, the shell of the last giant king in the
Kingsward; `docs/systems/E3.md`):

- **His body is an empty harness made at load, with clips of his own (E3-1).** 39.6 m (130 ft): over a stage-9 giant
  (35.4 m), under the Cinder Titan (41.0 m) and stage 10 (42.7 m). A full harness of plate (`HollowArmour`, `HollowModel`:
  great helm and crown, breastplate and backplate, faulds, tassets, cuisses, poleyns, greaves, sabatons, gorget, three-lame
  pauldrons, rerebraces, couters, vambraces, gauntlets, a ragged mantle, the Kingsword) lofted from sections with a real
  thickness, hung rigidly on the Stormcaller's 23 bones, nothing of the Stormcaller's body, bronze, rod or beard drawn:
  through the helm's slit and every gap there is nothing but dark and, behind the breastplate, the oath-knot's light. His
  own clips (`HollowClips`: the stance, the vigil on one knee, the wake, the draw, the embrace, the echo, the fall) are key
  poses solved onto the bones with two-bone IK and baked at load into a second AnimationLibrary; the cleave, reap, thrust,
  lash and call are the Stormcaller's (the rod held as a sword), and so are his walk, reel, kneel and rise. Every byte is
  code: no file in the Web pack. Rejected: the Stormcaller's body again (E2's weakness the owner names), a new modelled
  body in the people kit (the people share and a Blender regeneration for a body that is not seen), a body inside the
  armour (the story's point is that there is none).
- **The mechanic is his hollowness (E3-2).** His hide is mail over nothing (82 % of a blow kept); the one thing in him
  that can be hurt is **the oath-knot** behind his breastplate (`HollowEnemy`; `PlateSet.region_mults`: x3.2, poise x1.5),
  its hurtbox and lock anchor out of the world while the breastplate holds. A plate torn off falls 8 m out from him and
  lies (`HollowShard`); its regrowth (the plates' `regrow`, 14 s then 3 s) draws it back onto him **while an oath-stone
  stands** - unless the giant **crushes** it (a heavy or a stamp within reach) or **hurls** it back at him (the interact:
  it strikes his breast, the knot when bare, as the giant's own blow, `ability.hollow_hurled`). Three **oath-stones**
  (`prop.oath_pillar`) round the field each hold a chain into him: one brought down staggers him 2.5 s, none standing and
  nothing comes back; his lash whips the chains down along the lines from each standing stone. From his second phase
  every blow on his shell builds **his echo**, given back as a ring of force at 0.35-1.6 of its power. **His draw** drags
  a giant caught in its cone to his feet; his embrace answers it. **The unbinding** (his last phase) throws his
  breastplate off and nothing comes back after it. Being a giant matters: the knot is at a stage-9 giant's chest and over a
  stage-8 giant's swing (it must topple him first, by his greaves), the shards are a giant's to stamp and throw, the stones
  a giant's to bring down. Rejected: a weak point that is a body part (he has none), damage over time from chains, a timer
  on the shards (the stones and the giant decide), echoing the giant's last move literally (no clip library to mirror).
- **He is in a new land, the Kingsward, west of the Hoarfell under the Sundered Horns (E3-3).** 380 x 320 m opening onto
  the Hoarfell's west edge north of the Hoar crags, the Hoarfell's ground; the King's Field (a flatten at 198 m), the
  muster-ring's broken walls and drum-pillar gate, the champions' barrows and their slabs, the crags behind him, his
  banners, the oath-stones. The road: the lead's place is the Empty Stand on the high grazing north of the Breach (Brann at
  his shieling, the empty king's tracks in the frost); the King's Track runs west from the Watch path to the field.
  Rejected: the Hoarfell's north edge (140 m to the world's edge: no room for a field a 40 m titan fights in), a new land
  north (the world's edge), raising the field into a shelf (a gate on the way in for no story reason).
- **The preparation is the Oath-stake (E3-4).** An iron stake as tall as a tower in a boulder at the field's edge
  (`prop.oath_stake`, a seal: heave at stage 9 only): pulled, the chains go slack (`world.kingsward.stake_pulled`) and his
  torn plates wait twice as long. Optional (`quest.hollow_stake`, 250 XP; not on the guaranteed path). The duel bot deals
  with every shard at once, so its fights are the same with it; a player who lets plates lie gains from it. Rejected:
  bringing down the oath-stones before the fight as the preparation (it would take the fight's land away).
- **XP: exactly 6,990 (E3-5).** `poi.kingsward` 90, `quest.hollow` 1,300 (the Empty Stand 100, the fight 600, Brann 600),
  his kill 5,600: the guaranteed path 27,960 -> 34,950 XP, level 19 -> 20 on Brann's word, the last grant. The Oath-stake's
  250 is optional; the Worldbreaker's rumour is 0 XP. No floor, no stage, no level beyond 20.
- **The reward is a set and a sword (E3-6).** The Oathbound set (heavy, six pieces in the wardrobe's garments; poise taken
  x0.85 at two, armour +7 and elemental resistance +6 % at four, heavies x1.1 and what is hurled x1.25 at six) and the
  Oathblade (a sword, x1.68, fits to stage 10, its heavy rings: the heavy shockwave perk, 4 m); `works: hollow_gilt` at the
  Hearth's forge and the Colossus Anvil once he has fallen; one kill with the breastplate and the helm broken pays for all.
- **Sound by re-pitching (E3-7).** His voice the Stormcaller's x0.66 (voice class `hollow`), his echo the town bell x0.38,
  the knot bared the bell x0.5, his draw and the shards drawn back the iron gate's rattle, a shard landing the settling
  load, a stone's chain the stone gate; no new file.
- **The world's data 5.32 -> 5.45 MB: its cap 5.4 -> 5.5 MB (E3-8).** The Kingsward's four chunks, the track and the
  stones (every oath-stone one shared scene; the Kingsward has no scree or ice scatter, its boulders kept). Before: 5.32 MB
  (5,575,772 bytes) of 5.4; after: 5.45 MB (5,717,936 bytes) of 5.5.
- **His fight in the duels (E3-9).** Health 7,000, armour 70, his blows at a size exponent 2.6 (x1.34 on a stage-9 giant,
  x2.19 on stage 8), the knot x3.2. Stage 8 dies 3 of 3 in the test arena and in the real field; stage 9 wins 3 of 3 in
  the test arena and 2 of 3 in the field (BALANCE_LOG "E3").
- **The aftermath is a barrow and a rumour (E3-10).** His fall: his harness comes apart and the oath-chains drop; once the
  giant has gone (`world.kingsward.at_rest`, the territory's reopened flag) the herders' barrow stands where he knelt (his
  helm on its head-stone, the Kingsword in its crest) and Brann is at it. Brann closes `quest.hollow` and shows the link in
  the knot that is not the king's - a cut link of the first titan's chain: the last lock is broken (`lead.worldbreaker.heard`,
  `quest.worldbreaker_lead`, a lead only). Nothing of the Worldbreaker or of stage 10 is built.
- **His tests sit where their cost puts them (E3-11).** The hollowness and the story's data in the default tier, his
  scripted blows and his look in play in the slow tier, six duels (children, three at a time) and the world (the road, the
  stake, one stage-9 duel in the real field, the aftermath) in the titans' tier.
- **The tests that counted what E3 adds count it (E3-12).** `test_armour_rules` (eleven sets), `test_armour_forge` (59
  recipes), `test_discovery` and `test_world_data` (64 POIs, the Hoarfell's twelve, the Kingsward's rect in the region
  grid, the data cap), `test_e2_story` (it asserted the Hollow Titan unbuilt; it now asserts the lead pays off).

E4, stage 10 (milestone E's fourth package: the last growth, 140 ft at level 20, and the last chain under the Sundered
Horns; `docs/systems/E4.md`):

- **Stage 10 continues the curve (E4-1).** `growth_10` (Titan, 140 ft, 42.67 m, level 20): every length stage 9's
  x140/116 (capsule 8.36 m, reach 30.7 m, grab 31.4 m, the weapon scale 11.67 - the body scales uniformly, so the skin,
  hair and beard keep their proportions), the rest eased on as from 8 to 9 (walk 10.1 m/s, turn 120, acceleration 8,
  jump 2.4, lock 140 m / 32 degrees, arc tilt -36, footstep shake 0.46, +1,750 health / +90 stamina); size x3.02 (C1-4's
  curve under its 3.1 cap); no size gate stops him. The camera's arm 49.5 m (1.16 heights, stage 9's 1.19), zoom 38.5-70,
  `CameraRig.MAX_ARM_M` 60 -> 70. The steps are stage 6's files re-pitched x0.6 (+1 dB on stage 9's). Rejected: a new
  permission for stage 10 (what it adds is its size and the chain), a farther arm (the ground would shrink under him).
- **The Hornstone grows stage 10 (E4-2).** A new standing stone at the foot of the Sundered Horns on the Hoarfell's north
  edge, where the King's Track passes below them (colossal style `hornstone`, about 61 m: the first giants' monolith,
  its head split as the Horns are, runes worn into its south face, a dark iron collar), its shrine
  (`shrine.world_hornstone`, max stage 10, a checkpoint) and the Horn Way up from the track; `poi.hornstone` (no XP).
  Stage 10's requirement is the Hollow Titan's fall (`boss.hollow.defeated`) and act two; its level 20. The Rimstone keeps
  7-9. Rejected: the Chainpit (the old kings' anchors, not the first titan's last chain; and in the middle of the
  Hoarfell, far from the Horns the rumour names), a notch cut into the rim below the cleft (a walled pit for a 43 m giant,
  and the ground F's finale will want), the King's Field (the empty king's barrow is his).
- **The scale moment is the last chain (E4-3).** The last chain of the first titan's binding comes up out of the cleft
  between the Horns and is made fast to an iron staple in the rock beside the Hornstone (`prop.last_chain`, a heave seal
  as E2's Grey Spur and E3's Oath-stake: `min_growth_stage` 10). A stage-9 giant is refused ("...for a giant of the first
  giants' height to break. Grow to stage 10."); a stage-10 giant tears it out: the staple lies in the split rock, the
  chain whips back over the lip into the cleft (`LastChainLook`, 2.8 s: presentation only), the ground shakes under him and
  dust comes off the lip and the cleft's sides, the iron's groan and the quake are heard
  (`world.horns.last_chain_broken`). Rejected: breaking the chain as the growth itself (no act of the giant's), a new
  heave permission or a cutscene, a size gate (it only keeps the smaller out).
- **quest.last_chain follows Brann's word (E4-4).** It starts on `lead.worldbreaker.heard` (E3's last word), goes to the
  Horns' foot, the growth and the chain, and ends with `lead.worldbreaker.awake` - the Worldbreaker can only be killed
  awake; the lead goes on from there (milestone F). `quest.worldbreaker_lead` is unchanged (the rumour, heard on the
  same word). Brann, at the barrow, tells of the Hornstone and, once the chain is broken, that what was under the Horns
  is awake. Rejected: moving the rumour's start behind the chain (E3's saves and story already have it heard).
- **XP: nothing past level 20 (E4-5).** The guaranteed path is at level 20 (34,950 XP) on Brann's word (E3-5); the
  Hornstone found, quest.last_chain and the chain give 0 XP and no floor. XP past the cap is kept and buys no level
  (`Progression.add_xp`), so the ledger's tests stand.
- **What fits stage 10 (E4-6).** The Colossus Anvil highforges each greatforged weapon (x+0.06, its perk kept, fits 7-10;
  three titan iron and three iron), the Anvil's third working as D3-7's; the Oathblade and the Cinder-maul fit 10 as made;
  armour has no stage cap. The Bell-hammer, the great-hafted Rime-maul and the Heir's axe stay at 9 (FOLLOWUPS). The
  duels' stage-10 giant carries the highforged club.
- **What earlier foes do (E4-7).** Harrok's clan (the rival giants, 10 m) break at an awe tier of 4.0 (`breaks`, D3-4's
  rule): a stage-10 giant is 4.27 x them, a stage-9 3.54 x, so they fight a 116 ft giant and scatter before a 140 ft one.
  Rejected: grabbing a rimkin at stage 10 (the half-height rule lets stage 9 do it too; a 16.5 m body carried and
  thrown is a new look to make).
- **A 140 ft giant wakes clear of every waystone (E4-8).** His 8.36 m capsule touched the stone of seven waystones set
  8 m off their markers (the Cairnlands, the Colossus Steps, Hollowmere, the Ironway top, the Mere's south shore, Skarn,
  the toll-keep): their stones stand 12 m off now (the world data, those chunks rebuilt). Rejected: those waystones'
  `max_stage` 9 (the Colossus Steps' is the Hoarfell's way up; a stage-10 giant would wake far off), a spawn stepped out at
  respawn as D3-8's shrine spot (the stone's offset is not in the world index).
- **A heave prop names its own act (E4-9).** `heave_prompt` on a prop record ("Tear out the last chain"); the default
  prompt no longer reads "Heave the the oath-stake aside" (a leading "the" is dropped).
- **Saves: schema 3, no migration (E4-10).** A restore never asks a stage's requirement; a stage-10 giant saves and loads
  as every stage does, the chain's break is the prop's world delta. The fixture `v3_m17_e4_hornstone_road.json` (E3's
  end: a stage-9 giant at level 20, the Hollow Titan at rest, Brann's word heard) starts `quest.last_chain` on its load and
  the Hornstone grows it.
- **Its tests sit where their cost puts them (E4-11).** The default tier gains no suite (its budget is full; the suites
  that counted POIs, profiles and the track count the new ones); the stage-10 rules, the quest, the ledger, the saves and
  what fits in the slow tier (`test_e4_stage10`, 0.2-0.4 s); the real world (the growth refused and grown at the Hornstone,
  the chain refused at 9 and torn out at 10, every checkpoint fits a stage-10 giant) in the gate tier (`test_e4_world`,
  about 13 s). No duel was added to the titans' tier.
- **The world's data stays under its cap (E4-12).** 5.45 -> 5.48 MB (5,748,546 bytes) of 5.5: the Hornstone and its
  staple are one chunk's works and one shared scene; no scatter added.
- **The Hollow Titan moves as his own empty harness (E5-1).** Every clip he plays is HollowClips' (none of the
  Stormcaller's): ten new ones (walk, run, cleave, reap, thrust, lash, call, reel, kneel, rise) beside the seven E3 made,
  all starting from and ending in one stance, so a crossfade has nothing to pop over. Keys are joined by a cubic
  (Hermite) curve that flows through a key unless the key stops, lands an impact or eases to rest (E3's were eased stop
  to stop: every key a dead halt). The gaits are made per frame, not keyed: the standing foot is carried back at the
  stride's speed (so it does not slide), heel-strike, roll off the toe, the hips dropping onto each step and swaying over
  the standing foot, shoulders against hips; the walk's stride is 19 model metres a cycle (22.1 m at his size; the
  Stormcaller's 25.8 needed a deep crouch to reach). The clips' times are still mapped from the actions' phases
  (StormcallerRig._strike with the same key times), so no hit frame, telegraph or duel changed.
- **Mail under the plates, plates over the bend (E5-2).** Rigid plates on single bones opened at the joints. Dark
  riveted mail, skinned across the waist, hips, shoulders, elbows and knees (a Skin on the Stormcaller's skeleton, a
  32-pixel ring texture made at load), fills what a bend opens; the poleyns, couters and pauldrons ride a follower turned
  halfway between the bones either side (the pauldron 0.62 of the arm), so they sit over the bend instead of passing
  through the next plate. The mail goes with the faulds in his collapse. About 3,000 triangles.
- **Settings made at load, not world data (E5-3).** The world data stands at 5.48 MB of 5.5: rock, ruins and dead trees
  for three places are made by code (RockKit, LandSetting: faceted crags with strata and ledges, frost-split boulders,
  dry-stone blocks, standing stones, dead trees) in the frost stone material, laid on the loaded ground a group a frame,
  cached for the run, nothing solid and nothing the simulation reads. LandSettings adds one under the chunk that holds
  its place; the Hornstone's rides the last chain's prop.
- **The Hornstone's setting (E5-3).** The wall behind the stone given buttresses (a row at the cliff's foot, one up the
  slope) and talus, the cleft's sides lined with sheer walls darkening inward and two chockstones wedged high, the
  cleft's mouth and the chain's way kept clear; on the Horn Way six waymarkers of a man's height and a half, a roofless
  herders' bothy, a sheepfold's broken wall, a cairn and six wind-killed trees, so 140 ft reads against things of a
  man's size.
- **The last chain lets go as a chain (E5-4).** The running chain is a rope of points stepped at a fixed 120 Hz
  (Verlet, distance constraints, gravity, the ground as a floor with friction), drawn as one MultiMesh of links; its far
  end hauled away up into the cleft (190 m over 2.8 s, accelerating), the burst end snapping back, the rest sagging,
  lashing and scraping up over the lip; seven blocks fall off the cleft's sides and bounce. No physics engine: the same
  frames give the same chain, and nothing reads it back. The bedrock is frost-weathered stone (the pale lumps gone).
  DustBurst's puff is a billow of lobes lit from above, not a flat disc (every dust cloud in the game).
- **The King's Field's setting (E5-5).** Rings of great flagstones round his vigil and a processional way of them from
  the gate, outcrops along the field's north step and buttresses up the rise behind him, fallen blocks and boulders,
  and his two banners rotted to long tattered rags on weathered poles (the world data's plain flags hidden, their nodes
  kept).
- **The Ashfell burned (E5-6).** The terrain shader takes a burned rectangle (`ash_rect`, LandSettings.ASH_RECT): inside
  it no snow, the heath ash and soot in drifts and patches, scorched earth, the rock smoked; charred trees, stumps and
  blackened stones round the hollow (not in his fighting ground, the pools, the camp or Thornstead); the beck's pools
  ash-dark under the smoke-brown sky. A fire is drawn as three tongues over a bed of low flame with a dim glow (the quad
  1.9 x wider than asked), so a patch's flames run together; the burned road's edge gives way to scorched earth with ash
  in drifts, its ribbon finer (12 across, lifted 0.5 m).
- **Left (E5-7).** The Bell-hammer, the great-hafted Rime-maul and the Heir's axe still fit only to stage 9 (a data
  step; not a look fix). No modelled body for the Cinder Titan and no Worldbreaker.

**F1 the Worldbreaker: the finale** (`docs/systems/F1.md`):

- **The finale's story and place (F1-1).** The last chain torn out (`lead.worldbreaker.awake`, E4's end) starts
  `quest.worldbreaker`, "The First Titan": back to the foot of the Sundered Horns, then bring him down. He comes up out of
  the cleft and crouches at the cliff's foot east of the Hornstone like an outcrop of it - the broken rim, the place the
  story has pointed at since E3. Rejected: the King's Field (the Hollow Titan's ground and the herders' barrow, Brann in
  the middle of the fight) and a new land (the world data's room).
- **His own body and clips, made at load (F1-2).** Like the Hollow Titan's harness (E3-1), no file: the Stormcaller's 23
  bones carry a hide lofted from sections and skinned across the joints, crags of faceted rock, the old kings' iron and the
  last chain (WorldbreakerBody, WorldbreakerModel, about 34,000 triangles), in a stone shader whose grain is fixed to his
  rest pose; nineteen clips of his own (WorldbreakerClips: E5's method - spline keys, two-bone IK, a gait made per frame -
  with his own keys; none of another titan's). He is a giant of stone and iron rather than flesh so that a body made of
  lofted sections reads as what it is. Rejected: a modelled body (the giant and people shares have 0.6 and 0.4 MiB of
  room; a skinned mesh of his size would take most of it) and another titan's mesh repainted (not his own look).
- **The fight is his size (F1-3).** 60 m (197 ft) to the stage-10 giant's 42.7 m: its head comes to his breast and his
  heart (x2.6, under the breaststone) is over it while he stands. What a 140 ft giant can do brings him down: break his
  fetters (a topple), **heave against his own chain while he hauls it or reaches with the Grasp** (a down of 6 s; HeirEnemy's
  chain and PlayerFetter's heave, the pull-down only for a giant of `heave_stage` 10), **hurl his boulders back** (only
  stage 10 lifts one; it cracks the breaststone), and in his last phase he tears the breaststone off himself (the
  Sundering). Every blow has a ground warning of 1.2 s or more (the Grasp's 2.4 s: time to heave). Rejected: grabbing
  him (he is Grab-immune as every titan; the chain is the grab) and a heart in reach while he stands (no reason to bring him
  down).
- **His place in the world (F1-4).** One arena element in chunk c2_-3 (the territory: asleep to sight, woken by the engage
  area before him, `wake_flag` `lead.worldbreaker.awake`) and an encounter record (not world data); no marker, POI, prop or
  scatter (the quest uses the Hornstone's marker, the territory discovers `poi.hornstone`). The world data grows by a few
  hundred bytes.
- **The ending (F1-5).** The end-screen pattern of act one's end (P36, C1): `GameSession` opens the end screen with
  `{"finale": true}` 7 s after `boss.worldbreaker.defeated` is set in play (his fall), once; `campaign.finale` is set (and by
  the quest's end). "The Worldbreaker": time, deaths, level and stage, the titans brought down of the roster's ten, his fall,
  an epilogue; Continue returns to the world with a HUD line, so the player keeps playing. The crowned stinger plays as on
  `campaign.completed`. Rejected: a cutscene (none can be made without a file) and ending play (the world is the reward).
- **XP: none to earn (F1-6).** The guaranteed path is at level 20 (34,950) before him (E2-6, E3-5, E4-5); his kill's 4,650
  (the "about 4,650 each" of E1-7) is kept past the cap and buys nothing; `quest.worldbreaker` gives 0. No level beyond 20.
- **Balance: deadly at 9, won with effort at 10 (F1-7).** Six bot duels in the titans' tier (BALANCE_LOG "F1"): stage 9 dies
  in all three; stage 10 wins two of three, each over two minutes, through his heart and with him brought down. The
  tier's existing duels are untouched. The bot learned his rules (TitanDuelBot: his heart, his breaststone, a heave while he
  leans on the chain, his boulders hurled back).
- **Saves: schema 3 (F1-8).** Nothing new is saved: his death persists as every titan's (WorldState's killed list, his
  outcome flag), the finale's flags are flags. A fixture of E4's end (`v3_m18_f1_worldbreaker_awake.json`) loads and
  starts the quest.
- **Sound: no new file (F1-9).** His voice is the Hollow Titan's re-pitched (x0.78), his blows the registered earthquake,
  sweep and throw sounds re-pitched; the finale reuses the crowned stinger. Audio stays at 9.54 MB of 9.8.

**F2 the finale's polish and balance** (`docs/systems/F2.md`):

- **He towers on the screen (F2-1).** Behind a giant's shoulder the nearer body draws bigger: at the usual high arm (49.5 m
  back, 54 m up, pitched down) a 60 m titan 40 m beyond a 42.7 m giant drew smaller than it and at the foot of the frame.
  CameraRig's towering framing: while an awake titan whose record asks for it (`camera_framing`: only the Worldbreaker)
  stands in range (240 m) and at least 1.25 x the giant's height, third person eases (1.6/s) to a framing of its own -
  3.0 x the giant's height back (with the zoom), half its height to the side, a 28-degree turn round the pair when
  locked, the lens x0.58 - at the height that sets his head above the giant's on the screen (between 0.5 and 0.95 of the
  giant's height; so the horizon also lies across the giant's chest and his belly, which is how size reads), looking up
  at a point between the giant's chest and his own middle; free, it drifts there after 1.5 s without look input. Where
  the world is in its road (a ring wall, a rise), it climbs toward the usual arm (the first of four points the arm
  reaches clear and sees the giant's body from). Measured on flat ground: his head 4-6 degrees over the giant's at 30, 45
  and 70 m (it was below). Evaluated and rejected: **his height raised** (66-72 m) - it would move his heart out of a
  stage-10 giant's reach standing and every hit shape, telegraph, the kneel's frames and the duels with it, for a gain the
  framing gets without them; **a lower camera alone** (it makes the nearer giant bigger still); **a fixed side-on boss
  camera** (the controls turn with the camera: a giant walking toward him would walk across the screen).
- **His kneeling breast takes the heavies (F2-2).** Not the head box's size: the campaign's stage-10 club carries a perk,
  and a perk's sweep (`AttackRunner._p31_run_weapon_arc`) struck the first box it touched instead of the region the lock
  aims at (`HitFactory.pick_titan_regions`, which every other sweep uses). His record's `perk_sweep_aims` makes the perk's
  sweep pick the region for him; down on his knee every heavy at his breast from before him and either side strikes the
  breaststone (his heart when bare), none his head. Applied to him only: the other titans were tuned with the sweep as
  it was (the fix made generally, a stage-5 giant lost all three Broken Warden duels); FOLLOWUPS "From F2".
- **Stage 10 wins every duel, not trivially (F2-3).** A broken fetter's topple 6 s -> 4 s (the chain's pull-down, which only
  a 140 ft giant can make, stays 6 s): stage 9's kneeling windows shrink, stage 10 keeps its own. Six duels (BALANCE_LOG
  "F2"): stage 9 dies 3 of 3 (him at 10-20 %), stage 10 wins 3 of 3 losing 55-87 % of its health in 142-174 s; the test's
  claim is now three of three with at least 35 % lost. Every warning 1.25 s or more (the slow suite checks it). Rejected:
  a steeper size exponent with less power (the schema's limit is 3.0; stage 9 won 2 of 3) and a dearer fetter again-damage
  (both stages lost).
- **His look (F2-4).** In the code-built body: shoulders and chest a tenth broader, the deltoid's cap and the hip's root
  lofted out of the torso (the limbs grow out of it), heavier arms, 1.2 x hands whose fingers are two meshes a hand (half
  closed, a fist) chosen by his clip (`grip_of`: round the boulder, the chain, in his blows), longer horns; his heart a
  knot of faceted crystals breaking out of a white-hot core in a dark hollow (the colour by the rest position's distance
  from the core, each facet its own brightness), a glow billboard before it and a stronger light; the Backhand's wind-up
  across to the left shoulder with the elbow up, the Heave's stoop a hip hinge over split feet. Still lofted sections and
  hand keys: FOLLOWUPS "From F2".
- **The world after him (F2-5).** Three people the story already has, a node each behind `boss.worldbreaker.defeated`:
  Brann at the king's barrow, Maera at Last Hearth, Ysolde at Thornstead. No flag, reward, file or world-data byte; a
  talk each still owes the story comes first (an offended Hearth asks its price first). Rejected: a journal entry (the
  quest's end already says it) and a new place or NPC (the world data's room).
- **Level 20 (F2-6).** The XP curve's open rows are closed as done (E2-E4 give levels 18-20 on the guaranteed path; F1's
  34,950 + 4,650). The Cinder and Hollow Titans measured at stage 10 (probe duels, not added to the tier): the Hollow Titan
  is outgrown (won in 38-41 s losing 9-11 %), the Cinder Titan is not (one death in three, fights of 3.5-6 minutes): a
  stage-10 giant fares no better against him than a stage-9 one - left to a balance package (FOLLOWUPS "From F2"); the
  guaranteed path meets him at stage 9.
- **The titans' tier's budget (F2-7).** The tier held four titans when B4 set its 25-minute warning; it holds ten and their
  world duels now and ran 36 minutes under F1 (2,166 s before F1's six duels), so the warning fired every run, and its 40-minute limit was within reach. The
  seeded-repeat checks' other seed records 30 s, not 60-100 s (it only has to differ; the same seed's two records keep
  their length): the tier now runs 2,045 s (34 minutes, 574 checks), and the budget is set from it - the warning at 40
  minutes, the limit at 60. No titan's
  duel was dropped. Rejected: dropping a stage's three duels (each claims a stage's own outcome) and splitting the tier
  across processes (the duel suites already run three children at a time on four cores).

**F3 the Worldbreaker's modelled body** (`docs/systems/F3.md`):

- **A modelled body on the same skeleton (F3-1).** F1-F2's body made at load (lofted sections) is replaced by
  `assets/creatures/worldbreaker.glb`, made by the people kit (`tools/giant/kit/worldbreaker.py`, `build_people.py
  --worldbreaker`) from the vendored CC0 MakeHuman data: the heaviest macro man retargeted bone by bone onto the
  Stormcaller's 23 bones (the build fails if a joint is 0.1 mm off; measured 0.000003 m), sculpted into a titan's
  (cross-sections scaled about the bones, the trapezius, hunch, brow and breast added, the heart's hollow sunk),
  subdivided, cut into weathered stone, decimated to 24,000 triangles and baked into his own atlas; his rock and iron
  modelled in the kit. Same skeleton and proportions, so the 19 clips, every hit shape, attachment and duel carry over.
  Rejected: **a new skeleton of his own** (every clip, box and kneel frame would move with it, and the duels); **a
  hand-sculpted mesh** (nothing to sculpt with here, and it would not regenerate from the repository); **the Stormcaller's
  own body scaled** (a man's frame, not a titan's: the retarget brings the heavy body's anatomy instead); **a new
  bake on Cycles** (the giant's; the people kit's numpy bake is bit-exact and fast, and Cycles' jitter would need
  `--verify`'s tolerance).
- **Finger bones (F3-2).** The people's 30 finger bones (15 a hand, under `hand_<side>`) stay in his skeleton; the clips
  key the 23 bones only, and `WorldbreakerModel.set_grip_amount` turns each finger joint toward the palm by `FIST`'s
  degrees (the index most, the little finger least, the thumb across), eased over 0.2 s from F2's grip schedule. The
  hands open and close as hands; F2's contract (`set_grip`, `grip_of`, `palm`) is kept. Rejected: F2's two meshes a
  hand (they snapped) and keyed finger tracks in the clips (nine more tracks a hand in every clip, for the same poses).
- **His size: the people's and creatures' share, raised (F3-3).** His files are under `assets/creatures/` with the nine
  titans' before him, so they count in the people's and creatures' share (`tools/pck_files.py`'s prefixes). Measured
  with him: the pack 58.82 MB (55.66) in five parts of 12,336,090 bytes, the share 22.29 MiB (19.11), his own files
  3.34 MB shipped. The owner approved the raise; only the two caps that must move did, at -m18 (the version is
  unchanged): the pack's budget 56 -> 60 MB, the people's share 19.5 -> 23.0 MiB. The giant's share (14.42 of 15.0)
  is untouched. The page's download 70,890,152 -> 74,209,148 bytes. Rejected: **the giant's share** (it is the player's
  giant's files only, and full); **a new titans' share** (it would have to take the nine titans' files out of the
  people's share too - their prefixes, budgets, estimates and tests - for one more line: offered as a follow-up);
  **smaller maps** (512 px normal and albedo would ship about 1.3 MB less, but put about 16 cm of him in a texel where
  1024 px puts 8: his seams and strata would blur at the fight's 30-70 m; not rendered).
- **No code-built body kept (F3-4).** The body made at load is deleted, not kept as a fallback or a low preset: one asset
  and the importer's LODs serve every distance, and a missing asset is reported as every titan's is. `WorldbreakerBody`
  stays for what is still code: his heart's crystals and hollow, the last chain's links, his boulders.
- **The hit shapes stay (F3-5).** No `BOXES`, `KNEES` or record value moved: the body keeps F2's proportions (the crown
  34.2 m, the breast's front 3.55 m at 26 m) and the heart moved 0.23 m forward into its hollow, still inside the
  heart's hurtbox. The kneel's, the camera's and the fight's suites pass unchanged.
- **His textures (F3-6).** Albedo and normal 1024 px (VRAM: DXT1, BC5), the ORM 512 px VRAM-compressed (no palette band
  in it, unlike the people's lossless ORM), Stoneback's tileable stone normal as close grain on the hide and as his
  rock's texture. The ORM's B carries his wrath's glow (the seams, the more the nearer his heart), so the phases need no
  rest position in the shader.

**G1 the Worldbreaker towers** (`docs/systems/G1.md`; a post-release polish of 0.19.0-m19):

- **80 m, the whole actor carried up (G1-1).** F2 rejected a taller Worldbreaker because his hit shapes and heart would
  move; the owner's core wish - meeting something bigger is felt - outweighs it. 80 m (262 ft) is 1.87 x the stage-10
  giant (the brief's 1.8-2.0): his kneeling heart comes to 36 m, inside the giant's comfortable swing (38.4 m) with room
  to spare, where 85 m would put it at 38.3 m, on the edge; his standing heart at 59 m is far out of its reach (43 m).
  One constant (`WorldbreakerModel.HEIGHT_M`) carries the model, the skeleton's scale, every hurtbox, anchor and kneel
  frame; his record and blows' shapes x4/3, his speeds by the square root (a longer stride, a slower cadence), the
  rig's world-metre pieces, the test arena, the sounds of his voice and body x0.91. Standing only his legs and belly
  are in reach; down, his breast and heart (kneel-hit tests). Rejected: **85 m** (the kneeling heart on the edge of the
  swing); **a taller model on the old hit shapes** (a giant would strike air at his shins and his heart out of its
  place); **the arena's world data scaled** (his territory's ring and hunting line stay: the world data is at its cap,
  and the ground at the Horns' foot holds him).
- **The towering framing made robust (G1-2).** The arm grows with the distance (he keeps his true size at 110 m) and the
  lens fits the pair; the world in its road is met by the least changed clear framing (shorter, turned round the pair,
  the other side) before the usual arm; the free camera stands aside and drifts round the pair; the view's turn past
  12 degrees is the view's alone, so the swing and the stick keep the lock's line (a bigger control turn sent kneeling
  heavies into his head: PlayerAttack turns a blow only within 40 degrees of the camera's yaw); the giant lifts its head
  to him; Settings' `boss_framing` (default on) turns it off. Rejected: **climbing to the usual arm** near walls (F2's,
  which lost the framing at the Horns' foot); **a fixed side-on camera** (F2's reason: the controls turn with it);
  **turning the controls' yaw the whole way** (the swing's 40-degree limit).
- **A titan's face and hide of rock (G1-3).** In the kit: the face worn from a man's into rock (ears, lips, nostrils
  worn away; a broken nose ridge; deep sockets) and into broad worn planes; the beard three ranks of rock locks; the
  hide's fractures two networks drawn out along his forms with faults and chips, its strata the contours of his forms;
  crags fractured with flared feet, the hide turned to rock round them, the spine one broken crest, the mantles bedded.
  Rejected: **faces cut to the planes' intersections** (sharp creases the decimation tore into slivers and smeared
  texels); **a hand-sculpted face** (nothing to sculpt with here; it would not regenerate).
- **Grips shaped to what he holds; the yoke's weights (G1-4).** Each finger's curl solved against the held boulder (set
  between his palms, sized to touch both), the left fist closed round the chain and the chain run out of it; the yoke's
  skin weights smoothed and the clavicles lifted under Hammerfall's raised arms. Rejected: **keyed finger tracks per
  object** (nine tracks a hand in every clip, for poses the solve gives); **a corrective blend shape** (it would need a
  driver per frame and a sculpted target; the smoothed weights and the clavicles hold the yoke).
- **Balance at 80 m (G1-5).** Standing his heart is out of reach, so the fight is bringing him down more often and
  hurting him there: a fetter's topple 5 s (F2: 4), the chain's pull-down 7 s (6), his heart x2.9 (2.6), his blows'
  power x0.85, his health 10,500 (11,500), the Stamp's ring 25 m and the boulder's circle 15.3 m (not the full x4/3:
  fair to dodge in their warnings), a hurled boulder 100 (70). The duel bot strikes his kneeling breast from before him
  (it stood under his arms). Stage 10 wins 3 of 3 (losing 48-98 %), stage 9 dies 3 of 3 (BALANCE_LOG "G1").
- **The finale played (G1-6).** A gate suite plays the F1 fixture through in the real world with the bot - the walk, the
  wake, the fight to his kill, the end screen, Continue, the three epilogue talks - and the fight film is that run under
  `--write-movie`, one take through the giant's own camera. Found: Ysolde stands at Thornstead by then (the suite goes
  to the talker that stands).
- **The release notes (G1-7).** Only the height sentence changes ("262 feet to your 140"); the version stays 0.19.0-m19,
  the BUILD line by `tools/build_web.sh`.

**G2 the known issues closed** (`docs/systems/G2.md`; a post-release polish of 0.19.0-m19):

- **A giant of his height has outgrown the Cinder Titan (G2-1).** At stage 10 (42.7 m over his 41 m) the bot died 1 of 3
  and won in 206-359 s losing 61-75 %: his fight is his fire, and only the heat table's 0.55 fell off with size. What
  outgrows the other titans is size in the rules (their blows by the size ratio, poise by height, reach); his record's
  `cinder.outgrown` does it for his fire: a giant at least his height takes 0.4 of his heat, strikes through his molten
  crust whole and treads his burning ground out where it stands a second; the bot walks on through it while cool. Stage
  10 wins 3 of 3 in 70-104 s losing 20-25 % (his real hollow: 52-118 s, 9-32 %); stages 8-9 end on E2's ticks. Every
  earlier titan's stage-10 duel was measured: all outgrown (3 of 3 won, 4-38 % lost). Rejected: **cutting his health or
  his blows** (the intended fight at stage 9 would move); **less heat and a thinner crust alone** (heat x0.5, crust 0.8:
  112-207 s losing 25-46 %; heat x0.4, crust whole: 92-236 s, 14-64 % - the bot still fled his lasting fire for minutes); **heaves and grabs on him**
  (he is a 41 m titan to a 42.7 m giant, not a stone to lift; the fire was the gap).
- **The perk swing's aim stays the Worldbreaker's (G2-2).** The right general rule is the plain sweep's (the lock's region,
  a swing held back up to three ticks for it). Made general over the titans' tier: the Broken Warden's stage 5 dies 3 of
  3 (whatever his health: the same death seconds at 8,200) and the Frostbound's stage 6 leaves him at 24-27 % (its claim
  over 30 %); every other duel passes. Without the hold-back the Warden passes, the Frostbound still fails and the
  kneeling Worldbreaker's heavies reach his breast 2 of 6 times. Making it general means re-tuning the Warden's fight
  around his guard (his numbers, his guard rule and the bot's) - a package of its own; left for it (FOLLOWUPS "From G2").
- **The Worldbreaker's margin: his worst patterns readable, stage 9 apart (G2-3).** Rupture warns 2.0 s (1.6) and its
  line strikes a giant once (`bolts.once`); the Stamp 1.4 s (1.25), the Heave's stoop 2.7 s (2.35), the Horns' Fall 2.4 s
  (2.0). His blows were all clamped at the size cap (x3.0) for both stage 9 and 10; their exponent 1.4 with power x1.246
  keeps stage 10's and gives stage 9 a quarter more; his health 12,000. A stage-10 giant's own tools: his heart x3.1,
  the pull-down 8 s, a hurled boulder 130. Stage 10 wins 3 of 3 in 103-115 s losing 53-68 %; stage 9 dies 3 of 3 (him at
  32-76 %). Rejected (each with the readable patterns, before the stage-9 rule): **his health +1,000** (stage 10 lost 94-97 %);
  **the Horns' Fall at 2.4 s** and **the Heave's stoop at 2.7 s** (stage 9 won one each) - kept once stage 9 had its own
  rule; **the readable patterns alone** (stage 10 died one, losing 52-100 %).
- **The framing's way is checked; its search bounded (G2-4).** A new framing is eased to only when the points a quarter,
  half and three quarters of the way keep the giant's chest in sight, else the camera cuts; an eased point that loses it
  cuts too; at most one cut in 1.5 s, the framing held after it. The search: 40 sweeps a frame at most, continued in the
  next frames; where nothing is clear, every 0.3 s (G1: every frame). Worst case headless 2.9 sweeps and 0.20 ms a frame
  on average, 40 and 2.3 ms at most (G1: 55 and 2.3 ms every frame). Rejected: **always easing** (G1's: the crest at
  70 m); **always cutting** (a cut each time the framing changes: the camera jumps where easing is clear); **checking the
  way with the five sight lines** (the giant's chest is what a crest hides; his sight lines are the framing's own).
- **The stick follows the screen (G2-5).** Under the towering framing the stick's forward is the view's yaw (the controls'
  yaw and the view's turn round the pair); the swing and the lock keep the controls' yaw within G1's 12 degrees, so
  kneeling heavies still strike his breast. Without the framing nothing changes. Rejected: **turning the controls' yaw
  the whole way** (G1's reason: the swing's 40-degree limit sent heavies into his head).
- **His territory carried up (G2-6).** The ring 173 m and the hunting line 205 m (F1's 130 and 154 x4/3), two numbers of
  the same width in the layout and its chunk: the world data stays 5,750,472 bytes. His sight (120 m) unchanged.
- **The default tier back under its warning (G2-7).** Six titans' rule suites (the Hollow Titan's, the Cinder fire's, the
  Worldbreaker's rules and body, the fetters', the cold's: 7.4 s) moved to the slow tier whole: 64.9 s here (73.6).

**H1 one player screen** (`docs/systems/H1.md`; a player-experience package of 0.19.0-m19, no story or balance change):

- **One screen for the giant on I (H1-1).** `PlayerScreen` holds the bag and the giant, the Character tab (attributes
  spent, growth), Talents, Abilities, Titans (with the materials), the Journal, the Map and the Settlements as tabs (a
  click, Q / E, 1-8, LB / RB), the stats always beside them. The old screens' names are aliases of its tabs
  (`ScreenStack.ALIASES`): C, J, M, the pause menu's Character and every `open("map")` reach it; on its own tab a key
  closes it. The journal and the map are their own screens as pages (`UiScreen.host`), so their rules and tests stay
  theirs. Rejected: **keeping the screens and adding tabs to each** (five screens still; the owner asked for one);
  **rewriting the map and journal inside the player screen** (1,500 lines of tested behaviour for no player gain).
- **What a shrine owns stays a shrine's (H1-2).** The abilities on keys, the talents, the ancestry, rest, growth and the
  look: shown read-only with where to do them; standing at a shrine (its activation radius) the Abilities tab takes
  drags onto keys (`set_slot` with that shrine: the rule's own check) and the Talents tab opens the shrine's Talents tab
  (its checkpoint taken at once: the player screen under it counts as the shrine's own). Attribute points are spent
  anywhere, as the old inventory's Attributes button did. In a fight the screen opens (C, M and J always did) but nothing
  in the bag changes: the old inventory refused to open there; the rule (no armour or weapon change in a fight) is kept,
  only the looking is allowed.
- **Icons drawn in code, one spec a thing (H1-3).** `IconBook` / `IconPaint`: 192 icons, each its own silhouette, colour,
  badge, category frame and rarity border; nothing added to the 60 MB pack (rendering the 3D models to an atlas would
  have cost bytes the pack has not got, and the armour models do not exist for every piece). A test fails on two alike or
  one missing. Rejected: **rendered model thumbnails** (size; not every item has a model); **a glyph per kind with colour
  only** (the old way: every material the same box).
- **The arrangement is saved, additively (H1-4).** `GameSession.expansion["bag"]` (`BagOrder`): optional within schema
  3; an older save shows the bag by kind; an older build drops it. Rejected: **a schema 4** (nothing else needs it).
- **Drag and drop on Godot's own, pick up and place for keys and pads (H1-5).** Every move a mouse makes has a key and
  a pad way (Enter / A picks up and places, F / X at once, Esc / B puts back); refusals say why where the drop would
  land. Rejected: **a mouse-only drag** (the brief: nothing mouse-only); **a context menu** (no use or drop action
  exists; right-click puts on or takes off at once).
- **The map takes the whole width (H1-6).** Beside the stats the map's view was 650 px wide and its region labels no
  longer fitted (P39f's label test); on the Map tab the stats hide and the level tabs float over the map's corner.
- **Low preset: a still portrait (H1-7).** On Low (the Web always) the giant in the inventory is drawn once when the
  tab shows and again when what he wears changes (`GiantPreview.still`, `render_once`); on Medium he idles live. The
  screen builds in 21-48 ms in software rendering; Low's portrait frame costs about two median frames, once.

**H2 player experience: the jump, the arm, the cloak** (`docs/systems/H2.md`; 0.19.0-m19, no story or balance change):

- **The jump scales with the giant (H2-1).** Each stage's `jump_velocity_mps` and `gravity_mps2` give an apex of 0.31
  of his height at stage 1 tapering to 0.20 at stage 10 (1.2 m to 8.7 m), 0.6 s to 1.2 s in the air, with a crouch, a
  1.35x pull on the way down, a buffered press, coyote ground, a landing thud, dust and shake, and the camera lagging
  his height in the air. Rejected: **real gravity at every size** (a 42 m giant would hang 2.6 s: floaty);
  **one velocity for every stage** (the old way: invisible at size); **landing damage to small enemies** (no existing
  rule; a balance decision for the owner).
- **Space jumps, Ctrl dodges (H2-2).** F stays a jump, a double tap of a direction dodges (a setting), the pad is
  unchanged. Only the defaults moved: a layout-1 settings file migrates once, and a player who rebound the jump or
  the dodge, or put Space or Ctrl on another action, keeps both as he had them. Rejected: **rewriting every saved
  binding** (a rebinder's layout is his). Known risk: in a browser, Ctrl with W, T, N or 1-8 is the browser's
  (close or switch tab); the double tap is the Web player's alias.
- **The chest-to-arm volume restored at the source (H2-3).** `PROPORTIONS["deltoids"]` 0.75 -> 0.04, the owner's
  Character-Creations value; the skeleton is read from the 0.75 reshape so no bone, clip, hit shape or grip moves.
  The freeze's mesh hashes re-taken (its bones and clips unchanged). Fit: cloaks 6 mm more over the shoulder, the
  design-hiding share 0.74, a far level from the whole mesh when the importer's overshoot. Rejected: **mapping the
  offsets onto the exported meshes as the repository did** (every rebuild would lose it); **a new skeleton** (every
  clip, hit shape and duel tuned on it).
- **The cape is cloth (H2-4).** A fixed-step (120 Hz) verlet sheet over the three cape chains in world space, with
  the body's capsules and a front plane, scaled by size and time; the springs stay for hair and beards. The Hollow
  Titan's mantle swings in its shader. Rejected: **tuning the engine's springs** (variable step, no collision with
  the legs, the clamps popped); **a cloth mesh simulation** (cost on the Web).
- **Gameplay feel only (H2-5).** No balance number changed: the jump costs no stamina as before, dodge and its
  i-frames are untouched, the titans' duels pass.


**H3 gameplay feel: the crush, smooth motion, the cape in a jump** (`docs/systems/H3.md`; 0.19.0-m19):

- **A landing foot that covers a body crushes it (H3-1).** The owner's rule, by measurement: the giant model's own sole
  (its outline within 6 cm of the ground, scaled with the stage) against the body's footprint from above (its collision
  shapes and hurtboxes); the body is crushed when it fits inside the sole somewhere, in any turn (the size: "large
  enough proportionate") and its middle lies under a sole where he came down (the place). Soldiers from stage 5, wolves
  6, dire wolves and crates 8, trolls' whelps, ogres and riders 9, trolls never. Rejected: **a list of names per
  stage** (the owner asked for proportion; a new body would need an entry); **the body wholly inside the sole where it
  stands** (a 17 cm window at the stage a soldier first fits: it would never happen); **the bounding box of the foot**
  (the heel is half the ball's width).
- **A crush is an ordinary kill, and accidents spare whom area effects spare (H3-2).** One hit of the player's (melee,
  99,999, unblockable, unavoidable) through the hit queue: the XP, loot, quests, world state, morale, awe and the save
  are a weapon's. Never crushed: titans, bosses and story foes, rival giants, training posts, the unkillable, a body in
  his hand, and what `HitFactory.skip_candidate` spares (decision 17: a faction's townsfolk, allies); props refuse as
  they refuse any blow, and a faction's house is an offence as a trample is. Rejected: **an instant removal outside the
  hit path** (XP, loot and quests would need their own copies); **crushing neutral townsfolk as an offence** (an
  accident under a 40 m giant would turn a town; the area-effect rule already says no).
- **Walking keeps P26's trample; only a jump's landing crushes (H3-3).** The trample stays props of a `trample_stage`
  walked into; Heavy Footfall is unchanged. Rejected: **every footfall at size crushes** (a stage-5 giant would kill
  every soldier he walks past: a balance change no rule asked for; his capsule keeps people out from under his feet as
  he walks, so the place could not be judged honestly). The owner may want it: FOLLOWUPS.
- **Smooth motion: the engine's interpolation, opted into body by body (H3-4).** `physics/common/physics_interpolation`
  on; the tree's root off; the bodies the simulation moves on; their rigs and the camera rig (posed in `_process`) off and
  drawn at the body's interpolated place; the camera, the cape, the crowds, the chains and the lock marker read the drawn
  place. Headless runs keep it off; a setting ("Smooth motion", on). Rejected: **interpolating the whole tree** (every
  node moved in `_process` - forty-odd rigs and effects - would shake: measured); **a hand-made interpolation of the
  giant and the camera** (the engine's covers every body for one rule); **running the simulation at the screen's rate**
  (determinism).
- **A teleport is snapped (H3-5).** `GameSession.place_player` resets at once; Sim resets any interpolated body that
  moved over 4 m in one tick (a 42 m giant's sprint is 0.4 m a tick); pooled debris and projectiles reset when put out.
  Rejected: **a reset call at every teleporting site only** (the debug moves, the pooled bodies and later code would be
  missed).
- **The cape is carried off the body, not thrown (H3-6).** A capsule's push moves a joint's place a step ago with it (no
  speed from a push); no joint swings more than 80 degrees from its drape. Rejected: **stiffer cloth or more damping**
  (the push's speed was the fault: a stiffer cape would still pop); **no back capsules** (the cape would pass into him).
- **Measured, not assumed (H3-7).** The judder numbers (`tools/h3_jitter.gd`): stage 1 from 1-4 cm a frame to 0.01;
  stage 10's giant from 3-11 cm to under 0.1; the frame cost and the draw calls unchanged in the sandbox. The soaks and
  bots that jump may crush now: their baselines move with it (the check's own record).


**H4 crush underfoot: a switch, footfalls and stomps that crush, a thrown body's fatal fall** (`docs/systems/H4.md`;
0.19.0-m19):

- **One switch for every crush, on by default (H4-1).** "Crush underfoot" (Settings → Gameplay; the key G, the action
  `crush_toggle`, rebindable; a HUD line says which) gates the jump's landing (H3) and the new footfalls and stomps:
  off is no crushing at all. Rejected: **a switch for the walking alone** (the owner asked to turn crushing off; a
  landing that still crushed would surprise); **a pad button by default** (the pad's buttons are all taken; the
  settings page reaches it).
- **Footfalls from the simulation, and a foot that does not stop at what it covers (H4-2).** A footfall every 1.45 m x
  k of ground (the walk clip's half stride, a number), the feet in turn, the sole at the gait's heel strike (ahead by
  the clips' duty x the step); with the switch on a body or prop his sole covers no longer stops him - ahead of his
  motion (60 degrees) it is stepped on at once, beside him he steps past it (each ignores the other's collision until
  it is clear). The H3 cover rule, exemptions and ordinary kill. Rejected: **the footfalls alone** (his capsule keeps
  bodies off the ground under his soles, H3-3: what he walks into would never be under a foot);
  **the rig's footfall signal** (presentation, per frame: the simulation must not read it); **the sole swept along its
  swing** (no foot lands there); **walking through everything** (a troll or a townsman would no longer stop him).
- **The stomps crush where their foot lands; the measuring runs keep footfalls and stomps off (H4-3).** Heavy Footfall
  and Titan Stomp: the right foot planted where it stood (the stomp clip's plant); the low stamp and stomp: the foot on
  its point. Earthquake and Shattering Tread (a slam and a crack ahead, no foot) do not. Every `--no-user-settings` run
  (tests, bots, soaks, the gate) keeps the footfalls and stomps off unless it asks (`CrushRules.footfall_mode`), the
  landing following the setting as H3's baselines have it: no balance measurement moves. Rejected: **on in the bots**
  (every bot fight at stage 5+ would change); **off by default for players** (the owner asked for the fun, optional).
- **A thrown body that falls four of its heights dies where it lands (H4-4).** From the top of its flight (its middle's
  highest less its middle's height) to the floor where it is set down; four of its own heights and never under 4 m (a
  soldier 7.2 m, a wolf 4 m, an ogre 13.6 m, a troll 22 m) kills it as one ordinary hit of the player's in place of the
  landing hit; less is the landing hit as before. Only the player's throws; CrushRules' own exemptions (titans, bosses
  and story foes, rival giants, training posts, the unkillable, protected records), not the area effects' spared (a
  throw is deliberate). Always on, not under the switch. A thrown engine already smashed on landing (P32). Nothing new is
  throwable. Rejected: **a fixed height for every body** (a wolf and a troll are not alike); **the fall from the hand**
  (a big giant's hand is the throw's start, not a fall: the apex is); **under the switch** (the owner asked it
  separately, and it is a throw's result, not a step).
- **A crush and a fatal fall are labelled, not numbered (H4-5).** "CRUSHED" and "FATAL FALL" over the body, no "KO", in
  place of 99,999 (H3's follow-up).
- **Tested in the slow tier, filmed (H4-6).** `test_h4_crush` (about 4 s) sits in the slow tier: the default tier is at
  its budget. The films: `tools/h4_film.gd`.

**H5 the owner's report: the Standing Stones, the crag trolls, the loot panel, the talent tree, quest marks**
(`docs/systems/H5.md`; 0.19.0-m19):

- **The Standing Stones' ring opens for a great giant (H5-1).** Twelve stones 5 m wide on a 34 m ring left 12.6 m gaps,
  narrower than a stage-9 (13.8 m) or stage-10 (16.7 m) capsule, with the shrine and its waking spot inside: six
  trilithons with 23 m openings now (`stone_circle` `pair_deg`, `turn_deg`), one facing the shrine's front and one the
  road, rebuilt by the builder. Swept: stages 1-10 at the Stones and every respawn point at stages 7-10. Rejected:
  **moving the shrine out of the ring** (the ring is the place's point); **a stone fewer** (the gaps still close to
  14 m - stage 10 needs 17); **no collision on the stones** (a giant through a solid-looking stone).
- **The Hoar Crags' trolls on a shelf a scree slope reaches (H5-2).** The frost trolls (Last Hearth's deed) stood on a
  55-degree flank 20-45 m above any walkable ground: a shelf at 222 m and a scree slope of about 23 degrees, 30 m wide,
  from the barrows' side; the trolls den on the shelf. Rejected: **moving them to the foot** (the owner asked for a way
  up, and the deed is "drive them off the crags"); **a stair or ramp of stones** (a natural scree reads as the
  mountain's). The owner's "rock" is read as this group: the other late troll groups were walkable already.
- **No loot panel (H5-3).** The bottom-right list of carried materials (P39f) is removed; the pickup's centre message,
  its sound and the inventory's NEW stay. Rejected: **a setting to hide it** (the owner asked for it gone).
- **The talent tree drawn as lanes of tiers (H5-4).** One lane per tree, nodes of one size in five tiers (two columns,
  the crown centred), straight connectors (a plumb line in a column, down-across-down into the crown), three states by
  fill, frame and text, the points once at the top, the one detail box. The same script on the shrine and the player
  screen; its focus rows and API are unchanged (the pad, keyboard and mouse behave as before). Rejected: **diagonal
  connectors into the crown** (they cross the tier gap at a shallow angle and read as noise); **icons on the nodes**
  (the names fit; the detail box has the icon); **a tooltip-only detail** (the pad has no hover).
- **Quest marks from the data, never a list (H5-5).** "!" when a conversation's choice now would start a quest, "?" when
  one would complete an active quest's current stage, found by walking the conversation's available choices and
  applying their effects as the session does, to a copy of the context. A fixed-size glyph (30 px at 720 p) projected
  over the head, hidden in conversations and under screens. Rejected: **a "giver" field on NPCs** (a second source of
  truth that drifts from the dialogues); **marks for every quest the person is in** (a "?" must mean "hand in now");
  **a world-space label** (it shrinks to nothing from a stage-10 camera); **map and compass marks** (neither marks
  people; left for the owner).
- **Tested in the slow tier, still by still (H5-6).** `test_h5_shrine_sweep` (about 107 s), `test_h5_troll_reach`
  (about 10 s), `test_h5_talent_tree` and `test_h5_quest_marks` (a few seconds each), the HUD layout test's loot case;
  the default tier is over its budget. Stills: `tools/h5_stills.gd`.

**H6 the quake's foot, townsfolk underfoot, the weak points made to work** (`docs/systems/H6.md`; 0.19.0-m19):

- **Earthquake and Shattering Tread crush under their planted foot (H6-1).** Their legs play the stomp clip (the right
  foot lifted through the windup, planted as the crack starts) and they join `CrushRules.STOMP_ACTIONS`: that foot
  crushes what it covers on the first active tick, under the same rules and switch as Heavy Footfall; the crack ahead
  is the shockwave's hit, never a crush. Rejected: **a crush along the crack** (a crack is not a foot: 30-48 m of
  deaths would be a new ability, not a step); **a new clip** (the stomp's foot already reads as a planted stamp).
- **Townsfolk are crushable, as an offence (H6-2).** A faction's own neutral people (not a spectator) are no longer
  spared by a crush; the crush is a deliberate blow, so `FactionState` warns the town and a second within 30 s turns it
  hostile. Protected talkers, the unkillable and allies stay spared. Rejected: **an accident with no consequence** (the
  owner asked for townsfolk underfoot; a town that shrugs at its dead reads wrong); **hostile at the first** (one
  misstep in a crowd should warn, as a stray blow does).
- **Quest marks over things, on the map and on the compass (H6-3).** A "?" over a thing used with E when using it
  hands a stage in, found from what the thing says it would set (`Interactable.quest_effects()`) read as a
  conversation's choices are; never a "!" over a thing (no quest starts from one). The people's marks anywhere in the
  level (`QuestMarks.world_marks()`: the encounters' people and the layout's talkers, now in the world index) go on the
  compass (the three nearest within 600 m, the HUD's gold glyph) and on the map (in the chunks seen, its labels clear
  of them). Old Bram's "?" with the Stoneback standing is right (his stage is handed in by talking to him). Rejected:
  **a "giver" field on things** (a second truth beside their effects); **every mark in the level on the compass** (a
  wall of glyphs at Millford); **a "!" over a discovery's place** (nothing there to talk to or use).
- **A talus, not a ramp, up the Hoar Crags (H6-4).** The world builder's new `talus` feature: a fan widening to its
  foot, ragged edges, a wandering line and concave profile, flanks at the angle of repose (33 degrees) blended into the
  ground, strewn stones (shared meshes in the chunks' scenery); the shelf's pad falls away in an irregular 32-degree
  skirt (walkable, so the Giants' Barrows beside it stay reachable at stage 6). Never under 21 m wide. Rejected:
  **the ramp with noise on it** (still a ruled band with walls); **loose stones as solids** (a giant snagging on
  pebbles); **a path cut into the face** (the owner: natural).
- **The Ancestral Circle as five trilithons (H6-5).** Its ten evenly spaced stones left 13.3 m gaps (a stage-10 giant is
  16.7 m across); five close-set trilithons leave about 24 m openings, one facing the causeway, the fifth bell moved
  inside a trilithon out of an opening. Every ring the world's data builds is swept at stages 7-10. Rejected: **fewer
  stones** (the ring's look is its count); **no collision** (a giant through solid stone).
- **The walking crush with the footfall; a settings page that wraps; tests in the slow tier (H6-6).** A body in his
  way goes under him and dies on his next footfall, still the simulation's footfall, not the rig's drawn foot. The
  Settings page's label column is a fixed 330 px with wrapping labels and no sideways scroll. `test_h6_crush`,
  `test_h6_quest_marks`, `test_h6_ring_sweep` (about 45 s) and `test_h6_settings_page` sit in the slow tier. Stills:
  `tools/h6_stills.gd`. Rejected: **reading the rig's foot** (the simulation never reads the rig); **a horizontal scroll
  with a hint** (the owner: not clunky).

**The giant's generated gear sets made craftable** (`docs/systems/B1.md`, the sets table; 2026-12-07):

- **Forge armour, not creator options.** The four generated sets (cloth, leather, bone, forged plate) become four armour
  sets of four pieces (head / chest / waist / legs for the cloth, chest / arms / waist / legs for the rest), each piece
  a recipe in the Make tab's "Plain gear" fold. Pairs that were generated as one outfit stay one piece (jerkin and
  shirt, cuirass and tunic, greaves and boots) so a set never shows its own under-layer missing. Rejected: **the
  creator's garment list** (gear that defends would be free there, and the creator's counts and the default record
  would move); **one piece per wardrobe file** (seven-piece sets of thin pieces, and a shirt worn alone shows his chest's
  shape in plain cloth).
- **Between the existing sets, below titan stone.** Wayfarer 5 armour (travel: stamina and movement), Tanner's 10,
  Bonewright 15 (beside Iron's 16, with heavies +4 %), Plate 20 (heavy, under Quarry's 30); costs in farmable
  materials only. One new material, Homespun Wool, from the farm raiders and robbers (C5: every material farmable
  before the titan it serves). Rejected: **titan materials** (the sets are town craft, not trophies).
- **Their pictures rendered from the pieces themselves.** The craft pictures of the sixteen pieces are Cycles renders
  of the wardrobe's own .glb parts with C5's lights and ground (the vertex colour, which carries build weights, is left
  out of the paint), bracers slid together from his A-pose's 2 m apart. Rejected: **modelled stand-ins** (the picture
  would not be the thing he wears).

## 3. Fixes from the milestone gate reviews

### 3.1 M2-M5 and their Ship gate

Each milestone gate, and the Ship gate at the end, had an independent review. Every confirmed
finding was fixed with a regression test, or handed to the package that owned the files through
`docs/plans/FOLLOWUPS.md` (all closed or deferred there).

| Gate | Finding | Fix |
| --- | --- | --- |
| M2 | The stage-1 light chain passed over a 0.9 m wolf at the giant's feet. | Weapon arcs gained `pitch_mid_deg` (a curved pitch); lights 1 and 2 dip low in front (P04). |
| M2 | The seeded soak no longer broke the fence after the wolves arrived. | A soak target order (engaged enemies, the fence, then the rest) and a `check.sh` coverage check. |
| M3 | A released body counted as broken poise, so one stagger allowed endless re-grabs. | `PlayerGrab.has_broken_poise`: a release's recovery is not a poise break (P07). |
| M4 | A tutorial prompt's fallback timeout lost its lesson (the quest stage could never complete). | A lesson stays open after its prompt is taken away (P13's tutorial director). |
| M4 | Threat arrows and the objective marker drew under the TIP box and the hotbar. | Both overlays draw last and slide along the edge clear of every panel (`HudEdge`, P16). |
| Ship | The handoff counted P17a's assisted runs of the four village outcomes as runs on the same game code, and as the M4 gate's evidence, but P17b retuned the game after them. | The four outcomes ran assisted on the final code (handoff §6.2, all completed) and the M4 row cites those runs; §1 and §6.4 say P17a's runs came before P17b's tuning (`test_ship_docs`). |
| Ship | The owner's spec names the AI tools it was written for and drawn from; the repository is meant to name no AI product or model. | One recorded exception: `GIANTBORN_SPEC_V2.md` stays verbatim, and its source note says so. No other file names an AI product or model. The hosting platform's own names are allowed, since they name no product or model: the claude.ai play link, the launcher's `claude:viewport-fit-sides` meta tag and `window.claude` hook, and the integration branch. `test_ship_docs` checks every text file in the repository. The owner may still redact the spec instead; the test's exception then goes. |

### 3.2 M6-M9

Each M6-M9 gate had a review (plan §1.3), and the M8 gate an audit and a re-audit besides; every
confirmed finding was fixed with a regression test or handed on through `docs/plans/FOLLOWUPS.md`
(open rows: `docs/M6_M9_HANDOFF.md` §8). The fixes, in short; the M6 gate's inline "M6 gate" notes
(P04, P17b, P19, P21, P23), each package's "M7 gate", "M7 polish", "M8 gate", "M8 screenshot pass"
and "M8 release" sections, and the M9 gate lanes' sections of `docs/systems/P39.md` and
`docs/systems/P39f.md`
"The M9 gate (lane aldmere): Fort Aldmere's gateway, the King's Road and the crown-first order" and "The M9 gate (lane ironreg): the Iron Regiment's phases, the breach after a death and the war camp's wall", "M9 gate (lane "balance")", "M9 gate (integration)", "M9 gate (catch-up)", "M9 gate (final)" and "M9 gate (the final round)" in P39.md, and "M9 gate (lane review)" in P39f.md (with `docs/BALANCE_LOG.md`'s M9 gate sections)
have the detail and the tests.

| Gate | Finding | Fix |
| --- | --- | --- |
| M6 | Seeded Valley bot runs played differently with and without audio. | The loading gate also waits for the level's navigation map, the autopilot waits with it, headless runs sync navigation on the main thread (P19; gate suite `test_valley_audio_determinism`). |
| M6 | A far threat sting reached the listener 21-30 dB down, under the combat music. | The sting and the aim lock moved to the mix's `alert` class (P21; `test_threat_audibility`). |
| M6 | The expert's crown stage on the intimidate path ran out its watchdog: a wolf pack broken by a giant that outmatches it kept coming back to harass. | Such a pack routs (`tactics.outmatched_rout`); the Valley bot's stall at an encounter lasts while it stays within 15 m (`docs/BALANCE_LOG.md`, "M6 gate"). |
| M6 | The web audio check could not tell a hole in the music caused by slow frames from a real fault, and its pass did not say the plan's criterion was not met. | Every report states the criterion's verdict, a default pass with holes says "the plan's criterion NOT MET", a failed run keeps its trace; the check has its own stub test (P23). The criterion itself is the owner's to run on a GPU (`docs/M6_M9_HANDOFF.md` §5.1: NOT RUN). |
| M6 | The Valley's largest views at `low` passed the 250 draw-call budget by 3-18 (five of the seven districts the walk measured, at 253-268; `docs/PERFORMANCE.md`, "Draw calls at the M6 gate"). | Recorded as a measured miss and handed on; fixed by P30's mid distance and P27's batched HUD (max 154; `docs/PERFORMANCE.md`, "Draw calls after P27"). |
| M7 | The Crownmarch's formation fights never threatened a stage-4 giant: the director leashed the toll fort's pikes as soon as they advanced, the advance stopped half a metre outside the brace distance, and the brace struck where its telegraph no longer was. | A formation's reach must lie inside its leash (a schema rule) and the director leaves an intact formation's members to it; the advance ends inside the brace distance; the brace keeps the band its windup drew (P30, P29; `test_m7_gate_fixes`, `test_m7_gate_world`). |
| M7 | The map offered fast travel to a hostile town's waystone, and the reload woke the giant at the stone it had left without a word. | Fast travel is refused for a stone its respawn blockers refuse, judged in the destination's level; a load that moves the respawn says why (P27, P29, P20). |
| M7 | Ranged units' firing, flee and rout searches spent up to 51 path queries in a tick (37 ms) at a giant 200 m away. | Searches keep the per-tick budget, take one candidate a tick and resume where they stopped; a target beyond the chase cap is not searched for (P24b). |
| M7 | The M7 web check had no music recorder. | `stream_check.mjs --world --audio` records the music across region borders (P24a's tool); the strict criterion is the owner's (NOT RUN). |
| M7 polish | The review's smaller items. | A migrated save keeps the stones it reached (P20); `build_web.sh` fails over the milestone's budget (P22); the world's default walk route (P24a, P25); the toll fort's tower archers hold a post on the gate tower (P09, P29); civilians' searches within the budget and the human map's edge merge (P24b); a won oath drops its lead; an objective on another level leads to this level's door; a formation whose members all flee stays broken while its banner lives (P30). |
| M8 | The review's findings (numbered F1-F47) and the audit's and the re-audit's (N2-N4), fixed in six lanes over three rounds (m8y and m8e; m8b and m8s; m8q and m8p) and two fix-up rounds (the merges `6c83590` to `241bf80`). | Among them: no boss can be grabbed, and no fight input decides the yield prompt (F13, F7, N3.1); Harrok struck rises to a fight the bar and the music follow (F11); a boss out of sight walks round what hides the giant (F36); the battle's arena is the bailey and fits the caps with the gate garrison alive (F8, F9); battle kill XP paid once (F14); shrine choices and a boss's end saved at once (F15, F38); the world's main thread checkpointed (N4.2); world events left behind hold no slot and survive a Continue, and the siege's shots burn the longhouses (F2, F19, F12); wanderers on open roads, the index's road kinds (F18); the world's scripts loaded behind the loading screen (F26); every view of the world at 40 static draw calls or fewer at `low` (F27); every size gate names its stage (F29); the main-thread combinations win every oath through its real writers (F3); the crown's battle and ridge write the oath's meeting (F39); the stage-4 Matriarch re-measured and handed to P39 (F37). |
| M8 screenshot pass | Trees hid the giant; the lock line was blank; riders never charged. | Trees between the camera and the giant fade (`scenery_fade.gdshader`, V1); the lock line names the target and its distance again (V2); riders hold their pickets and charge within reach (V3). The HUD, map and screen rows went to P39f (fixed in W23). |
| M8 release | R1 (blocker): a checkpoint held back before Fort Aldmere's battle was committed mid-battle, and after a death or a Continue the giant was shut in the bailey with a Wall that never came back. R2: the title's save line named a respawn Continue did not use. R3: the novice cannot win the Iron Regiment. | R1: no checkpoint while a fight is engaged; a battle starts every attempt afresh and repairs a save written mid-battle; Harrok's talk ending mid-duel ends the duel without a victory (P34, P06, P36, P19, P20; `test_battle_reload`, `test_fight_checkpoints`, `test_iron_regiment_reload`). R2: the line names where Continue wakes the giant. R3: left for P39's balance pass. |
| M9 (W23 confirmation) | The Iron Regiment's Charge (at 0.60 of the battle's bar) and Last Stand (0.25) could not begin while the fort's ballistae and the Wall's two crews stood (the bar stopped at 0.622 / 0.670 after the Wall, 0.452 / 0.465 after the riders). | A layout defect: the thresholds are 0.70 and 0.50 for every composition (commit `a7da72d`; `test_aldmere_stonehold_content`, gate `test_iron_regiment_world`). Also in W23: the brazier lure made the expert's alone (P39 fix-up 1), the raiders' give-up count (P39f fix-up 1). |
| M9 gate | Fort Aldmere's gate garrison stood in the gateway's mouth with about 5 m beside each flank, less than a stage-4 or stage-5 giant needs; two crown runs of three stopped there (W23). | Its pikes stand beside the gate's approach, not on its line (lane aldmere, `1855c3a`; gate `test_fort_gateway`). On the final code the unassisted crown-first order gets through to the battle. |
| M9 gate | The war camp's shield wall stood across the King's Road at the camp's entrance (30 stuck moments in W23's matrix), then on the diagonal to the Aldmere road's waystone. | The wall stands off the road (lane aldmere, `ea95089`; gate `test_war_camp_road`), then off that diagonal (lane ironreg, `0b6c233`). |
| M9 gate | The crown-first order: the Last Stand killed the assisted giant; all four of the fort's ballistae shot through the Wall, against plan §5.13. | The gate bastions' pair holds its fire until the Charge and keeps its crew counted (lane aldmere, `812e626`, `82eab0b`; `SiegeEngine.set_fire_held`); the HUD names which ballistae shoot and which join at the Charge (`40afc4e`, `f041f7b`; since `b1f2d29` a ballista whose crew is gone for good is left out). Assisted, the crown first wins the battle at its first attempt with no death (`final_after_orders`). |
| M9 gate | The review's major finding: the Iron Regiment's phases went by the battle's bar, which counts its ballistae, so breaking the bastions' pair early brought the Charge and the Last Stand together. | The phases follow the units' health with every engine counted whole (`BattleBoss.phase_fraction`); the bar shown is as it was (lane ironreg, `baaf6a8`; gate `test_iron_regiment_world`). |
| M9 gate | A death undid the breach of Fort Aldmere's gate (every death reloaded the waystone with the gate whole), and the garrison held the giant at the waystone. | The garrison stands down once the gate has fallen, and the breach is checkpointed then (lane ironreg, `23d4d3c`; its fix-up `bb8fab5` dropped the completion request for an oath's road, which had committed the war camp's first wreck mid-fight; gate `test_fort_breach_reload`). |
| M9 gate | The review's leash loop: a member returning outside its leash to a taken post ended its return early and came back, again and again. | A return never ends early outside the leash: it waits off the body on its post, answers a blow and asks for a fresh path after a detour (lane review, `0f89cdd`, `1623c00`; slow `test_leash_waits`, gate `test_war_camp_leash`). |
| M9 gate | The review's minors: an old save lost the director's event tracker; the discovery toast, the hotbar's labels and the map's focus label collided or overflowed; Reeve Tamsin's raid line; "The" in the middle of a sentence. | An old save's tracker as M8 had it (`471f02d`); the toast wraps, the hotbar's labels and the map's label keep clear (`6d06882`, `2c2ab0f`, `7b6cc19`); the reeve speaks of the houses a raid lost (`47b63f2`); "the" mid-sentence (`1f1ba46`) (lane review; `docs/systems/P39f.md`, "M9 gate (lane review)"). |
| M9 gate | No novice slew the Troll Matriarch (W23: six deaths each, no slay). | Tuning, data (lane balance, `b29ddb4`, `6c3d9db`): her phase 2 regenerates 13 hp/s, calls one whelp, and her frenzy is 35 + 40 with a 3.0 s punish window, so the novice can slay her; on the final code the conqueror novice slays her with three deaths (gate `test_matriarch_phase_two`). |
| M9 gate | Lone humans did not flee a stage-4 giant (4 % of their engaged time against plan §5.14's 70 %). | Tuning (lane balance, `ada7ebd`, `18b2708`): an awe tier takes 50 of a soldier's 70 morale before a giant 6x its height, and a soldier sent running does not come back. On the final code the lone soldiers flee 65 %; pooled with the archers and mages, who keep their range by design, 31 % (still missed: a design decision handed to M10). |
| M9 gate | The music was in `combat` 43 % of the stage 4-6 time among only lesser enemies (target under 25 %). | Tuning, mix data (lane balance, `4be451d`): the combat radius is capped at 40 m from a 10 m giant (decision 36); at the final round a hostile crewed engine's landed shot counts as its crew's hit (`3729d2e`). 9 % on the final code. |
| M9 gate | The world bot measured wrong or never tried what a player would (plan §3.23): it fought formations off its way, missed engines that shot it, left abilities unused, and the expert's dodge reserve kept it from every blow. | Measurement fixes in the bot only (lane balance, `73dad1c`, `36d7938`, `41fddb0`, `bd541da`; `docs/BALANCE_LOG.md`, "The bot (measurement fixes, plan §3.23)"); the integration's member scan skips a chunk whose unload is pending (`6e0c7a0`). |
| M9 gate | A thrown enemy fell through the world (found by lane balance's runs). | An enemy fallen through the world is set back at its home (`e3aae55`). |
| M9 gate | Lane balance's verification: the conqueror novice, now past the Matriarch, lost Harrok's slay - struck after his yield, he rose and killed it. | Tuning (`e35781c`): the Strike lands before he rises, leaving him 10 % of his health (`yield_at.strike_health_frac` 0.1). On the final code the conqueror novice of seed 1 still loses the slay (FOLLOWUPS "Harrok's slay", M10). |
| M9 gate | The final review: the Wall's routed men counted as fighting, so the Charge waited until they were cut down across the bailey; a provocation of the gate garrison from before the breach outlived the gate's fall. | Routed planned units count as fallen for the phases and the bar, whose notches follow the phases (`55a56db`; gate `test_iron_regiment_world`); the gate's fall lifts an earlier provocation (`504b989`). |
| M9 gate | The final review: the Moot's watching Skarn giants, within a stage-6 giant's reach outside the ring, were struck by its blows at Harrok and turned Skarn hostile for good. | The watchers are spectators whose blows offend no one, and they leave when Harrok is slain (`af0b7b9`; slow `test_m9_gate_final`, gate `test_stonehold_walkthrough`). |
| M9 gate | The final review: ranged members stepped past their leash for a firing point and were leashed home; riders sent home stuck against the giant in their way; a member answering a blow was held off its leash by any body on its post. | Firing points stay inside the leash (`6bdf7e5`); the riders' "way" wait starts sooner and backs off the body (`771e00b`); only a hostile holder keeps a member off its leash (`71e18df`); the diagnosis's far path check carries on where its query stopped (`c2644d4`, the bot's classification only). |
| M9 gate | The final round's Item B: the stage-4 novice loses the Iron Regiment battle to the inner ballistae and the Wall's pikes. | One tuning attempt (every ballista's reload 6 -> 10 s) lengthened the novice's lives but not to 1-3 deaths, so it was reverted; handed to M10 with its levers (FOLLOWUPS, "From the M9 gate's final round"). |
| Ship (W24) | The docs draft's claim-by-claim audit: 84 findings in README, ARCHITECTURE, DECISIONS and the handoff, 81 confirmed. | 77 applied in the draft (`be21318`); the other four in the release's commits: the strict `stream_check` command's `--build=builds/web` in the build run (`dfdfdfc`); the PERFORMANCE budget row's "3-18" draw calls, the two missing cairns' FOLLOWUPS row and the cited sections checked to exist after the gate in the commit that filled the placeholders (`5ad0f80`). |
| Ship (W24) | The world tour's tool quit at once when the campaign flag ended its run, so no `AUTOPILOT_RESULT`; its map shot was half empty. | Fixed in the tool before its commit (`5b59b41`): `_finish` hands back and waits; the map shot zooms out (`docs/systems/P40.md`). |
| Ship (W24) | The tour's shots showed three cosmetic problems no headless run had: the throne's prompt after the throne is taken, the map's empty half at the world's edge, the cut checkpoint toast. | Handed on, not fixed in the release (FOLLOWUPS, "From the ship package (P40)", M10). |
| Ship (W24) | Two Chromium checks (`stream_check.mjs --world --audio`, `world_check.mjs`) failed their default form on the release build on one hole each the recorder did not place on the main thread, at loads of 12-17. | Run again alone on the quiet machine: both OK, with `audio_check.mjs` again (`docs/PERFORMANCE.md`, "The 0.9.0-m9 release (quiet machine)"); no code changed. |
| Ship (W24) | The world tour's script had no committed `.uid`, which every other `tools/` script has. | Committed (`9f0112a`). |

### 3.3 M10 (the gate, lane look)

The look's findings of the M10 gate review and what was decided; the detail is in `docs/systems/P46.md`, "The M10
gate (lane look)".

| Finding | Decision |
| --- | --- |
| The creator's key light shone on the giant's back (LC-1). | The studio lights turn with the camera's yaw: the key always from the camera's side, the rim from behind. The rendered option check's floors were measured again in that light. |
| First person looking down showed the arms' shoulder caps as flat slabs (LC-3). | Fixed in the shaders, the body mesh untouched: while the camera is inside the head the limbs fade out towards the shoulders (a dithered discard in a box round them). New cap geometry was allowed only if this did not read clean at stages 1, 4 and 6; it did. |
| The model's mesh buffers are 5.87 MB against 3.5 MB (LD-3). | Accepted. The budget row is **6.0 MB** for the target catalogue: every hair, beard and garment mesh is resident whichever a look shows. Loading a style on demand is left to M11. |
| The fullest look draws 4,118 primitives at 121-130 m at 1920x1080 against 4,000 (LD-4). | Accepted and recorded: 3 % over between 120 and about 150 m at 1080p only, met at 1280x720, and the game's camera never stands that far from the player's giant. A coarser last LOD for the hair cards is M11's. |
| `giant_clips.glb` had no provenance row (LD-5). | Row added: computed keyframes, no outside animation data. |
| The hair's card tips at the creator's framings (LC-6). | First handed to M11, then required at the gate and done: a fringe of narrow cards at the hairline of the four long styles, card roots that feather strand by strand, the full and the forked beard's cards as narrow pointed locks whose tips thin out, a beard that fades out seen from behind, the wild mane's locks laid under the shoulders' garments. A change was kept only where the before and after frames of all eight presets showed it clearly better: the short and the braided beard keep their cards. `giant.glb` regenerated; `--giant-full` bit-exact. |
| The default skin read orange-red in the world's light (OR-1). | First handed to M11, then required at the gate and done, parameters only: the skin's `bake_tone` is the default tone, so the default look draws the albedo as the kit baked it (the approved renders' skin) and the other tones scale it by their swatch against the default's; the light's wrap is less red. **This sets aside plan M10 §2.8's row for `bake_tone`** (the constant (0.69, 0.53, 0.44), the kit's bake parameter): with it the default look multiplied the bake by (1, 0.80, 0.74). |
| The far primitives and the mesh buffers after the hair changes. | 3,920 primitives at 121-130 m at 1920x1080: the 4,000 row is met. The mesh buffers read 5.98 MB of the 6.0 MB row. |

### 3.4 M10 (the gate, lanes ui and web)

The other two fix lanes of the M10 gate (the review of the W27 merge: four reviewers over the plan's
eight lenses, every finding verified adversarially; 19 of 21 confirmed). The detail is in
`docs/systems/P44.md`, "The M10 gate's fixes (lane ui)", `docs/systems/P43.md` and `P45.md`, "After the
M10 gate (lane web)", and `docs/PERFORMANCE.md`, "The M10 gate, lane web". Every fix has a regression
test that failed before it.

| Finding | What was found | Fix or decision |
| --- | --- | --- |
| LA-1 (major, ui) | With the mouse a click on a preset below the focused one was lost whenever the pointer moved at all while held: the focused preset's description opened under its button and moved every button below it. | The description is shown in one label under the list; no preset button moves. `tests/slow/test_creator_mouse.gd` sends real mouse events to every preset and swatch row; no suite had. |
| LA-2 (major, ui) | The first click on a colour swatch was swallowed whenever the focus was on another row (hair, beard, ink, paint and dye colours): the row sent the focus back to its chosen swatch while the button was held. | A focus that arrives with the left mouse button down stays on the pressed swatch and applies it; the keyboard and the pad still enter a row on its chosen swatch. |
| LB-1 (major, ui) | The creator at a shrine edited a later build's look (`v` above 1) in place: Keep stored it altered and still marked as the later build's, the giant kept the default look, and unknown shapes raised script errors. No build writes such a record yet; `0.10` is the build that will meet them. | The creator starts from the default look (what the giant shows for such a record) and never holds the later record; a kept change stores this build's record; Cancel and Keep without a change leave the later record as it was. The Appearance tab says that the default look is shown (decision 78). |
| LA-3 (minor, ui) | The creator's preview was drawn at about 720x550 in every window, so upscaled 1.5x at 1920x1080 and 2x at 2560x1440. | On desktop the preview draws one viewport pixel per window pixel, up to 2x. **On the Web it stays at 1x**: the larger viewport's cost there was not measured against the budgets (a follow-up for M11). |
| LA-4 (minor, ui) | The footer hint kept the other device's line for the creator's own keys and buttons. | The creator notes the device of every event it consumes. |
| LA-5 (minor, ui) | Through the faded garments of a "Hidden by your clothing" row the sunken skin showed cut lines at the hips and notches at the shoulders. | While the garments fade the skin is not sunk. The warrior's outfit has nothing under its tunic, so the faded back view still shows bare hips: an asset change, left to M11. |
| LA-6 (minor, ui) | After Back from the launcher's world start the title's focus was on Sandbox. | The focus returns to the button that opened the creator only when one did, otherwise to the title's first entry. |
| LC-7 (minor, web) | The capture tour never captured the mouse, so "Click the game to control the camera" lay across every third-person frame and the video; its throw beat was refused, and the stomp, roar and buff after it with it. | The tour holds the mouse captured, throws as a player does, notes every cast that has not started by its shot and fells the arena's soldiers before the growth beats; `tests/gate/test_capture_m10_tour.gd` runs the whole tour headless. |
| LC-8 (minor, web) | The rendered rig probe could miss its heavy swing's active frame when a frame took long to draw. | The probe pauses the tree while a frame is drawn; the suites assert that no tick passed. |
| LD-1 (minor, web; downgraded from major) | Under CPU load the Web check's page grew to 4.3 and 6.9 GB after Begin and was OOM-killed. The verifier found it is not M10's: `0.9.0-m9` grows the same with the browser pinned to one CPU, and with evenly competing load the candidate finishes. | Recorded as the single-threaded Web build's level load in a starved browser on software WebGL; the allocation inside the page was not chased (M11). Each of the five Chromium checks now watches its page's renderer and stops with a FAILED line over 3,072 MB (`tools/web/memory_guard.mjs`). |
| LD-2 (minor, web) | The world's first frame on Continue was over the stall rule on the Web in six of seven readings (up to 4.61 times the median frame), and the loading screen's warm-up the plan asks for in that case had not been built. | Built: the loading gate ends by putting the camera on the giant and drawing the finished level three times behind "Loading...", the tree paused. The cause was the camera, which stood at the level's start through the load while the save had set the giant down at his shrine. After: 0.36 to 2.51 times the median frame in five runs. |
| LD-6 (minor, web) | The probe's "giant alone" draw-call reading was the difference of two live frames and moved by about 4 from run to run. | Both counts are the median of five frames of the paused level. Re-measured: 12 draw calls and 20,578 primitives for the fullest look at `low`. |
| LC-5 (minor, web) | In the brain's generic arm poses (a roar, the stomp, a buff) the weapon sits on the knuckle line with the fist hanging under it, and the open off hand droops. The tested swings are not affected. | **Deferred to M11**: the fix moves tip matching's socket and needs rendered frames of every weapon at stages 1, 4 and 6 (`docs/plans/FOLLOWUPS.md`, "From the M10 gate review"). |
| LC-2 (refuted) | The Stoneknuckles are drawn as a plank of boxes hanging from the fist. | The frames are accurate and the plan allows it: the player's weapons keep their low-poly meshes in M10 (decision 65; the owner's answer 4), the fists included. Not a defect of M10; realistic weapons are deferred. |
| LC-4 (refuted) | Scars and ancestry marks cannot be made out by eye in play. | Refuted at the game's resolution: at 1280x720 the back lashes, the forearm slash and the lightning tree read from behind. The reviewer had judged the option check's 320x240 tiles, where the giant is about 30 pixels wide. |

### 3.5 M11 Part A (Gate A and Gate A2)

Gate A reviewed the W30 merge (P50 and P51 on P48 and P49) through the plan's eight lenses (M11 plan
§4.1); two fix lanes (the look, then the motion) and a merge, then a second fix round, Gate A2, on what the
merge's own tour showed. The detail is in `docs/systems/P50.md` and `P51.md`, "Gate A" and "Gate A2", and
`docs/PERFORMANCE.md`, "M11 Gate A: the merged measurements"; `docs/M11_HANDOFF.md` §5 has the gate table.
Every change has a test that failed before it or a rendered comparison.

| Finding | Fix or decision |
| --- | --- |
| The skin read chalk-white where the sun lit it and grey-mauve in shade, with ragged bright islands (the W30 merge's frames against 0.10's). | Gate A: the lookup became a per-channel wrap (`SKIN_WRAP`), the albedo's grade eased (saturation 0.8, no gain), a tone away from the default takes back the bake's saturation. The default skin's near-white share 0.88-0.90 to 0.00; the studio match 5/255 to 26/255, accepted by the owner (§1.7, decision 3). `test_skin_world_render` (new). |
| First person cast no body shadow. | Gate A: the renderer culls shadow casters by the camera's mask, and the proxy was on the head's layer, which first person culls; it is on the limbs' layer (1). First person gains one shadow draw a cascade; third person is unchanged. |
| The braies showed bright slivers at the crotch in the world's light. | Gate A: the cloth's rim light ignores N.L; weave and leather take none (fur keeps 0.45). |
| The giant's native CPU a frame with secondary motion was 0.29 ms (§2.12: 0.12). | Gate A: a balanced, gated blend tree (a branch at no weight is not evaluated), the sway run by the rig with its nodes held, fixed parameter slots, no dictionary a frame: 0.136-0.143 ms merged with the picture unchanged (every bone within 0.000005 m). The owner set the budget at 0.15 (§1.7, decision 2). |
| The arms popped up to 81 degrees between two frames when a block started or ended. | Gate A: outside a tested swing each arm's joints move at most 1,200 degrees a second (20 a frame); the arms' worst step 20.0 degrees. The block's gameplay window is untouched. |
| The eyes did not move. | Gate A: the rig writes the eye's `look` toward the lock's focus point, else along the camera's level facing, clamped to about 7.6 degrees and eased. The creator's preview does not turn them yet (P55). |
| The Storm Herald's short beard (a shell) drew as one black mass, the Iron Veteran's greying crop near black with white specks. | Gate A2: the shells take the grey as the cards do, the cards' light and a sky sheen along the strands. A black shell beard face-on against the sun stays dark, as black cards are: accepted. |
| A hit from the front and one from behind read as the same frame; the side flinches leaned toward the hit. | Gate A2: the side clips' sign fixed in `kit/clips.py`; the rig adds the flinches at up to 2.5 times over 0.5 s: the head moves 0.31-0.44 m away from the hit (0.12-0.18 before). |
| First person at rest showed the club upright over the right third of the view. | Gate A2: `fp_rest`'s forearm turned 75 degrees, so the weapon lies low in the lower right corner at every stage (the stage-1 club 0.058 of the frame, 0.183 before). Stage 6's unreforged sword is a sliver there: accepted. |
| First person looking down showed the thighs' flat caps between the arms. | Gate A2: first person draws no legs, as it draws no torso: the skin and every garment discard the pelvis, legs, feet and caps by the region id in `COLOR.r` while the camera is in the head; the shadow keeps the whole body. No legs or feet in first person: accepted. |

### 3.6 M11 Part B (Gate B)

Gate B reviewed Part B's candidate (`47a0af6`) through the plan's lenses; one fix lane followed. The findings and
their fixes are in `docs/systems/GATE_B.md`; what was not fixed is in `docs/plans/FOLLOWUPS.md`, "From the M12 gate
review". Every fix has a test that failed before it.

| Finding | Fix or decision |
| --- | --- |
| **An accepted gameplay change inside Part B: the leash's contact rule** (W32, commit `d09f1d7`). A leash return outside its leash held pressed into a giant's body (its edge within `EnemyActor.LEASH_CONTACT_M` = 0.05 m of his, or into it) for `LEASH_CONTACT_WAY_S` = 1 s on end begins its wait at once ("way", or "post" when he stands on its post) instead of at its second path failure. It changes the war-camp riders' trap: in 20 of 60 Sim phases a rider stayed pressed into him up to 6.8 s, now at most 3.5 s, and every return ends within 11 s. Part B was to carry no gameplay number; this one is kept as a deliberate gameplay change, not a test fix. | Kept; recorded here and in `docs/BALANCE_LOG.md`, "Gate B: the leash's contact rule"; the 0.12.0-m12 release notes name it. The soak is unchanged (41 attacks, 33 hits, 4 kills, 2 fence breaks). `test_leash_waits.test_a_return_pressed_into_a_giant_for_a_second_begins_its_wait_phase_0` / `_phase_30` (slow tier): the wait begins on the 60th tick pressed into him, before any second path failure (with the rule off: 314 ticks and two failures). |
| The look's skip-unchanged cache (P57) left a piece hidden while the build or the layering changed with its old build and push when shown again. | The build and a garment's push are part of each material's own compared values; a whole look still about 0.33 ms. `test_giant_look_cache`, slow `test_giant_look_cache_random`. |
| The creator's grid showed another grid's or another dye's pictures (kept by option id), and a late picture overwrote the open grid's. | A grid forgets its pictures when it opens and shows only those its page asked for (by key). Slow `test_creator_thumbnails`. |
| Typing a name in a grid: Q, E, R, V, F acted mid-word. | The first letter puts the focus in the find box; those keys keep their meaning only as the first key ("/" for a name that starts with one). `test_creator_grid`. |
| The shrine's line and the Colours row ignored a garment's own dye. | Both resolve the dye as the look draws it (`Appearance.slot_dye_id`). `test_appearance_record`. |
| The picture cache was unbounded and keyed a garment by all three dyes. | At most 200 pictures, the least recently shown going first; a garment keyed by its one dye. `test_thumbnail_cache`, slow `test_creator_thumbnails`. |

### 3.7 M11 Part C (Gate C)

Gate C reviewed Part C's people and creatures; the code lane's fixes are in `docs/systems/P64c.md`, and what was not
fixed is in `docs/plans/FOLLOWUPS.md`, "From the M13 gate review".

| Finding | Fix or decision |
| --- | --- |
| Objects that are not people or creatures - the sparring post, the practice dummy, the ballista, the catapult, the talker's horn post and the speaking stone - still draw their box meshes beside the realistic people. | **Decided: they keep their meshes.** Part C replaced bodies (people and creatures), which animate and are judged as bodies; these are props and machines, built of the boxes and cylinders they are, and are not people. A later look pass may model them; nothing in Part C does. |

### 3.8 The open-world expansion's milestone A (the A5 gate)

A5 reviewed milestone A (A1-A4) from the dev head `9460595`, running every suspicion before calling it a finding (the
real game under Xvfb, the Web release in headless Chromium, the real world in the gate tier, saves the released
`0.13.0-m13` build wrote). The findings, their tests and the suspicions rejected are in `docs/systems/A5.md`; what was
not fixed is in `docs/plans/FOLLOWUPS.md`, "From the milestone A gate (A5)". Every fix has a test that failed before it.

| Finding | Fix or decision |
| --- | --- |
| The game's words on Stoneback were the developers' (his items' "A2: ... (no recipe yet)" in the inventory) and taught A3's fight (Bram: his legs "only knocking on a wall"; the quest: the charge and the back) after A4 made his shins the way a smaller giant wins. | Rewritten as the game's; Bram and the slay objective name the shins and the kneel. `test_expansion_text`. |
| **The lock framed his shins at every stage (A4-1's `lock_bias_m`).** | **Decided (A5-1): while he stands, a giant whose swing reaches a higher plate squarely frames the higher plate nearest its camera's aim; the shins only when none is within its swing; down, A4's rule. The lock-switch on a titan cycles his plates across the screen (a pick kept until a new lock or attempt), not the targets.** The duel bot picks his shins with the switch while he stands, so the balance stands as A4 measured it. Rejected: the nearest plate to the giant's chest (A4's, which the shins' bias always won), a separate plate input (one more binding for one titan). |
| **The intro replayed in play** (the brief's "from the title or the Character menu"; A4 did the title only). | **Decided (A5-2): the Character menu's Watch the intro plays it over the live world, only when a checkpoint could be taken** (no fight, no enemy hunting the giant: the replay moves the streamer's focus to Millford, and from far away the giant's chunks and their encounters unload and come back). The cutscene hides the level's titans while it plays and streams the giant's ring back in behind black before it closes. Rejected: replaying it as the title's cutscene-only session (it would leave the game in play). |
| The roster's unnamed tenth slot. | Harrok, sixth (his return at stage 8), as the owner's list has him. |
| A plain `tools/check.sh` passes without what A2 moved to the slow and gate tiers, and said it parsed every script. | **Kept as A2 left the tiers** (the default tier's 75 s); the plain run now says what it left out. The definition-of-done run (`--slow --gate`) is unchanged. |

### 3.9 The open-world expansion's milestone B (the B4 gate)

B4 reviewed milestone B (B1-B3: functional armour and the forge's crafting, the Ogre King as a signature titan, the
Rootwarden) from the dev head `61d2b8a`, running every suspicion before calling it a finding (the real game under Xvfb
driven by the UI probe's new titan tour, saves the released `0.14.0-m14` build wrote, the real Valley and the real
grove in the gate and titans tiers, the Web release in headless Chromium). The findings, their tests and the
suspicions rejected are in `docs/systems/B4.md`; what was not fixed is in `docs/plans/FOLLOWUPS.md`, "From the
milestone B gate (B4)". Every fix has a test that failed before it.

| Finding | Fix or decision |
| --- | --- |
| **Every save past the Valley that an older build wrote held the Ogre King's fall but none of his parts**: the Kingsfall set could never be made, and (B2's roster) his record listed drops the giant never got. | **Decided (B4-1): such a save is given his hide, crown-iron and bell-bronze once as it loads** (his defeated flag set, no record of him: `ExpansionState.owed_parts`, `SaveSlots.read`), and the load says so; his trophies' extras are not owed. A save this build wrote records him, so nothing is given twice. The load also brings the titans' records into line with the flags (a 0.14 schema-3 save showed him unmet until the next checkpoint). Rejected: a version check (the record is the save's own proof), leaving it (a 0.14 player could never make the set). |
| **A swing locked on one of the King's trophies landed on his torso** wherever it first touched him (`HitFactory.AIM_SNAP_M`, 4.5 m, set for Stoneback's 17.7 m, holds every hurtbox of the 8.5 m King): locked on his bell from the front a stage-3 giant struck his torso 2 swings of 3, locked on his keg from behind 5 of 6 - why no bot broke his keg. | **Decided (B4-2): a titan's record may set its own snap (`aim_snap_m`: the King 1.2 m), and for such a titan a swing locked on a plate beyond his body (his keg from his front) is not held back for it.** Stoneback and the Rootwarden set none: their fights are unchanged. The King's duels were re-run: the novice keeps B2's band, the aimed expert wins faster (BALANCE_LOG "B4"). Rejected: enlarging his trophies' hurtboxes (P11a's body and B2's fairness), scaling the snap with height alone (his torso's centre stays inside any share that keeps Stoneback's 4.5 m). |
| **The test tiers outgrew `check.sh`'s one-hour limit**: default, slow and gate took 3,020 s at B3 in one process limited to 3,600 s; the gate's first run here was cut off by it. | **Decided (B4-3): the signature titans' balance duels are their own tier, `tests/titans`** (Stoneback's balance and seeded duels, the King's fairness and keg, the Rootwarden's arena and grove duels), run by `--titans` and by `--gate` as a second process with its own log, limit (40 min) and budget (25 min); the first process's limit is 80 min (a hang guard, not the budget); the TIMES line names the titans' time. The default and slow tiers stood at or over their budgets on this machine (the dev head 74.6-76.2 s and 492 s): the titans' integration scenes moved to the slow tier, the world's seams and walk and the armour render to the gate (default 70.0 s, slow 414.8 s). Nothing was dropped. |
| The cutscenes drew the player's giant without its armour; the Materials tab listed only Stoneback's materials as a titan's; the Kingsfall recipes' "the Giantforge in the ruins" did not say the Valley; the snare's bind showed only the hit's white flash; the launcher called this build the milestone's first. | Fixed as found (B4.md G4-G8). |
| **The Rootwarden is harder in his real grove**: stage 5 loses 3 of 3 there (run alone; in the titans' tier it holds out to the limit with him at 18 %) where it won 3 of 3 on the test arena's floor. | **Decided (B4-4): recorded, not tuned** - one bot's measure in a new place, against B3's tuning on the floor, is not enough to move his numbers; the grove duels now run in the titans' tier and FOLLOWUPS carries it to the owner. |

### 3.10 The milestone B gate's fix-up (B5)

B5 answered what B4 left open (G11, G10, its "not run") on `pkg/b5` from `7e84380`; `docs/systems/B5.md`, BALANCE_LOG
"B5", FOLLOWUPS "From the milestone B gate's fix-up (B5)".

| What B4 left | Fix or decision |
| --- | --- |
| **G11: the titans' duels depended on the suites run before them.** | **Found and fixed (B5-1)**: the duels' start (above); a duel now gives the same numbers alone and in the tier, and after another titan's fight tick for tick (`test_stoneback_seeded`). Stoneback's numbers were re-recorded from the fixed start, and his stage 5 had to be re-tuned (B5-5). |
| **G10: the Rootwarden harder in his real grove.** | **Found and fixed (B5-2..B5-5)**: part G11 (B4's grove numbers were one draw of the leaking start), part the grove (solid dead trees in his ring, the south trunks within a step of his reach), part his eruption (its burst past its telegraph), part the bot (no eye for obstacles, a lock that flicked between plates); then his numbers. Stage 5 in the grove wins two of three in 6.7-7.5 minutes, stage 6 three of three in 4.3-5.9. |
| **P17b's Valley batch not re-run after the King's aim fix.** | **Re-run (no change)**: 15 of 15 done, no novice death at the King, his damage a boss attempt 0.91 at the median against B2's 0.85, the segment 52.9 s against 52.4. |
| An intro replayed after a quit mid-fight; the creator without the armour. | Fixed (B5-6). |

### 3.11 The open-world expansion's milestone C (the C gate)

The C gate reviewed milestone C (C1-C4 on `0.15.0-m15`) from the C4 merge `cdf6d0e`, running every suspicion before
calling it a finding (the real open world in the gate tier, the real game under Xvfb with the compatibility renderer, the
desktop walk on the Web check's fixture). Findings, tests, numbers and the suspicions rejected: `docs/systems/Cgate.md`;
what is left: `docs/plans/FOLLOWUPS.md`, "From the milestone C gate". Every fix has a test that failed before it.

| Finding | Fix or decision |
| --- | --- |
| **G1: three raids lost or given up closed tier 3 for good** (`max_runs` 3; the beacon's deed read the last outcome). | **Decided (Cgate-1)**: the raid comes again until it is beaten back once, then keeps three runs; the deed reads the sticky `world.last_hearth.raid_defended`. Rejected: a fourth run (it only moves the wall), the deed on any "defended" ever seen (the event keeps only its last outcome). |
| **G2: the raid never came** (no patrol points for a fixed encounter's people, raiders frozen beyond the AI LOD, the folk hidden in shelter). | **Fixed (Cgate-2)**: a fixed spawn gives the point; a running event's copies keep AI tier 1; the raid's men in no formation; an event may keep the folk its raiders hunt in the open at their safe place (`folk_hide`). Rejected: spawning the raiders inside the camp (no approach for the giant to meet), making the folk unkillable (no stake). |
| **G3: the garrison decided the raid; a stage-6 giant could not win it at tier 1.** | **Decided (Cgate-3)**: arrows can miss (range, a moving man; a deterministic hash), bows never at a giant-kin, bows 20 power every 3 s to 60 m, the great bow 160; the raid's rimkin a warleader (2,400 health, an axe at 0.6). Measured on three seeds: the giant fighting holds 9 of 9 over tiers 1-3, idle the Hearth falls at tier 1 and the garrison alone does not end it at 2-3. Rejected: removing the garrison (the tier must matter), a weaker wild rimkin (every rimkin of the Hoarfell would change). |
| G4: the smoke's black blots (the compatibility renderer); G5: E with a load grabbed a man; G6: the Web visit's stuck teleports (the route); G7: the tour stopped at a real raid. | Fixed (Cgate-4: `billboard_keep_scale`; Cgate-5: the grab leaves E to a load; the route by the gate; the tour holds the raid's cooldown). |
| **The draw calls at Last Hearth (121 on the Web)** are the skinned folk (about 50 of the 97 at `low` on the desktop), not the settlement (8-12). | **Recorded (Cgate-6)**: no cheap merge reaches it; a camera-distance rule for skinning at `low` would, and changes the people everywhere (FOLLOWUPS). |
| The look pass. | **Cgate-7**: works rise and settle as they are raised (`FlagVisibility.rise_m`), a crumbling tower falls instead of swapping, the load rides low with the hands on it, Last Hearth's courses, roof, huts, banners and drifts; within the world's data (4.98 of 5.0 MB). Rejected: the worked-block stone shape for the courses (3x the data), solid walls (a navmesh per tier). |

### 3.12 The open-world expansion's milestone D (the D gate)

The D gate reviewed milestone D (D1-D3 on `0.16.0-m16`) from the D3 merge `43d5992`, running every suspicion before
calling it a finding (the real open world headless and under Xvfb with the compatibility renderer, its stills from the
gameplay camera, the titans' arenas at stage 9, the test tiers). Findings, numbers and the suspicions rejected:
`docs/systems/Dgate.md`; what is left: `docs/plans/FOLLOWUPS.md`, "From the milestone D gate". Every fix has a test that
failed before it. The version is prepared as `0.17.0-m17` (the owner ships it).

| Finding | Fix or decision |
| --- | --- |
| **DG-1: the guaranteed path reached level 20 by the Stormcaller's fall** (the Frostbound's 3,600 XP alone took it from 15 to 19), leaving milestones E-F no levels. | **Decided (DG-1)**: levels 1-15 keep the spec's 100 + 50 x (L - 1); the colossus levels from 15 cost 2,500, 4,000, 6,000, 7,500 and 9,000 - about a titan each - so the path stands at 16 after the Frostbound, 17 at the Stormcaller's fall (D3's floor kept), 17 after D's content, and 18-20 are E-F's (17,670 XP of path to give). No reward changed. A deviation from the spec's formula past 15, recorded here. A restored save keeps its level; one of level 16 or more from 0.16 keeps its share of the way through its level on the new costs (`Progression.lifted_xp`: never less XP, never a lower level). Rejected: cutting the titans' and act two's rewards on the spec's curve (levels 15-20 cost 4,500 XP in all: the titans would have had to give less than a rimkin giant's 700, and the Hoarfell's placed fights alone, about 4,700 XP, would still have reached 20); re-deriving a save's level from its XP (it would lower 0.16 giants). |
| **DG-2: the pools and the tarn read as flat discs with hard edges** from the gameplay camera. | **Fixed (DG-2)**: the world's pools drawn to their shores - a ring-grid mesh flat on the water and draped over the bank, carrying the depth (`StormWater.shore_mesh`), shaded by `storm_water_shore.gdshader` (shallows, waterline in the bank's colour, a fading wet bank, the sky by the fresnel, the rain's rings with bright crests), drawn after and over the chunks' water; the tarn's water the same, its ice fading into snow at its lobed edge (`IceSheet.shore_lobe`; the cells keep their disc: the look only). Rejected: the depth texture (a screen read on the Web), hiding the chunks' water under the pools (a chunk rebuild and the water's other readers), a new texture. |
| **DG-3: the storm played 14 s of rain on a Stormstair loaded after his fall.** | **Fixed (DG-3)**: a storm not showing when his fall is known is clear at once (`StormWeather.advance`); one the giant stands in still clears over 14 s. |
| **DG-4: duplicate-entity errors at the capture tours' start** (two streaming foci in one frame: a chunk unloaded and reloaded within it). Not in real play (one focus a frame; travel, Continue and death reload the scene). | **Fixed in the streamer (DG-4)**: an unloaded chunk and its props leave the tree before their free (`TerrainChunk.leave_tree`), so any same-frame reload is clean. Rejected: a harness-only change (the streamer was the fragile part; the change is two lines). |
| DG-5: the frost and water meters were not HUD regions (laid out 28 px, drawn 32); DG-6: D3's pool test asserted two constants; DG-7: the launcher's route said the trials grow a giant to 96 ft. | Fixed (DG-5: 32 px and regions; DG-6: a test of the mesh; DG-7: the route rewritten with the 0.17 notes). |
| **DG-8: the slow tier at 442.6 of 480 s.** | **Decided (DG-8)**: the rendered suites' children run ahead in the background, one at a time, while the suites before them run (`ChildRuns.prefetch`, the runner's queue; `ChildRuns.execute` where OS.execute was: the same executable, arguments and output), never beside a suite that measures time (a `BudgetRule` suite, or one whose own child compares frame or load times: a static `quiet_children()`). No suite moved, skipped or weakened; no budget raised. Rejected: running every child at once (the load average would turn budget failures into warnings), moving suites to the gate tier. |
| **DG-9: stage 9 beside the titans of stages 7 and 8.** | **Decided (DG-9)**: nothing changed - measured: the lock, the aim indicator, the swing striking what it names, no stamp on a titan, a blow 0.17-0.56 % of his health, his blows still hurting a stage-9 giant (`test_dgate_stage9_titans`). |
| **DG-10: the release.** | `0.17.0-m17` prepared (version, the Web budget's -m17 rows at -m16's caps, the launcher's notes, `v3_m17_dgate_stage9.json`); schema 3; not shipped (the owner's). |

### 3.13 The owner's report: the rim council at the Stone Throne (fix lane)

The owner, playing the Web build with E1: act two's first stage, "Hear the oath-holders at the Stone Throne", would
not engage. Reproduced in the real world with cutscenes on; the causes, the tests and what is left:
`docs/systems/fix_council.md`. Version and save schema unchanged.

| Finding | Fix or decision |
| --- | --- |
| **At the stage's marker (before the throne) the only prompt was the taken throne's "Take the Stone Throne", and E said only "The Stone Throne is yours"**; the council's stone stands 30 m west, out of reach and unmarked. | **Decided (rule changed)**: once taken and act two begun, the Stone Throne is where the rim council is heard - its prompt "Hear the oath-holders at the throne", E opens `dialogue.rim_council` (the same talk as the stone, which stays a second way in), from any side within its reach without facing it, ahead of every talker by the throne. Between the claim and act two's start it offers nothing. Two Interactable hooks carry it: `offered()` and `facing_free()` (defaults unchanged). Rejected: moving the marker to the stone (a world rebuild, and the objective says "at the Stone Throne"; the throne would still have swallowed E), only disabling the taken throne (E at the marker would do nothing at all). |
| E1's oath-stone beside the throne spoke of Orrik's coming, or sent a spared Harrok's giant to his stone, from the moment act one ended. | **Fixed**: before the rumour (`lead.harrok.hearth`) and Orrik's fall it is quiet; while the council waits it points at the throne. |
| A begun act two with a pledge unanswered would leave the council with only Leave on that line. | **Fixed (robustness)**: answered on entering the world (`ActTwo.answer_missing`); a given answer never changes. |

## 4. The plans' review logs

### 4.1 The M2-M5 plan (its §7)

Before any code, the plan was reviewed three times: spec coverage (26 findings), feasibility (22)
and gameplay (21). Every finding led to a change, most of them exactly as suggested. The ones whose
fix was changed, or partly rejected, and why:

- **Weapon fit** (coverage 1): the club fits stage 2, not stage 1 (growth to stage 2 comes long
  before any forge), and an outgrown weapon keeps its last fitted size with a warning instead of
  being refused.
- **Neutral guards** (coverage 5): eligibility is "team ENEMY, or NEUTRAL without a faction", not
  "team ENEMY only", because the practice dummy is NEUTRAL and lockable.
- **Regrouping** (coverage 10): `regroup_needs_leader` defaults to true and the leader is a commander
  or a non-fleeing ally within 20 m (the suggested "highest-morale unit" always exists).
- **The P11 split** (feasibility 8): P11b runs in wave 7 and the NPC talker moved to P13.
- **Checkpoint placement** (gameplay 2): the forest waystone is at (−140, 38) and the Thornwick shrine
  at (14, −26), away from the hunters and the guard posts.
- **Grab** (gameplay 4): reach = melee reach + 0.5 m with a lunge; knockback on the poise-breaking
  hit is not suppressed.
- **Time targets** (gameplay 6): the 20-30 minute target applies to the human estimate, with a raw
  13-26 minute sanity band.
- **The King's numbers** (gameplay 9): recomputed with the spec's formula (76 / 92 / 126 before
  tuning).
- **Village area effects** (gameplay 14): area effects skip faction members; the first direct hit
  only warns.
- **The courtyard's leash** (gameplay 17): 55 m, not 70 m (70 m reaches past the causeway).
- **The ability schedule** (gameplay 18): Mend and Roar are taught at the village, and the XP of four
  stages was raised so the worst outcome still reaches level 4 at the gate.
- **The ogre's punish window** (gameplay 19): the recovery multiplier is 3.5, not 3.0 (3.0 left one
  stage-1 heavy below the ogre's poise).
- **Boulder aim** (gameplay 21): the landing marker shows during the 0.45 s windup (abilities fire
  on press).

### 4.2 The M6-M9 plan (its §8)

Before any code, the M6-M9 plan's first draft was reviewed three times: the owner's direction and the
spec (30 items), feasibility (22) and design quality (25). Facts the changes rest on were re-verified
in the code and in scratch experiments (navigation readiness with async iterations on and off, the
`NavigationServer3D` path API, bit-exact libvorbis encodes, a per-file audio budget). Every item but
one was accepted, most as suggested; one was rejected in part. The ones whose fix changed, the two
whose facts were re-measured, the one rejected in part, and why:

- **Music and ambience masters not kept** (owner and spec): changed fix - the generators are the
  masters, proven bit-exact by `--verify`, with FLAC on request (§1.3; decision 34).
- **No weapon lands light 3 at stage 4 in M7** and **no fitting weapon at stage 4** (owner and spec;
  design, a blocker): changed fix - reach separated from crafting: any reinforced weapon fits stage 6
  with its family's stage moveset, base weapons still fit stage 2 so the Valley's forge lesson stays
  (decision 54).
- **The Matriarch grab breaks the 50 % rule and the deferral**: the first option, adapted - she stays
  9 m and cannot be grabbed; fire comes from braziers and from whelps or trolls thrown into her pit.
- **Deterministic streaming does not make navigation deterministic** (a blocker): accepted and
  re-measured (12-24 ticks of readiness jitter with the defaults, 1 tick with async iterations off on
  both maps and regions; decision 43).
- **`map_get_path` cannot take a polygon limit**: accepted and re-verified (it stopped 467 m short on
  an 8,100-polygon map; `query_path` did not): every call site through `NavQuery` (decision 43).
- **The world data budget and the host's 16 MB file cap**: changed fix - the one pck ships in parts
  the launcher joins, instead of a second resource pack (decision 38).
- **"No checkpoint is written when the slice completes"** (feasibility): rejected in part - the code
  already took one (P17a's completion checkpoint), so finished v1 saves hold `slice.completed`.
- **P38 reaches P37's APIs in the same wave**: changed fix - P37 moved two waves earlier.
- **The `oaths` stage gives no lead**: changed fix - the main stage's three markers lead to the three
  powers, rather than starting all three oath quests at once.
- **Thin stage-gated returns; the Grove missable**: changed fix - the Grove's second key, nine sealed
  places, cairns that give an attribute point (an existing currency) rather than a new progression.
- **Accidental betrayal of a yield**: a stronger fix - the yield protocol (immunity, earlier hits
  discarded, a held confirm in a prompt).
- **Trolls' fire counter unlearnable**: changed fix - braziers or bonfires at every troll site and a
  lesson at the woodcutters' camp; burning logs were left out (carrying props would need a second grab
  path).

### 4.3 The M10 plan (its §8)

Three reviews of the plan's first draft, each answered in the plan before any package started: a
feasibility review (14 findings), a review from the owner's and the player's side (10) and a review
of the process and the tests (15). All 39 findings were checked against the code, the logs or the
reviewer's probe and folded in, 34 as proposed and 5 with a change; seven of the reviewers' specific
proposals were rejected, each with its reason (a locomotion clock from ground speed in every grounded
state, a required stomp clip, committing the full-resolution bake outputs, a first-person mask test on
background pixels, among them). The plan's §8 lists every finding and where it went, and §7 the probes
that verified the facts the plan rests on. The reviews are the reason for, among others, the capped
cuts and the three render layers (decision 72; the owner's review, finding 7), the packing rule of the
design array (75; feasibility 4), the positive controls of the determinism gate (69; feasibility 3),
the rule that options must read in play and its rendered check (82; the owner's review, 4), the
owner's three checkpoints (83; the owner's review, 1), the legs' sources that keep a stride from
gliding or stepping in the air (66; the owner's review, 3) and `--require` with `--strict-times` (84;
process 4 and 5).

### 4.4 The M11 plan (its §7)

The M11 plan carries a verification log instead of a review section: what was read in full, what was read
in the code at `5ff50f0` (each fact marked VERIFIED), what was derived, and the ten probes of its §1.2,
run before W29 and recorded under the log. Two changed the plan: probe 10 found a clothed person ships at
about 282 KB, not 165 KiB, so Part C's variants per role or their triangles come down (P59's first
variant decides); probe 6 set the shells at 12 layers on the desktop and 6 on the Web. The others confirmed
the plan's designs (parts on demand, the build by shader, the face keys with morph tangents, the springs,
the lookup in `light()`, the people's clip driver, crowd variation, the launcher's stream).

## 5. The M0/M1 decisions

The combat sandbox's rules. They still hold unless a row says what replaced them.

### Engine and project

| Decision | Why |
| --- | --- |
| **Godot 4.6.3-stable (official build `7d41c59c4`)**, GDScript, Compatibility renderer | Latest patch of the previous stable line (4.7.2 was newest on 2026-11-04). The spec asks for a pinned stable version, not the newest. |
| Jolt Physics selected explicitly in `project.godot` | Godot's recommended 3D engine in 4.6; Area3D shape queries were probed and work. |
| Fixed 60 Hz simulation in the `Sim` autoload | All combat runs in whole ticks; rendering (camera, animation, UI) runs in `_process`. Since M2 `Sim` also has hook phases, named RNG streams and a status pass (`ARCHITECTURE.md`). |
| Physics interpolation **off** | Bodies move at 60 Hz. On displays above 60 Hz, bodies update at 60 Hz while the camera's mouse look stays per-frame. |
| Input bindings live in `data/input/default_bindings.json`, not `project.godot` | Keeps every binding remappable and data-driven; user overrides are saved in `user://settings.json`. |
| Scenes are generated by `tools/build_scenes.tscn` (since M2 a runner over one builder per area in `tools/builders/`) | Valid, editor-friendly `.tscn` files from code; `SceneKit.save` strips random ids, so a rebuild changes only what changed. **Once you edit scenes in the editor, the editor copy is the source of truth; re-running the tool overwrites it.** |
| Resets reload the scene | Since M4 by mode: the sandbox reloads fresh (F5, Restart sandbox, Enter after death); the Valley reloads the last checkpoint after a death. |

### Combat rules

| Topic | Decision |
| --- | --- |
| Timing | Seconds convert to ticks once (`round(s * 60)`). An action accepted at tick T is at elapsed 0; light attacks are active from elapsed 12 to 20 and finish at 39 (0.65 s). Dodge invulnerability covers elapsed 6 to 17 (0.10 s up to, not including, 0.30 s). |
| Parry window | A hit is a parry when `block_elapsed_ticks < 12` (the first 0.20 s), counting from the tick block was accepted. |
| Tapped block | A block press lasts at least the parry window (0.20 s), so a tap gives a full parry window. Holding never reopens it; a new press (and a new 5 stamina) is needed. |
| Held block | Block is a held stance. If the block input is still held when the giant is free to block again, blocking resumes: the 5 stamina entry cost but **no** parry window. Without a lock the guard faces the aim; pressing block snaps the facing to the aim or the locked target. |
| Unblockable / Unparryable | Independent flags. An Unblockable melee attack can still be parried inside the parry window; outside it, it ignores the block. An Unparryable attack can still be blocked. (The Ogre King's slam and charge carry both.) |
| Failed parry | A parryable hit inside the window that cannot be parried (for example, under 5 stamina) is an ordinary block **and consumes the window**. Successful parries do not consume it; each costs its own 5 stamina. |
| Guard break | 50 % of the pre-block mitigated damage; remaining stamina consumed; a 1.0 s stagger. |
| Blocked hits and poise | A successful block applies no poise damage to the blocker; stamina is the guard meter. |
| Parry poise | 40 poise damage to the attacker, not size-scaled (Titan Surge's +25 % applies to it since P11a). |
| Stagger immunity | 1.5 s after any stagger, against stun-locks; poise damage is ignored while staggered. |
| Interrupt policy | `interrupt_policy` per action (`hard_stagger` by default). `super_armor` is used since M4 by the ogres' and the King's strikes and covers the windup and active phases only (P11a). Interrupted actions are never refunded. |
| Cancel windows | Lights may cancel their recovery into the next light, a dodge or a block. Heavies may only dodge-cancel, from 0.25 s into recovery. Dodge may cancel into attacks, block or dodge from 0.15 s into its recovery. |
| Input buffer | One slot, newest wins, live for 9 ticks (0.15 s), then revalidated. Requests that fail on resources, cooldown, locks or empty slots are rejected at once with a reason and spend nothing. |
| Combo chain | The next light is used if requested during the current light's recovery or within 0.35 s after it. After light 3 the chain restarts. A heavy, an ability or an interruption breaks it. |
| Sprint | 8 stamina/s; locked at zero until released or back to 25. Shift + light issues one heavy. |
| Stamina regeneration | 15/s after 1.0 s without spending. |
| Fury | +4 the first time a basic attack instance damages a fury-granting target, +6 per parry, +8 per kill. Props never grant fury; abilities are not basic attacks. Titan Surge (100 fury, since M2) spends it. |
| Crits | 5 % for the player, rolled from the seeded `Sim.rng` in stable hit order (pinned by the 37 / 66 / 44 tests). Enemies have 0 %. Every newer random consumer has its own generator: a `Sim.rng_for` stream (loot, wander, the bots) or a private one seeded from its id (enemy brains, debris). |
| Same-tick deaths | Hits resolve in a stable order; hits from an attacker that died earlier in the same pass are dropped, except projectiles (decision 8). |
| Dead targets | Resolve as `IGNORED`: no damage, events, fury or resources. |
| Practice dummy | Armor 25, so on-screen numbers reproduce the worked example (light 37, heavy 66, Footfall 44). Unkillable; refills 3 s after the last hit; lockable. |
| Soldier | Health 220, armor 15, poise 40. Slash P=30 (0.55 s windup), overhead chop P=45 (0.85 s, telegraphed since M2). A frontal 120° guard with its own 40-point stamina while aware and not attacking; heavies break it; flank hits land fully. Since M4 also the brace counter, awe, and 1.2-1.8 s between strikes (P17b). |
| Heavy attack shape | An overhead slam from the right shoulder angled inward, so it lands on the centre line about 2 m ahead. |

### Hit detection

| Topic | Decision |
| --- | --- |
| Weapon shape | A capsule along the arm and weapon, swept from the previous to the current pose; the procedural rig reads the same `AttackGeometry`, so the visible swing is the tested swing. Since M3 it scales with the growth stage and the weapon's fit. **Changed in M10 for the player's giant (decision 67, tip matching):** the tested capsule and everything that decides a hit are as this row says, but the realistic arm cannot reach the stylized grip, so the visible swing is no longer the tested swing to within a degree. The hand takes a grip the real arm can reach and the visible weapon aims at the tested segment's tip: its outer half stays inside the tested capsule and it lies at most 15° off the tested direction (measured: median 7.1°, worst 12.9°), for every weapon that fits its stage. Every other actor's rig still reads `AttackGeometry` directly. |
| Sweeps | Sub-stepped at no more than 3/4 of the radius per step (up to 16 sub-steps per tick). |
| Occlusion | The line from the attack origin to the weapon point, and from the weapon point to the hurtbox, must be clear of world and breakable geometry (the target's own colliders excluded). |
| Query buffer | Starts at 64 results and doubles until nothing is cut off (hard cap 4096, with a warning). |
| Hurtboxes | Area3D volumes on their own layer; dedup per entity id. Large enemies have several lock anchors on one health pool (P11a). |

### Camera and targeting

| Topic | Decision |
| --- | --- |
| Third-person framing | Stage 1 shoulder offset 1.1 m, pitch −18°; growth scales the arm (about 6.5 / 9 / 12 m) and the lock orbit (P05). |
| Follow arm | One rigid arm swept with a 0.35 m sphere; retracts at once, restores at 6 m/s. The head is hidden when the arm is pressed close (P05). |
| Lock-on framing | Aims at the target's lock anchor for the viewer's height (a knee of the Ogre King at stages 1-2), pitch clamped −35°..+8°; small, close targets get a side orbit. |
| Aim and cone | Lock cone and target switching use horizontal directions; visibility is a ray from the eyes. Lock range 35 / 40 / 45 m by stage. Only hostile or faction-less targets are lockable (decision 17). |
| Wheel and stick flick | While locked the wheel switches targets; otherwise it zooms. A right-stick flick switches in third person; in first person only a flick that snaps back within 0.25 s does. |
| Controller combos | Ability slots and the ultimate are LT + button combos; while LT is held those buttons do nothing else. Remappable. |
| First person | Eye at 92 % of height; head, chest and belt on render layer 2, culled by the first-person camera. First-person lock never rotates the camera unless the optional aim assist is on. **Changed in M10 (decision 72, render layers with closed cuts):** the eye and the camera's geometry are as this row says, but the realistic body is three meshes with capped cuts - the head with the eyes, hair and beard on render layer 3, the torso with the garments' core parts on layer 2, the limbs on layer 1. First person culls layers 2 and 3; third person with the arm pressed close culls layer 3 only; the tree's canopy and the pine's needles moved to layer 3. Since the M10 gate the limbs also fade out round the shoulders while the camera is inside the head (§3.3, LC-3). |
| Motion blur | None; the setting shows "Off". |

### AI, world and data

| Topic | Decision |
| --- | --- |
| Perception | 5 Hz with per-actor offsets; sight cone and range per record (archers 32 m); hearing of the player's attacks; being hit reveals the attacker; a hidden target is tracked only at its last known position. Distant actors perceive at 1 Hz (AI tier 1) or sleep (tier 2). |
| Path failure | No progress for 2 s triggers `on_path_failed`. Enemies never teleport. Without navmesh data, actors steer directly. |
| Navigation | The sandbox bakes its navmesh at load and re-bakes when the fence breaks. The Valley is baked offline and never re-bakes (decision 1). |
| Morale | Replaced in M2-M4 by decisions 26 and 17: ally deaths, commanders, awe, Thunder Roar, flee / regroup / rout. |
| Breakables | Replaced by decision 23: every persistent prop saves its damage stage and health. The blocking shape is disabled and detached at once, so a navmesh bake in the same frame never sees it. |
| World deltas | Saved with every checkpoint since M3 (decision 13), with flags, inventory and kills (`WorldState` v2). |
| Data validation | Unknown keys are errors; timings that are not whole ticks warn and are rounded; references are checked by type; the ids the code needs are required (`REQUIRED_RECORDS`, merged from the schema modules since M2); cross-record checks run in a post-pass. Any error replaces the game with the full list. |
| Settings file | Saved through `SaveIO` (temp file → verify → backup → replace). A corrupt file falls back to the backup with a message; a newer schema is kept as `settings.schemaN.rejected.json`. The Valley save uses the same path (decision 14). |

### Browser build

| Topic | Decision |
| --- | --- |
| Hosting | The play link is a claude.ai Artifact page: private by default, shared from the page's Share menu, with no extra branch, service or account. |
| Threads | The Web export is single-threaded, so it needs no cross-origin isolation headers, which the host cannot send. |
| File packing | The host serves `.js`, `.wasm`, text and images, but not `.pck` or archives, and caps text files at 16 MB. `index.wasm` (36 MB) and `index.pck` therefore ship gzipped and base64-encoded as `.txt` files; the launcher downloads them with progress, unpacks them with `DecompressionStream` and hands Godot ordinary responses. `tools/build_web.sh` writes the byte counts into the launcher. |
| Mouse | Browsers grant pointer lock only inside a click and keep the first Esc for themselves. On the web the game does not capture the mouse at start; a click on the game, or the title's button that starts a mode, captures it, and losing the lock opens the pause menu. |
| Release build | The play link is a release export: no debug panel or debug keys, Quit hidden. It always uses the `low` graphics preset and starts AI tier 1 at 30 m (`level.valley`'s `web_overrides`). |
| Saves | Settings and the one Valley save live in the browser's storage (IndexedDB), so Continue works after a reload. |
| Updates | When the page is republished, open viewers reload at a quiet moment; the launcher starts the game again, and Continue picks up the saved game. |
