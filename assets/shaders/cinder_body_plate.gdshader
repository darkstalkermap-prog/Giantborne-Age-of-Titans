// A plate of the Cinder Titan's own body, cut out of its skin (tools/titans/plates.py; CinderModel._wear_body):
// cinder_body.gdshader's crust on a shell drawn from both sides - its fallen copy lies hollow side up as often as not -
// that splits open onto the fire as it cracks.
shader_type spatial;
render_mode cull_disabled;

#define CINDER_PLATE
#include "res://assets/shaders/cinder_body.gdshaderinc"
