class_name Bottaktik
extends RefCounted
## Was ein Bot im Gefecht vorhat und wie lange. Der Charakter gewichtet die Wahl, der Zufall mischt mit.

enum Art { KEINE, HALTEN, VORRUECKEN, DECKUNG, FLANKE, RUECKZUG }

const TAKTE: float = 60.0
## In der Deckung: so lange unten, so lange oben (Sekunden)
const UNTEN: Vector2 = Vector2(0.7, 1.4)
const OBEN: Vector2 = Vector2(1.3, 2.4)

var art: Art = Art.KEINE
var bis: int = 0
var deckung: Botdeckung
## In der Deckung angekommen
var ist_da: bool = false
## Lugt gerade hervor
var ist_oben: bool = false

var _wechsel_ab: int = 0


func beginne(neu: Art, takt: int, platz: Botdeckung = null) -> void:
	art = neu
	deckung = platz
	ist_da = false
	ist_oben = false
	var dauer: float = randf_range(1.8, 3.3)
	if neu == Art.DECKUNG:
		dauer = randf_range(5.0, 7.0)
	elif neu == Art.RUECKZUG:
		dauer = 12.0
	elif neu == Art.FLANKE:
		dauer = randf_range(3.5, 5.0)
	bis = takt + roundi(dauer * TAKTE)


func ende() -> void:
	art = Art.KEINE
	deckung = null
	ist_da = false
	ist_oben = false


## Bleibt auch, wenn der Gegner aus dem Blick ist.
func in_deckung() -> bool:
	return art == Art.DECKUNG or art == Art.RUECKZUG


func komm_an(takt: int) -> void:
	ist_da = true
	_wechsel_ab = takt + roundi(randf_range(0.3, 0.8) * TAKTE)


## Auftauchen, schießen, wegducken. Wer nachlädt, bleibt unten.
func wechsle(takt: int, bleibt_unten: bool) -> void:
	if bleibt_unten:
		ist_oben = false
		_wechsel_ab = maxi(_wechsel_ab, takt + 12)
	elif takt >= _wechsel_ab:
		ist_oben = not ist_oben
		var dauer: Vector2 = OBEN if ist_oben else UNTEN
		_wechsel_ab = takt + roundi(randf_range(dauer.x, dauer.y) * TAKTE)


## Wie steht es? Über 0 gut, unter 0 schlecht.
static func lage(leben: float, freunde: int, gegner: int, laedt: bool, gegner_laedt: bool) -> float:
	return (leben - 85.0) / 100.0 + (freunde - gegner) * 0.35 - (0.25 if laedt else 0.0) + (0.3 if gegner_laedt else 0.0)


static func will_weg(w: Botwerte, leben: float, stand: float, weit: float) -> bool:
	return (leben < w.flucht and stand < 0.25 and weit > 5.0) or stand < -1.1 * w.mut - 0.35


static func waehle(w: Botwerte, stand: float, weit: float, allein: bool) -> Art:
	var werte: Dictionary[Art, float] = {
		Art.VORRUECKEN: w.druck * 1.2 + stand * 0.5,
		Art.DECKUNG: w.deckung * 0.95 - stand * 0.15,
		Art.HALTEN: 0.35 + w.weite * 0.2,
	}
	if weit > 14.0 and weit < 70.0 and (w.flankiert or not allein):
		werte[Art.FLANKE] = (0.75 if w.flankiert else 0.3) + w.druck * 0.3 + stand * 0.2
	var beste: Art = Art.HALTEN
	var hoechster: float = -INF
	for a: Art in werte:
		var wert: float = werte[a] + randf() * 0.45
		if wert > hoechster:
			hoechster = wert
			beste = a
	return beste
