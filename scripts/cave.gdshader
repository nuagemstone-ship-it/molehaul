shader_type spatial;
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled;
// Lantern light is baked into UV (red, green) and UV2.x (blue) by tools/cavegen.py.
varying vec3 baked;
void vertex() { baked = vec3(UV, UV2.x); }
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	EMISSION = COLOR.rgb * baked;
}
