class_name Hueftschuss
extends RefCounted
## Bewegung der Waffe beim Schießen aus der Hüfte, nach hueftschuss.js im alten Spiel. Nur Bild: Rückstoß, Streuung
## und Schaden stehen in waffenregel.gd. Die Zahlen je Waffe stehen in ihrer Bauart.
##
## Beim ersten Schuss geht die Waffe in den Anschlag, jeder Schuss schiebt sie federnd in die Schulter, Dauerfeuer
## baut Druck auf. Danach folgt die eigene Nachbewegung, zuletzt sinkt sie in die Ruhe.

## 0 = Ruhe, 1 = im Anschlag
var anschlag: float = 0.0
## Ergebnis gegenüber der Ruhehaltung
var dreh: Vector3 = Vector3.ZERO
var ort: Vector3 = Vector3.ZERO

var _seit: float = 9.0
var _schuesse: int = 0
## Baut sich im Dauerfeuer auf, 0 bis 1
var _druck: float = 0.0
var _uhr: float = 0.0
var _zurueck: Feder = Feder.new(95.0, 12.0)
var _hoch: Feder = Feder.new(80.0, 11.0)
var _seite: Feder = Feder.new(70.0, 10.5)


## Kurz vor einem Schuss aus dem Lauf: sofort nach vorn, damit das Feuer aus der Mündung kommt.
func lege_an() -> void:
	anschlag = maxf(anschlag, 0.8)


## zufall von 0 bis 1, nur für kleine Unterschiede von Schuss zu Schuss
func schiesse(art: Bauart, zufall: float) -> void:
	var kraft: float = 0.88 + zufall * 0.24
	_seit = 0.0
	_schuesse += 1
	_zurueck.tempo += art.tritt * kraft
	_hoch.tempo += art.kipp * kraft * (1.0 - 0.35 * _druck)
	_seite.tempo += art.weben * (sin(_schuesse * art.weben_takt) + (zufall - 0.5) * 0.6)
	_druck = minf(1.0, _druck + art.druck)


func schritt(dt: float, art: Bauart, laedt: bool) -> void:
	_seit += dt
	_uhr += dt
	var haelt: bool = _seit < art.anschlag_halt and not laedt
	anschlag += ((1.0 if haelt else 0.0) - anschlag) * (1.0 - exp(-dt * (26.0 if haelt else 14.0 if laedt else 5.0)))
	if _seit > 0.2:
		_druck *= exp(-dt * 3.2)
	var unruhe: float = art.zittern * _druck * exp(-maxf(0.0, _seit - 0.2) * 7.0)
	var zurueck: float = _zurueck.schritt(dt)
	var hoch: float = _hoch.schritt(dt)
	var seite: float = _seite.schritt(dt)
	dreh = art.anschlag_dreh * anschlag + Vector3(
		hoch + unruhe * sin(_uhr * 57.0), seite + unruhe * 0.7 * sin(_uhr * 43.0 + 1.0), seite * 0.9 + unruhe * 1.4 * sin(_uhr * 37.0 + 2.0)
	)
	ort = art.anschlag_ort * anschlag + Vector3(-seite * 0.05, hoch * 0.04, zurueck - art.vorlehnen * _druck * anschlag)
	if laedt:
		return
	for b: PackedFloat32Array in art.nach:
		var k: float = (_seit - b[0]) / (b[1] - b[0])
		var wie: float = smoothstep(0.0, 1.0, k * 2.6) * smoothstep(0.0, 1.0, (1.0 - k) * 1.7)
		dreh += Vector3(b[2], b[3], b[4]) * wie
		ort += Vector3(b[5], b[6], b[7]) * wie
