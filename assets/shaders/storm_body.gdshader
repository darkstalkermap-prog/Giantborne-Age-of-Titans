// The titans' look: the Stormcaller's own body (StormcallerModel._wear_own_body; assets/creatures/stormcaller_own.glb, a
// generated body fitted on his skeleton by tools/titans/fit_body.py). Its texture is the body's own painted picture -
// slate skin with the lightning's pale scars, the drowned bronze, the hide kilt, his braids, the lodestone - drawn wet,
// as his bronze is (storm_plate.gdshader).
// The vertex colour (fit_body.py): alpha 1 on the generated skin, 0 where a part was grafted on (the rig's own hands:
// there the paint is the vertex colour, the forearms' skin tone, mottled by a noise in the rest pose). Red 0 on the
// skin marks the storm's light - his lodestone (--glow-blue): it is a dark blue stone that glows, and burns brighter
// with `charge`. On his head (`paint_glow` 1) red 0 marks where the paint may burn - the front of his face and the
// crown's points - and there whatever the paint shows bright and blue is lit: his eyes, the crown's sparks.
// UV2 is the rest coordinate fit_body.py writes: what is laid in it stays on the skin when he moves (VERTEX does not:
// the renderer hands a skinned mesh's vertices over already posed). RigPaint's `tint` and `flash` as on every actor
// shader.
// `crack` (0 whole .. 1 about to break) splits a plate cut out of the skin (storm_body_plate.gdshader: this shader with
// both faces drawn): dark splits with torn lips along a net of cells in the rest coordinate, a finer net past 0.6.
// The Bastion Titan's own body wears this shader too (BastionModel._wear_own_body): dry (`wet` 0), nothing marked for
// the storm's light, his cracks' cells scaled to his height (`crack_scale`).
// The Rootwarden's (RootwardenModel._wear_own_body): `sap` on the bare skin under a bark plate (amber sapwood that
// glows), `charred` (seared black, embers), `grow` on a plate (regrowing over its wound) - all off by default.
// The code is in storm_body.gdshaderinc.
shader_type spatial;

#include "storm_body.gdshaderinc"
