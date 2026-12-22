shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
// Every model. Flat facets, one tone each. COLOR = paint (stored as its square root), COLOR.a * 2 = glow.
// UV.x: 0 matte, up to 1 = polished; below 0 = ink outline, UV.y is then its thickness. UV.y on the model itself = how much it sways.
// INSTANCE_CUSTOM (only for groups of plants, crystals...) = the cave light at that spot.
uniform vec3 key_color = vec3(1.0, 0.86, 0.66);
uniform vec3 shade_color = vec3(0.36, 0.30, 0.42);
uniform float flash = 0.0;
varying flat vec4 spot;
varying float shine;
varying float soft;

void vertex() {
	COLOR.rgb *= COLOR.rgb;
	shine = UV.x;
	soft = UV2.x;   // 1 = smooth gradients instead of tone steps
	spot = INSTANCE_CUSTOM;
	if (UV.x < -0.5) {   // outlines keep about the same thickness on screen
		float d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		float big = max(length(MODEL_MATRIX[0].xyz), 0.05);
		VERTEX += NORMAL * UV.y * clamp(0.32 + 0.20 * d, 0.42, 1.9) / pow(big, big > 1.0 ? 0.75 : 0.35);
	} else if (UV.y > 0.0) {
		vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.x += UV.y * sin(TIME * 1.7 + at.x * 1.3 + at.z * 0.9);
		VERTEX.z += UV.y * 0.7 * cos(TIME * 1.3 + at.x * 0.8 - at.z * 1.1);
	}
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (shine < -0.5) {
		ALBEDO = vec3(0.0);
		EMISSION = mix(COLOR.rgb, vec3(1.0), flash);
	} else {
		vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
		float d = dot(wn, vec3(0.36, 0.82, 0.44)) * 0.5 + 0.5;
		d = mix(d, clamp(dot(n, vec3(-0.46, 0.62, 0.63)) * 0.75 + 0.20, 0.0, 1.0), 0.42 * (1.0 - soft));   // facets stay readable from every side
		float t = mix(d, floor(d * 5.0 + 0.5) * 0.2, 0.6 * (1.0 - soft));
		vec3 lit = spot.a > 0.5 ? spot.rgb * mix(0.46, 1.16, t) : mix(shade_color, key_color, t);
		float side = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
		vec3 h = normalize(VIEW + (VIEW_MATRIX * vec4(0.36, 0.82, 0.44, 0.0)).xyz);
		vec3 e = COLOR.rgb * (lit + COLOR.a * 2.0);
		e += shine * lit * (0.34 * smoothstep(0.90, 0.93, dot(n, h)) + COLOR.rgb * 0.30 * smoothstep(0.55, 0.75, side));
		ALBEDO = COLOR.rgb * 0.6;   // your headlamp only helps, it must not wash out the facets
		EMISSION = mix(e, vec3(1.0), flash);
	}
	ROUGHNESS = 1.0;
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	DIFFUSE_LIGHT += smoothstep(0.0, 0.9, d) * LIGHT_COLOR / PI;
}
