// A plate of the Stormcaller's own body, cut out of its skin (tools/titans/plates.py; StormcallerModel._wear_own_body):
// storm_body.gdshader's paint on a shell drawn from both sides - its fallen copy lies hollow side up as often as not.
shader_type spatial;
render_mode cull_disabled;

#define STORM_PLATE
#include "storm_body.gdshaderinc"
