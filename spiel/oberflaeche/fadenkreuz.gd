class_name Fadenkreuz
extends Control
## Form, Farbe und Maße kommen aus den Einstellungen. Der Abstand zeigt die echte Streuung des nächsten Schusses. Dazu das Trefferzeichen:
## vier schräge Striche am Körper, eine Raute darüber am Kopf, dicke rote Striche beim Ausschalten.

enum Art { KOERPER, KOPF, AUS }

## Abstand, wenn sich das Fadenkreuz nicht mitbewegt
const ABSTAND_FEST: float = 6.0
const ABSTAND_MINDESTENS: float = 3.0
const KONTUR: Color = Color(0, 0, 0, 0.55)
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
		if Einstellungen.kreuz_kontur:
			_zeichne_kreuz(mitte, Color(KONTUR, KONTUR.a * deckkraft), 1.0)
		_zeichne_kreuz(mitte, Color(Color(Einstellungen.kreuz_farbe), deckkraft), 0.0)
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


## Lücke zwischen der Mitte und den Strichen
func luecke() -> float:
	var frei: float = maxf(abstand, ABSTAND_MINDESTENS) if Einstellungen.kreuz_dynamisch else ABSTAND_FEST
	return maxf(1.0, frei + Einstellungen.kreuz_abstand)


## rand = so viel ragt der dunkle Rand über
func _zeichne_kreuz(mitte: Vector2, farbe: Color, rand: float) -> void:
	var dicke: float = Einstellungen.kreuz_dicke
	var laenge: float = Einstellungen.kreuz_laenge
	if Einstellungen.kreuz_form.begins_with("kreuz"):
		for richtung: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var von: Vector2 = mitte + richtung * (luecke() - rand)
			draw_line(von, von + richtung * (laenge + rand * 2.0), farbe, dicke + rand * 2.0)
	if Einstellungen.kreuz_form == "kreis":
		draw_arc(mitte, luecke() + laenge, 0.0, TAU, 64, farbe, dicke + rand * 2.0, true)
	if Einstellungen.kreuz_form != "kreuz":
		draw_circle(mitte, (dicke + 1.0) * 0.5 + rand, farbe, true, -1.0, true)


func _zeichne_raute(ort: Vector2, r: float, farbe: Color) -> void:
	for schicht: Array in [[r + 2.0, Color(0, 0, 0, 0.5 * farbe.a)], [r, farbe]]:
		var g: float = schicht[0]
		draw_colored_polygon([ort + Vector2(0, -g), ort + Vector2(g, 0), ort + Vector2(0, g), ort + Vector2(-g, 0)], schicht[1])
