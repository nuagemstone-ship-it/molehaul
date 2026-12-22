shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform float height = 6.0;
void vertex() {
	VERTEX += NORMAL * 0.07 * sin(UV.y * height * 2.2 - TIME * 6.0 + UV.x * 5.0) * UV.y;
}
void fragment() {
	float a = texture(paint, vec2(UV.x * 0.55, UV.y * height * 0.045 - TIME * 0.33)).r;
	float b = texture(paint, vec2(UV.x * 0.9 + 0.3, UV.y * height * 0.07 - TIME * 0.55)).b;
	float s = a * 0.65 + b * 0.5;
	vec3 col = mix(vec3(0.24, 0.66, 0.80), vec3(0.55, 0.90, 0.94), smoothstep(0.42, 0.47, s));
	col = mix(col, vec3(0.94, 1.0, 1.0), max(smoothstep(0.62, 0.66, s), smoothstep(0.86, 0.96, UV.y + s * 0.12)));
	float side = min(UV.x, 1.0 - UV.x) + (s - 0.5) * 0.14;
	ALBEDO = col;
	ALPHA = smoothstep(0.02, 0.10, side) * 0.86;
}
