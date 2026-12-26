// Oberflächen der Gebäude und Dinge. Übertragen aus src/world/detail.js im alten Weltenwanderer:
// eine Kacheltextur für das Feine, dazu gerechnete Fugen, Bretter, Flecken und Laufspuren.
// Jeder Stoff ist eine kleine Datei, die ein WETTER_… festlegt und diese hier einbindet.
// Was die Eckpunkte tragen, steht in modelle/skripte/calvarienberg.py.
#include "rauschen.gdshaderinc"
#include "licht.gdshaderinc"

uniform sampler2D bild : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// xy = Normale, z = Rauheit
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
// Mittelwert des Bildes (linear) und der Rauheit: Die Textur ändert den Farbton nicht, nur das Muster.
uniform vec4 mittel = vec4(0.2, 0.2, 0.2, 0.8);
uniform vec2 kachel = vec2(1.0);
uniform float staerke = 1.0;
uniform float bildanteil = 1.0;
uniform float rauheit = 0.85;
uniform float metall = 0.0;
uniform float kanten = 0.0;

varying vec3 v_ort;
varying vec3 v_n;
varying vec3 v_welt;
varying vec3 v_welt_n;
varying flat int v_kennung;
varying flat float v_objekt;

void vertex() {
	v_ort = VERTEX;
	v_n = NORMAL;
	v_welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_welt_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_kennung = int(round(COLOR.a * 255.0));
	v_objekt = fract(sin(dot(floor(MODEL_MATRIX[3].xz * 3.0), vec2(12.99, 78.23))) * 437.58);
}

vec2 brett(vec2 m) {
	float b = floor(m.x / 0.165);
	return vec2(b, (m.x - b * 0.165) / 0.165);
}

void fragment() {
	bool innen = v_kennung >= 128;
	float wi = innen ? 0.76 : 0.0;
	bool gefugt = (v_kennung & 64) != 0;
	bool hirnholz = (v_kennung & 32) != 0;
	float zufall = float(v_kennung & 31) / 31.0;
	float fern = length(VERTEX);
	vec3 n0 = NORMAL;
	vec3 f = COLOR.rgb * COLOR.rgb;
	float hub = 0.0;
	float rost = 0.0;
	float rest = 1.0;
	float rau_mit = 1.0;

	// Ableitungen für Normalen aus Flächenkoordinaten
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, n0);
	vec3 r2 = cross(n0, px);
	float det = dot(px, r1);
	float seite = sign(det);

#ifdef DREIACHSIG
	vec3 p3 = (v_ort + v_objekt * 7.0) * kachel.x;
	vec3 w3 = pow(abs(v_n), vec3(5.0));
	w3 /= w3.x + w3.y + w3.z;
	vec3 rx = texture(relief, p3.zy).rgb;
	vec3 ry = texture(relief, p3.xz).rgb;
	vec3 rz = texture(relief, p3.xy).rgb;
	vec3 b3 = texture(bild, p3.zy).rgb * w3.x + texture(bild, p3.xz).rgb * w3.y + texture(bild, p3.xy).rgb * w3.z;
	f *= mix(vec3(1.0), b3 / mittel.rgb, bildanteil);
	rau_mit = (rx.b * w3.x + ry.b * w3.y + rz.b * w3.z) / mittel.a;
	vec3 d3 = w3.x * vec3(0.0, rx.y * 2.0 - 1.0, rx.x * 2.0 - 1.0) + w3.y * vec3(ry.x * 2.0 - 1.0, 0.0, ry.y * 2.0 - 1.0) + w3.z * vec3(rz.xy * 2.0 - 1.0, 0.0);
	vec3 n = normalize(n0 + normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * d3 + vec3(1e-5)) * length(d3) * staerke);
#else
	vec2 wu = UV;
	vec2 tu = wu * kachel + v_objekt * vec2(3.7, 1.9);
#ifdef WETTER_HOLZ
	if (gefugt) {
		float b = brett(wu).x;
		tu += vec2(wh(vec2(b, 3.0)) * 5.0, wh(vec2(b, zufall * 50.0)) * 7.0);
	}
