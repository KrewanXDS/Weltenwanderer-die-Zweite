class_name Sichtfeld
extends RefCounted
## Bildwinkel aus Zoom und Tempo (SPIELREGELN.md, Abschnitt 2).

const FEDER: float = 9.0
const HINEIN: float = 22.0
const HERAUS: float = 28.0

## 0 = Hüfte, 1 = im Visier
var zielen: float = 0.0
## Zusätzliche Grad durch das Tempo
var weite: float = 0.0

var _weite_tempo: float = 0.0


static func zielweite(tempo: float, hoehe: float, am_boden: bool, rutscht: bool) -> float:
	var lauf: float = 9.0 * clampf((tempo - 4.9) / 2.7, 0.0, 1.0) + 5.0 * clampf((tempo - 7.7) / 7.0, 0.0, 1.0)
	if rutscht:
		return lauf + 1.5
	return lauf - (2.5 * clampf((1.8 - hoehe) / 0.6, 0.0, 1.0) if am_boden else 0.0)


## Neuer senkrechter Bildwinkel in Grad.
func bild(dt: float, zustand: Bewegungszustand, zielt: bool, zoom: float, grund: float, tempoeffekt: bool) -> float:
	zielen = 1.0 - (1.0 - zielen) * exp(-HINEIN * dt) if zielt else zielen * exp(-HERAUS * dt)
	if zielt and zielen > 0.999:
		zielen = 1.0
	var ziel: float = 0.0
	if tempoeffekt:
		ziel = zielweite(Vector2(zustand.tempo.x, zustand.tempo.z).length(), zustand.hoehe, zustand.am_boden, zustand.rutscht)
	var x: float = weite - ziel
	var c: float = _weite_tempo + FEDER * x
	var e: float = exp(-FEDER * dt)
	weite = ziel + (x + c * dt) * e
	_weite_tempo = (_weite_tempo - FEDER * c * dt) * e
	var halb: float = tan(deg_to_rad(grund + weite * (1.0 - zielen)) * 0.5)
	return rad_to_deg(2.0 * atan(halb / lerpf(1.0, zoom, zielen)))
