shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Cel-shaded rock. tools/cavegen.py gives every facet one flat colour (COLOR) and one tone of baked light (UV + UV2.x),
// so light and shadow always follow the shapes. Only a calm brush texture is added here.
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
varying vec3 baked;
varying vec3 wp;
varying flat vec3 wn;

void vertex() {
	COLOR.rgb *= COLOR.rgb;
	baked = vec3(UV, UV2.x);
	wp = VERTEX;
	wn = NORMAL;
}

void fragment() {
	vec3 w = abs(wn);
	vec2 uv = w.y > max(w.x, w.z) ? wp.xz : (w.x > w.z ? wp.zy : wp.xy);
	vec3 p = texture(paint, uv * 0.15).rgb;
	float b = 1.0 + (p.r - 0.5) * 0.20 + (p.g - 0.5) * 0.07;
	ALBEDO = COLOR.rgb * b;
	EMISSION = baked * b;
	ROUGHNESS = 1.0;
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	DIFFUSE_LIGHT += smoothstep(0.0, 0.9, d) * LIGHT_COLOR / PI;
}
