class_name Fadenkreuz
extends Control
## Vier Striche. Ihr Abstand zeigt die echte Streuung des nächsten Schusses. Dazu das Trefferzeichen:
## vier schräge Striche am Körper, eine Raute darüber am Kopf, dicke rote Striche beim Ausschalten.

enum Art { KOERPER, KOPF, AUS }

const LAENGE: float = 9.0
const DICKE: float = 2.0
const DAUER: Dictionary[Art, float] = {Art.KOERPER: 0.24, Art.KOPF: 0.36, Art.AUS: 0.55}
const FARBEN: Dictionary[Art, Color] = {Art.KOERPER: Color.WHITE, Art.KOPF: Color(1.0, 0.82, 0.3), Art.AUS: Color(1.0, 0.25, 0.18)}
const SCHRAEG: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]

var abstand: float = 10.0
var deckkraft: float = 1.0
## Im Fernrohr zeigt das Absehen die Mitte. Trefferzeichen kommen trotzdem.
var im_fernrohr: bool = false
## Zuletzt gezeigtes Trefferzeichen
var art: Art = Art.KOERPER

var _rest: float = 0.0
var _raute: bool = false


func zeige_treffer(kopf: bool, umgefallen: bool) -> void:
	art = Art.AUS if umgefallen else (Art.KOPF if kopf else Art.KOERPER)
	_raute = kopf
	_rest = DAUER[art]


func _process(dt: float) -> void:
	_rest = maxf(0.0, _rest - dt)
	queue_redraw()


func _draw() -> void:
	var mitte: Vector2 = size * 0.5
	if deckkraft > 0.01 and not im_fernrohr:
		for richtung: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var von: Vector2 = mitte + richtung * maxf(abstand, 3.0)
			var nach: Vector2 = von + richtung * LAENGE
			draw_line(von - richtung, nach + richtung, Color(0, 0, 0, 0.45 * deckkraft), DICKE + 2.0)
			draw_line(von, nach, Color(1, 1, 1, 0.92 * deckkraft), DICKE)
	if _rest <= 0.0:
		return
	# Springt auf und zieht sich dann zusammen
	var vorbei: float = 1.0 - _rest / DAUER[art]
	var weit: float = 5.0 * exp(-vorbei * 9.0)
	var alpha: float = 1.0 - smoothstep(0.55, 1.0, vorbei)
	var innen: float = 10.0 if art == Art.AUS else 9.0
	var aussen: float = 25.0 if art == Art.AUS else 19.0
	var dicke: float = 4.0 if art == Art.AUS else 2.2
	for richtung: Vector2 in SCHRAEG:
		var r: Vector2 = richtung.normalized()
		draw_line(mitte + r * (innen + weit - 1.0), mitte + r * (aussen + weit + 1.0), Color(0, 0, 0, 0.5 * alpha), dicke + 2.0, true)
		draw_line(mitte + r * (innen + weit), mitte + r * (aussen + weit), Color(FARBEN[art], alpha), dicke, true)
	if _raute:
		_zeichne_raute(mitte + Vector2(0.0, -30.0 - weit), 6.0, Color(FARBEN[art], alpha))


func _zeichne_raute(ort: Vector2, r: float, farbe: Color) -> void:
	for schicht: Array in [[r + 2.0, Color(0, 0, 0, 0.5 * farbe.a)], [r, farbe]]:
		var g: float = schicht[0]
		draw_colored_polygon([ort + Vector2(0, -g), ort + Vector2(g, 0), ort + Vector2(0, g), ort + Vector2(-g, 0)], schicht[1])
