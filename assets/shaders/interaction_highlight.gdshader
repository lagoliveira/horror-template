shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

/*
 * Subtle interaction highlight (S1-13).
 * Additive rim/fresnel applied as material_overlay on the focused target.
 * Cheap: one extra draw only while the target is focused.
 */
uniform vec4 highlight_color : source_color = vec4(0.95, 0.86, 0.55, 0.55);
uniform float fresnel_power : hint_range(0.5, 8.0) = 3.0;
uniform float pulse_speed : hint_range(0.0, 6.0) = 2.2;
uniform float pulse_strength : hint_range(0.0, 1.0) = 0.2;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);
	float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_strength;
	ALBEDO = highlight_color.rgb;
	ALPHA = clamp(fresnel * highlight_color.a * pulse, 0.0, 1.0);
}