#endif
	vec2 dx = dFdx(wu) * kachel;
	vec2 dy = dFdy(wu) * kachel;
	vec3 t = textureGrad(relief, tu, dx, dy).rgb;
	f *= mix(vec3(1.0), textureGrad(bild, tu, dx, dy).rgb / mittel.rgb, bildanteil);
	rau_mit = t.b / mittel.a;

	// Flecken über alle Flächen hinweg: wg groß, wk klein, wl Laufspuren, wu2 Spritzwasser am Fuß
	vec2 ws = vec2(dot(v_ort, vec3(0.720, 0.072, -0.690)), dot(v_ort, vec3(-0.380, 0.862, -0.336))) + v_objekt * 31.0;
	float wg = wf(ws * 0.62);
	float wk = wf(ws * 2.7 + 5.0);
	float oben = smoothstep(0.3, 0.8, v_n.y);
	float wu2 = smoothstep(1.05, 0.0, v_ort.y + (wk - 0.5) * 1.1) * (1.0 - wi);
	float wl = smoothstep(0.45, 0.85, wn(vec2(wu.x * 3.3 + wk * 0.6, wu.y * 0.24 + 3.0))) * (1.0 - oben) * (1.0 - wi * 0.7);

#ifdef WETTER_SAUBER
	f *= mix(0.86, 1.05, wg) * mix(0.94, 1.03, wk) * mix(1.0, 0.80, wu2 * 0.7) * mix(1.0, 0.88, wl * 0.5);
#endif
#ifdef WETTER_STOFF
	f *= mix(0.62, 1.12, wg) * mix(0.80, 1.08, wk) * mix(1.0, 0.6, wu2 * 0.8);
#endif
#ifdef WETTER_BETON
	float riss = smoothstep(0.008, 0.001, abs(wf(wu * 0.8 + 11.0) - 0.5)) * smoothstep(0.5, 0.65, wk);
	f *= mix(1.0, 0.55, wl * 0.8) * mix(0.75, 1.15, wg) * (1.0 - riss * 0.6);
	f = mix(f, vec3(0.20, 0.10, 0.05), smoothstep(0.66, 0.8, wn(vec2(wu.x * 2.3 + 5.0, wu.y * 0.3))) * 0.3);
	f *= mix(1.0, 0.62, wu2);
	hub = -riss * 0.006;
#endif
#ifdef WETTER_HOLZ
	if (gefugt) {
		vec2 bz = brett(wu);
		float bh = wh(vec2(bz.x, zufall * 91.0));
		float spalt = smoothstep(0.0, 0.035, bz.y) * smoothstep(1.0, 0.965, bz.y);
		f *= mix(0.68, 1.18, bh) * mix(0.16, 1.0, spalt);
		hub = -(1.0 - spalt) * 0.010 + bh * 0.002;
	}
	if (hirnholz) {
		float ring = length(wu) + 0.012 * wn(wu * 18.0);
		f *= 0.62 + 0.30 * sin(ring * 300.0) * smoothstep(0.0, 0.03, ring) * exp(-fern * 0.25) + 0.2 * wk;
	}
	f = mix(f, dot(f, vec3(0.3, 0.6, 0.1)) * vec3(1.10, 1.02, 0.91), (0.12 + 0.45 * wg) * (1.0 - wi * 0.5));
	f *= mix(1.08, 0.66, wl * 0.6) * mix(0.72, 1.12, wk) * mix(1.0, 0.55, wu2 * 0.8);
	f = mix(f, vec3(0.055, 0.065, 0.028), smoothstep(0.62, 0.8, wg) * max(oben, wu2) * 0.5);
#endif
#ifdef WETTER_STEIN
	if (gefugt) {
		// Bruchsteinmauer mit Schichten von 27 cm
		float welle = 0.12 * wn(vec2(wu.x * 0.9, 7.0));
		float zr = floor(wu.y / 0.27 + welle);
		float zy = wu.y / 0.27 + welle - zr;
		float zb = 0.36 + 0.22 * wh(vec2(zr, 5.0));
		float zx = wu.x / zb + wh(vec2(zr, 9.0)) * 7.0;
		float zi = floor(zx);
		float zq = wh(vec2(zi, zr));
		vec2 zd = vec2(min(zx - zi, 1.0 - zx + zi) * zb, min(zy, 1.0 - zy) * 0.27) + (wn(wu * 14.0) - 0.5) * 0.012;
		float stein = smoothstep(0.004, 0.020, min(zd.x, zd.y));
		f *= mix(0.70, 1.18, zq) * mix(vec3(1.0), vec3(1.06, 0.99, 0.90), wh(vec2(zr, zi)));
		f = mix(f * 0.45, f, stein);
		hub = stein * 0.016 + zq * 0.004;
	}
	f *= mix(1.05, 0.62, wl * 0.6) * mix(0.70, 1.15, wk) * mix(1.0, 0.62, wu2);
	f = mix(f, vec3(0.070, 0.078, 0.040) * (0.7 + 0.6 * wk), smoothstep(0.54, 0.76, wg + 0.12 * (wf(wu * 7.0) - 0.5)) * (0.12 + 0.5 * oben + 0.3 * wu2));
