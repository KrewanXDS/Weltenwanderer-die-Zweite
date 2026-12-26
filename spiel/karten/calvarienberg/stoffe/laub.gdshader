shader_type spatial;
// Blätter und Blüten: Karten mit Büscheln, im Wind bewegt, im Gegenlicht durchscheinend. Nach src/nature/laub.js.
render_mode cull_disabled, diffuse_lambert, depth_prepass_alpha;
#include "licht.gdshaderinc"

uniform sampler2D bild : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Blüten nehmen vom Bild nur Form und Helligkeit.
uniform bool bluete = false;
uniform vec3 farbe : source_color = vec3(1.0);
uniform vec3 gegenlicht = vec3(1.35, 1.3, 0.45);

varying vec3 v_welt;
varying vec3 v_welt_n;

void vertex() {
	vec2 wo = MODEL_MATRIX[3].xz;
	float wk = min(VERTEX.y * 0.06, 1.0);
	float z = TIME;
	VERTEX.x += (sin(z * 1.1 + wo.x * 0.07 + wo.y * 0.05) * 0.10 + sin(z * 3.1 + VERTEX.y * 1.3 + VERTEX.x * 2.0 + wo.x) * 0.035) * wk;
	VERTEX.z += (cos(z * 0.9 + wo.x * 0.05) * 0.07 + sin(z * 3.7 + VERTEX.z * 2.3 + wo.y) * 0.03) * wk;
	v_welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_welt_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec4 b = texture(bild, UV);
	vec3 ton = COLOR.rgb * COLOR.rgb;
	ALBEDO = bluete ? farbe * ton * clamp(0.42 + dot(b.rgb, vec3(0.33)) * 4.2, 0.42, 1.25) : b.rgb * ton * 0.88;
	ALPHA = b.a;
	ALPHA_SCISSOR_THRESHOLD = 0.36;
	ROUGHNESS = 0.66;
	SPECULAR = 0.15;
	// Die Normalen zeigen aus der Krone heraus und gelten für beide Seiten der Karte.
	NORMAL = normalize((VIEW_MATRIX * vec4(v_welt_n, 0.0)).xyz);
	IRRADIANCE = vec4(licht_im_raum(v_welt, v_welt_n, false) * 1.35, 1.0);
	RADIANCE = vec4(0.0, 0.0, 0.0, 0.9);
	BACKLIGHT = gegenlicht * ALBEDO * 0.35;
}
