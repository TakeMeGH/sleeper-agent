// Story 037: shared body of the slow-motion zone's two skins (time_zone_look_far.gdshader draws the far wall,
// time_zone_look.gdshader draws the near skin). The including shader declares shader_type, render_mode and, for the
// far wall only, `#define ZONE_FAR_WALL` before this include. Colours and every knob come from TimeZoneLookData
// (assets/data/player/time_zone_look.tres) through TimeZoneLook; the defaults here only keep the shader valid on its own.
//  - Near skin (outside, cull_back): a fresnel rim in edge_color over a faint inside_color fill, so the silhouette reads as one bubble.
//  - Far wall (cull_front): from inside, the wall around the player; from outside, the far side of the bubble at far_wall_share.
//    A flat base, a soft grazing glow and slow drifting bands with a faint grid, so the player sees where the zone stops.
//  - Pulse (0..1): a bright band sweeps up from the equator while the sphere grows, and the whole shell flashes, then both fade.
// Author: godot-shader-specialist (story 037). Targets Forward+ and Compatibility. No texture samples, no depth or screen texture.

group_uniforms colours;
/// Edge colour (rgb) and how strongly the rim glows (alpha).
uniform vec4 edge_color : source_color = vec4(0.3, 0.65, 0.8, 0.7);
/// Tint colour (rgb) and the strength of the faint fill across the sphere (alpha).
uniform vec4 inside_color : source_color = vec4(0.2, 0.4, 0.65, 0.07);
group_uniforms;

group_uniforms state;
/// True when the current camera is inside the sphere (set by TimeZoneLook every frame).
uniform bool viewer_inside = false;
/// Placing pulse progress, 0 = just placed, 1 = resting.
uniform float pulse : hint_range(0.0, 1.0) = 1.0;
group_uniforms;

group_uniforms edge;
/// Rim sharpness: higher keeps the glow nearer the silhouette.
uniform float rim_power : hint_range(0.5, 8.0) = 2.5;
/// Brightness multiplier on the edge colour (values above 1 clip unless the environment enables glow).
uniform float edge_brightness : hint_range(0.0, 4.0) = 1.4;
/// Opacity of the inner wall seen head-on, as a share of edge_color alpha.
uniform float wall_base : hint_range(0.0, 1.0) = 0.12;
/// Share of the fill left on the far wall when seen from outside (0 = a single skin, 1 = full second layer).
uniform float far_wall_share : hint_range(0.0, 1.0) = 0.4;
group_uniforms;

group_uniforms pattern;
/// Strength of the drifting bands and grid on the inner wall, as a share of edge_color alpha.
uniform float pattern_strength : hint_range(0.0, 1.0) = 0.22;
/// How fast the bands drift (bands per second).
uniform float band_speed : hint_range(-2.0, 2.0) = 0.06;
/// Bands from the equator to the pole (the grid has the same number of meridians, rounded to a whole number).
uniform float band_density : hint_range(1.0, 32.0) = 6.0;
group_uniforms;

group_uniforms pulse_look;
/// Brightness of the pulse band and flash, as a multiplier on the edge colour.
uniform float pulse_brightness : hint_range(0.0, 6.0) = 2.5;
/// Half-width of the pulse band (fraction of the radius).
uniform float pulse_width : hint_range(0.01, 0.5) = 0.12;
group_uniforms;

varying vec3 obj_dir;

void vertex() {
	// The mesh is a radius-1 sphere (scaled by the node), so the object-space position is the unit direction.
	obj_dir = VERTEX;
}

// 1 on a line, 0 between lines; x is in line units (lines at whole numbers).
float line_mask(float x, float sharp) {
	float d = abs(fract(x) - 0.5) * 2.0; // 1 at the line, 0 halfway between
	return smoothstep(1.0 - sharp, 1.0, d);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	// abs() so the result does not depend on whether the engine flips the normal for back faces.
	float facing = abs(dot(n, normalize(VIEW)));
	// max() keeps the pow base non-negative (a negative base is undefined and can give NaN on some drivers).
	float fresnel = pow(max(1.0 - facing, 0.0), rim_power);
	vec3 dir = normalize(obj_dir);

	// Pulse: a band that climbs from the equator to the poles, plus a flash that dies away over the pulse.
	float fade = 1.0 - pulse;
	float t = (abs(dir.y) - pulse) / pulse_width;
	float band = exp(-t * t) * fade;
	float flash = fade * fade * 0.5;
	float pulse_glow = (band + flash) * pulse_brightness;

	vec3 rgb;
	float a;
#ifdef ZONE_FAR_WALL
	// Far wall: from inside this is the wall around the player; from outside it is the far side of the bubble.
	float grid = max(line_mask(dir.y * band_density * 0.5, 0.12),
			line_mask(atan(dir.z, dir.x) / TAU * round(band_density), 0.12));
	float bands = 0.5 + 0.5 * sin((dir.y * band_density * 0.5 - TIME * band_speed) * TAU);
	float pattern = (bands * 0.6 + grid * 0.4) * pattern_strength;
	float wall = (wall_base + fresnel + pattern) * edge_color.a;
	float share = viewer_inside ? 1.0 : far_wall_share;
	rgb = mix(inside_color.rgb, edge_color.rgb * edge_brightness, clamp(wall / max(wall + inside_color.a, 0.001), 0.0, 1.0));
	a = (inside_color.a + wall) * share;
#else
	// Near skin: rim over a faint fill. From inside this skin faces away and is culled, so nothing is drawn.
	float rim = fresnel * edge_color.a;
	rgb = mix(inside_color.rgb, edge_color.rgb * edge_brightness, clamp(rim / max(rim + inside_color.a, 0.001), 0.0, 1.0));
	a = inside_color.a + rim;
#endif

	// The pulse brightens the edge colour on whichever skin is showing.
	rgb += edge_color.rgb * pulse_glow;
	a += pulse_glow * edge_color.a * 0.5;

	ALBEDO = rgb;
	ALPHA = clamp(a, 0.0, 0.85);
}
