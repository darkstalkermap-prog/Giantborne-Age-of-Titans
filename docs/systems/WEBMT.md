# WEBMT — A threaded browser build

A package on `pkg/webmt` from `032ebce` (0.19.0-m19, after HOME3). The question: does a browser build that may use
more than one CPU core (Godot's threaded web engine) make the game measurably smoother, and if so, can it be shipped
so that it cannot break the game for anyone? No gameplay script was changed; nothing under `assets/creatures/`; no
engine change (Godot 4.6.3).

**Short answer.** The threaded build runs: it starts, shows the title, starts a new game in the Valley and in the
open world, and walks the world without errors, both on a page served with the isolation headers and on a plain
page through the service worker. It does **not** make the frames smoother: in the town and in the open world the
frame times are the same as the single-threaded build's, within the noise, and the game's own work per frame on
the page's thread is about 10-15 % *slower* (the threaded engine pays for its shared memory). It makes the
**music** much better: with threads the sound is mixed on a thread of its own, and over the whole open-world walk
not one gap was recorded, where the single-threaded build left 209-210 gaps (half of the music silent on this
slow machine). It makes **loading slower**: the engine takes 3-12 s longer to start, a new game in the open world
reaches the walk about 35 s later, the world's starting ring was not ready after the game's 8 s wait, and on the
walk the streamed ground kept 173.9 m of margin instead of 208.3 m (the walk check wants 200 m). Physics on a
thread of its own, the one setting that only pays off with threads, breaks the game (below).

So the threaded build is **not switched on for anyone**. The launcher can start it, but only when asked
(`?threads=1` in the address of a page that is the top window); everywhere else, and always in the claude.ai
Artifact viewer, the page starts the single-threaded build exactly as before.

## 1. The build

* **Templates.** The Godot 4.6.3 templates folder has both web engines: `web_release.zip` (threaded) and
  `web_nothreads_release.zip` (what the release uses), with their debug twins and the `dlink` (GDExtension)
  variants. The export copies a template's `godot.js`, `godot.wasm` and the two audio worklets unchanged (the
  worklets are the same file in both templates); only `index.html` is written by the exporter.
* **The preset.** `export_presets.cfg` has a fourth web preset, `Web (threads)`: the release's content and options
  with `variant/thread_support=true`, into `builds/web_mt/`, never the one-click run. Its pack is the release's
  byte for byte (both exports of `032ebce` printed `PCK_SHA256 ... bf64ff31...87bc`), so the two engines share
  one pack.
