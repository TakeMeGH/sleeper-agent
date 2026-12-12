// Story 037: the near skin of the slow-motion zone sphere (front faces: the rim glow seen from outside).
// It is the next_pass of the far-wall material (time_zone_look_far.gdshader), so it draws after it. Shared body and
// all uniforms: time_zone_look.gdshaderinc. Targets Forward+ and Compatibility; unshaded, no texture samples.
// The file name follows the story's Files list, not the spatial_ prefix of the shader rules.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled;

#include "res://src/time/time_zone_look.gdshaderinc"
