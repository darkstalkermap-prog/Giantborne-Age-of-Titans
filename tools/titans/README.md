# Titans' look pilot (branch `pilot/cinder-generated-body`, 2026-12-04)

A trial of giving a titan a machine-generated body instead of a body from the project's own generator. One titan: the
Cinder Titan, who until now wore the Stormcaller's body under a burning shader.

## What is here
- `cinder/reference.png` - the reference picture (SDXL base 1.0 + OpenPose ControlNet, seed 5002), posed from
  `cinder/stormcaller_rest_pose.json` (the Stormcaller's rest joints as 18 OpenPose points) so the body comes out in the rig's pose.
- `fit_body.py` - scales the generated body to the old one, weights it with bone heat against a copy of the rig moved onto the
  body, carries every bone's vertices into the rig's true rest pose and binds it to the untouched skeleton.
  `blender -b -P tools/titans/fit_body.py -- --body <generated.glb> --rig assets/creatures/stormcaller.glb --rig-body stormcaller --name cinder --out-dir <dir>`
- `compare_cinder.tscn` - old and new side by side in the game's renderer:
  `godot --path . --resolution 1600x900 res://tools/titans/compare_cinder.tscn -- --out=<folder>`

## In the game
`CinderModel._wear_body()` swaps in `assets/creatures/cinder.glb` with `assets/shaders/cinder_body.gdshader`; if a file is
missing he keeps the Stormcaller's body. Skeleton, 17 clips, slag and gear are unchanged. 24,000 triangles, 1024 px albedo.

## What this breaks on purpose
- The body is NOT CC0 and NOT regenerable bit-exact (Hunyuan3D-2 output; licence in CREDITS.md). The generated source mesh
  is kept outside the repository by the owner's asset pipeline.
- Caps raised with the owner's approval: pack budget 66 -> 90 MB, people/creatures share 23.0 -> 44.0 MiB (m19 on).

## Not done
No normal map, no far (LOD) mesh of its own, no web-build size or frame-time measurement, the kilt the Stormcaller's body carries is gone.