shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled;
// Additive glow laid over the held Overdosed gun (story 032): a faint even fill plus a stronger rim, so the gun's own
// shading and shapes stay visible through it. energy pulses with the heartbeat (set by OverdoseFeel).

uniform vec3 glow_color : source_color = vec3(1.0, 0.12, 0.38);
uniform float energy = 0.5;
uniform float fill_share = 0.3;
uniform float rim_power = 2.0;
uniform float rim_strength = 2.5;

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	ALBEDO = glow_color * energy * (fill_share + rim * rim_strength);
}
