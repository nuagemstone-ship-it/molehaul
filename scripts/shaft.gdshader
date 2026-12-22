shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, fog_disabled;
uniform vec3 tint = vec3(1.0, 0.93, 0.75);
void fragment() {
	float f = pow(clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 1.6);
	ALBEDO = tint * f * (1.0 - UV.y) * (0.105 + 0.02 * sin(TIME * 0.6 + UV.x * 12.0));
}
