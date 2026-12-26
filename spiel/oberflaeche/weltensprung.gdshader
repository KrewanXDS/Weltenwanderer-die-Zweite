shader_type canvas_item;
// Das Bild der Karte wächst aus dem Portal (aussen) und öffnet sich später von der Mitte aus zum Spiel (innen).
uniform sampler2D bild : source_color, filter_linear;
uniform vec4 licht : source_color = vec4(0.43, 0.88, 0.81, 1.0);
uniform vec2 mitte = vec2(0.5, 0.42);
uniform float aussen = 0.0;
uniform float innen = 0.0;
uniform float mit_bild = 1.0;
uniform float seiten = 1.7778;

void fragment() {
	float weit = length((UV - mitte) * vec2(seiten, 1.0));
	// Das Bild füllt den Schirm, ohne sich zu verzerren
	vec2 uv = UV - 0.5;
	uv *= seiten > 1.7778 ? vec2(1.0, 1.7778 / seiten) : vec2(seiten / 1.7778, 1.0);
	vec3 farbe = mix(vec3(0.027, 0.078, 0.102), texture(bild, uv + 0.5).rgb, mit_bild);
	farbe = mix(farbe, vec3(0.016, 0.05, 0.07), smoothstep(0.3, 1.0, UV.y) * 0.92);
	float rand = innen > 0.0 ? weit - innen : aussen - weit;
	farbe += licht.rgb * exp(-max(rand, 0.0) * 14.0) * step(0.001, aussen) * (1.0 - step(2.2, aussen) * step(innen, 0.0));
	COLOR = vec4(farbe, smoothstep(0.0, 0.004, rand) * step(0.001, aussen));
}
