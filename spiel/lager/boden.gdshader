shader_type spatial;
// Waldboden: Erde, nach außen Gras, dazwischen feuchte Stellen, in denen sich das Portal spiegelt.
uniform sampler2D erde_farbe : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D erde_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gras_farbe : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gras_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rauschen : filter_linear_mipmap, repeat_enable;

varying vec2 ort;

void vertex() {
	ort = VERTEX.xz;
	UV = VERTEX.xz;
}

void fragment() {
	float grob = texture(rauschen, ort * 0.021).r;
	float mittel = texture(rauschen, ort * 0.13 + 0.37).r;
	float weit = length(ort);
	float gras = smoothstep(0.42, 0.62, grob * 0.62 + mittel * 0.38 + 0.22 * smoothstep(3.5, 13.0, weit) - 0.14);
	float nass = smoothstep(0.54, 0.64, texture(rauschen, ort * 0.055 + 0.7).r + (mittel - 0.5) * 0.18) * (1.0 - gras) * smoothstep(1.0, 3.0, weit);
	vec3 e = texture(erde_farbe, ort * 0.42).rgb * vec3(0.95, 0.90, 0.82);
	vec3 g = texture(gras_farbe, ort * 0.55).rgb * vec3(0.62, 0.66, 0.52);
	vec3 farbe = mix(e, g, gras) * (0.65 + 0.6 * mittel);
	ALBEDO = farbe * mix(1.0, 0.5, nass);
	ROUGHNESS = mix(0.92, 0.26, nass);
	SPECULAR = mix(0.35, 0.5, nass);
	NORMAL_MAP = mix(texture(erde_normal, ort * 0.42).rgb, texture(gras_normal, ort * 0.55).rgb, gras);
	NORMAL_MAP_DEPTH = mix(1.1, 0.08, nass);
}
