shader_type spatial;
// Portal: leuchtender Ring mit wirbelndem Spiegel, darin das Bild der gewählten Karte.
// Nach src/game/portal.js aus dem alten Weltenwanderer (MIT).
render_mode unshaded, cull_disabled, depth_draw_never, blend_premul_alpha, shadows_disabled, fog_disabled;

uniform sampler2D bild : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 farbe : source_color = vec3(0.435, 0.878, 0.812);
uniform float offen : hint_range(0.0, 1.0) = 1.0;
uniform float hell = 1.0;
uniform vec2 groesse = vec2(4.2, 4.6);
// Die Fläche ist größer als der Ring, damit der Schein ausläuft.
const float RAND = 1.42;

varying vec3 blick;

float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return vn(p) * 0.5 + vn(p * 2.03 + 7.1) * 0.27 + vn(p * 4.1 + 3.7) * 0.15;
}

void vertex() {
	blick = normalize((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
}

void fragment() {
	vec2 q = (UV - 0.5) * vec2(2.0, -2.0) * RAND;
	float zeit = mod(TIME, 3600.0);
	float a = atan(q.x, q.y);
	float r = length(q);
	float o = max(offen, 0.001);
	// Rauschen auf dem Kreis, sonst sieht man die Naht
	vec2 kreis = vec2(cos(a), sin(a));
	float w = fbm(kreis * 2.2 + vec2(zeit * 0.35, -zeit * 0.22)) - 0.46;
	float zack = fbm(kreis * 5.5 - vec2(zeit * 0.9, zeit * 0.4)) - 0.46;
	float d = r - o * (1.0 + w * 0.10 + zack * 0.035);
	float innen = smoothstep(0.02, -0.03, d);
	// Wirbel, der nach innen läuft
	float s = a + 2.6 / (r + 0.45) - zeit * 0.35;
	vec2 z = vec2(cos(s), sin(s)) * r * 1.7;
	float wi = fbm(z + vec2(zeit * 0.10, 0.0));
	float wj = fbm(z * 2.3 - vec2(0.0, zeit * 0.16) + wi * 1.6);
	// Blick auf die Karte, am Rand vom Wirbel verzogen
	float seiten = float(textureSize(bild, 0).x) / float(textureSize(bild, 0).y);
	float rand = smoothstep(0.35, 1.0, r / o);
	vec2 v = q * 0.5 * vec2(groesse.x / groesse.y / seiten, 1.0) + blick.xy * vec2(0.16, 0.10);
	v += (vec2(wi, wj) - 0.4) * 0.11 * rand;
	v = clamp(v * vec2(0.92, -0.92) + 0.5, 0.01, 0.99);
	vec3 c = texture(bild, v).rgb * 1.15;
	c = mix(c, c + farbe * 0.10 * wj, smoothstep(0.55, 1.02, r / o) * 0.85);
	c += farbe * pow(max(wj - 0.42, 0.0), 2.0) * 1.4 * rand;
	float ring = exp(-abs(d) * 62.0) * (1.0 + zack * 2.2);
	float hof = exp(-max(d, 0.0) * 7.5) * 0.30 * step(-0.02, d);
	float saum = exp(d * 9.0) * 0.75 * innen;
	float strahl = pow(max(fbm(kreis * 7.0 + zeit * 0.12) - 0.28, 0.0) * 1.9, 2.0) * exp(-max(d, 0.0) * 5.0) * step(0.0, d) * 0.5;
	vec3 licht = (farbe * 3.2 + 1.1) * ring * 2.0 + farbe * (saum * (0.5 + wj) + hof + strahl);
	float kante = smoothstep(RAND, 1.12, max(abs(q.x), abs(q.y)));
	float auf = smoothstep(0.0, 0.12, offen);
	ALBEDO = (c * innen + licht * hell * kante) * auf;
	ALPHA = innen * auf;
}