* **The script.** `tools/build_web.sh --preset="Web (threads)"` makes `builds/web_mt/`: everything the release
  folder has (the same pack in the same parts; `index.js` and `index.wasm` from the nothreads template, as the
  release's export copies them; `play.html`) plus the threaded engine under names of its own:

  | file | what it is |
  |---|---|
  | `index.mt.js` | the threaded engine's script, wrapped in a function so that its names stay out of the page's global scope (the page has already loaded the single-threaded `index.js`, whose top-level names would clash); it hands the launcher `self.GodotThreaded.Engine`, and the engine's worker threads load this same file |
  | `index.mt.wasm.gz.b64.txt` | the threaded engine (37.0 MB, 12.5 MB packed like the release's) |
  | `index.mt.audio.worklet.js`, `index.mt.audio.position.worklet.js` | the audio worklets under the engine's name |
  | `index.mt.json` | the engine's byte counts and the pack it was built with (`pck`, `pckSha256`) |
  | `coi-sw.js` | `web/coi-sw.js`, the isolation service worker for GitHub Pages |

  It prints a `THREADS` line naming those files, and a WARNING when its pack is not `builds/web/index.pck`'s. The
  release (`--preset=Web`), its output, its BUILD line and its size checks are unchanged; `web/launcher.html` is
  never written by the threaded build.

## 2. What threads change in this game

* **Sound.** The single-threaded engine mixes the sound on the page's own thread, between frames; a long frame
  leaves the audio worklet with nothing to play (the "music that can stutter" of the page's notes). The threaded
  engine mixes on a thread of its own into shared memory, so the music goes on through long frames.
* **Background work.** Godot's worker pool gets real threads (the launcher's `godotPoolSize: 4`, from a pool of 8
  browser workers): the terrain chunks' and the navigation meshes' `ResourceLoader.load_threaded_request`
  (`scripts/world/terrain_chunk.gd`, `scripts/world/chunk_streamer.gd`) load on them, and Jolt's physics jobs run
  on them. Without threads the same requests load on the page's thread when they are polled.
* **Drawing stays where it was.** The Compatibility renderer draws with WebGL on the page's thread in both builds.
  A resource loaded on a worker that needs the renderer (a texture, a mesh) waits for the page's thread to serve it
  between frames, so threaded loads take longer the slower the frames are. That is why loading was slower here,
  at 3-6 frames a second; on a machine with a GPU the wait per request is far shorter, but this was not measured.
* **Physics on its own thread** (`physics/3d/run_on_separate_thread`) was tried in a threaded build made for the
  purpose (not committed): the world start printed `ERROR: Space state is inaccessible right now, wait for
  iteration or physics process notification` (`jolt_physics_server_3d.cpp:234`: the game's scripts ask the
  physics space outside the physics step) and the page crashed seconds later. It cannot be used without changing
  the game's physics queries.
* **Thread safety.** The desktop builds already run threaded, with the same scripts and the same threaded loads,
  so the threaded web build exercises no new script path; the only threads-aware script is the error counter
  (`scripts/debug/error_counter.gd`, already behind a mutex). No script needed a change. The threaded engine's
  runtime prints one warning at start, "Blocking on the main thread is very dangerous" (Godot's threaded web engine
  always waits briefly on locks on the page's thread); the launcher logs it as a warning, not an error, for the
  threaded engine only.

## 3. How it was measured

On the package's machine: 4 CPUs, no GPU, headless Chromium (Playwright) with SwiftShader, which draws on the CPU in
the browser's GPU process. The drawing takes most of each frame there (the GPU process held a whole core while the
page's thread waited on it; the open world ran at about 2 frames a second at 1280x720 and 5-6 at 480x270, in both
builds), and another worktree's test run held one more core throughout. Only the relative numbers mean anything, and
a machine with a GPU will differ. Both engines were served from the same folder with the isolation headers, the
single-threaded one with `?threads=0`, at 480x270, in turns (single, threaded, single, threaded).

**Millford** (`--mode=world --new-game --start=world.cp.millford --perf --autoplay=60`: the town's checkpoint with
the autopilot moving the giant for 60 s of game time; the page's frame clock from 20 s after the engine started, so
the first frame includes the end of the level load; the engine's own per-tick and per-frame CPU times from its
PERF_RESULT):

| run | page frames p50 / p95 (ms) | physics tick, mean / p95 (ms) | Sim per tick (ms) | process callbacks per frame, mean / p95 (ms) | engine started after Play (s) |
|---|---|---|---|---|---|
| single 1 | 150 / 233 | 2.67 / 5.12 | 2.08 | 6.69 / 9.73 | 24.0 |
| threaded 1 | 183 / 250 | 3.17 / 5.80 | 2.32 | 7.69 / 12.99 | 26.7 |
| single 2 | 183 / 267 | 2.89 / 5.49 | 2.26 | 7.42 / 11.45 | 19.2 |
| threaded 2 | 183 / 267 | 3.37 / 6.21 | 2.46 | 8.18 / 12.60 | 31.2 |

**The open world** (`node tools/web/stream_check.mjs --build=builds/web_mt --world --isolated [--page-args=threads=0]
--size=480x270 --audio`: a new game, then the walk of about 400 m across four region borders with the music
recorded):

| run | page frames while walking, mean / p50 / p95 / p99 / worst (ms) | physics tick mean / p95 (ms) | Play to the walk (s) | streaming work p50 / p99 (ms), loads | least margin to unloaded ground | music: silent / recorded quanta, gaps over 50 ms, longest |
|---|---|---|---|---|---|---|
| single 1 | 357 / 333 / 600 / 1000 / 1300 | 2.11 / 4.10 | 81.5 | 0.9 / 5.2, 6 | 208.3 m | 18989 / 39866, 210, 1190 ms |
| threaded 1 | 339 / 300 / 533 / 1000 / 1500 | 2.24 / 4.23 | 118.5 | 0.4 / 6.2, 5 | **173.9 m** | 0 / 37813, 0, 0 ms |
| single 2 | 380 / 350 / 617 / 1117 / 1617 | 2.31 / 4.60 | 82.7 | 1.1 / 7.7, 6 | 208.3 m | 20670 / 42467, 209, 1443 ms |
| threaded 2 | 356 / 333 / 567 / 917 / 1500 | 2.23 / 4.23 | 117.1 | 0.4 / 5.6, 5 | **173.9 m** | 0 / 39728, 0, 0 ms |

The threaded runs pass the music criterion (no gap over 50 ms) and fail the walk's margin check (200 m); the
single-threaded runs the other way round. The frame times are level, the town slightly behind with threads and the
walk slightly ahead, all within the spread between two runs of one build.

**Starts** (`node tools/web/world_start_check.mjs --build=builds/web_mt --isolated`, with `GIANT_WEB_GUARD_MB=7000`:
the memory guard's 3 GB stops either build on this machine): Play reached the title, New Game and Begin wrote the
Valley's first save; the open-world start opened the creator, wrote the world's first save and played the intro,
which Enter skipped; both parts ran the threaded engine on an isolated page with no failed request. The only
console errors were the game's own warning that the world's starting ring was not ready after 8 s (it then
continues), which the single-threaded build never prints because it loads the ring before it goes on.

**The service worker** (a plain server, no headers, `play.html?threads=1`): the page registered `coi-sw.js`,
reloaded once, came back cross-origin isolated, started the threaded engine and loaded the open world (the weapon
choice) with no console error. Without `?threads=1`, on a plain or an isolated page, nothing of the threaded engine
was requested and no worker was registered; in a cross-origin frame with `?threads=1` (as the Artifact viewer
frames the page) the page was not the top window and started the single-threaded engine with nothing registered.

**A threaded start that fails** (a folder whose `index.mt.wasm.gz.b64.txt` is not an engine): the engine's loader
threw a compile error, the launcher reloaded and started the same game on one thread by itself, about 20 s after
Play.

## 4. How each way of playing behaves

* **The claude.ai Artifact link** (`builds/c3_preview/`): the launcher runs in the viewer's sandboxed cross-origin
  frame, which is not cross-origin isolated and cannot become so. The launcher is not the top window there, so it
  never registers a worker, never asks for `index.mt.json` and starts `index.js` with the same configuration as
  before. Nothing needs copying for this path beyond the launcher itself, and the threaded files are not needed
  there.
* **GitHub Pages** (the gh-pages branch: the launcher as `index.html` beside the release's files). Pages sends no
  isolation headers, so the page is not isolated and starts the single-threaded build, as today. With the
  threaded files beside it and `?threads=1` in the address, the page registers `coi-sw.js`, reloads once under it
  (the worker adds `Cross-Origin-Opener-Policy: same-origin` and `Cross-Origin-Embedder-Policy: require-corp` to
  the site's own responses, and asks the web fonts' stylesheet with CORS so that it still loads), and starts the
  threaded engine. To make that the default on Pages, set `THREADS_HOSTS = /(^|\.)github\.io$/` in
  `web/launcher.html` (not done: see 5).
* **Every path** falls back to the single-threaded build when the page is not isolated or has no
  SharedArrayBuffer (Safari without the worker, an old browser), when `index.mt.json` is missing or names
  another pack than the page's BUILD line, when `index.mt.js` does not load, when the browser lacks what the
  threaded engine needs, after a threaded start or game that failed in this browser for this build (remembered in
  `localStorage`, `giantborn.threads.failed`), and with `?threads=0`. A threaded start that fails reloads the page
  and starts the same game on one thread.

## 5. Recommendation and risks

Do not switch threads on by default, on either path. The frames are not smoother; loading is slower and the
streamed world keeps less margin than its check asks for, which a player would meet as late ground near the start
and on fast travel; the one clear gain, unbroken music, does not outweigh that on this evidence. The opt-in
(`?threads=1` on GitHub Pages) costs nothing for anyone who does not use it and lets the owner try the threaded
build on a real computer with a GPU, where the frame rate is 5-10 times this machine's and threaded loading waits
far less for the page's thread. If it holds up there - the start ring ready, the margin over 200 m, the music
unbroken - setting `THREADS_HOSTS` turns it on for Pages.

Risks if it is switched on later: the service worker stays registered for the site's path until the browser clears
it (it only adds headers and never caches, but a later change to the site has to keep `coi-sw.js` or unregister
it); a cross-origin isolated page refuses any cross-origin resource without CORS or CORP (the fonts' stylesheet is
handled; anything new would need the same); the threaded engine downloads 12.5 MB of its own on top of the pack
(the single-threaded engine's `index.js` still loads first, 0.3 MB); and Godot's threaded web engine is less
travelled than the single-threaded one in browsers other than Chrome (Firefox and Safari were not tried here).

## 6. The files

* **`builds/c3_preview/` (the Artifact):** nothing new; the launcher as committed (it behaves as before there).
  Do not copy the `index.mt.*` files or `coi-sw.js` there.
* **The gh-pages tree, to offer the opt-in:** after `tools/build_web.sh` (the release, `builds/web/`) and
  `tools/build_web.sh --preset="Web (threads)"` (`builds/web_mt/`, which must print the release's `PCK_SHA256`),
  copy from `builds/web_mt/`: `index.mt.js`, `index.mt.wasm.gz.b64.txt`, `index.mt.audio.worklet.js`,
  `index.mt.audio.position.worklet.js`, `index.mt.json` and `coi-sw.js`, beside the release's files and the
  launcher as `index.html`. Without them the page simply stays single-threaded, even with `?threads=1`.
