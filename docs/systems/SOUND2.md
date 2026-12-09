# SOUND2 — Real recordings where they sound most natural

Branch `pkg/sound2`, after SOUND1. The owner allowed recordings dedicated to the public domain
(CC0 or a public-domain release), each checked on the file's own source page; the sources that
could be reached this time were Wikimedia Commons and OpenGameArt. In SOUND1's ranking of where a
recording helps most - the market's crowd, the livestock, the dog, the anvil, then the birds -
this pass replaced or underlaid the generated sounds wherever a suitable recording existed, and
kept the synthesis where none did. Every file and edit is listed in
`assets/audio/PROVENANCE.md` (Recordings); `tools/audio/recorded.json` holds the same facts per
source and per take.

## What was searched and what was found

| Sound | Found (CC0 / public domain) | Used |
| --- | --- | --- |
| Market crowd | a crowded place, 55 s, CC0 (Commons, from unfa); others seen but not taken: a 1000-person hall (indoors), a flea market in the rain with a singing vendor, recordings of a modern market with traffic, a shouting "protest" crowd (OpenGameArt) | the crowded place, as a 14 s loop under the towns' bed |
| Hens | chickens clucking at their food, a hen's egg cackle (public domain, Commons) | four takes |
| Sheep | a ewe calling in a field, a single bleat (public domain and CC0, Commons) | four takes |
| Cow | only a herd's cowbells in the Alps (no lowing) and word pronunciations | none: the generated cow stays |
| Pig | only guinea pigs, a piglet's squeal and word pronunciations | none: the generated pig stays |
| Dog | a dog barking outdoors (OpenGameArt, CC0) | three takes for the farm dog |
| Anvil | one dry 0.5 s strike (OpenGameArt, CC0); another "hammer on anvil" derived from a source whose licence could not be checked | none: a lone strike cannot stand for a smith's bout, and the physical model's bouts stay |
| Birds | a blackbird's song, a chaffinch's song (public domain, Commons) | the blackbird, four phrases; the chaffinch could not be downloaded (the file host kept answering "too many requests") and stays generated |

kenney.nl answered 403 through the proxy (not worked around); freesound.org and archive.org were
not tried, as asked. Files hosted on Commons that came from Freesound were taken on the licence
their Commons page states.

## What changed

- **The farm** (`amb.hens`, `amb.sheep`, `amb.farm_dog`; Millford's barn, pen and pasture and
  Crownmarch's farms, through SOUND1's sources): every take is a recording now - four hens (three
  of a flock clucking at its food, one hen's egg cackle), four sheep (three calls of a ewe, one
  short bleat), three barks of one dog. The generated takes are retired (`gen_settle.py` keeps
  their kinds at 0 takes, so every other take keeps its seed).
- **The blackbird** (`amb.blackbird`, a spot of the towns, woods and meadows): four whole phrases
  of a real blackbird's song - the fluted, warbling start and the twittering end the model only
  approximated.
- **The market** (`ambience.town`, Brannock and Millford): a recorded crowd (`amb.crowd_market`,
  a mono 14 s loop at -18 LUFS, -2 dB in its bank) plays as the set's second bed, and the place bed
  `amb.bed_town` keeps the synthesized talk at less than half its level (0.35 of 0.8), so a few
  voices still pass near the listener over a real crowd's murmur.
- **Unchanged**: the cow, the pig, the smithy (anvil, bellows, quench, grindstone), the lark, the
  chaffinch, the cart, the hawker and the village's talk.

Each take was cut by hand from the spectrogram (whole calls, phrases or barks, no truncated
tails), filtered to the animal's band (a hen 160 Hz-7.5 kHz, a sheep 140 Hz-6 kHz under the
field's birds, the dog 220 Hz-7 kHz with a notch for an insect's 5.2 kHz tone, the blackbird
1.2-9 kHz), its background lowered by a soft expander between calls, faded, and matched by the
loudness of its loudest second (K-weighted) to the takes it replaces, with its peak at most
-3 dBFS (SOUND1's spot rule). The hens' and the dog's takes are peakier than the generated ones,
so their bank volumes rose 2 dB (the blackbird's 1 dB) to keep the cue's heard level (about -16 to
-18 LUFS with its bank dB, as SOUND1 set).

## How the recordings are kept honest

`tools/audio/recorded.py` is the only way a recording enters the game. It decodes the download
(ffmpeg, float, 22.05 kHz mono), refuses a file whose sha256 is not the one the registry recorded,
applies the take's cut and edits with `synth/core`'s filters and normalisation, checks the signal
(clipping, DC, a loop's seam) and encodes it with `encode.py` (libvorbis -q 0, bit-exact). The same
download gives the same bytes, so a take can be re-cut exactly.

The recordings are inputs, not generated outputs:

- `build_audio.py` lists every take in the manifest from the registry (family `recorded`, with
  its source, page, author, licence, the download's hash, the master's and the file's hashes); it
  never renders one, and refuses a registry with a missing fact or a licence other than CC0 or
  public domain, or a path both generated and recorded.
- `build_audio.py --verify` regenerates every generated file as before and checks every take by
  its hashes - the registry, the manifest and the shipped file must agree - and says so:
  `AUDIO VERIFY OK: N files regenerated bit-exact, 16 recorded takes checked by hash`.
- `tools/audio/test_synth.py` (`RecordedTests`): the registry is complete (every source CC0 or
  public domain, on a Commons or OpenGameArt page, with its hash; every source used); the manifest
  carries each take exactly as the registry does and the shipped file has its hash and size; a
  changed byte or a CC-BY licence is caught; the cut is deterministic, meets its loudness and makes
  a seamless loop. The manifest test now expects the generated files plus the recorded takes.
- `tests/integration/test_audio_assets.gd`: a recorded entry must carry its source, page, hash,
  licence (CC0 or public domain) and author and lie in `assets/audio/recorded/`; every other entry
  still carries its generator, function, seed and parameters' hash.

## Sizes

| | before (SOUND1) | after |
| --- | --- | --- |
| retired generated takes (hens 3, sheep 3, farm dog 3, blackbird 3) | 97 KB | - |
| recorded takes (16) | - | 198 KB (the crowd loop 53 KB) |
| all audio, imported (build arithmetic) | 10.325 MB | 10.431 MB (cap 10.4 -> 10.6 MB) |
| the world's share | 6.360 MB | 6.466 MB (cap 6.4 -> 6.6 MB) |

The Web build's shipped pck: 135.86 MB -> 135.98 MB (budget 140 MB); its audio files 10,907,234 ->
11,017,170 bytes. No registered SFX seconds change: every take is an Ogg stream on the Ambience
bus.

## What is still synthesized and why

The cow and the pig (no CC0 or public-domain recording of either was found on the reachable
sites), the smithy (only a single strike was found), the lark and the chaffinch (the chaffinch's
file could not be fetched; no skylark was found), and every effect and the score. If more
recordings become reachable, the cow's low and a smith's working bout are the next gains.
