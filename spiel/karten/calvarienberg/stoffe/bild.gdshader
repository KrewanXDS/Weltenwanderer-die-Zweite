shader_type spatial;
// Gemälde, Fensterbilder und Aushänge, alle auf einem Bogen
render_mode cull_disabled;
#include "licht.gdshaderinc"

uniform sampler2D bogen : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 v_welt;
varying vec3 v_welt_n;

void vertex() {
	v_welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_welt_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	ALBEDO = texture(bogen, UV).rgb;
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
	bool innen = max(abs(v_welt.x), abs(v_welt.z)) < 33.0;
	IRRADIANCE = vec4(licht_im_raum(v_welt, v_welt_n, innen), 1.0);
	RADIANCE = vec4(licht_im_raum(v_welt, v_welt_n, innen), 1.0);
}