#endif
#ifdef WETTER_DACH
	f *= mix(0.66, 1.22, zufall) * mix(0.62, 1.12, wk);
	float moos = smoothstep(0.54, 0.70, wg + (zufall - 0.5) * 0.12);
	f = mix(f, mix(vec3(0.070, 0.076, 0.040), vec3(0.115, 0.11, 0.085), wk), moos * 0.65);
	f = mix(f, vec3(0.30, 0.29, 0.25), smoothstep(0.70, 0.78, wf(wu * 5.0 + 4.0)) * 0.35);
#endif
#ifdef WETTER_KLINKER
	float kn = exp(-fern * 0.045);
	vec2 kb = vec2(abs(v_n.x) > 0.5 ? v_ort.z : v_ort.x, v_ort.y) / vec2(0.225, 0.075);
	kb.x += 0.5 * mod(floor(kb.y), 2.0);
	vec2 kf = fract(kb);
	vec2 ki = mod(floor(kb), 512.0);
	float ku = mix(0.86, smoothstep(0.0, 0.05, min(kf.x, 1.0 - kf.x)) * smoothstep(0.0, 0.14, min(kf.y, 1.0 - kf.y)), kn);
	vec3 kt = v_objekt < 0.24 ? vec3(1.0) : v_objekt < 0.42 ? vec3(1.12, 1.22, 1.12) : v_objekt < 0.58 ? vec3(0.66, 0.62, 0.66) : v_objekt < 0.74 ? vec3(1.32, 1.62, 1.62) : v_objekt < 0.88 ? vec3(0.92, 0.80, 0.76) : vec3(1.05, 1.30, 1.45);
	vec3 kc = f * kt * mix(1.0, mix(0.62, 1.32, wh(ki + floor(v_objekt * 90.0))), 0.25 + 0.75 * kn) * mix(vec3(1.0), vec3(1.0, 0.86, 0.80), wh(ki.yx) * kn);
	f = mix(vec3(0.225, 0.21, 0.185) * mix(0.7, 1.1, wk), kc, ku) * mix(1.05, 0.60, wl * 0.7) * mix(0.70, 1.12, wg) * mix(1.0, 0.58, wu2);
	hub = ku * 0.006 * kn;
#endif
#ifdef WETTER_MARMOR
	vec2 mp = oben > 0.5 ? v_ort.xz : wu;
	vec2 mf = fract(mp / 0.9);
	vec2 mi = mod(floor(mp / 0.9), 512.0);
	float fuge = smoothstep(0.0, 0.010, min(min(mf.x, 1.0 - mf.x), min(mf.y, 1.0 - mf.y)));
	float ader = abs(wf(mp * 0.9 + wh(mi) * 11.0) - 0.5 + (wn(mp * 6.0) - 0.5) * 0.05);
	f *= mix(0.90, 1.05, wh(mi + 3.0)) * mix(1.0, 0.72, smoothstep(0.035, 0.0, ader) * 0.6) * mix(0.93, 1.03, wk) * mix(1.0, mix(0.62, 1.0, fuge), exp(-fern * 0.06) * step(0.3, oben));
#endif
#ifdef WETTER_QUADER
	// Werkstein mit Fugen, im Raum des Hauses, damit sie über Ecken laufen
	float qn = exp(-fern * 0.03);
	vec2 qb = oben > 0.5 ? v_ort.xz / vec2(1.0, 0.62) : vec2((abs(v_n.x) > 0.5 ? v_ort.z : v_ort.x) / 1.15, v_ort.y / 0.46);
	qb.x += 0.5 * mod(floor(qb.y), 2.0);
	vec2 qf = fract(qb);
	vec2 qi = mod(floor(qb), 512.0);
	float qu = smoothstep(0.0, 0.020, min(qf.x, 1.0 - qf.x)) * smoothstep(0.0, 0.045, min(qf.y, 1.0 - qf.y));
	qu = mix(1.0, mix(0.93, qu, qn), max(oben, step(abs(v_n.y), 0.5)));
	f *= mix(0.86, 1.08, wh(qi + 5.0)) * mix(0.80, 1.06, wg) * mix(0.92, 1.05, wk) * mix(0.55, 1.0, qu) * mix(1.0, 0.74, wu2) * mix(1.0, 0.72, wl * 0.7);
	hub = (qu - 1.0) * 0.010 * qn;
#endif
#ifdef WETTER_PARKETT
	if (oben > 0.5) {
		vec2 pp = v_ort.xz / vec2(0.11, 0.95);
		pp.y += wh(vec2(floor(pp.x), 3.0));
		vec2 pf = fract(pp);
		float fuge = smoothstep(0.0, 0.05, min(pf.x, 1.0 - pf.x)) * smoothstep(0.0, 0.008, min(pf.y, 1.0 - pf.y));
		f *= mix(0.74, 1.16, wh(mod(floor(pp), 512.0))) * mix(1.0, mix(0.55, 1.0, fuge), exp(-fern * 0.09));
	}
	f *= mix(0.90, 1.05, wg);
