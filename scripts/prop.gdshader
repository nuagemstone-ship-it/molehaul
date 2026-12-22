shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Everything that isn't cave or water. Vertex colour = paint colour, its alpha = glow.
// UV.x: 0 matte, up to 1 = shiny metal or crystal, below 0 = ink outline.
uniform sampler2D paint : filter_linear_mipmap, repeat_enable;
uniform vec3 key_color = vec3(1.0, 0.86, 0.66);
uniform vec3 shade_color = vec3(0.36, 0.30, 0.42);
varying vec3 lp;
varying float shine;

void vertex() {
	lp = VERTEX;
	shine = UV.x;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (shine < -0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = COLOR.rgb * (shade_color + 0.25 * key_color);
	} else {
		vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
		vec3 p = texture(paint, lp.xy * 1.3 + lp.zz * vec2(0.9, 0.7)).rgb;
		vec3 col = COLOR.rgb * (0.84 + 0.30 * p.r) * mix(0.80, 1.04, p.g);
		float d = dot(wn, vec3(0.37, 0.80, 0.47)) * 0.5 + 0.5 + (p.b - 0.5) * 0.10;
		vec3 lit = mix(shade_color, key_color, 0.30 * smoothstep(0.26, 0.31, d) + 0.34 * smoothstep(0.50, 0.55, d) + 0.36 * smoothstep(0.76, 0.81, d));
		float facing = clamp(dot(n, VIEW), 0.0, 1.0);
		vec3 e = col * lit + COLOR.rgb * COLOR.a * (0.85 + 0.30 * p.r);
		vec3 h = normalize(VIEW + (VIEW_MATRIX * vec4(0.37, 0.80, 0.47, 0.0)).xyz);
		e += shine * (key_color * 0.75 * smoothstep(0.90, 0.93, dot(n, h)) + COLOR.rgb * 0.5 * smoothstep(0.55, 0.80, 1.0 - facing));
		e += col * key_color * 0.16 * smoothstep(0.68, 0.76, 1.0 - facing);
		ALBEDO = col;
		EMISSION = e;
	}
	ROUGHNESS = 1.0;
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	DIFFUSE_LIGHT += smoothstep(0.0, 0.9, d) * LIGHT_COLOR / PI;
}
