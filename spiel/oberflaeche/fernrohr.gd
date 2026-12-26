class_name Fernrohr
extends Control
## Blick durch das Zielfernrohr: runder Ausschnitt mit Absehen, sonst schwarz. Maße aus dem alten Spiel.

## Radius des Bildes als Anteil der kürzeren Seite
const RADIUS: float = 0.39
const STRICH: Color = Color(0.067, 0.067, 0.067)
const PUNKT: Color = Color(1.0, 0.392, 0.255)
const RAND: String = "
shader_type canvas_item;
uniform vec2 groesse = vec2(1920.0, 1080.0);
void fragment() {
	float r = length((UV - 0.5) * groesse) / min(groesse.x, groesse.y);
	float weich = 1.5 / min(groesse.x, groesse.y);
	float innen = 0.4 * smoothstep(0.34, 0.39, r);
	COLOR = vec4(vec3(0.012, 0.016, 0.024), mix(innen, 1.0, smoothstep(0.391 - weich, 0.391 + weich, r)));
}
"

var _rand: ColorRect = ColorRect.new()
var _absehen: Control = Control.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = Shader.new()
	shader.code = RAND
	var stoff: ShaderMaterial = ShaderMaterial.new()
	stoff.shader = shader
	_rand.material = stoff
	for teil: Control in [_rand, _absehen]:
		teil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(teil)
		teil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_absehen.draw.connect(_zeichne)
	resized.connect(_passe_an)
	_passe_an()
	hide()


func _passe_an() -> void:
	(_rand.material as ShaderMaterial).set_shader_parameter(&"groesse", size)
	_absehen.queue_redraw()


## Dünnes Kreuz mit Strichen für die Entfernung, außen dicke Balken, in der Mitte ein roter Punkt
func _zeichne() -> void:
	var m: Vector2 = size * 0.5
	var e: float = minf(size.x, size.y) * RADIUS / 200.0
	var linie: Callable = func(ax: float, ay: float, bx: float, by: float, dicke: float) -> void:
		_absehen.draw_line(m + Vector2(ax, ay) * e, m + Vector2(bx, by) * e, STRICH, maxf(1.0, dicke * e))
	for s: float in [-1.0, 1.0]:
		linie.call(3.0 * s, 0.0, 200.0 * s, 0.0, 0.8)
		linie.call(0.0, 3.0 * s, 0.0, 200.0 * s, 0.8)
		linie.call(90.0 * s, 0.0, 200.0 * s, 0.0, 3.0)
		for x: float in [20.0, 40.0, 60.0]:
			var h: float = 4.0 if x == 60.0 else 3.0
			linie.call(x * s, -h, x * s, h, 0.8)
	linie.call(0.0, 90.0, 0.0, 200.0, 3.0)
	for y: float in [20.0, 40.0, 60.0, 80.0]:
		var b: float = 4.0 if y == 60.0 else 3.0
		linie.call(-b, y, b, y, 0.8)
	_absehen.draw_circle(m, maxf(1.5, 1.25 * e), PUNKT, true, -1.0, true)
