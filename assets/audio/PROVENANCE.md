# Audio provenance

Almost every sound in Giantborn is **original and synthesized** by the generators committed in
`tools/audio/` (Python 3 and numpy, seeded, float64, single-threaded): each such file is the output
of a function of a seed and parameters, and `assets/audio/manifest.json` records, for every shipped
file, the generator module and function, the seed, a hash of the parameters, the frames, rate and
channels, the loop data, the hash of its master and of the shipped file, and the tool versions it
was built with.

The exceptions are the **recorded takes** in `assets/audio/recorded/` (SOUND2, listed under
[Recordings](#recordings) below): short cuts of field recordings that their authors dedicated to
the public domain (CC0 or a public-domain release), each checked on the file's own source page.
No other third-party audio is used.

**Licence:** the project's licence; the owner chooses it.

## Families

| Family | Generator | Seeds | Files | Built with (reference toolchain) |
| --- | --- | --- | --- | --- |
| Combat (P21, family A impacts and B swings and movement: hits on flesh, armour, wood and stone, the critical accent, blocks, parries, guard breaks, clanks, falling bodies, the giant's swings, dodges, guard and jump) | `tools/audio/gen_combat.py` | 210001-210199 | `sfx/combat/*.wav` (41; metal at 32 kHz) | Python 3.13.18, numpy 2.5.3 |
| Abilities (P21, family D: the stomp and its far version, sweeps, Stone Skin, grabs, Boulder Hurl, Runic Bolt, Mend, Thunder Roar, Titan Surge, throws, bows, barriers, launches and landings, the slow) | `tools/audio/gen_abilities.py` | 211001-211199 | `sfx/abilities/*.wav` (40) | Python 3.13.18, numpy 2.5.3 |
| Steps (P21, family C: the giant at stages 1-3 on soft, hard and wet ground and its cruise steps, people, heavy bodies and their far step, paws) | `tools/audio/gen_steps.py` | 212001-212099 | `sfx/steps/*.wav` (33) | Python 3.13.18, numpy 2.5.3 |
| Voices (P21, family E: formant-synthesized calls, never words - people, the elder, wolves, ogres, the Ogre King and his far roar, the giant, crowds) | `tools/audio/gen_voices.py` | 213001-213199 | `sfx/voices/*.wav` (43) | Python 3.13.18, numpy 2.5.3 |
| Threat (P21, family F: windups by shape, the off-camera sting, the aim lock) | `tools/audio/gen_threat.py` | 214001-214099 | `sfx/threat/*.wav` (9) | Python 3.13.18, numpy 2.5.3 |
| World (P21, family G: cracks, breaks and the far crash, gates opening, shrines, the waystone, growth, the forge, the arena's iron gate, the alarm bell, interactions) | `tools/audio/gen_world.py` | 215001-215199 | `sfx/world/*.wav` (21) | Python 3.13.18, numpy 2.5.3 |
| Interface (P21, family H: blips in the score's key, the refusal buzz, the map's paper, item and equipment touches) | `tools/audio/gen_ui.py` | 216001-216099 | `sfx/ui/*.wav` (22) | Python 3.13.18, numpy 2.5.3 |
| Music (P23, the score: the zone frame's drones - a warm pad, a dark pad with wind, a stone choir with a bell - and nine melody variants on lute, breathy flute and horn written by the seeded phrase writer from one motif per set; the shared danger pulse, combat drums and brass; the title theme's horn choir; the Ogre King's drums, ostinato and phase-2 frenzy in their own frame) | `tools/audio/gen_music.py` | 230001-230032 | `music/{drone,melody,pulse,combat,title,boss}_*.ogg` (19 loops, 1.99 MB; zone frame 30.0 s, the King's 27.69 s) | Python 3.13.18, numpy 2.5.3, ffmpeg 6.1.1-3ubuntu5, libvorbis 1.3.7-1build3 |
| Stingers (P23: growth, level up, victory, quest and quest complete, death, the prologue's end, the three combat intros and the Ogre King's one-bar intro) | `tools/audio/gen_stingers.py` | 231001-231021 | `music/stinger_*.ogg` (11 one-shots, 0.27 MB) | Python 3.13.18, numpy 2.5.3, ffmpeg 6.1.1-3ubuntu5, libvorbis 1.3.7-1build3 |
| Ambience (P23: four 20 s beds - meadow, forest, village, stone - of wind, insects, leaves, murmur, hens, whistles, drips and rumble; the river and the forge fire emitters; 18 spots from larks and crickets to pebble falls and the flush of birds) | `tools/audio/gen_ambience.py` | 232001-232118 | `ambience/bed_*.ogg` (4, stereo), `ambience/{river_loop,forge_fire}.ogg`, `ambience/spot_*.ogg` (18; 0.58 MB in all) | Python 3.13.18, numpy 2.5.3, ffmpeg 6.1.1-3ubuntu5, libvorbis 1.3.7-1build3 |
| World music (P28: the five regions' drones in the zone frame - open fifths on strings and a soft organ, a dark low choir, a glassy pad, a soft brass pad, a wide choir - and fifteen melody variants on a bowed fiddle, a double reed, struck bells, trumpet calls and an enormous low horn, written by the phrase writer from one motif per region; Aldmere's field-drum snare; the Iron Regiment's, the Troll Matriarch's and Harrok's drums, themes and phase layers in their own frames; fourteen stingers: a discovery, the world's reveal, a yield, an ancestry, the crowning, a rout, the five regions' combat intros and the three bosses' intros) | `tools/audio/gen_world_music.py` | 280001-280123 | `music/world/*.ogg` (30 loops, 2.80 MB; 14 stingers, 0.32 MB) | Python 3.13.18, numpy 2.5.3, ffmpeg 6.1.1-3ubuntu5, libvorbis 1.3.7-1build3 |
| World ambience (P28: five 20 s region beds - farmland, deep pine wood, lake, long grass with far drums, high wind - and six 15 s place beds - a market town, a camp, the giants' hearth, the troll den, the Titan's Bones, the Moot's humming stones; the formations' march, Hollowmere's pond, the lake shore, the falls and the town well as 10 s loops; 20 spots from cattle and a far bell to a whelp's mewl and a bone rattle) | `tools/audio/gen_world_ambience.py` | 281001-281120 | `ambience/world/*.ogg` (16 loops, 20 spots; 1.09 MB) | Python 3.13.18, numpy 2.5.3, ffmpeg 6.1.1-3ubuntu5, libvorbis 1.3.7-1build3 |
| World effects (P28, families C to H for M7-M9: the giant's steps at stages 4-6 and its wading, heavy bodies wading, hooves, wet paws; the troll's, the Matriarch's, the rival giants', the dire wolf's and the horse's calls, the big voices' far versions, a crowd routing and a crew abandoning its engine; the formation's wall and the incoming whistle; the size gates' water, stone and timber, splashes, a trample, the town bell, the war horn, exits and inscriptions; the formation's brace, broken horn and fallen banner; the ballista's and the catapult's release, the cavalry's swell, burning and a troll's regrowth; the earthquake's crack, the charge, the stone ward, the regrowth, lightning, the ballista bolt's whirr; fast travel) | `tools/audio/gen_world_sfx.py` | 282001-282601 | `sfx/world/{steps,voices,threat,objects,abilities,ui}/*.wav` (98, 69.0 s; 0.62 MB imported) | Python 3.13.18, numpy 2.5.3 |
| Settlements, farms and birds (SOUND1: a smith at the anvil - hot-iron blows and rebound taps on an inharmonic anvil in a timber smithy's reflections - the bellows, the quench and the grindstone; hens, a cow, sheep, a pig and a farm dog; a skylark, a blackbird and a chaffinch; a horse and cart on a dirt track; a hawker's cry; two to four takes of each; SOUND2: the hens, the sheep, the farm dog and the blackbird are recordings now, see below) | `tools/audio/gen_settle.py` | 284001-284199 | `ambience/settle/*.ogg` (21 mono one-shots, 0.27 MB) | Python 3.13.18, numpy 2.5.3, ffmpeg 6.1.1-3ubuntu5, libvorbis 1.3.7-1build3 |
| W1 (a giant's size in the world: the ground's rumble under a big giant's step, a wading giant's water - a shallow splash, a slosh, a deep surge - a tree he walks over - its creak, the snap, the crash, the leaves - and a person picked up and thrown - the hand's whoosh, a startled cry, a man's or a woman's, never words, the throw's whoosh, the body landing) | `tools/audio/gen_w1.py` | 291001-291099 | `sfx/world/w1/*.wav` (23, 22.05 kHz, 23.6 s; about 0.05 MB imported) | Python 3.13.18, numpy 2.5.3 |

The P21 families share the synthesis library `tools/audio/synth/` (`fx.py`: vectorised filters, an
STFT time-varying filter, modal synthesis, grains, echoes, far versions and the finishing every
effect gets; `instruments.py`: impacts by material, swings, footfalls, debris, creaks, bells, FM,
plucks, blips; `voices.py`: a Rosenberg glottal source through moving formants, animal and crowd
calls). Each effect's WAV is its own master; no file is edited after it is rendered. The sound
packages add their rows here (P23 the score and ambience, P28 the world's families).

P23 adds `synth/music.py` (MIDI and mode helpers, the zone and boss frames, a seeded modal phrase
writer that writes a set's three variants from one motif, pads, plucks, a breathy flute, brass and
horn, a wavetable choir, bells and drums, loop folding and a circular reverb so every loop is
seamless) and `synth/ambience.py` (looped noise in the frequency domain, wind with gusts, insects,
leaves, murmur, hens, whistles, drips, water and fire, and the spot one-shots). Music, stingers and
ambience are balanced by K-weighted loudness (`core.loudness_lufs`, ITU-R BS.1770 with its gates)
rather than by RMS. The placeholder family P19 shipped for the engine's tests (seeds
190101-190131) was deleted with P23's score, as the plan asks.

P28's three world families use the same library and add their own instruments inside their
modules (a bowed fiddle, a shawm-like double reed, a trumpet, an enormous low horn, struck bells,
a field snare, rolls and a bass drum; lapping water, far drums, canvas, hammers, giants' murmur,
a cave's breath, a choir's hum and carts for the beds). Their effects live in subfolders of
`sfx/world/` beside P21's world family (whose files stay at its top level). The world's banks also
reuse existing files at another pitch where a new sample would add nothing (the stage evolutions'
abilities, the engines' projectiles, three spots): those cues name the existing files and add no
bytes.

SOUND1 adds `synth/settle.py`, models of the settlements', the farms' and the birds' sounds by
their physics or anatomy (an anvil's free-bar and block modes excited by a contact whose length is
the hammer's on the bare face or on hot iron; bellows, film boiling and a grindstone; talk as
overlapping phrases of syllables with consonant bursts and hisses and a falling pitch; animal calls
on the voices' glottal source with their own tracts, pitch contours and quavers; birdsong as
near-pure whistles integrated from frequency contours; a smithy's room and the outdoors' ground and
building reflections with the air's absorption). P23's village bed and its lark, dog, hammer and
cart spots, and P28's town and camp beds and their hawker and cattle spots are rendered with these
models now (same seeds, new content). No recordings were used in SOUND1: the owner allowed CC0
recordings for that pass, but none could be fetched (the sites were out of the build machine's
reach). SOUND2 added them (below).

## Recordings

SOUND2 replaced the synthesized hens, sheep, farm dog and blackbird with recordings and laid a
recorded crowd under the market towns' bed, where a real recording sounds more natural than the
models. Each recording was downloaded on **2026-12-09** from the page named below, where its
licence was read; only files dedicated to the public domain (CC0, or the author's own
public-domain release) were taken. `tools/audio/recorded.json` holds the same facts per source
(title, page, file URL, author, licence, date, the sha256 and size of the download) and per take
(the cut, the edits, and the hashes of the master and of the shipped file).

| Takes (`assets/audio/recorded/`) | Source page | Author | Licence | Edits |
| --- | --- | --- | --- | --- |
| `hens_1.ogg` (0.0-3.0 s), `hens_2.ogg` (5.5-8.0 s), `hens_3.ogg` (8.3-10.4 s) | [Chickens demanding food](https://commons.wikimedia.org/wiki/File:Chickens_demanding_food.ogg) (file: https://upload.wikimedia.org/wikipedia/commons/d/d6/Chickens_demanding_food.ogg) | alys (PDSounds record 538) | Public domain (PDSounds release, stated on the page) | mono, 22.05 kHz; high-pass 160 Hz, low-pass 7.5 kHz; a soft expander 26 dB under the take's peak; fades; matched to the loudest second of the cue's former takes, peak at most -3 dBFS |
| `hens_4.ogg` (4.2-6.9 s, the cackle) | [Hen announcing she's lain an egg](https://commons.wikimedia.org/wiki/File:Hen_announcing_shes_lain_an_egg.ogg) (file: https://upload.wikimedia.org/wikipedia/commons/4/44/Hen_announcing_shes_lain_an_egg.ogg) | alys (PDSounds record 542) | Public domain (PDSounds release, stated on the page) | as the other hens (the source clips a few peaks; they are lowered with the rest) |
| `sheep_1.ogg` (4.85-6.25 s), `sheep_2.ogg` (9.95-11.6 s), `sheep_3.ogg` (23.95-25.8 s) | [Corner of a sheep field in summer](https://commons.wikimedia.org/wiki/File:Corner_of_a_sheep_field_in_summer.ogg) (file: https://upload.wikimedia.org/wikipedia/commons/5/51/Corner_of_a_sheep_field_in_summer.ogg) | earthcalling (PDSounds record 341) | Public domain (PDSounds release, stated on the page) | mono (the stereo mix), 22.05 kHz; high-pass 140 Hz, low-pass 6 kHz (the background birds' whistles); expander 18 dB; fades; loudness matched as above |
| `sheep_4.ogg` (0.0-0.5 s) | [Sheep bleat](https://commons.wikimedia.org/wiki/File:Sheep_bleat.ogg) (file: https://upload.wikimedia.org/wikipedia/commons/2/28/Sheep_bleat.ogg) | Eviatar Bach | CC0 1.0 | as the other sheep, without the expander |
| `dog_1.ogg` (2.6-3.8 s), `dog_2.ogg` (4.3-5.4 s), `dog_3.ogg` (6.1-7.4 s) | [Dog barking mono](https://opengameart.org/content/dog-barking-mono) (file: https://opengameart.org/sites/default/files/dog_barking.wav) | HaelDB | CC0 (the page offers CC0 or OGA-BY 3.0; taken under CC0) | the left channel, 22.05 kHz; high-pass 220 Hz, low-pass 7 kHz, a notch at 5.2 kHz (an insect's tone); expander 14 dB; fades; loudness matched as above |
| `blackbird_1.ogg` (1.15-3.55 s), `blackbird_2.ogg` (6.55-9.3 s), `blackbird_3.ogg` (13.55-16.1 s), `blackbird_4.ogg` (21.45-23.85 s) | [Turdus merula 2](https://commons.wikimedia.org/wiki/File:Turdus_merula_2.ogg) (file: https://upload.wikimedia.org/wikipedia/commons/7/7c/Turdus_merula_2.ogg) | Oona Räisänen (Mysid) | Public domain (the author's release, stated on the page) | mono, 22.05 kHz; high-pass 1.2 kHz, low-pass 9 kHz; expander 24 dB; fades; loudness matched as above |
| `crowd_market.ogg` (7.5-23.0 s, a 14.0 s loop) | [211146 unfa another-crowd](https://commons.wikimedia.org/wiki/File:211146_unfa_another-crowd.flac) (file: https://upload.wikimedia.org/wikipedia/commons/5/5f/211146_unfa_another-crowd.flac) | unfa | CC0 1.0 | mono (the stereo mix), 22.05 kHz; high-pass 110 Hz, low-pass 5 kHz; the last 1.5 s cross-faded into the start (a seamless loop); -18 LUFS, peak at most -3 dBFS |

Every take is cut and edited by `tools/audio/recorded.py` from the download whose sha256 the
registry records (ffmpeg decodes it to float at 22.05 kHz; the filters, the expander and the
normalisation are `synth/core`'s; libvorbis at -q 0 encodes it bit-exact), so it can be re-cut
exactly from the same download:

```
python3 tools/audio/recorded.py --import=<take or all> --source=<source id>=<downloaded file> ...
python3 tools/audio/recorded.py --check          # the registry and the shipped takes agree
```

A recording is an input, not a generated output: the manifest lists each take (family
`recorded`, with its source, licence, author and the download's hash) and `build_audio.py
--verify` checks it by its hashes - the registry, the manifest and the shipped file must agree -
instead of regenerating it. The recordings themselves are not committed; their pages are above.

## What is committed

- **Sound effects and interface cues**: the 16-bit mono WAV masters (22.05 kHz; 32 kHz for bright
  metal), which Godot imports as QOA. They are both the masters and the import source.
- **Music, ambience and stingers**: only the Ogg Vorbis files (libvorbis, bit-exact). Their
  lossless masters are not committed: the generators are the masters (plan M6-M9, decision 4; a
  recorded deviation from the spec's "keep audio masters", because about 60 MB of FLAC would be
  rewritten on every tuning pass). The manifest keeps every master's hash, so a regeneration is
  checked against the masters that were shipped.

## Regenerating

```
python3 tools/audio/build_audio.py                  # render, check, write, encode, rewrite the manifest
python3 tools/audio/build_audio.py --only=music     # one family (music, stingers, ambience, combat, ...)
python3 tools/audio/build_audio.py --verify         # regenerate everything into a temporary folder and
                                                    # compare every master and file hash with the manifest
                                                    # (the recorded takes: by their hashes)
python3 tools/audio/build_audio.py --budget         # the size arithmetic and registered seconds per level
python3 tools/audio/test_synth.py                   # the pipeline's own tests
tools/check.sh --audio                              # both, then the Godot asset suites
```

`--verify` is exact on the reference toolchain recorded in the manifest (its Python, numpy, ffmpeg
and libvorbis); under other versions it reports the toolchain difference separately from content
differences, since another numpy or encoder may change bytes by itself. After regenerating, import
the project once (`tools/gd.sh --headless --path . --import`) so Godot refreshes its `.import`
files.

## FLAC masters

```
python3 tools/audio/build_audio.py --masters-out=<folder>
```

writes the lossless music and ambience masters as FLAC (`<folder>/<family>/<cue>.flac`) beside the
normal build, for anyone who wants them (the owner may ask for them to be committed instead).

Building or playing the game never needs Python or ffmpeg; only regenerating audio does.