#endif
#ifdef WETTER_LACK
	float staub = smoothstep(0.75, 0.05, v_ort.y + (wk - 0.5) * 0.35) * 0.55 + wl * 0.10;
	f = mix(f * mix(0.94, 1.04, wk), vec3(0.135, 0.115, 0.088), staub * 0.7);
	rest = 1.0 + staub * 1.1;
#endif
#ifdef WETTER_ANSTRICH
	float ab = smoothstep(0.70, 0.73, wf(wu * vec2(8.0, 1.9) + zufall * 40.0) + 0.16 * (wu2 - 0.3) + 0.12 * (wg - 0.5));
	f *= mix(0.80, 1.08, wk) * mix(1.0, 0.74, wl * 0.6) * mix(1.0, 0.66, wu2 * 0.8);
	f = mix(f, vec3(0.185, 0.145, 0.105) * mix(0.7, 1.2, wk), ab);
	rest = 1.0 + ab * 0.4;
	hub = -ab * 0.002;
#endif
#ifdef WETTER_ROST
	rost = smoothstep(0.40, 0.60, wk * 0.5 + wg * 0.42 + wu2 * 0.12 + (zufall - 0.5) * 0.2 + wl * 0.06);
	f = mix(f * mix(0.7, 1.0, wk), mix(vec3(0.055, 0.028, 0.017), vec3(0.135, 0.064, 0.032), wf(wu * 17.0)), rost);
#endif
#ifdef WETTER_GLAS
	// Dunkler Raum hinter der Scheibe, Staub
	vec3 vr = normalize(v_welt - CAMERA_POSITION_WORLD);
	vec2 rq = wu + vec2(dot(vr.xz, vec2(0.8, -0.6)), vr.y) * 1.6 / max(0.35, abs(dot(n0, VIEW)));
	float rm = (0.4 + 0.6 * wn(rq * 1.3 + zufall * 30.0)) * smoothstep(-1.2, 0.6, rq.y - wu.y + 0.3);
	f = mix(vec3(0.012, 0.012, 0.011), vec3(0.060, 0.055, 0.047), rm * rm);
	f = mix(f, vec3(0.20, 0.185, 0.155), (0.08 + 0.5 * wk * wk) * 0.4);
#endif
	f *= mix(0.62, 1.0, smoothstep(-0.02, 0.28, v_ort.y + wi));

	// Relief der Textur und der gerechneten Fugen
	vec2 s0 = dFdx(wu);
	vec2 s1 = dFdy(wu);
	vec3 tt = (r1 * s0.x + r2 * s1.x) * seite;
	vec3 bt = (r1 * s0.y + r2 * s1.y) * seite;
	float dd = max(dot(tt, tt), dot(bt, bt));
	vec3 n = n0;
	if (dd > 1e-20) {
		n = normalize(n0 + (tt * (t.x * 2.0 - 1.0) + bt * (t.y * 2.0 - 1.0)) * inversesqrt(dd) * staerke);
	}
	if (abs(det) > 1e-12) {
		vec2 h = clamp(vec2(dFdx(hub), dFdy(hub)), -0.02, 0.02);
		n = normalize(abs(det) * n - seite * (h.x * r1 + h.y * r2) * exp(-fern * 0.05));
	}
#endif

	float met = metall * (1.0 - rost);
	if (kanten > 0.0) {
		vec3 an = abs(normalize(v_n));
		float kante = smoothstep(0.12, 0.3, 1.0 - max(an.x, max(an.y, an.z))) * smoothstep(0.75, 1.25, rau_mit) * kanten;
		f = mix(f, vec3(0.42, 0.41, 0.39), kante);
		met = max(met, kante);
	}
	NORMAL = n;
	ALBEDO = clamp(f, 0.0, 0.95);
	METALLIC = met;
	ROUGHNESS = clamp(mix(rauheit * rau_mit * rest, 0.88, rost), 0.05, 1.0);
	SPECULAR = 0.5;
	vec3 wn3 = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	IRRADIANCE = vec4(licht_im_raum(v_welt, normalize(v_welt_n + wn3), innen), 1.0);
	// In Räumen spiegelt sich das Licht des Raums, nicht der Himmel
	vec3 zurueck = reflect(normalize(v_welt - CAMERA_POSITION_WORLD), wn3);
	RADIANCE = vec4(licht_im_raum(v_welt + v_welt_n * 0.3, zurueck, innen), innen ? 1.0 : 0.0);
}
