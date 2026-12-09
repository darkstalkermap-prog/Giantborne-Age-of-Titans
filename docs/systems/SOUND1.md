# SOUND1 — The settlements, the farms and the wild sound like what they are

Branch `pkg/sound1`. The owner: "Check the sound and sounds in the settlements and farms, make it
sound realistic (blacksmith noises, marketplace noises, nature and creatures that sound natural)."
The audio stays generated (`tools/audio/`, seeded, bit-exact); the owner later allowed CC0
recordings, but none of the sites that host them could be reached from the build machine, so this
pass is synthesis only (where recordings would help most is at the end).

## The audit (what was there)

Nobody can listen in the container; every finding is a measurement (spectrograms, waveforms,
loudness, centroid) of the shipped Oggs and a reading of the code that plays them.

**How they were placed.** Beds loop non-positionally per zone; emitters are positioned loops (the
nearest two within reach); every *spot* played at a **random bearing** 10-40 m around the listener
every 8-24 s. So the smith's hammer (`amb.hammer`, a spot of Thornwick's and of all of Aldmere's
grass) rang from anywhere - behind the giant in a field, never at a forge - and Brannock's and the
camps' smiths were a hammer looped inside the place bed. Each spot was one file at a fixed pitch
(`pitch_jitter` 0): every lark, every bark was the same take. Play 1 had already taken the farm
animals out (hens clucking through Thornwick's whole bed, cattle lowing over every field, a dog in
towns with no dog) because they played where no animal was.

**Why they sounded synthetic.**

| Sound | What the spectrogram showed |
| --- | --- |
| `spot_hammer`, the camp/town hammers | seven flat, evenly spaced partials (0.9-3.5 kHz) with the same frequencies on every stroke, nothing above 4.5 kHz, no click - a xylophone, not an anvil; in `bed_town` and `bed_camp` struck every 0.55-0.85 s like a metronome through the whole loop |
| `bed_town`, `bed_village` murmur | isolated 0.25-0.7 s sustained vowels ("aah", "ooh") with buzzy harmonic stripes, about four a second - moaning, not talk: no syllables, no consonants |
| `spot_lark` | FM chirps whose sidebands stacked parallel lines from 1.7 to 10 kHz - a metallic buzz; real birdsong is a near-pure whistle |
| `spot_dog` | three 0.25 s sustained "aah"s with flat envelopes - no burst, no pitch leap, no decay |
| `spot_cart` | brown-noise rumble with three squeaks - no wheels, no ground, no horse |
| `spot_cattle` | a short (1.25 s) "moo" without the closed-mouth onset |
| all spots | a hard 1.8-4.5 kHz low-pass (`far`) on everything, a few random reflections; no room |

## What changed

**Generation** (`tools/audio/synth/settle.py`, new; `gen_settle.py`, new family `settle`, seeds
284001-284199, `assets/audio/ambience/settle/`, 33 mono Ogg one-shots):

- **Smithy.** An anvil model: the horn's free-free bar modes (1, 2.76, 5.40, 8.93 ...) and the
  block's stiffer modes, 0.8-11 kHz, each excited through the contact (0.3 ms on the bare face: all
  modes, ringing up to a second; 3 ms on hot iron: the top rolled off, the ring damped tenfold, a
  thud of the block on its stump and a squash of scale), the strike's place changing each mode's
  level, the hammer head's own short ring, a sharp click. A smith's bout: blows on the hot iron each
  followed by one or two light rebound taps ("ting-ting"), at an uneven human pace, ringing brighter
  as the iron cools, sometimes counted in, sometimes ended with the hammer laid on the face; in an
  open timber smithy (dense reflections within 30 ms and a 0.5 s dark tail) heard from outside.
  Also the bellows (air rush, valve knock, the coals roaring back and crackling), the quench (film
  boiling: a dense hiss with bubble pops thinning to a simmer) and the treadle grindstone.
  `smithy_work_1-4`, `smithy_bellows_1-2`, `smithy_quench_1-2`, `smithy_grind_1`.
