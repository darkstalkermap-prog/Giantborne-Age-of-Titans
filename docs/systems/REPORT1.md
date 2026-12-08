# REPORT1 — Send a report

A small package on `pkg/report1` from the dev head (`60fd547`, the launcher's BUILD line). The version stays
**0.19.0-m19**; no texture, font or sound was added. The owner plays the browser build and finds it choppy, and asked
for "a button or something where I can send a report and give you data". FPS1 lets the owner see the frame rate; this
package lets the game tell the developer how it ran, with nothing to copy or attach: the game keeps the last two minutes
of frames all the time, and the pause menu's **Send a report** sends them, with the graphics settings and the
computer's graphics card and browser names, to the play link's own document store.

## 1. What it is

**Esc → Send a report** (pad: Start, then down to it). The item sits on the pause menu's main page after "Restart
sandbox" or "Load last checkpoint" and before "Quit to title", in every mode. It opens a small panel over the menu
(the game stays paused): the title "Send a report", the line "This sends how smoothly the game ran in the last two
minutes, your graphics settings and your computer's graphics card and browser names.", a box "What happened?
(optional)", and Send and Back.

- The focus starts on **Send**: one press sends. The box takes at most 500 characters; any letter typed on it starts
  the typing (pad A or Enter does too), and Enter moves on to Send.
- Send says **"Sending..."**, then one of:
  - **"Sent. Thank you!"** (green): the report is in the store.
  - Anywhere it could not be stored (another host, a saved copy of the page, a refusal, no answer in time), the report
    goes to the clipboard and the panel says **"Could not send from here, so the report is copied. Paste it into the
    chat."** A full store adds **"The report box is full."** in front, too many reports in a short time **"Too many
    reports were sent just now."**
  - Outside the browser there is no store: the report is copied and also saved as
    `user://reports/report_<UTC date>_<time>.json`, and the panel adds **"It is also saved as <the file's path>"**.
- Send works once a panel. It goes grey after the press and the focus moves on to Back, which lets a press go for
  0.8 s (`BACK_GUARD_MS`): a double press neither sends twice nor closes the panel before it has said how it went. Esc
  and pad B go back at once. Back returns to the pause menu with the focus on "Send a report" again. A send still under
  way when the panel was closed keeps going; opening the panel again shows it.

## 2. What is recorded

`FrameRecorder` (`scripts/debug/frame_recorder.gd`) is a node Main makes in every mode, beside the frame-rate readout.
It always runs, with "Show frame rate" on or off, and also while the game is paused. Its record (`FrameLog`,
`scripts/debug/frame_log.gd`) is kept across Main's reloads, so the seconds before a load are still there after it.

- **Each frame**: its real length, the clock between this frame and the one before (`Time.get_ticks_usec`). Godot's
  `_process` delta is not used: when frames are slow it is capped at `max_physics_steps_per_frame` physics ticks
  (8 / 60 s = 133 ms here). A frame adds one to a count, its length to a sum and keeps the larger of two numbers; one
  over **33 ms** also adds to the slow frames' count and sum, and one over **50 ms** is a **hitch**.
- **Each second** (once the frames add up to a second): its frames, their average and the slowest, the frames over
  33 and over 50 ms, and seven Performance monitors read once: `TIME_PROCESS`, `TIME_PHYSICS_PROCESS`,
  `RENDER_TOTAL_DRAW_CALLS_IN_FRAME`, `RENDER_TOTAL_OBJECTS_IN_FRAME`, `OBJECT_NODE_COUNT`, `MEMORY_STATIC`,
  `RENDER_VIDEO_MEM_USED`. The last 120 seconds are kept.
- **Hitches**: the 40 longest of the last two minutes, each with its time, its length and what was going on, gathered
  only at a hitch (hitches closer than 0.5 s share one): the screen on top, the mode, level and region, the giant's
  position and camera, the people by how they are drawn, the brutes and wolves skinned and waiting, the enemies, the
  signature titans present (at most 4) and the bosses, the loading (Main's gate, the chunk loading, the chunks queued,
  the loads of the last second), paused, and whether the window has the focus.
- **Events** of the last two minutes (at most 150), from signals and notifications only: a level left and entered, a
  chunk loaded and unloaded, the region, a checkpoint saved, the camera switched, a setting changed (a slider dragged
  is one event), a screen opened and closed, Main started (`scene`), the focus lost and regained, and in the browser
  the tab hidden and shown again. The frame that ends a hidden tab's pause is a `gap` event, not a hitch.

## 3. The report

`ReportBuilder.build` (`scripts/debug/report_builder.gd`, pure) makes one JSON object; `make` gathers its inputs.
Times are rounded to 0.1 ms, other decimals to 0.01.

| Field | What |
| --- | --- |
| `report`, `game` | the format (1) and the game's name |
| `version`, `build` | the version; the pause menu's line, the engine's commit, debug or release, exported or not |
| `time_utc`, `session_s` | when it was made (UTC); seconds since the game started |
| `note` | what the player typed, trimmed, at most 500 characters |
| `settings` | the graphics preset in effect and what the level applied of it, the saved graphics settings, smooth motion, show frame rate, window and viewport sizes, fullscreen, the content scale, the screen's scale, v-sync, the frame cap |
| `device` | the video adapter, vendor and API, renderer and driver, OS, Godot version, web, threads, debug, processors |
| `page` | the browser only: userAgent, hardwareConcurrency, deviceMemory, devicePixelRatio, screen and page sizes, WebGL's unmasked renderer and vendor and its version |
| `now` | what is going on as it is sent (as a hitch's context) |
| `summary` | seconds and frames counted, median and lowest frames per second, frame times p50 / p95 / p99 / max (ms), frames over 33 and 50 ms, hitches |
| `seconds` | `columns` and one row a second: `t, frames, avg_ms, slowest_ms, over_33ms, over_50ms, process_ms, physics_ms, draw_calls, objects, nodes, static_mb, video_mb` |
| `hitches` | `[{t, ms, ctx}]`, oldest first |
| `events` | `columns` `t, what, detail` and the rows |
| `launcher` | added by the page when it stores the report: the build's byte counts, when the page sent it, whether it runs in a frame |

No names and nothing of the saved game are in it. The report is kept under 64 KiB of JSON (the store takes 256 KiB): a
full window with large contexts, 150 events and a 500-character note is 44.5 KB; past the bound the oldest events go
first, then hitches, then seconds, and `trimmed` says how many rows went. A report from a short Valley run in the
container (software rendering, about 3-4 frames a second) was 18.8 KB. **The percentiles are estimates**: each
second's frames are three bands (hitches, other slow frames, the rest) at their own averages with the slowest frame on
its own; `max` is exact.

## 4. Where it goes

- **In the browser**: `ReportSender` hands the report, one line of JSON, to `window.giantbornReport.send(jsonText)`
  (`web/launcher.html`, between `// <report>` and `// </report>`). It answers with a Promise of one status and never
  throws or rejects: `sent:<id>` (one document in the **`reports`** collection), `no_store`, `refused:<code>` (not_granted,
  invalid_argument - also a viewer who may not write there -, quota_exceeded, resource_exhausted, revoked,
  capability_disabled, capability_removed, transform_error) or `failed:<code>` (timeout, unavailable twice or an unknown
  code, error, bad_report). That block is the only code that asks the page's host for its store (`use("db")`), once,
  in the background 5 s after load (or at the first send); a send waits at most 30 s for the store and 15 s for a write,
  and `unavailable` is tried once more on the same document. The game waits at most 90 s, then copies.
- **The page must declare the store when it is published**, or every send answers `no_store`:
  `capabilities: {db: {rules: [{path: "reports", read: "admin", write: "owner"}]}}`. Only the artifact's owner writes;
  the owner and the page's editors read.
- **The developer reads the reports from that store**: the `reports` collection of the play link's page (list or query
  it with the artifact's data tools; ids match the panel's `sent:<id>`; `launcher.sent_at` or `time_utc` orders them).
- **Elsewhere** (GitHub Pages, a saved copy of the page, the desktop build): the report is copied with
  `DisplayServer.clipboard_set`, and outside the browser also saved under `user://reports/`. In the browser it is also
  copied the moment Send is pressed, while the press still lets a page write the clipboard, so a report that is sent
  stays on the clipboard too.

## 5. Its cost

Measured in the container with the editor's binary (debug GDScript): `_process` 0.42-0.49 µs a frame (a bare
`_process` call is 0.12 µs of it; `add_frame` alone 0.26-0.31 µs); a second closed with seven monitors 2.1 µs once a
second; a hitch's context 12-15 µs (at most once per 0.5 s); on Send the report and its JSON 6.0-6.3 ms. A few tens
of KB of memory; nothing is drawn.

