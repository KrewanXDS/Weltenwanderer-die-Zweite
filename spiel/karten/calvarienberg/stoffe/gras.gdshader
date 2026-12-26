shader_type spatial;
// Echte Halme rund um die Kamera, nach src/world/gras.js. gras.gd verteilt die Rasenstücke.
// Eckpunkt: x, z = Wurzel im Stück (m), y = Rang beim Ausdünnen. UV = Seite, Höhe im Halm. Farbe = vier Zufallswerte.
render_mode cull_disabled, shadows_disabled, diffuse_lambert, skip_vertex_transform;
#include "rauschen.gdshaderinc"
#include "licht.gdshaderinc"
#include "hoehe.gdshaderinc"

uniform sampler2D farbe : filter_linear, repeat_disable;
uniform sampler2D arten : filter_linear, repeat_disable;
uniform vec3 mitte;
uniform float weite = 60.0;

varying vec3 v_farbe;
varying float v_h;
varying vec3 v_welt;

void vertex() {
	vec2 ort = VERTEX.xz + MODEL_MATRIX[3].xz;
	vec4 zufall = COLOR;
	float t = UV.y;
	vec2 uv = clamp(ort / 400.0 + 0.5, vec2(0.001), vec2(0.999));
	float wuchs = texture(arten, uv).a;
	vec3 ton = texture(farbe, uv).rgb;
	ton *= ton;
	float weg = distance(ort, mitte.xz);
	float fleck = wn(ort * 0.33 + 40.0);
	float gross = wn(ort * 0.07 + 9.0);
	float da = min(1.0, pow(3.2 / max(weg, 0.01), 1.55));
	float an = step(fract(zufall.a * 7.13 + zufall.g * 3.7), wuchs * (0.55 + 0.9 * fleck) * 1.6);
	an *= smoothstep(da, da * 0.72, VERTEX.y) * smoothstep(weite, weite * 0.72, weg);
	float aehre = step(0.978, zufall.a) * step(0.35, gross);
	float lang = (0.05 + 0.11 * zufall.g + 0.24 * fleck * fleck * (0.5 + 0.5 * zufall.b) + 0.12 * gross * gross) * mix(0.45, 1.0, wuchs) * an * (1.0 + aehre * 0.9);
	float winkel = zufall.r * 6.283;
	vec2 ri = vec2(cos(winkel), sin(winkel));
	vec2 quer = vec2(-ri.y, ri.x);
	float bieg = lang * (0.25 + 0.75 * zufall.b) * (1.0 - aehre * 0.6);
	float breit = (0.0022 + 0.0026 * zufall.g) * (1.0 + weg * 0.16) * (1.0 - t * 0.72) * step(0.001, an);
	breit *= aehre > 0.5 ? (t > 0.6 ? 1.2 : 0.45) : 1.0;
	float wind = sin(TIME * 1.7 + ort.x * 0.35 + ort.y * 0.27) * 0.5 + sin(TIME * 4.3 + ort.x * 1.7 + zufall.g * 6.0) * 0.2;
	float unten = bodenhoehe(ort);
	vec2 aus = ri * bieg * t * t + vec2(0.8, 0.55) * (wind + 0.3) * t * t * lang * 0.45;
	vec2 fuss = ort - mitte.xz;
	float tritt = smoothstep(0.55, 0.12, length(fuss)) * step(abs(mitte.y - unten - 1.0), 1.2);
	v_welt = vec3(ort.x, unten - 0.012, ort.y);
	v_welt.xz += aus + quer * UV.x * breit + normalize(fuss + 0.001) * tritt * t * 0.12;
	v_welt.y += lang * t * (1.0 - 0.22 * t * zufall.b) * (1.0 - tritt * 0.8);
	vec3 grund = ton * mix(vec3(1.04, 1.0, 0.80), vec3(0.80, 1.0, 0.80), wn(ort * 0.045));
	vec3 trocken = vec3(0.33, 0.275, 0.15);
	v_farbe = mix(grund * (0.78 + 0.5 * zufall.g), trocken * (0.7 + 0.5 * zufall.g), max(smoothstep(0.84, 0.98, zufall.b + gross * 0.12 - 0.06) * 0.7, aehre * 0.8));
	v_farbe = mix(v_farbe, grund, smoothstep(12.0, 45.0, weg) * 0.85) * mix(0.92, 1.18, wn(ort * 0.31 + 7.0));
	v_farbe = mix(vec3(dot(v_farbe, vec3(0.3, 0.6, 0.1))), v_farbe, 0.78) * 0.76;
	v_h = mix(t, 0.72, smoothstep(8.0, 45.0, weg));
	vec3 n = normalize(vec3(ri.x * -0.38 * (0.4 + t), 1.0, ri.y * -0.38 * (0.4 + t)) + vec3(quer.x, 0.0, quer.y) * UV.x * 0.3);
	VERTEX = (VIEW_MATRIX * vec4(v_welt, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}

void fragment() {
	ALBEDO = v_farbe * mix(0.26, 1.34, v_h);
	ROUGHNESS = 0.62;
	SPECULAR = 0.18 * v_h;
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	if (NORMAL.y < 0.0) {
		NORMAL = -NORMAL;
	}
	BACKLIGHT = ALBEDO * vec3(0.9, 1.0, 0.6) * 0.2 * v_h;
	IRRADIANCE = vec4(licht_im_raum(v_welt, vec3(0.0, 1.0, 0.0), false), 1.0);
	RADIANCE = vec4(0.0, 0.0, 0.0, 0.8);
}
