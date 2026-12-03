shader_type canvas_item;
// Story 031: the tease's light radial vignette. Colour and alpha only; it never reads the screen.

uniform vec3 vignette_color : source_color = vec3(0.85, 0.02, 0.02);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float inner_radius = 0.55;
uniform float outer_radius = 1.3;

void fragment() {
	float d = length((UV - vec2(0.5)) * 2.0);
	COLOR = vec4(vignette_color, smoothstep(inner_radius, outer_radius, d) * intensity);
}