## 6. Tests

- `tests/unit/test_report1_record.gd` (107 checks): seconds, slow frames, hitches and their shared context, a frame
  timed by the clock not the capped delta, the gap after a hidden page, the caps (the longest 40 hitches), a dragged
  setting, bands and percentiles, the builder's fields and plain values, the note cut to 500, a full window under
  64 KiB untrimmed, trimming under a smaller bound.
- `tests/integration/test_report1_panel.gd` (127 checks): the item in the items and the pad's focus walk; the panel,
  its words and focus rows, Back and pad B back to the item; typing and Enter; Send outside the browser copies once and
  saves once under `user://reports/`, a second press sends nothing; a send in flight, a late answer, the refusals'
  words; the launcher's block; Main making the recorder, screens as events, a hitch's context.
- `tools/web/test_report_bridge.mjs` (44 checks, `tools/check.sh --web-tools`): the launcher's own block on stand-in
  stores: one that takes the write, none, refusals, `unavailable` once and twice (the same document), an unknown code,
  no answer in time, text that is not a report, a write that throws, the same report twice at once.
- `test_session_flow.gd` and `test_ui_focus.gd` gain the item.

## 7. Files

- New: `scripts/debug/frame_log.gd`, `frame_recorder.gd`, `report_builder.gd`, `report_sender.gd`,
  `ui/screens/report_screen.gd`, `tools/web/test_report_bridge.mjs`, the two test suites.
- Changed: `scripts/main.gd` (makes the recorder), `ui/pause_menu.gd` (the item, `build_line()`),
  `ui/screens/screen_stack.gd` (the `report` screen, screens as events), `web/launcher.html` (the `<report>` block, the
  help line), `tools/check.sh`, `README.md`.

## 8. Notes

- `MEMORY_STATIC` is counted in debug builds only: in the browser's release export its column reads 0.
- The browser may refuse the clipboard (Godot only logs it): Safari allows it only inside the press's own event, and a
  frame needs the host's permission. Outside the browser the saved file is always there.
- A write that ran out of time may still land later: that report is then both stored and copied.
- The frame that spans a Main reload is timed by Godot's delta (capped at 133 ms).
- The frame-rate readout (FPS1) counts `_process`'s delta, so below 7.5 frames a second it reads high; this package
  leaves it as it is.
