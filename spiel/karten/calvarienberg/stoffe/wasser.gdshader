shader_type spatial;
// Die Ahr: flaches, langsam fließendes Wasser. Nach src/world/wasser.js.
#include "rauschen.gdshaderinc"
#include "hoehe.gdshaderinc"

uniform vec3 flach : source_color = vec3(0.247, 0.478, 0.471);
uniform vec3 tief : source_color = vec3(0.051, 0.165, 0.2);

varying vec3 v_welt;

vec2 welle(vec2 p) {
	float e = 0.08;
	float h = wf(p);
	return vec2(wf(p + vec2(e, 0.0)) - h, wf(p + vec2(0.0, e)) - h) / e;
}

void vertex() {
	v_welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_welt.xz;
	float weg = length(VERTEX);
	// Die Ahr fließt nach Norden (-z)
	vec2 a = welle(p * vec2(0.9, 0.45) + vec2(0.0, TIME * 0.42));
	vec2 b = welle(p * vec2(2.6, 1.6) + vec2(TIME * 0.12, TIME * 0.9)) * (1.0 - smoothstep(8.0, 60.0, weg));
	vec3 n = normalize(vec3((a.x + b.x * 0.6) * 0.10, 1.0, (a.y + b.y * 0.6) * 0.10));
	float tiefe = max(-bodenhoehe(p), 0.0);
	float schaum = smoothstep(0.14, 0.02, tiefe + a.x * 0.05) * 0.5;
	float dicht = 1.0 - exp(-tiefe / max(VIEW.y, 0.22) * 0.9);
	ALBEDO = mix(mix(flach, tief, 1.0 - exp(-tiefe * 0.9)) * 0.55, vec3(0.66, 0.68, 0.66), schaum);
	ALPHA = clamp(max(dicht * 0.92, schaum), 0.0, 1.0) * smoothstep(-0.02, 0.05, tiefe + 0.02);
	ROUGHNESS = mix(0.07, 0.8, schaum);
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
