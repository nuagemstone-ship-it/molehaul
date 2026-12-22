shader_type spatial;
render_mode unshaded, cull_disabled;
// COLOR.r = height up the flame
void vertex() {
	float h = COLOR.r;
	VERTEX.x += h * h * 0.09 * sin(TIME * 7.0 + VERTEX.y * 9.0);
	VERTEX.z += h * h * 0.07 * cos(TIME * 8.3 + VERTEX.y * 7.0);
	VERTEX.y *= 1.0 + 0.13 * sin(TIME * 9.0 + VERTEX.x * 20.0);
}
void fragment() {
	ALBEDO = mix(mix(vec3(1.0, 0.95, 0.60), vec3(1.0, 0.62, 0.16), step(0.33, COLOR.r)), vec3(0.96, 0.30, 0.12), step(0.68, COLOR.r)) * 1.1;
}
