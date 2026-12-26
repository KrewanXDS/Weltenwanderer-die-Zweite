shader_type spatial;
// Gelände: Wiese, Erde, Sand und Fels ineinander verzahnt, auf Wegen flache Pfützen. Nach src/world/terrain.js.
#include "rauschen.gdshaderinc"
#include "licht.gdshaderinc"

uniform sampler2D farbe : filter_linear, repeat_disable; // Wurzel der Grundfarbe
uniform sampler2D arten : filter_linear, repeat_disable; // Weg, Sand, Fels, Graswuchs
uniform sampler2D gras_bild : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gras_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D erde_bild : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D erde_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_bild : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fels_bild : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fels_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 gras_mittel;
uniform vec4 erde_mittel;
uniform vec4 sand_mittel;
uniform vec4 fels_mittel;

varying vec3 v_welt;
varying vec3 v_n;

float wolke(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * wn(p);
		p = p * 2.07 + 17.1;
		a *= 0.5;
	}
	return s / 0.9375;
}

// Eine Bodenart zumischen. Nahe und weite Kacheln überlagern sich, damit sich nichts sichtbar wiederholt.
void mische(sampler2D bild, sampler2D relief, vec4 mittel, float g, vec2 p, float nah, vec3 basis, float kontrast, inout vec3 f, inout float ro, inout vec2 nn, inout float ges) {
	vec2 q = p.yx * 0.137 + 0.3;
	vec3 b = texture(bild, q).rgb / mittel.rgb;
	vec3 u = texture(relief, q).rgb;
	vec3 a = texture(bild, p).rgb / mittel.rgb;
	vec3 t = texture(relief, p).rgb;
	vec2 n = (u.yx * 2.0 - 1.0) * 0.4 + (t.xy * 2.0 - 1.0) * nah;
	vec3 c = mix(mix(vec3(1.0), b, 0.6), a * mix(vec3(1.0), b, 0.35), nah);
	float h = dot(c, vec3(0.33));
	float w = pow(g, 1.6) * (0.12 + h * h);
	f += basis * mix(vec3(1.0), c, kontrast) * w;
	ro += mix(u.b, t.b, nah) * w;
	nn += n * w;
	ges += w;
}

void vertex() {
	v_welt = VERTEX;
	v_n = NORMAL;
}

void fragment() {
	vec3 gn = normalize(v_n);
	vec3 ton = texture(farbe, UV).rgb;
	ton *= ton;
	vec4 art = texture(arten, UV);
	vec2 p = v_welt.xz;
	float weg = length(VERTEX);
	float gross = wolke(p * 0.045);
	float mittelgross = wolke(p * 0.31 + 7.0);
	float nah = 1.0 - smoothstep(10.0, 60.0, weg);
	float weit = smoothstep(25.0, 120.0, weg);
	float horst = wolke(p * 0.11 + 3.0);
	float busch = wn(p * 0.23 + wn(p * 0.09) * 3.0);
	float hang = smoothstep(0.95, 0.80, gn.y);
	float wegmitte = smoothstep(0.5, 0.95, art.x);
	float a_weg = smoothstep(0.22, 0.66, art.x + (mittelgross - 0.5) * 0.6);
	float a_sand = smoothstep(0.25, 0.75, art.y + (mittelgross - 0.5) * 0.5);
	float a_fels = smoothstep(0.3, 0.62, art.z + hang * smoothstep(0.42, 0.75, horst * 0.6 + busch * 0.4) * 0.55 + (gross - 0.5) * 0.35);
	float rest = 1.0 - a_fels;
	float g_sand = a_sand * rest;
	rest -= g_sand;
	float g_erde = a_weg * rest;
	float g_gras = rest - g_erde;

	vec3 f = vec3(0.0);
	float ro = 0.0;
	float ges = 0.0;
	vec2 nn = vec2(0.0);
	vec2 q = p * 0.42;
	float grau = dot(ton, vec3(0.333));
	vec3 wiese = ton * mix(vec3(1.03, 1.0, 0.80), vec3(0.82, 1.0, 0.82), gross) * mix(0.80, 1.22, mittelgross) * 0.78;
	wiese *= (1.0 - weit * 0.5 * smoothstep(0.46, 0.70, horst)) * (1.0 - weit * 0.5 * smoothstep(0.55, 0.85, busch)) * (1.0 - hang * 0.22);
	if (g_gras > 0.015) {
		mische(gras_bild, gras_relief, gras_mittel, g_gras, q * 0.9, nah, wiese, 0.62, f, ro, nn, ges);
	}
	if (g_erde > 0.015) {
		vec3 erde = erde_mittel.rgb * mix(vec3(1.0), ton / max(grau, 0.02) * 0.9, 0.5) * mix(1.0, clamp(grau / 0.082, 0.8, 1.7), 0.6) * vec3(0.94, 0.99, 1.0);
		mische(erde_bild, erde_relief, erde_mittel, g_erde, q * 0.8, nah, erde, 0.75, f, ro, nn, ges);
	}
	if (g_sand > 0.015) {
		mische(sand_bild, sand_relief, sand_mittel, g_sand, q * 0.7, nah, mix(sand_mittel.rgb, ton, 0.55), 0.8, f, ro, nn, ges);
	}
	if (a_fels > 0.015) {
		vec2 fp = gn.y > 0.6 ? p : (abs(gn.x) > abs(gn.z) ? v_welt.zy : v_welt.xy);
		mische(fels_bild, fels_relief, fels_mittel, a_fels, fp * 0.17, nah, mix(fels_mittel.rgb, ton, 0.5) * 0.8, 0.9, f, ro, nn, ges);
	}
	f /= ges;
	ro /= ges;
	nn /= ges;
	f *= mix(0.86, 1.14, gross);

	// Pfützen nur in Mulden flacher Wege, darum ein nasser Saum. Am Ufer ist der Boden feucht.
	float flach = smoothstep(0.985, 0.997, gn.y);
	float mulde = wolke(p * vec2(0.17, 0.20) + 31.0) - (1.0 - wegmitte) * 0.22;
	float pfuetze = smoothstep(0.63, 0.63 + max(fwidth(mulde) * 1.2, 0.006), mulde) * flach * step(0.001, wegmitte);
	float nass = max(smoothstep(0.50, 0.63, mulde) * flach * g_erde, pfuetze);
	nass = max(nass, (1.0 - smoothstep(0.10, 0.65, v_welt.y + (mittelgross - 0.5) * 0.35)) * (1.0 - a_fels));
	f *= mix(1.0, 0.48, nass);
	ro = mix(ro, 0.30, nass * 0.85);
	f = mix(f, f * vec3(0.62, 0.58, 0.50) * mix(1.0, 0.45, smoothstep(0.63, 0.70, mulde)), pfuetze);
	ro = mix(ro, 0.05, pfuetze);
	nn *= (1.0 - pfuetze) * (1.0 - nass * 0.55);

	vec3 n = normalize(mix(gn, vec3(0.0, 1.0, 0.0), pfuetze) + vec3(nn.x, 0.0, nn.y) * 0.85);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = f;
	ROUGHNESS = ro;
	SPECULAR = mix(0.2, 0.3, pfuetze);
	IRRADIANCE = vec4(licht_im_raum(v_welt, n, false), 1.0);
	// Flach gesehen spiegelt eine Pfütze Hecken und Hang, nicht den hellen Himmel
	RADIANCE = vec4(vec3(0.13, 0.15, 0.17), pfuetze * 0.85);
}
