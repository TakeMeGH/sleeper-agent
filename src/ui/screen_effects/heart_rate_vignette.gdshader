// canvas_item_ui_heart_rate_vignette.gdshader (story 014, heart-rate vignette)
//
// Full-rect alpha overlay for the heart-rate vignette: black at a low rate,
// white at a high rate. Put it on a ColorRect on its own CanvasLayer (layer 2),
// above the world, viewmodel and ability look, below the HUD. It does NOT read
// the screen; it only outputs COLOR = vec4(vignette_color, alpha), so the
// engine blends it over whatever is below.
//
// CONTRACT: every uniform is already eased (and pulsed) by the driving script;
// this shader does no easing and no timing. At intensity 0 the output alpha is
// exactly 0.0, so the rect may stay visible permanently (or be hidden by the
// script as an optimisation).
//
// RADIAL STYLE (style 0), as Unity's white edge overlay (HeartRateLook.BuildOverlay): a radial gradient
// stretched over the whole rect, so distances are per axis: q = (UV - 0.5) * 2, dist = length(q) is 1.0 at
// the middle of every edge and about 1.41 at the corners (an oval that follows the rect).
// t = clamp((dist - inner_radius) / (outer_radius - inner_radius), 0, 1); a = t * t * (3 - 2 t);
// alpha = clamp(intensity * a, 0, 1).
//
// URP STYLE (style 1), as Unity URP's Vignette (the Unity low-rate black vignette): see fragment().
//
// Target: Forward+ (also fine on Mobile/Compatibility). One pass, no loops, no
// texture reads, no branches.
shader_type canvas_item;

group_uniforms vignette;
// 0..1, 0 = nothing drawn (alpha exactly 0). Eased and pulsed by the script.
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
// Black for a low heart rate, white for a high one.
uniform vec3 vignette_color : source_color = vec3(0.0);
// Radial style: distance from the centre (edge middle = 1.0, corner ~1.41) where the overlay starts.
uniform float inner_radius : hint_range(0.0, 2.0) = 0.5;
// Radial style: distance from the centre where the overlay reaches full strength.
uniform float outer_radius : hint_range(0.0, 2.0) = 1.05;
// URP style: Unity URP Vignette "smoothness" (0.6 typical); the falloff power is smoothness x 5.
uniform float smoothness : hint_range(0.01, 1.0) = 0.6;
// Pixel size of the ColorRect (kept for the script; the styles above use UV only).
uniform vec2 rect_size = vec2(1280.0, 576.0);
// 0 = radial overlay (inner/outer radius falloff), 1 = Unity URP Vignette formula.
uniform int style = 0;
// URP style: 1.0 = not rounded (oval, follows the screen), aspect ratio = rounded.
uniform float urp_roundness = 1.0;
group_uniforms;

// Lower bound of the radius span so inner >= outer cannot divide by zero.
const float MIN_SPAN = 0.0001;

void fragment() {
	// Radial overlay (Unity white edge): per-axis distance, smoothstep between the radii.
	vec2 q = (UV - vec2(0.5)) * 2.0;
	float t = clamp((length(q) - inner_radius) / max(outer_radius - inner_radius, MIN_SPAN), 0.0, 1.0);
	float radial_alpha = clamp(intensity * t * t * (3.0 - 2.0 * t), 0.0, 1.0);

	// URP Vignette (Unity 6 URP, UberPost ApplyVignette): dist = |uv - centre| * intensity * 3, x scaled by
	// roundness; vfactor = pow(saturate(1 - dot(dist, dist)), smoothness * 5); colour *= lerp(c, 1, vfactor).
	// For a black colour that is an overlay of alpha 1 - vfactor. intensity 0 gives vfactor 1, alpha 0.
	vec2 d = abs(UV - vec2(0.5)) * intensity * 3.0;
	d.x *= urp_roundness;
	float vfactor = pow(clamp(1.0 - dot(d, d), 0.0, 1.0), max(smoothness * 5.0, 0.001));
	float urp_alpha = clamp(1.0 - vfactor, 0.0, 1.0);

	COLOR = vec4(vignette_color, style == 1 ? urp_alpha : radial_alpha);
}
