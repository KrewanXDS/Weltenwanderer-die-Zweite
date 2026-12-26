class_name Minikarte
extends Control
## Ausschnitt der Karte um den Spieler. Dreht sich mit dem Blick, oben ist die Blickrichtung. Zeigt nur Freunde.
## Das Luftbild gehört zur Karte (karten/karte.gd). Hat sie keines, bleibt die Minikarte weg.

## So viele Meter sind es von der Mitte bis zum Rand.
const WEITE: float = 70.0
const GRUND: Color = Color("16262f")
const RAND: Color = Color(0, 0, 0, 0.8)
const PFEIL: Array[Vector2] = [Vector2(0, -10), Vector2(7, 7.5), Vector2(0, 4), Vector2(-7, 7.5)]
const KEGEL: float = 0.62

var _luftbild: Texture2D
var _breite: float = 0.0
var _ort: Vector2
var _gier: float = 0.0
var _freunde: Array[Lage] = []


func richte_ein(karte: Karte) -> void:
	_luftbild = karte.luftbild
	_breite = karte.luftbild_breite
	visible = _luftbild != null


func zeige(kamera: Transform3D, freunde: Array[Lage]) -> void:
	_ort = Vector2(kamera.origin.x, kamera.origin.z)
	_gier = -deg_to_rad(Kompass.kurs(kamera.basis))
	_freunde = freunde
	queue_redraw()


## Ort in der Welt -> Abstand von der Mitte der Minikarte. mal = Punkte je Meter
static func auf_karte(ziel: Vector2, ich: Vector2, gier: float, mal: float) -> Vector2:
	return ((ziel - ich) * mal).rotated(gier)


## Hält einen Punkt im Quadrat mit dieser halben Seite.
static func am_rand(punkt: Vector2, halb: float) -> Vector2:
	return punkt / maxf(1.0, maxf(absf(punkt.x), absf(punkt.y)) / halb)


func _draw() -> void:
	var mitte: Vector2 = size * 0.5
	var mal: float = mitte.x / WEITE
	draw_rect(Rect2(Vector2.ZERO, size), GRUND)
	if _luftbild != null:
		draw_set_transform(mitte - (_ort * mal).rotated(_gier), _gier, Vector2(mal, mal))
		draw_texture_rect(_luftbild, Rect2(-_breite * 0.5, -_breite * 0.5, _breite, _breite), false)
	draw_set_transform(mitte)
	for lage: Lage in _freunde:
		var genau: Vector2 = auf_karte(Vector2(lage.ort.x, lage.ort.z), _ort, _gier, mal)
		var ort: Vector2 = am_rand(genau, mitte.x - 8.0)
		# Am Rand zeigt der Pfeil dorthin, wo der Freund ist, sonst wohin er schaut
		_pfeil(mitte + ort, ort.angle() + PI * 0.5 if ort != genau else _gier - lage.gier, 0.76, Mitspieler.FREUND)
	draw_set_transform(mitte)
	_zeichne_kegel(mitte.x * 0.62)
	_pfeil(mitte, 0.0, 1.0, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	var nord: Vector2 = mitte + am_rand(Vector2.UP.rotated(_gier) * 1000.0, mitte.x - 10.0) + Vector2(-4.0, 6.0)
	draw_string_outline(Anzeigestil.FETT, nord, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, RAND)
	draw_string(Anzeigestil.FETT, nord, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-1.0), Color(1, 1, 1, 0.2), false, 2.0)


func _pfeil(ort: Vector2, winkel: float, mal: float, farbe: Color) -> void:
	draw_set_transform(ort, winkel, Vector2(mal, mal))
	draw_polyline(PackedVector2Array(PFEIL + [PFEIL[0], PFEIL[1]] as Array[Vector2]), RAND, 4.0, true)
	draw_colored_polygon(PackedVector2Array(PFEIL), farbe)


func _zeichne_kegel(weit: float) -> void:
	var hell: Color = Color(1, 1, 1, 0.4)
	var klar: Color = Color(1, 1, 1, 0.0)
	for i: int in 8:
		var a: Vector2 = Vector2.UP.rotated(lerpf(-KEGEL, KEGEL, i / 8.0)) * weit
		var b: Vector2 = Vector2.UP.rotated(lerpf(-KEGEL, KEGEL, (i + 1) / 8.0)) * weit
		draw_primitive([Vector2.ZERO, a, b], [hell, klar, klar], [])
