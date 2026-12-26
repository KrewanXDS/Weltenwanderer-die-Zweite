// Vorberechnetes Umgebungslicht aus zwei Raumgittern, siehe modelle/skripte/calvarienberg_licht.py.
uniform sampler3D aussen_hell : filter_linear, repeat_disable;
uniform sampler3D aussen_richtung : filter_linear, repeat_disable;
uniform sampler3D innen_hell : filter_linear, repeat_disable;
uniform sampler3D innen_richtung : filter_linear, repeat_disable;

const float LICHT_HOECHSTENS = 2.5;

// Licht, das bei p auf eine Fläche mit der Normale n fällt. Gelesen wird ein Stück davor, damit nichts durch Wände dringt.
vec3 licht_im_raum(vec3 p, vec3 n, bool innen) {
	vec3 hell;
	vec3 richtung;
	if (innen) {
		vec3 q = (p + n * 0.45 - vec3(-33.0, 5.0, -33.5)) / vec3(66.0, 22.0, 70.0);
		hell = textureLod(innen_hell, q, 0.0).rgb;
		richtung = textureLod(innen_richtung, q, 0.0).rgb;
	} else {
		vec3 q = (p + n * 0.9 - vec3(-72.0, 1.0, -72.0)) / vec3(144.0, 32.0, 144.0);
		hell = textureLod(aussen_hell, q, 0.0).rgb;
		richtung = textureLod(aussen_richtung, q, 0.0).rgb;
	}
	return hell * hell * LICHT_HOECHSTENS * (innen ? 1.0 : 1.35) * clamp(1.0 + dot(richtung * 4.0 - 2.0, n), 0.3, 2.0);
}
