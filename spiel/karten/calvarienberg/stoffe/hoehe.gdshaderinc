// Höhe des Geländes auf genau den Dreiecken, die auch gezeichnet werden.
uniform sampler2D hoehe : filter_nearest, repeat_disable;

float punkthoehe(ivec2 i) {
	vec2 h = texelFetch(hoehe, clamp(i, ivec2(0), ivec2(1024)), 0).rg * 255.0;
	return (h.x * 256.0 + h.y) / 800.0 - 10.0;
}

float bodenhoehe(vec2 p) {
	vec2 g = (p / 400.0 + 0.5) * 1024.0;
	ivec2 i = ivec2(floor(g));
	vec2 f = g - floor(g);
	float a = punkthoehe(i);
	float b = punkthoehe(i + ivec2(0, 1));
	float c = punkthoehe(i + ivec2(1, 1));
	float d = punkthoehe(i + ivec2(1, 0));
	return f.x + f.y < 1.0 ? a + (d - a) * f.x + (b - a) * f.y : c + (b - c) * (1.0 - f.x) + (d - c) * (1.0 - f.y);
}
