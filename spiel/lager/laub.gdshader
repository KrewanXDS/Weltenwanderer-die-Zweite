shader_type spatial;
// Nadeln und Blätter. Vertexfarbe = Helligkeit, die Normalen zeigen vom Stamm weg.
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D bild : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind = 1.0;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float hoch = clamp(w.y * 0.12, 0.0, 1.0);
	VERTEX.x += (sin(TIME * 0.9 + w.x * 0.35 + w.z * 0.2) * 0.07 * hoch + sin(TIME * 2.7 + w.x * 2.1 + w.y * 3.0) * 0.012) * wind;
	VERTEX.z += sin(TIME * 0.7 + w.z * 0.3) * 0.05 * hoch * wind;
}

void fragment() {
	vec4 b = texture(bild, UV);
	ALBEDO = b.rgb * COLOR.rgb;
	ALPHA = b.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
