// The titans' look pilot: the Cinder Titan's own body (CinderModel._wear_body; assets/creatures/cinder.glb, a generated
// body fitted on the Stormcaller's skeleton by tools/titans/fit_body.py). Its texture is the body's own painted
// crust - charred basalt with the fire in its cracks - and the fire is read from the paint: where the texture is the
// orange of the furnace (red well over blue) the crust is open, and that is what glows. `heat` 1 hot .. 0 quenched as
// cinder_skin.gdshader's: the fire sinks to a dull red and the crust greys with the steam. A grain of noise in UV
// keeps the crust from blurring when the giant stands at his ankle. UV2 is the rest coordinate tools/titans/fit_body.py
// writes on every vertex (the rest pose seen a little from the side): what must stay on his skin when he moves - the
// thin cracks' net, the grafted hands' mottle - is laid in it, because VERTEX is not the rest pose here (the renderer
// hands a skinned mesh's vertices over already posed: a net laid in VERTEX slid over his limbs as he walked).
// RigPaint's `tint` and `flash` as on every actor shader. The code is shared with his cut plates
// (cinder_body_plate.gdshader) in cinder_body.gdshaderinc.
shader_type spatial;

#include "res://assets/shaders/cinder_body.gdshaderinc"