- **Market and village talk.** Phrases of 3-12 syllables at 4-5 a second, each a plosive burst, a
  fricative hiss or a nasal and a vowel, the pitch declining over the phrase with stressed lifts;
  men, women and elders; a few talkers near and many far (duller, with the buildings'
  reflections); laughs now and then. Used by `bed_village` (2 near, 10 far), `bed_town` (4 near, 10
  far, with a market's clatter - crates and boards set down, small metal) and `bed_camp`.
  `hawker_2-3` and the regenerated `spot_hawker`: a chanted, pressed cry on a falling third or
  fourth.
- **Cart.** Iron tyres crunching grit with bumps, the bed's boards knocking, an axle squeal, the
  harness, and the horse's four-beat walk, swelling as it passes (`cart_dirt_1-2`, `spot_cart`).
- **Farm.** A cow (closed-mouth "m" opening to "oo-aa", the pitch climbing and sagging, a big tract,
  rough at its loudest; `cow_1-2`, and `spot_cattle`), sheep (a nasal bleat quavering at 8-12 Hz,
  sometimes a lamb, sometimes two-part; `sheep_1-3`), hens (runs of short pinched clucks from two
  or three hens on a small hen's tract, sometimes the laying cackle and a wing shake; `hens_1-3`),
  a pig (rough nasal grunts and a snort; `pig_1-2`), a farm dog (barks with a 5 ms burst, a pitch
  leap of a fifth in 20 ms and an exponential decay, an open-jawed short tract, sometimes a woof
  first or a whine after; `farm_dog_1-3`, and `spot_dog`).
- **Birds.** Whistles integrated from frequency contours with a trace of the second harmonic: a
  skylark's hurried stream of slurs, trills and chips (`spot_lark`, `lark_2-3`), a blackbird's
  fluted phrase ending in a quiet high twitter (`blackbird_1-3`), a chaffinch's accelerating falling
  trill and flourish (`chaffinch_1-2`).
- **Rooms.** `smithy_room` (above) and `outdoors`: the ground's reflection 1-6 ms late, a few late
  dull ones (stronger and earlier among buildings), and the air's absorption by distance instead of
  one hard low-pass.
- The older generators call these models for `bed_village`, `spot_lark`, `spot_dog`,
  `spot_hammer`, `spot_cart` (P23) and `bed_town`, `bed_camp`, `spot_hawker`, `spot_cattle` (P28),
  on their old seeds; the camp's hammers are smith's bouts with rests between, and the town's bed
  has no smith in it any more.

**Placing and scheduling** (`scripts/audio/ambience_director.gd`, the `ambience_set` schema):

- **Sources**: an ambience set's `sources` are sounds made in one place. Each has its own timer (a
  random wait in `interval_s`) and plays one of its weighted cues at the nearest of its places
  within `radius_m` x the distance scale: `forges` (Forge nodes by `world_id`: the sound comes from
  the forge's `Anvil`) or `at` (a level position, on the level's ground with `ground`), moved up to
  `jitter_m`, at the source's `pitch`, its level varied +-2 dB. Nothing plays out of reach.
  - **The smithy** (work 6, bellows 1.5, quench 1, grindstone 0.5; every 3-9 s within 45 m): the
    village forge (Thornwick), Brannock's forge and the Kingsgate anvil (town, Crownmarch), Fort
    Aldmere's and the warden keep's forges and the war camp's two forges (camp, Aldmere); the
    giants' forges (Last Hearth's forge and Colossus Anvil, Skarn's) a fourth lower within 60 m.
    The hammer spot is gone from Thornwick's and Aldmere's spots.
  - **Millford's farm** (town and Crownmarch sets): hens before the barn (every 5-14 s within
    40 m), a cow in it (14-32 s, 60 m), a pig beside it (8-20 s, 35 m), sheep on the pasture south
    of it (8-22 s, 60 m, anywhere within 14 m), the farm dog (25-60 s, 70 m). Only there - Play 1's
    rule that an animal is heard only where it lives is kept.
- **Variation**: every spot plays at a pitch varied by 3-6 % (the banks' `pitch_jitter`) and a level
  varied by +-1.5 dB; the new cues have two to four takes (the director never plays the same take
  twice in a row).
- **Birds**: a blackbird and a chaffinch join the spots of the Old Wood (2 + 2), the meadow
  (blackbird 1), Thornwick and the towns (blackbird 1), the Crownmarch (1 + 1) and the Greywood
  (chaffinch 1); all fall silent after a giant's step like the larks (Thornwick and the towns gain
  the flush reaction for them).
- **Voices**: three spot voices instead of two (`audio_mix.default` pool), so a smith or a hen does
  not take the only voice a lark needs.

**Loudness.** The new cues' bank volumes are set from their measured loudness (the loudest second,
K-weighted) so each is heard at the level of the existing spots (about -15 to -17 LUFS with its
bank dB); the regenerated spots' volumes were set again the same way; the beds keep their -18 LUFS
target. The bed and emitter mix is unchanged.

## Sizes

| | Before | After |
| --- | --- | --- |
| All audio, imported (`build_audio.py --budget`) | 9.885 MB | 10.325 MB (+0.44 MB; cap raised 9.9 -> 10.4 MB) |
| M6 share | 3.946 MB | 3.965 MB (cap 4.0) |
| World share | 5.939 MB | 6.360 MB (the suites' cap 5.95 -> 6.4 MB) |
| `assets/audio/ambience/settle/` | - | 33 files, 385,342 bytes |
| Web `index.pck` shipped (`tools/build_web.sh`, the Web preset) | 135.45 MB | 135.86 MB (+0.41 MB; cap 140 MB); audio 10,907,234 bytes = 8.1 % of the pck's files |

No registered SFX seconds change (every new file is an Ogg stream on the Ambience bus).

## Tests

- `tests/integration/test_ambience_valley.gd`: a source plays at its place (a forge's anvil; a
  position within its jitter) at its pace and nothing out of reach; Thornwick's smith is a source
  at the village forge, not a spot; the meadow's spot list has the blackbird.
- `tests/integration/test_audio_policies.gd`: three spot voices.
- Budgets: `test_audio_assets.gd` (10.4 MB), `test_world_audio_coverage.gd` (6.4 MB), and
  `tools/audio/test_synth.py`, whose world checks had gone stale (a 5.5 MB world share, seeds under
  283000 while D2's storm uses 283xxx, P28's registered-seconds caps) and now follow the build's
  and the Godot suite's caps.

## Where real (CC0) recordings would help most

SOUND2 (`docs/systems/SOUND2.md`) followed this list: the crowd, the hens, the sheep, the farm dog
and the blackbird are recordings now; the cow, the pig and the anvil stay synthesized.

1. **Market crowd talk** - synthetic babble is still the weakest: formant speech without real
   coarticulation reads as "voices" but not as people. A few minutes of a real outdoor crowd (any
   language, unintelligible at distance) would beat any model.
2. **Livestock** - a cow's low, a sheep's bleat and hens have rich, noisy, irregular voices that
   source-filter synthesis only approximates; short CC0 takes would be the biggest gain on the farm.
3. **Dog barks** - better than before but still a model.
4. **The anvil** - the model is close (inharmonic ring, contact, room), but a real smith's rhythm
   and the scale's squash would add life; the quench and the grindstone are convincing already.
5. Birds are the closest to real among the generated sounds; recordings would add species variety
   rather than realism.
