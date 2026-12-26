shader_type sky;
// Rundbild mit Wolken und Hügeln, gerechnet vom alten Weltenwanderer (werkzeuge/alte_karte). Gespeichert ist die
// Wurzel aus Helligkeit / 4, die Höhe über dem Horizont steht ebenfalls als Wurzel darin.
uniform sampler2D rundbild : filter_linear, repeat_enable;
uniform vec3 boden : source_color = vec3(0.2, 0.24, 0.13);
uniform float hell = 1.0;

void sky() {
	vec2 uv = vec2(atan(EYEDIR.z, EYEDIR.x) / TAU + 0.5, 1.0 - sqrt(asin(clamp(EYEDIR.y, 0.0, 1.0)) / (PI * 0.5)));
	vec3 c = textureLod(rundbild, vec2(uv.x, min(uv.y, 0.9985)), 0.0).rgb;
	c = c * c * 4.0;
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS) {
		c += LIGHT0_COLOR * 40.0 * smoothstep(0.99994, 0.99998, dot(EYEDIR, LIGHT0_DIRECTION));
	}
	c = mix(c, boden, smoothstep(0.0, -0.12, EYEDIR.y));
	COLOR = c * hell;
}
