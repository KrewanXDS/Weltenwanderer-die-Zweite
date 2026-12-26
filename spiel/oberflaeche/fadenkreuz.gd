class_name Fadenkreuz
extends Control
## Vier Striche. Ihr Abstand zeigt die echte Streuung des nächsten Schusses. Dazu das Trefferzeichen.

const LAENGE: float = 9.0
const DICKE: float = 2.0
const TREFFERDAUER: float = 0.22

var abstand: float = 10.0
var deckkraft: float = 1.0

var _treffer: float = 0.0
var _farbe: Color = Color.WHITE


func zeige_treffer(kopf: bool, umgefallen: bool) -> void:
	_treffer = TREFFERDAUER
	_farbe = Color(1.0, 0.32, 0.22) if umgefallen else (Color(1.0, 0.82, 0.3) if kopf else Color.WHITE)


func _process(dt: float) -> void:
	_treffer = maxf(0.0, _treffer - dt)
	queue_redraw()


func _draw() -> void:
	var mitte: Vector2 = size * 0.5
	if deckkraft > 0.01:
		for richtung: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var von: Vector2 = mitte + richtung * maxf(abstand, 3.0)
			var nach: Vector2 = von + richtung * LAENGE
			draw_line(von - richtung, nach + richtung, Color(0, 0, 0, 0.45 * deckkraft), DICKE + 2.0)
			draw_line(von, nach, Color(1, 1, 1, 0.92 * deckkraft), DICKE)
	if _treffer > 0.0:
		var k: float = _treffer / TREFFERDAUER
		for richtung: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var r: Vector2 = richtung.normalized()
			var innen: Vector2 = mitte + r * (9.0 + 4.0 * k)
			draw_line(innen, innen + r * 9.0, Color(0, 0, 0, 0.4 * k), 4.0)
			draw_line(innen, innen + r * 9.0, Color(_farbe, k), 2.0)
