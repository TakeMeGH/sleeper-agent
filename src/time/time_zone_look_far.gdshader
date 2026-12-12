// Story 037: the far wall of the slow-motion zone sphere (back faces: the wall around the player from inside, the far
// side of the bubble from outside). It is the root material, so it draws first; the near skin (time_zone_look.gdshader)
// is its next_pass. Shared body and all uniforms: time_zone_look.gdshaderinc. Unshaded, no texture samples.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_mix, shadows_disabled;

#define ZONE_FAR_WALL
#include "res://src/time/time_zone_look.gdshaderinc"
