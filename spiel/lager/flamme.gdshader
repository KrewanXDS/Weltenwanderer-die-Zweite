shader_type spatial;
// Lagerfeuer: mehrere gekreuzte Flächen mit laufendem Rauschen, zur Kamera gedreht.
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D rauschen : filter_linear_mipmap, repeat_enable;
uniform float versatz = 0.0;

void vertex() {
	// Nur um die Hochachse zur Kamera drehen
	vec3 mitte = MODEL_MATRIX[3].xyz;
	vec3 vor = normalize(vec3(CAMERA_POSITION_WORLD.x - mitte.x, 0.0, CAMERA_POSITION_WORLD.z - mitte.z));
	vec3 quer = normalize(cross(vec3(0.0, 1.0, 0.0), vor));
	vec3 w = mitte + quer * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	vec2 u = vec2(UV.x - 0.5, 1.0 - UV.y);
	float zeit = TIME + versatz * 7.0;
	float n1 = texture(rauschen, vec2(u.x * 0.55 + versatz, u.y * 0.42 - zeit * 0.52)).r;
	float n2 = texture(rauschen, vec2(u.x * 1.3 - versatz, u.y * 0.9 - zeit * 0.95)).r;
	u.x += (n1 - 0.5) * 0.42 * u.y;
	float breit = 0.30 * pow(1.0 - u.y, 0.75) * smoothstep(-0.05, 0.16, u.y) + 0.015;
	float f = 1.0 - smoothstep(0.0, breit, abs(u.x));
	f *= smoothstep(0.12, 0.62, n1 * 0.6 + n2 * 0.65 - u.y * 0.55 + 0.12);
	f *= smoothstep(1.0, 0.55, u.y) * smoothstep(0.0, 0.08, u.y);
	vec3 heiss = mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.62, 0.18), smoothstep(0.15, 0.75, f));
	ALBEDO = heiss * f * f * 5.5;
}
