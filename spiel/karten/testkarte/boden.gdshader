shader_type spatial;
// Raster in Weltkoordinaten: dünne Linie je Meter, kräftige Linie alle zehn Meter.

uniform vec3 grund : source_color = vec3(0.30, 0.32, 0.32);
uniform vec3 linie : source_color = vec3(0.55, 0.57, 0.56);

varying vec3 welt;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float raster(vec2 ort, float abstand, float breite) {
	vec2 p = ort / abstand;
	vec2 unschaerfe = fwidth(p);
	vec2 d = abs(fract(p - 0.5) - 0.5);
	vec2 l = 1.0 - smoothstep(vec2(breite / abstand), vec2(breite / abstand) + unschaerfe, d);
	// Weit entfernte Linien ausblenden, sonst flimmern sie.
	l *= 1.0 - smoothstep(0.2, 0.6, unschaerfe);
	return max(l.x, l.y);
}

void fragment() {
	float fein = raster(welt.xz, 1.0, 0.01) * 0.35;
	float grob = raster(welt.xz, 10.0, 0.04);
	ALBEDO = mix(grund, linie, max(fein, grob));
	ROUGHNESS = 0.9;
}
