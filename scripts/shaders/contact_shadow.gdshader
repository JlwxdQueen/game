shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float strength = 0.26;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float d = length(p);
	float mask = 1.0 - smoothstep(0.25, 1.0, d);
	ALBEDO = vec3(0.025, 0.024, 0.021);
	ALPHA = mask * strength;
}
