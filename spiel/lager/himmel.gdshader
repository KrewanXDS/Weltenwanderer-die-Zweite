shader_type sky;
// Nachthimmel mit Sternen, Wolken und einem Rest Licht am Horizont.
uniform sampler2D rauschen : filter_linear_mipmap, repeat_enable;

float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	vec3 c = mix(vec3(0.045, 0.115, 0.14), vec3(0.012, 0.038, 0.058), smoothstep(0.0, 0.24, y));
	c = mix(c, vec3(0.003, 0.010, 0.020), smoothstep(0.2, 0.8, y));
	if (!AT_CUBEMAP_PASS) {
		vec2 g = vec2(atan(d.x, -d.z), d.y) * 170.0;
		float n = h1(floor(g));
		c += vec3(0.8, 0.9, 1.0) * 1.3 * step(0.985, n) * smoothstep(0.22, 0.03, length(fract(g) - 0.5)) * fract(n * 911.0) * smoothstep(0.04, 0.25, y);
	}
	vec2 q = d.xz / (y + 0.12);
	float w = smoothstep(0.42, 0.75, texture(rauschen, q * vec2(0.035, 0.09) + TIME * 0.0006).r);
	c = mix(c, vec3(0.022, 0.042, 0.055), w * 0.55 * smoothstep(0.02, 0.12, y));
	COLOR = c * 0.5;
}
