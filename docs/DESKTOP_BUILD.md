# The desktop build (DESK1)

The game ships two ways from this one repository: the Web build (as before) and a downloadable desktop build
(Windows; Linux uses the same settings, not yet tried). Same scenes, same data, same tests.

## What differs on the desktop

- **Renderer.** `project.godot` keeps `gl_compatibility` (the editor, every test, the stills tools and the Web build use
  it). The Windows and Linux export presets carry the custom feature tag `desktop_full`, and
  `rendering/renderer/rendering_method.desktop_full="forward_plus"` switches an exported desktop game to Forward+
  (Vulkan or Direct3D 12). `directional_shadow/size.desktop_full=4096` doubles the sun's shadow map.
- **Light.** Forward+ lights in linear space with a different tone map, so the same light block looked washed out.
  A level's render preset may carry a `desktop` block (`level_schema.gd`): its `light` keys are laid over the preset's
  light key by key, its other keys (`ssao`, `ssao_radius`, `ssil`, `sun_bias`, `sun_normal_bias`, or any preset field)
  replace the preset's. `LevelRoot.desktop_preset` does the merge only when `LevelRoot.full_renderer()`;
  `LevelLight.apply_full` sets ambient occlusion, indirect light and the sun's shadow bias. `level_world.json` and
  `level_valley.json` carry one on low and medium (brighter sun and exposure, ambient occlusion, shadow bias 0.2 /
  normal bias 3.0: without them the ground showed shadow acne).
- **Vertex colours.** They are authored as screen (sRGB) colours. The compatibility renderer outputs sRGB and used them
  as they are; Forward+ took them for linear colours, so the ground came out pale cream. Every shader that reads
  `COLOR` as a colour now passes it through `desk_vc(COLOR.rgb, OUTPUT_IS_SRGB)` (unchanged on the Web), and every
  material made in code with `vertex_color_use_as_albedo` also sets `vertex_color_is_srgb` (Godot converts only on
  Forward+). `test_graphics_quality.gd` guards both. A new shader or material that colours by vertex must do the same.

## Making it

Export templates for 4.6.3 must be installed (Editor > Manage Export Templates, or the official `.tpz`).

    godot --headless --path . --export-release "Windows Desktop" <out dir>/Giantborn.exe

About 15 seconds; one 242 MB `Giantborn.exe` (the pack is embedded) plus `Giantborn.console.exe` (same game with a
console for logs). Nothing to install; Windows may warn that the program is unsigned.

## Checking it

The exported game takes the same user arguments as the project, so the autopilot works from it:

    Giantborn.console.exe --disable-vsync -- --no-user-settings --mode=world --new-game --start=world.cp.millford \
        --no-cutscenes --scenario=capture_quarry --autoplay=300 --capture-dir=<dir>

Measured 2026-12-09 on an AMD RX 6800, 1280 x 720, Millford, the soak bot: frame p50 5.7 ms, p95 9.8 ms (about 175 and
100 frames a second), GPU 3.2 ms, 0 errors; the quarry capture tour ran end to end with 0 errors. With vsync on, a
window hidden behind others is held to about 8 frames a second by Windows: measure with `--disable-vsync` or with the
window in front.

## Display settings (DESK2)

On the desktop the settings page has a Display section (`DisplaySettings`, `scripts/core/display_settings.gd`; none on
the Web): Window (windowed / fullscreen), Vertical sync, Frame rate limit (none / 30 / 60 / 120 / 144), 3D resolution
(50-100 %, upscaled with FSR 1 on Forward+; the text stays sharp), Shadow detail (normal 2048 / high 4096 px) and
Ambient occlusion (Forward+ only). Window, vsync and the limit apply at once from the Settings autoload; the others make
the level apply its graphics again. Godot's own `--disable-vsync` still wins over the vsync setting (for measuring).

## Windows file details and Linux

The Windows exe carries the game's icon (`icon_desktop.ico`, made from `icon.svg`), its name and version 0.19.0.0
(Godot writes them itself, no rcedit). The Linux preset exports `Giantborn.x86_64` (208 MB, 64-bit x86-64, pack
embedded) and `Giantborn.sh`:

    godot --headless --path . --export-release "Linux" <out dir>/Giantborn.x86_64

## Light across the regions

Stills at the Valley, Hollowmere, the Last Hearth, the Bell Tower, the Moot's foot, the Aldmere road and Brannock on
both renderers (2026-12-09) match without region-specific desktop blocks.

## Not done yet

- The Linux build has not been run (no Linux machine here).
- No installer and no code signing for Windows (a signing certificate costs money).
