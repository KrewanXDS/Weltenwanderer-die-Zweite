class_name Kompass
extends Control
## Band oben in der Mitte: Himmelsrichtungen, eigene Blickrichtung in Grad und Rauten für Freunde. Norden ist -Z.

## Sichtbarer Winkel in Grad
const SPANNE: float = 150.0
const SCHRITT: int = 15
const NAMEN: Dictionary[int, String] = {0: "N", 45: "NO", 90: "O", 135: "SO", 180: "S", 225: "SW", 270: "W", 315: "NW"}
const RAND: Color = Color(0.02, 0.059, 0.078, 0.7)
## Wer näher ist, braucht keinen Zeiger.
const ZU_NAH: float = 2.0

## Licht der Karte, färbt den Strich in der Mitte
var licht: Color = Color("6fe0cf")

var _kurs: float = 0.0
var _ort: Vector3
var _freunde: Array[Lage] = []


func zeige(kamera: Transform3D, freunde: Array[Lage]) -> void:
	_kurs = kurs(kamera.basis)
	_ort = kamera.origin
	_freunde = freunde
	queue_redraw()


## Blickrichtung in Grad, 0 = Norden, 90 = Osten. Aus der Querachse, damit sie auch beim Blick nach unten stimmt.
static func kurs(blick: Basis) -> float:
	return fposmod(rad_to_deg(atan2(blick.x.z, blick.x.x)), 360.0)


## Richtung von einem Ort zum anderen in Grad
static func peilung(von: Vector3, nach: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(nach.x - von.x, von.z - nach.z)), 360.0)


## Kürzester Weg zwischen zwei Richtungen, -180 bis 180
static func drehung(von: float, nach: float) -> float:
	return wrapf(nach - von, -180.0, 180.0)


func _draw() -> void:
	var je_grad: float = size.x / SPANNE
	var mitte: float = size.x * 0.5
	var grad: int = ceili((_kurs - SPANNE * 0.5) / SCHRITT) * SCHRITT
	while grad <= _kurs + SPANNE * 0.5:
		var x: float = mitte + (grad - _kurs) * je_grad
		# Zum Rand hin und hinter der Gradzahl in der Mitte verblasst das Band
		var alpha: float = clampf(minf(x, size.x - x) / (size.x * 0.2), 0.0, 1.0) * minf(1.0, 0.15 + absf(x - mitte) / 36.0)
		var name_hier: String = NAMEN.get(posmod(grad, 360), "")
		if name_hier.is_empty():
			_strich(x, 9.0, 15.0, Color(1, 1, 1, 0.75), 1.5, alpha)
		else:
			_schreibe(name_hier, x, 15 if name_hier.length() > 1 else 19, alpha)
		grad += SCHRITT
	for lage: Lage in _freunde:
		if Vector2(lage.ort.x - _ort.x, lage.ort.z - _ort.z).length() < ZU_NAH:
			continue
		var weg: float = drehung(_kurs, peilung(_ort, lage.ort))
		var rand: float = SPANNE * 0.5 - 6.0 / je_grad
		var alpha: float = 0.65 if absf(weg) > rand else 1.0
		var ort: Vector2 = Vector2(mitte + clampf(weg, -rand, rand) * je_grad, 30.0)
		draw_colored_polygon(raute(ort, 6.5), Color(RAND, RAND.a * alpha))
		draw_colored_polygon(raute(ort, 5.0), Color(Mitspieler.FREUND, alpha))
	# Mit Gradzeichen, sonst liest sich die 0 im Norden wie ein O für Osten
	_schreibe("%d°" % (roundi(_kurs) % 360), mitte, 18, 1.0)
	_strich(mitte, 22.0, 25.0, licht, 2.0, 1.0)


static func raute(ort: Vector2, r: float) -> PackedVector2Array:
	return [ort + Vector2(0, -r), ort + Vector2(r, 0), ort + Vector2(0, r), ort + Vector2(-r, 0)]


func _strich(x: float, von: float, bis: float, farbe: Color, dick: float, alpha: float) -> void:
	draw_line(Vector2(x, von - 1.0), Vector2(x, bis + 1.0), Color(RAND, RAND.a * alpha), dick + 2.0)
	draw_line(Vector2(x, von), Vector2(x, bis), Color(farbe, farbe.a * alpha), dick)


func _schreibe(text: String, x: float, groesse: int, alpha: float) -> void:
	var breit: float = Anzeigestil.FETT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, groesse).x
	var ort: Vector2 = Vector2(x - breit * 0.5, 12.0 + groesse * 0.36)
	draw_string_outline(Anzeigestil.FETT, ort, text, HORIZONTAL_ALIGNMENT_LEFT, -1, groesse, 4, Color(RAND, RAND.a * alpha))
	draw_string(Anzeigestil.FETT, ort, text, HORIZONTAL_ALIGNMENT_LEFT, -1, groesse, Color(1, 1, 1, alpha))
