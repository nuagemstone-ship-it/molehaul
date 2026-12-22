shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Painted, cel-shaded rock. Lantern light is baked into UV (r, g) and UV2.x (b) by tools/cavegen.py;
// UV2.y says how soft the ground is (0 rock, 1 soil, moss or sand).
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
varying vec3 baked;
varying vec3 wp;
varying vec3 wn;
varying float soft;

float band(float a, float b, float v) { return smoothstep(a, b, v); }

void vertex() {
	baked = vec3(UV, UV2.x);
	soft = UV2.y;
	wp = VERTEX;
	wn = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(wn), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 p = texture(paint, wp.zy * 0.21).rgb * w.x + texture(paint, wp.xz * 0.21).rgb * w.y + texture(paint, wp.xy * 0.21).rgb * w.z;
	float blotch = p.r - 0.5;
	vec3 col = COLOR.rgb * (1.0 + blotch * 0.55);
	col += vec3(0.07, 0.0, -0.05) * blotch;                       // warm and cool brush patches
	col *= mix(mix(0.60, 1.05, p.g), mix(0.84, 1.03, p.g), soft); // cracks, softer on the ground
	col *= 0.90 + 0.20 * p.b;                                      // grain
	float l = max(max(baked.r, baked.g), baked.b);
	vec3 tint = baked / max(l, 0.001);
	float v = l + (p.b - 0.5) * 0.16 + blotch * 0.12;             // hand-painted band edges
	float tone = 0.30 + 0.22 * band(0.24, 0.30, v) + 0.28 * band(0.46, 0.54, v) + 0.34 * band(0.80, 0.90, v) + 0.26 * band(1.18, 1.30, v);
	vec3 shade = mix(vec3(0.74, 0.76, 1.12), vec3(1.0), band(0.25, 0.75, v));   // shadows lean blue
	ALBEDO = col;
	ROUGHNESS = 1.0;
	EMISSION = col * tint * tone * shade;
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	DIFFUSE_LIGHT += band(0.0, 0.9, d) * LIGHT_COLOR / PI;
}
