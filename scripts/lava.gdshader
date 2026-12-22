shader_type spatial;
render_mode unshaded, cull_disabled;
// Slow, cosy lava with darker crust floating on it. UV.y = distance to the shore.
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow = vec3(1.0, 0.80, 0.24);
uniform vec3 deep = vec3(0.95, 0.30, 0.06);
varying vec3 wp;
void vertex() {
	wp = VERTEX;
	VERTEX.y += 0.05 * sin(VERTEX.x * 0.8 + TIME * 0.7) + 0.05 * sin(VERTEX.z * 1.1 - TIME * 0.6);
}
void fragment() {
	float a = texture(paint, wp.xz * 0.085 + vec2(TIME * 0.006, TIME * 0.004)).r;
	float b = texture(paint, wp.zx * 0.060 - vec2(TIME * 0.005, TIME * 0.007)).r;
	float v = a * 0.6 + b * 0.55;
	vec3 col = mix(shallow, deep, smoothstep(0.42, 0.50, v));
	col = mix(col, vec3(0.40, 0.09, 0.06), smoothstep(0.72, 0.76, v) * smoothstep(0.2, 0.7, UV.y));
	col = mix(vec3(1.0, 0.92, 0.50), col, smoothstep(0.05, 0.22, UV.y + (a - 0.5) * 0.2));
	ALBEDO = col;
}
