shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// UV.x = how deep the water is here, UV.y = distance to the shore.
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow = vec3(0.38, 0.92, 0.86);
uniform vec3 deep = vec3(0.05, 0.30, 0.50);
varying vec3 wp;
void vertex() {
	wp = VERTEX;
	VERTEX.y += 0.035 * sin(VERTEX.x * 0.9 + TIME * 1.1) + 0.03 * sin(VERTEX.z * 1.3 - TIME * 0.9);
}
void fragment() {
	float t = TIME;
	float a = texture(paint, wp.xz * 0.105 + vec2(t * 0.012, t * 0.007)).g;
	float b = texture(paint, wp.zx * 0.083 - vec2(t * 0.009, t * 0.013)).g;
	float d = UV.x + (a - 0.5) * 0.5;
	float k = 0.34 * smoothstep(0.35, 0.50, d) + 0.33 * smoothstep(1.3, 1.6, d) + 0.33 * smoothstep(3.0, 3.5, d);
	vec3 col = mix(shallow, deep, k);
	float lines = smoothstep(0.50, 0.60, (1.0 - a) + (1.0 - b) * 0.8 - 0.25);
	float up = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float glint = smoothstep(0.62, 0.70, a * b) * smoothstep(0.75, 0.25, up);
	float edge = UV.y + 0.10 * sin(t * 1.4 + wp.x * 1.7 + wp.z * 2.1) - (1.0 - a) * 0.22;
	float foam = (1.0 - smoothstep(0.10, 0.15, edge)) + 0.55 * (smoothstep(0.34, 0.38, edge) - smoothstep(0.43, 0.47, edge));
	col += shallow * lines * 0.30 + vec3(0.75, 0.95, 1.0) * glint * 0.35;
	ALBEDO = mix(col, vec3(0.90, 1.0, 0.98), clamp(foam, 0.0, 1.0) * 0.85);
	ALPHA = clamp(mix(0.58, 0.90, k) + (1.0 - up) * 0.2 + foam * 0.3, 0.0, 0.96);
}
