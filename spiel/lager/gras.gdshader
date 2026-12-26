shader_type spatial;
// Grashalme aus dem Modell. UV.y läuft vom Fuß zur Spitze, damit nur die Spitzen wehen.
render_mode cull_disabled, diffuse_lambert_wrap;

void vertex() {
	float spitze = (1.0 - UV.y) * (1.0 - UV.y);
	VERTEX.x += (sin(TIME * 1.3 + VERTEX.x * 0.8 + VERTEX.z * 0.5) + 0.4 * sin(TIME * 3.1 + VERTEX.x * 4.0)) * 0.022 * spitze;
}

void fragment() {
	ALBEDO = COLOR.rgb * 0.75;
	ROUGHNESS = 0.65;
	SPECULAR = 0.3;
	BACKLIGHT = COLOR.rgb * 0.35;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
