class_name Haltungsbild
extends RefCounted
## Macht aus der Körperhöhe weiche Werte für den Haltungswechsel im Bild: Waffe, linke Hand und Kamera.
## Nach haltungsbild.js im alten Spiel. Dauer und Tempo der Wechsel stehen in spieler/bewegung.gd.

const STEHT: float = 1.8
const HOCKT: float = 1.2
const LIEGT: float = 0.6

## 0 = steht, 1 = hockt oder tiefer
var ducken: float = 0.0
## 0 = hockt oder höher, 1 = liegt
var liegen: float = 0.0
## Die linke Hand stützt sich am Boden ab, am stärksten auf halbem Weg zwischen Hocken und Liegen.
var stuetz: float = 0.0
var rutsch: float = 0.0
## Geglättetes Tempo der Höhe (m/s), abwärts negativ
var hub: float = 0.0
## Seitenneigung der Kamera (rad). Das Ziel bleibt in der Bildmitte.
var neigung: float = 0.0

var _alt: float = NAN


## Sprünge der Höhe (neues Leben, anderer Spieler) lösen keine Bewegung aus.
func schritt(dt: float, hoehe: float, rutscht: bool) -> void:
	var weg: float = 0.0 if is_nan(_alt) else hoehe - _alt
	_alt = hoehe
	if dt <= 0.0:
		return
	if absf(weg) > 0.35:
		hub = 0.0
	else:
		hub += (clampf(weg / dt, -5.0, 5.0) - hub) * (1.0 - exp(-16.0 * dt))
	rutsch += ((1.0 if rutscht else 0.0) - rutsch) * (1.0 - exp(-(20.0 if rutscht else 8.0) * dt))
	ducken = clampf((STEHT - hoehe) / (STEHT - HOCKT), 0.0, 1.0)
	liegen = clampf((HOCKT - hoehe) / (HOCKT - LIEGT), 0.0, 1.0)
	stuetz = sin(PI * liegen) * (1.0 - rutsch)
	neigung = 0.045 * rutsch + 0.04 * stuetz - 0.007 * hub * (1.0 - liegen)
