shader_type spatial;
// Leuchtende Teile von Lampen und Kerzen
uniform vec3 farbe : source_color = vec3(1.0, 0.87, 0.68);
uniform float staerke = 2.4;

void fragment() {
	ALBEDO = vec3(0.0);
	EMISSION = farbe * staerke;
	ROUGHNESS = 0.6;
}
